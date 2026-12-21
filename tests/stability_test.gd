extends SceneTree
var g
var c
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

func orbit_test():
	var previous=g.pos.distance_to(g.camera.position)
	var peak=0.
	var safe=true
	for i in 361:
		g.hud.orbit.x=-TAU*i/360.
		g._process(1./60.)
		var d=g.pos.distance_to(g.camera.position)
		peak=maxf(peak,absf(d-previous))
		previous=d
		safe=safe and c.roof(g.camera.position)<g.camera.position.y and g.camera.transform.is_finite()
	print("Peak camera distance step in metres ",peak)
	verify(safe and peak<.14,"one-degree orbit steps do not snap through storefronts")
	g.hud.orbit.x=0.
	for i in 50:g._process(1./60.)
	verify(g.camera_reach>4.1,"camera smoothly returns to the chosen distance")

func movement_test():
	var turn=0.
	var knee=0.
	var last=g.rig.get_bone_pose_rotation(g.bones.KneeL)
	var view=g.camera.basis
	for i in 400:
		g.hud.stick=[Vector2.UP,Vector2.DOWN,Vector2.UP,Vector2.ZERO][int(i/50)%4]
		var angle=g.heading
		var prev=last
		g._process(1./60.)
		last=g.rig.get_bone_pose_rotation(g.bones.KneeL)
		turn=maxf(turn,absf(angle_difference(angle,g.heading)))
		knee=maxf(knee,prev.angle_to(last))
	print("Peak turn and knee step in degrees ",rad_to_deg(turn)," ",rad_to_deg(knee))
	verify(rad_to_deg(turn)<11.2 and rad_to_deg(knee)<25.,"controlled starts, stops and reversals at 60 Hz")
	verify(g.camera.basis.is_equal_approx(view),"body rotation leaves the manual camera alone")

func interaction_test():
	var here=g.pos
	var car_center=Vector2(here.x-c.ORIGIN.x,here.z-c.ORIGIN.z)
	c.traffic.blockers=[[car_center,Vector2.RIGHT,2.52,1.22]]
	var escaped=here
	for i in 30:escaped=c.slide(escaped,escaped+Vector3.BACK*.05)
	verify(c.vehicle_free(escaped) and escaped.distance_to(here)>1.4,"walk clear of overlapping traffic")
	verify(c.slide(escaped,here).distance_to(here)>1.21,"cannot enter the same car from outside")
	c.traffic.blockers.clear()
	var solids=true
	for car in c.Data.PARKED:
		if c.vehicle_free(c.ORIGIN+Vector3(car[0],0.,car[1])):solids=false
	verify(solids,"spatial index covers every parked vehicle immediately")
	var tree=c.Data.TREES[0]
	var trunk=c.ORIGIN+Vector3(tree[0],2.65,tree[1])
	var result=c.slide(trunk+Vector3.LEFT*.79,trunk+Vector3.RIGHT*.79)
	verify(result.x<trunk.x-.38,"low fast passes cannot tunnel through a trunk")
	var p=c.traffic.walkers[0]
	var largest=0.
	for i in 64:
		var old=p.sidestep
		var player=Vector2(.1,1.-float(i)/32.)
		c.traffic.pedestrian(p,Vector2.ZERO,Vector2.RIGHT,player,true,1./60.,1.,false,20.)
		largest=maxf(largest,old.distance_to(p.sidestep))
	verify(largest<.03 and largest>.01,"passers-by change sides without jumping")

func terrace_test():
	var count=0
	var stepped=0
	var ok=true
	var landing
	for i in c.Data.WALLS.size():
		var b=c.Data.WALLS[i]
		var profile=c.Data.PROFILES[i]
		if profile.is_empty():continue
		count+=1
		var center=c.ORIGIN+Vector3(b[0],0.,b[1])
		var half_size=b[2]*.5
		var radius=profile[0][1]
		var arc=center+Vector3(1.,0.,1.)*(half_size-radius)
		var normal=Vector3(1.,0.,1.).normalized()
		ok=ok and c.roof(arc+normal*(radius+.115))==0. and c.roof(arc+normal*(radius-.115))>c.ORIGIN.y
		for j in range(profile.size()-1):
			var distance=half_size-(profile[j][0]+profile[j+1][0])*.5
			var point=center+Vector3.RIGHT*distance
			var y=c.ORIGIN.y+profile[j][2]
			ok=ok and absf(c.roof(point)-y)<.003
			stepped+=1
			landing=Vector3(point.x,y,point.z)
	print("Curved footprints ",count," terraces ",stepped)
	verify(ok and count==30 and stepped>8,"curved corners and setback terrace heights match the generated buildings")
	g.suit.equip(true)
	g.hud.clear_input()
	g.on_land=false
	g.pos=landing+Vector3.UP*5.
	g.velocity=Vector3.DOWN*3.
	g.inertia=Vector3.ZERO
	g.hud.fingers[0]="down"
	for i in 40:g._process(1./30.)
	g.hud.clear_input()
	verify(g.on_land and absf(g.pos.y-landing.y-1.05)<.005,"land on an exposed setback below the crown")
	var y=g.gait.support(landing+Vector3.LEFT*3.)
	verify(absf(y-landing.y)<.005,"a nearby upper storey cannot pull a boot off the ledge")
	g.hud.fingers[2]="up"
	g._process(1./24.)
	g.hud.stick=Vector2.RIGHT
	g.hud.fingers[4]="stick"
	g.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	for i in 18:g._process(1./24.)
	verify(g.on_land and g.hud.fingers.is_empty() and g.hud.stick==Vector2.ZERO,"phone interruption cancels pending touch and launch")
	g.hud.fingers[3]="up"
	for i in 38:g._process([.012,.045,.02,.031][i%4])
	verify(not g.on_land and g.pos.y>landing.y+6.,"launch remains available at variable frame times")

func check():
	g.set_process(false)
	c=g.world.city
	for i in 10:g._process(1./60.)
	orbit_test()
	interaction_test()
	movement_test()
	terrace_test()
	quit(failures)
