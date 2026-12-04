@tool
class_name Level1_1Sector3SqueezeBaffle3D
extends Node3D
## Parametric @tool composite entity for Backrooms Level 1.1 Sector 3.
## Generates alternating claustrophobic 1.8m squeeze baffles and 6.0m tall abyssal
## dark shafts whose upper walls disappear into cold grey-green fog.
## Preserves a guaranteed center walking corridor (>= 1.8m clear width) with
## StaticBody3D colliders on each baffle jaw.

const _Mats := preload("res://levels/backrooms/level_1_1/parts/level1_1_materials.gd")
const GENERATED_ROOT_NAME := "Sector3SqueezeBaffleGenerated"

@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		if is_inside_tree():
			rebuild()

@export var baffle_z_positions: PackedFloat32Array = PackedFloat32Array([
	-12.5, -28.0, -45.0, -64.0, -81.0, -93.6, -104.8
]):
	set(value):
		baffle_z_positions = value
		if is_inside_tree():
			rebuild()

@export_range(1.6, 2.4, 0.05) var narrow_clear_width := 1.82:
	set(value):
		narrow_clear_width = clampf(value, 1.6, 2.4)
		if is_inside_tree():
			rebuild()

@export_range(4.8, 7.2, 0.1) var shaft_width := 6.0:
	set(value):
		shaft_width = clampf(value, 4.8, 7.2)
		if is_inside_tree():
			rebuild()

@export_range(4.5, 7.0, 0.1) var shaft_height := 6.0:
	set(value):
		shaft_height = clampf(value, 4.5, 7.0)
		if is_inside_tree():
			rebuild()

@export_range(0.6, 2.4, 0.1) var baffle_depth := 1.35:
	set(value):
		baffle_depth = clampf(value, 0.6, 2.4)
		if is_inside_tree():
			rebuild()

@export var seed := 1309:
	set(value):
		seed = value
		if is_inside_tree():
			rebuild()

@export_tool_button("Rebuild Squeeze Baffles") var rebuild_button := rebuild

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

	var half_shaft := shaft_width * 0.5
	var half_clear := narrow_clear_width * 0.5
	var jaw_width := maxf(0.45, half_shaft - half_clear)

	var collider_body := StaticBody3D.new()
	collider_body.name = "SqueezeBaffleColliders"
	_generated_root.add_child(collider_body)

	for idx in baffle_z_positions.size():
		var z_pos := baffle_z_positions[idx]
		var pair_node := Node3D.new()
		pair_node.name = "SqueezeBaffle_%02d" % idx
		pair_node.position = Vector3(0.0, 0.0, z_pos)
		_generated_root.add_child(pair_node)

		# Subtle asymmetric lateral offset so the 1.8m slot feels unsettling, never flat
		var lateral_shift := rng.randf_range(-0.16, 0.16)
		if idx >= baffle_z_positions.size() - 2:
			# Keep final two baffles centered for clean blockade sightline & bypass
			lateral_shift = 0.0

		var left_inner := -half_clear + lateral_shift
		var right_inner := half_clear + lateral_shift
		var left_w := maxf(0.45, left_inner - (-half_shaft))
		var right_w := maxf(0.45, half_shaft - right_inner)
		var left_cx := -half_shaft + left_w * 0.5
		var right_cx := right_inner + right_w * 0.5

		# Monolithic dark concrete jaws rising full 6m into the black fog
		_add_box(pair_node, "JawLeft", Vector3(left_w, shaft_height, baffle_depth), Vector3(left_cx, shaft_height * 0.5, 0.0), _mat_cache["dark_concrete"])
		_add_box(pair_node, "JawRight", Vector3(right_w, shaft_height, baffle_depth), Vector3(right_cx, shaft_height * 0.5, 0.0), _mat_cache["dark_concrete"])

		# Heavy industrial steel edge channels on the inner 1.8m squeeze face
		_add_box(pair_node, "EdgeChannelLeft", Vector3(0.10, shaft_height, baffle_depth + 0.08), Vector3(left_inner - 0.05, shaft_height * 0.5, 0.0), _mat_cache["pipe_steel"])
		_add_box(pair_node, "EdgeChannelRight", Vector3(0.10, shaft_height, baffle_depth + 0.08), Vector3(right_inner + 0.05, shaft_height * 0.5, 0.0), _mat_cache["pipe_steel"])

		# Subtle low hazard scuff strips at ankle height to telegraph the 1.8m pinch
		_add_box(pair_node, "PinchStripLeft", Vector3(0.03, 0.16, baffle_depth + 0.10), Vector3(left_inner + 0.01, 0.18, 0.0), _mat_cache["hazard_stripe"])
		_add_box(pair_node, "PinchStripRight", Vector3(0.03, 0.16, baffle_depth + 0.10), Vector3(right_inner - 0.01, 0.18, 0.0), _mat_cache["hazard_stripe"])

		# Overhead megalophobic drop-lintel high in the fog (y = 4.6..6.0)
		_add_box(pair_node, "AbyssDropLintel", Vector3(shaft_width, 1.35, baffle_depth * 0.85), Vector3(0.0, shaft_height - 0.675, 0.0), _mat_cache["dark_concrete"])

		# Colliders for both jaws (leaving guaranteed >= 1.8m center clear gap)
		_add_box_collider(collider_body, "JawLeftCol_%02d" % idx, Vector3(left_w, shaft_height, baffle_depth), Vector3(left_cx, shaft_height * 0.5, z_pos))
		_add_box_collider(collider_body, "JawRightCol_%02d" % idx, Vector3(right_w, shaft_height, baffle_depth), Vector3(right_cx, shaft_height * 0.5, z_pos))

		# Between adjacent baffles, add towering megalophobic wall fins vanishing into ceiling fog
		if idx < baffle_z_positions.size() - 1:
			var next_z := baffle_z_positions[idx + 1]
			var mid_z := (z_pos + next_z) * 0.5
			var fin_node := Node3D.new()
			fin_node.name = "MegalophobiaShaftFins_%02d" % idx
			fin_node.position = Vector3(0.0, 0.0, mid_z)
			_generated_root.add_child(fin_node)
			for side_sign: float in [-1.0, 1.0]:
				var s_tag := "L" if side_sign < 0.0 else "R"
				_add_box(
					fin_node,
					"ShaftFin_%s" % s_tag,
					Vector3(0.32, shaft_height, 0.42),
					Vector3(side_sign * (half_shaft - 0.16), shaft_height * 0.5, 0.0),
					_mat_cache["dark_concrete"]
				)


func get_baffle_count_generated() -> int:
	return baffle_z_positions.size()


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
	_mat_cache["dark_concrete"] = _Mats.dark_corridor_concrete()
	_mat_cache["pipe_steel"] = _Mats.pipe_dark_steel()
	_mat_cache["hazard_stripe"] = _Mats.hazard_stripe()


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


func _add_box_collider(body: StaticBody3D, col_name: String, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	body.add_child(cs)
