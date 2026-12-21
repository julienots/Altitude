extends SceneTree
# Set the viewing angle once by dragging. After that only Noctis turns.
var g
var n=0

func _initialize():
	g=load("res://main.tscn").instantiate()
	g.downtown=false
	g.start_armored=true
	root.add_child(g)
	g.set_process(false)

func touch(id,where,pressed):
	var e=InputEventScreenTouch.new()
	e.position=where
	e.index=id
	e.pressed=pressed
	g.hud._input(e)

func drag(id,where,delta):
	var e=InputEventScreenDrag.new()
	e.index=id
	e.position=where
	e.relative=delta
	g.hud._input(e)

func _process(_dt):
	g.set_process(false)
	var hud=g.hud
	var c=hud.centers()
	var origin=Vector2(158,564)
	match n:
		0:
			var start=Vector2(840,174)
			touch(0,start,true)
			var delta=Vector2(-485,-19)
			drag(0,start+delta,delta)
			touch(0,start+delta,false)
		16:touch(0,c.awaken,true)
		26:touch(0,c.awaken,false)
		77:
			touch(1,origin,true)
			drag(1,origin+Vector2(78,0),Vector2(78,0))
		125:touch(1,origin,false)
		143:touch(2,c.boost,true)
		177:touch(2,c.boost,false)
		203:touch(0,c.awaken,true)
		208:touch(0,c.awaken,false)
	g.step(1./60.,false)
	g.step(1./60.)
	if n%30==0:print(n," hero ",g.heading," camera ",g.camera.rotation," charge ",g.aura.level)
	n+=1
	return n>=231
