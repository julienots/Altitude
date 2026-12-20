extends MeshInstance3D
# All sparks, ribbons, glyphs and light halos share a depth-tested draw.
var batch = ImmediateMesh.new()
var view:Basis
var eye:Vector3
var started=false

func _ready():
	mesh=batch
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://plasma.gdshader")
	material_override=mat
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func begin(cam):
	view=cam.global_basis
	eye=cam.global_position
	batch.clear_surfaces()
	started=false

func quad(a,b,c,d,col,radial=false):
	if not started:
		batch.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		started=true
	var h=1. if radial else 0.
	batch.surface_set_color(col)
	batch.surface_set_uv(Vector2(-1,-h))
	batch.surface_add_vertex(a)
	batch.surface_set_uv(Vector2(1,-h))
	batch.surface_add_vertex(b)
	batch.surface_set_uv(Vector2(1,h))
	batch.surface_add_vertex(c)
	batch.surface_set_uv(Vector2(-1,-h))
	batch.surface_add_vertex(a)
	batch.surface_set_uv(Vector2(1,h))
	batch.surface_add_vertex(c)
	batch.surface_set_uv(Vector2(-1,h))
	batch.surface_add_vertex(d)

func finish():
	if started:batch.surface_end()

func line(a:Vector3,b:Vector3,w:float,col:Color):
	var side=(b-a).cross(eye-a).normalized()*w
	quad(a-side,a+side,b+side,b-side,col)

func glow(p:Vector3,r:float,col:Color):
	if r<.001:return
	var x=view.x*r
	var y=view.y*r
	quad(p-x-y,p+x-y,p+x+y,p-x+y,col,true)

func spark(p,r,col):
	glow(p,r*3.6,Color(col,col.a*.48))
	glow(p,r,col)

func ring(p,x,y,w,col,n=32,phase=0.,extent=TAU):
	var prev=p+x*cos(phase)+y*sin(phase)
	for i in range(1,n+1):
		var a=phase+extent*i/n
		var point=p+x*cos(a)+y*sin(a)
		line(prev,point,w,col)
		prev=point

func glyph(p,x,y,r,t,col):
	if r<.03:return
	x*=r
	y*=r
	ring(p,x,y,r*.054,col)
	ring(p,x*.68,y*.68,r*.022,col)
	ring(p,x*.37,y*.37,r*.038,col,6,t*.63)
	for i in 6:
		var a=t+i*TAU/6.
		var dir=x*cos(a)+y*sin(a)
		var tangent=y*cos(a)-x*sin(a)
		line(p+dir*.42-tangent*.26,p+dir*.85,r*.039,col)
		line(p+dir*.85,p+dir*.42+tangent*.26,r*.039,col)
		ring(p,x*1.12,y*1.12,r*.03,col,4,-t+i*TAU/6.,.65)
		spark(p+dir*.85,.066*r,col)
	glow(p,1.52*r,Color(col,col.a*.31))
	spark(p,.28*r,col)

# Steel plates have tapered tips, a bevel, and a dark recessed spine.
static func plate_mesh():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var loop=[Vector2(-.15,-.44),Vector2(.065,-.54),Vector2(.155,-.22),Vector2(.118,.37),Vector2(-.07,.53),Vector2(-.165,.29)]
	for side in [-1.,1.]:
		for i in 6:
			var a=loop[i]
			var b=loop[(i+1)%6]
			var v=Vector3(a.x,.0,a.y)
			var u=Vector3(b.x,.0,b.y)
			var s=v*.74+Vector3.UP*.049*side
			var q=u*.74+Vector3.UP*.049*side
			st.set_color(Color("92a6c2") if i%2 else Color("506581"))
			for k in [v,u,q,q,s,v]:st.add_vertex(k)
			st.set_color(Color("354357") if i%3 else Color("242a40"))
			for k in [s,q,Vector3.UP*.068*side]:st.add_vertex(k)
	st.generate_normals()
	var steel=StandardMaterial3D.new()
	steel.vertex_color_use_as_albedo=true
	steel.cull_mode=BaseMaterial3D.CULL_DISABLED
	steel.metallic=.83
	steel.roughness=.26
	st.set_material(steel)
	return st.commit()

static func sentry_mesh():
	# Combine the four fins and the core housing into a single static mesh.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box=BoxMesh.new().get_mesh_arrays()
	for i in 8:
		var axis=Basis(Vector3.BACK,PI*.25+i*PI*.25)
		for j in 5:
			if i%2==1 and j>0 and j<4:continue
			var center=[Vector3(.32,0,0),Vector3(.68,0,-.045),Vector3(.83,.1,.02),Vector3(.42,0,.235),Vector3(.59,0,-.17)][j]
			var size=[Vector3(.38,.28,.5),Vector3(.60,.23,.26),Vector3(.19,.57,.17),Vector3(.093,.27,.075),Vector3(.067,.54,.11)][j]
			st.set_color([Color("344454"),Color("243145"),Color("9da8bb"),Color("ff743b"),Color("4a5368")][j])
			for index in box[Mesh.ARRAY_INDEX]:
				var local=box[Mesh.ARRAY_VERTEX][index]
				var point=center+local*size
				if j==1 or j==2:
					point.x+=.37*point.y
					point.z-=.23*local.x+.19*absf(local.y)
					point.y*=1.-.73*local.x
				st.add_vertex(axis*point)
	st.generate_normals()
	var alloy=StandardMaterial3D.new()
	alloy.vertex_color_use_as_albedo=true
	alloy.metallic=.62
	alloy.roughness=.32
	st.set_material(alloy)
	return st.commit()
