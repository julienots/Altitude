extends Node3D
const Data=preload("res://city/map.gd")
const Quay=preload("res://city/quay_map.gd")
const ORIGIN=Vector3(392.,9.,320.)
const SPAWN=ORIGIN+Vector3(-9.46,0.,18.)
const STEP=64.
var mat=ShaderMaterial.new()
var clock=0.
var boxes={}
var details=[]
var level=0
var props={}
var structures
var game
var furniture={}
var street=AudioStreamPlayer.new()
var hum=0.

func _ready():
	position=ORIGIN
	game=get_parent().get_parent()
	mat.shader=preload("res://city/urban.gdshader")
	mat.set_shader_parameter("asphalt",preload("res://city/asphalt_02_diff_1k.jpg"))
	mat.set_shader_parameter("leaves",preload("res://city/foliage.png"))
	mat.set_shader_parameter("grain",preload("res://city/asphalt_02_nor_gl_1k.jpg"))
	mat.set_shader_parameter("paving",preload("res://city/concrete_pavement_diff_1k.jpg"))
	mat.set_shader_parameter("stone",preload("res://city/concrete_wall_004_diff_1k.jpg"))
	mat.set_shader_parameter("brick",preload("res://city/red_bricks_02_diff_1k.jpg"))
	mat.set_shader_parameter("sky",preload("res://landscape/sunflowers_puresky_1k.hdr"))
	mat.set_shader_parameter("shade",preload("res://city/shade.png"))
	mat.set_shader_parameter("signs",preload("res://city/signs.png"))
	mat.set_shader_parameter("district",ORIGIN)
	structures=preload("res://city/district.glb").instantiate()
	add_child(structures)
	var villas=preload("res://city/quay.glb").instantiate()
	structures.add_child(villas)
	for obj in structures.find_children("*","MeshInstance3D",true,false):
		obj.material_override=mat
		if obj.name.begins_with("Detail"):
			obj.visibility_range_end=118.
			details.append(obj)
			obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for index in Data.WALLS.size():
		var b=Data.WALLS[index]
		var cell=Vector2i(floori(b[0]/STEP),floori(b[1]/STEP))
		if not boxes.has(cell):boxes[cell]=[]
		boxes[cell].append([AABB(Vector3(b[0]-b[2]*.5,0.,b[1]-b[3]*.5),Vector3(b[2],b[4]+.058,b[3])),Data.PROFILES[index]])

	setup()
	street.stream=preload("res://city/street.wav")
	street.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	street.stream.loop_end=roundi(street.stream.get_length()*street.stream.mix_rate)
	street.volume_db=-80.
	add_child(street)
	if DisplayServer.get_name()!="headless":street.play()

func _exit_tree():
	street.stop()

func street_sound(dt,v):
	var across=maxf(absf(v.x),absf(v.z))
	var gain=(1.-smoothstep(193.,236.,across))*(1.-smoothstep(1.7,99.,v.y))
	gain*=.24+.38*(1.-smoothstep(2.,16.,traffic.closest))
	hum=lerpf(hum,gain,1.-exp(-dt*5.))
	street.volume_db=-80. if game.hud.muted else linear_to_db(maxf(.0001,hum))

func register_prop(a,width,depth,height):
	var extent=Vector2(width,depth)
	if a.size()>=4 and a[2]!=0:extent=Vector2(depth,width)
	extent+=Vector2(.30,.30)
	var center=Vector2(a[0],a[1])
	var rect=Rect2(center-extent,extent*2.)
	index_rect(furniture,rect,[rect,height])

func index_rect(table:Dictionary,rect:Rect2,value:Array):
	var a=Vector2i((rect.position/8.).floor())
	var b=Vector2i((rect.end/8.).floor())
	for x in range(a.x,b.x+1):
		for z in range(a.y,b.y+1):
			var k=Vector2i(x,z)
			if not table.has(k):table[k]=[]
			table[k].append(value)

func street_object(p:Vector3)->float:
	var center=Vector2(p.x-ORIGIN.x,p.z-ORIGIN.z)
	var cell=Vector2i((center/8.).floor())
	var h=0.
	if furniture.has(cell):
		for obj in furniture[cell]:
			if obj[0].has_point(center):h=maxf(h,obj[1])
	return h

func near(p):
	var x=absf(p.x-ORIGIN.x)
	var z=p.z-ORIGIN.z
	return (x<201. and absf(z)<201.) or (x<=36. and z<=-201. and z>=-230.)

func roof(p,r=0.):
	var v=p-ORIGIN
	if v.z< -201. and absf(v.x)<36.:
		var highest=0.
		for b in Quay.ROOFS:
			if absf(v.x-b[0])<=b[2]*.5+r and absf(v.z-b[1])<=b[3]*.5+r:
				highest=maxf(highest,ORIGIN.y+b[4])
		return highest
	var id=Vector2i(floori(v.x/STEP),floori(v.z/STEP))
	if boxes.has(id):
		for item in boxes[id]:
			var b:AABB=item[0]
			if v.x>=b.position.x-r and v.x<=b.end.x+r and v.z>=b.position.z-r and v.z<=b.end.z+r:
				var x=absf(v.x-b.get_center().x)
				var z=absf(v.z-b.get_center().z)
				var floor_y=ORIGIN.y+b.size.y
				# Same rounded rectangles and step heights as the generated mesh.
				# Each inset exposes part of the level below it as a terrace.
				if not item[1].is_empty():
					var terrace=0.
					for tier in item[1]:
						var core=b.size.x*.5-tier[0]-tier[1]
						var dx=maxf(0.,x-core)
						var dz=maxf(0.,z-core)
						if dx*dx+dz*dz>(tier[1]+r)*(tier[1]+r):return terrace
						terrace=ORIGIN.y+tier[2]
				if b.size.y>54. and x<b.size.x*.11+r and z<b.size.z*.09+r:return floor_y+2.842
				if x<b.size.x*.19+r and z<b.size.z*.15+r:return floor_y+1.627
				if absf(x-b.size.x*.29)<1.12+r and absf(z-b.size.z*.12)<.905+r:return floor_y+1.002
				return floor_y
	return 0.

func floor_at(p):
	var z=roof(p)
	if z>0.:return z
	var v=p-ORIGIN
	var d=minf(absf(wrapf(v.x,-32.,32.)),absf(wrapf(v.z,-32.,32.)))
	return ORIGIN.y+(.122*smoothstep(6.26,6.53,d) if maxf(absf(v.x),absf(v.z))<192. else 0.)

func address(p):
	var v=p-ORIGIN
	if absf(v.x)<=36. and v.z<=-200. and v.z>=-230.:return "VILLAS DU NORD"
	if maxf(absf(v.x),absf(v.z))>201.:return ""
	if v.y>42.:return "PORT AZUR"
	for park in Data.PARKS:
		if absf(v.x-park[0])<21. and absf(v.z-park[1])<21.:return "JARDINS DU PORT"
	var east=clampi(roundi(v.x/64.),-3,3)
	var south=clampi(roundi(v.z/64.),-3,3)
	if absf(v.x-east*64.)<absf(v.z-south*64.):
		return ["QUAI OUEST","AV. DES DUNES","RUE DES QUAIS","AV. DU PARC","AV. DU LEVANT","RUE DE LA GARE","QUAI EST"][east+3]
	return ["QUAI NORD","RUE DU CAP","RUE DES HALLES","RUE DU PHARE","RUE DU CINÉMA","AV. DU PORT","QUAI SUD"][south+3]

func allowed(p,feet,margin=.48,old=Vector3.INF):
	if not near(p):return true
	var y=feet-ORIGIN.y
	if roof(p,margin)>=feet+.22:return false
	if y<7.6 and street_object(p)>y:return false
	return y>1.69 or vehicle_free(p,old)

func slide(old:Vector3,p:Vector3)->Vector3:
	if not near(p):return p
	# Split a low, fast pass so a narrow lamp or tree cannot be skipped.
	if old.y<ORIGIN.y+9. and old.distance_squared_to(p)>.16:
		var count=ceili(old.distance_to(p)/.39)
		var step=(p-old)/count
		var point=old
		for i in count:
			var next=resolve(point,point+step)
			if not is_equal_approx(next.x,point.x+step.x):step.x=0.
			if not is_equal_approx(next.z,point.z+step.z):step.z=0.
			point=next
		# Preserve exact coordinates on free axes for velocity resolution.
		return Vector3(point.x if step.x==0. else p.x,p.y,point.z if step.z==0. else p.z)
	return resolve(old,p)

func resolve(old,p):
	var feet=old.y-1.05
	# A glancing descent just outside a roof can enter the safety margin.
	# Let the hero move out without crossing the physical footprint.
	var margin=.0 if roof(old,.48)>=feet+.22 else .48
	if allowed(p,feet,margin,old):return p
	var q=Vector3(old.x,p.y,old.z)
	q.x=p.x
	if not allowed(q,feet,margin,old):
		q.x=old.x
	q.z=p.z
	if not allowed(q,feet,margin,old):q.z=old.z
	return q

func tick(dt,p,quality,draw):
	queued+=dt
	if not draw:return
	var v=p-ORIGIN
	if maxf(absf(v.x),absf(v.z))<=400.:clock=fposmod(clock+queued,28.)
	visible=maxf(absf(v.x),absf(v.z))<945.
	if not visible:
		street.volume_db=-80.
		hum=0.
		queued=0.
		return
	if level!=quality:
		level=quality
		mat.set_shader_parameter("economy",level>0)
		car_mat.set_shader_parameter("economy",level>0)
		for obj in details:obj.visibility_range_end=[118.,88.,62.][quality]
		for item in shadows:item[0].visibility_range_end=item[1]*[1.,.72,.44][level]
	for b in batches.values():b.count=0
	traffic.advance(queued,v,quality,true)
	street_sound(queued,v)
	queued=0.
	for b in batches.values():b.mesh.visible_instance_count=b.count
	mat.set_shader_parameter("time",clock)
	mat.set_shader_parameter("player",v)

var traffic
var car_mat=ShaderMaterial.new()
var people_mat=ShaderMaterial.new()
var batches={}
var parking={}
var shadows=[]
var queued=0.

func setup():
	var kit=preload("res://city/kit.glb").instantiate()
	for obj in kit.find_children("*","MeshInstance3D",true,false):props[String(obj.name)]=obj.mesh
	kit.free()
	car_mat.shader=preload("res://city/vehicle.gdshader")
	car_mat.set_shader_parameter("sky",preload("res://landscape/sunflowers_puresky_1k.hdr"))
	people_mat.shader=preload("res://city/crowd.gdshader")
	for m in [people_mat,car_mat]:
		m.set_shader_parameter("shade",preload("res://city/shade.png"))
		m.set_shader_parameter("district",ORIGIN)
	traffic=preload("res://city/traffic.gd").new(self)
	for key in ["Person","Far","Sedan","Crossover","Cab"]:
		var bank=multimesh(key,240 if key in ["Person","Far"] else 156,people_mat if key in ["Person","Far"] else car_mat)
		batches[key]={"mesh":bank,"count":0}
	var entries={}
	for a in Quay.PROPS:
		register_prop([a[0],a[1]],a[2],a[3],a[4])
		if a[4]>4.:queue(entries,"Tree0",a,a[0]*2.1,1.08,Color.WHITE,.616)
	for x in [-22.2,22.2]:register_prop([x,-206.47],5.47,2.54,.065)
	for i in Data.TREES.size():
		var a=Data.TREES[i]
		register_prop(a,.144,.144,3.54*a[2])
		queue(entries,"Tree"+str(i%2),a,1.77*i,a[2],Color.WHITE)
	for key in ["Lamp","Bench","Bin","Signal"]:
		var data={"Lamp":Data.LAMPS,"Bench":Data.BENCHES,"Bin":Data.BINS,"Signal":Data.LIGHTS}[key]
		for a in data:
			if key=="Bench":register_prop(a,.91,.27,1.04)
			elif key=="Bin":register_prop(a,.29,.26,1.18)
			else:register_prop(a,.115,.115,7.6 if key=="Lamp" else 3.92)
			queue(entries,key,a,atan2(a[2],a[3]) if a.size()>2 else 0.,1.,Color.WHITE)
	for a in Data.PARKED:
		var at=Vector2(a[0],a[1])
		var half_size=Vector2(2.51,1.22) if a[2]!=0 else Vector2(1.22,2.51)
		index_rect(parking,Rect2(at-half_size,2.*half_size),[at,Vector2(a[2],a[3]),2.51,1.22])
		var color=Color(traffic.PALETTE[a[4]])
		color.a=.0
		queue(entries,"Sedan" if a[4]%3 else "Crossover",a,atan2(a[2],a[3]),1.,color,.008)
	for group in entries.values():
		var key=group[0]
		var list=group[1]
		var vehicle=key in ["Sedan","Crossover"]
		var bank=multimesh(key,list.size(),car_mat if vehicle else mat)
		for j in list.size():
			bank.set_instance_transform(j,list[j][0])
			bank.set_instance_custom_data(j,list[j][1])
		bank.visible_instance_count=list.size()
		var end=193. if key.begins_with("Tree") else (103. if key in ["Bin","Bench"] else 137.)
		var obj=get_child(-1)
		obj.visibility_range_end=end
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if key in ["Bench","Bin","Lamp"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		shadows.append([obj,end])

func queue(entries,key,a,yaw,factor,color,y=.122):
	var id=key+"_"+str(floori(a[0]/100.))+"_"+str(floori(a[1]/100.))
	if not entries.has(id):entries[id]=[key,[]]
	entries[id][1].append([Transform3D(Basis(Vector3.UP,yaw)*factor,Vector3(a[0],y,a[1])),color])

func multimesh(key,count,material):
	var bank=MultiMesh.new()
	bank.transform_format=MultiMesh.TRANSFORM_3D
	bank.use_custom_data=true
	# In GLES3 the per-instance colour multiplies the mesh vertex colours.
	bank.use_colors=true
	bank.mesh=props[key]
	bank.instance_count=count
	for i in count:bank.set_instance_color(i,Color.WHITE)
	bank.visible_instance_count=0
	var obj=MultiMeshInstance3D.new()
	obj.multimesh=bank
	obj.material_override=material
	obj.extra_cull_margin=.57
	add_child(obj)
	return bank

func place(key,v,y,yaw,scale_by,info):
	var b=batches[key]
	var i=b.count
	if i>=b.mesh.instance_count:return
	b.mesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,yaw)*Basis.from_scale(scale_by),Vector3(v.x,y,v.y)))
	b.mesh.set_instance_custom_data(i,info)
	b.count+=1

func street_height(v):
	var d=minf(absf(wrapf(v.x,-32.,32.)),absf(wrapf(v.y,-32.,32.)))
	return .122*smoothstep(6.26,6.53,d)

# When descending directly over a car or street furniture, stay airborne
# above the obstacle until the player moves to a clear landing site.
func landing_clearance(p):
	var y=p.y-1.05-ORIGIN.y
	if y>9. or not near(p):return 0.
	if y<2.8 and not vehicle_free(p):return ORIGIN.y+1.87
	var height=street_object(p)
	return ORIGIN.y+height+.09 if height>0. else 0.

func vehicle_free(p:Vector3,old:Vector3=Vector3.INF)->bool:
	var v=Vector2(p.x-ORIGIN.x,p.z-ORIGIN.z)
	var cell=Vector2i((v/8.).floor())
	if parking.has(cell):
		for car in parking[cell]:
			if in_car(car,v,old):return false
	for car in traffic.blockers:
		if in_car(car,v,old):return false
	return true

func in_car(car:Array,v:Vector2,old:Vector3)->bool:
	var diff:Vector2=v-car[0]
	if absf(diff.dot(car[1]))>=car[2] or absf(diff.cross(car[1]))>=car[3]:return false
	# A turning bumper can overlap the player between traffic ticks. Always
	# permit retreat from that one volume, never entry through another.
	if old!=Vector3.INF:
		var before:Vector2=Vector2(old.x-ORIGIN.x,old.z-ORIGIN.z)-car[0]
		if absf(before.dot(car[1]))<car[2] and absf(before.cross(car[1]))<car[3]:
			return diff.length_squared()<=before.length_squared()
	return true
