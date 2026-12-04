@tool
class_name AcademyRoom_ClinicWardComposite
extends Node3D
## Parameterized Clinic Ward repeating bay composite.
## Generates privacy partition screens, overhead brass curtain tracks, examination
## ceiling lamps, and optional custom part_scene instances across a (rows x cols) grid.

const GENERATED_META := &"_structure_generated"

@export_range(1, 8) var rows: int = 2:
	set(v):
		rows = maxi(1, v)
		_schedule_rebuild()

@export_range(1, 6) var cols: int = 2:
	set(v):
		cols = maxi(1, v)
		_schedule_rebuild()

@export var spacing: Vector2 = Vector2(5.6, 4.0):
	set(v):
		spacing = Vector2(maxf(1.2, v.x), maxf(1.2, v.y))
		_schedule_rebuild()

@export_range(2.2, 4.5, 0.05) var ceiling_height: float = 2.75:
	set(v):
		ceiling_height = maxf(2.2, v)
		_schedule_rebuild()

@export_range(1.2, 2.4, 0.05) var screen_height: float = 1.85:
	set(v):
		screen_height = maxf(1.2, v)
		_schedule_rebuild()

@export_range(0.8, 2.6, 0.05) var screen_width: float = 1.65:
	set(v):
		screen_width = maxf(0.8, v)
		_schedule_rebuild()

## Optional PackedScene instanced at each bay (row, col) slot.
@export var part_scene: PackedScene = null:
	set(v):
		part_scene = v
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_action := rebuild

var _rebuild_queued: bool = false
var _mat_wood: StandardMaterial3D
var _mat_linen: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_lamp: StandardMaterial3D


func _ready() -> void:
	rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if not _rebuild_queued:
		_rebuild_queued = true
		call_deferred(&"rebuild")


func _ensure_materials() -> void:
	if _mat_wood == null:
		_mat_wood = StandardMaterial3D.new()
		_mat_wood.albedo_color = Color(0.32, 0.23, 0.15)
		_mat_wood.roughness = 0.65
	if _mat_linen == null:
		_mat_linen = StandardMaterial3D.new()
		_mat_linen.albedo_color = Color(0.84, 0.83, 0.78)
		_mat_linen.roughness = 0.86
	if _mat_brass == null:
		_mat_brass = StandardMaterial3D.new()
		_mat_brass.albedo_color = Color(0.68, 0.56, 0.32)
		_mat_brass.metallic = 0.78
		_mat_brass.roughness = 0.34
	if _mat_lamp == null:
		_mat_lamp = StandardMaterial3D.new()
		_mat_lamp.albedo_color = Color(0.95, 0.92, 0.84)
		_mat_lamp.emission_enabled = true
		_mat_lamp.emission = Color(0.92, 0.86, 0.72)
		_mat_lamp.emission_energy_multiplier = 0.7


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
	root.name = "ClinicWardGenerated"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var track_y := ceiling_height - 0.34
	var x_span := float(cols - 1) * spacing.x
	var z_span := float(rows - 1) * spacing.y

	for r in rows:
		for c in cols:
			var bay_x := -x_span * 0.5 + float(c) * spacing.x
			var bay_z := -z_span * 0.5 + float(r) * spacing.y
			var bay := Node3D.new()
			bay.name = "ClinicBay_%d_%d" % [r, c]
			bay.position = Vector3(bay_x, 0.0, bay_z)
			bay.set_meta(GENERATED_META, true)
			root.add_child(bay)

			# Overhead examination lamp fixture centered over each treatment bed bay
			var rod_h := 0.24
			_add_cylinder(bay, "LampRod", Vector3(0.0, ceiling_height - rod_h * 0.5, 0.0), 0.02, rod_h, _mat_brass)
			_add_cylinder(bay, "LampShade", Vector3(0.0, ceiling_height - rod_h - 0.04, 0.0), 0.22, 0.09, _mat_brass)
			_add_cylinder(bay, "LampDiffuser", Vector3(0.0, ceiling_height - rod_h - 0.09, 0.0), 0.17, 0.03, _mat_lamp)

			# Overhead curtain track rail framing the bed bay
			var side_sign := -1.0 if bay_x < 0.0 else 1.0
			var aisle_offset := -side_sign * 1.15
			_add_box(bay, "CurtainTrack_Aisle", Vector3(aisle_offset, track_y, 0.0), Vector3(0.04, 0.04, 2.2), _mat_brass)
			_add_cylinder(bay, "TrackHanger_F", Vector3(aisle_offset, (ceiling_height + track_y) * 0.5, -0.95), 0.012, ceiling_height - track_y, _mat_brass)
			_add_cylinder(bay, "TrackHanger_B", Vector3(aisle_offset, (ceiling_height + track_y) * 0.5, 0.95), 0.012, ceiling_height - track_y, _mat_brass)

			# Optional user-supplied part scene per bay
			if part_scene != null:
				var inst := part_scene.instantiate()
				if inst is Node3D:
					inst.name = "PartInstance"
					inst.set_meta(GENERATED_META, true)
					bay.add_child(inst)

	# Privacy partition screens separating consecutive rows in each column
	for c in cols:
		var bay_x := -x_span * 0.5 + float(c) * spacing.x
		for r in rows - 1:
			var mid_z := -z_span * 0.5 + (float(r) + 0.5) * spacing.y
			var scr := Node3D.new()
			scr.name = "PrivacyScreen_%d_%d" % [r, c]
			scr.position = Vector3(bay_x, 0.0, mid_z)
			scr.set_meta(GENERATED_META, true)
			root.add_child(scr)

			# Timber frame posts + top/bottom rails + frosted linen core
			var post_x := screen_width * 0.5
			_add_box(scr, "PostL", Vector3(-post_x, screen_height * 0.5, 0.0), Vector3(0.06, screen_height, 0.06), _mat_wood)
			_add_box(scr, "PostR", Vector3(post_x, screen_height * 0.5, 0.0), Vector3(0.06, screen_height, 0.06), _mat_wood)
			_add_box(scr, "FootL", Vector3(-post_x, 0.03, 0.0), Vector3(0.08, 0.06, 0.34), _mat_wood)
			_add_box(scr, "FootR", Vector3(post_x, 0.03, 0.0), Vector3(0.08, 0.06, 0.34), _mat_wood)
			_add_box(scr, "TopRail", Vector3(0.0, screen_height - 0.04, 0.0), Vector3(screen_width, 0.06, 0.05), _mat_wood)
			_add_box(scr, "BottomRail", Vector3(0.0, 0.22, 0.0), Vector3(screen_width, 0.06, 0.05), _mat_wood)
			_add_box(scr, "LinenPanel", Vector3(0.0, (screen_height + 0.18) * 0.5, 0.0), Vector3(screen_width - 0.10, screen_height - 0.32, 0.025), _mat_linen)
