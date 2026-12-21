extends Node
const Track=preload("res://run_track.gd")
var chest_pitch=0.
var chest_yaw=0.
var chest_roll=0.
var motion=0.
# Both feet share a distance clock. A cycle contains one contact per foot.
var phase=.19
var weight=0.
var run=0.
var stride=0.
var local_step=Vector2.DOWN
var rest=0.
var stop=0.
var roll_hips=0.
var travel=0.
var last_speed=0.
var foothold=0.
var cross_slope=0.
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
			"knee_angle":-1.,"shoe":Basis.IDENTITY,"phase":0.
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

func support(point:Vector3)->float:
	var y=game.world.ground(point)
	# A stride can extend past a parapet or into the next facade. Ignore
	# unreachable steps instead of pointing the knee into the building.
	var floor_y=game.pos.y-1.05
	if absf(y-floor_y)>.42 and game.world.city.near(point):return floor_y
	return y

func cadence(speed):
	return lerpf(.565+.297*speed,1.028+.092*speed,run)

func advance(dt,speed):
	var speed_on_foot=speed if game.on_land else 0.
	var old=phase
	# Aim and travel may disagree when changing direction or backing away.
	# Steer the footsteps in pelvis space without spinning the camera.
	if speed_on_foot>.1:
		var v=game.velocity.rotated(Vector3.UP,-game.heading)
		var heading=Vector2(-v.x,-v.z).normalized()
		local_step=local_step.lerp(heading,1.-exp(-19.*dt))
	elif weight<.05:local_step=Vector2.DOWN
	if game.hud.muted:step_sound.stop()
	weight=move_toward(weight,smoothstep(.03,.61,speed_on_foot),dt*(8.8 if speed_on_foot<.6 else 6.8))
	run=game.spring("run",smoothstep(1.75,3.54,speed_on_foot),3.7,dt,1.)
	# Contact covers a smaller part of a stride as the runner accelerates.
	# In a run both feet leave the ground between contacts.
	# Keep the swing leg travelling while the front leg takes the load.
	# Damping the stride avoids changing the contact interval in a single frame.
	var hz=cadence(speed_on_foot)
	var stop_goal=clampf((last_speed-speed_on_foot)/maxf(23.*dt,.001),0.,1.) if game.on_land else 0.
	stop=game.spring("plant",stop_goal,3.8,dt,1.)
	last_speed=speed_on_foot
	travel=game.spring("stride",speed_on_foot/hz,5.1,dt,1.)
	if speed_on_foot>.025 or (weight>.05 and game.on_land):
		phase=fposmod(phase+hz*dt,1.)
		if phase<old or (old<.5 and phase>=.5):sound()
	elif weight<.001:phase=.19
	if not was_grounded and game.on_land and game.t>.1:sound()
	was_grounded=game.on_land
	stride=maxf(0.,travel)
	duty=clampf(lerpf(.75,.732,run)/maxf(stride,.01),.527-.34*run,.615)
	# Right contact is half a cycle after left. Sample filtered motion
	# continuously even when a render frame spans two simulation steps.
	var wave=TAU*phase
	motion=phase*24.+11.
	var trunk=Track.at(Track.BODY,motion)
	chest_pitch=(trunk.y-.51)*.54
	chest_yaw=trunk.z*.71
	chest_roll=trunk.w*.5
	swing=-cos(wave+.24)*weight
	rest=(1.-weight)*(.65+.35*sin(.98*game.t+.23*sin(game.t*.51)))
	hip_twist=.086*swing+.048*rest
	sway=(.033-.014*run)*weight*sin(wave+.20)+.025*rest
	roll_hips=(.035+.014*run)*weight*sin(wave+.53)+.021*rest
	var compression=cos(2.*wave-lerpf(.0,1.32,run))
	# Pass over a nearly straight support leg. The shorter a step is,
	# the smaller the dip at heel strike.
	var step_drop=.026*smoothstep(.57,1.61,stride)
	bob=weight*lerpf(.017-step_drop*(1.+compression),-.011-.023*compression,run)
	var running_height=-.016+(trunk.x-.827)*.46
	bob=lerpf(bob,running_height*weight,run*.74)
	bob+=.017*(1.-weight)-.054*stop
	# Land a little farther uphill so the ankle under the weight-bearing
	# hip stays within reach on both the near and far sides of a stride.
	var grade=0.
	var lateral=0.
	if game.on_land:
		var step_axis=Vector3.FORWARD.rotated(Vector3.UP,game.heading)*.5
		grade=support(game.pos+step_axis)-support(game.pos-step_axis)
		var across=step_axis.cross(Vector3.UP)*-.308
		var base=game.pos-.07*step_axis
		var foot_axis=across+.098*step_axis
		lateral=atan2(support(base+foot_axis)-support(base-foot_axis),.216)
	cross_slope=game.spring("cross_slope",clampf(lateral,-.15,.15),3.7,dt,1.)
	roll_hips+=cross_slope*(1.-weight)
	foothold=game.spring("foothold",clampf(.55*grade,-.081,.081),4.,dt,1.)
	load=game.spring("load",clampf(game.inertia.dot(Vector3.FORWARD.rotated(Vector3.UP,game.heading))/23.,-1.,1.),2.3,dt)

func plan_foot(foot,side,frame):
	var f=fposmod(phase+(.5 if side<0. else 0.),1.)
	foot.phase=f
	var span=stride*duty
	var lift=0.
	var roll=0.
	var z=0.
	# At speed the heel lands closer to the centre of mass and the leg
	# extends further behind. Match ground velocity at both ends of swing.
	var back=lerpf(.043,.081,run)
	var heel=lerpf(-.162,-.064,run)
	var toe=lerpf(.47,.67,run)
	var supporting=f<duty and game.on_land and weight>.88
	if f<duty:
		var u=f/duty
		z=span*(.5-u)-back
		roll=heel*(1.-smoothstep(0.,.26,u))+toe*smoothstep(lerpf(.68,.42,run),1.,u)
	else:
		var u=(f-duty)/(1.-duty)
		var arc=sin(PI*u)
		var swing_start=cos(PI*u)
		# Cubic Hermite curve. Recover the heel early and allow the tibia
		# to extend after the knee has passed the standing leg.
		z=span*(smoothstep(0.,1.,u)-.5)-back-stride*(1.-duty)*u*(1.-u)*(1.-2.*u)
		lift=arc*(.055+.026*swing_start)
		roll=lerpf(toe,heel,smoothstep(.205,.84,u))
		if run>.001:
			# Retain the planted interval and both endpoint velocities.
			# Retarget the captured heel recovery and the late forward reach
			# to the length of this hero's legs.
			var ankle=Track.at(Track.ANKLE,5.+18.*u)
			var mix_in=run*smoothstep(0.,.20,u)*(1.-smoothstep(.76,1.,u))
			z=lerpf(z,ankle.x*.965+.032,mix_in)
			var pitch=clampf(ankle.z*.65+.12,-.19,1.28)
			roll=lerpf(roll,pitch,mix_in)
			var clearance=.125*cos(pitch)+(.174 if pitch>0. else -.064)*sin(pitch)
			var raised=maxf(.041,.122+.795*ankle.y-clearance)
			lift=lerpf(lift,raised,mix_in)
			lift+=run*.098*sin(PI*u)*smoothstep(.47,.78,u)
			lift+=run*.093*sin(PI*minf(u/.24,1.))
			lift+=run*.118*minf(1.,(1.-u)/.155)*smoothstep(.70,.83,u)

	roll*=weight
	var width=lerpf(.154,.104-.028*run,weight)
	var sideways=clampf(local_step.x*z,-.09,.28)
	if side<0.:sideways=clampf(local_step.x*z,-.28,.09)
	var point=game.pos+frame*Vector3(width*side+weight*sideways,0.,lerpf(-.035+.049*side,z*local_step.y+foothold,weight))
	# Keep one boot planted. Let the other step back under a charged attack.
	if game.brace_step>.0001 and side<0.:
		var u=clampf(game.brace_step,0.,1.)
		point-=frame.z*.138*u+frame.x*.042*u
	# Keep the boot in world space through stance. A short correction
	# releases it on hard turns, stops or sudden changes of stride length.
	if supporting:
		if not foot.planted:foot.anchor=point
		foot.anchor.y=point.y
		var error=foot.anchor-point
		foot.anchor=point+error.limit_length(.095)
		point=foot.anchor
	foot.planted=supporting
	# In a standing launch the rear boot pushes last. Roll around the
	# ball of the foot without dragging it backwards across the floor.
	var release=.037*sin(PI*clampf(game.brace_step,0.,1.)) if side<0. else 0.
	if game.launch.extension>0.:
		var free_leg=side!=game.launch.support_side
		var rise=game.launch.extension
		var weight_on_toes=rise*(1.-weight*run)
		var target=.48 if free_leg else .62
		roll=lerpf(roll,maxf(roll,target),weight_on_toes)
		var pivot_angle=maxf(roll,0.) if not free_leg else target*weight_on_toes
		var rocker=.174*(1.-cos(pivot_angle))+.125*sin(pivot_angle)
		# Transfer the planted ankle forward as the heel rises. Keep
		# the separate free knee moving along the recorded running arc.
		point+=frame.z*rocker*lerpf(1.,rise,weight)
		if free_leg:release=.069*weight_on_toes
	var floor_y=support(point)
	var along=(support(point+frame.z*.17)-support(point-frame.z*.07))/.24
	var across=(support(point+frame.x*.075)-support(point-frame.x*.075))/.15
	var slope=clampf(atan(along),-.54,.54)
	var bank=clampf(atan(across),-.39,.39)
	var tilt=1.-clampf(lift*2.,0.,1.)
	foot.shoe=frame*Basis(Vector3.BACK,bank*tilt)*Basis(Vector3.RIGHT,roll-slope*tilt)*Basis(Vector3.UP,side*.08)
	# The pivot rolls from the heel to the front of the boot on push-off.
	var pivot=(.174 if roll>0. else -.064)*sin(roll)
	point.y=floor_y+.125*cos(roll)+pivot+lift*weight+release
	foot.target=point

func fit_pelvis(frame,body,offset,contact):
	if contact<.001:
		for foot in feet.values():
			foot.planted=false
			foot.knee_angle=-1.
		return offset
	var pelvis=game.pos+frame*offset
	var lower=0.
	var max_rise=.023
	var correction=0.
	for suffix in feet:
		var foot=feet[suffix]
		plan_foot(foot,1. if suffix=="L" else -1.,frame)
		var delta=pelvis+body*foot.hip-foot.target
		var max_leg=foot.a+foot.b-.0022
		var reach=sqrt(maxf(.12,max_leg*max_leg-delta.x*delta.x-delta.z*delta.z))
		# Transfer the load continuously during toe-off and heel strike.
		# A swinging boot must never pull the body sharply downwards.
		if foot.planted and foot.knee_angle>=0. and contact>.99 and game.frame_time>0.:
			# Allow the hip to take up a sharp change of stance before the
			# knee folds, constrained by the length of both supporting legs.
			var limit=foot.knee_angle+18.*game.frame_time
			if limit<PI:
				var minimum=foot.a*foot.a+foot.b*foot.b+2.*foot.a*foot.b*cos(limit)
				var rise=sqrt(maxf(0.,minimum-delta.x*delta.x-delta.z*delta.z))-delta.y
				correction=maxf(correction,rise)
		if foot.planted:max_rise=minf(max_rise,reach-delta.y)
		var excess=maxf(0.,delta.y-reach)
		var distance_to_stance=maxf(0.,minf(foot.phase-duty,1.-foot.phase))
		var free=smoothstep(.0,.105,distance_to_stance)*weight
		if game.launch.extension>0. and not foot.planted:
			free=maxf(free,smoothstep(.0,.7,game.launch.extension))
		foot.target.y+=free*excess
		lower=maxf(lower,(1.-free)*excess)
	offset.y+=minf(correction,maxf(.0,max_rise))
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
	# Limit the rate of heel recovery when the contact interval shrinks
	# during a start or a U-turn. Never shift a planted boot.
	var flex=acos(clampf((distance*distance-foot.a*foot.a-foot.b*foot.b)/(2.*foot.a*foot.b),-1.,1.))
	if not foot.planted and foot.knee_angle>=0. and contact>.99 and game.frame_time>0. and weight>.24:
		var limit=move_toward(foot.knee_angle,flex,16.3*game.frame_time)
		if absf(flex-limit)>.0001:
			var reach=sqrt(foot.a*foot.a+foot.b*foot.b+2.*foot.a*foot.b*cos(limit))
			var shift=hero.global_basis*delta.normalized()*(reach-distance)
			shift.y=maxf(shift.y,support(foot.target)+.117-foot.target.y)
			foot.target+=shift
			delta+=local*shift
			distance=clampf(delta.length(),.27,foot.a+foot.b-.001)
			flex=acos(clampf((distance*distance-foot.a*foot.a-foot.b*foot.b)/(2.*foot.a*foot.b),-1.,1.))
	foot.knee_angle=flex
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
