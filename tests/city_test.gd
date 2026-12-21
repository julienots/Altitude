extends SceneTree
var g
var c
var traffic
var failures=0

func _initialize():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	check.call_deferred()

func verify(ok,label):
	if ok:print("OK ",label)
	else:
		printerr("FAIL ",label)
		failures+=1

func frames(n):
	for i in n:g._process(1./30.)

func check():
	g.set_process(false)
	c=g.world.city
	traffic=c.traffic
	var h=g.hud
	frames(2)
	verify(c.visible and c.near(g.pos) and g.on_land and not g.suit.armored and h.street=="AV. DU PARC","civilian starts on Avenue du Parc in Port Azur")
	verify(c.boxes.size()==32 and c.Data.PARKS.size()==4 and c.Data.WALLS.size()==92,"36 city blocks with towers and parks")
	verify(c.Data.PARKED.size()==321 and traffic.routes.size()==13 and traffic.walkers.size()==172 and traffic.people.size()==36,"parked cars, lane circuits and 208 pedestrian routes")
	verify(c.batches.Person.count>0 and c.batches.Far.count>0 and c.batches.Cab.count>0 and c.batches.Sedan.count>0 and c.batches.Crossover.count>0,"two crowd detail levels and all three vehicle models visible near spawn")
	verify(c.batches.Person.mesh.use_colors and c.batches.Person.mesh.use_custom_data and c.street.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and c.street.stream.loop_end>0 and g.wind.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"multimesh tints and street ambience loaded")
	var collision_map=true
	for b in c.Data.WALLS:
		var p=c.ORIGIN+Vector3(b[0],0.,b[1])
		collision_map=collision_map and c.roof(p)>c.ORIGIN.y+b[4]+1.6 and not c.allowed(p,c.ORIGIN.y)
	verify(collision_map and c.floor_at(c.ORIGIN)==c.ORIGIN.y and absf(c.floor_at(g.pos)-c.ORIGIN.y-.122)<.001,"roof volumes, sidewalk and asphalt heights")
	var a=c.Data.BENCHES[0]
	var bench=c.ORIGIN+Vector3(a[0],1.2,a[1])
	verify(not c.allowed(bench,c.ORIGIN.y) and c.landing_clearance(bench)>c.ORIGIN.y+1.,"bench has a solid volume")
	var view=g.camera.basis
	h.stick=Vector2.LEFT
	frames(30)
	var at=g.pos-c.ORIGIN
	verify(at.x< -11.48 and at.x> -11.76 and at.y<1.18 and g.velocity.length()<.01,"running against a storefront cannot climb the wall")
	h.stick=Vector2.ZERO
	h.suit_tap=true
	frames(10)
	verify(g.suit.changing and traffic.walkers.any(func(p):return p.reaction>1.),"nearby pedestrians react to the suit")
	frames(37)
	verify(g.suit.armored and h.hero_mode,"armor deploys in downtown")
	h.fingers[0]="up"
	frames(33)
	h.fingers.clear()
	h.stick=Vector2.LEFT
	frames(14)
	verify(not g.on_land and g.pos.y>c.ORIGIN.y+9. and g.pos.x>c.ORIGIN.x-11.76 and g.pos.y<c.ORIGIN.y+24.,"fly up against a tower without teleporting to its roof")
	verify(view.is_equal_approx(g.camera.basis) and g.camera.position.is_finite(),"manual camera preserved near walls")
	h.stick=Vector2.ZERO
	var b=c.Data.WALLS[0]
	var target=c.ORIGIN+Vector3(b[0]+b[2]*.268,0.,b[1]+b[3]*.35)
	g.pos=target+Vector3.UP*(b[4]+7.)
	g.inertia=Vector3.ZERO
	g.velocity=Vector3.DOWN*4.
	g.lift=0.
	h.fingers[0]="down"
	frames(49)
	h.fingers.clear()
	verify(g.on_land and absf(g.pos.y-c.ORIGIN.y-b[4]-1.108)<.003,"landing on an actual tower roof")
	h.fingers[0]="up"
	frames(24)
	h.fingers.clear()
	verify(not g.on_land and g.pos.y>c.floor_at(target)+3.,"takeoff from rooftop")
	var parked=c.Data.PARKED[0]
	g.pos=c.ORIGIN+Vector3(parked[0],5.4,parked[1])
	g.inertia=Vector3.ZERO
	g.velocity=Vector3.DOWN*3.
	g.lift=0.
	h.fingers[0]="down"
	frames(40)
	h.fingers.clear()
	verify(not g.on_land and not c.vehicle_free(g.pos) and g.pos.y>=c.ORIGIN.y+2.9,"descent over a parked car stops above its roof")
	h.muted=true
	c.tick(.03,c.SPAWN,2,true)
	verify(c.street.volume_db<=-79. and c.batches.Person.count==0 and c.batches.Far.count>0,"mute and lower cost crowd mode")
	c.tick(.03,c.ORIGIN+Vector3(1250.,0.,0.),0,true)
	verify(not c.visible and c.street.volume_db<=-79.,"city culled outside the local area")
	test_lanes()
	quit(failures)

func test_lanes():
	c.clock=0.
	var sim=load("res://city/traffic.gd").new(c)
	var safe=true
	var gap=100.
	var stops=0
	var crossings=0
	var illegal=0
	var passed=false
	var main_car=sim.routes[0].cars[0]
	var total=0
	for r in sim.routes:total+=r.cars.size()
	verify(total==143,"143 cars on the road")
	# Catch both startup overlaps and departures in the second signal cycle.
	for i in 1450:
		c.clock=fposmod(c.clock+.05,28.)
		sim.advance(.05,Vector3(0,20,0),0,false)
		stops=maxi(stops,sim.waiting)
		crossings=maxi(crossings,sim.crossing)
		if i>300 and main_car.speed>3. and main_car.wheels>.01:passed=true
		var grid={}
		for r in sim.routes:
			for j in r.cars.size():
				var a=r.cars[j]
				var next=r.cars[(j+1)%r.cars.size()]
				gap=minf(gap,fposmod(next.s-a.s,sim.LENGTH))
				if a.held and sim.phase(absf(a.axis.x)>.5)<9.:illegal+=1
				var lane=Vector2i((a.pos/8.).floor())
				if not grid.has(lane):grid[lane]=[]
				grid[lane].append(a)
		for p in sim.people:
			if p.s>0. and p.s<.12 and sim.phase(absf(p.axis.x)>.5)>2.57:illegal+=1
			var lane=Vector2i((p.pos/8.).floor())
			for dx in range(-1,2):
				for dz in range(-1,2):
					for a in grid.get(lane+Vector2i(dx,dz),[]):
						var v=p.pos-a.pos
						if absf(v.dot(a.axis))<2.32 and absf(v.cross(a.axis))<1.10:safe=false
		for lane in grid:
			for a in grid[lane]:
				for dx in range(-1,2):
					for dz in range(-1,2):
						for other in grid.get(lane+Vector2i(dx,dz),[]):
							if is_same(a,other):continue
							var v=other.pos-a.pos
							if absf(v.dot(a.axis))<3.25 and absf(v.cross(a.axis))<1.86:safe=false
	verify(stops>20 and crossings>=15 and illegal==0 and passed,"signal phases, crosswalks, brake lights and moving wheels")
	verify(safe and gap>=6.279,"vehicle and crosswalk clearances over 72.5 seconds")
	# Stand still in a lane, then move out of the way.
	c.clock=14.
	main_car.s=3.
	main_car.speed=7.
	var route=sim.routes[0]
	sim.locate(route,main_car)
	var ahead=main_car.pos+main_car.axis*12.
	var hero=Vector3(ahead.x,1.05,ahead.y)
	for i in 75:sim.advance(.05,hero,0,false)
	verify(main_car.brake and main_car.speed<.01 and main_car.pos.distance_to(ahead)>3.2 and main_car.pos.distance_to(ahead)<3.4,"car stops for the hero in its lane")
	for i in 24:sim.advance(.05,hero+Vector3.UP*15.,0,false)
	verify(main_car.speed>2.,"car restarts when the hero flies away")
