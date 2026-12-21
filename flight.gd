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
var liftoff=AudioStreamPlayer.new()
@export var downtown=true
var pos=Vector3(-376,0,148)
var velocity=Vector3.ZERO
var heading=0.
var steering_speed=0.
var camera_reach=4.18
var frame_time=0.
var turn=0.
var prone=0.
var tilt=0.
var brake=0.
var push=0.
var t=0.
var radius=0.
var since=4.
var surge=0.
var on_land=true
var gait=preload("res://gait.gd").new()
var compression=0.
var takeoff=0.
var roll=0.
var lift=0.
var publish=true
var android=OS.get_name()=="Android"
var frame_budget=preload("res://frame_budget.gd").new()
var powers=preload("res://powers.gd").new()
var casting=0.
@export var start_armored=false
var suit=preload("res://suit.gd").new()
var aura=preload("res://awakening.gd").new()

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
	wind.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	wind.stream.loop_end=roundi(wind.stream.get_length()*wind.stream.mix_rate)
	wind.volume_db=-28
	add_child(wind)
	if DisplayServer.get_name()!="headless":wind.play()
	boom.stream=preload("res://boom.wav")
	add_child(boom)
	liftoff.stream=preload("res://liftoff.wav")
	liftoff.volume_db=-5.
	add_child(liftoff)
	if downtown:
		pos=world.city.SPAWN
		hud.orbit.y=-.115
	pos.y=world.ground(pos)+1.05
	landing_weight=1.
	hud.on_foot=true
	add_child(gait)
	add_child(powers)
	add_child(aura)
	add_child(suit)
	if start_armored:suit.equip(true)
	else:heading=PI-.27
	hud.heading=-heading
	gait.advance(0.,0.)
	hud.altitude=pos.y-1.05
	pose(0.)
	chase(0.)
	suit.locate()
	world.city.tick(0.,pos,world.detail,true)

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		# A touch interrupted by a phone call should not finish charging
		# a launch on the first frame after resuming.
		if launch.remaining>0.:launch.cancel()
		steering_speed=0.
		frame_time=0.

func _process(dt):
	if android:
		frame_budget.sample(dt)
		world.set_detail(frame_budget.level)
	# Keep the same number of substeps around 30/60 Hz despite small timing
	# fluctuations. Publish just the last pose, HUD and material uniforms.
	var elapsed=minf(dt,.125)
	var steps=clampi(roundi(elapsed*60.),1,8)
	for i in steps:step(elapsed/steps,i==steps-1)

func step(dt,final_step=true):
	if dt<=0.:return
	suit.update(dt)
	var can_fly=suit.ready_for_powers()
	if not can_fly:
		hud.request=""
		hud.pulse=false
		hud.awaken=false
	var boosted=can_fly and (hud.active("boost") or Input.is_key_pressed(KEY_SHIFT))
	var climb=float(hud.active("up") or Input.is_key_pressed(KEY_SPACE))-float(hud.active("down") or Input.is_key_pressed(KEY_CTRL))
	if not can_fly:climb=0.
	if on_land and launch.remaining<=0. and (boosted or climb>0.):
		launch.begin(gait,velocity.length())
	if launch.remaining>0. and dt>=launch.remaining:
		# Evaluate the last planted pose once, even between render frames.
		# Only the part of this step after toe-off is integrated in the air.
		var planted=launch.remaining
		simulate(planted,final_step and dt-planted<.000001,boosted,0.,true)
		if on_land:
			launch.release(rig,bones)
			if not hud.muted and DisplayServer.get_name()!="headless":liftoff.play()
			on_land=false
			hud.on_foot=false
			hud.running=false
			takeoff=.54
			velocity.y=2.68
			inertia.y=32.
		else:launch.cancel()
		dt-=planted
		if dt<.000001:return
	simulate(dt,final_step,boosted,climb)

func simulate(dt,final_step,boosted,climb,save_pose=false):
	frame_time+=dt
	publish=final_step
	t+=dt
	since+=dt
	launch.sample(dt)
	var j=hud.stick+Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	j=j.limit_length()
	var amount=stick_amount(j)
	var cruise=glide_speed(amount)
	var moving=boosted or amount>0.
	# Resolve the thumb in the camera's horizontal plane. Move directly
	# along that vector, allowing the torso to finish its turn separately.
	var wanted=heading
	if amount>0.:wanted=hud.orbit.x+atan2(-j.x,-j.y)
	var delta=angle_difference(heading,wanted)
	var aim=Vector3.FORWARD.rotated(Vector3.UP,wanted)
	var blend=1.-exp(-7.3*dt)
	demand=clampf(-delta*2.35,-1.,1.)
	gaze=spring("gaze",demand,6.2,dt)
	chest_turn=spring("turn",demand,3.12,dt)

	# Only BOOST commits the body to full extension. Coasting, climbing and
	# even a full stick stay in the upright family of poses.
	var sprint=float(boosted and not on_land)
	lift=lerpf(lift,0. if on_land else climb,blend)
	turn=spring("yaw_rate",demand,2.26,dt)
	var rate=lerpf(18.,9.2,surge)
	# Limit the turning acceleration of the body only. Movement still
	# tracks the joystick directly, including on an immediate reversal.
	var cap=lerpf(11.45,8.85,surge)
	var desired=clampf(delta*(1.-exp(-rate*dt))/dt,-cap,cap)
	steering_speed=move_toward(steering_speed,desired,dt*131.)
	if absf(delta)<.002 or signf(steering_speed)!=signf(delta):steering_speed=desired if absf(delta)<.002 else .0
	var yaw_step=signf(delta)*minf(absf(delta),absf(steering_speed)*dt)
	heading=wrapf(heading+yaw_step,-PI,PI)
	surge=lerpf(surge,sprint,blend)
	var forward=Vector3.FORWARD.rotated(Vector3.UP,heading)
	takeoff=maxf(0.,takeoff-dt)
	if on_land:
		move_ground(dt,aim,amount)
		if not on_land:launch.cancel()
	else:
		move_air(dt,aim,amount,cruise,boosted,moving,climb)
	var horizontal=Vector2(velocity.x,velocity.z).length()
	var axial=velocity.dot(forward)
	glide=spring("glide",0. if on_land else clampf((.64*cruise+.36*axial)/14.,0.,1.),2.9,dt)
	prone=clampf(spring("flight",sprint,2.55 if sprint>prone else 2.04,dt,.98),0.,1.)
	tilt=lerpf(tilt,atan2(velocity.y,maxf(horizontal,7.)),blend)
	var side_load=inertia.dot(Vector3.RIGHT.rotated(Vector3.UP,heading))
	var bank=clampf(.37*chest_turn+atan2(side_load,27.)*.55,-1.13,1.13)
	roll=spring("bank",bank*(1.-landing_weight)*lerpf(.43,1.,prone),1.85,dt,.78)
	roll_speed=clampf(rates["bank"],-3.,3.)
	var retarding=clampf(-inertia.dot(forward)/52.,0.,1.)*smoothstep(.5,11.,axial)
	brake=spring("stop",retarding,2.6,dt,.87)
	passage=spring("pelvis",.22*turn*prone,1.4,dt)
	landing_weight=clampf(spring("contact",float(on_land),4.,dt),0.,1.)
	readiness=maxf(launch.load,spring("sink",compression,4.3,dt,.65))
	anticipation=spring("flaring",descending,3.8,dt)
	gait.advance(dt,horizontal)
	world.city.tick(dt,pos,world.detail,publish)
	cloth_phase(velocity.length(),dt)
	if hud.pulse and since>=2.5:
		since=0.
		wave.position=pos
		flash.position=pos+Vector3.UP
		boom.volume_db=-80. if hud.muted else -4.
		if DisplayServer.get_name()!="headless":boom.play()
	hud.pulse=false
	push=sin(PI*clampf(since/.68,0.,1.))
	aura.update(dt)
	powers.update(dt)
	casting=spring("cast",float(powers.mode!=""),3.65,dt,.94)
	# A sub-frame push-off needs the bones, but never a second city,
	# shadow, material or HUD update in the same rendered frame.
	publish=final_step or save_pose
	pose(dt,sprint)
	publish=final_step
	chase(dt)
	if not publish:return
	suit.locate()
	world.follow(pos)
	# Keep the shadows under the moving boots even just after liftoff.
	world.rock.set_shader_parameter("boot_l",rig.global_transform*rig.get_bone_global_pose(bones.FootL).origin)
	world.rock.set_shader_parameter("boot_r",rig.global_transform*rig.get_bone_global_pose(bones.FootR).origin)
	powers.render()
	hud.casting=powers.mode
	wave.visible=since<1.15
	radius=1.+since*41.
	if wave.visible:
		wave.scale=Vector3.ONE*radius*2.
		energy.set_shader_parameter("charge",pow(1.-since/1.15,1.4))
	flash.light_energy=10.*exp(-since*8.)
	var surface=radius*radius-wave.position.y*wave.position.y
	world.water.set_shader_parameter("shock",Vector3(wave.position.x,wave.position.z,sqrt(surface) if surface>0 and wave.visible else 0.))
	hud.street=world.city.address(pos)
	hud.on_foot=on_land
	hud.running=on_land and gait.run>.42
	hud.speed=velocity.length()
	hud.rush=surge
	hud.time=t
	hud.altitude=pos.y-1.05
	hud.heading=-heading
	hud.cooldown=maxf(0.,2.5-since)
	hud.queue_redraw()
	wind.volume_db=-80. if hud.muted else lerpf(-30.,-5.,minf(1.,hud.speed/83.))
	wind.pitch_scale=.72+prone*.29+surge*.38
	if hud.muted:
		boom.stop()
		liftoff.stop()

func resolve_walls(dt):
	var next=pos+velocity*dt
	var result=world.city.slide(pos,next)
	if result.x!=next.x:
		velocity.x=0.
		inertia.x=0.
	if result.z!=next.z:
		velocity.z=0.
		inertia.z=0.
	if on_land and world.ground(pos)-world.ground(result)>1.:
		if not suit.ready_for_powers():
			velocity=Vector3.ZERO
			return pos
		on_land=false
		takeoff=.33
	return result

func move_ground(dt,aim,amount):
	var speed=ground_speed(amount)
	var old=velocity
	velocity.y=0.
	# First bleed off the old direction when the thumb crosses the pad.
	var braking=speed<velocity.length() or aim.dot(velocity)<0.
	var acceleration=39. if braking else 24.
	velocity=velocity.move_toward(aim*speed,acceleration*dt)
	inertia=inertia.lerp((velocity-old)/dt,1.-exp(-17.*dt))
	var next=resolve_walls(dt)
	var height=world.ground(next)
	# Dry land follows the actual collision triangles, even on a downhill
	# stride. Crossing the shore returns to a low hover over the water.
	if not on_land:
		pos=next
	elif height<=.17 and not suit.ready_for_powers():
		# A civilian stays on the shore until the suit is activated.
		velocity=Vector3.ZERO
		inertia=Vector3.ZERO
	elif height<=.17:
		on_land=false
		velocity.y=0.
		takeoff=0.
		inertia.y=0.
		pos=next
	else:
		pos=Vector3(next.x,height+1.05,next.z)
	compression=move_toward(compression,0.,dt*2.4)
	descending=0.

func move_air(dt,aim,amount,cruise,boosted,moving,climb):
	var remaining=pos.y-world.ground(pos)-1.05
	var landing_input=climb<0. and not boosted
	var speed_target=lerpf(14.,90.,surge) if boosted else cruise
	if landing_input:
		speed_target=lerpf(ground_speed(amount),cruise,smoothstep(.0,7.,remaining))
	var target=aim*speed_target+Vector3.UP*lift*lerpf(18.,43.,surge)
	if takeoff>0.:
		var thrust=lerpf(16.2,8.,smoothstep(.15,.51,launch.age))
		if boosted and climb>0.:
			# Direct the available thrust upward first. Gradually give
			# it back to forward flight as the torso pitches over.
			var forward_share=lerpf(.52,1.,smoothstep(0.,.38,launch.age))
			target.x*=forward_share
			target.z*=forward_share
			thrust=lerpf(29.,43.,surge)
		target.y=maxf(thrust,target.y)
	var prev=velocity.length()
	# Redirect momentum during powered turns. Never integrate the stick
	# as angular velocity or a held diagonal will describe a circle.
	if moving and prev>1.:
		var current=atan2(-velocity.x,-velocity.z)
		var angle=angle_difference(current,atan2(-aim.x,-aim.z))
		var max_turn=lerpf(18.,7.8,surge)*dt
		var steer=clampf(angle*(1.-exp(-17.*dt)),-max_turn,max_turn)
		velocity=velocity.rotated(Vector3.UP,steer)
		inertia=inertia.rotated(Vector3.UP,steer)
	var force=(target-velocity)*(3.45 if prev>target.length() else 2.48)
	var quick=1.-smoothstep(15.,32.,prev)
	if not boosted:
		force.x=lerpf(force.x,(target.x-velocity.x)*12.,quick)
		force.z=lerpf(force.z,(target.z-velocity.z)*12.,quick)
	var max_force=lerpf(49.,102.,maxf(surge,smoothstep(23.,73.,prev)))
	if not boosted:max_force=maxf(max_force,quick*108.)
	force=force.limit_length(max_force)
	inertia=inertia.lerp(force,1.-exp(-lerpf(13.5,33.,quick)*dt))
	velocity+=inertia*dt
	descending=smoothstep(1.,13.,-velocity.y)*(1.-smoothstep(1.,7.,remaining))
	if velocity.y<0. and remaining<6.:
		velocity.y=maxf(velocity.y,-sqrt(maxf(.01,2.*25.*remaining+7.)))
	if pos.y>443.:velocity.y=minf(velocity.y,sqrt(maxf(0.,52.*(450.-pos.y))))
	pos=resolve_walls(dt)
	var floor_y=world.ground(pos)
	var ahead=0.
	for i in range(1,6):
		var point=pos+velocity*(i*.045)
		var look=world.ground(point)
		if world.city.near(point) and look>floor_y+1.:continue
		ahead=maxf(ahead,(look-floor_y)*(1.-i*.145))
	var limit=floor_y+1.05
	var landing=floor_y>.2 and takeoff<=0. and (landing_input or (not moving and Vector2(velocity.x,velocity.z).length()<2.))
	if not landing:limit+=(.52+surge+ahead)*smoothstep(0.,.26,.54-takeoff)
	compression=move_toward(compression,0.,dt*2.4)
	var obstacle=world.city.landing_clearance(pos)
	if obstacle>floor_y:
		limit=maxf(limit,obstacle+1.05)
		landing=false
	if pos.y<=limit+.001:
		if landing:
			compression=clampf(-velocity.y*.24+.18,0.,1.)
			on_land=true
			velocity.y=0.
			velocity=velocity.limit_length(5.8)
			inertia=Vector3.ZERO
			lift=0.
		pos.y=limit
		velocity.y=maxf(velocity.y,0.)
		inertia.y=maxf(0.,inertia.y)
	if pos.y>450.:
		pos.y=450.
		velocity.y=minf(0.,velocity.y)
		inertia.y=minf(0.,inertia.y)

func bend(b,x,y=0.,z=0.):
	if not publish:return
	rig.set_bone_pose_rotation(bones[b],Quaternion.from_euler(Vector3(x,y,z)))

func pose(dt,sprint=0.):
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
	var path = prone*(1.54-tilt)+hover*.21*glide-.34*flare+.13*drive-.16*push+.09*vertical-.10*dive
	path+=hover*(.064*casting-.18*powers.recoil)
	path+=hover*(.10*aura.gather-.12*aura.release)
	var intent = clampf(path,-.53,2.25)*airborne
	var rib_pitch = spring("ribs",intent,3.35,dt,.94)
	lean = spring("pitch",intent,2.15,dt,.89)
	bend_rate = clampf(rates.pitch,-3.,3.)
	leg_delay = clampf(spring("trail",lean,1.75,dt,.84)-lean,-.65,.65)
	var curve = clampf(rib_pitch-lean,-.36,.33)
	# Drive hands from the same input frame as the torso. Residual speed
	# on release must never lift the arms a second time.
	var reach_goal = sprint*(1.-.23*push)
	var frequency = 2.96 if reach_goal>extension else 1.31
	extension = spring("extend",reach_goal,frequency,dt,1.)
	var slip = hover*(.078*balance-.055*turn)+prone*.049*air_drift
	var direction = Basis(Vector3.UP,heading+PI+passage)
	var twist_back = (.086*balance*hover+.025*prone+.035*air_drift)*airborne
	var base = direction*Basis(Vector3.BACK,roll+slip)*Basis(Vector3.RIGHT,lean)
	var contact=landing_weight
	var grounded=gait.weight*contact
	var body_basis = base*Basis(Vector3.UP,-twist_back+gait.hip_twist*contact)*Basis(Vector3.BACK,gait.roll_hips*contact)
	var bob = hover*(.073*breath+.021*sin(t*3.1))-.057*up_load*airborne+.039*air_drift*prone
	bob+=hover*(-.13*aura.gather+.12*aura.release)
	var settle = .148*readiness-.044*launch.load+.026*landing_weight
	var offset = Vector3(.075*hover*balance+.032*air_drift,bob-settle,-.085*readiness+.034*hover*cos(1.59*t))
	offset.x+=gait.sway*contact
	offset.y+=gait.bob*contact
	offset.y-=.023*suit.brace*(1.-grounded)
	offset.x+=.018*suit.brace*(1.-grounded)
	offset.x+=.027*launch.load*launch.support_side
	offset.y+=.061*launch.extension
	offset.z+=.029*launch.load+.048*launch.extension*(1.-launch.running)
	# Keep the torso's transition independent of ground contact. Once
	# released, neither boot can pull the pelvis back down to the road.
	var foot_contact=0. if launch.age<.54 else contact
	offset=gait.fit_pelvis(direction,body_basis,offset,foot_contact)
	if on_land:launch.exit_offset=offset
	elif launch.age<launch.BLEND_TIME:
		offset=launch.exit_offset.lerp(offset,smoothstep(0.,launch.BLEND_TIME,launch.age))
	if publish:
		hero.transform=Transform3D(body_basis,pos-body_basis*Vector3(0,1.04,0)+direction*offset)
	var twist = twist_back-.14*chest_turn+.055*air_drift+.075*hover*balance
	twist-=2.05*gait.hip_twist*contact
	twist=lerpf(twist,gait.chest_yaw-gait.hip_twist-.14*chest_turn,grounded*gait.run)
	var arch = -.23*prone+.052*breath+.046*drive+.76*curve
	arch+=hover*(.28*aura.gather-.17*aura.release)
	arch+=spring("brace",(.16*powers.windup-.13*powers.recoil)*hover,4.1,dt)
	arch += .47*readiness+.18*anticipation-.18*push-.055*flare
	arch-=.09*launch.drive*(1.-launch.running)
	twist+=.077*launch.support_side*(launch.load-launch.drive)
	var ground_lean=(.055+(.177+gait.chest_pitch)*gait.run+.117*gait.load)*grounded-.075*gait.stop*contact
	arch+=ground_lean
	var standing=1.-grounded
	arch+=(.102*suit.brace-.069*suit.release)*standing
	twist+=(.143*suit.brace-.04*suit.release)*standing
	var lateral = -1.32*gait.roll_hips*contact-.11*hover*balance-.093*roll-.066*air_drift+.79*gait.sway*contact-.13*grounded*chest_turn
	lateral+=gait.chest_roll*grounded*gait.run
	var waist = spring("waist",arch*.47,1.99,dt,.82)
	bend("Spine",waist,twist*.42,lateral*.61)
	bend("Chest",arch-waist,twist*.58,lateral*.39)
	var sight = clampf(-rib_pitch*.69-tilt*prone*.58-.48*lift-.44*readiness-.17*anticipation,-1.03,.53)
	sight-=.82*ground_lean
	sight-=.26*launch.look
	sight+=(.328*suit.brace-.073*suit.release)*(.18+.82*standing)
	sight+=hover*(.32*aura.gather-.26*aura.release)
	var glance = -.49*gaze+.10*sin(.84*t)*hover-(twist-twist_back)*.71
	bend("Neck",sight*.42,glance*.4,.14*roll-.34*lateral)
	bend("Head",sight*.58+.016*breath,glance*.6,.22*roll-.4*lateral)
	for side in [1.,-1.]:
		var suffix = "L" if side>0 else "R"
		var cycle = .67*sin(t*1.68+side*1.17)+.33*sin(t*2.91+side*.76)
		pose_arm(dt,suffix,side,hover,dive,cycle,up_load)
		pose_leg(dt,suffix,side,hover,cycle,up_load)
		gait.solve(suffix,foot_contact)
	if publish:launch.blend_legs(rig)
	if publish:suit.touch_pose()
	animate_cape(dt,hover,drive)

func pose_arm(dt,suffix,side,hover,dive,cycle,up_load):
	# Both arms sweep forward on the same beat. A slight difference in
	# shoulder timing and elbow bend keeps them from moving in lockstep.
	var reach = clampf(extension,0.,1.)
	var passing = sin(PI*reach)
	var outside = maxf(0.,side*roll)
	var inside = maxf(0.,-side*roll)
	var relax = (1.-.58*surge)*(1.-landing_weight*.68)
	var drift = (.16*cycle+.085*balance*side+.045*air_drift)*relax
	var hang = .24+.13*hover*side+drift-.16*readiness-.19*up_load
	hang += hover*(-.37*glide+.14*outside-.15*inside)
	var forward = 2.935+.043*cycle-.07*outside+.044*air_drift+.018*side
	var stride=gait.weight*landing_weight
	var pump=-cos(TAU*gait.phase+.42-.19*gait.run)*side
	var arm_swing=lerpf(.135+.435*pump,.596+.972*pump,gait.run)+.038*side+.032*cycle
	hang=lerpf(hang,arm_swing,stride)
	var lead=side*launch.support_side
	hang-=(.49+.08*lead)*launch.sweep
	hang+=(.36+.32*lead)*launch.drive*(1.-stride)
	var aim = lerpf(hang,forward,reach)
	aim += .31*flare+.18*anticipation+.12*push
	# Curl the arms inward, then drive both elbows back on release.
	# During boost or a targeted attack, keep the player's hands on target.
	var gather=aura.gather*(1.-prone)
	var unleash=aura.release*(1.-prone)
	aim=lerpf(aim,1.31+side*.11,gather)-.36*unleash
	# Hands gather in front of the chest before the release. Compensate for
	# the spine's tilt so the attack can also be performed during BOOST.
	var strike=1.54+lean*.89+.035*cycle-.12*powers.recoil
	var open=.0
	var elbow=.42
	match powers.mode:
		"metal":
			strike+=.16*side*(1.-powers.thrust)
			open=lerpf(.95,.12,powers.thrust)
			elbow=lerpf(.86,.34,powers.thrust)
		"solar":
			strike+=powers.ray_direction.y*.56
			open=-.18+.04*side-.58*side*powers.ray_direction.dot(powers.right)
			elbow=.34+1.23*powers.windup+.23*powers.recoil
		"arcane":
			strike+=.14*sin(16.*powers.age)*side
			open=lerpf(-.28,1.04,powers.thrust)
			elbow=.78+.33*powers.windup
	if powers.mode!="":aim=clampf(strike-.33*powers.windup,0.,3.05)
	# Use the actual hand arc to time elbow flexion; a delayed, independent
	# elbow target used to leave a second visible unfolding motion.
	var touch=suit.reach if side<0. else 0.
	aim=lerpf(aim,1.025,touch)
	aim-=suit.release*(.29+.05*side)*(1.-stride)
	var attacking = aim>channels.get("sweep"+suffix,aim)
	var wave_hz = lerpf(3.16 if attacking else 1.64,5.1+gait.run*1.6,stride)-.065*side
	wave_hz=lerpf(wave_hz,4.85,maxf(launch.sweep,launch.drive)*(1.-stride))
	var angle = spring("sweep"+suffix,aim,lerpf(wave_hz,6.,touch),dt,.99)
	var arm_phase = smoothstep(.17,2.90,angle)
	var transit = sin(PI*arm_phase)
	var wide = .18+.17*hover+.33*outside+.10*inside+.094*cycle*relax
	wide += .08*absf(glide)*hover+.48*flare+.38*dive+.18*readiness+.21*anticipation
	wide = lerpf(wide,.108+.072*outside+.035*cycle,reach)+.105*passing+.088*transit+.86*push
	wide=lerpf(wide,-.26,gather)+.56*unleash+.065*aura.level*hover
	wide=lerpf(wide,.125+.023*gait.run-.155*pump-.053*gait.run,stride)
	if powers.mode!="":wide=open
	wide+=suit.release*(.205+.044*side)*(1.-stride)
	var spread = spring("span"+suffix,lerpf(wide,-.51,touch),3.29-.11*side+2.9*touch,dt,.88)
	var flex = .80+.22*hover+.23*cycle*relax+.19*side*balance*hover
	flex += .34*flare+.28*readiness+.29*inside-.25*glide*hover
	flex = lerpf(flex,.39+.083*cycle+.035*side,reach)+.56*passing+.20*transit
	flex=lerpf(flex,1.78,gather)-.25*unleash
	flex=lerpf(flex,lerpf(.50+.148*pump,1.46+.33*pump,gait.run),stride)
	flex+=(.30+.24*lead)*launch.drive*(1.-stride)*(1.-reach)-.40*launch.sweep
	if powers.mode!="":flex=elbow
	var fold = spring("elbow"+suffix,lerpf(flex,1.94,touch),4.16-.16*side+2.*touch,dt,.94)
	var swivel = spring("elbow_out"+suffix,.42+.14*cycle+.21*outside-.27*reach,2.55,dt)
	var shoulder = spring("scapula"+suffix,.082*stride*pump+.16*reach+.086*passing+.085*push+.039*cycle,3.92,dt)
	bend("Clavicle"+suffix,-.067*push,-side*(.14*reach-.09*flare+.046*cycle+.173*stride*pump),side*shoulder)
	if publish:arms[suffix].solve(angle,spread,swivel,fold)
	# Use the recorded shoulder and elbow together so the hands cross
	# at the correct time. Blending leaves attacks free to take priority.
	var running=stride*gait.run*(1.-touch)*(1.-casting)*(1.-aura.gather)*(1.-aura.release)*(1.-push)
	if publish and running>.001:
		var action=gait.Track.at(gait.Track.ARM,gait.motion+(12. if side>0. else 0.))
		arms[suffix].stride_pose(action,running,side)
	var lag = clampf(rates["sweep"+suffix],-5.,5.)
	var hand = spring("hand"+suffix,.14*cycle*relax+.19*flare+.27*push-.09*reach+.038*lag,2.6,dt,.84)
	bend("Wrist"+suffix,hand-.23*casting+.088*stride,side*(.09+.13*drift+.31*casting+.23*stride),-side*(.084*hover+.058*cycle))

func pose_leg(dt,suffix,side,hover,cycle,up_load):
	# The hip responds first. The shin and foot follow at successively lower
	# frequencies. The forward knee is staggered, not mirrored by the other.
	var loaded = maxf(0.,-roll*side)
	var bend = .295+.162*side+.094*cycle+.082*balance*side
	var loose = .192+.087*side+.075*cycle+.052*air_drift*side
	var fold = hover*bend+prone*loose*(1.-.38*surge)
	fold+=hover*(.12*casting+.17*powers.recoil)
	fold=lerpf(fold+.35*hover*aura.gather,.17+side*.08,hover*aura.release)
	fold += .25*loaded+.39*flare+.22*anticipation+.18*absf(leg_delay)+.12*maxf(0.,up_load)
	var thigh_aim = -.76*fold+.16*prone+.56*leg_delay-.21*flare+.09*side*hover*cycle+.17*hover*glide
	var leading=side!=launch.support_side
	thigh_aim+=(-.45 if leading else .22)*launch.drive
	fold+=(.56 if leading else .07)*launch.drive
	var thigh = spring("thigh"+suffix,thigh_aim,2.62+side*.24,dt,.84)
	var knee = spring("knee"+suffix,clampf(fold,.07,1.54),2.01+side*.18,dt,.74)
	var toe = .58*prone+.21*hover+.21*leg_delay-.24*anticipation+.15*cycle+.057*air_drift
	toe+=.52*launch.drive
	var foot = spring("ankle"+suffix,toe,1.48+side*.09,dt,.71)
	var out = -.098*side*prone+.078*roll+.056*cycle+.035*balance
	bend("Thigh"+suffix,thigh,side*(.08*hover+.057*cycle),out)
	bend("Knee"+suffix,knee)
	bend("Foot"+suffix,foot,0.,side*.063*cycle)

func animate_cape(dt,hover,drive):
	# A damped travelling bend travels along the fabric. The outside edge
	# catches more air during a turn. Damp the hem near the ground.
	var slipstream=smoothstep(.6,20.,Vector2(velocity.x,velocity.z).length())*hover
	slipstream+=gait.weight*landing_weight*(.36+.56*gait.run)
	slipstream+=.39*launch.drive
	# Keep a running fold after the shoulders stop, with more freedom
	# towards the outer edges of the hem.
	var draft=spring("wake",slipstream,1.89,dt,.78)
	var impulse=clampf(.14*hover+.22*prone+.11*drive+.31*flare+.35*push+.25*readiness-.057*bend_rate+.50*draft,.08,1.12)
	var billow=spring("cloth",impulse+.14*casting+.23*powers.recoil+.36*aura.release+.08*aura.level,2.,dt,.74)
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
			var amplitude=(.050+.083*prone+.024*surge+.063*slipstream)*(.29+u)
			var load=clampf(roll*side,-.8,.8)
			var fold=draft*landing_weight*u*(.29*sin(1.47*wind_phase-1.6*i+.59*side)+.125*side*sin(wind_phase*.78-i*.54))
			var target=billow*(1.-.63*u)+amplitude*ripple+.105*load*u+fold
			target+=.087*side*sin(t*2.7-u*3.)*hover+.18*push*sin(u*PI)
			target+=.078*u*air_drift-.092*u*bend_rate+.16*readiness*u
			if suit.changing:
				var unfurl=suit.clock-.50-.37*u-.031*side
				target+=(.61-.36*draft)*smoothstep(0.,.203,unfurl)*(1.-smoothstep(.21,.56,unfurl))
			var pitch=spring(key,clampf(target+.56*draft*u,-.08,1.18),3.7-u*1.72,dt,.74)
			var yaw=(.13*turn+.055*fold+.025*roll_speed+.068*balance)*u+.053*sin(phase*.75)*u
			var bank=(-.22*roll-.068*roll_speed-.094*air_drift)*u+.036*cos(phase)*u
			bend(key,pitch-parent_pitch,yaw-parent_yaw,bank-parent_roll)
			parent_pitch=pitch
			parent_yaw=yaw
			parent_roll=bank

func chase(dt):
	# A world-space orbit only changes in response to touch / manual reset.
	# Follow translation independently. Terrain avoidance never tilts the lens.
	var focus=suit.focus*(1.-gait.weight)*maxf(0.,1.-absf(hud.orbit.y)*2.)
	cam_pull=spring("dolly",-.60*prone+.38*casting+.16*push-.973*focus,2.4,dt)
	var lens=spring("lens",50.+prone*4.+surge*6.,2.05,dt)
	var lag=spring("launch_lag",.026*launch.load+.145*launch.drive,2.7,dt)
	if not publish:return
	var view=Basis(Vector3.UP,hud.orbit.x)*Basis(Vector3.RIGHT,-(.16+hud.orbit.y))
	var center=pos+Vector3.UP*(.13-lag)
	var pivot=center+view.x*.44
	if world.city.near(pivot) and world.city.roof(pivot,.095)>pivot.y:
		pivot=center
	var distance=4.18+cam_pull
	# Bracket the first obstruction. Refine the contact within that segment
	# and let the camera return smoothly as soon as the path opens.
	var last=0.
	for i in range(1,9):
		var next=distance*i/8.
		var spot=pivot+view.z*next
		if camera_blocked(spot):
			for n in 6:
				var mid=.5*(last+next)
				if camera_blocked(pivot+view.z*mid):next=mid
				else:last=mid
			distance=maxf(.19 if world.city.near(spot) else 1.34,last)
			break
		last=next
	camera_reach=minf(distance,lerpf(camera_reach,distance,1.-exp(-8.*frame_time)))
	distance=camera_reach
	frame_time=0.
	camera.basis=view
	camera.position=pivot+view.z*distance
	camera.position.y=maxf(camera.position.y,world.ground(camera.position)+.22)
	camera.fov=lens

func camera_blocked(at:Vector3)->bool:
	if world.city.near(at):
		return at.y<world.city.roof(at,.108)+.22 or at.y<world.city.ORIGIN.y+.35
	return at.y<world.ground(at)+.24

func _exit_tree():
	wind.stop()
	boom.stop()
	liftoff.stop()
