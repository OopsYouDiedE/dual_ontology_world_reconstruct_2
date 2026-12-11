@tool
class_name ValveGalleryShell3D
extends "res://world/structure/StructurePiece3D.gd"
## Complete 360-degree architectural exterior shell for the Valve Gallery:
## foundation plinth, thick reinforced-concrete exterior cladding walls with buttress ribs,
## solid double-layer roof & parapet cap, and west doorway frame / end-wall seal.

@export_group("Array & Variation")
@export_range(1, 16) var count: int = 4:
	set(v):
		count = maxi(1, v)
		shape_changed()
@export_range(0.5, 6.0, 0.1) var spacing: float = 2.0:
	set(v):
		spacing = maxf(0.5, v)
		shape_changed()
@export var seed: int = 11:
	set(v):
		seed = v
		mesh_changed()
@export var part_scene: PackedScene:
	set(v):
		part_scene = v
		mesh_changed()

@export_group("Room Envelope")
@export var bounds_min: Vector3 = Vector3(12.0, 0.0, 14.0):
	set(v):
		bounds_min = v
		shape_changed()
@export var bounds_max: Vector3 = Vector3(20.0, 2.75, 19.0):
	set(v):
		bounds_max = v
		shape_changed()
@export_range(0.15, 1.5, 0.05) var shell_thickness: float = 0.35:
	set(v):
		shell_thickness = maxf(0.15, v)
		shape_changed()
@export_range(0.2, 2.0, 0.05) var plinth_depth: float = 0.55:
	set(v):
		plinth_depth = maxf(0.2, v)
		shape_changed()
@export_range(0.2, 2.0, 0.05) var roof_height: float = 0.55:
	set(v):
		roof_height = maxf(0.2, v)
		shape_changed()

@export_group("West Entry Opening")
@export var door_z_min: float = 17.0:
	set(v):
		door_z_min = v
		shape_changed()
@export var door_z_max: float = 18.0:
	set(v):
		door_z_max = v
		shape_changed()
@export var door_height: float = 2.2:
	set(v):
		door_height = v
		shape_changed()
@export var with_collision: bool = true:
	set(v):
		with_collision = v
		mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [count, spacing, bounds_min, bounds_max, shell_thickness, plinth_depth, roof_height, door_z_min, door_z_max, door_height]

func plan_outline() -> PackedVector2Array:
	var pad := shell_thickness + 0.15
	return PackedVector2Array([
		to_plan(Vector3(bounds_min.x - pad, 0.0, bounds_min.z - pad)),
		to_plan(Vector3(bounds_max.x + pad, 0.0, bounds_min.z - pad)),
		to_plan(Vector3(bounds_max.x + pad, 0.0, bounds_max.z + pad)),
		to_plan(Vector3(bounds_min.x - pad, 0.0, bounds_max.z + pad)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_concrete := _make_mat(Color(0.30, 0.33, 0.36, 1.0), 0.90, 0.05)
	var m_plinth := _make_mat(Color(0.20, 0.22, 0.25, 1.0), 0.92, 0.05)
	var m_roof := _make_mat(Color(0.18, 0.20, 0.24, 1.0), 0.80, 0.15)
	var m_frame := _make_mat(Color(0.22, 0.24, 0.26, 1.0), 0.55, 0.65)

	var sx := bounds_max.x - bounds_min.x
	var sy := bounds_max.y - bounds_min.y
	var sz := bounds_max.z - bounds_min.z
	var cx := 0.5 * (bounds_min.x + bounds_max.x)
	var cy := 0.5 * (bounds_min.y + bounds_max.y)
	var cz := 0.5 * (bounds_min.z + bounds_max.z)
	var t := shell_thickness

	# 1. Foundation plinth
	var plinth_group := _make_group("FoundationPlinth")
	_add_box(plinth_group, "PlinthBase", Vector3(cx, bounds_min.y - plinth_depth * 0.5, cz),
		Vector3(sx + t * 2.0 + 0.4, plinth_depth, sz + t * 2.0 + 0.4), m_plinth)

	# 2. Outer cladding walls (North, South, East solid; West split around entry doorway)
	var walls_group := _make_group("OuterCladdingWalls")
	_add_box(walls_group, "OuterWallNorth", Vector3(cx, cy, bounds_min.z - t * 0.5 - 0.07), Vector3(sx + t * 2.0 + 0.14, sy, t), m_concrete)
	_add_box(walls_group, "OuterWallSouth", Vector3(cx, cy, bounds_max.z + t * 0.5 + 0.07), Vector3(sx + t * 2.0 + 0.14, sy, t), m_concrete)
	_add_box(walls_group, "OuterWallEast", Vector3(bounds_max.x + t * 0.5 + 0.07, cy, cz), Vector3(t, sy, sz + t * 2.0 + 0.14), m_concrete)

	var west_x := bounds_min.x - t * 0.5 - 0.07
	var north_seg_len := maxf(0.1, door_z_min - bounds_min.z)
	var south_seg_len := maxf(0.1, bounds_max.z - door_z_max)
	var door_w := maxf(0.2, door_z_max - door_z_min)
	var door_cz := 0.5 * (door_z_min + door_z_max)
	var lintel_h := maxf(0.15, bounds_max.y - door_height)

	_add_box(walls_group, "OuterWallWestNorth", Vector3(west_x, cy, bounds_min.z + north_seg_len * 0.5), Vector3(t, sy, north_seg_len), m_concrete)
	_add_box(walls_group, "OuterWallWestSouth", Vector3(west_x, cy, door_z_max + south_seg_len * 0.5), Vector3(t, sy, south_seg_len), m_concrete)
	_add_box(walls_group, "OuterWallWestLintel", Vector3(west_x, door_height + lintel_h * 0.5, door_cz), Vector3(t, lintel_h, door_w), m_concrete)

	# External stiffening pilasters along North and South walls
	for i in count:
		var rx := bounds_min.x + 1.0 + float(i) * spacing
		if rx > bounds_max.x - 0.3:
			break
		_add_box(walls_group, "ButtressRibN_%d" % i, Vector3(rx, cy, bounds_min.z - t - 0.14), Vector3(0.28, sy, 0.22), m_plinth)
		_add_box(walls_group, "ButtressRibS_%d" % i, Vector3(rx, cy, bounds_max.z + t + 0.14), Vector3(0.28, sy, 0.22), m_plinth)

	# 3. Outer roof slab + parapet + ventilation monitor
	var roof_group := _make_group("OuterRoofShell")
	var slab_h := roof_height * 0.55
	_add_box(roof_group, "RoofCeilingSlab", Vector3(cx, bounds_max.y + slab_h * 0.5, cz),
		Vector3(sx + t * 2.0 + 0.3, slab_h, sz + t * 2.0 + 0.3), m_roof)
	var parapet_h := roof_height * 0.45
	var parapet_y := bounds_max.y + slab_h + parapet_h * 0.5
	_add_box(roof_group, "ParapetN", Vector3(cx, parapet_y, bounds_min.z - t * 0.5 - 0.05), Vector3(sx + t * 2.0 + 0.3, parapet_h, 0.24), m_plinth)
	_add_box(roof_group, "ParapetS", Vector3(cx, parapet_y, bounds_max.z + t * 0.5 + 0.05), Vector3(sx + t * 2.0 + 0.3, parapet_h, 0.24), m_plinth)
	_add_box(roof_group, "ParapetW", Vector3(bounds_min.x - t * 0.5 - 0.05, parapet_y, cz), Vector3(0.24, parapet_h, sz + t * 2.0 + 0.3), m_plinth)
	_add_box(roof_group, "ParapetE", Vector3(bounds_max.x + t * 0.5 + 0.05, parapet_y, cz), Vector3(0.24, parapet_h, sz + t * 2.0 + 0.3), m_plinth)
	_add_box(roof_group, "RoofVentMonitor", Vector3(cx, bounds_max.y + slab_h + 0.30, cz), Vector3(sx * 0.45, 0.60, sz * 0.32), m_frame)

	# 4. Doorway & end-wall perimeter frame seal
	var seal_group := _make_group("PortalEndWallSeals")
	var frame_x := bounds_min.x - t * 0.5 - 0.02
	var frame_depth := t + 0.22
	_add_box(seal_group, "DoorJambNorth", Vector3(frame_x, door_height * 0.5, door_z_min + 0.05), Vector3(frame_depth, door_height, 0.12), m_frame)
	_add_box(seal_group, "DoorJambSouth", Vector3(frame_x, door_height * 0.5, door_z_max - 0.05), Vector3(frame_depth, door_height, 0.12), m_frame)
	_add_box(seal_group, "DoorHeaderFrame", Vector3(frame_x, door_height + 0.07, door_cz), Vector3(frame_depth + 0.06, 0.14, door_w + 0.18), m_frame)
	_add_box(seal_group, "DoorThresholdPlate", Vector3(frame_x, 0.02, door_cz), Vector3(frame_depth, 0.04, door_w), m_frame)

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.set_meta(GENERATED_META, true)
	g.name = group_name
	add_child(g)
	return g

func _add_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat_res: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	if with_collision:
		var body := StaticBody3D.new()
		body.name = "ColBody"
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = sz
		col.shape = shape
		body.add_child(col)
		mi.add_child(body)
	return mi

func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m
