extends SceneTree
var g
var failures=0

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

func touch(id,pos,pressed):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=pressed
	g.hud._input(e)

func tap(key):
	var pos=g.hud.centers()[key]
	touch(0,pos,true)
	touch(0,pos,false)

func steady(frames,dt=1./60.):
	var before=g.camera.global_basis
	var stable=true
	for i in frames:
		g._process(dt)
		if not before.is_equal_approx(g.camera.global_basis):stable=false
	return stable

func run():
	g.set_process(false)
	var a=g.aura
	var start=g.camera.global_basis
	verify(steady(310) and g.hud.orbit==Vector2.ZERO,"no startup pan")
	var point=Vector2(770,162)
	touch(3,point,true)
	var drag=InputEventScreenDrag.new()
	drag.relative=Vector2(156,44)
	drag.index=3
	drag.position=point+drag.relative
	g.hud._input(drag)
	touch(3,drag.position,false)
	g.step(1./60.)
	verify(not start.is_equal_approx(g.camera.basis) and steady(240),"manual pan and elevation persist after finger release")
	var before=g.powers.drones[0].life
	tap("awaken")
	var fixed=steady(27)
	verify(a.active and a.gather>.9 and a.level<.05,"energy gathers before release")
	fixed=steady(27) and fixed
	verify(a.level==1. and a.halo.visible and a.crest.visible,"full transformation after 900 ms")
	verify(g.powers.drones[0].life<before,"one-time impulse reaches a nearby target")
	verify(a.layers.size()>5 and a.layers.all(func(item):return item.material.albedo_color.is_equal_approx(item.tint)),"awakened palette on the actual mesh")
	verify(fixed,"transformation holds view")
	var d=g.powers.drones[2]
	var hp=d.life
	g.powers.hit(d,.2,Vector3.ZERO)
	verify(is_equal_approx(hp-d.life,.30),"half again as much damage")
	g.hud.stick=Vector2(.6,-.8)
	touch(2,g.hud.centers().boost,true)
	touch(4,g.hud.centers().up,true)
	fixed=steady(60,1./30.)
	verify(g.prone>.92 and g.heading<-.8 and fixed,"turning, climbing and BOOST cannot rotate camera")
	var head=g.rig.global_transform*g.rig.get_bone_global_pose(g.bones.Head)
	verify(a.crest.position.distance_to(head*Vector3(0.,.20,.012))<.002,"crest follows head in flight")
	g.hud.clear_input()
	for key in ["power","solar","metal","arcane"]:
		tap(key)
		fixed=steady(57,1./30.) and fixed
	verify(fixed and a.active,"recoil and spells preserve angle and awakening")
	var previous=g.camera.basis
	tap("reset")
	g.step(1./60.)
	var flat=g.camera.basis.z
	flat.y=0.
	verify(not previous.is_equal_approx(g.camera.basis) and flat.normalized().dot(Vector3.BACK.rotated(Vector3.UP,g.heading))>.9999,"only manual reset returns behind hero")
	g.hud.stick=Vector2.RIGHT
	verify(steady(90),"manual reset does not enable tracking")
	g.hud.clear_input()
	tap("awaken")
	steady(32)
	verify(not a.active and not a.halo.visible and not a.crest.visible and a.light.light_energy==0.,"second tap turns off transformation")
	verify(a.layers.all(func(item):return item.material.albedo_color.is_equal_approx(item.original.albedo_color)),"original suit restored")
	tap("awaken")
	steady(11)
	tap("awaken")
	steady(26)
	verify(a.level==0. and a.gather==0. and not a.active,"interrupting charge leaves no visible effect")
	quit(failures)
