extends "res://actor.gd"
var camera=Camera3D.new()
var wave=MeshInstance3D.new()
var energy=ShaderMaterial.new()
var flash=OmniLight3D.new()
var wind=AudioStreamPlayer.new()
var boom=AudioStreamPlayer.new()
var liftoff=AudioStreamPlayer.new()
@export var downtown=true
var steering_speed=0.
var camera_reach=4.18
var radius=0.
var since=4.
var takeoff=0.
var android=OS.get_name()=="Android"
var frame_budget=preload("res://frame_budget.gd").new()
@export var start_armored=false

func _init():
	world=preload("res://world.gd").new()
	hud=preload("res://hud.gd").new()
	powers=preload("res://powers.gd").new()
	suit=preload("res://suit.gd").new()
	aura=preload("res://awakening.gd").new()

func _ready():
	if android:
		frame_budget.configure(get_viewport(),world.sun,DisplayServer.window_get_size().y)
		Engine.max_fps=60
	add_child(world)
	bind_actor()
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
		hud.orbit.y=-.16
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
	update_body(dt,sprint,cruise,blend,forward)
	world.city.tick(dt,pos,world.detail,publish)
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

func chase(dt):
	# A world-space orbit only changes in response to touch / manual reset.
	# Follow translation independently. Terrain avoidance never tilts the lens.
	var focus=suit.focus*(1.-gait.weight)*maxf(0.,1.-absf(hud.orbit.y)*2.)
	cam_pull=spring("dolly",-.20*prone+.16*casting+.09*push-.38*focus,2.4,dt)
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
