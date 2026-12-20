extends SceneTree
# Time from stick input to actual wrist positions in chest space. This
# deliberately measures the posed skeleton rather than a blend parameter.
var failures=0

func _initialize():
	run.call_deferred()

func verify(ok,label):
	if ok: print("OK ",label)
	else:
		printerr("FAIL ",label)
		failures+=1

func wrist(g):
	var shoulder=g.rig.get_bone_global_pose(g.bones.ArmR).origin
	var hand=g.rig.get_bone_global_pose(g.bones.WristR).origin
	var chest=g.rig.get_bone_global_pose(g.bones.Chest).basis
	return chest.transposed()*(hand-shoulder)

func measure(g,mode,times):
	g.hud.clear_input()
	g.pos=Vector3(0.,126.,15.)
	g.velocity=Vector3.ZERO
	g.inertia=Vector3.ZERO
	g.heading=0.
	for i in 200:g.step(1./60.)
	if mode=="up":g.hud.fingers[0]="up"
	elif mode=="boost":g.hud.fingers[0]="boost"
	else:g.hud.stick=Vector2.UP
	var start=wrist(g)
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
		var p=wrist(g)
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
	var fist=g.rig.global_transform*g.rig.get_bone_global_pose(g.bones.WristR).origin
	var hip=g.rig.global_transform*g.rig.get_bone_global_pose(g.bones.Hips).origin
	var direction=g.velocity.normalized()
	verify(torso_axis.dot(direction)>.92 and (fist-hip).dot(direction)>.92,mode+" visible body and hand align with travel")
	return full

func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	var a=measure(g,"60 Hz",[1./60.])
	var b=measure(g,"30 Hz",[1./30.])
	var c=measure(g,"variable",[.012,.024,.016,.018,.035,.013])
	verify(maxf(absf(a-b),absf(a-c))<=.04,"frame pacing does not change the reach by more than 40 ms")
	measure(g,"up",[1./60.])
	measure(g,"boost",[1./60.])
	g.hud.clear_input()
	for i in 180:g.step(1./60.)
	var prev=wrist(g)
	var peak=0.
	for i in 240:
		g.hud.stick=Vector2.UP if (i%24)<10 else Vector2.ZERO
		g.step(1./60.)
		var current=wrist(g)
		peak=maxf(peak,current.distance_to(prev)*60.)
		prev=current
	verify(peak<9. and is_finite(peak),"repeated direction changes without wrist jumps")
	check_budget(g)
	check_sectors(g)
	quit(failures)

func check_budget(g):
	var policy=g.frame_budget
	policy.configure(g.get_viewport(),g.world.sun,1080)
	var base=g.get_viewport().scaling_3d_scale
	var hud_size=g.hud.size
	for i in 200: policy.sample(.095 if i==118 else 1./60.)
	verify(policy.level==0,"single spike does not change rendering quality")
	for i in 260:policy.sample(1./30.)
	verify(policy.level==2 and g.get_viewport().scaling_3d_scale<base and not g.world.sun.shadow_enabled,"sustained slow frames reduce 3D load")
	verify(hud_size==g.hud.size,"unchanged HUD coordinates")
	for i in 600:policy.sample(1./60.)
	verify(policy.level==2,"no immediate rebound in rendering cost")
	for i in 2700:policy.sample(1./60.)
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
