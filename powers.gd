extends Node3D
# Gameplay runs on the same substeps as flight. Only the last substep builds
# the rendering batch, using the final, posed wrist locations.
const FX=preload("res://power_fx.gd")
const COLORS={"metal":Color("c16aff"),"solar":Color("ff931b"),"arcane":Color("18ff89")}
const DELAYS={"metal":2.2,"solar":2.4,"arcane":3.1}
const SOUNDS={"metal":preload("res://flux.wav"),"solar":preload("res://solar.wav"),"arcane":preload("res://arcane.wav")}
const SHARDS=8
var fx=FX.new()
var cooldown={"metal":0.,"solar":0.,"arcane":0.}
var mode=""
var age=0.
var discharge=-1.
var launched=0
var bolts=[]
var plates=[]
var drones=[]
var rivals=[]
var opponents=[]
var guard=1.
var recovery=0.
var shield_hits=0
var training=true
var bursts=[]
var wreckage=[]
var destroyed=0
var recoil=0.
var cast=0.
var windup=0.
var thrust=0.
var target=null
var endpoint=Vector3.ZERO
var shot_dir=Vector3.FORWARD
var beam=false
var contact=false
var direction=Vector3.FORWARD
var right=Vector3.RIGHT
var light=OmniLight3D.new()
var blast=OmniLight3D.new()
var shield=MeshInstance3D.new()
var barrier=ShaderMaterial.new()
var channel=AudioStreamPlayer.new()
var detonation=AudioStreamPlayer.new()
var whoosh=AudioStreamPlayer.new()
var splash=Vector3.ZERO
var splash_age=2.
var beam_tick=0.
var ray_direction=Vector3.ZERO
@onready var game=get_parent()

func _ready():
	add_child(fx)
	var drone_mesh=FX.sentry_mesh()
	for i in 3:
		var obj=MeshInstance3D.new()
		obj.mesh=drone_mesh
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(obj)
		var d={"node":obj,"slot":i,"life":0.,"delay":0.,"home":Vector3.ZERO,"v":Vector3.ZERO,"hit":0.,"wave":false,"spawn":0.}
		drones.append(d)
		deploy(d)
	opponents.append_array(drones)
	for cold in [false,true]:
		var rival=preload("res://rival.gd").new()
		rival.setup(game,cold)
		add_child(rival)
		rivals.append(rival)
		opponents.append(rival.unit)
	var metal=FX.plate_mesh()
	for i in 12:
		var part=MeshInstance3D.new()
		part.mesh=metal
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		part.hide()
		wreckage.append({"node":part,"time":0.,"v":Vector3.ZERO})
	for i in SHARDS:
		var piece=MeshInstance3D.new()
		piece.mesh=metal
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
		piece.hide()
		plates.append(piece)
	var sphere=SphereMesh.new()
	sphere.radial_segments=40
	sphere.rings=18
	shield.mesh=sphere
	shield.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	barrier.shader=preload("res://shield.gdshader")
	shield.material_override=barrier
	add_child(shield)
	shield.hide()
	for lamp in [light,blast]:
		add_child(lamp)
		lamp.light_energy=0.
		lamp.omni_range=5. if lamp==light else 13.
	for source in [channel,detonation,whoosh]:
		add_child(source)
	detonation.stream=preload("res://impact.wav")
	whoosh.stream=preload("res://throw.wav")
	game.hud.cooldowns=cooldown

func sound(source,db):
	if not game.hud.muted and DisplayServer.get_name()!="headless":
		source.volume_db=db
		source.play()

func deploy(d):
	var gap=18.+d.slot*5.+minf(game.velocity.length(),90.)*.56
	var offset=[.06,-.48,.26][d.slot]
	var home=game.pos+direction*gap+right*(gap*offset)+Vector3.UP*[1.4,3.8,-1.7][d.slot]
	home.y=maxf(home.y,game.world.ground(home)+3.)
	d.home=home
	d.node.position=home
	d.life=1.
	d.spawn=0.
	d.wave=false
	d.v=Vector3.ZERO
	d.hit=0.
	d.node.show()

func burst(p,col,r):
	if bursts.size()>=10:bursts.pop_front()
	bursts.append({"p":p,"color":col,"r":r,"age":0.})
	if p.y<.46:
		splash=p
		splash_age=0.
	if r>=1.8:
		blast.position=p
		blast.light_color=col
		blast.light_energy=5.5
		sound(detonation,-6.)

func hit(d,damage,knock):
	if d.life<=0.:return
	damage*=1.+.5*game.aura.level
	if d.has("rival"):
		d.rival.receive(damage,knock)
		return
	d.life=maxf(0.,d.life-damage)
	d.hit=1.
	d.v+=knock
	if d.life==0.:
		destroyed+=1
		burst(d.node.position,Color("ff792d"),3.4)
		for i in 4:
			var part=wreckage[d.slot*4+i]
			var a=i*PI*.5+game.t
			part.node.position=d.node.position
			part.node.show()
			part.time=2.8
			part.v=Vector3(cos(a)*7.,sin(a)*6.+3.,sin(a*1.6)*6.)+.34*d.v
		d.node.hide()
		d.delay=3.6+.42*d.slot

func scatter(dt):
	for part in wreckage:
		if not part.node.visible:continue
		var obj=part.node
		part.time-=dt
		part.v.y-=9.81*dt
		part.v*=exp(-.46*dt)
		if mode=="metal" and discharge<0.:
			var offset=game.pos+direction*2.-obj.position
			if offset.length_squared()<1600.:
				part.v+=(offset*14.-part.v*4.)*dt
		obj.position+=part.v*dt
		obj.basis=Basis(Vector3.RIGHT,part.time*6.)*Basis(Vector3.UP,part.time*3.1)*maxf(.01,.54*smoothstep(0.,.6,part.time))
		if part.time<=0. or obj.position.y<=game.world.ground(obj.position):obj.hide()

func struck(direction):
	shield_hits+=1
	guard=maxf(0.,guard-.34)
	recovery=3.
	game.react(direction,1.)
	burst(game.pos,Color("ff693d"),.9)
	sound(detonation,-16.)
	if guard<=0.:
		# Overload breaks the exchange without taking away movement.
		for rival in rivals:
			if rival.engaged:
				rival.delay=6.
				rival.reset_actor()
		recovery=1.

func encounters(dt):
	recovery=maxf(0.,recovery-dt)
	if recovery<=0.:guard=minf(1.,guard+dt*.24)
	var city=game.world.city
	var v=game.pos-city.ORIGIN
	var outside=maxf(absf(v.x),absf(v.z))>268.
	if outside!=training:
		training=outside
		for d in drones:
			if training:deploy(d)
			else:
				d.life=0.
				d.node.hide()
	if training:track_drones(dt)
	for rival in rivals:rival.advance(dt)

func track_drones(dt):
	for d in drones:
		var node=d.node
		var delta=node.position-game.pos
		if d.life<=0.:
			d.delay-=dt
			if d.delay<=0.:deploy(d)
			continue
		if delta.length()>132. or delta.dot(direction)<-26.:
			deploy(d)
			continue
		d.spawn=minf(d.spawn+dt*2.,1.)
		d.hit=maxf(0.,d.hit-dt*4.)
		var t=game.t*1.35+d.slot*2.
		var destination=d.home+Vector3(sin(t*.83)*1.5,.52*sin(t*1.32),cos(t)*.5)
		if mode=="metal" and discharge<0. and d==target:
			destination=game.pos+direction*7.5+Vector3.UP*1.4
		d.v+=(destination-node.position)*dt*10.
		d.v*=exp(-4.3*dt)
		node.position+=d.v*dt
		node.position.y=maxf(node.position.y,game.world.ground(node.position)+1.15)
		var drone_size=maxf(.01,smoothstep(0.,1.,d.spawn))
		if delta.length_squared()>.01:
			var facing=delta.normalized()
			node.basis=Basis.looking_at(facing,Vector3.UP if absf(facing.y)<.98 else Vector3.RIGHT)*Basis(Vector3.BACK,t*.54+d.hit*.2)*drone_size
		if game.since<.04:d.wave=false
		if game.since<1.15 and not d.wave and node.position.distance_to(game.wave.position)<1.+41.*game.since:
			d.wave=true
			hit(d,.65,delta.normalized()*35.)
		if delta.length()<2.4 and (game.prone>.7 or (mode=="arcane" and cast>.3)):
			hit(d,1.,direction*26.)

func acquire(aim):
	var best=null
	var score=-INF
	for d in opponents:
		if d.life<=0.:continue
		var delta=d.node.position-game.pos
		var dist=delta.length()
		var alignment=delta.normalized().dot(aim)
		if alignment<.82 or dist>105. or dist<1.:continue
		if d.has("rival") and not d.rival.can_see(game.pos):continue
		var weight=alignment-dist*.002
		if d==target:weight+=.046
		if weight<=score:continue
		var blocked=false
		for i in range(1,ceili(dist/3.)):
			var p=game.pos+delta*(3.*i/dist)
			if p.y<game.world.ground(p):
				blocked=true
				break
		if not blocked:
			best=d
			score=weight
	return best

func start(key):
	if key=="metal":
		# Recall missed plates before assembling the next volley.
		for i in range(bolts.size()-1,-1,-1):
			if bolts[i].plate!=null:bolts.remove_at(i)
	if key=="solar":ray_direction=Vector3.ZERO
	if mode=="metal":
		for plate in plates:
			if not in_flight(plate):plate.hide()
	mode=key
	age=0.
	launched=0
	discharge=-1.
	cooldown[key]=DELAYS[key]
	channel.stream=SOUNDS[key]
	sound(channel,-7.)

func in_flight(plate):
	for bolt in bolts:
		if bolt.plate==plate:return true
	return false

func portal(side):
	return game.pos+right*side*1.12+direction*.22+Vector3.UP*(.60+.09*sin(age*6.+side))

func fire(p,side,plate=null):
	var q=target
	var goal=q.node.position if q!=null else game.pos+shot_dir*98.
	var speed=(76. if plate!=null else 62.)+game.velocity.length()
	var v=(goal-p).normalized()
	if plate==null:
		# A nearby rival is only a few simulation steps away. Narrow
		# the opening arc so the shot can turn in before it passes them.
		var spread=smoothstep(3.,16.,goal.distance_to(p))
		v=(v+spread*(right*side*.68+Vector3.UP*(.5+.34*sin(age*9.)))).normalized()
	bolts.append({"p":p,"v":v*speed,"q":q,"goal":goal,"speed":speed,"plate":plate,"age":0.,"trail":[p]})

func move_bolts(dt):
	for i in range(bolts.size()-1,-1,-1):
		var b=bolts[i]
		var metal=b.plate!=null
		b.age+=dt
		if not metal and b.q!=null and b.q.life<=0. and mode=="arcane":b.q=target
		if b.q!=null and b.q.life>0.:
			b.goal=b.q.node.position
		var to=b.goal-b.p
		if to.dot(b.v)>0.:
			var steer=24. if metal else 8.+22.*smoothstep(.07,.37,b.age)
			b.v=b.v.lerp(to.normalized()*b.speed,1.-exp(-steer*dt))
		var next=b.p+b.v*dt
		var impact=false
		var victim=null
		var near=INF
		for d in opponents:
			if d.life<=0.:continue
			var closest=Geometry3D.get_closest_point_to_segment(d.node.position,b.p,next)
			var dist=closest.distance_squared_to(b.p)
			if closest.distance_to(d.node.position)<1.36 and dist<near:
				near=dist
				victim=d
				next=closest
		var floor_y=game.world.ground(next)
		if next.y<=floor_y:
			next.y=floor_y+.04
			impact=true
		elif victim!=null:
			hit(victim,.39 if metal else .57,b.v.normalized()*8.)
			impact=true
		if impact or b.age>1.85:
			if impact:burst(next,COLORS.metal if metal else COLORS.arcane,1.22 if victim!=null else 2.)
			if metal:b.plate.hide()
			bolts.remove_at(i)
		else:
			b.p=next
			b.trail.append(next)
			if b.trail.size()>10:b.trail.pop_front()
			if metal and b.v.length_squared()>.001:
				b.plate.position=next
				var up=Vector3.RIGHT if absf(b.v.normalized().y)>.98 else Vector3.UP
				b.plate.basis=Basis.looking_at(b.v.normalized(),up)*Basis(Vector3.BACK,b.age*12.)

func metal_field():
	var pull=smoothstep(.0,.48,age)
	for i in range(launched,SHARDS):
		var plate=plates[i]
		if in_flight(plate):continue
		var a=i*TAU/SHARDS+age*1.92
		var lateral=cos(a)*(1.70+.17*sin(age*4.+i))
		var height=.35+1.23*sin(a)
		var orbit=game.pos+right*lateral+Vector3.UP*height+direction*(.53+.47*sin(a*2.))
		var pos=orbit.lerp(game.pos+right*lateral*2.35+direction*(3.+i*.48)+Vector3.DOWN*4.,1.-pull)
		pos.y=maxf(game.world.ground(pos)+.19,pos.y)
		plate.show()
		plate.position=pos
		plate.basis=Basis(Vector3.UP,game.heading+a*.53)*Basis(Vector3.RIGHT,age*3.1+i)*Basis(Vector3.BACK,a)*(.43+.15*sin(i*1.43))
	if discharge>=0.:
		while launched<SHARDS and discharge>=.14+launched*.035:
			var piece=plates[launched]
			if not in_flight(piece):fire(piece.position,0.,piece)
			launched+=1

func sun_ray(dt):
	var start_pos=game.pos+Vector3.UP*.43
	var aim=target.node.position if target!=null else start_pos+shot_dir*135.
	var desired=(aim-start_pos).normalized()
	if ray_direction==Vector3.ZERO:ray_direction=desired
	ray_direction=ray_direction.lerp(desired,1.-exp(-26.*dt)).normalized()
	var advance=ray_direction
	var aligned=target!=null and (aim-start_pos).cross(advance).length()<1.1
	var dist=aim.distance_to(start_pos) if aligned else 135.
	endpoint=start_pos+advance*dist
	contact=false
	var travel=.9
	while travel<dist:
		var point=start_pos+advance*travel
		if point.y<=game.world.ground(point):
			var lo=maxf(0.,travel-2.5)
			for i in 5:
				var mid=(lo+travel)*.5
				var sample=start_pos+advance*mid
				if sample.y<=game.world.ground(sample):travel=mid
				else:lo=mid
			endpoint=start_pos+advance*travel
			contact=true
			break
		travel+=2.5
	if not contact and aligned:
		hit(target,dt*1.7,advance*dt*14.)
		contact=true
	beam_tick-=dt
	if contact and beam_tick<=0.:
		beam_tick=.095
		burst(endpoint,COLORS.solar,1.28)

func update(dt):
	direction=Vector3.FORWARD.rotated(Vector3.UP,game.heading)
	right=direction.cross(Vector3.UP)
	shot_dir=(direction+Vector3.UP*(.52*game.lift-.21)).normalized()
	for key in cooldown:cooldown[key]=maxf(0.,cooldown[key]-dt)
	recoil*=exp(-11.*dt)
	blast.light_energy*=exp(-9.*dt)
	splash_age+=dt
	for i in range(bursts.size()-1,-1,-1):
		bursts[i].age+=dt
		if bursts[i].age>.68:bursts.remove_at(i)
	if game.hud.muted:
		for sound_player in [channel,detonation,whoosh]:sound_player.stop()
	encounters(dt)
	scatter(dt)
	move_bolts(dt)
	var key=game.hud.request
	game.hud.request=""
	if key!="" and cooldown[key]<=0. and key!=mode:start(key)
	if mode!="":target=acquire((direction+Vector3.UP*game.lift*.46).normalized())
	else:target=null
	beam=false
	age+=dt
	if discharge>=0.:discharge+=dt
	var held=game.hud.active(mode)
	if mode=="metal":
		if discharge<0. and ((not held and age>=1.) or age>=2.7):
			discharge=0.
			recoil=.76
			sound(whoosh,-5.)
		metal_field()
		if discharge>.64:mode=""
	elif mode=="solar":
		if age>=.25:
			if age-dt<.25:recoil=1.
			beam=true
			sun_ray(dt)
		if (not held and age>=1.26) or age>=2.85:
			mode=""
			beam=false
	elif mode=="arcane":
		while launched<6 and age>=.32+launched*.19:
			var side=1. if launched%2==0 else -1.
			fire(portal(side),side)
			recoil=.42
			launched+=1
		if age>=1.84:mode=""
	if mode=="":
		if channel.playing:channel.stop()
		cast=0.
		windup=0.
		thrust=0.
	else:
		var remain=1.
		if mode=="arcane":remain=1.-smoothstep(1.48,1.84,age)
		if mode=="metal":remain=1.-smoothstep(.42,.64,discharge)
		cast=smoothstep(0.,.20,age)*remain
		windup=1.-smoothstep(.065,.24,age)
		thrust=smoothstep(.0,.145,discharge) if mode=="metal" else 1.-windup

func palm(which):
	var pose=game.rig.global_transform*game.rig.get_bone_global_pose(game.bones["Wrist"+which])
	return pose*Vector3(0.,-.105,.01)

func draw_field(l,r,col):
	for i in range(launched,SHARDS):
		var plate=plates[i]
		var p=plate.position
		var length_axis=plate.basis.z*.41
		fx.line(p+length_axis,p-length_axis,.10,Color(col,.78))
		fx.spark(p+length_axis,.078,col)
		var prev=l if (p-game.pos).dot(right)<0. else r
		var origin=prev
		for j in range(1,8):
			var u=j/7.
			var jitter=sin(PI*u)*.068
			var a=age*43.+i*8.+j*23.
			var pt=origin.lerp(p,u)+jitter*(right*sin(a)+Vector3.UP*cos(a*1.7))
			fx.line(prev,pt,.017+.009*sin(a),Color(col,.85))
			prev=pt
	var pivot=game.pos+Vector3.UP*.35+direction*.53
	var strength=cast*smoothstep(.18,.5,age)*(1.-thrust)
	for i in 3:
		var rot=age*2.7+i*TAU/3.
		fx.ring(pivot,right*1.73,Vector3.UP*1.2+direction*.27,.025,Color(col,strength*.82),15,rot,1.34)
	if target!=null and strength>.01:
		var end=target.node.position
		for i in 3:
			var u=fposmod(i/3.-age*.91,1.)
			var radius=1.2-.48*u
			fx.ring(pivot.lerp(end,u),right*radius,Vector3.UP*radius,.043,Color(col,strength*sin(u*PI)*.9),22,age*.33,5.3)

func draw_sun(l,r,col):
	var src=(l+r)*.5+direction*.29
	var heat=smoothstep(.02,.25,age)
	fx.spark(src,.17*heat,col)
	for hand in [l,r]:
		fx.line(hand,src,.10*heat,col)
	for i in 2:
		var angle=age*6.+i*PI
		var radius=.28+heat*.14+i*.085
		fx.ring(src,right*radius,Vector3.UP*radius,.037,Color(col,.86),15,angle,2.4)
	if not beam:return
	var ray=endpoint-src
	var dir=ray.normalized()
	var across=dir.cross(Vector3.UP).normalized()
	var normal=across.cross(dir)
	var size=1.+.078*sin(age*48.)
	fx.line(src,endpoint,.72*size,Color(col,.40))
	fx.line(src,endpoint,.235*size,col)
	fx.line(src,endpoint,.102*size,Color("fff9d1"))
	for strand in 3:
		var prev=src
		for j in range(1,19):
			var u=j/18.
			var a=strand*TAU/3.+u*17.-age*11.
			var radius=(.28+.07*sin(33.*u+age*8.))*sin(PI*u)
			var p=src+ray*u+radius*(across*sin(a)+normal*cos(a))
			fx.line(prev,p,.057,Color(col,.87))
			prev=p
	for j in 17:
		var u=fposmod(j*.38+age*.82,1.)
		var a=j*7.7+age*3.1
		var p=src+ray*u+(.25+u)*(across*sin(a)+normal*cos(a))
		fx.line(p,p-dir*minf(1.,u*2.),.045,Color(col,1.-u))
	if contact:
		fx.spark(endpoint,1.12,col)
		fx.ring(endpoint-dir*.16,across*1.6,normal*1.6,.15,Color(col,.8),24)

func render():
	fx.begin(game.camera)
	game.hud.rival_title=""
	game.hud.guard=guard
	game.hud.damage=game.impact
	for rival in rivals:
		if rival.engaged:
			rival.draw_attack(fx)
			if not rival.last_clear:continue
			game.hud.rival_title=rival.title
			game.hud.rival_life=rival.unit.life/rival.MAX_LIFE
			game.hud.rival_color=rival.accent
			game.hud.warning=rival.charge
	for part in wreckage:
		if part.node.visible:
			var p=part.node.position
			var c=Color(1.,.28,.054,smoothstep(.22,2.4,part.time))
			fx.line(p,p-part.v*.093,.13,c)
			fx.spark(p,.20,c)
	for d in drones:
		if d.life<=0.:continue
		var p=d.node.position
		var front=d.node.basis.z
		var c=Color("ff5217").lerp(Color.WHITE,d.hit)
		fx.spark(p+front*.30,.37*d.spawn,c)
		fx.glow(p+front*.36,.84*d.spawn,Color(c,.35))
		if d==target and mode!="":
			var col=Color(COLORS[mode],.93)
			for i in 4:
				fx.ring(p,fx.view.x*1.4,fx.view.y*1.4,.066,col,5,game.t+i*PI*.5,.57)
	for b in bolts:
		var col=COLORS.metal if b.plate!=null else COLORS.arcane
		var trail=b.trail
		for i in range(1,trail.size()):
			var f=float(i)/trail.size()
			fx.line(trail[i-1],trail[i],f*.153,Color(col,f))
		fx.spark(b.p,.21 if b.plate!=null else .42,col)
	for burst_fx in bursts:
		var u=burst_fx.age/.68
		var radius=burst_fx.r
		var p=burst_fx.p
		var c=Color(burst_fx.color,1.-u)
		var extent=radius*(1.-pow(1.-u,3.))
		fx.spark(p,radius*pow(1.-u,3.),c)
		fx.ring(p,fx.view.x*extent,fx.view.y*extent,.11*radius*(1.-u),Color(c,.6*(1.-u)),24)
		for j in 14:
			var a=j*2.4
			var axis=Vector3(sin(a),cos(a),sin(7.*a))*(.84+.44*sin(9.*a))
			var tip=p+axis*extent+Vector3.DOWN*2.15*u*u
			fx.line(tip,tip-axis*radius*(1.-u)*.43,.037*radius,c)
	shield.visible=mode=="arcane"
	if mode!="":
		var col=COLORS[mode]
		var l=palm("L")
		var r=palm("R")
		var strength=cast*(1.+.063*sin(age*39.))
		light.position=(l+r)*.5+Vector3.UP*.19
		light.light_color=col
		light.light_energy=2.3*strength
		for hand in [l,r]:
			fx.spark(hand,.15*strength,col)
			for j in 8:
				var a=j*2.4+age*4.
				var u=fposmod(j*.348+age*1.73,1.)
				var drift=Vector3(cos(a),u*.95+sin(a),sin(a*1.71))
				fx.line(hand+drift*u*.39,hand+drift*u*.30,.014,Color(col,(1.-u)*cast))
		match mode:
			"metal":draw_field(l,r,col)
			"solar":draw_sun(l,r,col)
			"arcane":
				shield.position=game.pos+Vector3.UP*.04
				shield.scale=Vector3.ONE*(2.88+.1*recoil)
				barrier.set_shader_parameter("charge",cast)
				barrier.set_shader_parameter("clock",age)
				for s in [-1.,1.]:
					fx.glyph(portal(s),right,Vector3.UP,.51*cast,age*s*1.9,col)
					fx.line(l if s<0. else r,portal(s),.038,Color(col,cast*.84))
	else:
		light.light_energy=0.
	if splash_age<1.3:
		game.world.water.set_shader_parameter("impact",Vector4(splash.x,splash.z,splash_age*10.,1.-splash_age/1.3))
	elif splash_age<1.45:game.world.water.set_shader_parameter("impact",Vector4.ZERO)
	game.aura.render(fx)
	game.suit.draw_fx(fx)
	fx.finish()
