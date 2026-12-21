extends SceneTree
# Measure the GLB in world space. A smooth velocity variable alone cannot
# reveal a snap when foot IK releases the pelvis.
var g
var failures=0

func _initialize():
	g=load("res://main.tscn").instantiate()
	g.start_armored=true
	root.add_child(g)
	check.call_deferred()

func verify(ok,label):
	if ok:print("OK ",label)
	else:
		printerr("FAIL ",label)
		failures+=1

func joint(key):
	return g.rig.global_transform*g.rig.get_bone_global_pose(g.bones[key])

func bend(side):
	var k=joint("Knee"+side).origin
	return rad_to_deg((k-joint("Thigh"+side).origin).angle_to(joint("Foot"+side).origin-k))

func prepare(amount):
	g.hud.clear_input()
	g.on_land=true
	g.pos=g.world.city.SPAWN
	g.pos.y=g.world.ground(g.pos)+1.05
	g.heading=0.
	g.velocity=Vector3.ZERO
	g.inertia=Vector3.ZERO
	g.hud.stick=Vector2.UP*amount
	for i in 72:g._process(1./60.)

func standing(fps,action):
	prepare(0.)
	var view=g.camera.basis
	var start=g.pos.y
	var hip=joint("Hips").origin.y
	var original=hip
	var low=hip
	var toe=Vector3(0.,-.125,.174)
	var anchor=joint("FootR")*toe
	var slip=0.
	var max_knee=0.
	var last_speed=0.
	var peak=0.
	var raised=0.
	var t=0.
	var departure=0.
	var camera_ok=true
	var stagger=0.
	var fixed=true
	g.hud.fingers[0]=action
	for i in fps:
		var dt=1./fps
		g._process(dt)
		t+=dt
		var height=joint("Hips").origin.y
		var speed=(height-hip)/dt
		hip=height
		if g.on_land:
			fixed=fixed and absf(g.pos.y-start)<.001
			low=minf(low,hip)
			max_knee=maxf(max_knee,maxf(bend("L"),bend("R")))
			slip=maxf(slip,(joint("FootR")*toe).distance_to(anchor))
			raised=maxf(raised,joint("FootR").origin.y-anchor.y-.125)
			stagger=maxf(stagger,joint("FootL").origin.y-joint("FootR").origin.y)
			last_speed=speed
		elif departure==0.:departure=t-g.launch.age
		if t<.41:peak=maxf(peak,absf(speed))
		camera_ok=camera_ok and view.is_equal_approx(g.camera.basis)
	var label="%s at %s Hz "%[action,fps]
	print(label,"dip=",original-low," knee=",max_knee," toe slip=",slip," last speed=",last_speed," max speed=",peak," stagger=",stagger)
	verify(fixed and original-low>.075 and original-low<.13 and max_knee<61.,label+"controlled dip")
	verify(slip<.005 and raised>.045 and stagger>.026,label+"planted toe, raised heel, free leg leads")
	verify(last_speed>1.3 and peak<8. and absf(departure-.268)<.0001,label+"hips rise before continuous liftoff")
	verify(camera_ok and g.pos.y>start+3.,label+"manual camera and clearance")
	verify(g.prone>.9 if action=="boost" else g.prone<.01,label+"only BOOST commits to horizontal flight")

func moving(amount):
	var accurate=true
	var min_speed=INF
	var lowest_exit=INF
	var peak=0.
	var sides={}
	for phase in 10:
		prepare(amount)
		g.gait.phase=phase*.1
		for i in 10:g._process(1./60.)
		g.hud.fingers[0]="up" if phase%2==0 else "boost"
		var prev=joint("Hips").origin.y
		var elapsed=0.
		while g.on_land and elapsed<.45:
			var dt=[.014,.036,.021,.022][phase%4]
			g._process(dt)
			elapsed+=dt
			min_speed=minf(min_speed,-g.velocity.z)
			var hip=joint("Hips").origin.y
			var speed=(hip-prev)/dt
			peak=maxf(peak,absf(speed))
			if not g.on_land:lowest_exit=minf(lowest_exit,speed)
			prev=hip
		sides[g.launch.support_side]=true
		accurate=accurate and not g.on_land and elapsed<.38
		for i in 50:g._process(.02)
	var label="run" if amount==1. else "walk"
	print(label," forward=",min_speed," exit=",lowest_exit," peak=",peak)
	verify(accurate and sides.size()==2,label+" launches off either foot at uneven frame times")
	verify(min_speed>=g.ground_speed(g.stick_amount(Vector2.UP*amount))-.01,label+" momentum preserved through push-off")
	verify(lowest_exit>0. and peak<6.,label+" no downward snap at toe-off")

func check():
	g.set_process(false)
	for rate in [30,60,90,120]:
		standing(rate,"up")
	standing(60,"boost")
	moving(.52)
	moving(1.)
	prepare(0.)
	g.hud.fingers[0]="up"
	g._process(.045)
	g.hud.clear_input()
	for i in 40:g._process(1./60.)
	verify(not g.on_land and g.velocity.y>0.,"brief tap completes a single launch")
	quit(failures)
