extends RefCounted
# Build the crests and split pauldrons once. Each part uses a bone
# attachment so the armour follows the same joint as its fabric layer.
var alloy=StandardMaterial3D.new()
var core=StandardMaterial3D.new()
var rig
var ice=false

func equip(actor):
	rig=actor.rig
	ice=actor.cold
	alloy.albedo_color=Color("acc8de") if ice else Color("ad6633")
	alloy.metallic=.74
	alloy.roughness=.29
	alloy.cull_mode=BaseMaterial3D.CULL_DISABLED
	core.albedo_color=actor.accent
	core.emission_enabled=true
	core.emission=actor.accent
	core.emission_energy_multiplier=1.65
	core.cull_mode=BaseMaterial3D.CULL_DISABLED
	var plates=Color("b8ced9") if ice else Color("862633")
	var fabric=Color("1a455e") if ice else Color("4a111d")
	var seam=Color("59edff") if ice else Color("ff672f")
	var palette={
		"Acier bleui":plates,"Titane • minuit":plates.darkened(.19),
		"Indigo • panneaux":plates,"Polymère":plates.darkened(.33),
		"Chanfreins • titane":alloy.albedo_color,"Passepoil • satin":seam,
		"Velours • améthyste":fabric,"Satin • violet":seam,
		"Lumière • spectre":actor.accent,"Onyx • maille extensible":fabric.darkened(.44)
	}
	var shared={}
	for mesh in actor.hero.find_children("*","MeshInstance3D",true,false):
		if mesh.name.begins_with("04"):
			mesh.hide()
			continue
		for i in mesh.mesh.get_surface_count():
			var base=mesh.get_active_material(i)
			var key=base.resource_name
			if key not in palette:continue
			if not shared.has(key):
				var mat=base.duplicate()
				mat.albedo_color=palette[key]
				if key in ["Lumière • spectre","Passepoil • satin"]:
					mat.emission_enabled=true
					mat.emission=actor.accent
					mat.emission_energy_multiplier=1.5 if key=="Lumière • spectre" else .28
				shared[key]=mat
			mesh.set_surface_override_material(i,shared[key])
	var helm=attach("Head")
	var chest=attach("Chest")
	for sign_x in [-1.,1.]:
		var shoulder=attach("ClavicleL" if sign_x>0. else "ClavicleR")
		var s=sign_x
		var point=Vector3(s*(.19 if ice else .158),.29 if ice else .24,-.119)
		blade(helm,Vector3(.071*s,.038,.051),Vector3(.103*s,-.055,-.032),point,.037,alloy)
		if ice:
			blade(helm,Vector3(.038*s,.084,.085),Vector3(.086*s,.043,.017),Vector3(.099*s,.249,-.081),.017,alloy)
		blade(shoulder,Vector3(s*.024,.072,.089),Vector3(s*.199,-.073,.1),Vector3(s*.31,.1 if ice else .035,-.056),.1,alloy)
		blade(shoulder,Vector3(s*.13,.081,.05),Vector3(s*.24,.039,.083),Vector3(s*.235,.205 if ice else .121,-.095),.044,alloy)
		blade(chest,Vector3(.011*s,.116,.151),Vector3(.052*s,.205,.149),Vector3(.202*s,.27,.078),.019,alloy)
		blade(chest,Vector3(0.,.077,.158),Vector3(.038*s,.179,.168),Vector3(0.,.225,.166),.009,core)

func attach(key):
	var node=BoneAttachment3D.new()
	rig.add_child(node)
	node.bone_name=key
	return node

func blade(socket,a,b,c,thickness,mat):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var mid=(a+b+c)/3.
	var normal=(b-a).cross(c-a).normalized()*thickness
	for side in [-1.,1.]:
		var ridge=mid+normal*side
		for pair in [[a,b],[b,c],[c,a]]:
			if side<0.:pair.reverse()
			for v in [pair[0],pair[1],ridge]:st.add_vertex(v)
	st.generate_normals()
	var obj=MeshInstance3D.new()
	obj.mesh=st.commit()
	socket.add_child(obj)
