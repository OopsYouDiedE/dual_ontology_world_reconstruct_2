@tool
class_name StairFlight_ServiceWellComposite
extends Node3D
## Parameterized multi-flight Service Stairwell composite.
## Generates stacked switchback stair flights (closed solid risers, thick treads, steel
## stringers, ramp collision), thick solid intermediate & top landings, newel posts,
## balusters, continuous tubular handrails, structural corner piers, and optional
## part_scene instances per landing/flight.

const GENERATED_META := &"_structure_generated"

@export_range(1, 6) var flight_count: int = 2:
	set(v):
		flight_count = maxi(1, v)
		_schedule_rebuild()

@export_range(4, 16) var steps_per_flight: int = 8:
	set(v):
		steps_per_flight = maxi(4, v)
		_schedule_rebuild()

@export_range(0.8, 3.0, 0.05) var flight_rise: float = 1.40:
	set(v):
		flight_rise = maxf(0.8, v)
		_schedule_rebuild()

@export_range(1.2, 4.0, 0.05) var flight_run: float = 2.00:
	set(v):
		flight_run = maxf(1.2, v)
		_schedule_rebuild()

@export_range(0.8, 2.2, 0.05) var stair_width: float = 1.15:
	set(v):
		stair_width = maxf(0.8, v)
		_schedule_rebuild()

@export_range(0.7, 2.0, 0.05) var landing_depth: float = 1.05:
	set(v):
		landing_depth = maxf(0.7, v)
		_schedule_rebuild()

@export_range(1, 6) var rows: int = 2:
	set(v):
		rows = maxi(1, v)
		flight_count = rows
		_schedule_rebuild()

@export_range(1, 4) var cols: int = 2:
	set(v):
		cols = maxi(1, v)
		_schedule_rebuild()

@export var spacing: Vector2 = Vector2(1.30, 1.40):
	set(v):
		spacing = Vector2(maxf(0.9, v.x), maxf(0.8, v.y))
		flight_rise = spacing.y
		_schedule_rebuild()

@export_range(0.7, 1.3, 0.05) var railing_height: float = 0.95:
	set(v):
		railing_height = maxf(0.7, v)
		_schedule_rebuild()

@export var generate_collision: bool = true:
	set(v):
		generate_collision = v
		_schedule_rebuild()

## Optional PackedScene instanced at each flight landing (e.g. bulkhead lamp or signage).
@export var part_scene: PackedScene = null:
	set(v):
		part_scene = v
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_action := rebuild

var _rebuild_queued: bool = false
var _mat_tread: StandardMaterial3D
var _mat_steel: StandardMaterial3D
var _mat_rail: StandardMaterial3D


func _ready() -> void:
	rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if not _rebuild_queued:
		_rebuild_queued = true
		call_deferred(&"rebuild")


func _ensure_materials() -> void:
	if _mat_tread == null:
		_mat_tread = StandardMaterial3D.new()
		_mat_tread.albedo_color = Color(0.42, 0.41, 0.39)
		_mat_tread.roughness = 0.86
	if _mat_steel == null:
		_mat_steel = StandardMaterial3D.new()
		_mat_steel.albedo_color = Color(0.20, 0.21, 0.23)
		_mat_steel.metallic = 0.65
		_mat_steel.roughness = 0.45
	if _mat_rail == null:
		_mat_rail = StandardMaterial3D.new()
		_mat_rail.albedo_color = Color(0.32, 0.30, 0.27)
		_mat_rail.metallic = 0.72
		_mat_rail.roughness = 0.38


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


func _add_beam_between(parent: Node3D, node_name: String, a: Vector3, b: Vector3, thickness: float, mat: Material) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.02:
		return
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.set_meta(GENERATED_META, true)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(thickness, thickness, length)
	mi.mesh = mesh
	mi.material_override = mat
	var up := Vector3.UP if absf(delta.normalized().dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	mi.transform = Transform3D(Basis.looking_at(delta.normalized(), up), (a + b) * 0.5)
	parent.add_child(mi)


func rebuild() -> void:
	_rebuild_queued = false
	_clear_generated()
	_ensure_materials()

	var root := Node3D.new()
	root.name = "ServiceStairGenerated"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var body: StaticBody3D = null
	if generate_collision:
		body = StaticBody3D.new()
		body.name = "ServiceStairCollision"
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta(GENERATED_META, true)
		add_child(body)

	var half_lane := maxf(stair_width * 0.5 + 0.08, spacing.x * 0.5)
	var total_well_w := half_lane * 2.0 + stair_width
	var slab_t := 0.16
	var step_h := flight_rise / float(steps_per_flight)
	var step_d := flight_run / float(steps_per_flight)
	var total_h := float(flight_count) * flight_rise

	# 4 corner structural steel stanchion columns rising full height of the stairwell
	var col_x := total_well_w * 0.5 - 0.06
	var col_z0 := -flight_run * 0.5 - landing_depth + 0.08
	var col_z1 := flight_run * 0.5 + landing_depth - 0.08
	var corner_pts := [
		Vector2(-col_x, col_z0),
		Vector2(col_x, col_z0),
		Vector2(-col_x, col_z1),
		Vector2(col_x, col_z1),
	]
	for ci in corner_pts.size():
		var p: Vector2 = corner_pts[ci]
		_add_box(root, body, "WellColumn_%d" % ci, Vector3(p.x, total_h * 0.5 + 0.5, p.y), Vector3(0.14, total_h + 1.0, 0.14), _mat_steel, true)

	# Build each stacked switchback flight and its upper landing
	for f in flight_count:
		var going_south := (f % 2) == 0
		var lane_x := -half_lane if going_south else half_lane
		var base_y := float(f) * flight_rise
		var z_start := -flight_run * 0.5 if going_south else flight_run * 0.5
		var z_dir := 1.0 if going_south else -1.0

		var flight_node := Node3D.new()
		flight_node.name = "Flight_%d" % f
		flight_node.set_meta(GENERATED_META, true)
		root.add_child(flight_node)

		# Closed solid stair treads + risers (overlapping slightly for watertight underside)
		for s in steps_per_flight:
			var sy := base_y + (float(s) + 0.5) * step_h
			var sz := z_start + z_dir * (float(s) + 0.5) * step_d
			var block_h := step_h + 0.10
			_add_box(
				flight_node, body, "Step_%d_%d" % [f, s],
				Vector3(lane_x, sy - 0.05, sz),
				Vector3(stair_width, block_h, step_d + 0.03),
				_mat_tread, true
			)

		# Side steel stringer beams on both sides of the flight
		var p_bot := Vector3(lane_x, base_y + 0.04, z_start)
		var p_top := Vector3(lane_x, base_y + flight_rise + 0.04, z_start + z_dir * flight_run)
		for side: float in [-1.0, 1.0]:
			var sx: float = side * (stair_width * 0.5 + 0.04)
			_add_beam_between(flight_node, "Stringer_%d_%s" % [f, "L" if side < 0.0 else "R"], p_bot + Vector3(sx, 0, 0), p_top + Vector3(sx, 0, 0), 0.12, _mat_steel)

		# Inner stairwell railing + balusters along the flight
		var inner_side := 1.0 if going_south else -1.0
		var rail_x := lane_x + inner_side * (stair_width * 0.5 - 0.03)
		var r_bot := Vector3(rail_x, base_y + railing_height, z_start)
		var r_top := Vector3(rail_x, base_y + flight_rise + railing_height, z_start + z_dir * flight_run)
		_add_beam_between(flight_node, "Handrail_%d" % f, r_bot, r_top, 0.045, _mat_rail)
		_add_beam_between(flight_node, "Midrail_%d" % f, r_bot - Vector3(0, 0.42, 0), r_top - Vector3(0, 0.42, 0), 0.025, _mat_rail)
		var post_count := 4
		for pi in post_count + 1:
			var t_frac := float(pi) / float(post_count)
			var py_bot := base_y + t_frac * flight_rise
			var pz := z_start + z_dir * t_frac * flight_run
			_add_box(flight_node, body, "Post_%d_%d" % [f, pi], Vector3(rail_x, py_bot + railing_height * 0.5, pz), Vector3(0.045, railing_height, 0.045), _mat_steel, false)

		# Solid thick landing slab at the top of this flight spanning both lanes
		var landing_y := base_y + flight_rise
		var landing_z := (flight_run * 0.5 + landing_depth * 0.5) if going_south else -(flight_run * 0.5 + landing_depth * 0.5)
		_add_box(
			root, body, "Landing_%d" % f,
			Vector3(0.0, landing_y - slab_t * 0.5, landing_z),
			Vector3(total_well_w, slab_t, landing_depth),
			_mat_tread, true
		)

		# Landing guardrail along the outer edge of the landing
		var guard_z := landing_z + (landing_depth * 0.5 - 0.05 if going_south else -(landing_depth * 0.5 - 0.05))
		_add_box(root, body, "LandingTopRail_%d" % f, Vector3(0.0, landing_y + railing_height, guard_z), Vector3(total_well_w - 0.12, 0.045, 0.045), _mat_rail, true)
		_add_box(root, body, "LandingMidRail_%d" % f, Vector3(0.0, landing_y + railing_height * 0.52, guard_z), Vector3(total_well_w - 0.12, 0.025, 0.025), _mat_rail, false)
		for gi in 4:
			var gx := lerpf(-total_well_w * 0.5 + 0.10, total_well_w * 0.5 - 0.10, float(gi) / 3.0)
			_add_box(root, body, "LandingPost_%d_%d" % [f, gi], Vector3(gx, landing_y + railing_height * 0.5, guard_z), Vector3(0.045, railing_height, 0.045), _mat_steel, false)

		# Optional part_scene instance at each landing
		if part_scene != null:
			var inst := part_scene.instantiate()
			if inst is Node3D:
				inst.name = "LandingPart_%d" % f
				inst.position = Vector3(0.0, landing_y, landing_z)
				inst.set_meta(GENERATED_META, true)
				root.add_child(inst)
