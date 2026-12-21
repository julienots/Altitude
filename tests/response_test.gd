extends SceneTree
# Time from BOOST input to actual wrist positions in chest space. This
# deliberately measures the posed skeleton rather than a blend parameter.
var failures=0

func _initialize():
	run.call_deferred()

func verify(ok,label):
	if ok: print("OK ",label)
	else:
		printerr("FAIL ",label)
		failures+=1

func wrist(g,side):
	var shoulder=g.rig.get_bone_global_pose(g.bones["Arm"+side]).origin
	var hand=g.rig.get_bone_global_pose(g.bones["Wrist"+side]).origin
	var chest=g.rig.get_bone_global_pose(g.bones.Chest).basis
	return chest.transposed()*(hand-shoulder)

func measure(g,side,rate,times):
	var mode="BOOST "+side+" "+rate
	g.hud.clear_input()
	g.pos=Vector3(0.,126.,15.)
	g.velocity=Vector3.ZERO
	g.inertia=Vector3.ZERO
	g.heading=0.
	for i in 200:g.step(1./60.)
	g.hud.fingers[0]="boost"
	var start=wrist(g,side)
	var previous=start
	var elapsed=0.
	var onset=0.
	var horizontal=0.
	var full=0.
	var peak=0.
	var backtrack=0.
	var frame=0
	while elapsed<1.6:
		var dt=times[frame%times.size()]
		frame+=1
		elapsed+=dt
		g._process(dt)
		var p=wrist(g,side)
		if onset==0. and p.distance_to(start)>=.05:onset=elapsed
		if horizontal==0. and p.y>=0.:horizontal=elapsed
		if full==0. and p.y>=.45:full=elapsed
		if full==0.:backtrack=maxf(backtrack,previous.y-p.y)
		peak=maxf(peak,p.distance_to(previous)/dt)
		previous=p
	print("%s  onset, level, +45cm [ms]: %d, %d, %d; peak %.2f m/s" % [mode,roundi(onset*1000),roundi(horizontal*1000),roundi(full*1000),peak])
	verify(onset>0. and onset<.14 and horizontal>onset and horizontal<.28 and full>horizontal and full<.5,mode+" response")
	verify(backtrack<.015 and peak<9.,mode+" continuous arc")
	# Check the rendered root and the skinned hand in world space. A local
	# wrist measurement alone cannot detect an upright or reversed hero.
	var torso_axis=g.hero.global_basis.y
	var fist=g.rig.global_transform*g.rig.get_bone_global_pose(g.bones["Wrist"+side]).origin
	var hip=g.rig.global_transform*g.rig.get_bone_global_pose(g.bones.Hips).origin
	var direction=g.velocity.normalized()
	verify(torso_axis.dot(direction)>.92 and (fist-hip).dot(direction)>.92,mode+" visible body and hand align with travel")
	return full

func run():
	var g=load("res://main.tscn").instantiate()
	g.downtown=false
	g.start_armored=true
	root.add_child(g)
	g.set_process(false)
	g.on_land=false
	for side in ["R","L"]:
		var a=measure(g,side,"60 Hz",[1./60.])
		var b=measure(g,side,"30 Hz",[1./30.])
		var c=measure(g,side,"variable",[.012,.024,.016,.018,.035,.013])
		verify(maxf(absf(a-b),absf(a-c))<=.04,"frame pacing does not change the reach by more than 40 ms")
		g.hud.clear_input()
		for i in 180:g.step(1./60.)
		var prev=wrist(g,side)
		var peak=0.
		for i in 240:
			if i%24<10:g.hud.fingers[0]="boost"
			else:g.hud.fingers.erase(0)
			g.step(1./60.)
			var current=wrist(g,side)
			peak=maxf(peak,current.distance_to(prev)*60.)
			prev=current
		verify(peak<9. and is_finite(peak),side+" interrupted boosts without wrist jumps")
	check_glide(g)
	check_budget(g)
	check_sectors(g)
	quit(failures)

func upright(g,min_up):
	return g.hero.global_basis.y.y>min_up and wrist(g,"L").y<-.18 and wrist(g,"R").y<-.18

func check_glide(g):
	g.hud.clear_input()
	g.pos=Vector3(0.,200.,15.)
	g.velocity=Vector3.ZERO
	g.inertia=Vector3.ZERO
	g.heading=0.
	for i in 140:g.step(1./60.)
	g.hud.stick=Vector2(0.,-.25)
	for i in 150:g.step(1./60.)
	verify(g.velocity.length()>.3 and g.velocity.length()<1.6 and upright(g,.988),"small movements keep the hover pose")
	var ok=true
	for axis in [Vector2.UP,Vector2.DOWN,Vector2.ZERO,Vector2.UP]:
		g.hud.stick=axis
		for i in 120:
			g.step(1./60.)
			if not upright(g,.93):ok=false
	verify(ok,"full stick and reversal keep both hands low and body upright")
	for vertical in ["up","down"]:
		g.hud.stick=Vector2.ZERO
		g.hud.fingers[1]=vertical
		for i in 120:g.step(1./60.)
		verify(upright(g,.96),vertical+" in hover posture")
	g.hud.clear_input()
	g.hud.stick=Vector2.UP
	for i in 150:g.step(1./60.)
	g.hud.fingers[2]="boost"
	for i in 120:
		g.step(1./60.)
		if i==23:
			verify(wrist(g,"L").y>.45 and wrist(g,"R").y>.45,"both arms reach together from cruise in 400 ms")
	var hand_l=g.rig.global_transform*g.rig.get_bone_global_pose(g.bones.WristL).origin
	var hand_r=g.rig.global_transform*g.rig.get_bone_global_pose(g.bones.WristR).origin
	var advance=g.velocity.normalized()
	verify((hand_l-g.pos).dot(advance)>.95 and (hand_r-g.pos).dot(advance)>.95 and hand_l.distance_to(hand_r)>.25,"both hands extended ahead and separated")
	g.hud.fingers.erase(2)
	for i in 30:g.step(1./60.)
	verify(g.velocity.length()>30. and g.hero.global_basis.y.y>.92,"release rights torso even while coasting at speed")
	for i in 30:g.step(1./60.)
	verify(upright(g,.93),"both arms return on BOOST release with joystick held")
	for i in 120:g.step(1./60.)
	verify(upright(g,.96) and absf(g.velocity.length()-14.)<.1,"stable upright cruise after deceleration")

func check_budget(g):
	var policy=g.frame_budget
	policy.configure(g.get_viewport(),g.world.sun,1080)
	var base=g.get_viewport().scaling_3d_scale
	var hud_size=g.hud.size
	for i in 200: policy.sample(.095 if i==118 else 1./60.)
	verify(policy.level==0,"single spike does not change rendering quality")
	for i in 260:policy.sample(1./30.)
	verify(policy.level==2 and g.get_viewport().scaling_3d_scale<base and not g.world.sun.shadow_enabled,"sustained slow frames reduce 3D load")
	g.world.set_detail(policy.level)
	verify(g.world.foliage.size()>1 and g.world.foliage.all(func(mesh):return mesh.visible_instance_count>0 and mesh.visible_instance_count<=ceili(mesh.instance_count*.37)),"trim grass and tree density on slow devices")
	verify(hud_size==g.hud.size,"unchanged HUD coordinates")
	for i in 600:policy.sample(1./60.)
	verify(policy.level==2,"no immediate rebound in rendering cost")
	for i in 2700:policy.sample(1./60.)
	g.world.set_detail(policy.level)
	verify(g.world.foliage.all(func(mesh):return mesh.visible_instance_count==mesh.instance_count),"restore full foliage")
	verify(policy.level==0 and g.world.sun.shadow_enabled,"recovery after sustained headroom")

func check_sectors(g):
	var world=g.world
	var valid=true
	for center in [Vector3.ZERO,Vector3(960.,0.,0.),Vector3(2500.,0.,-1800.),Vector3(-4800.,0.,880.)]:
		world.follow(center)
		var unique={}
		for tile in world.tiles:
			var id=Vector2i(roundi(tile.position.x/world.SIDE),roundi(tile.position.z/world.SIDE))
			if abs(id.x-roundi(center.x/world.SIDE))>1 or abs(id.y-roundi(center.z/world.SIDE))>1:valid=false
			unique[[id,tile.mesh]]=true
		if unique.size()!=world.tiles.size():valid=false
	verify(valid,"sectors repeat without duplicate placements")
