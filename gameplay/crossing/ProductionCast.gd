extends RefCounted
## UAL mocap clips, unified CharacterAnimator, and CastDielectric Toon. Residents have no body model yet.
const FINISH := preload("res://framework/rendering/actors/CastDielectric.gdshader")
const CLOTH := preload("res://framework/rendering/actors/WardrobeCloth.gdshader")
## Zoned ink edge: materials whose name contains INK_TAG get CastInkEdge as next pass; a mesh with
## mpfb_detective/ink.py), otherwise the part is inked evenly.
const INK := preload("res://framework/rendering/actors/CastInkEdge.gdshader")
const INK_TAG := "_Ink"
const INK_SKIN := Color(0.20, 0.11, 0.09)
const Animator := preload("res://gameplay/crossing/CharacterAnimator.gd")
const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
static var _illustration_cache := {}
static var _prologue_cache := {}
static var _finish_cache := {}


static func clear_caches() -> void:
	_illustration_cache.clear()
	_prologue_cache.clear()
	_finish_cache.clear()

## Test-level whitebox 3D controller rig: whitebox_controller_anims.glb (52-bone Mixamo + 31 clips).
const WHITEBOX_HERO_ID := "whitebox"
const CAST_ORDER := ["detective", "hale", "quer", "lucian"]
const WHITEBOX_SCENE := "res://assets/characters/animations/whitebox_controller_anims.glb"
const DETECTIVE_GAIT := preload("res://assets/characters/animations/DetectiveGait.res")
const DETECTIVE_SCENE := "res://assets/characters/scholar/DetectiveRig.glb"
const SKINS := {
	"whitebox": DETECTIVE_SCENE, "detective": DETECTIVE_SCENE,
	"hale": "res://assets/characters/scholar/HaleRig.glb",
	"quer": "res://assets/characters/scholar/QuerRig.glb",
	"lucian": "res://assets/characters/scholar/LucianRig.glb",
}
const Motion := preload("res://gameplay/crossing/GarmentMotion.gd")
const DETECTIVE_INK := preload("res://framework/rendering/actors/Detective.gdshader")
const COATS := [&"DetectiveTraining", &"DetectiveShirt", &"DetectiveCoat"]
const HERO_ONE_SHOT := [&"interact", &"ward", &"repair"]
const WHITEBOX_ONE_SHOT := [
	&"turn_left", &"turn_right", &"jump_start", &"land", &"roll",
	&"slide_start", &"slide_exit", &"climb_up", &"interact", &"pickup",
	&"chest_open", &"sit_enter", &"sit_exit", &"stand_up", &"hit_react", &"death",
]
## Per-hero precision-rig switches (CharacterRig.DEFAULT_FEATURES keys), e.g.
## "demon": {"spring_bones": false}. Callers can still override per instance with the
## `features` argument or a "rig_features" meta on the parent.
const HERO_FEATURES := {
	"whitebox": {"expression": false, "blink": false, "spring_bones": false},
}

static func attach_hero(parent: Node3D, id: String, features: Dictionary = {}) -> bool:
	var scene_path := WHITEBOX_SCENE
	var scene := load(scene_path) as PackedScene
	if scene == null: return false
	var body := scene.instantiate() as Node3D
	var anims := body.find_children("*", "AnimationPlayer", true, false)
	var skels := body.find_children("*", "Skeleton3D", true, false)
	if anims.is_empty() or skels.is_empty():
		body.free()
		return false
	var animation := anims[0] as AnimationPlayer
	var skeleton := skels[0] as Skeleton3D
	if not SKINS.has(id) or not _dress_actor(parent, body, skeleton, SKINS[id]):
		_apply_finish(body, id)
	if id in [WHITEBOX_HERO_ID, "detective"]:
		# Imported libraries are shared between instances. Override only this player.
		var bank := AnimationLibrary.new()
		for key in animation.get_animation_list():
			var clip := DETECTIVE_GAIT.get_animation(key) if DETECTIVE_GAIT.has_animation(key) else animation.get_animation(key)
			bank.add_animation(key, clip)
		animation.remove_animation_library(&"")
		animation.add_animation_library(&"", bank)
	var one_shots := WHITEBOX_ONE_SHOT
	for clip in animation.get_animation_list():
		animation.get_animation(clip).loop_mode = Animation.LOOP_NONE if StringName(clip) in one_shots else Animation.LOOP_LINEAR
	parent.add_child(body)
	parent.set_meta("model_source", scene_path)
	parent.set_meta("hero", id)
	parent.set_meta("skeleton", skeleton)
	parent.set_meta("animation_player", animation)
	var wanted: Dictionary = (HERO_FEATURES.get(WHITEBOX_HERO_ID if SKINS.has(id) else id, {}) as Dictionary).duplicate()
	var meta_features: Variant = parent.get_meta("rig_features", {})
	if meta_features is Dictionary:
		wanted.merge(meta_features, true)
	wanted.merge(features, true)
	Animator.attach(parent, body, skeleton, animation, wanted)
	animation.play(&"idle")
	return true


## Skin only. All tracks, procedural poses and interaction sockets stay on the controller.
static func cycle_actor(parent: Node3D) -> String:
	if not parent.has_meta("scholar_layers"):
		return ""
	var current := str(parent.get_meta("hero"))
	var index := maxi(0, CAST_ORDER.find(current))
	var next_id: String = CAST_ORDER[(index + 1) % CAST_ORDER.size()]
	if parent.has_meta("gallery_pair"):
		next_id = "detective" if current == "quer" else "quer"
	if not SKINS.has(next_id) or not parent.has_meta("skeleton"):
		return ""
	var skeleton := parent.get_meta("skeleton") as Skeleton3D
	if not is_instance_valid(skeleton) or not _dress_actor(parent, skeleton, skeleton, SKINS[next_id], true):
		return ""
	parent.set_meta("hero", next_id)
	return next_id


static func _dress_actor(parent: Node3D, body: Node3D, skeleton: Skeleton3D, path: String, switching := false) -> bool:
	var mannequin := body.find_child("WhiteboxMannequin", true, false) as MeshInstance3D
	if (not switching and mannequin == null) or not ResourceLoader.exists(path):
		return false
	var source := load(path) as PackedScene
	if source == null:
		return false
	var donor := source.instantiate()
	var parts: Array[MeshInstance3D] = []
	for key in [&"DetectiveCommon", &"DetectiveTraining", &"DetectiveShirt", &"DetectiveCoat"]:
		var part := donor.find_child(key, true, false) as MeshInstance3D
		if part == null or part.skin == null:
			donor.free()
			return false
		for i in part.skin.get_bind_count():
			if skeleton.find_bone(part.skin.get_bind_name(i)) < 0:
				donor.free()
				return false
		parts.append(part)
	if switching:
		# Keep animation, sockets, fade, layer visibility and garment motion alive.
		var live: Array = parent.get_meta("scholar_layers")
		for j in parts.size():
			var dst := live[j] as MeshInstance3D
			dst.mesh = parts[j].mesh
			dst.skin = parts[j].skin
			for i in dst.mesh.get_surface_count():
				var stock := dst.mesh.surface_get_material(i) as StandardMaterial3D
				dst.set_surface_override_material(i, _illustration(stock) if stock else null)
		donor.free()
		if parent.get_meta("prologue_finish", false):
			apply_prologue_finish(parent, bool(parent.get_meta("detective_tailoring", false)))
		return true
	for part in parts:
		part.owner = null
		part.reparent(skeleton, false)
		part.transform = Transform3D.IDENTITY
		part.skeleton = ^".."
		part.set_meta("whitebox_preserve", true)
		part.extra_cull_margin = 1.0
		for i in part.mesh.get_surface_count():
			var paint := part.mesh.surface_get_material(i) as StandardMaterial3D
			if paint:
				part.set_surface_override_material(i, _illustration(paint))
	donor.free()
	mannequin.free()
	var motion := Motion.new()
	motion.name = "GarmentMotion"
	motion.configure(skeleton, parts)
	body.add_child(motion)
	parent.set_meta("scholar_layers", parts)
	set_outfit(parent, 2)
	return true


static func _illustration(stock: StandardMaterial3D) -> ShaderMaterial:
	if _illustration_cache.has(stock):
		return _illustration_cache[stock]
	var mat := ShaderMaterial.new()
	mat.shader = DETECTIVE_INK
	var panel := 0
	if stock.resource_name.begins_with("DetectivePortrait"):
		panel = 1
	elif stock.resource_name.begins_with("DetectiveHair"):
		panel = 2
	elif stock.resource_name.begins_with("DetectivePigment"):
		panel = 3
	elif stock.resource_name.begins_with("DetectiveTrim"):
		panel = 4
	mat.set_shader_parameter("panel", panel)
	if stock.albedo_texture:
		mat.set_shader_parameter("pen" if panel == 3 else "illustration", stock.albedo_texture)
	if panel == 2 or panel == 3:
		var edge := ShaderMaterial.new()
		edge.shader = INK
		edge.set_shader_parameter("edge_px", 0.95)
		edge.set_shader_parameter("edge_color", Color("352727"))
		mat.next_pass = edge
	_illustration_cache[stock] = mat
	return mat


## Dress a directly instantiated cast GLB without replacing its authored skeleton or transform.
## Unlike attach_hero(), this is for staged characters that do not use the player controller.
static func dress_staged_actor(actor: Node3D, layer: int = 2, detective_tailoring: bool = false) -> bool:
	if layer < 0 or layer >= COATS.size():
		return false
	var parts: Array[MeshInstance3D] = []
	for name in [&"DetectiveCommon", COATS[0], COATS[1], COATS[2]]:
		var part := actor.find_child(name, true, false) as MeshInstance3D
		if part == null or part.mesh == null or part.skin == null:
			return false
		parts.append(part)
	actor.set_meta("scholar_layers", parts)
	apply_prologue_finish(actor, detective_tailoring)
	return set_outfit(actor, layer)


## Match the staged and controllable leads without retinting the other levels.
static func apply_prologue_finish(actor: Node3D, detective_tailoring: bool = false) -> bool:
	if not actor.has_meta("scholar_layers"):
		return false
	var parts: Array = actor.get_meta("scholar_layers")
	if parts.size() != 4:
		return false
	actor.set_meta("prologue_finish", true)
	actor.set_meta("detective_tailoring", detective_tailoring)
	if detective_tailoring:
		var coat := parts[3] as MeshInstance3D
		# Match the measured reverse pose without widening the outer coat or
		# sealing its normal vent. The shader affects trousers only.
		coat.set_instance_shader_parameter(&"pants_relief", 0.018)
	for part: MeshInstance3D in parts:
		for i in part.mesh.get_surface_count():
			var stock := part.mesh.surface_get_material(i) as StandardMaterial3D
			if stock == null:
				continue
			var material := _illustration(stock)
			var paint_panel: int = material.get_shader_parameter("panel")
			if paint_panel == 3:
				var is_locks: bool = part == parts[0]
				var cache_key := "%d:p3:%d" % [stock.get_instance_id(), 1 if is_locks else 0]
				if not _prologue_cache.has(cache_key):
					var dup := material.duplicate() as ShaderMaterial
					dup.set_shader_parameter("stage_lock_shade", is_locks)
					dup.set_shader_parameter("fabric_tint_highlights", not is_locks)
					_prologue_cache[cache_key] = dup
				material = _prologue_cache[cache_key]
			elif paint_panel == 0 and stock.resource_name.begins_with("DetectiveDetail"):
				var cache_key := "%d:skin" % [stock.get_instance_id()]
				if not _prologue_cache.has(cache_key):
					var dup := material.duplicate() as ShaderMaterial
					dup.set_shader_parameter("stage_skin_blend", 0.56)
					_prologue_cache[cache_key] = dup
				material = _prologue_cache[cache_key]
			part.set_surface_override_material(i, material)
	return true


static func set_outfit(parent: Node3D, layer: int) -> bool:
	if layer < 0 or layer >= COATS.size() or not parent.has_meta("scholar_layers"):
		return false
	for part: MeshInstance3D in parent.get_meta("scholar_layers"):
		part.visible = part.name == &"DetectiveCommon" or part.name == COATS[layer]
	parent.set_meta("outfit", layer)
	return true

## The prototype GLB has a single skinned surface. Color rigid segments by bind
## name without editing the imported mesh or depending on the bone ordering.
static func _finish_mannequin(part: MeshInstance3D) -> bool:
	if part.skin == null or part.mesh.get_surface_count() != 1 or part.mesh.get_blend_shape_count() != 0:
		return false
	var arrays := part.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if bones.size() != vertices.size() * 4:
		return false
	var tones := PackedColorArray()
	var palette := preload("res://framework/rendering/WhiteboxStyle.tres")
	for i in part.skin.get_bind_count():
		var bone := String(part.skin.get_bind_name(i))
		var tone := palette.porcelain
		if bone.ends_with("Neck") or bone.ends_with("Hand") or bone.ends_with("Foot") or bone.ends_with("ToeBase"):
			tone = palette.iron
		elif bone.ends_with("Shoulder"):
			tone = palette.brass
		elif bone.ends_with("Hips") or bone.ends_with("Spine"):
			tone = palette.steel
		elif bone.ends_with("Leg") or bone.ends_with("ForeArm"):
			tone = Color("a4b1bc")
		tones.append(tone)
	var colors := PackedColorArray()
	for i in vertices.size():
		colors.append(tones[bones[i * 4]])
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.64
	part.mesh = mesh
	part.material_override = finish
	part.set_meta("whitebox_preserve", true)
	return true


static func _apply_finish(body: Node3D, key: String) -> void:
	if key == WHITEBOX_HERO_ID:
		var shell_mat := WhiteboxRender.get_material("character")
		var joint_mat := WhiteboxRender.get_material("character_joint")
		for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh == null: continue
			if mesh.name == "WhiteboxMannequin" and _finish_mannequin(mesh):
				continue
			for i in mesh.mesh.get_surface_count():
				var base_m := mesh.mesh.surface_get_material(i)
				var is_joint := base_m != null and base_m.resource_name.to_lower().contains("joint")
				mesh.set_surface_override_material(i, joint_mat if is_joint else shell_mat)
		return
	if not _finish_cache.has(key): _finish_cache[key] = {}
	var finishes: Dictionary = _finish_cache[key]
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null: continue
		for i in mesh.mesh.get_surface_count():
			var stock := mesh.get_active_material(i) as StandardMaterial3D
			if stock == null: continue
			if not finishes.has(stock):
				var is_eye := stock.resource_name.ends_with("_Eye") or mesh.name.contains("Eye")
				var is_cloth := stock.resource_name.begins_with("Wardrobe_")
				var mat := ShaderMaterial.new()
				mat.shader = CLOTH if is_cloth else FINISH
				mat.set_shader_parameter("toon_on", true)
				mat.set_shader_parameter("toon_strength", 0.91 if is_cloth else (0.35 if is_eye else 0.86))
				mat.set_shader_parameter("base_color", stock.albedo_color)
				mat.set_shader_parameter("double_sided", stock.cull_mode == BaseMaterial3D.CULL_DISABLED)
				if is_cloth:
					if stock.normal_enabled and stock.normal_texture:
						mat.set_shader_parameter("normal_texture", stock.normal_texture)
						mat.set_shader_parameter("use_normal_map", true)
					if stock.roughness_texture:
						mat.set_shader_parameter("orm_texture", stock.roughness_texture)
						mat.set_shader_parameter("use_orm_map", true)
				else:
					mat.set_shader_parameter("eye_wet_on", is_eye)
					mat.set_shader_parameter("surface_roughness", stock.roughness)
					if stock.resource_name.contains("Hair") or mesh.name.contains("Hair"):
						mat.set_shader_parameter("rim_strength", 0.14)
					elif stock.resource_name.contains("Skin"):
						mat.set_shader_parameter("rim_strength", 0.10)
					elif stock.resource_name.contains("Glasses") or stock.resource_name.contains("Brows") or stock.resource_name.contains("Lashes") or stock.resource_name.contains("NoseLine") or stock.resource_name.contains("MouthLine"):
						mat.set_shader_parameter("rim_strength", 0.0)
				if stock.albedo_texture: mat.set_shader_parameter("base_texture", stock.albedo_texture)
				if stock.resource_name.contains(INK_TAG):
					var edge := ShaderMaterial.new()
					edge.shader = INK
					edge.set_shader_parameter("use_vertex_weight", (mesh.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR) != 0)
					if stock.resource_name.contains("Skin"):
						edge.set_shader_parameter("edge_color", INK_SKIN)
					mat.next_pass = edge
				finishes[stock] = mat
			mesh.set_surface_override_material(i, finishes[stock])
