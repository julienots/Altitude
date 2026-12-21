extends SceneTree
var g
var failures=0
var pad

func _initialize():
	g=load("res://main.tscn").instantiate()
	g.downtown=false
	g.start_armored=true
	root.add_child(g)
	run.call_deferred()

func verify(ok,label):
	if ok:print("OK ",label)
	else:
		printerr("FAIL ",label)
		failures+=1

func touch(id,pos,pressed=true):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=pressed
	g.hud._input(e)

func drag(axis):
	var e=InputEventScreenDrag.new()
	e.index=0
	e.position=pad+axis*81.
	g.hud._input(e)

func frames(n,dt=1./60.):
	for i in n:g._process(dt)

func bone(key):
	return g.rig.global_transform*g.rig.get_bone_global_pose(g.bones[key]).origin

func knee_degrees(side):
	var knee=bone("Knee"+side)
	return rad_to_deg((knee-bone("Thigh"+side)).angle_to(bone("Foot"+side)-knee))

func measure(running):
	var angles={"L":[],"R":[]}
	var max_bend=0.
	var old_head=bone("Head").y-g.pos.y
	var vertical=0.
	var previous={}
	var slip=0.
	var tracking=0.
	var lift={"L":0.,"R":0.}
	var reach={"L":0.,"R":0.}
	var suspended=0
	var count=g.gait.footfalls
	var ground_error=0.
	for i in 120:
		frames(1)
		var head=bone("Head").y-g.pos.y
		vertical=maxf(vertical,absf(head-old_head))
		old_head=head
		ground_error=maxf(ground_error,absf(g.pos.y-g.world.ground(g.pos)-1.05))
		for key in g.gait.feet:
			var foot=g.gait.feet[key]
			var ankle=bone("Foot"+key)
			var hand=bone("Wrist"+key)
			tracking=maxf(tracking,ankle.distance_to(foot.target))
			lift[key]=maxf(lift[key],ankle.y-g.world.ground(ankle)-.125)
			reach[key]=maxf(reach[key],hand.x-g.pos.x)
			var bend=knee_degrees(key)
			max_bend=maxf(max_bend,bend)
			if foot.planted:
				angles[key].append(bend)
				if previous.has(key):
					var drift=ankle-previous[key]
					slip=maxf(slip,Vector2(drift.x,drift.z).length())
				previous[key]=ankle
			else:previous.erase(key)
		if previous.is_empty():suspended+=1
	var impacts=g.gait.footfalls-count
	print("run=",running," contacts=",impacts," flight frames=",suspended," slip=",slip," reach=",reach," lift=",lift," tracking=",tracking)
	for key in angles:
		var samples=angles[key]
		samples.sort()
		if samples.is_empty():
			verify(false,"no stance samples")
			continue
		var typical=samples[samples.size()/2]
		print("stance ",key," range ",samples[0]," to ",samples[-1]," median ",typical)
		verify(samples[0]>3. and typical<(44. if running else 26.),"soft extension on supporting leg "+key)
	verify(max_bend<(120. if running else 64.),"heel recovery without excessive folding")
	verify(vertical<(.023 if running else .017),"no vertical snap at the end of swing")
	verify(g.on_land and ground_error<.001,"body follows dry ground")
	verify(tracking<.004 and slip<.003,"both boots reach targets and hold stance without sliding")
	verify(minf(lift.L,lift.R)>(.32 if running else .08),"both knees recover the trailing leg")
	verify(minf(reach.L,reach.R)>(.36 if running else .19),"both arms swing forward")
	verify((suspended>30 and impacts>=6) if running else (suspended==0 and impacts in [3,4,5]),"stride rhythm and support")

func run():
	g.set_process(false)
	var h=g.hud
	pad=h.stick_center()
	var start=g.pos
	var view=g.camera.basis
	touch(0,pad+Vector2(3,3))
	frames(25)
	verify(maxf(knee_degrees("L"),knee_degrees("R"))<16.,"standing tall at rest")
	verify(g.on_land and start==g.pos,"start grounded and reject center jitter")
	touch(0,pad,false)
	touch(0,pad+Vector2(38,0))
	frames(1)
	verify(g.velocity.x>0. and g.pos.x>start.x,"first touch responds without an extra drag")
	frames(42)
	verify(not h.running and h.speed>1.3 and h.speed<1.7 and absf(g.velocity.z)<.001,"partial deflection walks right")
	measure(false)
	drag(Vector2.RIGHT*1.6)
	frames(45)
	verify(h.running and absf(h.speed-5.8)<.01 and absf(g.heading+PI*.5)<.001,"full deflection runs straight at the speed cap")
	measure(true)
	drag(Vector2.LEFT)
	frames(13)
	verify(g.velocity.x<0.,"reverse without a looping turn")
	frames(30)
	verify(g.velocity.x< -5.79 and view.is_equal_approx(g.camera.basis),"camera stays put through a U-turn")
	touch(0,pad,false)
	var stop=g.pos
	frames(15)
	verify(g.velocity.is_zero_approx() and g.pos.distance_to(stop)<.55 and g.gait.weight<.01,"release brakes within one step")
	touch(0,pad)
	drag(Vector2.UP)
	var center=Vector2(775,233)
	touch(1,center)
	var pan=InputEventScreenDrag.new()
	pan.index=1
	pan.relative=Vector2(-PI/.012,48)
	pan.position=center+pan.relative
	h._input(pan)
	touch(1,pan.position,false)
	frames(23,1./30.)
	view=g.camera.basis
	verify(g.velocity.x< -5.79 and absf(g.velocity.z)<.01,"turn camera while holding stick, up stays screen forward")
	var accurate=true
	for i in 16:
		var axis=Vector2.RIGHT.rotated(TAU*i/16.)
		drag(axis*1.5)
		frames(18,1./30.)
		var expected=Vector3(axis.y,0.,-axis.x)
		accurate=accurate and g.velocity.distance_to(expected*5.8)<.005 and Vector3.FORWARD.rotated(Vector3.UP,g.heading).dot(expected)>.999
	verify(accurate and g.on_land and view.is_equal_approx(g.camera.basis),"sixteen headings at 30 Hz, no diagonal boost or automatic takeoff")
	drag(Vector2.UP)
	touch(1,h.centers().up)
	frames(36)
	touch(1,h.centers().up,false)
	frames(25)
	verify(not g.on_land and g.velocity.x< -13. and g.pos.y-g.world.ground(g.pos)>4.,"intentional running takeoff")
	drag(Vector2.RIGHT)
	frames(40)
	verify(maxf(knee_degrees("L"),knee_degrees("R"))<38.,"relaxed legs in upright flight")
	verify(g.velocity.z< -13.9 and absf(g.velocity.x)<.05,"airborne stick also follows the screen")
	touch(1,h.centers().down)
	frames(110)
	touch(1,h.centers().down,false)
	frames(45)
	verify(g.on_land and h.running and g.velocity.z< -5.79 and view.is_equal_approx(g.camera.basis),"land with a held stick and keep running")
	h.clear_input()
	frames(26)
	verify(g.on_land and h.speed==0. and not h.running,"no drift after releasing all controls")
	quit(failures)
