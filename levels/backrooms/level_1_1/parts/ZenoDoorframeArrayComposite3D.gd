@tool
class_name Level1_1ZenoDoorframeArray3D
extends Node3D
## Parametric @tool composite entity for Backrooms Level 1.1 Sector 5 ("The Uncompiled Seam").
## Arranges a Zeno forced-perspective sequence of floating white cinder-brick doorframes
## along the final 30m (-26m to -55m), with geometrically shrinking spacing and scale
## to induce the spatial illusion of approaching a threshold that never arrives.

const _Mats := preload("res://levels/backrooms/level_1_1/parts/level1_1_materials.gd")
const GENERATED_ROOT_NAME := "ZenoDoorframeArrayGenerated"

@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		if is_inside_tree():
			rebuild()

@export_range(4, 16, 1) var frame_count := 9:
	set(value):
		frame_count = clampi(value, 4, 16)
		if is_inside_tree():
			rebuild()

@export_range(12.0, 36.0, 0.5) var total_span := 29.0:
	set(value):
		total_span = clampf(value, 12.0, 36.0)
		if is_inside_tree():
			rebuild()

@export_range(0.55, 0.90, 0.01) var zeno_ratio := 0.74:
	set(value):
		zeno_ratio = clampf(value, 0.55, 0.90)
		if is_inside_tree():
			rebuild()

@export_range(3.2, 6.0, 0.1) var start_inner_width := 4.4:
	set(value):
		start_inner_width = clampf(value, 3.2, 6.0)
		if is_inside_tree():
			rebuild()

@export_range(1.8, 3.2, 0.05) var end_inner_width := 2.15:
	set(value):
		end_inner_width = clampf(value, 1.8, 3.2)
		if is_inside_tree():
			rebuild()

@export_range(3.2, 5.6, 0.1) var start_inner_height := 4.35:
	set(value):
		start_inner_height = clampf(value, 3.2, 5.6)
		if is_inside_tree():
			rebuild()

@export_range(2.3, 3.6, 0.05) var end_inner_height := 2.65:
	set(value):
		end_inner_height = clampf(value, 2.3, 3.6)
		if is_inside_tree():
			rebuild()

@export var seed := 1509:
	set(value):
		seed = value
		if is_inside_tree():
			rebuild()

@export_tool_button("Rebuild Zeno Frames") var rebuild_button := rebuild

var _generated_root: Node3D = null
var _mat_cache: Dictionary = {}


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	_clear_generated()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	_ensure_materials()

	_generated_root = Node3D.new()
	_generated_root.name = GENERATED_ROOT_NAME
	_generated_root.set_meta(&"_structure_generated", true)
	add_child(_generated_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed)

	# Compute geometric Zeno progression along -Z: intervals shrink by zeno_ratio
	var weights: Array[float] = []
	var weight_sum := 0.0
	for i in frame_count - 1:
		var w := pow(zeno_ratio, float(i))
		weights.append(w)
		weight_sum += w

	var z_positions: Array[float] = [0.0]
	var accum := 0.0
	for i in weights.size():
		accum += (weights[i] / maxf(weight_sum, 0.001)) * total_span
		z_positions.append(-accum)

	for idx in frame_count:
		var t := float(idx) / float(max(1, frame_count - 1))
		var z_local := z_positions[idx]
		var inner_w := lerpf(start_inner_width, end_inner_width, pow(t, 0.85))
		var inner_h := lerpf(start_inner_height, end_inner_height, pow(t, 0.85))
		var brick_scale := lerpf(1.0, 0.62, t)
		var pillar_w := 0.36 * brick_scale
		var pillar_d := 0.30 * brick_scale
		var brick_h := 0.44 * brick_scale

		var frame_node := Node3D.new()
		frame_node.name = "ZenoDoorframe_%02d" % idx
		# Subtle progressive float & slight uncompiled tilt on outer frames, dead-level near terminus
		var tilt_amp := (1.0 - t) * 0.032
		frame_node.position = Vector3(0.0, 0.08 * (1.0 - t), z_local)
		frame_node.rotation = Vector3(0.0, 0.0, rng.randf_range(-tilt_amp, tilt_amp))
		_generated_root.add_child(frame_node)

		var half_x := inner_w * 0.5 + pillar_w * 0.5
		var seg_count := maxi(5, int(round(inner_h / (brick_h * 1.18))))
		var step_y := inner_h / float(seg_count)

		# Left & right levitating white cinder-brick jambs (with slight uncompiled air gaps)
		for side_sign: float in [-1.0, 1.0]:
			var s_tag := "L" if side_sign < 0.0 else "R"
			for s in seg_count:
				var by := (float(s) + 0.5) * step_y
				var drift_x := rng.randf_range(-0.04, 0.04) * (1.0 - t * 0.4)
				var drift_z := rng.randf_range(-0.05, 0.05)
				var brick := _add_box(
					frame_node,
					"JambBrick_%s_%02d" % [s_tag, s],
					Vector3(pillar_w, step_y * 0.80, pillar_d),
					Vector3(side_sign * half_x + drift_x, by, drift_z),
					_mat_cache["zeno_brick"]
				)
				brick.rotation = Vector3(
					rng.randf_range(-0.04, 0.04),
					rng.randf_range(-0.05, 0.05),
					rng.randf_range(-0.04, 0.04)
				)

		# Top floating white-brick lintel segments
		var top_count := maxi(5, int(round((inner_w + pillar_w * 2.0) / (0.48 * brick_scale))))
		var total_top_w := inner_w + pillar_w * 2.0
		var step_x := total_top_w / float(top_count)
		var lintel_y := inner_h + pillar_w * 0.48
		for k in top_count:
			var bx := -total_top_w * 0.5 + (float(k) + 0.5) * step_x
			var dy := rng.randf_range(-0.04, 0.05)
			_add_box(
				frame_node,
				"LintelBrick_%02d" % k,
				Vector3(step_x * 0.82, pillar_w * 0.92, pillar_d),
				Vector3(bx, lintel_y + dy, rng.randf_range(-0.04, 0.04)),
				_mat_cache["zeno_brick"]
			)

		# Thin glowing cyan wireframe inner seam trace outlining the forced perspective
		var wire_t := 0.032 * brick_scale
		_add_box(frame_node, "WireTraceL", Vector3(wire_t, inner_h, wire_t), Vector3(-inner_w * 0.5, inner_h * 0.5, 0.0), _mat_cache["wire_holo"])
		_add_box(frame_node, "WireTraceR", Vector3(wire_t, inner_h, wire_t), Vector3(inner_w * 0.5, inner_h * 0.5, 0.0), _mat_cache["wire_holo"])
		_add_box(frame_node, "WireTraceTop", Vector3(inner_w, wire_t, wire_t), Vector3(0.0, inner_h, 0.0), _mat_cache["wire_holo"])


func get_frame_count_generated() -> int:
	return frame_count


func _clear_generated() -> void:
	if _generated_root != null and is_instance_valid(_generated_root):
		remove_child(_generated_root)
		_generated_root.free()
		_generated_root = null
	for child in get_children():
		if child.has_meta(&"_structure_generated") or child.name == GENERATED_ROOT_NAME:
			remove_child(child)
			child.free()


func _ensure_materials() -> void:
	if not _mat_cache.is_empty():
		return
	_mat_cache["zeno_brick"] = _Mats.zeno_white_brick()
	_mat_cache["wire_holo"] = _Mats.seam_wireframe_holo()


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
