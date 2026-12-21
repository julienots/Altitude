extends Node3D
const DURATION=.93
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
			coatings.append({"node":mesh,"slot":i,"saved":mesh.get_surface_override_material(i),"film":mat})
	light.omni_range=2.35
	light.light_energy=0.
	light.light_color=Color("78eaff")
	add_child(light)
	click.stream=preload("res://suit.wav")
	click.volume_db=-6.
	add_child(click)
	equip(false)

func equip(state):
	armored=state
	changing=false
	reach=0.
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
	if armored and (not game.on_land or game.launch_clock>0. or game.powers.mode!=""):return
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
	if not game.hud.muted and DisplayServer.get_name()!="headless":click.play()
	for layer in coatings:
		var reveal=(layer.node==civil)==armored
		layer.film.set_shader_parameter("polarity",1. if reveal else -1.)
		layer.node.set_surface_override_material(layer.slot,layer.film)
		layer.node.show()

func update(dt):
	if game.hud.suit_tap:begin()
	game.hud.suit_tap=false
	if game.hud.muted:click.stop()
	if changing:
		age+=dt
		reach=smoothstep(.0,.24,age)*(1.-smoothstep(.32,.68,age))
		if age>=DURATION:equip(not armored)

func locate():
	var thorax=game.rig.global_transform*game.rig.get_bone_global_pose(game.bones.Chest)
	center=thorax*Vector3(0.,.148,.033)
	game.hud.torso=game.camera.unproject_position(center)
	game.hud.torso_reach=clampf(game.hud.torso.distance_to(game.camera.unproject_position(center+game.camera.basis.x*.28)),48.,104.)
	if not changing:return
	var radius=lerpf(-.06,2.38,smoothstep(.14,.90,age))
	for layer in coatings:
		layer.film.set_shader_parameter("origin",center)
		layer.film.set_shader_parameter("radius",radius)
	light.position=center+thorax.basis.z*.27
	light.light_energy=2.12*smoothstep(.04,.31,age)*(1.-smoothstep(.35,.76,age))

func draw_fx(fx):
	if not changing:return
	var u=smoothstep(.12,.89,age)
	var strength=smoothstep(.02,.24,age)*(1.-smoothstep(.38,.86,age))
	var ice=Color("6fe6ff")
	var chest=center+game.hero.basis.z*.137
	fx.spark(chest,.75*strength,ice)
	fx.glow(chest,.61*strength,Color(ice,.7))
	var wave=1.36*u
	for j in 3:
		fx.ring(center,fx.view.x*wave,fx.view.y*wave,.023*(1.-u),Color(ice,.77*(1.-u)),24,age*3.2+j*TAU/3.,1.62)
	for i in 46:
		var a=i*2.39996
		var dir=Vector3(cos(a),sin(a),sin(i*4.83)*.57).normalized()
		var p=center+dir*wave*(.51+.65*absf(sin(i*3.45)))+Vector3.UP*u*u*.43
		fx.line(p,p-dir*.115*strength,.013,Color(ice,strength))

func _exit_tree():
	click.stop()
