extends Node
# Both feet share a distance clock. A cycle contains one contact per foot.
var phase=.19
var weight=0.
var run=0.
var stride=0.
var duty=.62
var hip_twist=0.
var sway=0.
var bob=0.
var swing=0.
var load=0.
var footfalls=0
var feet={}
var step_sound=AudioStreamPlayer.new()
var was_grounded=false
@onready var game=get_parent()

func _ready():
	for suffix in ["L","R"]:
		var upper=game.rig.get_bone_rest(game.bones["Knee"+suffix]).origin
		var lower=game.rig.get_bone_rest(game.bones["Foot"+suffix]).origin
		feet[suffix]={
			"hip":game.rig.get_bone_rest(game.bones["Thigh"+suffix]).origin,
			"a":upper.length(),"b":lower.length(),
			"upper":Basis(Quaternion(upper.normalized(),Vector3.DOWN)),
			"lower":Basis(Quaternion(lower.normalized(),Vector3.DOWN)),
			"planted":false,"anchor":Vector3.ZERO,"target":Vector3.ZERO,
			"shoe":Basis.IDENTITY,"phase":0.
		}
	step_sound.stream=preload("res://footfall.wav")
	step_sound.max_polyphony=3
	add_child(step_sound)

func sound():
	footfalls+=1
	if game.hud.muted or DisplayServer.get_name()=="headless":return
	step_sound.volume_db=lerpf(-12.,-5.,run)
	step_sound.pitch_scale=.93+.13*run+.048*sin(float(footfalls)*2.37)
	step_sound.play()

func advance(dt,speed):
	var speed_on_foot=speed if game.on_land else 0.
	var old=phase
	if game.hud.muted:step_sound.stop()
	weight=move_toward(weight,smoothstep(.03,.61,speed_on_foot),dt*(8.8 if speed_on_foot<.6 else 6.8))
	run=game.spring("run",smoothstep(1.75,3.54,speed_on_foot),3.7,dt,1.)
	# Contact covers a smaller part of a stride as the runner accelerates.
	# In a run both feet leave the ground between contacts.
	var hz=lerpf(.65+.20*speed_on_foot,1.15+.108*speed_on_foot,run)
	if speed_on_foot>.025:
		phase=fposmod(phase+hz*dt,1.)
		if phase<old or (old<.5 and phase>=.5):sound()
	elif weight<.001:phase=.19
	if not was_grounded and game.on_land and game.t>.1:sound()
	was_grounded=game.on_land
	stride=speed_on_foot/hz
	duty=clampf(.81/maxf(stride,.01),.24,.615)
	var wave=TAU*phase
	swing=-cos(wave+.24)*weight
	hip_twist=.105*swing
	sway=(.047-.025*run)*weight*sin(wave+.20)
	var compression=cos(2.*wave-1.11*run)
	bob=weight*lerpf(-.056-.031*compression,-.077-.060*compression,run)
	load=game.spring("load",clampf(game.inertia.dot(Vector3.FORWARD.rotated(Vector3.UP,game.heading))/23.,-1.,1.),2.3,dt)

func plan_foot(foot,side,frame):
	var f=fposmod(phase+(.5 if side<0. else 0.),1.)
	foot.phase=f
	var span=stride*duty
	var lift=0.
	var roll=0.
	var z=0.
	var supporting=f<duty and game.on_land and weight>.88
	if f<duty:
		var u=f/duty
		z=span*(.5-u)
		roll=-.145*(1.-smoothstep(.0,.26,u))+(.43+.28*run)*smoothstep(.61,1.,u)
	else:
		var u=(f-duty)/(1.-duty)
		# Heel recovery, knee drive, then reach and lower the heel.
		z=span*(smoothstep(.03,.93,u)-.5)-(.078+.23*run)*sin(TAU*u)
		lift=sin(PI*u)*(.097+run*(.244+.17*cos(PI*u)))
		roll=lerpf(.43+.28*run,-.145,smoothstep(.10,.90,u))+.55*run*sin(PI*u)
	roll*=weight
	var width=lerpf(.198,.112-.038*run,weight)
	var point=game.pos+frame*Vector3(width*side,0.,z*weight-.045)
	# Keep the boot in world space through stance. A short correction
	# releases it on hard turns, stops or sudden changes of stride length.
	if supporting:
		if not foot.planted:foot.anchor=point
		foot.anchor.y=point.y
		var error=foot.anchor-point
		foot.anchor=point+error.limit_length(.095)
		point=foot.anchor
	foot.planted=supporting
	var floor_y=game.world.ground(point)
	var along=(game.world.ground(point+frame.z*.17)-game.world.ground(point-frame.z*.07))/.24
	var across=(game.world.ground(point+frame.x*.075)-game.world.ground(point-frame.x*.075))/.15
	var slope=clampf(atan(along),-.54,.54)
	var bank=clampf(atan(across),-.39,.39)
	var tilt=1.-clampf(lift*2.,0.,1.)
	foot.shoe=frame*Basis(Vector3.BACK,bank*tilt)*Basis(Vector3.RIGHT,roll-slope*tilt)*Basis(Vector3.UP,side*.08)
	# The pivot rolls from the heel to the front of the boot on push-off.
	var pivot=(.186 if roll>0. else -.05)*sin(roll)
	point.y=floor_y+.125*cos(roll)+pivot+lift*weight
	foot.target=point

func fit_pelvis(frame,body,offset,contact):
	if contact<.001:
		for foot in feet.values():foot.planted=false
		return offset
	var pelvis=game.pos+frame*offset
	var lower=0.
	for suffix in feet:
		var foot=feet[suffix]
		plan_foot(foot,1. if suffix=="L" else -1.,frame)
		var delta=pelvis+body*foot.hip-foot.target
		var max_leg=foot.a+foot.b-.003
		var reach=sqrt(maxf(.12,max_leg*max_leg-delta.x*delta.x-delta.z*delta.z))
		lower=maxf(lower,delta.y-reach)
	offset.y-=clampf(lower,0.,.26)*contact
	return offset

func solve(suffix,contact):
	if contact<.001 or not game.publish:return
	var foot=feet[suffix]
	var hero=game.hero
	var local=hero.global_basis.transposed()
	var pelvis=hero.global_transform*Vector3(0.,1.04,0.)
	var delta=local*(foot.target-pelvis)-foot.hip
	var distance=clampf(delta.length(),.27,foot.a+foot.b-.001)
	var axis=delta.normalized()
	var across=Vector3.BACK.cross(axis).normalized()
	if across.length_squared()<.01:across=Vector3.RIGHT
	var frame=Basis(across,-axis,across.cross(-axis)).orthonormalized()
	var thigh=acos(clampf((foot.a*foot.a+distance*distance-foot.b*foot.b)/(2.*foot.a*distance),-1.,1.))
	var shin=acos(clampf((foot.b*foot.b+distance*distance-foot.a*foot.a)/(2.*foot.b*distance),-1.,1.))
	var a=frame*Basis(Vector3.RIGHT,-thigh)*foot.upper
	var b=frame*Basis(Vector3.RIGHT,shin)*foot.lower
	apply("Thigh"+suffix,a,contact)
	apply("Knee"+suffix,a.transposed()*b,contact)
	apply("Foot"+suffix,b.transposed()*local*foot.shoe,contact)

func apply(name_key,rotation,contact):
	var bone=game.bones[name_key]
	var before=game.rig.get_bone_pose_rotation(bone)
	game.rig.set_bone_pose_rotation(bone,before.slerp(rotation.get_rotation_quaternion(),contact).normalized())
