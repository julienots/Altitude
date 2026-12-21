extends SceneTree
# Record at 30 Hz, with two flight substeps per rendered frame.
var game
var frame=0

func _initialize():
	game=load("res://main.tscn").instantiate()
	game.start_armored=true
	root.add_child(game)
	game.set_process(false)

func button(key,down):
	var tap=InputEventScreenTouch.new()
	tap.index=2
	tap.position=game.hud.centers()[key]
	tap.pressed=down
	game.hud._input(tap)

func _process(_dt):
	game.set_process(false)
	var t=frame/30.
	var hud=game.hud
	hud.fingers[5]="orbit"
	hud.orbit.x=2.69-2.67*smoothstep(.57,1.9,t)+1.16*smoothstep(2.08,2.77,t)-1.12*smoothstep(2.95,3.8,t)
	hud.orbit.x+=2.79*smoothstep(3.92,5.05,t)+3.43*smoothstep(5.41,7.13,t)
	hud.orbit.y=-.14+.15*smoothstep(.84,1.85,t)-.15*smoothstep(2.17,2.84,t)+.17*smoothstep(2.87,3.83,t)
	hud.orbit.y+=-.17*smoothstep(4.15,5.2,t)+.14*smoothstep(5.45,7.13,t)
	match frame:
		8:button("metal",true)
		43:button("metal",false)
		74:button("solar",true)
		111:button("solar",false)
		141:button("arcane",true)
		155:button("arcane",false)
		210:button("boost",true)
		239:button("boost",false)
	game.step(1./60.,false)
	game.step(1./60.)
	if frame%15==0:print(frame," ",game.powers.mode," ",game.powers.destroyed)
	frame+=1
	return frame>=265
