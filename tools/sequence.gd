extends SceneTree
# Drive the normal controls without changing simulation speed.
var game
var frame = 0

func _initialize():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)

func _process(_dt):
	var t = frame/60.
	var hud = game.hud
	if not frame:
		game.set_process(false)
		hud.origin = Vector2(158,562)
		game.pos = Vector3(0.,49.,15.)
	hud.fingers.clear()
	hud.fingers[5] = "orbit"
	hud.orbit.x = 1.87-.32*smoothstep(1.35,2.4,t)-1.55*smoothstep(2.40,4.05,t)+2.5*smoothstep(4.62,6.65,t)
	hud.orbit.y = -.14-.16*smoothstep(1.4,2.3,t)+.3*smoothstep(2.45,4.05,t)-.15*smoothstep(4.7,6.5,t)
	if t>=.5 and t<5.:
		hud.fingers[0] = "stick"
		hud.stick = Vector2(.53*smoothstep(2.48,3.33,t)-1.05*smoothstep(3.75,4.74,t),-1.).limit_length()
	else:
		hud.stick = Vector2.ZERO
	if t>=3.2 and t<4.96: hud.fingers[2]="boost"
	if t>=3.45 and t<3.86: hud.fingers[1]="up"
	if t>=6.35 and t<7.12: hud.fingers[1]="up"
	game.step(1./60.)
	if frame%30==0:
		print(frame," ",game.pos," vertices ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," draw calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if frame==452: game.wind.stop()
	frame+=1
	return frame>=456
