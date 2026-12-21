extends SceneTree
# Standard downtown spawn. All inputs below go through the mobile controls.
var g
var frame=0

func _initialize():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)

func touch(id,where,pressed):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=where
	e.pressed=pressed
	g.hud._input(e)

func pan(angle):
	var e=InputEventScreenDrag.new()
	e.index=4
	e.relative=(angle-g.hud.orbit)*Vector2(-1./.006,1./.005)
	e.position=Vector2(787,184)
	g.hud._input(e)

func _process(_dt):
	g.set_process(false)
	var pad=g.hud.stick_center()
	var keys=g.hud.centers()
	if frame==9:touch(4,Vector2(786,182),true)
	if frame>=9 and frame<67:pan(Vector2(-.49*sin(PI*smoothstep(9.,66.,frame)),-.115))
	if frame==30:touch(1,g.hud.torso,true)
	if frame==31:touch(1,g.hud.torso,false)
	if frame==69:touch(0,pad+Vector2.UP*81.,true)
	if frame==76:touch(1,keys.up,true)
	if frame>=78:pan(Vector2(.0,lerpf(-.115,.21,smoothstep(78.,123.,frame))+.219*smoothstep(143.,188.,frame)))
	if frame==130:touch(2,keys.boost,true)
	if frame==177:touch(1,keys.up,false)
	if frame==183:touch(2,keys.boost,false)
	g._process(1./24.)
	if frame%12==0:
		var traffic=g.world.city.traffic
		print(frame," pos=",g.pos-g.world.city.ORIGIN," velocity=",g.velocity," suit=",g.suit.armored," crossing=",traffic.crossing," moving=",traffic.moving," waiting=",traffic.waiting)
	if frame==190:
		g.world.city.street.stop()
		g.wind.stop()
	frame+=1
	return frame>=192
