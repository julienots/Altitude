extends SceneTree
var g
var failures=0

func _initialize():
	g=load("res://main.tscn").instantiate()
	g.downtown=false
	g.start_armored=true
	root.add_child(g)
	run.call_deferred()

func verify(condition,message):
	if not condition:
		failures+=1
		printerr("FAIL ",message)
	else:print("OK ",message)

func touch(id,where,pressed=true):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=where
	e.pressed=pressed
	g.hud._input(e)

func advance(n):
	for i in n:g.step(1./60.)

func run():
	g.set_process(false)
	var hud=g.hud
	var c=hud.centers()
	verify(g.rig.get_bone_count()==40,"40 joints")
	g.on_land=false
	g.pos=Vector3(0.,46.,15.)
	advance(305)
	verify(g.velocity.length()<.05,"hover")
	touch(0,Vector2(156,534))
	var drag=InputEventScreenDrag.new()
	drag.index=0
	drag.position=Vector2(195,434)
	hud._input(drag)
	touch(1,c.boost)
	touch(2,c.up)
	advance(5)
	verify(g.gaze>g.chest_turn and g.chest_turn>g.turn,"look precedes shoulder and yaw")
	advance(75)
	var first_heading=g.heading
	advance(30)
	verify(absf(angle_difference(first_heading,g.heading))<.001,"a held stick stops turning at the desired heading")
	drag.position=Vector2(235,545)
	hud._input(drag)
	advance(14)
	verify(absf(g.roll)>.16 and absf(g.leg_delay)<.6,"bank follows a change of heading")
	advance(26)
	verify(absf(g.channels.Left5-g.channels.Right5)>.01,"independent cape edges")
	verify(g.velocity.length()>85 and g.pos.y>90 and g.heading<-.6,"climb + turn + boost")
	touch(3,c.power)
	advance(12)
	verify(g.wave.visible and g.radius>5,"pulse")
	touch(3,c.power,false)
	touch(3,c.power)
	advance(1)
	verify(g.since>.15,"cooldown")
	hud.clear_input()
	advance(28)
	verify(g.brake>.28 and g.velocity.length()>10.,"gradual deceleration")
	advance(182)
	verify(g.velocity.length()<.05 and g.prone<.02 and not g.wave.visible,"braking")
	touch(2,c.up)
	advance(1500)
	verify(g.pos.y==450.,"ceiling")
	hud.clear_input()
	for x in range(-400,401,12):
		g.pos=Vector3(x,110,40)
		if g.world.ground(g.pos)>4:break
	touch(0,c.down)
	advance(600)
	verify(g.on_land and absf(g.pos.y-g.world.ground(g.pos)-1.05)<.01,"landing")
	hud.clear_input()
	touch(0,c.up)
	var start=g.pos.y
	advance(13)
	verify(g.readiness>.32 and absf(g.pos.y-start)<.001,"grounded pre-launch crouch")
	advance(27)
	verify(not g.on_land and g.pos.y>g.world.ground(g.pos)+4,"relaunch")
	hud.clear_input()
	touch(1,c.boost)
	var safe=true
	for i in 4200:
		if i%150==0:hud.stick=Vector2(sin(i*.001)*.5,-1.)
		g.step(1./45.)
		if not g.pos.is_finite() or g.pos.y<g.world.ground(g.pos)+1.04 or not g.camera.transform.is_finite():safe=false
	verify(safe,"extended terrain flight")
	hud.clear_input()
	g.pos=Vector3(-376.,40.,148.)
	g.velocity=Vector3.ZERO
	g.inertia=Vector3.ZERO
	g.heading=0.
	touch(0,c.down)
	advance(220)
	var foot_error=0.
	for foot in ["FootL","FootR"]:
		var ankle=g.rig.global_transform*g.rig.get_bone_global_pose(g.bones[foot]).origin
		foot_error=maxf(foot_error,absf(ankle.y-.125-g.world.ground(ankle)))
	verify(foot_error<.04,"ankle height on test landing")
	hud.clear_input()
	touch(1,c.boost)
	var biggest_step=0.
	for i in 30:
		var y=g.pos.y
		advance(1)
		biggest_step=maxf(biggest_step,g.pos.y-y)
	verify(biggest_step<.21,"continuous ground clearance on launch")
	hud.clear_input()
	for i in 200:
		hud.stick=Vector2(1. if i%20<10 else -1.,-1.)
		g.step(.055)
		for j in g.rig.get_bone_count():
			var q=g.rig.get_bone_pose_rotation(j)
			if not q.is_finite() or not q.is_normalized():safe=false
	verify(safe,"finite normalized rotations on interrupted turns")
	check_soft_motion()
	quit(failures)

func check_soft_motion():
	# Sample the actual rotations under steady input, after the transition.
	# Check both the offset between limbs and the rate of change on release.
	g.hud.clear_input()
	g.pos = Vector3(0.,250.,0.)
	g.velocity = Vector3.ZERO
	g.inertia = Vector3.ZERO
	g.heading = 0.
	advance(270)
	var joints = ["ArmL","ArmR","ElbowR","KneeL","KneeR","FootR"]
	var before = {}
	var peak_brake = 0.
	var smallest_bend = PI
	var asymmetry = 0.
	for mode in ["glide","boost","brake"]:
		if mode=="glide": g.hud.stick=Vector2.UP
		if mode=="boost": touch(1,g.hud.centers().boost)
		if mode=="brake": g.hud.clear_input()
		var reference = {}
		var variation = {}
		for i in 270:
			advance(1)
			for name in joints:
				var q = g.rig.get_bone_pose_rotation(g.bones[name])
				if mode=="brake" and name.begins_with("Arm"):
					peak_brake = maxf(peak_brake,60.*q.angle_to(before[name]))
				before[name] = q
				if i==120: reference[name] = q
				if i>=120:
					var change = reference[name].angle_to(q)
					variation[name] = maxf(variation.get(name,0.),change)
			if mode!="brake" and i>=120:
				var a = g.rig.get_bone_global_pose(g.bones.ArmR).origin
				var b = g.rig.get_bone_global_pose(g.bones.ElbowR).origin
				var c = g.rig.get_bone_global_pose(g.bones.WristR).origin
				smallest_bend = minf(smallest_bend,(b-a).angle_to(c-b))
				asymmetry += absf(g.channels.kneeL-g.channels.kneeR)
		if mode!="brake":
			verify(variation.values().min()>deg_to_rad(2.) and variation.values().max()<deg_to_rad(32.),mode+" retains small joint movements")
	verify(smallest_bend>.24,"elbow remains slightly bent")
	verify(asymmetry/300.>.14,"staggered knee flexion")
	verify(peak_brake>0. and peak_brake<8.,"controlled arm speed while braking")
