extends "res://actor.gd"
# Each opponent owns a copy of the skeleton controller, not of the city,
# camera or the player's input. Pose only the nearby, active opponent.
const MAX_LIFE=4.2
const RESPAWN=20.
var title=""
var cold=false
var accent=Color.WHITE
var home=Vector3.ZERO
var player
var unit
var engaged=false
var delay=0.
var charge=-1.
var cooldown=1.6
var dart_age=-1.
var dart=Vector3.ZERO
var dart_v=Vector3.ZERO
var stun=0.
var airborne_time=0.
var rush_lock=0.
var last_clear=false
var check_time=0.
var marker=Marker3D.new()
var shots=0
var launches=0

func setup(owner_game,ice):
	player=owner_game
	world=player.world
	cold=ice
	title="GIVRE" if cold else "BRAISE"
	accent=Color("69e5ff") if cold else Color("ff5935")
	home=world.city.ORIGIN+(Vector3(0.,0.,-209.) if cold else Vector3(-7.31,0.,5.77))
	home.y=world.ground(home)+1.05
	# Keep opponent footsteps out of the player's non-spatial footstep bus.
	hud={"muted":true}
	suit={"changing":false,"reach":0.,"brace":0.,"release":0.,"seal":0.}
	aura={"gather":0.,"release":0.,"level":0.}
	powers={"age":0.,"mode":"","thrust":0.,"windup":0.,"ray_direction":Vector3.ZERO,"right":Vector3.RIGHT,"recoil":0.}
	unit={"node":marker,"rival":self,"life":0.,"wave":false}
	t=.73 if cold else 0.

func _ready():
	bind_actor()
	add_child(gait)
	add_child(marker)
	preload("res://rival_armor.gd").new().equip(self)
	reset_actor()

func reset_actor():
	hide()
	engaged=false
	unit.life=0.
	pos=home
	marker.position=pos
	launch.cancel()
	launch.age=1.
	on_land=true
	heading=PI
	landing_weight=1.
	velocity=Vector3.ZERO
	inertia=Vector3.ZERO
	powers.mode=""
	powers.recoil=0.
	charge=-1.
	dart_age=-1.
	cooldown=1.6
	stun=0.
	impact=0.
	flinch_time=1.
	shots=0
	rush_lock=0.
	airborne_time=0.
	compression=0.
	gait.weight=0.
	gait.phase=.68 if cold else .19
	channels.clear()
	rates.clear()
	for foot in gait.feet.values():
		foot.planted=false
		foot.knee_angle=-1.

func receive(damage,knock):
	unit.life=maxf(0.,unit.life-damage)
	react(knock,.45+damage*.58)
	velocity+=knock.limit_length(12.)*.65
	stun=minf(.32,stun+.07+damage*.14)
	powers.recoil=minf(.95,powers.recoil+.36)
	if charge>=0. and knock.length()>6.:
		charge=-1.
		cooldown=1.15
	if unit.life<=0.:
		delay=RESPAWN
		player.powers.burst(pos,accent,2.4)
		reset_actor()

func can_see(point):
	var dist=pos.distance_to(point)
	var count=ceili(dist/1.1)
	for i in range(1,count):
		var spot=pos.lerp(point,float(i)/count)
		if spot.y<world.ground(spot)+.05:return false
	return true

func advance(dt):
	delay=maxf(0.,delay-dt)
	var allowed=player.suit.ready_for_powers() and delay<=0.
	var away=home.distance_to(player.pos)
	if not engaged:
		if not allowed or away>34.:return
		engaged=true
		unit.life=MAX_LIFE
		unit.wave=false
		check_time=0.
		show()
	elif not allowed or away>63. or pos.distance_to(player.pos)>54.:
		reset_actor()
		return
	var diff=player.pos-pos
	var gap=diff.length()
	var horizontal=Vector3(diff.x,0.,diff.z)
	var distance=horizontal.length()
	var axis=horizontal.normalized() if distance>.01 else Vector3.FORWARD.rotated(Vector3.UP,heading)
	check_time-=dt
	if check_time<=0.:
		last_clear=can_see(player.pos)
		check_time=.085
	if player.since<.04:unit.wave=false
	if player.since<1.15 and not unit.wave and pos.distance_to(player.wave.position)<1.+41.*player.since:
		unit.wave=true
		player.powers.hit(unit,1.4,-diff.normalized()*19.)
	rush_lock=maxf(0.,rush_lock-dt)
	if gap<2.1 and rush_lock<=0. and (player.prone>.7 or player.powers.mode=="arcane"):
		rush_lock=.72
		player.powers.hit(unit,1.32,-diff.normalized()*24.)
	if not engaged:return
	stun=maxf(0.,stun-dt)
	var pulled=player.powers.mode=="metal" and player.powers.target==unit and player.powers.discharge<0.
	var can_attack=last_clear and gap<22. and not pulled
	if not can_attack:charge=-1.
	if charge<0.:
		cooldown=maxf(0.,cooldown-dt)
		if can_attack and cooldown<=0. and stun<=0. and launch.remaining<=0.:charge=0.
	else:
		charge+=dt
		if charge>=.83:
			charge=-1.
			cooldown=2.45 if cold else 1.94
			if can_see(player.pos):shoot()
	# Run the final metres, plant and bring both forearms up, then dodge
	# sideways in flight. A rising opponent prompts a proper push-off.
	var wanted=axis*minf(5.8,maxf(0.,(distance-4.3)*2.5))
	if distance<3.2:wanted=-axis*(3.2-distance)*2.
	if charge>=0. or stun>0.:wanted=Vector3.ZERO
	if not last_clear:wanted=(home-pos).normalized()*3.2
	# Keep space around the player and keep the silhouette clear of their cape.
	if on_land and gap>3.5 and gap<10. and not cold and charge<0.:
		wanted.x+=clampf((player.pos.x+1.72-pos.x)*2.5,-1.7,1.7)
	if pulled:wanted=axis*clampf((gap-2.85)*4.,-4.,11.)
	if on_land and launch.remaining<=0. and (diff.y>2.25 or shots>0 and cooldown<1.35 and gap<13. and last_clear) and stun<=0.:
		launch.begin(gait,velocity.length())
	if not on_land:
		var altitude=clampf(diff.y+(1.45 if airborne_time<3.5 else .44),-14.,14.)
		if airborne_time>4. and player.on_land:altitude=-1.85
		var lateral=axis.cross(Vector3.UP)*sin((t+.32)*1.95)
		if not pulled:
			wanted*=1.8
			wanted+=lateral*(.48 if charge>=0. else 2.45)
		wanted.y=clampf(altitude*3.,-8.,12.)
		if airborne_time<.24:wanted.y=maxf(wanted.y,5.)
	update_attack(dt,diff)
	if launch.remaining>0. and dt>=launch.remaining:
		var planted=launch.remaining
		move_actor(planted,axis,wanted,true)
		launch.release(rig,bones)
		on_land=false
		launches+=1
		airborne_time=0.
		velocity.y=2.68
		inertia.y=25.
		dt-=planted
	if dt>.000001:move_actor(dt,axis,wanted,player.publish)
	marker.position=pos

func move_actor(dt,axis,wanted,draw):
	t+=dt
	frame_time+=dt
	publish=draw
	launch.sample(dt)
	var delta=angle_difference(heading,atan2(-axis.x,-axis.z)) if axis.length_squared()>.01 else 0.
	heading=wrapf(heading+clampf(delta*(1.-exp(-13.*dt)),-7.*dt,7.*dt),-PI,PI)
	demand=clampf(-delta*2.35,-1.,1.)
	gaze=spring("gaze",demand,6.2,dt)
	chest_turn=spring("turn",demand,3.12,dt)
	turn=spring("yaw_rate",demand,2.26,dt)
	var old=velocity
	velocity=velocity.move_toward(wanted,(27. if on_land else 34.)*dt)
	if on_land:velocity.y=0.
	var next=world.city.slide(pos,pos+velocity*dt)
	var floor_y=world.ground(next)+1.05
	if on_land:
		if absf(floor_y-pos.y)>.48:next=pos
		else:next.y=floor_y
	else:
		airborne_time+=dt
		var cars=world.city.landing_clearance(next)
		var clear=maxf(floor_y,cars+1.05)
		if next.y<=clear:
			next.y=clear
			if clear==floor_y and airborne_time>3.9:
				compression=clampf(-velocity.y*.19,0.,1.)
				on_land=true
				shots=0
			velocity.y=maxf(0.,velocity.y)
	if next.x==pos.x:velocity.x=0.
	if next.z==pos.z:velocity.z=0.
	pos=next
	inertia=inertia.lerp((velocity-old)/dt,1.-exp(-15.*dt))
	compression=move_toward(compression,0.,dt*2.4)
	var blend=1.-exp(-7.3*dt)
	lift=lerpf(lift,clampf(velocity.y/6.,-1.,1.),blend)
	var sprint=float(not on_land and velocity.length()>9. and charge<0.)
	surge=lerpf(surge,sprint,blend)
	update_body(dt,sprint,velocity.length(),blend,Vector3.FORWARD.rotated(Vector3.UP,heading))
	casting=spring("cast",float(powers.mode!=""),3.65,dt,.94)
	pose(dt,sprint)
	if publish:frame_time=0.

func update_attack(dt,diff):
	powers.recoil*=exp(-10.*dt)
	powers.mode=("arcane" if cold else "solar") if charge>=0. else ""
	powers.windup=1.-smoothstep(.25,.73,charge)
	powers.thrust=1.-powers.windup
	powers.age=charge
	powers.ray_direction=diff.normalized()
	powers.right=Vector3.RIGHT.rotated(Vector3.UP,heading)
	if dart_age<0.:return
	dart_age+=dt
	var next=dart+dart_v*dt
	var focus=Geometry3D.get_closest_point_to_segment(player.pos,dart,next)
	var shield=player.powers.mode=="arcane" and player.powers.cast>.18
	if next.y<=world.ground(next) or dart_age>1.75:
		dart_age=-1.
	elif focus.distance_to(player.pos)<(1.63 if shield else .84):
		player.powers.burst(focus,Color("3effac") if shield else accent,1.25)
		if not shield:player.powers.struck(dart_v)
		dart_age=-1.
	dart=next

func hand(side):
	var wrist=rig.global_transform*rig.get_bone_global_pose(bones["Wrist"+side])
	return wrist*Vector3(0.,-.092,0.)

func shoot():
	shots+=1
	dart_age=0.
	dart=(hand("R")+hand("L"))*.5
	# The shot never homes. Stepping sideways after the warning evades it.
	dart_v=(player.pos-dart).normalized()*(19. if cold else 15.)
	powers.recoil=1.
	player.powers.sound(player.powers.whoosh,-13.)

func draw_attack(fx):
	if charge>=0.:
		var strength=smoothstep(.02,.81,charge)
		var l=hand("L")
		var r=hand("R")
		var center=(l+r)*.5
		var radius=.1+.28*strength
		fx.line(l,r,.028,accent)
		fx.spark(center,radius,accent)
		fx.glow(center,radius*2.,Color(accent,.48))
		fx.ring(center,fx.view.x*radius,fx.view.y*radius,.02,accent,18,t*5.,4.8)
	if dart_age>=0.:
		fx.glow(dart,.88,Color(accent,.63))
		fx.line(dart,dart-dart_v*.057,.142,accent)
		fx.spark(dart,.27,Color.WHITE)
