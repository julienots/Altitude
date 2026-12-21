extends SceneTree
# Play the actual two-finger interaction at a fixed frame rate.
var g
var frame=0

func _initialize():
	g=load("res://main.tscn").instantiate()
	g.downtown=false
	root.add_child(g)
	g.set_process(false)

func touch(id,where,pressed):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=where
	e.pressed=pressed
	g.hud._input(e)

func _process(_dt):
	g.set_process(false)
	var pad=g.hud.stick_center()
	if frame in [15,74,151]:touch(1,g.hud.torso,true)
	if frame in [17,76,153]:touch(1,g.hud.torso,false)
	if frame==125:touch(0,pad+Vector2.RIGHT*81.,true)
	if frame==219:touch(0,pad,false)
	g._process(1./30.)
	if frame%15==0:print(frame," ",g.pos," ",g.hud.speed," armor=",g.suit.armored," dressing=",g.suit.changing)
	if frame==230:
		g.gait.step_sound.stop()
		g.wind.stop()
	frame+=1
	return frame>=235
