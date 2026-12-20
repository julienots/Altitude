extends Node3D
var world=preload("res://world.gd").new()
var hud=preload("res://hud.gd").new()
var hero=preload("res://hero.glb").instantiate()
var camera=Camera3D.new()
var rig:Skeleton3D
var bones={}
var wave=MeshInstance3D.new()
var energy=ShaderMaterial.new()
var flash=OmniLight3D.new()
var wind=AudioStreamPlayer.new()
var boom=AudioStreamPlayer.new()
var pos=Vector3(0,46,15)
var velocity=Vector3.ZERO
var heading=0.
var cam_yaw=0.
var turn=0.
var prone=0.
var tilt=0.
var brake=0.
var push=0.
var t=0.
var radius=0.
var since=4.
var surge=0.
var on_land=false
var compression=0.
var takeoff=0.
var roll=0.
var lift=0.
var intro=true

func _ready():
	if OS.get_name()=="Android":
		get_viewport().scaling_3d_scale=clampf(840./DisplayServer.window_get_size().y,.62,.87)
		Engine.max_fps=60
	add_child(world)
	add_child(hero)
	rig=hero.get_node("Skeleton3D")
	for i in rig.get_bone_count():bones[rig.get_bone_name(i)]=i
	camera.near=.08
	camera.far=1490
	add_child(camera)
	var layer=CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	wave.mesh=SphereMesh.new()
	energy.shader=preload("res://shock.gdshader")
	wave.material_override=energy
	wave.hide()
	add_child(wave)
	flash.light_color=Color("78c9ff")
	flash.omni_range=12.
	add_child(flash)
	wind.stream=preload("res://wind.wav")
	wind.volume_db=-28
	add_child(wind)
	if DisplayServer.get_name()!="headless":wind.play()
	boom.stream=preload("res://boom.wav")
	add_child(boom)
	pos.y=maxf(world.ground(pos)+21.,pos.y)
	hud.orbit.x=2.69
	hud.altitude=pos.y-1.05
	pose(0.)
	chase(0.)

func _process(dt):
	step(minf(dt,.06))

func step(dt):
	t+=dt
	since+=dt
	var j=hud.stick+Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	var boosted=hud.active("boost") or Input.is_key_pressed(KEY_SHIFT)
	var climb=float(hud.active("up") or Input.is_key_pressed(KEY_SPACE))-float(hud.active("down") or Input.is_key_pressed(KEY_CTRL))
	var throttle=1. if boosted else clampf(-j.y,-.32,1.)
	var blend=1.-exp(-5.*dt)
	lift=lerpf(lift,climb,blend)
	turn=lerpf(turn,clampf(j.x,-1.,1.),blend)
	heading-=turn*lerpf(2.2,1.13,surge)*dt
	surge=lerpf(surge,float(boosted),blend)
	var forward=Vector3.FORWARD.rotated(Vector3.UP,heading)
	var target=forward*throttle*lerpf(29.,90.,surge)+Vector3.UP*lift*lerpf(18.,43.,surge)
	if on_land and (throttle!=0 or climb>0):
		on_land=false
		takeoff=.56
		velocity.y=6
	takeoff=maxf(0.,takeoff-dt)
	if takeoff>0.:target.y=maxf(8.,target.y)
	var prev=velocity.length()
	velocity=velocity.lerp(target,1.-exp(-dt*(3.25 if prev>target.length() else 2.2)))
	pos+=velocity*dt
	world.follow(pos)
	var floor_y=world.ground(pos)
	# Anticipate ridges before the body reaches the slope.
	var ahead=0.
	for i in range(1,6):
		var look=world.ground(pos+velocity*(i*.045))
		ahead=maxf(ahead,(look-floor_y)*(1.-i*.145))
	var limit=floor_y+1.05
	var landing=absf(throttle)<.05 and velocity.length_squared()-velocity.y*velocity.y<4 and floor_y>.2
	if not landing:on_land=false
	if not landing:limit+=.52+surge+ahead
	compression=move_toward(compression,0.,dt*2.7)
	if pos.y<=limit+.001:
		if landing and not on_land:
			compression=clampf(-velocity.y*.075,0.,1.)
			on_land=true
		pos.y=limit
		velocity.y=maxf(velocity.y,0.)
	if pos.y>450.:
		pos.y=450.
		velocity.y=minf(0.,velocity.y)
	var horizontal=Vector2(velocity.x,velocity.z).length()
	var goal=smoothstep(.6,24.,horizontal)*(.18 if throttle<0 else 1.)
	prone=lerpf(prone,goal,blend)
	tilt=lerpf(tilt,atan2(velocity.y,maxf(horizontal,7.)),blend)
	roll=lerpf(roll,turn*(.18+prone*.75),1.-exp(-4.*dt))
	brake=lerpf(brake,clampf((prev-target.length())*.06,0.,1.),blend)
	if hud.pulse and since>=2.5:
		since=0.
		wave.position=pos
		flash.position=pos+Vector3.UP
		boom.volume_db=-80. if hud.muted else -4.
		if DisplayServer.get_name()!="headless":boom.play()
	hud.pulse=false
	push=sin(PI*clampf(since/.68,0.,1.))
	wave.visible=since<1.15
	radius=1.+since*41.
	if wave.visible:
		wave.scale=Vector3.ONE*radius*2.
		energy.set_shader_parameter("charge",pow(1.-since/1.15,1.4))
	flash.light_energy=10.*exp(-since*8.)
	var surface=radius*radius-wave.position.y*wave.position.y
	world.water.set_shader_parameter("shock",Vector3(wave.position.x,wave.position.z,sqrt(surface) if surface>0 and wave.visible else 0.))
	pose(dt)
	chase(dt)
	hud.speed=velocity.length()
	hud.rush=surge
	hud.time=t
	hud.altitude=pos.y-1.05
	hud.heading=-heading
	hud.cooldown=maxf(0.,2.5-since)
	hud.queue_redraw()
	wind.volume_db=-80. if hud.muted else lerpf(-30.,-5.,minf(1.,hud.speed/83.))
	wind.pitch_scale=.72+prone*.29+surge*.38
	if hud.muted:boom.stop()

func bend(b,x,y=0.,z=0.):
	rig.set_bone_pose_rotation(bones[b],Quaternion.from_euler(Vector3(x,y,z)))

func pose(_dt):
	var hover=0. if on_land else 1.-prone
	var sway=sin(t*2.5)
	var lean=prone*(1.34+.16*surge-tilt)-.3*brake+.34*compression-.26*push
	hero.basis=Basis(Vector3.UP,heading+PI)*Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,lean)
	hero.position=pos-hero.basis*Vector3(0,1.04,0)+Vector3.UP*(hover*.055*sway-.17*compression)
	bend("Chest",.045*sway*hover-.11*prone+.1*compression,-turn*.18,.04*sway*hover)
	bend("Head",-.81*prone-.13*lift-.15*compression+.08*sway*hover,-turn*.32,roll*.25)
	for side in [1.,-1.]:
		var suffix="L" if side>0 else "R"
		var stretch=prone*(1.-push)*(1.-brake)*(.98 if side<0 else surge*.91)
		var spread=.09+.13*hover+.095*sway*hover*side+.93*brake+1.1*push+.33*absf(roll)
		bend("Arm"+suffix,.21+.23*prone-3.41*stretch-.26*push,side*.15,side*spread*(1.-.94*stretch))
		bend("Elbow"+suffix,-.28-.14*hover+.19*stretch-.35*brake-.27*compression)
		var knee=hover*(.35+.19*side+.09*sway)+.10*prone+.25*roll*side+compression*1.1+brake*.62
		bend("Thigh"+suffix,-knee*.6+.09*prone,0,-side*.084*prone)
		bend("Knee"+suffix,knee)
		bend("Foot"+suffix,.49*prone+.16*hover-.46*compression)
	for i in 7:
		var a=t*(4.+4.*surge)-i*.96
		var ripple=(.024+.044*prone)*sin(a)+.026*sin(1.7*a)
		var wind_lift=(.13*hover+.18*prone+.14*brake+.23*push) if i==0 else -.02*prone
		bend("Cape"+str(i),ripple+wind_lift,.023*sin(a*.74)+turn*.031,.017*cos(a)-.018*turn)

func chase(dt):
	cam_yaw=lerp_angle(cam_yaw,heading,1.-exp(-dt*5.2))
	if intro:
		if hud.active("orbit") or velocity.length()>.3 or since<1.:intro=false
		else:
			hud.orbit.x=2.69*(1.-smoothstep(.65,4.2,t))
			if t>=4.2:intro=false
	if not intro and not hud.active("orbit"):
		hud.orbit.x=lerp_angle(hud.orbit.x,0.,1.-exp(-dt*3.))
		hud.orbit.y=lerpf(hud.orbit.y,0.,1.-exp(-dt*3.))
	var yaw=cam_yaw+hud.orbit.x
	var elevation=.14+.13*prone+hud.orbit.y-.39*tilt*prone
	var offset=Vector3(0,sin(elevation),cos(elevation)).rotated(Vector3.UP,yaw)
	camera.position=pos+offset*(4.12-prone*.49+surge*.29+push*.34)
	camera.position.y=maxf(camera.position.y,world.ground(camera.position)+.45)
	camera.look_at(pos+Vector3.UP*(.12+.07*prone)+Vector3.RIGHT.rotated(Vector3.UP,yaw)*(.52+prone*.21))
	camera.rotate_object_local(Vector3.BACK,-roll*.12+.017*sin(66.*t)*exp(-since*7.))
	camera.fov=52.+prone*9.+surge*12.+push*6.

func _exit_tree():
	wind.stop()
	boom.stop()
