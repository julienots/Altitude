extends SceneTree
var g
var p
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

func press(key,down=true,id=0):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=g.hud.centers()[key]
	e.pressed=down
	g.hud._input(e)

func tap(key):
	press(key)
	press(key,false)

func frames(n):
	for i in n:g.step(1./60.,i%2==1 or i==n-1)

func reset_targets():
	for d in p.drones:p.deploy(d)
	frames(42)

func run():
	p=g.powers
	g.set_process(false)
	frames(275)
	var pos=g.pos
	var first=p.drones[0]
	var before=first.node.position.distance_to(g.pos)
	press("metal")
	frames(80)
	verify(p.mode=="metal" and p.discharge<0.,"hold keeps the metal suspended")
	verify(p.plates.all(func(piece):return piece.visible and piece.position.distance_to(g.pos)<3.),"all eight plates orbit")
	verify(first.node.position.distance_to(g.pos)<before*.64,"magnetic force pulls a drone")
	verify(p.palm("L").distance_to(p.palm("R"))>1.2,"open arms carry the field")
	press("metal",false)
	frames(16)
	verify(p.discharge>0. and p.bolts.size()>0,"release launches the metal volley")
	frames(26)
	verify(p.destroyed>0 and p.wreckage.any(func(part):return part.node.visible),"destruction throws physical debris")
	frames(150)
	verify(p.plates.all(func(piece):return not piece.visible) and p.bolts.is_empty(),"plates return to pool")
	frames(160)
	verify(first.node.visible and first.life>0.,"training target regenerates")
	reset_targets()
	var count=p.destroyed
	tap("solar")
	frames(8)
	verify(p.mode=="solar" and not p.beam,"solar gathers at the hands before firing")
	frames(15)
	verify(p.beam and p.contact and p.target.life<1.,"continuous beam hits the selected drone")
	var gap=p.palm("L").distance_to(p.palm("R"))
	verify(gap>.09 and gap<.37,"palms converge without overlap")
	frames(60)
	verify(not p.beam and p.destroyed>count,"a tap completes a solar attack")
	tap("solar")
	frames(4)
	verify(p.mode=="" and p.cooldown.solar>0.,"cooldown prevents a second shot")
	reset_targets()
	count=p.destroyed
	tap("arcane")
	frames(24)
	verify(p.shield.visible and p.launched==1,"shield and first homing shot")
	frames(63)
	verify(p.launched==6 and p.destroyed>count,"six bolts and a destroyed target")
	frames(150)
	verify(not p.shield.visible and p.bolts.is_empty() and p.light.light_energy==0.,"visual state clears after cast")
	reset_targets()
	tap("power")
	frames(46)
	verify(first.life<1. and g.wave.visible,"shockwave hits targets in its radius")
	frames(200)
	for d in p.drones:
		d.life=0.
		d.delay=10.
		d.node.hide()
	g.on_land=false
	g.pos=Vector3(0.,8.,15.)
	press("solar")
	frames(96)
	verify(p.mode=="solar" and p.beam and p.target==null and p.contact,"held beam reaches terrain or water without a drone")
	verify(absf(p.endpoint.y-g.world.ground(p.endpoint))<.25,"beam stops on the surface")
	frames(100)
	verify(p.mode=="" and not p.beam,"held shot times out")
	g.hud.clear_input()
	g.pos=pos
	reset_targets()
	press("boost",true,1)
	press("up",true,2)
	press("arcane")
	frames(54)
	verify(g.prone>.94 and p.shield.visible and g.pos.y>pos.y+10.,"three simultaneous touch controls")
	g.hud.clear_input()
	var stable=true
	for i in 500:
		if i%30==0:tap(["metal","solar","arcane","power"][int(i/30)%4])
		g.hud.stick=Vector2(sin(i*.065),-.8).limit_length()
		g._process([.033,.016,.012,.045][i%4])
		if not p.palm("L").is_finite() or not p.palm("R").is_finite() or not g.camera.transform.is_finite():stable=false
		if p.bolts.size()>18 or p.bursts.size()>10:stable=false
	verify(stable,"bounded effects and finite poses under interrupted attacks")
	quit(failures)
