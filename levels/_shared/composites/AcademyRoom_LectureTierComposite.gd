@tool
class_name AcademyRoom_LectureTierComposite
extends Node3D
## Parameterized Lecture Hall desk-bank & ceiling luminaire array composite.
## Generates repeating desk-bank floor plinth runners, front modesty ledges, overhead
## linear lecture pendant lamps across a (rows x cols) seating grid, wall acoustic
## pilasters, an optional front slate chalkboard panel, and optional part_scene slots.

const GENERATED_META := &"_structure_generated"

@export_range(1, 10) var rows: int = 3:
	set(v):
		rows = maxi(1, v)
		_schedule_rebuild()

@export_range(1, 6) var cols: int = 2:
	set(v):
		cols = maxi(1, v)
		_schedule_rebuild()

@export var spacing: Vector2 = Vector2(5.0, 2.0):
	set(v):
		spacing = Vector2(maxf(1.5, v.x), maxf(1.2, v.y))
		_schedule_rebuild()

@export_range(2.2, 5.0, 0.05) var ceiling_height: float = 2.75:
	set(v):
		ceiling_height = maxf(2.2, v)
		_schedule_rebuild()

@export_range(4.0, 18.0, 0.1) var hall_span_x: float = 9.8:
	set(v):
		hall_span_x = maxf(4.0, v)
		_schedule_rebuild()

@export var include_chalkboard: bool = true:
	set(v):
		include_chalkboard = v
		_schedule_rebuild()

@export var chalkboard_offset: Vector3 = Vector3(1.0, 1.55, -5.36):
	set(v):
		chalkboard_offset = v
		_schedule_rebuild()

## Optional PackedScene instanced at each seating bank (row, col) slot.
@export var part_scene: PackedScene = null:
	set(v):
		part_scene = v
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_action := rebuild

var _rebuild_queued: bool = false
var _mat_timber: StandardMaterial3D
var _mat_slate: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_light: StandardMaterial3D


func _ready() -> void:
	rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if not _rebuild_queued:
		_rebuild_queued = true
		call_deferred(&"rebuild")


func _ensure_materials() -> void:
	if _mat_timber == null:
		_mat_timber = StandardMaterial3D.new()
		_mat_timber.albedo_color = Color(0.28, 0.20, 0.13)
		_mat_timber.roughness = 0.66
	if _mat_slate == null:
		_mat_slate = StandardMaterial3D.new()
		_mat_slate.albedo_color = Color(0.12, 0.16, 0.14)
		_mat_slate.roughness = 0.85
	if _mat_brass == null:
		_mat_brass = StandardMaterial3D.new()
		_mat_brass.albedo_color = Color(0.65, 0.54, 0.30)
		_mat_brass.metallic = 0.75
		_mat_brass.roughness = 0.36
	if _mat_light == null:
		_mat_light = StandardMaterial3D.new()
		_mat_light.albedo_color = Color(0.95, 0.92, 0.84)
		_mat_light.emission_enabled = true
		_mat_light.emission = Color(0.94, 0.88, 0.74)
		_mat_light.emission_energy_multiplier = 0.75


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
	mesh.radial_segments = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	parent.add_child(mi)


func rebuild() -> void:
	_rebuild_queued = false
	_clear_generated()
	_ensure_materials()

	var root := Node3D.new()
	root.name = "LectureTierGenerated"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var x_span := float(cols - 1) * spacing.x
	var z_span := float(rows - 1) * spacing.y

	# Side-wall acoustic pilasters aligned to each seating row
	for r in rows:
		var row_z := -z_span * 0.5 + float(r) * spacing.y
		_add_box(root, "AcousticPilasterW_%d" % r, Vector3(-hall_span_x * 0.5 + 1.08, ceiling_height * 0.5, row_z), Vector3(0.12, ceiling_height - 0.12, 0.22), _mat_timber)
		_add_box(root, "AcousticPilasterE_%d" % r, Vector3(hall_span_x * 0.5 + 0.92, ceiling_height * 0.5, row_z), Vector3(0.12, ceiling_height - 0.12, 0.22), _mat_timber)

	# Repeating seating-bank modules (low timber floor plinth strip + overhead linear pendant)
	for r in rows:
		for c in cols:
			var bx := -x_span * 0.5 + float(c) * spacing.x
			var bz := -z_span * 0.5 + float(r) * spacing.y
			var bay := Node3D.new()
			bay.name = "LectureBank_%d_%d" % [r, c]
			bay.position = Vector3(bx, 0.0, bz)
			bay.set_meta(GENERATED_META, true)
			root.add_child(bay)

			# Low timber plinth strip under each desk row
			_add_box(bay, "TierPlinth", Vector3(0.45, 0.015, 0.40), Vector3(2.2, 0.03, 1.55), _mat_timber)

			# Overhead linear lecture-hall luminaire
			var drop := 0.30
			var lamp_y := ceiling_height - drop
			_add_cylinder(bay, "HangerL", Vector3(-0.35, ceiling_height - drop * 0.5, 0.15), 0.014, drop, _mat_brass)
			_add_cylinder(bay, "HangerR", Vector3(1.25, ceiling_height - drop * 0.5, 0.15), 0.014, drop, _mat_brass)
			_add_box(bay, "FixtureHousing", Vector3(0.45, lamp_y, 0.15), Vector3(1.9, 0.06, 0.14), _mat_brass)
			_add_box(bay, "FixtureDiffuser", Vector3(0.45, lamp_y - 0.035, 0.15), Vector3(1.8, 0.02, 0.10), _mat_light)

			if part_scene != null:
				var inst := part_scene.instantiate()
				if inst is Node3D:
					inst.name = "PartInstance"
					inst.set_meta(GENERATED_META, true)
					bay.add_child(inst)

	# Front lecture slate chalkboard with walnut frame & chalk tray
	if include_chalkboard:
		var cb := Node3D.new()
		cb.name = "ChalkboardAssembly"
		cb.position = chalkboard_offset
		cb.set_meta(GENERATED_META, true)
		root.add_child(cb)
		_add_box(cb, "SlateBoard", Vector3.ZERO, Vector3(4.2, 1.35, 0.05), _mat_slate)
		_add_box(cb, "FrameTop", Vector3(0.0, 0.70, 0.02), Vector3(4.36, 0.08, 0.08), _mat_timber)
		_add_box(cb, "FrameBottom", Vector3(0.0, -0.70, 0.05), Vector3(4.36, 0.08, 0.14), _mat_timber)
		_add_box(cb, "FrameLeft", Vector3(-2.14, 0.0, 0.02), Vector3(0.08, 1.36, 0.08), _mat_timber)
		_add_box(cb, "FrameRight", Vector3(2.14, 0.0, 0.02), Vector3(0.08, 1.36, 0.08), _mat_timber)
