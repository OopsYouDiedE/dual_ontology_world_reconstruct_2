@tool
class_name Level1_5NegativeColonnade3D
extends Node3D
## Editor-live & runtime parametric composite entity for Backrooms Level 1.5 ("Inverted").
## Generates symmetric pairs of alternating monochrome negative-film columns (with plinth,
## shaft, capital, and StaticBody3D colliders), longitudinal & cross ceiling beams, and
## optional inverted ceiling furniture cluster accents.

const L15Mat := preload("res://levels/backrooms/level_1_5/parts/level1_5_materials.gd")
const DEFAULT_CLUSTER_SCENE_PATH := "res://levels/backrooms/level_1_5/parts/inverted_furniture_cluster.tscn"
const GENERATED_META: StringName = &"_l15_negative_colonnade_generated"

@export var preview_in_editor := true:
	set(value):
		if preview_in_editor == value:
			return
		preview_in_editor = value
		_schedule_rebuild()

@export_range(1, 16) var pair_count := 4:
	set(value):
		var clamped := clampi(value, 1, 16)
		if pair_count == clamped:
			return
		pair_count = clamped
		_schedule_rebuild()

@export_range(0.8, 12.0, 0.05) var spacing_z := 2.8:
	set(value):
		var clamped := maxf(0.8, value)
		if is_equal_approx(spacing_z, clamped):
			return
		spacing_z = clamped
		_schedule_rebuild()

@export_range(0.8, 10.0, 0.05) var corridor_half_width := 3.2:
	set(value):
		var clamped := maxf(0.8, value)
		if is_equal_approx(corridor_half_width, clamped):
			return
		corridor_half_width = clamped
		_schedule_rebuild()

@export_range(1.5, 10.0, 0.05) var column_height := 4.4:
	set(value):
		var clamped := maxf(1.5, value)
		if is_equal_approx(column_height, clamped):
			return
		column_height = clamped
		_schedule_rebuild()

@export_range(0.2, 1.4, 0.02) var column_width := 0.56:
	set(value):
		var clamped := clampf(value, 0.2, 1.4)
		if is_equal_approx(column_width, clamped):
			return
		column_width = clamped
		_schedule_rebuild()

@export var alternate_polarity := true:
	set(value):
		if alternate_polarity == value:
			return
		alternate_polarity = value
		_schedule_rebuild()

@export var include_longitudinal_beams := true:
	set(value):
		if include_longitudinal_beams == value:
			return
		include_longitudinal_beams = value
		_schedule_rebuild()

@export var include_cross_beams := true:
	set(value):
		if include_cross_beams == value:
			return
		include_cross_beams = value
		_schedule_rebuild()

@export_range(0.0, 24.0, 0.1) var cross_beam_span := 0.0:
	set(value):
		var clamped := maxf(0.0, value)
		if is_equal_approx(cross_beam_span, clamped):
			return
		cross_beam_span = clamped
		_schedule_rebuild()

@export var include_colliders := true:
	set(value):
		if include_colliders == value:
			return
		include_colliders = value
		_schedule_rebuild()

@export var place_ceiling_clusters := false:
	set(value):
		if place_ceiling_clusters == value:
			return
		place_ceiling_clusters = value
		_schedule_rebuild()

@export var ceiling_cluster_scene: PackedScene:
	set(value):
		if ceiling_cluster_scene == value:
			return
		ceiling_cluster_scene = value
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_action := rebuild

var _rebuild_queued := false
var _mat_black: StandardMaterial3D
var _mat_white: StandardMaterial3D


func _ready() -> void:
	if preview_in_editor or not Engine.is_editor_hint():
		rebuild()
	else:
		clear_generated()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_generated()
		return
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_run_queued_rebuild.call_deferred()


func _run_queued_rebuild() -> void:
	_rebuild_queued = false
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_generated()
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


func get_generated_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for child in get_children():
		if child is Node3D and child.has_meta(GENERATED_META):
			out.append(child as Node3D)
	return out


func _ensure_materials() -> void:
	if _mat_black == null:
		_mat_black = L15Mat.negative_wall_black()
	if _mat_white == null:
		_mat_white = L15Mat.negative_wall_white()


func _resolve_cluster_scene() -> PackedScene:
	if ceiling_cluster_scene != null:
		return ceiling_cluster_scene
	if ResourceLoader.exists(DEFAULT_CLUSTER_SCENE_PATH):
		return ResourceLoader.load(DEFAULT_CLUSTER_SCENE_PATH) as PackedScene
	return null


func rebuild() -> void:
	clear_generated()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	_ensure_materials()

	var count := clampi(pair_count, 1, 16)
	var half_span_z := float(count - 1) * 0.5 * spacing_z
	var plinth_h := minf(0.24, column_height * 0.12)
	var cap_h := minf(0.22, column_height * 0.11)
	var shaft_h := maxf(0.2, column_height - plinth_h - cap_h)

	var plinth_mesh := BoxMesh.new()
	plinth_mesh.size = Vector3(column_width * 1.24, plinth_h, column_width * 1.24)
	var shaft_mesh := BoxMesh.new()
	shaft_mesh.size = Vector3(column_width, shaft_h, column_width)
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(column_width * 1.24, cap_h, column_width * 1.24)
	var col_shape := BoxShape3D.new()
	col_shape.size = Vector3(column_width, column_height, column_width)

	var span_x := cross_beam_span if cross_beam_span > 0.01 else (corridor_half_width * 2.0 + column_width)
	var cross_beam_mesh := BoxMesh.new()
	cross_beam_mesh.size = Vector3(span_x, 0.18, 0.28)

	for i in count:
		var z_pos := half_span_z - float(i) * spacing_z
		var is_dark := (i % 2 == 0) if alternate_polarity else true
		var primary_mat := _mat_black if is_dark else _mat_white
		var accent_mat := _mat_white if is_dark else _mat_black
		var suffix := "B" if is_dark else "W"

		_add_column(
			"ColonnadePillar_L%d_%s" % [i + 1, suffix],
			Vector3(-corridor_half_width, 0.0, z_pos),
			plinth_mesh, shaft_mesh, cap_mesh, col_shape,
			plinth_h, shaft_h, cap_h,
			primary_mat, accent_mat
		)
		_add_column(
			"ColonnadePillar_R%d_%s" % [i + 1, suffix],
			Vector3(corridor_half_width, 0.0, z_pos),
			plinth_mesh, shaft_mesh, cap_mesh, col_shape,
			plinth_h, shaft_h, cap_h,
			primary_mat, accent_mat
		)

		if include_cross_beams:
			var beam := MeshInstance3D.new()
			beam.name = "ColonnadeCrossBeam_%d" % (i + 1)
			beam.mesh = cross_beam_mesh
			beam.material_override = _mat_black
			beam.position = Vector3(0.0, column_height - 0.09, z_pos)
			beam.set_meta(GENERATED_META, true)
			add_child(beam)

	if include_longitudinal_beams:
		var long_len := maxf(float(count - 1) * spacing_z + column_width * 1.6, column_width * 2.0)
		var long_mesh := BoxMesh.new()
		long_mesh.size = Vector3(0.32, 0.22, long_len)
		for side in [-1.0, 1.0]:
			var lbeam := MeshInstance3D.new()
			lbeam.name = "ColonnadeLongBeam_%s" % ("L" if side < 0.0 else "R")
			lbeam.mesh = long_mesh
			lbeam.material_override = _mat_black
			lbeam.position = Vector3(side * corridor_half_width, column_height - 0.11, 0.0)
			lbeam.set_meta(GENERATED_META, true)
			add_child(lbeam)

	if place_ceiling_clusters:
		var cluster_packed := _resolve_cluster_scene()
		if cluster_packed != null:
			for i in count:
				if i % 2 != 0:
					continue
				var z_pos := half_span_z - float(i) * spacing_z
				var cluster := cluster_packed.instantiate() as Node3D
				if cluster != null:
					cluster.name = "CeilingInvertedCluster_%d" % (i + 1)
					cluster.position = Vector3(0.0, column_height, z_pos)
					cluster.set_meta(GENERATED_META, true)
					add_child(cluster)


func _add_column(
	node_name: String,
	base_pos: Vector3,
	plinth_mesh: BoxMesh,
	shaft_mesh: BoxMesh,
	cap_mesh: BoxMesh,
	col_shape: BoxShape3D,
	plinth_h: float,
	shaft_h: float,
	cap_h: float,
	primary_mat: Material,
	accent_mat: Material
) -> void:
	var col_root := Node3D.new()
	col_root.name = node_name
	col_root.position = base_pos
	col_root.set_meta(GENERATED_META, true)

	var plinth := MeshInstance3D.new()
	plinth.name = "Plinth"
	plinth.mesh = plinth_mesh
	plinth.material_override = accent_mat
	plinth.position = Vector3(0.0, plinth_h * 0.5, 0.0)
	col_root.add_child(plinth)

	var shaft := MeshInstance3D.new()
	shaft.name = "Shaft"
	shaft.mesh = shaft_mesh
	shaft.material_override = primary_mat
	shaft.position = Vector3(0.0, plinth_h + shaft_h * 0.5, 0.0)
	col_root.add_child(shaft)

	var cap := MeshInstance3D.new()
	cap.name = "Capital"
	cap.mesh = cap_mesh
	cap.material_override = accent_mat
	cap.position = Vector3(0.0, plinth_h + shaft_h + cap_h * 0.5, 0.0)
	col_root.add_child(cap)

	if include_colliders:
		var body := StaticBody3D.new()
		body.name = "Collider"
		var shape_node := CollisionShape3D.new()
		shape_node.name = "Shape"
		shape_node.shape = col_shape
		shape_node.position = Vector3(0.0, column_height * 0.5, 0.0)
		body.add_child(shape_node)
		col_root.add_child(body)

	add_child(col_root)
