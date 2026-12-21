extends SceneTree
# Fixed camera setups. The player explicitly activates each power via touch.
var g
var frame=0

func _initialize():
	g=load("res://main.tscn").instantiate()
	g.start_armored=true
	root.add_child(g)
	g.set_process(false)

func tap(key):
	var event=InputEventScreenTouch.new()
	event.position=g.hud.centers()[key]
	event.index=1
	event.pressed=true
	g.hud._input(event)
	event.pressed=false
	g.hud._input(event)

func shot(x,y,z,yaw,pitch,ground):
	g.pos=g.world.city.ORIGIN+Vector3(x,y,z)
	g.hud.orbit=Vector2(yaw,pitch)
	g.on_land=ground
	g.velocity=Vector3.ZERO
	g.inertia=Vector3.ZERO
	g.heading=0.

func _process(_dt):
	g.set_process(false)
	if frame==0:
		g.hud.orbit=Vector2(.282,-.135)
		for i in 22:g.step(1./60.,i==21)
	if frame==68:tap("power")
	if frame==88:shot(-8.25,9.5,-175.5,.30,.04,false)
	if frame==108:shot(0.,1.05,-202.,.622,-.169,true)
	if frame==137:tap("solar")
	g._process(1./24.)
	if frame%6==0:
		var rival=g.powers.rivals[0 if frame<88 else 1]
		print(frame," pos=",rival.pos-g.world.city.ORIGIN," life=",rival.unit.life," charge=",rival.charge," guard=",g.powers.guard," landing=",rival.on_land)
	if frame==166:
		for audio in [g.world.city.street,g.wind,g.powers.channel,g.powers.detonation,g.powers.whoosh]:audio.stop()
	frame+=1
	return frame>=169
