extends SceneTree
# Play the actual two-finger interaction at a fixed frame rate.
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

func _process(_dt):
	g.set_process(false)
	var pad=g.hud.stick_center()
	if frame in [20,62,132]:touch(1,g.hud.torso,true)
	if frame in [22,64,134]:touch(1,g.hud.torso,false)
	if frame==94:touch(0,pad+Vector2.RIGHT*81.,true)
	if frame==197:touch(0,pad,false)
	g._process(1./30.)
	if frame%15==0:print(frame," ",g.pos," ",g.hud.speed," armor=",g.suit.armored," dressing=",g.suit.changing)
	if frame==208:
		g.gait.step_sound.stop()
		g.wind.stop()
	frame+=1
	return frame>=212
