@tool
class_name AcademyRoom_ArchitecturalShell
extends Node3D
## Parameterized solid architectural outer shell for Academy structure scenes.
## Wraps interior SmartWall3D/SmartFloorZone3D rooms with thick closed-manifold exterior
## masonry walls, corner pilasters, doorway jamb reveals and lintel headers, a deep solid
## foundation plinth, a thick roof slab with cornice parapet, and an optional stairwell
## upper shaft enclosure so no single-sided or hollow faces are visible from any angle.

const GENERATED_META := &"_structure_generated"

@export var room_min: Vector2 = Vector2(12.0, 12.0):
	set(v):
		room_min = v
		_schedule_rebuild()

@export var room_max: Vector2 = Vector2(21.0, 20.0):
	set(v):
		room_max = v
		_schedule_rebuild()

@export_range(2.0, 12.0, 0.05) var wall_height: float = 2.75:
	set(v):
		wall_height = maxf(2.0, v)
		_schedule_rebuild()

@export_range(0.15, 1.2, 0.02) var shell_thickness: float = 0.36:
	set(v):
		shell_thickness = maxf(0.15, v)
		_schedule_rebuild()

@export_range(0.2, 2.0, 0.05) var foundation_depth: float = 0.60:
	set(v):
		foundation_depth = maxf(0.2, v)
		_schedule_rebuild()

@export_range(0.15, 1.2, 0.02) var roof_thickness: float = 0.34:
	set(v):
		roof_thickness = maxf(0.15, v)
		_schedule_rebuild()

## Doorway opening intervals along the north wall (z = room_min.y), each Vector2(x_start, x_end).
@export var north_doorways: PackedVector2Array = PackedVector2Array():
	set(v):
		north_doorways = v
		_schedule_rebuild()

@export_range(1.8, 3.0, 0.05) var door_height: float = 2.25:
	set(v):
		door_height = maxf(1.8, v)
		_schedule_rebuild()

@export_group("Stairwell Shaft")
@export var stairwell_shaft_mode: bool = false:
	set(v):
		stairwell_shaft_mode = v
		_schedule_rebuild()

@export_range(0.0, 12.0, 0.05) var shaft_extra_height: float = 2.85:
	set(v):
		shaft_extra_height = maxf(0.0, v)
		_schedule_rebuild()

@export_group("Collision & Build")
@export var generate_collision: bool = true:
	set(v):
		generate_collision = v
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_action := rebuild

var _rebuild_queued: bool = false
var _mat_masonry: StandardMaterial3D
var _mat_plinth: StandardMaterial3D
var _mat_roof: StandardMaterial3D
var _mat_ceiling: StandardMaterial3D
var _mat_trim: StandardMaterial3D


func _ready() -> void:
	rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if not _rebuild_queued:
		_rebuild_queued = true
		call_deferred(&"rebuild")


func _ensure_materials() -> void:
	if _mat_masonry == null:
		_mat_masonry = StandardMaterial3D.new()
		_mat_masonry.albedo_color = Color(0.36, 0.35, 0.33)
		_mat_masonry.roughness = 0.88
	if _mat_plinth == null:
		_mat_plinth = StandardMaterial3D.new()
		_mat_plinth.albedo_color = Color(0.22, 0.22, 0.24)
		_mat_plinth.roughness = 0.90
	if _mat_roof == null:
		_mat_roof = StandardMaterial3D.new()
		_mat_roof.albedo_color = Color(0.18, 0.19, 0.22)
		_mat_roof.roughness = 0.86
	if _mat_ceiling == null:
		_mat_ceiling = StandardMaterial3D.new()
		_mat_ceiling.albedo_color = Color(0.75, 0.72, 0.67)
		_mat_ceiling.roughness = 0.92
	if _mat_trim == null:
		_mat_trim = StandardMaterial3D.new()
		_mat_trim.albedo_color = Color(0.27, 0.26, 0.25)
		_mat_trim.roughness = 0.82


func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META):
			remove_child(child)
			child.queue_free()


func _add_box(
	parent: Node3D,
	body: StaticBody3D,
	node_name: String,
	center: Vector3,
	size: Vector3,
	mat: Material,
	with_col: bool = true
) -> void:
	if size.x <= 0.005 or size.y <= 0.005 or size.z <= 0.005:
		return
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.set_meta(GENERATED_META, true)
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	parent.add_child(mi)

	if with_col and body != null:
		var cs := CollisionShape3D.new()
		cs.name = node_name + "_Col"
		cs.set_meta(GENERATED_META, true)
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		cs.position = center
		body.add_child(cs)


func rebuild() -> void:
	_rebuild_queued = false
	_clear_generated()
	_ensure_materials()

	var x0 := minf(room_min.x, room_max.x)
	var x1 := maxf(room_min.x, room_max.x)
	var z0 := minf(room_min.y, room_max.y)
	var z1 := maxf(room_min.y, room_max.y)
	var w := x1 - x0
	var d := z1 - z0
	if w < 1.0 or d < 1.0:
		return

	var root := Node3D.new()
	root.name = "ShellVisuals"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var body: StaticBody3D = null
	if generate_collision:
		body = StaticBody3D.new()
		body.name = "ShellCollision"
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta(GENERATED_META, true)
		add_child(body)

	var t := shell_thickness
	# Interior SmartWall3D has half-thickness ~0.065m; seat outer shell right against exterior face
	# with slight overlap into the outer half of the interior wall to guarantee zero hairline gaps.
	var inset := 0.04
	var outer_x0 := x0 - t + inset
	var outer_x1 := x1 + t - inset
	var outer_z0 := z0 - t + inset
	var outer_z1 := z1 + t - inset
	var outer_w := outer_x1 - outer_x0
	var outer_d := outer_z1 - outer_z0
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5

	var total_wall_h := wall_height + (shaft_extra_height if stairwell_shaft_mode else 0.0)

	# 1. Thick solid foundation plinth (below existing 0.15m SmartFloorZone3D, slightly overlapping).
	var plinth_overhang := 0.12
	var plinth_top := -0.10
	var plinth_size := Vector3(outer_w + plinth_overhang * 2.0, foundation_depth, outer_d + plinth_overhang * 2.0)
	_add_box(
		root, body, "FoundationPlinth",
		Vector3(cx, plinth_top - foundation_depth * 0.5, cz),
		plinth_size, _mat_plinth, true
	)

	# 2. Exterior thick perimeter walls (South, West, East full-height; North segmented around doorways).
	# South wall
	_add_box(
		root, body, "OuterWall_South",
		Vector3(cx, total_wall_h * 0.5, z1 + (t - inset) * 0.5),
		Vector3(outer_w, total_wall_h, t), _mat_masonry, true
	)
	# West wall
	_add_box(
		root, body, "OuterWall_West",
		Vector3(x0 - (t - inset) * 0.5, total_wall_h * 0.5, cz),
		Vector3(t, total_wall_h, outer_d), _mat_masonry, true
	)
	# East wall
	_add_box(
		root, body, "OuterWall_East",
		Vector3(x1 + (t - inset) * 0.5, total_wall_h * 0.5, cz),
		Vector3(t, total_wall_h, outer_d), _mat_masonry, true
	)

	# North wall with doorway cutouts + doorway lintels & jamb reveals
	var sorted_doors: Array[Vector2] = []
	for op in north_doorways:
		var a := clampf(minf(op.x, op.y), x0, x1)
		var b := clampf(maxf(op.x, op.y), x0, x1)
		if b - a > 0.2:
			sorted_doors.append(Vector2(a, b))
	sorted_doors.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)

	var cursor := outer_x0
	var north_cz := z0 - (t - inset) * 0.5
	var seg_idx := 0
	for door_idx in sorted_doors.size():
		var op := sorted_doors[door_idx]
		if op.x > cursor + 0.01:
			var seg_w := op.x - cursor
			_add_box(
				root, body, "OuterWall_North_%d" % seg_idx,
				Vector3(cursor + seg_w * 0.5, total_wall_h * 0.5, north_cz),
				Vector3(seg_w, total_wall_h, t), _mat_masonry, true
			)
			seg_idx += 1

		# Transom/lintel header above doorway opening up to total_wall_h
		var dh := minf(door_height, wall_height - 0.15)
		var header_h := total_wall_h - dh
		var op_w := op.y - op.x
		var op_cx := (op.x + op.y) * 0.5
		_add_box(
			root, body, "DoorHeader_%d" % door_idx,
			Vector3(op_cx, dh + header_h * 0.5, north_cz),
			Vector3(op_w + 0.04, header_h, t + 0.04), _mat_masonry, true
		)
		# Stone lintel & jamb trim frames covering full wall thickness
		var trim_d := t + 0.14
		var trim_z := z0 - (t - inset) * 0.5 + 0.02
		_add_box(
			root, body, "DoorLintelTrim_%d" % door_idx,
			Vector3(op_cx, dh + 0.07, trim_z),
			Vector3(op_w + 0.24, 0.14, trim_d), _mat_trim, false
		)
		_add_box(
			root, body, "DoorJambL_%d" % door_idx,
			Vector3(op.x - 0.05, dh * 0.5, trim_z),
			Vector3(0.10, dh, trim_d), _mat_trim, false
		)
		_add_box(
			root, body, "DoorJambR_%d" % door_idx,
			Vector3(op.y + 0.05, dh * 0.5, trim_z),
			Vector3(0.10, dh, trim_d), _mat_trim, false
		)
		cursor = op.y

	if outer_x1 > cursor + 0.01:
		var tail_w := outer_x1 - cursor
		_add_box(
			root, body, "OuterWall_North_%d" % seg_idx,
			Vector3(cursor + tail_w * 0.5, total_wall_h * 0.5, north_cz),
			Vector3(tail_w, total_wall_h, t), _mat_masonry, true
		)

	# 3. Exterior corner pilasters (eliminate any corner seam and add architectural mass)
	var pilaster_w := t * 0.55
	var corners := [
		Vector2(outer_x0, outer_z0),
		Vector2(outer_x1, outer_z0),
		Vector2(outer_x0, outer_z1),
		Vector2(outer_x1, outer_z1),
	]
	for ci in corners.size():
		var c: Vector2 = corners[ci]
		_add_box(
			root, body, "CornerPilaster_%d" % ci,
			Vector3(c.x, total_wall_h * 0.5, c.y),
			Vector3(pilaster_w, total_wall_h + 0.08, pilaster_w), _mat_trim, false
		)

	# 4. Mid-height stone belt course for stairwell shaft towers
	if stairwell_shaft_mode and shaft_extra_height > 0.5:
		var band_h := 0.18
		var band_out := 0.08
		_add_box(
			root, body, "ShaftBeltCourse_N",
			Vector3(cx, wall_height, outer_z0 - band_out * 0.5),
			Vector3(outer_w + band_out * 2.0, band_h, band_out + 0.06), _mat_trim, false
		)
		_add_box(
			root, body, "ShaftBeltCourse_S",
			Vector3(cx, wall_height, outer_z1 + band_out * 0.5),
			Vector3(outer_w + band_out * 2.0, band_h, band_out + 0.06), _mat_trim, false
		)
		_add_box(
			root, body, "ShaftBeltCourse_W",
			Vector3(outer_x0 - band_out * 0.5, wall_height, cz),
			Vector3(band_out + 0.06, band_h, outer_d + band_out * 2.0), _mat_trim, false
		)
		_add_box(
			root, body, "ShaftBeltCourse_E",
			Vector3(outer_x1 + band_out * 0.5, wall_height, cz),
			Vector3(band_out + 0.06, band_h, outer_d + band_out * 2.0), _mat_trim, false
		)

	# 5. Thick solid roof cap + interior ceiling soffit + perimeter cornice parapet
	var ceiling_slab_h := 0.08
	_add_box(
		root, body, "InteriorCeilingSlab",
		Vector3(cx, total_wall_h + ceiling_slab_h * 0.5, cz),
		Vector3(w + 0.16, ceiling_slab_h, d + 0.16), _mat_ceiling, true
	)
	var roof_overhang := 0.14
	var roof_main_h := maxf(0.16, roof_thickness - ceiling_slab_h)
	_add_box(
		root, body, "RoofCapSlab",
		Vector3(cx, total_wall_h + ceiling_slab_h + roof_main_h * 0.5, cz),
		Vector3(outer_w + roof_overhang * 2.0, roof_main_h, outer_d + roof_overhang * 2.0),
		_mat_roof, true
	)
	# Perimeter parapet coping rim on roof top
	var parapet_h := 0.18
	var parapet_w := 0.20
	var parapet_y := total_wall_h + ceiling_slab_h + roof_main_h + parapet_h * 0.5
	var pw_outer := outer_w + roof_overhang * 2.0
	var pd_outer := outer_d + roof_overhang * 2.0
	_add_box(root, body, "RoofParapet_N", Vector3(cx, parapet_y, outer_z0 - roof_overhang + parapet_w * 0.5), Vector3(pw_outer, parapet_h, parapet_w), _mat_trim, false)
	_add_box(root, body, "RoofParapet_S", Vector3(cx, parapet_y, outer_z1 + roof_overhang - parapet_w * 0.5), Vector3(pw_outer, parapet_h, parapet_w), _mat_trim, false)
	_add_box(root, body, "RoofParapet_W", Vector3(outer_x0 - roof_overhang + parapet_w * 0.5, parapet_y, cz), Vector3(parapet_w, parapet_h, pd_outer), _mat_trim, false)
	_add_box(root, body, "RoofParapet_E", Vector3(outer_x1 + roof_overhang - parapet_w * 0.5, parapet_y, cz), Vector3(parapet_w, parapet_h, pd_outer), _mat_trim, false)
