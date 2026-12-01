extends RefCounted
## Production cast: Mixamo 52-bone story heroes & MPFB2 R-05 formal residents,
## both backed by clean retargeted UAL mocap clips, unified CharacterAnimator, and CastDielectric Toon.
const MODEL := preload("res://assets/characters/mpfb/r05_formal.glb")
const FINISH := preload("res://framework/rendering/actors/CastDielectric.gdshader")
const Animator := preload("res://gameplay/crossing/CharacterAnimator.gd")
const BODIES := [
	[1.66, "36586a", "775a36"], [1.73, "69483c", "81643b"],
	[1.81, "45475e", "526451"], [1.61, "516458", "774e3c"],
	[1.84, "4b555b", "6c555e"], [1.70, "6c5440", "4c6564"],
	[1.64, "6b514f", "697b56"], [1.76, "41586a", "80664d"],
	[1.79, "5d5668", "52635a"], [1.68, "45716c", "8b6c45"],
	[1.63, "6a4654", "586783"], [1.74, "606251", "8c6142"],
	[1.72, "3d535d", "8b714a"], [1.82, "62523f", "527476"],
	[1.67, "63516e", "786647"], [1.71, "4f6271", "75594d"],
]
static var _materials := {}

## Story heroes (detective, hale, quer, lucian, demon): own GLB with clean retargeted clips.
const HERO_DIR := "res://assets/characters/heroes/%s.glb"
const HERO_ONE_SHOT := [&"interact", &"ward", &"repair"]

static func attach_hero(parent: Node3D, id: String) -> bool:
	var scene := load(HERO_DIR % id) as PackedScene
	if scene == null: return false
	var body := scene.instantiate() as Node3D
	_apply_finish(body, -2, [], id)
	var animation := body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for clip in animation.get_animation_list():
		animation.get_animation(clip).loop_mode = Animation.LOOP_NONE if StringName(clip) in HERO_ONE_SHOT else Animation.LOOP_LINEAR
	parent.add_child(body)
	parent.set_meta("model_source", HERO_DIR % id)
	parent.set_meta("hero", id)
	parent.set_meta("skeleton", skeleton)
	parent.set_meta("animation_player", animation)
	Animator.attach(parent, body, skeleton, animation, false)
	animation.play(&"idle")
	return true

static func attach(parent: Node3D, variant := -1, expedition_hale := false) -> bool:
	if variant < -1 or variant >= BODIES.size(): return false
	var body := MODEL.instantiate() as Node3D
	if body == null: return false
	var skeletons := body.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		body.free()
		return false
	var skeleton := skeletons[0] as Skeleton3D
	var recipe: Array = BODIES[variant] if variant >= 0 else []
	if not recipe.is_empty(): body.scale = Vector3.ONE * (float(recipe[0]) / 1.802522)
	if expedition_hale: preload("res://gameplay/crossing/HaleFieldDress.gd").fit(body)
	_apply_finish(body, variant, recipe)
	var animation := body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for clip in animation.get_animation_list():
		if clip == "MPFB_Pose_Check":
			continue
		animation.get_animation(clip).loop_mode = Animation.LOOP_NONE if StringName(clip) in HERO_ONE_SHOT else Animation.LOOP_LINEAR
	parent.add_child(body)
	parent.set_meta("model_source", MODEL.resource_path)
	parent.set_meta("cast_variant", variant)
	parent.set_meta("skeleton", skeleton)
	parent.set_meta("animation_player", animation)
	Animator.attach(parent, body, skeleton, animation, true)
	animation.play(&"idle")
	# Desynchronize idle breathing phase across residents so crowds look alive
	if variant >= 0 and animation.has_animation(&"idle"):
		animation.seek(fmod(float(variant) * 0.43, animation.get_animation(&"idle").length), true)
	return true

static func _apply_finish(body: Node3D, variant: int, recipe: Array, key: Variant = null) -> void:
	if key == null: key = variant
	if not _materials.has(key): _materials[key] = {}
	var finishes: Dictionary = _materials[key]
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null: continue
		for i in mesh.mesh.get_surface_count():
			var stock := mesh.get_active_material(i) as StandardMaterial3D
			if stock == null: continue
			if not finishes.has(stock):
				var mat := ShaderMaterial.new()
				mat.shader = FINISH
				mat.set_shader_parameter("toon_on", true)
				mat.set_shader_parameter("toon_strength", 0.86)
				var color := stock.albedo_color
				if not recipe.is_empty():
					if stock.resource_name == "Human.male_elegantsuit01": color *= Color(recipe[1]).lightened(0.35)
					elif stock.resource_name == "Human.shoes04": color *= Color(recipe[2]).lightened(0.35)
				mat.set_shader_parameter("base_color", color)
				mat.set_shader_parameter("surface_roughness", stock.roughness)
				mat.set_shader_parameter("double_sided", stock.cull_mode == BaseMaterial3D.CULL_DISABLED)
				if stock.albedo_texture: mat.set_shader_parameter("base_texture", stock.albedo_texture)
				finishes[stock] = mat
			mesh.set_surface_override_material(i, finishes[stock])
