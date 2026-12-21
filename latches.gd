extends Node3D
# Temporary articulated shells. Each group is built once in the local
# coordinate frame of a bone and follows that bone until its seams close.
const SHELL=preload("res://latches.gdshader")
var groups=[]
var game
var tool:SurfaceTool
var vertices=0

func build(owner_game):
	game=owner_game
	# Rib guards and overlapping abdominal bands. (Top, height, radii, start.)
	group("Chest",Vector2.ZERO,Vector2.ZERO,[
		[.265,.096,.246,.151,.407],[.172,.092,.237,.16,.454],
		[.082,.085,.209,.149,.521]],.051)
	group("Spine",Vector2.ZERO,Vector2.ZERO,[
		[.174,.079,.185,.146,.551],[.099,.074,.178,.14,.586],
		[.027,.073,.181,.137,.622]],.045)
	for s in [-1,1]:
		var suffix="L" if s>0 else "R"
		var delay=maxf(s,0.)*.036
		group("Arm"+suffix,Vector2.ZERO,Vector2(-.171*s,.12),[
			[.064,.084,.093,.104,.48+delay],[-.016,.078,.099,.108,.54+delay],
			[-.09,.062,.096,.093,.58+delay]],.021)
		group("Elbow"+suffix,Vector2.ZERO,Vector2(-.03*s,-.244),[
			[-.024,.071,.082,.084,.694+delay],[-.089,.065,.078,.081,.732+delay],
			[-.15,.06,.073,.074,.772+delay],[-.208,.058,.068,.07,.813+delay]],.016)
		group("Knee"+suffix,Vector2.ZERO,Vector2(-.125*s,.064),[
			[.025,.103,.094,.1,.849+delay],[-.072,.095,.096,.103,.89+delay],
			[-.163,.09,.087,.096,.922+delay],[-.248,.088,.083,.086,.956+delay],
			[-.329,.078,.079,.078,.99+delay]],.024)
	group("Head",Vector2(.005,.039),Vector2.ZERO,[
		[.259,.061,.099,.132,1.054],[.199,.045,.099,.133,1.086],
		[.131,.047,.098,.135,1.129],[.085,.06,.098,.128,1.155]],.017)
	hide()

func group(key,center,slope,rows,point):
	vertices=0
	tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows:
		for side in [-1.,1.]:
			panel(center,slope,row,point,side,key=="Head")
	var part=MeshInstance3D.new()
	part.mesh=tool.commit()
	var mat=ShaderMaterial.new()
	mat.shader=SHELL
	mat.set_shader_parameter("pivot",center)
	mat.set_shader_parameter("slope",slope)
	mat.set_shader_parameter("helmet",key=="Head")
	part.material_override=mat
	part.extra_cull_margin=.21
	add_child(part)
	groups.append({"part":part,"id":game.bones[key],"mat":mat,"start":rows[0][4]-.132,"end":rows[-1][4]+.269})
	tool=null

func panel(center,slope,row,point,side,helmet):
	var start=vertices
	var edges=[0.,.068,.17,.85,.954,1.]
	var count=21 if helmet else 15
	for j in edges.size():
		var v=edges[j]
		for i in count:
			var u=float(i)/float(count-1)
			var angle=lerpf(.021,3.124,u)+.038*sin(v*PI)
			var lip=.004*sin(v*PI)-(.006 if i==0 or i==count-1 or v==0. or v==1. else 0.)
			var y=row[0]-row[1]*v-point*pow(1.-u,5.)
			var c=center+slope*y
			var curve=1.
			var rise=.114-v*.27
			if helmet:
				# Curve each leaf over the crown, narrow the cheeks and leave
				# the two narrow eye slots open between the brow and jaw.
				var dome=clampf((y-.135)/.146,-.94,.97)
				curve=sqrt(1.-dome*dome)
				rise+=dome*1.35
				if y<.133:
					y-=.014*sin(u*PI)*sin(u*PI)
					c.y+=.018*(1.-curve)
			var x=c.x+side*(row[2]+lip)*sin(angle)*curve
			var z=c.y+(row[3]+lip)*cos(angle)*curve
			var normal=Vector3(side*sin(angle),rise,cos(angle))
			if j==0 or j==5:normal.y+=1.45 if j==0 else -1.45
			if i==0:normal.x-=side
			tool.set_normal(normal.normalized())
			tool.set_uv(Vector2(u,v))
			tool.set_uv2(Vector2(row[4],side))
			tool.add_vertex(Vector3(x,y,z))
			vertices+=1
			if i>0 and j>0:
				var k=start+j*count+i
				for idx in [k-count-1,k-count,k,k-count-1,k,k-1]:tool.add_index(idx)

func fit(clock):
	show()
	for g in groups:
		g.part.visible=clock>g.start and clock<g.end
		if not g.part.visible:continue
		g.part.global_transform=game.rig.global_transform*game.rig.get_bone_global_pose(g.id)
		g.mat.set_shader_parameter("clock",clock)
