extends SceneTree

var game
var frame = 0

func _initialize():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)

func _process(_dt):
	frame += 1
	var hud = game.hud
	var t = frame/30.
	if frame == 1:
		game.set_process(false)
		hud.origin = Vector2(158,562)
		game.pos = Vector3(0.,49.,15.)
	hud.fingers.clear()
	hud.fingers[5] = "orbit"
	hud.orbit.x = 2.56-.99*smoothstep(0.,3.2,t)-1.57*smoothstep(4.6,6.65,t)+2.58*smoothstep(7.7,11.3,t)
	hud.orbit.y = -.08-.19*smoothstep(1.7,3.8,t)+.27*smoothstep(4.7,6.75,t)-.15*smoothstep(7.9,9.75,t)
	if t>1.8 and t<8.5:
		hud.fingers[0] = "stick"
		hud.stick = Vector2(.48*smoothstep(4.8,5.9,t)-.95*smoothstep(6.6,7.8,t),-.98).limit_length()
	else:
		hud.stick = Vector2.ZERO
	if t>5.3 and t<8.38: hud.fingers[2]="boost"
	if t>6.05 and t<6.55: hud.fingers[1]="up"
	for i in 2: game.step(1./60.)
	if frame%30==0: print(frame," ",game.pos," lean=",game.lean)
	if frame==342: game.wind.stop()
	return frame>=345
