extends SceneTree
# Drive the normal controls without changing simulation speed.
var game
var frame = 0

func _initialize():
	game = load("res://main.tscn").instantiate()
	game.start_armored=true
	root.add_child(game)
	game.set_process(false)

func _process(_dt):
	var t = frame/60.
	var hud = game.hud
	if not frame:
		game.set_process(false)
		hud.origin = Vector2(158,562)
		game.pos = Vector3(0.,49.,15.)
		game.on_land = false
		game.landing_weight = 0.
	hud.fingers.clear()
	hud.fingers[5] = "orbit"
	# Side view of a slow drift, full stick and two-handed thrust. Swing
	# around for a second acceleration with the regular chase framing.
	hud.orbit.x = 1.82+.82*smoothstep(.35,3.54,t)+3.643185*smoothstep(3.47,6.83,t)
	hud.orbit.y = -.12-.102*smoothstep(1.7,3.4,t)+.222*smoothstep(4.,6.83,t)
	if t>=.36 and t<8.15:
		hud.fingers[0] = "stick"
		var amount = .25+.75*smoothstep(1.,1.54,t)-.68*smoothstep(4.35,4.86,t)
		var steer = .31*smoothstep(3.2,3.8,t)-.31*smoothstep(3.95,4.74,t)
		hud.stick = Vector2(steer,-amount).limit_length()
	else:
		hud.stick = Vector2.ZERO
	if (t>=2.15 and t<4.75) or (t>=6.8 and t<8.15):hud.fingers[2]="boost"
	if t>=3.44 and t<3.96:hud.fingers[1]="up"
	game.step(1./60.)
	if frame%30==0:
		print(frame," ",game.pos," vertices ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," draw calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if frame==566: game.wind.stop()
	frame+=1
	return frame>=570
