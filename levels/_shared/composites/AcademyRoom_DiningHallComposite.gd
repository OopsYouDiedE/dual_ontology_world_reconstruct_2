@tool
class_name AcademyRoom_DiningHallComposite
extends Node3D
## Parameterized Dining Hall refectory bay composite.
## Generates repeating refectory table-bay plinth runners, bench rail sets, exposed
## overhead oak ceiling tie-beams, suspended brass pendant clusters, and optional
## part_scene instances across a (rows x cols) grid.

const GENERATED_META := &"_structure_generated"

@export_range(1, 8) var rows: int = 2:
	set(v):
		rows = maxi(1, v)
		_schedule_rebuild()

@export_range(1, 6) var cols: int = 2:
	set(v):
		cols = maxi(1, v)
		_schedule_rebuild()

@export var spacing: Vector2 = Vector2(7.0, 5.0):
	set(v):
		spacing = Vector2(maxf(2.0, v.x), maxf(2.0, v.y))
		_schedule_rebuild()

@export_range(2.2, 5.0, 0.05) var ceiling_height: float = 2.75:
	set(v):
		ceiling_height = maxf(2.2, v)
		_schedule_rebuild()

@export_range(6.0, 20.0, 0.1) var hall_span_x: float = 13.8:
	set(v):
		hall_span_x = maxf(4.0, v)
		_schedule_rebuild()

## Optional PackedScene instanced at each dining bay (row, col) slot.
@export var part_scene: PackedScene = null:
	set(v):
		part_scene = v
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_action := rebuild

var _rebuild_queued: bool = false
var _mat_oak: StandardMaterial3D
var _mat_runner: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_candle: StandardMaterial3D


func _ready() -> void:
	rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if not _rebuild_queued:
		_rebuild_queued = true
		call_deferred(&"rebuild")


func _ensure_materials() -> void:
	if _mat_oak == null:
		_mat_oak = StandardMaterial3D.new()
		_mat_oak.albedo_color = Color(0.26, 0.18, 0.11)
		_mat_oak.roughness = 0.68
	if _mat_runner == null:
		_mat_runner = StandardMaterial3D.new()
		_mat_runner.albedo_color = Color(0.38, 0.16, 0.14)
		_mat_runner.roughness = 0.88
	if _mat_brass == null:
		_mat_brass = StandardMaterial3D.new()
		_mat_brass.albedo_color = Color(0.68, 0.56, 0.32)
		_mat_brass.metallic = 0.78
		_mat_brass.roughness = 0.34
	if _mat_candle == null:
		_mat_candle = StandardMaterial3D.new()
		_mat_candle.albedo_color = Color(0.96, 0.90, 0.76)
		_mat_candle.emission_enabled = true
		_mat_candle.emission = Color(0.95, 0.78, 0.45)
		_mat_candle.emission_energy_multiplier = 0.8


func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META):
			remove_child(child)
			child.queue_free()


func _add_box(parent: Node3D, node_name: String, center: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.set_meta(GENERATED_META, true)
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	parent.add_child(mi)


func _add_cylinder(parent: Node3D, node_name: String, center: Vector3, radius: float, height: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.set_meta(GENERATED_META, true)
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	parent.add_child(mi)


func rebuild() -> void:
	_rebuild_queued = false
	_clear_generated()
	_ensure_materials()

	var root := Node3D.new()
	root.name = "DiningHallGenerated"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var x_span := float(cols - 1) * spacing.x
	var z_span := float(rows - 1) * spacing.y

	# Transverse oak ceiling tie-beams and wall pilasters per dining row
	for r in rows:
		var row_z := -z_span * 0.5 + float(r) * spacing.y
		_add_box(root, "CeilingBeam_%d" % r, Vector3(0.0, ceiling_height - 0.11, row_z), Vector3(hall_span_x, 0.20, 0.22), _mat_oak)
		_add_box(root, "PilasterW_%d" % r, Vector3(-hall_span_x * 0.5 + 0.08, (ceiling_height - 0.20) * 0.5, row_z), Vector3(0.14, ceiling_height - 0.20, 0.24), _mat_oak)
		_add_box(root, "PilasterE_%d" % r, Vector3(hall_span_x * 0.5 - 0.08, (ceiling_height - 0.20) * 0.5, row_z), Vector3(0.14, ceiling_height - 0.20, 0.24), _mat_oak)

	# Per-bay refectory floor runner, bench trim rails, and suspended brass candelabra
	for r in rows:
		for c in cols:
			var bay_x := -x_span * 0.5 + float(c) * spacing.x
			var bay_z := -z_span * 0.5 + float(r) * spacing.y
			var bay := Node3D.new()
			bay.name = "DiningBay_%d_%d" % [r, c]
			bay.position = Vector3(bay_x, 0.0, bay_z)
			bay.set_meta(GENERATED_META, true)
			root.add_child(bay)

			# Low woven floor runner framing the table & chairs
			_add_box(bay, "BayRunner", Vector3(0.45, 0.008, 0.45), Vector3(2.5, 0.016, 3.2), _mat_runner)

			# Suspended brass chandelier/pendant cluster from the row beam
			var drop_h := 0.44
			var ring_y := ceiling_height - 0.20 - drop_h
			_add_cylinder(bay, "ChandelierRod", Vector3(0.45, ceiling_height - 0.20 - drop_h * 0.5, 0.0), 0.018, drop_h, _mat_brass)
			_add_box(bay, "ChandelierBar", Vector3(0.45, ring_y, 0.0), Vector3(1.15, 0.04, 0.06), _mat_brass)
			for idx: int in [-1, 0, 1]:
				var lx := 0.45 + float(idx) * 0.45
				_add_cylinder(bay, "GlobeCup_%d" % (idx + 1), Vector3(lx, ring_y + 0.05, 0.0), 0.06, 0.05, _mat_brass)
				_add_cylinder(bay, "CandleGlobe_%d" % (idx + 1), Vector3(lx, ring_y + 0.13, 0.0), 0.04, 0.11, _mat_candle)

			if part_scene != null:
				var inst := part_scene.instantiate()
				if inst is Node3D:
					inst.name = "PartInstance"
					inst.set_meta(GENERATED_META, true)
					bay.add_child(inst)
