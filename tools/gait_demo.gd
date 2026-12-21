extends SceneTree
# Drive the visible touch pad with the same events as a phone at 30 Hz.
var g
var frame=0

func _initialize():
	g=load("res://main.tscn").instantiate()
	g.downtown=false
	g.start_armored=true
	root.add_child(g)
	g.set_process(false)

func touch(id,where,pressed):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=where
	e.pressed=pressed
	g.hud._input(e)

func drag(axis):
	var e=InputEventScreenDrag.new()
	e.index=0
	e.position=g.hud.stick_center()+axis*81.
	g.hud._input(e)

func _process(_dt):
	g.set_process(false)
	var pad=g.hud.stick_center()
	if frame==8:touch(0,pad,true)
	if frame>=8 and frame<179:
		var amount=.48*smoothstep(8.,14.,frame)+.52*smoothstep(64.,83.,frame)
		var arc=2.40*smoothstep(115.,143.,frame)+1.16*smoothstep(143.,162.,frame)
		drag(Vector2.RIGHT.rotated(-arc)*amount)
	if frame==179:touch(0,pad,false)
	if frame==199:touch(0,pad+Vector2(-81,0),true)
	if frame==235:touch(1,g.hud.centers().up,true)
	if frame==254:touch(1,g.hud.centers().up,false)
	if frame==264:touch(0,pad,false)
	g._process(1./30.)
	if frame%30==0:print(frame," ",g.pos," ",g.hud.speed," ",g.on_land)
	frame+=1
	return frame>=284
