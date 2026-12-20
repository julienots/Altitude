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
var publish=true
var android=OS.get_name()=="Android"
var frame_budget=preload("res://frame_budget.gd").new()

func _ready():
	if android:
		frame_budget.configure(get_viewport(),world.sun,DisplayServer.window_get_size().y)
		Engine.max_fps=60
	add_child(world)
	add_child(hero)
	rig=hero.get_node("Skeleton3D")
	for i in rig.get_bone_count():bones[rig.get_bone_name(i)]=i
	for suffix in ["L","R"]:
		arms[suffix]=preload("res://arm_pose.gd").new(rig,suffix)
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
	if android:frame_budget.sample(dt)
	# Keep the same number of substeps around 30/60 Hz despite small timing
	# fluctuations. Publish just the last pose, HUD and material uniforms.
	var elapsed=minf(dt,.125)
	var steps=clampi(roundi(elapsed*60.),1,8)
	for i in steps:step(elapsed/steps,i==steps-1)

func step(dt,final_step=true):
	publish=final_step
	t+=dt
	since+=dt
	var j=hud.stick+Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	var boosted=hud.active("boost") or Input.is_key_pressed(KEY_SHIFT)
	var climb=float(hud.active("up") or Input.is_key_pressed(KEY_SPACE))-float(hud.active("down") or Input.is_key_pressed(KEY_CTRL))
	var throttle=1. if boosted else clampf(-j.y,-.32,1.)
	if absf(throttle)<.065:throttle=0.
	var blend=1.-exp(-7.3*dt)
	demand=clampf(j.x,-1.,1.)
	gaze=spring("gaze",demand,6.2,dt)
	chest_turn=spring("turn",demand,3.12,dt)

	if on_land and launch_clock<=0. and (throttle!=0. or climb>0.):
		launch_clock=.232
	if launch_clock>0.:
		launch_clock=maxf(0.,launch_clock-dt)
		preload_weight=1.-smoothstep(.045,.232,launch_clock)
		if launch_clock<=0.:
			on_land=false
			takeoff=.54
			velocity.y=6.7
		else:
			throttle=0.
			climb=0.
	else:preload_weight=move_toward(preload_weight,0.,dt*6.8)
	# Set the pose from the player's intention on the first input frame.
	# Travel speed still builds through the existing force/inertia model.
	command_pitch = smoothstep(.055,.91,throttle)
	reach_request = maxf(smoothstep(.15,.72,throttle),maxf(0.,climb))
	if launch_clock>0.:
		reach_request=.33*smoothstep(.4,.96,preload_weight)
	lift=lerpf(lift,climb,blend)
	turn=spring("yaw_rate",demand,2.26,dt)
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
	goal=maxf(goal,.90*command_pitch)
	goal=maxf(goal,.25*smoothstep(0.,33.,inertia.dot(forward))*maxf(throttle,0.))
	prone=clampf(spring("flight",goal,2.48 if goal>prone else 2.26,dt,.98),0.,1.)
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
	pose(dt)
	chase(dt)
	if not publish:return
	world.follow(pos)
	wave.visible=since<1.15
	radius=1.+since*41.
	if wave.visible:
		wave.scale=Vector3.ONE*radius*2.
		energy.set_shader_parameter("charge",pow(1.-since/1.15,1.4))
	flash.light_energy=10.*exp(-since*8.)
	var surface=radius*radius-wave.position.y*wave.position.y
	world.water.set_shader_parameter("shock",Vector3(wave.position.x,wave.position.z,sqrt(surface) if surface>0 and wave.visible else 0.))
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
	if not publish:return
	rig.set_bone_pose_rotation(bones[b],Quaternion.from_euler(Vector3(x,y,z)))

func pose(dt):
	var airborne = 1.-landing_weight
	var hover = airborne*(1.-prone)
	var vertical = smoothstep(3.,16.,velocity.y)*hover
	var dive = smoothstep(2.,16.,-velocity.y)*hover
	var breath = sin(t*1.79+.18*sin(t*.71))
	var drive = clampf(inertia.dot(Vector3.FORWARD.rotated(Vector3.UP,heading))/55.,-.5,1.)
	var up_load = clampf(inertia.y/35.,-1.,1.)
	weight_shift(t,dt,airborne,prone)
	# Begin the change of posture in the rib cage, letting the pelvis catch up.
	# In a flare the elbows open before the legs drop underneath the body.
	flare = spring("flare",brake*(1.-.4*surge),2.02,dt,.81)
	var path = prone*(1.46+.085*surge-tilt)-.43*flare+.13*drive-.16*push+.11*vertical-.14*dive
	var intent = clampf(path,-.53,2.25)*airborne
	var rib_pitch = spring("ribs",intent,3.35,dt,.94)
	lean = spring("pitch",intent,2.15,dt,.89)
	bend_rate = clampf(rates.pitch,-3.,3.)
	leg_delay = clampf(spring("trail",lean,1.75,dt,.84)-lean,-.65,.65)
	var curve = clampf(rib_pitch-lean,-.36,.33)
	var flying = smoothstep(4.,22.,maxf(0.,velocity.dot(Vector3.FORWARD.rotated(Vector3.UP,heading))))
	var climbing = smoothstep(3.,15.,velocity.y)
	# Merge climb and forward flight without retracting the arm between them.
	var coast = maxf(flying,climbing) * (1.-.89*flare)
	var reach_goal = maxf(reach_request,coast) * (1.-.63*push)
	var frequency = 2.90 if reach_goal>extension else 1.53
	extension = spring("extend",reach_goal,frequency,dt,1.)
	var slip = hover*(.078*balance-.055*turn)+prone*.049*air_drift
	var direction = Basis(Vector3.UP,heading+PI+passage)
	var twist_back = (.086*balance*hover+.096*prone+.035*air_drift)*airborne
	var base = direction*Basis(Vector3.BACK,roll+slip)*Basis(Vector3.RIGHT,lean)
	var body_basis = base*Basis(Vector3.UP,-twist_back)
	var bob = hover*(.073*breath+.021*sin(t*3.1))-.057*up_load*airborne+.039*air_drift*prone
	var under_left = world.ground(pos+direction*Vector3(.214,0.,.015))
	var under_right = world.ground(pos+direction*Vector3(-.214,0.,.015))
	var ground_y = world.ground(pos)
	var compensation = clampf(ground_y-minf(under_left,under_right),0.,.105)
	var settle = .245*readiness+(.019+compensation)*landing_weight
	var offset = Vector3(.075*hover*balance+.032*air_drift,bob-settle,-.085*readiness+.034*hover*cos(1.59*t))
	if publish:
		hero.transform=Transform3D(body_basis,pos-body_basis*Vector3(0,1.04,0)+direction*offset)
	var twist = twist_back+.14*extension-.14*chest_turn+.07*air_drift+.075*hover*balance
	var arch = -.23*prone+.052*breath+.046*drive+.76*curve
	arch += .47*readiness+.18*anticipation-.18*push-.055*flare
	var lateral = -.11*hover*balance-.093*roll-.066*air_drift
	var waist = spring("waist",arch*.47,1.99,dt,.82)
	bend("Spine",waist,twist*.42,lateral*.61)
	bend("Chest",arch-waist,twist*.58,lateral*.39)
	var sight = clampf(-rib_pitch*.69-tilt*.58-.22*lift-.44*readiness-.17*anticipation,-1.03,.53)
	var glance = -.49*gaze+.10*sin(.84*t)*hover-(twist-twist_back)*.71
	bend("Neck",sight*.42,glance*.4,.14*roll-.34*lateral)
	bend("Head",sight*.58+.016*breath,glance*.6,.22*roll-.4*lateral)
	for side in [1.,-1.]:
		var suffix = "L" if side>0 else "R"
		var cycle = .67*sin(t*1.68+side*1.17)+.33*sin(t*2.91+side*.76)
		pose_arm(dt,suffix,side,hover,dive,cycle,up_load)
		var ground_delta = (under_left if side>0. else under_right)-ground_y
		pose_leg(dt,suffix,side,hover,cycle,up_load,ground_delta,settle)
	animate_cape(dt,hover,drive)

func pose_arm(dt,suffix,side,hover,dive,cycle,up_load):
	# Keep one hand forward and use the free arm as a counterweight, including
	# in a sustained boost. The wrist leads on extension and trails on release.
	var lead = side<0.
	var reach = clampf(extension if lead else 0.,0.,1.)
	var passing = sin(PI*reach)
	var outside = maxf(0.,side*roll)
	var inside = maxf(0.,-side*roll)
	var relax = (1.-.58*surge)*(1.-landing_weight*.68)
	var drift = (.16*cycle+.085*balance*side+.045*air_drift)*relax
	var hang = .24+.13*hover*side+drift-.16*readiness-.19*up_load
	var trail = -.025-.28*surge+.18*air_drift+.14*outside-.15*inside
	var forward = 2.92+.078*surge+.086*cycle-.115*outside+.07*air_drift
	var aim = lerpf(lerpf(hang,trail,prone),forward,reach)
	aim += .31*flare+.18*anticipation+.12*push
	# Use the actual hand arc to time elbow flexion; a delayed, independent
	# elbow target used to leave a second visible unfolding motion.
	var attacking = aim>channels.get("sweep"+suffix,aim)
	var wave_hz = (3.15 if attacking else 2.1) if lead else 2.04
	var angle = spring("sweep"+suffix,aim,wave_hz,dt,.99)
	var arm_phase = smoothstep(.17,2.90,angle) if lead else 0.
	var transit = sin(PI*arm_phase)
	var wide = .18+.17*hover+.33*outside+.10*inside+.094*cycle*relax
	wide += .19*prone*(1.-surge)+.69*flare+.38*dive+.18*readiness+.21*anticipation
	wide = lerpf(wide,.025+.072*outside+.035*cycle,reach)+.122*passing+.095*transit+.86*push
	var spread = spring("span"+suffix,wide,3.29 if lead else 1.93,dt,.78)
	var flex = .80+.22*hover+.23*cycle*relax+.19*side*balance*hover
	flex += .34*flare+.28*readiness+.29*inside-.25*surge
	flex = lerpf(flex,.61-.22*surge+.135*cycle,reach)+.57*passing+.22*transit
	var fold = spring("elbow"+suffix,flex,4.16 if lead else 2.18,dt,.94)
	var swivel = spring("elbow_out"+suffix,.42+.14*cycle+.21*outside-.27*reach,2.55,dt)
	var shoulder = spring("scapula"+suffix,.16*reach+.086*passing+.085*push+.039*cycle,3.92,dt)
	bend("Clavicle"+suffix,-.067*push,-side*(.14*reach-.09*flare+.046*cycle),side*shoulder)
	if publish:arms[suffix].solve(angle,spread,swivel,fold)
	var lag = clampf(rates["sweep"+suffix],-5.,5.)
	var hand = spring("hand"+suffix,.14*cycle*relax+.19*flare+.27*push-.09*reach+.038*lag,2.6,dt,.84)
	bend("Wrist"+suffix,hand,side*(.09+.13*drift),-side*(.084*hover+.058*cycle))

func pose_leg(dt,suffix,side,hover,cycle,up_load,ground_delta,settle):
	# The hip responds first. The shin and foot follow at successively lower
	# frequencies. The forward knee is staggered, not mirrored by the other.
	var loaded = maxf(0.,-roll*side)
	var bend = .57+.34*side+.15*cycle+.17*balance*side
	var loose = .32+.16*side+.10*cycle+.075*air_drift*side
	var fold = hover*bend+prone*loose*(1.-.38*surge)
	fold += .39*loaded+.54*flare+.27*anticipation+.26*absf(leg_delay)+.19*maxf(0.,up_load)
	var thigh_aim = -.76*fold+.16*prone+.56*leg_delay-.21*flare+.09*side*hover*cycle
	var thigh = spring("thigh"+suffix,thigh_aim,2.62+side*.24,dt,.84)
	var knee = spring("knee"+suffix,clampf(fold,.07,1.54),2.01+side*.18,dt,.74)
	var toe = .58*prone+.21*hover+.21*leg_delay-.24*anticipation+.15*cycle+.057*air_drift
	var foot = spring("ankle"+suffix,toe,1.48+side*.09,dt,.71)
	# Preserve the two-link standing solution rather than sliding the boots.
	var contact = maxf(landing_weight,preload_weight)
	var floor_diff = spring("foot"+suffix,clampf(ground_delta,-.14,.14)*landing_weight,5.,dt)
	var distance_y = clampf(.9-settle-floor_diff,.51,.8899)
	var knee_rest = acos(clampf((distance_y*distance_y-.495*.495-.395*.395)/(2.*.495*.395),-1.,1.))
	var hip_rest = -atan2(.395*sin(knee_rest),.495+.395*cos(knee_rest))-.11*readiness
	var out = -.098*side*prone+.078*roll+.056*cycle+.035*balance
	bend("Thigh"+suffix,lerpf(thigh,hip_rest,contact),side*(.08*hover+.057*cycle)*(1.-contact),out*(1.-contact))
	bend("Knee"+suffix,lerpf(knee,knee_rest,contact))
	bend("Foot"+suffix,lerpf(foot,-hip_rest-knee_rest,contact),0.,side*.063*cycle*(1.-contact))

func animate_cape(dt,hover,drive):
	# A damped travelling bend travels along the fabric. The outside edge
	# catches more air during a turn. Damp the hem near the ground.
	var impulse=clampf(.14*hover+.22*prone+.11*drive+.31*flare+.35*push+.25*readiness-.057*bend_rate,.08,.72)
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
			var amplitude=(.050+.083*prone+.024*surge)*(.29+u)
			var load=clampf(roll*side,-.8,.8)
			var target=billow*(1.-.63*u)+amplitude*ripple+.105*load*u
			target+=.087*side*sin(t*2.7-u*3.)*hover+.18*push*sin(u*PI)
			target+=.078*u*air_drift-.092*u*bend_rate+.16*readiness*u
			var pitch=spring(key,clampf(target,-.08,.72),3.7-u*1.72,dt,.74)
			var yaw=(.13*turn+.025*roll_speed+.068*balance)*u+.053*sin(phase*.75)*u
			var bank=(-.22*roll-.068*roll_speed-.094*air_drift)*u+.036*cos(phase)*u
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
	# Shift the lens sideways in chase mode so the back of the cape does
	# not hide the bend in the shoulders, hips and knees.
	var chase_weight = 1.-smoothstep(.0,.92,absf(wrapf(hud.orbit.x,-PI,PI)))
	var shoulder_view = spring("view",(.19+.14*prone-.054*surge)*chase_weight,1.51,dt)
	var yaw=cam_yaw+hud.orbit.x+shoulder_view
	cam_pull=spring("dolly",prone*.26+surge*.54+brake*.27+push*.24,1.9,dt)
	var lens=spring("lens",50.+prone*7.+surge*10.+push*5.,2.05,dt)
	if not publish:return
	var elevation=.115+.16*prone+hud.orbit.y-.54*tilt*prone-.17*lift-.084*prone*chase_weight
	elevation=clampf(elevation,-.82,1.22)
	var offset=Vector3(0,sin(elevation),cos(elevation)).rotated(Vector3.UP,yaw)
	camera.position=pos+offset*(4.02-prone*.75+cam_pull)
	camera.position.y=maxf(camera.position.y,world.ground(camera.position)+.45)
	camera.look_at(pos+Vector3.UP*(.12+.07*prone)+Vector3.RIGHT.rotated(Vector3.UP,yaw)*(.52+prone*.21))
	camera.rotate_object_local(Vector3.BACK,-roll*.12+.017*sin(66.*t)*exp(-since*7.))
	camera.fov=lens

func _exit_tree():
	wind.stop()
	boom.stop()
