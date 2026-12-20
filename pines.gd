extends RefCounted

# A common mesh of radial boughs, grouped by stand for frustum culling.
# The needle mask is built once. No high resolution tree textures.
var rng=RandomNumberGenerator.new()

func needles():
	var image=Image.create(128,128,false,Image.FORMAT_RGBA8)
	image.fill(Color(1.,1.,1.,0.))
	for k in 98:
		var y=rng.randf_range(0.,119.)
		var side=1. if k%2 else -1.
		var extent=side*(1.-pow(y/128.,1.68))*rng.randf_range(31.,63.)
		var shade=rng.randf_range(.63,1.)
		for i in 53:
			var u=i/52.
			var px=roundi(64.+u*extent)
			var py=roundi(y+u*(11.+absf(extent)*.45))
			for j in 9:
				var x=clampi(px+rng.randi_range(-2,2),0,127)
				var v=clampi(py+rng.randi_range(-2,4),0,127)
				image.set_pixel(x,v,Color(shade,shade,shade,1.))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func foliage():
	var branches=SurfaceTool.new()
	branches.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 60:
		var v=(k/60.)
		var y=.14+.85*v
		var bough=Vector3.RIGHT.rotated(Vector3.UP,k*2.39+rng.randf_range(-.25,.25))
		var length=rng.randf_range(.134,.216)*pow(1.-v,.56)
		var width=Vector3.UP.cross(bough)*length*.52
		var stem=Vector3.UP*y
		var end=stem+bough*length+Vector3.UP*length*(v-.59)
		var droop=Vector3.DOWN*length*.42
		for side in [1.,-1.]:
			var edge=side*width+droop
			var points=[stem,end,stem+edge,end+edge]
			var color=Color("18292a").lerp(Color("87915b"),rng.randf_range(.51,.91)*(.39+.61*v))
			for j in [0,1,2,2,3,1]:
				branches.set_uv(Vector2(.5+side*.5*float(j>=2),j%2))
				branches.set_color(color*(.55 if j%2==0 else 1.))
				branches.add_vertex(points[j])
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://needles.gdshader")
	mat.set_shader_parameter("bough",needles())
	branches.set_material(mat)
	var mesh=branches.commit()
	var bark=SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		for j in [0,1,2,2,3,1]:
			var dir=Vector3.RIGHT.rotated(Vector3.UP,(i+j%2)*TAU/6.)
			bark.add_vertex(dir*(.011 if j<2 else .002)+Vector3.UP*(-.06 if j<2 else .96))
	var trunk=StandardMaterial3D.new()
	trunk.cull_mode=BaseMaterial3D.CULL_DISABLED
	trunk.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	trunk.albedo_color=Color("342c22")
	bark.set_material(trunk)
	return bark.commit(mesh)

func populate(world):
	rng.seed=1772
	var pine=foliage()
	var groups={}
	for i in 56:
		var offset=Vector2.UP.rotated(rng.randf()*TAU)*rng.randf_range(42.,202.)
		if i<4:offset=[Vector2(22,-39),Vector2(-28,-28),Vector2(8,-74),Vector2(-8,-111)][i]
		for k in 15:
			var v=offset+Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf_range(2.,21.)
			if v.length()<29. or absf(v.y-6.)<7.:continue
			var xz=v+world.MEADOW
			var p=Vector3(xz.x,0.,xz.y)
			p.y=world.ground(p)
			if p.y<3. or p.y>88.:continue
			var size=rng.randf_range(4.3,14.)*lerpf(.65,1.,smoothstep(27.,61.,v.length()))
			var section=Vector2i(floori(v.x/87.),floori(v.y/87.))
			if not groups.has(section):groups[section]=[]
			groups[section].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU)*size,p))
	for trees in groups.values():
		var forest=MultiMeshInstance3D.new()
		var grove=MultiMesh.new()
		grove.transform_format=MultiMesh.TRANSFORM_3D
		grove.mesh=pine
		grove.instance_count=trees.size()
		for i in trees.size():grove.set_instance_transform(i,trees[i])
		forest.multimesh=grove
		world.foliage.append(grove)
		forest.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		forest.visibility_range_end=520.
		world.add_child(forest)
