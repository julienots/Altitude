extends Node3D
const N=224
const STEP=8
const SIDE=N*STEP
const TEX=preload("res://ocean.png")
var water=ShaderMaterial.new()
var heights=PackedFloat32Array()
var relief=ImageTexture.new()
const DIVISIONS=4
const GRID=int(N/DIVISIONS)
var sun=DirectionalLight3D.new()
var rock=ShaderMaterial.new()
var tiles=[]
var last_tile=Vector2i(-100,-100)

func _ready():
	var sky=Sky.new()
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	var clouds=ShaderMaterial.new()
	clouds.shader=preload("res://horizon.gdshader")
	clouds.set_shader_parameter("pattern",TEX)
	sky.sky_material=clouds
	var env=Environment.new()
	env.sky=sky
	env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(.84,.9,1.)
	env.ambient_light_energy=.73
	env.fog_enabled=true
	env.fog_density=.0014
	env.fog_light_color=Color(.64,.73,.81)
	env.fog_sky_affect=0.
	var we=WorldEnvironment.new()
	we.environment=env
	add_child(we)

	add_child(sun)
	sun.look_at(Vector3(-.48,-.38,1.))
	sun.light_energy=1.86
	sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance=13.
	sun.shadow_bias=.027
	sun.shadow_normal_bias=.58
	sun.light_color=Color("ffdeae")
	var rim=DirectionalLight3D.new()
	add_child(rim)
	rim.look_at(Vector3(.5,-.5,-1.))
	rim.light_color=Color("aacfff")
	rim.light_energy=.63
	var ocean=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2.ONE*4800
	ocean.mesh=plane
	ocean.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.shader=preload("res://water.gdshader")
	water.set_shader_parameter("pattern",TEX)
	water.set_shader_parameter("shock",Vector3.ZERO)
	ocean.material_override=water
	add_child(ocean)
	ocean.name="Sea"
	# Share the terrain meshes, but bound each sector separately. The camera
	# can reject surfaces behind the player and outside the viewing frustum.
	build_islands()
	rock.shader=preload("res://rock.gdshader")
	rock.set_shader_parameter("pattern",TEX)
	rock.set_shader_parameter("relief",relief)
	for z in DIVISIONS:
		for x in DIVISIONS:
			var land=sector(x*GRID,z*GRID)
			if not land: continue
			for iz in range(-1,2):
				for ix in range(-1,2):
					var obj=MeshInstance3D.new()
					obj.mesh=land
					obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					obj.position=Vector3(ix*SIDE,0,iz*SIDE)
					add_child(obj)
					tiles.append(obj)
	follow(Vector3.ZERO)

func follow(p):
	$Sea.position=Vector3(p.x,0,p.z)
	water.set_shader_parameter("hero",p)
	rock.set_shader_parameter("hero",p)
	var cell=Vector2i(roundi(p.x/SIDE),roundi(p.z/SIDE))
	if last_tile==cell:return
	last_tile=cell
	for tile in tiles:
		# Wrap by a full three periods, so no visible sectors are replaced.
		var old=tile.position
		var ix=posmod(roundi(old.x/SIDE)-cell.x+1,3)-1
		var iz=posmod(roundi(old.z/SIDE)-cell.y+1,3)-1
		tile.position=Vector3((cell.x+ix)*SIDE,0,(cell.y+iz)*SIDE)

func h(x,z):
	return heights[posmod(x,N)+posmod(z,N)*N]

func ground(p):
	var x=p.x/STEP+N*.5
	var z=p.z/STEP+N*.5
	var a=floori(x)
	var b=floori(z)
	x-=a
	z-=b
	var v=h(a+1,b+1)
	if x+z<1.:
		v=h(a,b)
		return maxf(0.,v+(h(a+1,b)-v)*x+(h(a,b+1)-v)*z)
	return maxf(0.,v+(h(a,b+1)-v)*(1.-x)+(h(a+1,b)-v)*(1.-z))

func build_islands():
	var noise=FastNoiseLite.new()
	noise.frequency=.0058
	noise.fractal_octaves=5
	noise.seed=927
	for z in N:
		for x in N:
			var u=(x-N*.5)*STEP
			var v=(z-N*.5)*STEP
			var f=noise.get_noise_2d(u,v)
			var g=noise.get_noise_2d(u*.32,v*.32)
			var coast=smoothstep(0.,180.,SIDE*.5-maxf(absf(u),absf(v)))
			var y=(f*.49+g+.025)*coast-(1.-coast)*.6
			heights.append(y*78.+maxf(y,0.)*y*78.)
	var map=Image.create(N,N,false,Image.FORMAT_RGBA8)
	for z in N:
		for x in N:
			var shade=0.
			for k in range(1,18):
				var high=h(x+roundi(k*.48),z-k)-h(x,z)-k*STEP*.38
				shade=maxf(shade,clampf(high/(k*3.+4.),0.,1.))
			map.set_pixel(x,z,Color(clampf(.33+h(x,z)/240.,0.,1.),shade,0))
	map.resize(N*3,N*3,Image.INTERPOLATE_BILINEAR)
	relief.set_image(map)
	water.set_shader_parameter("relief",relief)

func sector(start_x,start_z):
	var verts=PackedVector3Array()
	var normals=PackedVector3Array()
	var inds=PackedInt32Array()
	for z in range(start_z,start_z+GRID+1):
		for x in range(start_x,start_x+GRID+1):
			verts.append(Vector3((x-N*.5)*STEP,h(x,z),(z-N*.5)*STEP))
			normals.append(Vector3(h(x-1,z)-h(x+1,z),2*STEP,h(x,z-1)-h(x,z+1)).normalized())
			if z<start_z+GRID and x<start_x+GRID and maxf(maxf(h(x,z),h(x+1,z)),maxf(h(x,z+1),h(x+1,z+1)))>0.:
				var a=(x-start_x)+(z-start_z)*(GRID+1)
				inds.append_array(PackedInt32Array([a,a+1,a+GRID+1,a+1,a+GRID+2,a+GRID+1]))
	if inds.is_empty():return null
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=inds
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,rock)
	return mesh
