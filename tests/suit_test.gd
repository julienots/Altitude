extends SceneTree
var g
var h
var s
var failures=0

func _initialize():
	g=load("res://main.tscn").instantiate()
	g.downtown=false
	root.add_child(g)
	check.call_deferred()

func verify(ok,label):
	if ok:print("OK ",label)
	else:
		printerr("FAIL ",label)
		failures+=1

func touch(id,pos,pressed,canceled=false):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=pressed
	e.canceled=canceled
	h._input(e)

func tap(pos):
	touch(1,pos,true)
	touch(1,pos,false)

func frames(n):
	for i in n:g._process(1./30.)

func restored():
	for layer in s.coatings:
		if layer.node.get_surface_override_material(layer.slot)!=layer.saved:return false
	return s.light.light_energy==0. and not s.panel.visible and s.seal==0.

func gap():
	var palm=g.rig.global_transform*g.rig.get_bone_global_pose(g.bones.WristR)
	return (palm*Vector3(.048,-.078,.062)).distance_to(s.contact)

func panels(bone):
	for group in s.panel.groups:
		if group.id==g.bones[bone]:return group.part.is_visible_in_tree()
	return false

func check_rates():
	var results=true
	for hz in [24,60,90]:
		for mode in [true,false]:
			tap(h.torso)
			var touch_count=0
			var farthest=0.
			var view=g.camera.basis
			var max_light=0.
			for i in roundi(hz*1.50):
				g._process(1./float(hz))
				max_light=maxf(max_light,s.light.light_energy)
				results=results and view.is_equal_approx(g.camera.basis)
				if s.seal>.99999:
					farthest=maxf(farthest,gap())
					touch_count+=1
			verify(touch_count>=2 and farthest<.002 and max_light<=.171,"palm touches without a flash, "+str(hz)+" Hz, suit="+str(mode))
			results=results and s.armored==mode and not s.changing and restored()
	verify(results,"timing, cleanup and camera at all simulated frame rates")

func check():
	g.set_process(false)
	h=g.hud
	s=g.suit
	frames(2)
	verify(g.on_land and not h.hero_mode and not s.armored and s.civil.visible,"start as a civilian on the island")
	verify(s.civil.get_node(s.civil.skeleton)==g.rig and not s.armor.is_empty() and s.armor.all(func(x):return not x.visible),"civilian shares the real skeleton, hero and cape hidden")
	verify(h.get_rect().has_point(h.torso) and h.torso_reach>=48.,"chest projected on screen")
	for k in ["boost","metal","awaken","up","power"]:
		touch(0,h.centers()[k],true)
		verify(not h.active(k),"no hidden control for "+k)
		touch(0,h.centers()[k],false)
	h.pulse=true
	h.request="solar"
	h.awaken=true
	frames(2)
	verify(g.powers.mode=="" and not g.aura.active and not g.wave.visible and g.on_land,"no powers without suit")
	touch(1,h.torso,true)
	touch(1,h.torso,false,true)
	frames(1)
	verify(not s.changing and h.fingers.is_empty() and h.presses.is_empty(),"cancelled touch is ignored")
	var pan=InputEventScreenDrag.new()
	pan.index=1
	pan.relative=Vector2(185,18)
	pan.position=h.torso+pan.relative
	touch(1,h.torso,true)
	h._input(pan)
	touch(1,pan.position,false)
	frames(3)
	verify(not s.changing and absf(h.orbit.x)>1.,"drag from the chest controls only the camera")
	var view=g.camera.basis
	tap(h.torso+Vector2(9,8))
	frames(1)
	verify(s.changing and h.dressing and not s.ready_for_powers(),"single touch starts transformation at new angle")
	frames(7)
	verify(gap()<.002 and s.seal>.999 and not panels("Head"),"right hand reaches the chest before the helmet")
	frames(4)
	verify(s.civil.visible and s.armor.all(func(x):return x.visible) and s.light.light_energy>0. and s.reach>.6,"moving hand, light and both sides of reveal visible")
	tap(h.torso)
	frames(6)
	verify(panels("Chest") and panels("Spine") and not panels("KneeR"),"ribs close before shins")
	frames(7)
	verify(panels("ElbowR") and not panels("Head"),"gauntlet closes before visor")
	frames(11)
	verify(panels("Head") and not panels("Spine"),"helmet closes after torso")
	frames(9)
	verify(s.armored and h.hero_mode and not h.dressing and not s.civil.visible and restored(),"no double trigger, original armor materials restored")
	verify(view.is_equal_approx(g.camera.basis),"camera orientation preserved")
	tap(h.centers().awaken)
	frames(42)
	verify(g.aura.active and g.aura.level>.99,"golden awakening still available")
	tap(h.torso)
	frames(8)
	verify(gap()<.002 and s.armored and s.changing,"touch on armored chest before retraction")
	frames(37)
	verify(not s.armored and not g.aura.active and not g.aura.crest.visible and restored(),"second touch restores civilian and removes aura")
	check_rates()
	var right=h.stick_center()+Vector2(81,0)
	touch(0,right,true)
	frames(24)
	verify(h.running and absf(h.speed-5.8)<.01,"civilian can sprint")
	tap(h.torso)
	var last=g.gait.phase
	var stable=true
	var touched=false
	for i in 46:
		frames(1)
		var advance=fposmod(g.gait.phase-last,1.)
		stable=stable and advance>.050 and advance<.053 and absf(h.speed-5.8)<.01 and h.active("stick")
		if s.seal>.999:touched=touched or gap()<.002
		last=g.gait.phase
	verify(touched,"hand reaches moving chest during run")
	verify(stable and s.armored and view.is_equal_approx(g.camera.basis),"second finger transforms while running, no stride or speed reset")
	touch(0,right,false)
	touch(0,h.centers().boost,true)
	frames(25)
	touch(0,h.centers().boost,false)
	verify(not g.on_land and g.surge>.9,"suited hero can launch")
	tap(h.torso)
	h.suit_tap=true
	frames(30)
	verify(s.armored and not s.changing and not g.on_land,"suit cannot be removed midflight")
	quit(failures)
