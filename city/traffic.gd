extends RefCounted
# Right-hand traffic. Each 128 m circuit owns one directed lane. Straights
# meet at intermediate intersections and connect to tangent quarter circles.
const AXES=[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]
const R=7.8
const STRAIGHT=108.
const SEG=STRAIGHT+PI*.5*R
const LENGTH=4.*SEG
const MODELS=["Sedan","Crossover","Cab"]
const PALETTE=["e4dfd6","b8c2c7","344759","9d241d","27303a","334677","b8b1a2","416055","ebeced","942d26"]
# Typed state for the small per-frame traffic loops.
class Car:
	var s:float
	var speed:float
	var cap:float
	var model:String
	var color:Color
	var pos:Vector2
	var axis:Vector2
	var brake:bool
	var held:bool
	var wheels:float

class Route:
	var origin:Vector2
	var cars:Array[Car]=[]
	var yield_to:Array=[]

class Walker:
	var origin:Vector2
	var axis:Vector2
	var radius:float
	var s:float
	var dir:float
	var speed:float
	var phase:float
	var face:float
	var wait:float
	var gait:=1.
	var look:float
	var pos:Vector2
	var sidestep:Vector2
	var reaction:float
	var seed:float
	var scale_by:Vector3

var routes:Array[Route]=[]
var people:Array[Walker]=[]
var walkers:Array[Walker]=[]
var city
var rng=RandomNumberGenerator.new()
var blockers=[]
var moving=0
var waiting=0
var closest=100.
var crossing=0

func _init(parent):
	city=parent
	rng.seed=451
	for origin in [-128,0,128]:
		for z in [-128,0,128]:circuit(origin,z)
	for x in [-64,64]:
		for z in [-64,64]:circuit(x,z)
	for x in range(-3,3):
		for z in range(-3,3):
			var count=11 if absf(x+.5)<1. and absf(z+.5)<1. else 4
			for i in count:
				var p=person()
				p.origin=Vector2(x*64.+32.,z*64.+32.)
				p.radius=rng.randf_range(21.3,23.)
				p.s=(i+rng.randf_range(.04,.62))*8.*p.radius/count
				p.dir=1. if i%2 else -1.
				walkers.append(p)
	# Short, signal-controlled foot routes across the main junctions.
	for x in [-64,0,64]:
		for z in [-64,0,64]:
			for side in 4:
				var p=person()
				p.axis=Vector2.RIGHT.rotated(side*PI*.5)
				p.origin=Vector2(x,z)+p.axis.orthogonal()*8.29
				p.s=0.
				p.dir=1.
				p.speed=rng.randf_range(1.71,1.98)
				p.wait=rng.randf_range(.05,2.4)
				people.append(p)
	# At right turns a green light can coincide with a pedestrian crossing
	# the exit lane. Cache the crossing and the walking distance to this lane.
	for route in routes:
		route.yield_to=[]
		for leg in 4:
			var exit_point=route.origin+Vector2(61.8,-55.71).rotated(leg*PI*.5)
			var line=null
			for p in people:
				if p.origin.distance_to(exit_point)<2.3:
					line=[p,(exit_point-p.origin).dot(p.axis)]
					break
			route.yield_to.append(line)

func person()->Walker:
	var p=Walker.new()
	p.seed=rng.randf()
	p.speed=rng.randf_range(1.12,1.67)
	p.phase=rng.randf()*TAU
	var h=.845+.124*p.seed
	p.scale_by=Vector3(h*(.84+.23*fposmod(p.seed*46.,1.)),h,h)
	return p

func circuit(x,z):
	var r=Route.new()
	r.origin=Vector2(x,z)
	var cars:Array[Car]=r.cars
	var total=11
	for i in total:
		var s=(i+rng.randf_range(.0,.63))*LENGTH/total
		# Keep the initially red approaches out of occupied junctions. Allow
		# enough room for both the bumpers and a safe starting gap.
		var q=fposmod(s,SEG)
		if int(s/SEG)%2==0 and q>41.05 and q<67.:
			s+=41.05-q if q<54. else 67.-q
		var m=MODELS[rng.randi_range(0,1)] if rng.randf()>.128 else "Cab"
		var c=Color("f6ae22") if m=="Cab" else Color(PALETTE[rng.randi_range(0,9)])
		var car=Car.new()
		car.s=s
		car.speed=rng.randf_range(4.,8.)
		car.cap=rng.randf_range(8.7,11.8)
		car.model=m
		car.color=c
		cars.append(car)
	for i in range(total-1,-1,-1):
		var next=cars[(i+1)%total].s+(LENGTH if i==total-1 else 0.)
		cars[i].s=minf(cars[i].s,next-6.55)
		if is_equal_approx(fposmod(cars[i].s,SEG),41.05):cars[i].speed=0.
		locate(r,cars[i])
	routes.append(r)

func phase(horizontal:bool)->float:
	return fposmod(city.clock+(14. if horizontal else 0.),28.)

func locate(route:Route,car:Car):
	var leg=floori(car.s/SEG)
	var q=car.s-leg*SEG
	var tangent:Vector2=AXES[leg]
	if q<=STRAIGHT:
		car.pos=route.origin+tangent*(q-54.)+tangent.orthogonal()*61.8
		car.axis=tangent
		return
	var theta=leg*PI*.5
	var p:Vector2
	var turn=maxf(q-STRAIGHT,0.)/R
	if turn>0.:p=Vector2(54.,-54.)+Vector2(sin(turn),-cos(turn))*R
	car.pos=route.origin+p.rotated(theta)
	car.axis=Vector2.from_angle(theta+turn)

func update_cars(dt:float,player:Vector2,low:bool,draw:bool,limit:float):
	moving=0
	waiting=0
	closest=100.
	for route in routes:
		var cars:Array[Car]=route.cars
		for i in cars.size():
			var car:Car=cars[i]
			var q=fposmod(car.s,SEG)
			var horizontal=(int(car.s/SEG)&1)==0
			var approach=phase(horizontal)
			var stop=41.05-q if q<=41.0501 else 105.05-q
			var headway=fposmod(cars[(i+1)%cars.size()].s-car.s,LENGTH)
			var clear=maxf(.0,headway-6.28)
			var goal=car.cap
			if q>83. and q<SEG-5.31+.001:
				var crossing_lane=route.yield_to[floori(car.s/SEG)]
				if crossing_lane!=null:
					var person_here:Walker=crossing_lane[0]
					var to_ped=9.16+person_here.dir*crossing_lane[1]-person_here.s
					var remaining=maxf(.0,SEG-5.31-q)
					var eta=remaining/maxf(4.5,car.speed)
					if person_here.s>.0 and to_ped> -1.85 and to_ped<1.8+person_here.speed*(eta+2.2):
						clear=minf(clear,remaining)
			if q>88.:goal=minf(goal,sqrt(21.+maxf(0.,108.-q)*6.8))
			car.held=false
			# During amber continue only if normal braking is no longer safe.
			if approach>=9. and stop>=-.0001 and (approach>=11. or stop+.04>=car.speed*car.speed/10.4):
				clear=minf(clear,maxf(0.,stop))
				car.held=stop<.38
			var v=player-car.pos
			var dist=v.length()
			if low and dist<22. and absf(v.cross(car.axis))<1.6 and v.dot(car.axis)>0.:
				clear=minf(clear,maxf(.0,v.dot(car.axis)-3.28))
			goal=minf(goal,sqrt(2.*4.5*clear))
			var prev=car.speed
			car.speed=move_toward(prev,goal,dt*(5.2 if goal<prev else 2.75))
			car.speed=minf(car.speed,clear/maxf(.0001,dt))
			car.brake=car.speed<prev-.004 or car.speed<.22
			if car.speed>.3:
				moving+=1
				closest=minf(closest,dist)
			elif car.held:waiting+=1
			var change=car.speed*dt
			car.wheels=fposmod(car.wheels+change/2.2,1.)
			car.s=fposmod(car.s+change,LENGTH)
			locate(route,car)
			if low and dist<6.:blockers.append([car.pos,car.axis,2.52,1.22])
			if draw and dist<limit:
				var color=car.color
				color.a=car.wheels+(1.01 if car.brake else .001)
				city.place(car.model,car.pos,.011,atan2(car.axis.x,car.axis.y),Vector3.ONE,color)

func pedestrian(p:Walker,point:Vector2,axis:Vector2,player:Vector2,low:bool,dt:float,walking:float,draw:bool,limit:float)->float:
	var delta=player-point
	var dist=delta.length()
	var forward=axis
	var dodge=Vector2.ZERO
	if low and dist<3.12:
		var offset=delta.dot(axis.orthogonal())
		dodge=-axis.orthogonal()*signf(offset+.001)*.66*(1.-smoothstep(.65,2.32,dist))
		if dist<1.09:walking=0.
	p.sidestep=p.sidestep.move_toward(dodge,dt*1.72)
	point+=p.sidestep
	if low and dist<9. and (city.game.suit.changing or city.game.powers.mode!="" or city.game.aura.release>.2):
		p.reaction=1.7
	p.reaction=maxf(p.reaction-dt,0.)
	if p.reaction>.25 and p.axis==Vector2.ZERO:
		walking=.08
		if dist>.18:forward=delta.normalized()
	p.pos=point
	p.gait=move_toward(p.gait,walking,dt*4.6)
	p.phase=fposmod(p.phase+dt*p.speed*4.59*p.gait,TAU)
	var desired=atan2(forward.x,forward.y)
	p.face=lerp_angle(p.face,desired,1.-exp(-dt*9.)) if dt>0. else desired
	var face_goal=clampf(axis.angle_to(delta),-.855,.855) if dist<5. and low and p.reaction<.3 else .0
	p.look=move_toward(p.look,face_goal,dt*3.)
	if draw and dist<limit:
		var lod="Person" if dist<22. and city.level<2 else "Far"
		city.place(lod,point,city.street_height(point),p.face,p.scale_by,Color(p.phase,p.gait,p.look,p.seed))
	return walking

func advance(dt:float,v:Vector3,level:int,draw:bool):
	var player=Vector2(v.x,v.z)
	var low=v.y<4.2
	blockers.clear()
	if maxf(absf(v.x),absf(v.z))>400.:return
	var limit=[157.,122.,93.][level]
	if v.y>110.:limit*=.83
	update_cars(dt,player,low,draw,limit)
	for p in walkers:
		# Off-screen walkers keep their route position, without posing or uploading transforms.
		var length=p.radius*2.
		if draw and p.origin.distance_squared_to(player)>pow(limit*.68+33.,2.):
			p.s=fposmod(p.s+dt*p.speed*p.dir,length*4.)
			p.reaction=0.
			continue
		var leg=floori(p.s/length)
		var walk_dir=AXES[leg]
		var point=p.origin+walk_dir*(p.s-leg*length-p.radius)+walk_dir.orthogonal()*p.radius
		var go=pedestrian(p,point,walk_dir*p.dir,player,low,dt,1.,draw,limit*.68)
		p.s=fposmod(p.s+dt*go*p.speed*p.dir,length*4.)
	crossing=0
	for p in people:
		p.wait=maxf(.0,p.wait-dt)
		var go=p.s>0. or (phase(absf(p.axis.x)>.5)<2.57 and p.wait<=0.)
		var point=p.origin+p.axis*(p.s-9.16)*p.dir
		pedestrian(p,point,p.axis*p.dir,player,low,dt,float(go),draw,limit*.71)
		if go:
			crossing+=1
			p.s+=dt*p.speed
			if p.s>=18.32:
				p.s=0.
				p.dir*=-1.
				p.wait=rng.randf_range(1.,4.)
