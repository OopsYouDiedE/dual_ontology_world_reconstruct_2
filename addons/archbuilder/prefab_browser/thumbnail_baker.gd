@tool
extends Node
## Single-SubViewport asynchronous 3D thumbnail baker with memory + .godot/ disk PNG cache.
## Automatically hides roofs/ceilings on enclosed room prefabs so interiors stay readable.

signal thumbnail_ready(cache_key: String, texture: Texture2D)

const Components := preload("res://world/building/recipes/Shared/ComponentFactory.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const Adopt := preload("res://addons/archbuilder/structure_adopt.gd")

const CACHE_DIR := "res://.godot/archbuilder_thumbs"
const THUMB_SIZE := 192

var _mem_cache: Dictionary = {} # cache_key -> ImageTexture
var _queue: Array[Dictionary] = []
var _queued_keys: Dictionary = {}
var _baking := false
var _viewport: SubViewport
var _stage: Node3D
var _camera: Camera3D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))
	_build_viewport()


func _exit_tree() -> void:
	_queue.clear()
	_queued_keys.clear()
	_baking = false


func _build_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "ThumbBakerViewport"
	_viewport.size = Vector2i(THUMB_SIZE, THUMB_SIZE)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.set_meta(Adopt.TRANSIENT, true)
	add_child(_viewport)

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.82, 0.85, 0.90)
	env.environment.ambient_light_energy = 1.0
	_viewport.add_child(env)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-46, 38, 0)
	key_light.light_energy = 1.15
	_viewport.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-24, -135, 0)
	fill_light.light_energy = 0.45
	_viewport.add_child(fill_light)

	_camera = Camera3D.new()
	_camera.fov = 32.0
	_viewport.add_child(_camera)

	_stage = Structure.new()
	_stage.name = "BakerStage"
	_stage.set_meta(Adopt.TRANSIENT, true)
	_viewport.add_child(_stage)


func get_cached(cache_key: String) -> Texture2D:
	if _mem_cache.has(cache_key):
		return _mem_cache[cache_key]
	var disk_path := ProjectSettings.globalize_path(CACHE_DIR.path_join(cache_key + ".png"))
	if FileAccess.file_exists(disk_path):
		var img := Image.load_from_file(disk_path)
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_mem_cache[cache_key] = tex
			return tex
	return null


func request_thumbnail(item: Dictionary, high_priority := false) -> Texture2D:
	var key := str(item.get("cache_key", ""))
	if key == "":
		return null
	var cached := get_cached(key)
	if cached != null:
		return cached
	if _queued_keys.has(key):
		return null
	_queued_keys[key] = true
	if high_priority:
		_queue.push_front(item)
	else:
		_queue.push_back(item)
	if not _baking:
		_process_queue.call_deferred()
	return null


func _process_queue() -> void:
	if _baking or not is_inside_tree():
		return
	_baking = true
	while not _queue.is_empty() and is_inside_tree():
		var item: Dictionary = _queue.pop_front()
		var key := str(item.get("cache_key", ""))
		_queued_keys.erase(key)
		if key == "" or _mem_cache.has(key):
			continue
		var tex := await _bake_one(item, key)
		if tex != null:
			_mem_cache[key] = tex
			thumbnail_ready.emit(key, tex)
		await get_tree().process_frame
	_baking = false


func _bake_one(item: Dictionary, cache_key: String) -> Texture2D:
	var subject := _instantiate_item(item)
	if subject == null:
		return null
	_mark_transient(subject)
	_stage.add_child(subject)

	# Allow @tool geometry pieces a few frames to settle
	for _i in 3:
		if not is_inside_tree():
			break
		await get_tree().process_frame

	if not is_instance_valid(subject) or not is_inside_tree():
		_release_subject(subject)
		return null

	_prep_for_thumbnail(subject, str(item.get("group", "")) == "rooms")
	var box := _compute_bounds(subject)
	if box.size.length() < 0.01:
		box = AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
	_frame_camera(subject, box)

	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		_release_subject(subject)
		return null

	var vp_tex := _viewport.get_texture()
	var img := vp_tex.get_image() if vp_tex != null else null
	var tex: ImageTexture = null
	if img != null and not img.is_empty():
		var disk_path := ProjectSettings.globalize_path(CACHE_DIR.path_join(cache_key + ".png"))
		img.save_png(disk_path)
		tex = ImageTexture.create_from_image(img)

	_release_subject(subject)
	return tex


func _release_subject(subject: Node) -> void:
	if is_instance_valid(subject):
		if subject.get_parent() != null:
			subject.get_parent().remove_child(subject)
		subject.queue_free()
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _instantiate_item(item: Dictionary) -> Node3D:
	var kind := str(item.get("source_kind", ""))
	if kind == "scene":
		var path := str(item.get("path", ""))
		if path != "" and ResourceLoader.exists(path):
			var packed := ResourceLoader.load(path) as PackedScene
			if packed != null:
				var inst := packed.instantiate()
				if inst is Node3D:
					return inst as Node3D
				if inst != null:
					inst.queue_free()
	elif kind == "catalog":
		var entry: Dictionary = item.get("entry", {})
		if not entry.is_empty():
			var node := Components.create_entry(entry)
			if node is Node3D:
				return node as Node3D
			if node != null:
				node.queue_free()
	return null


func _mark_transient(node: Node) -> void:
	node.set_meta(Adopt.TRANSIENT, true)
	for c in node.get_children():
		_mark_transient(c)


func _prep_for_thumbnail(subject: Node3D, hide_roof: bool) -> void:
	for l in subject.find_children("*", "Label3D", true, false):
		(l as Node3D).visible = false
	if hide_roof:
		for n in subject.find_children("*", "Node3D", true, false):
			var low := str(n.name).to_lower()
			if "ceiling" in low or "roof" in low:
				(n as Node3D).visible = false
			elif n.get("ceiling_enabled") != null:
				n.set("ceiling_enabled", false)


func _compute_bounds(subject: Node3D) -> AABB:
	var box := AABB()
	var first := true
	if absf(subject.global_transform.basis.determinant()) < 1e-6:
		return box
	var inv := subject.global_transform.affine_inverse()
	for vi in subject.find_children("*", "VisualInstance3D", true, false) + [subject]:
		if not (vi is VisualInstance3D) or vi is Light3D or not vi.is_visible_in_tree():
			continue
		var b: AABB = (inv * (vi as VisualInstance3D).global_transform) * (vi as VisualInstance3D).get_aabb()
		if b.size == Vector3.ZERO:
			continue
		box = b if first else box.merge(b)
		first = false
	return box


func _frame_camera(subject: Node3D, b: AABB) -> void:
	subject.position = -b.get_center()
	var dir := Vector3(0.55, 0.62, 0.56).normalized()
	var radius := maxf(b.size.length() * 0.5, 0.5)
	var dist := radius / tan(deg_to_rad(_camera.fov * 0.5)) * 1.15
	_camera.position = dir * dist
	_camera.look_at(Vector3.ZERO, Vector3.UP)
	_camera.near = maxf(0.05, dist - radius * 2.5)
	_camera.far = dist + radius * 4.0
