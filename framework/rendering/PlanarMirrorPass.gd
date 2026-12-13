extends Node
## Each main viewport owns a bounded pool. Reflection cameras never draw the glass layer.
const GLASS_LAYER := 1 << 19
const MAX_VIEWS := 2
const GROUP := &"planar_mirror_glass"
const PASS_NAME := "PlanarMirrorPass"
const GLASS_SHADER := preload("res://framework/rendering/PlanarMirror.gdshader")
var _slots: Array[Dictionary] = []


static func register(glass: MeshInstance3D) -> void:
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless" or not is_instance_valid(glass) or not glass.is_inside_tree():
		return
	glass.layers = GLASS_LAYER
	glass.add_to_group(GROUP)
	var viewport := glass.get_viewport()
	if not viewport.has_node(PASS_NAME):
		var renderer := new()
		renderer.name = PASS_NAME
		viewport.add_child(renderer)


static func reflected_camera(plane: Transform3D, eye: Vector3) -> Transform3D:
	var local := plane.affine_inverse() * eye
	local.z = -local.z
	return Transform3D(plane.basis, plane * local)


func _make_slot() -> Dictionary:
	var view := SubViewport.new()
	view.disable_3d = false
	view.gui_disable_input = true
	view.handle_input_locally = false
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.positional_shadow_atlas_size = 0
	add_child(view)
	var camera := Camera3D.new()
	camera.cull_mask &= ~GLASS_LAYER
	view.add_child(camera)
	camera.current = true
	var mat := ShaderMaterial.new()
	mat.shader = GLASS_SHADER
	mat.set_shader_parameter("reflection", view.get_texture())
	return {"view": view, "camera": camera, "material": mat, "glass": null, "fallback": null}


func _process(_delta: float) -> void:
	var viewport := get_viewport()
	var eye := viewport.get_camera_3d()
	var choices: Array[Dictionary] = []
	var has_glass := false
	for glass: MeshInstance3D in get_tree().get_nodes_in_group(GROUP):
		if glass.get_viewport() != viewport:
			continue
		has_glass = true
		if eye == null or not glass.is_visible_in_tree() or not eye.is_position_in_frustum(glass.global_position):
			continue
		var size := (glass.mesh as BoxMesh).size
		var plane := glass.global_transform.translated_local(Vector3.FORWARD * size.z * 0.5)
		var local := plane.affine_inverse() * eye.global_position
		var distance := local.length()
		if -local.z < maxf(0.06, distance * 0.06) or distance > 22.0:
			continue
		var score := size.x * size.y * -local.z / (distance * distance * distance)
		choices.append({"glass": glass, "plane": plane, "size": size, "local": local, "score": score})
	choices.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	var count := mini(MAX_VIEWS, choices.size())
	while _slots.size() < count:
		_slots.append(_make_slot())
	# Release old bindings before any slot changes hands, including a priority swap.
	for i in _slots.size():
		var slot := _slots[i]
		if i >= count or slot.glass != choices[i].glass:
			if is_instance_valid(slot.glass):
				slot.glass.material_override = slot.fallback
			slot.glass = null
			slot.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for i in count:
		_render(_slots[i], choices[i], eye)
	if not has_glass:
		queue_free()


func _render(slot: Dictionary, choice: Dictionary, eye: Camera3D) -> void:
	var view: SubViewport = slot.view
	var camera: Camera3D = slot.camera
	var size: Vector3 = choice.size
	var local: Vector3 = choice.local
	var glass: MeshInstance3D = choice.glass
	if slot.glass != glass:
		slot.glass = glass
		slot.fallback = glass.material_override
		view.size = Vector2i(roundi(512.0 * size.x / size.y), 512)
		slot.material.set_shader_parameter("dimensions", Vector2(size.x, size.y))
		glass.material_override = slot.material
	camera.cull_mask = eye.cull_mask & ~GLASS_LAYER
	camera.global_transform = reflected_camera(choice.plane, eye.global_position)
	# The aperture lies in the mirror plane. Clip objects behind the silvering.
	camera.set_frustum(size.y, Vector2(-local.x, -local.y), -local.z, maxf(eye.far, -local.z + 1.0))
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
