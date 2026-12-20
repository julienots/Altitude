extends "res://movement.gd"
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
	var steps=clampi(ceili(dt*60.),1,5)
	for i in steps:step(minf(dt,.08333)/steps)

func step(dt):
	t+=dt
	since+=dt
	var j=hud.stick+Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	var boosted=hud.active("boost") or Input.is_key_pressed(KEY_SHIFT)
	var climb=float(hud.active("up") or Input.is_key_pressed(KEY_SPACE))-float(hud.active("down") or Input.is_key_pressed(KEY_CTRL))
	var throttle=1. if boosted else clampf(-j.y,-.32,1.)
	if absf(throttle)<.065:throttle=0.
	var blend=1.-exp(-5.*dt)
	demand=clampf(j.x,-1.,1.)
	gaze=spring("gaze",demand,6.2,dt)
	chest_turn=spring("turn",demand,2.7,dt)

	if on_land and launch_clock<=0. and (throttle!=0. or climb>0.):
		launch_clock=.26
	if launch_clock>0.:
		launch_clock=maxf(0.,launch_clock-dt)
		preload_weight=1.-smoothstep(.06,.26,launch_clock)
		if launch_clock<=0.:
			on_land=false
			takeoff=.54
			velocity.y=6.7
		else:
			throttle=0.
			climb=0.
	else:preload_weight=move_toward(preload_weight,0.,dt*6.8)
	lift=lerpf(lift,climb,blend)
	turn=spring("yaw_rate",demand,1.94,dt)
	heading-=turn*lerpf(2.2,1.13,surge)*dt
	surge=lerpf(surge,float(boosted),blend)
	var forward=Vector3.FORWARD.rotated(Vector3.UP,heading)
	var target=forward*throttle*lerpf(29.,90.,surge)+Vector3.UP*lift*lerpf(18.,43.,surge)
	if on_land:target=Vector3.ZERO
	takeoff=maxf(0.,takeoff-dt)
	if takeoff>0.:target.y=maxf(8.,target.y)
	var prev=velocity.length()
	var force=(target-velocity)*(3.45 if prev>target.length() else 2.48)
	var max_force=lerpf(49.,102.,maxf(surge,smoothstep(23.,73.,prev)))
	force=force.limit_length(max_force)
	inertia=inertia.lerp(force,1.-exp(-13.5*dt))
	if on_land:
		velocity=Vector3.ZERO
		inertia=Vector3.ZERO
	else:
		velocity+=inertia*dt
	var remaining=pos.y-world.ground(pos)-1.05
	descending=smoothstep(1.,13.,-velocity.y)*(1.-smoothstep(1.,7.,remaining))
	if velocity.y<0. and remaining<6.:
		velocity.y=maxf(velocity.y,-sqrt(maxf(.01,2.*25.*remaining+7.)))
	if pos.y>443.:velocity.y=minf(velocity.y,sqrt(maxf(0.,52.*(450.-pos.y))))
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
	if not landing and launch_clock<=0.:on_land=false
	if not landing:limit+=(.52+surge+ahead)*smoothstep(0.,.26,.54-takeoff)
	compression=move_toward(compression,0.,dt*2.4)
	if pos.y<=limit+.001:
		if landing and not on_land:
			compression=clampf(-velocity.y*.24+.18,0.,1.)
			inertia.y=0.
			on_land=true
		pos.y=limit
		velocity.y=maxf(velocity.y,0.)
		inertia.y=maxf(0.,inertia.y)
	if pos.y>450.:
		pos.y=450.
		velocity.y=minf(0.,velocity.y)
		inertia.y=minf(0.,inertia.y)
	var horizontal=Vector2(velocity.x,velocity.z).length()
	var axial=velocity.dot(forward)
	var goal=smoothstep(1.,23.,horizontal)*smoothstep(-2.,6.,axial)
	goal=maxf(goal,.25*smoothstep(0.,33.,inertia.dot(forward))*maxf(throttle,0.))
	prone=clampf(spring("flight",goal,2.12,dt),0.,1.)
	tilt=lerpf(tilt,atan2(velocity.y,maxf(horizontal,7.)),blend)
	var side_load=inertia.dot(Vector3.RIGHT.rotated(Vector3.UP,heading))
	var bank=clampf(.13*chest_turn+atan2(side_load,27.)*.76,-1.13,1.13)
	roll=spring("bank",bank*(1.-landing_weight),1.85,dt,.78)
	roll_speed=clampf(rates["bank"],-3.,3.)
	var retarding=clampf(-inertia.dot(forward)/52.,0.,1.)*smoothstep(.5,11.,axial)
	brake=spring("stop",retarding,2.6,dt,.87)
	passage=spring("pelvis",.22*turn*prone,1.4,dt)
	landing_weight=clampf(spring("contact",float(on_land),4.,dt),0.,1.)
	readiness=spring("sink",maxf(compression,preload_weight),4.3,dt,.65)
	anticipation=spring("flaring",descending,3.8,dt)
	cloth_phase(velocity.length(),dt)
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

func pose(dt):
	var airborne=1.-landing_weight
	var hover=airborne*(1.-prone)
	var vertical=hover*smoothstep(3.,16.,velocity.y)
	var dive=hover*smoothstep(2.,16.,-velocity.y)
	var breath=sin(t*1.79+.18*sin(t*.71))
	var sway=sin(t*1.14)+.36*sin(t*2.39)
	var flaring=brake*(1.-.4*surge)
	var drive=clampf(inertia.dot(Vector3.FORWARD.rotated(Vector3.UP,heading))/55.,-.5,1.)
	var up_load=clampf(inertia.y/35.,-1.,1.)
	var spine_load=.32*readiness+.15*anticipation
	var aim=prone*(1.33+.14*surge-tilt)-.43*flaring+.11*drive-.16*push+.11*vertical-.14*dive
	lean=spring("pitch",clampf(aim,-.53,2.25)*airborne,2.55,dt,.86)
	var slip=hover*(.032*sway-.047*turn)
	var direction=Basis(Vector3.UP,heading+PI+passage)
	hero.basis=direction*Basis(Vector3.BACK,roll+slip)*Basis(Vector3.RIGHT,lean)
	var bob=hover*(.048*breath+.014*sin(t*3.1))-.057*up_load*airborne
	var under_left=world.ground(pos+direction*Vector3(.214,0.,.015))
	var under_right=world.ground(pos+direction*Vector3(-.214,0.,.015))
	var compensation=clampf(world.ground(pos)-minf(under_left,under_right),0.,.105)
	var settle=.245*readiness+(.019+compensation)*landing_weight
	var offset=Vector3(.034*hover*sway,bob-settle,-.085*readiness)
	hero.position=pos-hero.basis*Vector3(0,1.04,0)+direction*offset
	var twist=.12*prone*(1.-surge)-.15*chest_turn
	var arch=-.143*prone+.027*breath+.038*drive
	bend("Spine",arch*.47+spine_load*.63,twist*.42,-.036*sway*hover)
	bend("Chest",arch*.53+spine_load*.74-.135*push,twist*.58,-.045*roll+.022*hover*sway)
	# Keep the eyes aligned with the route as the pelvis banks beneath them.
	var sight=clampf(-lean*.76-tilt*.58-.22*lift-.44*readiness-.17*anticipation,-1.13,.53)
	var glance=-.49*gaze+.05*sin(.84*t)*hover-twist*.48
	bend("Neck",sight*.42,glance*.4,.14*roll)
	bend("Head",sight*.58+.016*breath,glance*.6,.22*roll)
	leg_delay=spring("trail",lean,1.55,dt,.76)-lean
	for side in [1.,-1.]:
		var suffix="L" if side>0 else "R"
		var outer=maxf(0.,roll*side)
		var inner=maxf(0.,-roll*side)
		var cycle=sin(1.81*t+side*1.19)+.32*sin(3.1*t+side*.36)
		var lead=1. if side<0. else smoothstep(.08,.98,surge)
		var extension=maxf(prone*lead,vertical*(.94 if side<0 else .03))*(1.-.92*push)*(1.-flaring)
		var reach=spring("reach"+suffix,extension,2.48 if side<0 else 1.94,dt)
		var recovery=sin(PI*clampf(reach,0.,1.))
		var spread=.07+.17*hover+.063*cycle*hover+.45*outer+.22*inner
		spread+=.85*flaring+1.12*push+.27*anticipation+.21*readiness+.42*dive
		var sweep=spring("arm"+suffix,.14+.26*prone+.13*up_load+.17*readiness,2.1,dt)
		var elbow=spring("elbow"+suffix,.24+.12*hover+.12*cycle*hover+.79*recovery+.47*flaring+.41*readiness,2.,dt)
		bend("Clavicle"+suffix,-.04*push,-side*(.12*reach+.07*push-.08*flaring),side*(.15*reach+.06*push+.023*breath))
		bend("Arm"+suffix,sweep*(1.-reach)-2.96*reach-.27*push,side*(.09+.13*outer),side*(spread*(1.-.9*reach)+.21*recovery))
		bend("Elbow"+suffix,-elbow*(1.-.71*reach),side*.085*recovery,0.)
		bend("Wrist"+suffix,spring("hand"+suffix,.095*cycle*hover+.18*flaring+.28*push-.085*reach,1.8,dt),side*.055,-side*.065*hover)
		# Two rigid thigh/shin lengths. Shorten the chain under load without
		# translating the boots through a flat floor.
		var ground_delta=clampf((under_left if side>0. else under_right)-world.ground(pos),-.14,.14)
		var floor_diff=spring("foot"+suffix,ground_delta*landing_weight,5.,dt)
		var distance_y=clampf(.9-settle-floor_diff,.51,.8899)
		var knee_rest=acos(clampf((distance_y*distance_y-.495*.495-.395*.395)/(2.*.495*.395),-1.,1.))
		var hip_rest=-atan2(.395*sin(knee_rest),.495+.395*cos(knee_rest))-.11*readiness
		var fold=hover*(.42+.24*side+.078*cycle)+.10*prone+.26*inner+.52*brake
		fold+=.34*anticipation+.24*absf(leg_delay)+.18*maxf(0.,up_load)
		var knee=spring("knee"+suffix,clampf(fold,.055,1.42),2.15+side*.22,dt)
		var thigh=-.65*knee+.11*prone+.48*leg_delay-.19*brake+.06*side*hover*cycle
		var foot=spring("ankle"+suffix,.59*prone+.17*hover+.17*leg_delay-.28*anticipation,1.85,dt)
		var contact=maxf(landing_weight,preload_weight)
		bend("Thigh"+suffix,lerpf(thigh,hip_rest,contact),side*.05*hover,-side*.097*prone+.065*roll)
		bend("Knee"+suffix,lerpf(knee,knee_rest,contact))
		bend("Foot"+suffix,lerpf(foot,-hip_rest-knee_rest,contact))
	animate_cape(dt,hover,drive)

func animate_cape(dt,hover,drive):
	# A damped travelling bend travels along the fabric. The outside edge
	# catches more air during a turn. Damp the hem near the ground.
	var impulse=clampf(.11*hover+.14*prone+.12*drive+.25*brake+.37*push+.17*readiness,.05,.61)
	var billow=spring("cloth",impulse,2.,dt,.74)
	for side in [-1,0,1]:
		var track=["Right","Mid","Left"][side+1]
		var parent_pitch=0.
		var parent_yaw=0.
		var parent_roll=0.
		for i in 7:
			var u=i/6.
			var key=track+str(i)
			var phase=wind_phase-i*1.19+side*(.33+.61*u)
			var ripple=sin(phase)+.35*sin(phase*1.66+.8*side)
			var amplitude=(.028+.065*prone+.025*surge)*(.36+u)
			var load=clampf(roll*side,-.8,.8)
			var target=billow*(1.-.63*u)+amplitude*ripple+.105*load*u
			target+=.042*side*sin(t*2.7-u*3.)*hover+.18*push*sin(u*PI)
			var pitch=spring(key,clampf(target,-.095,.69),3.7-u*1.72,dt,.74)
			var yaw=(.13*turn+.025*roll_speed)*u+.032*sin(phase*.75)*u
			var bank=(-.22*roll-.068*roll_speed)*u+.025*cos(phase)*u
			bend(key,pitch-parent_pitch,yaw-parent_yaw,bank-parent_roll)
			parent_pitch=pitch
			parent_yaw=yaw
			parent_roll=bank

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
	cam_pull=spring("dolly",prone*.26+surge*.54+brake*.27+push*.24,1.9,dt)
	var elevation=.115+.16*prone+hud.orbit.y-.54*tilt*prone-.17*lift
	elevation=clampf(elevation,-.82,1.22)
	var offset=Vector3(0,sin(elevation),cos(elevation)).rotated(Vector3.UP,yaw)
	camera.position=pos+offset*(4.02-prone*.75+cam_pull)
	camera.position.y=maxf(camera.position.y,world.ground(camera.position)+.45)
	camera.look_at(pos+Vector3.UP*(.12+.07*prone)+Vector3.RIGHT.rotated(Vector3.UP,yaw)*(.52+prone*.21))
	camera.rotate_object_local(Vector3.BACK,-roll*.12+.017*sin(66.*t)*exp(-since*7.))
	camera.fov=spring("lens",50.+prone*7.+surge*10.+push*5.,2.05,dt)

func _exit_tree():
	wind.stop()
	boom.stop()
