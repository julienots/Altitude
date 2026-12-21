extends SceneTree
# Three takes from the same street. Set each camera once before the shot.
var g
var frame=0

func _initialize():
	g=load("res://main.tscn").instantiate()
	g.start_armored=true
	root.add_child(g)
	g.set_process(false)

func touch(id,where):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=where
	e.pressed=true
	g.hud._input(e)

func setup_shot(yaw,heading):
	g.hud.clear_input()
	g.on_land=true
	g.takeoff=0.
	g.pos=g.world.city.SPAWN
	g.pos.y=g.world.ground(g.pos)+1.05
	g.heading=heading
	g.velocity=Vector3.ZERO
	g.inertia=Vector3.ZERO
	g.hud.orbit=Vector2(yaw,-.183)
	for i in 64:g.step(1./60.,i==63)

func _process(_dt):
	g.set_process(false)
	var keys=g.hud.centers()
	if frame==0:setup_shot(1.37,-.63)
	if frame==11:touch(1,keys.up)
	if frame==39:setup_shot(1.77,0.)
	if frame==46:touch(1,keys.up)
	if frame==94:setup_shot(.76,0.)
	if frame==95:touch(0,g.hud.stick_center()+Vector2.UP.rotated(g.hud.orbit.x)*94.)
	if frame==114:touch(1,keys.boost)
	g._process(1./72. if frame>=39 and frame<94 else 1./24.)
	if frame%4==0:
		print(frame," pos=",g.pos-g.world.city.ORIGIN," velocity=",g.velocity," distance=",g.camera_reach," launch=",g.launch.remaining)
	if frame==149:
		g.world.city.street.stop()
		g.wind.stop()
	frame+=1
	return frame>=153
