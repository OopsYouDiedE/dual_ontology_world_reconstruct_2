@tool
class_name Level37PoolColonnade3D
extends Node3D
## Editor-live & runtime parametric white-ceramic colonnade composite for Backrooms Level 37.
## Generates a 2D row/column grid of tiled columns (plinth base + shaft + capital + collision),
## perimeter top entablature beams with collision, and optional axial pool archway frames.

const GENERATED_META: StringName = &"_l37_colonnade_generated"
const DEFAULT_ARCHWAY_PATH := "res://levels/backrooms/level_37/parts/pool_archway_frame.tscn"
const DEFAULT_LADDER_PATH := "res://levels/backrooms/level_37/parts/pool_ladder_stainless.tscn"
const Materials := preload("res://levels/backrooms/level_37/parts/level37_materials.gd")

@export_range(1, 12) var rows: int = 5:
	set(value):
		var v := clampi(value, 1, 12)
		if rows == v:
			return
		rows = v
		_schedule_rebuild()

@export_range(1, 12) var cols: int = 5:
	set(value):
		var v := clampi(value, 1, 12)
		if cols == v:
			return
		cols = v
		_schedule_rebuild()

@export_range(1.2, 12.0, 0.05) var spacing_x: float = 2.8:
	set(value):
		var v := maxf(0.8, value)
		if is_equal_approx(spacing_x, v):
			return
		spacing_x = v
		_schedule_rebuild()

@export_range(1.2, 12.0, 0.05) var spacing_z: float = 2.8:
	set(value):
		var v := maxf(0.8, value)
		if is_equal_approx(spacing_z, v):
			return
		spacing_z = v
		_schedule_rebuild()

@export_range(2.0, 12.0, 0.05) var column_height: float = 5.4:
	set(value):
		var v := maxf(1.5, value)
		if is_equal_approx(column_height, v):
			return
		column_height = v
		_schedule_rebuild()

@export_range(0.2, 1.5, 0.02) var column_width: float = 0.56:
	set(value):
		var v := maxf(0.18, value)
		if is_equal_approx(column_width, v):
			return
		column_width = v
		_schedule_rebuild()

@export_range(0.05, 0.6, 0.02) var base_height: float = 0.16:
	set(value):
		var v := clampf(value, 0.05, 0.6)
		if is_equal_approx(base_height, v):
			return
		base_height = v
		_schedule_rebuild()

@export_range(0.05, 0.6, 0.02) var capital_height: float = 0.16:
	set(value):
		var v := clampf(value, 0.05, 0.6)
		if is_equal_approx(capital_height, v):
			return
		capital_height = v
		_schedule_rebuild()

@export var include_beams: bool = true:
	set(value):
		if include_beams == value:
			return
		include_beams = value
		_schedule_rebuild()

@export_range(0.2, 3.5, 0.05) var beam_height: float = 2.2:
	set(value):
		var v := maxf(0.15, value)
		if is_equal_approx(beam_height, v):
			return
		beam_height = v
		_schedule_rebuild()

@export var skip_center_axes: bool = true:
	set(value):
		if skip_center_axes == value:
			return
		skip_center_axes = value
		_schedule_rebuild()

@export_range(0.0, 3.0, 0.05) var inner_base_drop: float = 0.4:
	set(value):
		var v := maxf(0.0, value)
		if is_equal_approx(inner_base_drop, v):
			return
		inner_base_drop = v
		_schedule_rebuild()

@export var water_level: float = -0.05:
	set(value):
		if is_equal_approx(water_level, value):
			return
		water_level = value
		_schedule_rebuild()

@export var place_axial_archways: bool = true:
	set(value):
		if place_axial_archways == value:
			return
		place_axial_archways = value
		_schedule_rebuild()

@export var archway_scene: PackedScene:
	set(value):
		if archway_scene == value:
			return
		archway_scene = value
		_schedule_rebuild()

@export var place_pool_ladders: bool = false:
	set(value):
		if place_pool_ladders == value:
			return
		place_pool_ladders = value
		_schedule_rebuild()

@export var ladder_scene: PackedScene:
	set(value):
		if ladder_scene == value:
			return
		ladder_scene = value
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_action := rebuild

var _rebuild_queued := false


func _ready() -> void:
	rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_run_queued_rebuild.call_deferred()


func _run_queued_rebuild() -> void:
	_rebuild_queued = false
	if not is_inside_tree():
		return
	rebuild()


func clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META):
			remove_child(child)
			if is_inside_tree() and not Engine.is_editor_hint():
				child.queue_free()
			else:
				child.free()


func rebuild() -> void:
	clear_generated()

	var root_holder := Node3D.new()
	root_holder.name = "GeneratedColonnade"
	root_holder.set_meta(GENERATED_META, true)
	add_child(root_holder)

	var mat_dry: Material = Materials.ceramic_tile_white()
	var mat_wet: Material = Materials.ceramic_tile_submerged(water_level)

	var half_x := float(cols - 1) * spacing_x * 0.5
	var half_z := float(rows - 1) * spacing_z * 0.5
	var mid_c := int(cols / 2)
	var mid_r := int(rows / 2)
	var use_axial_skip := skip_center_axes and rows >= 3 and cols >= 3 and (rows % 2 == 1) and (cols % 2 == 1)

	for r in rows:
		for c in cols:
			if use_axial_skip and (r == mid_r or c == mid_c):
				continue
			var is_perimeter := (r == 0 or r == rows - 1 or c == 0 or c == cols - 1)
			var pos_x := float(c) * spacing_x - half_x
			var pos_z := float(r) * spacing_z - half_z
			var col_w := column_width if is_perimeter else column_width * 1.14
			var base_y := 0.0 if is_perimeter else -inner_base_drop
			var col_h := column_height - base_y
			var col_mat := mat_dry if is_perimeter else mat_wet
			var col_name := "Col_%d_%d" % [r, c]
			_build_column(root_holder, col_name, Vector3(pos_x, base_y, pos_z), col_w, col_h, col_mat)

	if include_beams:
		var beam_y := column_height - beam_height * 0.5
		var span_x := float(cols - 1) * spacing_x + column_width
		var span_z := float(rows - 1) * spacing_z + column_width
		if cols >= 2 and rows >= 2:
			_build_beam(root_holder, "EntablatureNorth", Vector3(0.0, beam_y, -half_z), Vector3(span_x, beam_height, column_width), mat_dry)
			_build_beam(root_holder, "EntablatureSouth", Vector3(0.0, beam_y, half_z), Vector3(span_x, beam_height, column_width), mat_dry)
			var inner_span_z := maxf(0.2, float(rows - 1) * spacing_z - column_width)
			_build_beam(root_holder, "EntablatureWest", Vector3(-half_x, beam_y, 0.0), Vector3(column_width, beam_height, inner_span_z), mat_dry)
			_build_beam(root_holder, "EntablatureEast", Vector3(half_x, beam_y, 0.0), Vector3(column_width, beam_height, inner_span_z), mat_dry)
		elif cols >= 2:
			_build_beam(root_holder, "EntablatureBeamX", Vector3(0.0, beam_y, 0.0), Vector3(span_x, beam_height, column_width), mat_dry)
		elif rows >= 2:
			_build_beam(root_holder, "EntablatureBeamZ", Vector3(0.0, beam_y, 0.0), Vector3(column_width, beam_height, span_z), mat_dry)

	if place_axial_archways and use_axial_skip:
		var arch_packed := archway_scene
		if arch_packed == null:
			arch_packed = ResourceLoader.load(DEFAULT_ARCHWAY_PATH) as PackedScene
		if arch_packed != null:
			_spawn_part(root_holder, arch_packed, "Archway_North", Vector3(0.0, 0.0, -half_z), 0.0)
			_spawn_part(root_holder, arch_packed, "Archway_South", Vector3(0.0, 0.0, half_z), 0.0)
			_spawn_part(root_holder, arch_packed, "Archway_West", Vector3(-half_x, 0.0, 0.0), PI * 0.5)
			_spawn_part(root_holder, arch_packed, "Archway_East", Vector3(half_x, 0.0, 0.0), PI * 0.5)

	if place_pool_ladders and rows >= 2 and cols >= 2:
		var ladder_packed := ladder_scene
		if ladder_packed == null:
			ladder_packed = ResourceLoader.load(DEFAULT_LADDER_PATH) as PackedScene
		if ladder_packed != null:
			_spawn_part(root_holder, ladder_packed, "PoolLadder_East", Vector3(half_x, 0.0, 0.0), -PI * 0.5)


func _build_column(parent: Node3D, col_name: String, base_pos: Vector3, width: float, height: float, mat: Material) -> void:
	var holder := Node3D.new()
	holder.name = col_name
	holder.position = base_pos
	parent.add_child(holder)

	var bh := minf(base_height, height * 0.2)
	var ch := minf(capital_height, height * 0.2)
	var shaft_h := maxf(0.1, height - bh - ch)
	var plinth_w := width + 0.10
	var cap_w := width + 0.08

	var plinth := MeshInstance3D.new()
	plinth.name = "Plinth"
	var plinth_mesh := BoxMesh.new()
	plinth_mesh.size = Vector3(plinth_w, bh, plinth_w)
	plinth.mesh = plinth_mesh
	plinth.material_override = mat
	plinth.position = Vector3(0.0, bh * 0.5, 0.0)
	holder.add_child(plinth)

	var shaft := MeshInstance3D.new()
	shaft.name = "Shaft"
	var shaft_mesh := BoxMesh.new()
	shaft_mesh.size = Vector3(width, shaft_h, width)
	shaft.mesh = shaft_mesh
	shaft.material_override = mat
	shaft.position = Vector3(0.0, bh + shaft_h * 0.5, 0.0)
	holder.add_child(shaft)

	var capital := MeshInstance3D.new()
	capital.name = "Capital"
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(cap_w, ch, cap_w)
	capital.mesh = cap_mesh
	capital.material_override = mat
	capital.position = Vector3(0.0, height - ch * 0.5, 0.0)
	holder.add_child(capital)

	var body := StaticBody3D.new()
	body.name = "Collision"
	var shape_node := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(width, height, width)
	shape_node.shape = box_shape
	shape_node.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(shape_node)
	holder.add_child(body)


func _build_beam(parent: Node3D, beam_name: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = beam_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

	var body := StaticBody3D.new()
	body.name = "Collision"
	var shape_node := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape_node.shape = box_shape
	body.add_child(shape_node)
	mi.add_child(body)


func _spawn_part(parent: Node3D, packed: PackedScene, node_name: String, pos: Vector3, yaw: float) -> void:
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return
	inst.name = node_name
	inst.position = pos
	inst.rotation.y = yaw
	parent.add_child(inst)
