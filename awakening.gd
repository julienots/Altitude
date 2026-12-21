extends Node3D
# Éveil is independent of the selected attack and never owns the camera.
const RELEASE=.68
const GOLD=Color("ffb420")
const ARC=Color("76deff")
const PALETTE={
	"Acier bleui":"b56b22","Titane • minuit":"e9a23c","Chanfreins • titane":"fff1a7",
	"Passepoil • satin":"ffbe42","Éclipse • argent":"ffe075","Argent • facette":"ed8d19",
	"Velours • améthyste":"682020","Satin • violet":"f59925","Indigo • panneaux":"442f2b",
	"Lumière • spectre":"9cf6ff"
}
var active=false
var age=0.
var level=0.
var gather=0.
var release=0.
var surge=0.
var last_tint=-1.
var halo=MeshInstance3D.new()
var flames=ShaderMaterial.new()
var crest=MeshInstance3D.new()
var crystal=ShaderMaterial.new()
var light=OmniLight3D.new()
var audio=AudioStreamPlayer.new()
var layers=[]
@onready var game=get_parent()

func _ready():
	# Preserve the original material instances for a lossless return.
	var shared={}
	for obj in game.hero.find_children("*","MeshInstance3D",true,false):
		for i in obj.mesh.get_surface_count():
			var base=obj.get_active_material(i)
			if not base.resource_name in PALETTE:continue
			if not shared.has(base):
				var gold=base.duplicate()
				shared[base]=gold
				var tint=Color(PALETTE[base.resource_name])
				var luminous=base.resource_name in ["Passepoil • satin","Éclipse • argent","Argent • facette","Satin • violet"]
				gold.emission_enabled=base.emission_enabled or luminous
				if luminous:gold.emission=tint
				layers.append({"material":gold,"original":base,"tint":tint,"glow":luminous})
			obj.set_surface_override_material(i,shared[base])
	tint(0.)
	var bubble=SphereMesh.new()
	bubble.radial_segments=56
	bubble.rings=28
	halo.mesh=bubble
	flames.shader=preload("res://corona.gdshader")
	flames.set_shader_parameter("pattern",preload("res://ocean.png"))
	halo.material_override=flames
	crest.mesh=plumes()
	crystal.shader=preload("res://crest.gdshader")
	crest.material_override=crystal
	for obj in [halo,crest]:
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(obj)
		obj.hide()
	light.light_color=Color("ffad45")
	light.light_energy=0.
	light.omni_range=4.4
	add_child(light)
	audio.stream=preload("res://ascend.wav")
	audio.volume_db=-5.
	add_child(audio)

# A swept, faceted plume grows from the helmet. Its root follows the actual
# head bone, so looking around, banking and diving also carry the crest.
func plumes():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 19:
		var outer=i<12
		var a=TAU*(i/12. if outer else (i-12)/7.+.06)
		var radial=Vector3(sin(a),0,cos(a))
		var tangent=Vector3(cos(a),0,-sin(a))
		var root=radial*(.069 if outer else .037)
		var reach=(.18 if outer else .33)+.052*sin(i*7.42)
		var extent=(.14 if outer else .075)+.039*cos(i*4.89)
		var last=[]
		for j in 6:
			var u=j/5.
			var center=root+radial*(extent*(1.-pow(1.-u,2.)))
			center+=Vector3.UP*(u*reach)+Vector3.FORWARD*(.15*u*u+.035*u)
			var radius=.053*pow(maxf(.001,1.-u),.74)
			var row=[]
			for k in 5:
				var ang=TAU*k/5.
				row.append(center+radius*(tangent*cos(ang)+radial*sin(ang)*.76))
			if j:
				for k in 5:
					var v=(k+1)%5
					for idx in [k,v,k+5,k+5,v,v+5]:
						st.set_uv(Vector2(i*.061,u if idx>=5 else u-.2))
						st.add_vertex(row[idx-5] if idx>=5 else last[idx])
			last=row
	st.generate_normals()
	return st.commit()

func update(dt):
	var hud=game.hud
	if hud.awaken:
		hud.awaken=false
		active=not active
		age=0.
		if active and not hud.muted and DisplayServer.get_name()!="headless":audio.play()
		else:audio.stop()
	if hud.muted:audio.stop()
	age+=dt
	var was=level
	if active:
		gather=smoothstep(.0,.44,age)*(1.-smoothstep(.50,.73,age))
		level=maxf(was,smoothstep(.46,.79,age))
		release=smoothstep(.57,.72,age)*(1.-smoothstep(.79,1.36,age))
		surge=smoothstep(.48,.71,age)*(1.-smoothstep(.71,1.04,age))
		if age>=RELEASE and age-dt<RELEASE:
			for d in game.powers.opponents:
				var delta=d.node.position-game.pos
				if d.life>0. and delta.length()<24.:
					game.powers.hit(d,.32,delta.normalized()*36.)
	else:
		level=move_toward(level,0.,dt*2.7)
		gather=move_toward(gather,0.,dt*5.)
		release=move_toward(release,0.,dt*4.)
		surge=0.
	hud.awakened=active
	hud.power_level=level

func tint(amount):
	if amount==last_tint:return
	last_tint=amount
	for item in layers:
		var mat=item.material
		mat.albedo_color=item.original.albedo_color.lerp(item.tint,amount)
		if item.glow:mat.emission_energy_multiplier=amount*.66

func render(fx):
	tint(level)
	crest.visible=level>.01
	halo.visible=level>.01
	var intensity=level+.45*gather
	light.light_energy=0.
	if intensity<=.001:return
	var center=game.pos
	var body=game.hero.basis
	var head=game.rig.global_transform*game.rig.get_bone_global_pose(game.bones.Head)
	var clock=game.t
	var up=body.y
	var side=body.x
	var forward=body.z
	light.position=center+up*.76+forward*.42
	light.light_energy=1.05*level+1.68*gather+surge*3.6
	if crest.visible:
		crest.transform=Transform3D(head.basis*Basis.from_scale(Vector3(level,level*(1.+.27*surge),level)),head*Vector3(0.,.20,.012))
		crystal.set_shader_parameter("clock",clock)
		crystal.set_shader_parameter("flare",surge)
		halo.transform=Transform3D(body*Basis.from_scale(Vector3(1.69,3.18+.45*game.surge,1.53)),center+up*(.18-.39*game.surge))
		flames.set_shader_parameter("clock",clock)
		flames.set_shader_parameter("flash",surge)
		flames.set_shader_parameter("charge",level)
		flames.set_shader_parameter("boost",game.surge)
		fx.glow(head*Vector3(0.,.33,0.),.58,Color(GOLD,.47*level))
		for s in [-1.,1.]:
			fx.spark(head*Vector3(.037*s,.125,.129),.021*level,ARC)
	if gather>0.:
		fx.spark(center+up*.43+forward*.24,gather*.22,GOLD)
	if active and age>=RELEASE and age<RELEASE+.72:
		var f=(age-RELEASE)/.72
		var radius=1.+f*21.
		fx.ring(center,Vector3.RIGHT*radius,Vector3.BACK*radius,.22*(1.-f),Color(GOLD,1.-f),44)
		fx.ring(center,fx.view.x*radius*.53,fx.view.y*radius*.53,.11,Color(GOLD,pow(1.-f,3.)),40)
	var cheap=game.frame_budget.level>0
	# Tapered tongues rise outside the shell, trailing behind at high speed.
	if crest.visible:
		for i in (6 if cheap else 12):
			var a=i*2.4+.22*sin(clock*2.+i)
			var u=fposmod(i*.32+clock*.84,1.)
			var radial=side*cos(a)+forward*sin(a)
			var axis=up*lerpf(1.,-1.,game.surge)
			var bottom=center+radial*.56+axis*(u*1.35-.98)
			var tip=bottom+axis*(.53+.46*u)+radial*(.16+.2*u)
			var width=(tip-bottom).cross(fx.eye-bottom).normalized()
			var mid=bottom.lerp(tip,.46)+width*sin(clock*5.+i)*.088
			var emit=level*sin(u*PI)*(.70-.21*game.surge)
			fx.quad(bottom-width*.035,bottom+width*.035,mid+width*.113,mid-width*.113,Color(GOLD,emit*.52))
			fx.quad(mid-width*.113,mid+width*.113,tip,tip,Color(GOLD,emit*.63))
	for i in (18 if cheap else 36):
		var a=i*2.4+clock*(.62+.051*(i%9))
		var u=fposmod(i*.247+clock*(.68+.13*(i%5)),1.)
		var scatter=side*cos(a)+forward*sin(a)
		var flow=lerpf(1.,-1.,game.surge)
		var spot=center+scatter*(.51+.43*sin(u*PI)+.17*sin(i*4.))
		spot+=up*((u-.42)*2.53*flow)+scatter*surge*.52
		var path=up*flow
		if gather>0.:
			spot=spot.lerp(center+scatter*(1.-u)*1.95+up*(.45+sin(a*3.)*(1.-u)),gather)
			path=path.lerp(-scatter,gather)
		var bright=clampf(sin(u*PI)*intensity,0.,1.)
		fx.line(spot,spot-path*(.06+.095*bright+.32*game.surge),.013+.011*bright,Color(GOLD,bright))
		fx.glow(spot,.07,Color(GOLD,bright*.65))
	# Short, staggered electrical discharges along the shell.
	for n in (2 if cheap else 4):
		var tick=clock*3.35+n*.37
		var strength=sin(PI*fposmod(tick,1.))
		strength*=clampf((level*.65+surge+gather)*strength,0.,1.)
		if strength<.085:continue
		var a=n*PI*.5+floor(tick)*1.7
		var prev=Vector3.ZERO
		for j in 11:
			var u=j*.1
			var noise=sin(97.1*j+floor(tick)*7.+n*31.+clock*8.)
			var rot=a+u*1.52+.22*noise
			var p=center+up*(u*1.74-.80+.19*sin(a*7.)+.083*noise)
			p+=(side*cos(rot)+forward*sin(rot))*(.63+.12*noise+.28*surge)
			if j>0:
				fx.line(prev,p,.016,Color(ARC,strength))
				fx.line(prev,p,.055,Color(ARC,strength*.34))
			prev=p
