extends SceneTree
var g
var p
var city
var fire
var ice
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

func frames(count,dt=1./60.):
	for i in count:g._process(dt)

func orientation(actor,joint):
	return actor.rig.get_bone_pose_rotation(actor.bones[joint])

func pier():
	var center=city.ORIGIN+Vector3(0.,1.05,-202.)
	verify(city.near(center) and city.address(center)=="VILLAS DU NORD","northern quay connects to the district")
	for b in city.Quay.ROOFS:
		var x=b[0]
		if b[4]==3.8:x-=4.6
		var point=city.ORIGIN+Vector3(x,0.,b[1])
		verify(absf(g.world.ground(point)-city.ORIGIN.y-b[4])<.001,"walkable roof "+str(b[0])+" / "+str(b[4]))
		verify(not city.allowed(point,city.ORIGIN.y),"solid wall at street height")
	for s in [-1.,1.]:
		verify(not city.allowed(city.ORIGIN+Vector3(s*22.2,0.,-206.47),city.ORIGIN.y),"pool edge blocks walking through the water")
	verify(city.allowed(center,city.ORIGIN.y),"clear path to the jetty")

func encounter():
	var initial=g.pos
	frames(20)
	verify(not fire.engaged and not ice.engaged and p.guard==1.,"civilians are not attacked")
	verify(not p.training and p.drones.all(func(d):return not d.node.visible and d.life==0.),"no training targets inside Port Azur")
	g.suit.equip(true)
	g.heading=0.
	var camera=g.camera.basis
	frames(16)
	var leg=orientation(fire,"KneeL")
	var arm=orientation(fire,"ArmR")
	var cape=orientation(fire,"Mid4")
	frames(16)
	verify(fire.engaged and not ice.engaged and fire.unit.life>0. and g.hud.rival_title=="BRAISE","only the local rival engages")
	verify(fire.rig!=g.rig and fire.rig.get_bone_count()==g.rig.get_bone_count() and fire.gait!=g.gait,"same skeletal layout with independent gait controllers")
	verify(leg.angle_to(orientation(fire,"KneeL"))>.14 and arm.angle_to(orientation(fire,"ArmR"))>.13 and cape.angle_to(orientation(fire,"Mid4"))>.015,"legs, arms and cape animate during the approach")
	verify(fire.pos.distance_to(g.pos)<fire.home.distance_to(g.pos)-1.9 and g.pos.is_equal_approx(initial),"opponent closes distance without dragging player")
	frames(90)
	verify(fire.charge>.21 and fire.shots==0 and p.guard==1. and g.hud.warning>0.,"visible warning precedes a real projectile")
	frames(30)
	verify(fire.shots==1 and fire.dart_age>=0. and p.guard==1.,"projectile has a flight time")
	frames(21)
	verify(p.guard<.7 and p.shield_hits==1 and g.impact>.02,"unblocked projectile affects armour and body")
	frames(74)
	verify(fire.launches>=1 and not fire.on_land and fire.pos.y>city.ORIGIN.y+1.6,"opponent pushes off and flies")
	verify(g.camera.basis.is_equal_approx(camera),"combat never steers the camera")
	g.hud.pulse=true
	frames(13)
	verify(fire.unit.life<fire.MAX_LIFE and fire.impact>.2,"shockwave pushes back and staggers the opponent")
	g.hud.request="solar"
	frames(40)
	verify(p.beam and p.target==fire.unit and fire.unit.life<2.6,"beam locks onto the visible opponent")
	var life=fire.unit.life
	p.hit(fire.unit,life+.1,Vector3.UP)
	verify(not fire.visible and not fire.engaged and fire.delay>19.,"defeated rival leaves the encounter")
	frames(48)
	verify(not fire.visible and p.target==null,"no continued lock on a defeated rival")

func second_encounter():
	g.hud.clear_input()
	g.on_land=true
	g.pos=city.ORIGIN+Vector3(0.,1.05,-202.)
	g.heading=0.
	g.velocity=Vector3.ZERO
	g.inertia=Vector3.ZERO
	var was=p.shield_hits
	frames(66,1./30.)
	verify(ice.engaged and ice.charge>.3 and g.hud.rival_title=="GIVRE","second encounter on the quay")
	verify(not ice.can_see(city.ORIGIN+Vector3(30.,1.1,-226.)),"villa obstructs line of sight")
	g.hud.request="arcane"
	frames(25,1./30.)
	verify(p.mode=="arcane" and p.shield.visible and ice.shots>0 and p.shield_hits==was,"shield intercepts a charged shot")
	frames(36,1./30.)
	verify(ice.unit.life<ice.MAX_LIFE,"homing shots hit the second rival")
	g.hud.request="metal"
	g.hud.fingers[0]="metal"
	frames(20,1./30.)
	verify(p.target==ice.unit and p.mode=="metal","magnetic hold can acquire the rival")
	g.hud.clear_input()
	g.suit.equip(false)
	frames(2)
	verify(not ice.engaged and not ice.visible and ice.dart_age<0.,"changing to civilian cancels opponent fire")
	g.pos=Vector3(-376.,60.,148.)
	g.on_land=false
	frames(3)
	verify(p.training and p.drones.all(func(d):return d.node.visible),"training targets still available outside town")

func reaction():
	g.suit.equip(true)
	for hz in [30.,60.,120.]:
		for side in [-1.,1.]:
			g.flinch_time=1.
			g.react(Vector3(side,0.,.9),1.)
			var torso=0.
			var head=0.
			var tm=0.
			var hm=0.
			for i in int(.58*hz):
				g._process(1./hz)
				if g.impact>torso:
					torso=g.impact
					tm=(i+1)/hz
				if g.head_echo>head:
					head=g.head_echo
					hm=(i+1)/hz
			verify(torso>.96 and head>.96 and hm>tm and g.head_echo<.001 and g.impact<.001 and g.impact_side*side>0.,"directional stagger and delayed head recovery "+str(side)+" at "+str(hz)+" Hz")

func check():
	g.set_process(false)
	p=g.powers
	city=g.world.city
	fire=p.rivals[0]
	ice=p.rivals[1]
	pier()
	encounter()
	second_encounter()
	reaction()
	quit(failures)
