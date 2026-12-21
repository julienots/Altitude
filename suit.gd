extends Node3D
const DURATION=1.50
const TOUCH=.244
var clock=0.
var seal=0.
var brace=0.
var release=0.
var focus=0.
var panel=preload("res://latches.gd").new()
var sound_back=preload("res://unseal.wav")
var contact=Vector3.ZERO
var chest_frame=Transform3D.IDENTITY
const FILM=preload("res://suit.gdshader")
var armored=false
var changing=false
var age=0.
var reach=0.
var civil:MeshInstance3D
var armor=[]
var coatings=[]
var light=OmniLight3D.new()
var click=AudioStreamPlayer.new()
var center=Vector3.ZERO
@onready var game=get_parent()

func _ready():
	# Share the actual Skeleton3D. Neither swapping clothes nor a second
	# press during a stride restarts the cycle or changes the camera.
	armor=game.hero.find_children("*","MeshInstance3D",true,false)
	var packed=preload("res://civilian.glb").instantiate()
	civil=packed.find_children("*","MeshInstance3D",true,false)[0]
	civil.owner=null
	civil.get_parent().remove_child(civil)
	game.rig.add_child(civil)
	civil.skeleton=NodePath("..")
	civil.get_active_material(0).vertex_color_use_as_albedo=true
	packed.free()
	for mesh in armor+[civil]:
		for i in mesh.mesh.get_surface_count():
			var base=mesh.get_active_material(i)
			var mat=ShaderMaterial.new()
			mat.shader=FILM
			mat.set_shader_parameter("tint",base.albedo_color)
			mat.set_shader_parameter("rough",base.roughness)
			mat.set_shader_parameter("metal",base.metallic)
			mat.set_shader_parameter("clothing",mesh==civil)
			mat.set_shader_parameter("colored",base.vertex_color_use_as_albedo)
			mat.set_shader_parameter("fabric",mesh.name.begins_with("08"))
			mat.set_shader_parameter("eye",base.resource_name=="Lumière • spectre")
			coatings.append({"node":mesh,"slot":i,"saved":mesh.get_surface_override_material(i),"film":mat,"cape":mesh.name.begins_with("08")})
	add_child(panel)
	panel.build(game)
	light.omni_range=.64
	light.light_energy=0.
	light.light_color=Color("7dc9f7")
	add_child(light)
	click.stream=preload("res://suit.wav")
	click.volume_db=-6.
	add_child(click)
	equip(false)

func equip(state):
	armored=state
	changing=false
	reach=0.
	seal=0.
	brace=0.
	release=0.
	focus=0.
	panel.hide()
	game.hud.hero_mode=armored
	game.hud.dressing=false
	for layer in coatings:layer.node.set_surface_override_material(layer.slot,layer.saved)
	for mesh in armor:mesh.visible=armored
	civil.visible=not armored
	light.light_energy=0.

func ready_for_powers():
	return armored and not changing

func begin():
	if changing:return
	if armored and (not game.on_land or game.launch.remaining>0. or game.powers.mode!=""):return
	age=0.
	changing=true
	game.hud.dressing=true
	game.hud.awaken=false
	game.hud.pulse=false
	game.hud.request=""
	if game.aura.active:
		game.aura.active=false
		game.aura.age=0.
		game.aura.audio.stop()
	click.stream=sound_back if armored else preload("res://suit.wav")
	if not game.hud.muted and DisplayServer.get_name()!="headless":click.play()
	for layer in coatings:
		layer.node.set_surface_override_material(layer.slot,layer.film)
		layer.node.show()

func update(dt):
	if game.hud.suit_tap:begin()
	game.hud.suit_tap=false
	if game.hud.muted:click.stop()
	if changing:
		age+=dt
		# Contact comes first, even when the sequence runs in reverse.
		reach=smoothstep(.0,.215,age)*(1.-smoothstep(.338,.714,age))
		seal=smoothstep(.08,TOUCH,age)*(1.-smoothstep(.336,.556,age))
		brace=smoothstep(.012,.28,age)*(1.-smoothstep(.32,.68,age))
		release=smoothstep(.39,.75,age)*(1.-smoothstep(1.02,1.475,age))
		focus=smoothstep(.032,.654,age)*(1.-smoothstep(1.133,1.50,age))
		clock=age if not armored else 1.47-clampf(age-TOUCH,0.,1.24)*1.157
		if age>=DURATION-.000001:equip(not armored)

func touch_pose():
	if seal<=0.:return
	var b=game.bones
	var height=.028*smoothstep(.233,.304,clock)
	game.arms.R.press(b.Chest,b.ClavicleR,b.WristR,seal,height)

func locate():
	chest_frame=game.rig.global_transform*game.rig.get_bone_global_pose(game.bones.Chest)
	center=chest_frame*Vector3(0.,.148,.033)
	game.hud.torso=game.camera.unproject_position(center)
	game.hud.torso_reach=clampf(game.hud.torso.distance_to(game.camera.unproject_position(center+game.camera.basis.x*.28)),48.,104.)
	if not changing:return
	var chest=game.rig.get_bone_global_pose(game.bones.Chest)
	contact=chest_frame*Vector3(-.011,.168,.13+.028*smoothstep(.233,.304,clock))
	for layer in coatings:
		layer.film.set_shader_parameter("clock",clock)
		if armored and layer.saved!=null:
			layer.film.set_shader_parameter("tint",layer.saved.albedo_color)
		if layer.cape:
			layer.film.set_shader_parameter("anchor",chest*Vector3(0.,.22,-.16))
			layer.film.set_shader_parameter("trail",-chest.basis.z)
	panel.fit(clock)
	var spark=smoothstep(.217,.251,age)*(1.-smoothstep(.265,.425,age))
	var visor=smoothstep(1.07,1.20,clock)*(1.-smoothstep(1.226,1.41,clock))
	light.global_position=contact+chest_frame.basis*Vector3(0.,.324*visor,.137)
	light.light_energy=.17*spark+.036*release+.062*visor

func draw_fx(fx):
	if not changing:return
	var intensity=smoothstep(.22,.255,age)*(1.-smoothstep(.277,.472,age))
	var ice=Color("9ddcff")
	# Low-energy reflections at the contact and the two lens seals.
	if intensity>0.:
		fx.glow(contact+chest_frame.basis.z*.046,.122,Color(ice,.35*intensity))
		for side in [1.,-1.]:
			var p=chest_frame*Vector3(side*.035,.163,.171)
			var q=chest_frame*Vector3(side*(.042+.099*intensity),.168+.055*intensity,.144)
			fx.line(p,q,.005,Color(ice,.66*intensity))
	var eyes=smoothstep(1.165,1.239,clock)*(1.-smoothstep(1.28,1.44,clock))
	if eyes>0.:
		var head=game.rig.global_transform*game.rig.get_bone_global_pose(game.bones.Head)
		for side in [-1.,1.]:
			var p=head*Vector3(.013+side*.037,.121,.149)
			fx.glow(p,.041,Color(ice,.68*eyes))
			fx.line(p-head.basis.x*.034,p+head.basis.x*.034,.004,Color(ice,.58*eyes))

func _exit_tree():
	click.stop()
