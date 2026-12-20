extends SceneTree
var game
var frame=0
func _initialize():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
func _process(_dt):
	frame+=1
	var hud=game.hud
	var t=frame/30.
	if frame==1:
		game.set_process(false)
		hud.origin=Vector2(158,562)
		game.pos=Vector3(-376.,41.8,148.)
	hud.fingers.clear()
	hud.fingers[5]="orbit"
	hud.orbit.x=2.65-.98*smoothstep(0.,3.8,t)-1.81*smoothstep(5.5,8.,t)+2.71*smoothstep(9.4,12.,t)
	hud.orbit.y=-.14+.09*sin(.94*t)
	if t>.5 and t<1.6:hud.fingers[1]="down"
	if t>2.25 and t<4.8 or t>7.5 and t<8.2:hud.fingers[1]="up"
	if t>3.9 and t<9.5:
		hud.fingers[0]="stick"
		hud.stick=Vector2(.6*smoothstep(6.4,7.1,t)-1.08*smoothstep(7.7,8.85,t),-.98).limit_length()
	else:hud.stick=Vector2.ZERO
	if t>6.05 and t<9.3:hud.fingers[2]="boost"
	for i in 2:game.step(1./60.)
	if frame%15==0:print(frame," ",game.pos," land=",game.on_land," lean=",game.lean)
	return frame>370
