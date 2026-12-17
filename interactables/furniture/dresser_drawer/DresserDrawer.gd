@tool
class_name DresserDrawer
extends InteractablePropBase

const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const SpringMath := preload("res://framework/math/SecondOrderDynamics.gd")

signal drawer_state_changed(is_open: bool)
signal contents_changed(item_count: int, occupied_cells: int, total_cells: int)
signal cabinet_resized(cols: int, rows: int, cab_height: float)

const DRAWER_TITLE_KEY := "[ID:dresser_drawer_title]"
const DRAWER_VERB_KEY := "[ID:dresser_drawer_verb]"

@export_range(3, 10, 1) var grid_cols: int = 5:
	set(value):
		grid_cols = clampi(value, 3, 10)
		if not _suppress_rebuild and is_inside_tree():
			_rebuild_cabinet()

@export_range(2, 7, 1) var grid_rows: int = 4:
	set(value):
		grid_rows = clampi(value, 2, 7)
		if not _suppress_rebuild and is_inside_tree():
			_rebuild_cabinet()

@export_range(0.55, 1.25, 0.05) var cabinet_height: float = 0.78:
	set(value):
		cabinet_height = clampf(value, 0.55, 1.25)
		if not _suppress_rebuild and is_inside_tree():
			_rebuild_cabinet()

@export_range(0.10, 0.28, 0.02) var drawer_height: float = 0.15:
	set(value):
		drawer_height = clampf(value, 0.10, 0.28)
		if not _suppress_rebuild and is_inside_tree():
			_rebuild_cabinet()

@export_range(0.05, 0.20, 0.01) var cell_size: float = 0.10:
	set(value):
		cell_size = clampf(value, 0.05, 0.20)
		if not _suppress_rebuild and is_inside_tree():
			_rebuild_cabinet()

@export_range(55.0, 75.0, 1.0) var inspect_pitch_deg: float = 64.0
@export var open_ratio: float = 0.92
@export_range(0.1, 0.8, 0.01, "suffix:s") var slide_duration: float = 0.30
@export_range(0.55, 0.98, 0.01) var quick_interact_open_threshold: float = 0.72
@export var is_open: bool = false:
	set(value):
		is_open = value
		if Engine.is_editor_hint() and is_instance_valid(_drawer_slide):
			_drawer_slide.position.z = _open_distance if is_open else 0.0

var _visual_root: Node3D
var _drawer_slide: Node3D
var _interior_grid_root: Node3D
var _drag_preview_mesh: MeshInstance3D
var _drag_preview_mat: StandardMaterial3D
var _slide_tween: Tween
var _slide_gen: int = 0
var _slide_spring: SpringMath = SpringMath.new(4.2, 0.78, 0.35, 0.0)
var _slide_target_z: float = 0.0
var _slide_active: bool = false
var _slide_detent_latched: bool = false
var _slide_endstop_hit: bool = false
var _slide_audio_cadence: Dictionary = {"dist": 0.0}
var _occupancy: Array = []
var _placed_items: Array[Dictionary] = []
var _drawer_base_y: float = 0.54
var _open_distance: float = 0.40
var _suppress_rebuild: bool = false
var _next_item_id: int = 1
var _telemetry: Dictionary = {
	"open_progress": 0.0,
	"is_open": false,
	"is_sliding": false,
	"detent_zone": &"closed",
	"creak_intensity": 0.0,
	"item_count": 0,
	"fill_ratio": 0.0,
}


func _ready() -> void:
	var initial_open: bool = is_open
	prop_material = &"wood"
	if title_key.is_empty() or title_key == DEFAULT_TITLE_KEY:
		title_key = DRAWER_TITLE_KEY
	if verb_key.is_empty() or verb_key == DEFAULT_VERB_KEY:
		verb_key = DRAWER_VERB_KEY
	_init_occupancy()
	super._ready()
	set_physics_process(false)
	set_open(initial_open, true)


func _init_occupancy() -> void:
	_occupancy.clear()
	for _r in range(grid_rows):
		var row_arr: Array[int] = []
		row_arr.resize(grid_cols)
		row_arr.fill(0)
		_occupancy.append(row_arr)


func resize_cabinet(cols: int, rows: int, cab_h: float = -1.0, drw_h: float = -1.0) -> void:
	_suppress_rebuild = true
	grid_cols = clampi(cols, 3, 10)
	grid_rows = clampi(rows, 2, 7)
	if cab_h > 0.0:
		cabinet_height = clampf(cab_h, 0.55, 1.25)
	if drw_h > 0.0:
		drawer_height = clampf(drw_h, 0.10, 0.28)
	_suppress_rebuild = false
	_rebuild_cabinet()
	cabinet_resized.emit(grid_cols, grid_rows, cabinet_height)


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)
	_rebuild_cabinet()


func _rebuild_cabinet() -> void:
	if not is_instance_valid(_visual_root):
		return
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
		_slide_tween = null
	for child in _visual_root.get_children():
		_visual_root.remove_child(child)
		child.queue_free()
	_placed_items.clear()
	_next_item_id = 1
	_init_occupancy()

	var walnut_dark := Finish.wood(Finish.frame)
	var walnut_mid := Finish.wood(Finish.timber)
	var cedar_inner := Finish.wood(Finish.board)
	var grid_line_mat := _make_mat(Color(0.32, 0.24, 0.15), 0.0, 0.0, 0.80)
	var brass_mat := Finish.hardware()

	var inner_w: float = float(grid_cols) * cell_size
	var inner_d: float = float(grid_rows) * cell_size
	var wall_t: float = 0.018
	var drawer_outer_w: float = inner_w + wall_t * 2.0
	var drawer_outer_d: float = inner_d + wall_t * 2.0

	var cab_side_t: float = 0.036
	var cab_w: float = drawer_outer_w + cab_side_t * 2.0 + 0.014
	var cab_d: float = drawer_outer_d + 0.045
	var top_t: float = 0.042
	var cavity_h: float = drawer_height + 0.028
	var bay_floor_t: float = 0.024
	_drawer_base_y = maxf(0.26, cabinet_height - top_t - cavity_h)
	_open_distance = inner_d * open_ratio

	# Open-frame wooden cabinet carcass: single upper drawer bay + visibly empty lower shelf structure
	var cab := Node3D.new()
	cab.name = "CabinetCarcass"
	_visual_root.add_child(cab)

	# 4 full-height corner legs terminating cleanly under DrawerBayFloor (zero Z-fighting)
	var leg_t: float = 0.044
	var leg_h: float = maxf(0.14, _drawer_base_y - bay_floor_t)
	var lx: float = cab_w * 0.5 - leg_t * 0.5 - 0.012
	var lz: float = cab_d * 0.5 - leg_t * 0.5 - 0.012
	_add_box(cab, "LegFL", Vector3(leg_t, leg_h, leg_t), Vector3(-lx, leg_h * 0.5, lz), walnut_dark, true)
	_add_box(cab, "LegFR", Vector3(leg_t, leg_h, leg_t), Vector3(lx, leg_h * 0.5, lz), walnut_dark, true)
	_add_box(cab, "LegBL", Vector3(leg_t, leg_h, leg_t), Vector3(-lx, leg_h * 0.5, -lz), walnut_dark, true)
	_add_box(cab, "LegBR", Vector3(leg_t, leg_h, leg_t), Vector3(lx, leg_h * 0.5, -lz), walnut_dark, true)

	# Open lower shelf inset cleanly between the 4 legs (clearly empty open cavity above it)
	var shelf_t: float = 0.020
	var shelf_y: float = minf(0.095, leg_h * 0.28)
	var shelf_w: float = maxf(0.12, (lx - leg_t * 0.5) * 2.0 - 0.004)
	var shelf_d: float = maxf(0.12, (lz - leg_t * 0.5) * 2.0 - 0.004)
	_add_box(cab, "OpenLowerShelf", Vector3(shelf_w, shelf_t, shelf_d), Vector3(0.0, shelf_y, 0.0), walnut_mid, true)

	# Slim structural stretchers along left, right, and back at shelf level (no front apron, no faux drawers)
	var rail_h: float = 0.026
	var side_rail_d: float = maxf(0.10, (lz - leg_t * 0.5) * 2.0 - 0.004)
	_add_box(cab, "LowerRailLeft", Vector3(0.020, rail_h, side_rail_d), Vector3(-lx, shelf_y, 0.0), walnut_dark)
	_add_box(cab, "LowerRailRight", Vector3(0.020, rail_h, side_rail_d), Vector3(lx, shelf_y, 0.0), walnut_dark)
	_add_box(cab, "LowerRailBack", Vector3(shelf_w, rail_h, 0.020), Vector3(0.0, shelf_y, -lz), walnut_dark)

	# Solid shelf floor directly underneath the single active drawer bay
	_add_box(cab, "DrawerBayFloor", Vector3(cab_w, bay_floor_t, cab_d), Vector3(0.0, _drawer_base_y - bay_floor_t * 0.5, 0.0), walnut_mid, true)

	# Upper cavity walls (left, right, back, molded top)
	var cavity_mid_y: float = _drawer_base_y + cavity_h * 0.5
	_add_box(cab, "SideLeft", Vector3(cab_side_t, cavity_h, cab_d), Vector3(-cab_w * 0.5 + cab_side_t * 0.5, cavity_mid_y, 0.0), walnut_dark, true)
	_add_box(cab, "SideRight", Vector3(cab_side_t, cavity_h, cab_d), Vector3(cab_w * 0.5 - cab_side_t * 0.5, cavity_mid_y, 0.0), walnut_dark, true)
	_add_box(cab, "BackPanel", Vector3(cab_w - cab_side_t * 2.0, cavity_h, 0.026), Vector3(0.0, cavity_mid_y, -cab_d * 0.5 + 0.013), walnut_dark, true)
	_add_box(cab, "TopSurface", Vector3(cab_w + 0.04, top_t, cab_d + 0.04), Vector3(0.0, _drawer_base_y + cavity_h + top_t * 0.5, 0.0), walnut_dark, true)

	# Single hollow 5-sided slide-out drawer
	_drawer_slide = Node3D.new()
	_drawer_slide.name = "DrawerSlide"
	_drawer_slide.position = Vector3(0.0, _drawer_base_y + 0.008, _open_distance if is_open else 0.0)
	_visual_root.add_child(_drawer_slide)

	var floor_t: float = 0.014
	var side_h: float = drawer_height - floor_t
	var side_mid_y: float = floor_t + side_h * 0.5

	_add_box(_drawer_slide, "DrawerBottom", Vector3(drawer_outer_w, floor_t, inner_d + wall_t), Vector3(0.0, floor_t * 0.5, -wall_t * 0.5), cedar_inner, true)
	_add_box(_drawer_slide, "DrawerLeftWall", Vector3(wall_t, side_h, inner_d + wall_t), Vector3(-inner_w * 0.5 - wall_t * 0.5, side_mid_y, -wall_t * 0.5), cedar_inner, true)
	_add_box(_drawer_slide, "DrawerRightWall", Vector3(wall_t, side_h, inner_d + wall_t), Vector3(inner_w * 0.5 + wall_t * 0.5, side_mid_y, -wall_t * 0.5), cedar_inner, true)
	_add_box(_drawer_slide, "DrawerBackWall", Vector3(inner_w, side_h, wall_t), Vector3(0.0, side_mid_y, -inner_d * 0.5 - wall_t * 0.5), cedar_inner, true)

	var front_z: float = inner_d * 0.5 + wall_t * 0.5
	_add_box(_drawer_slide, "DrawerFrontFace", Vector3(drawer_outer_w + 0.012, drawer_height + 0.012, wall_t + 0.008), Vector3(0.0, drawer_height * 0.5, front_z + 0.004), walnut_dark, true)
	var pull_z: float = front_z + wall_t * 0.5 + 0.012
	_add_box(_drawer_slide, "BrassPlate", Vector3(0.11, 0.038, 0.006), Vector3(0.0, drawer_height * 0.5, pull_z), brass_mat)
	_add_box(_drawer_slide, "BrassHandleBar", Vector3(0.082, 0.010, 0.010), Vector3(0.0, drawer_height * 0.5 - 0.006, pull_z + 0.022), brass_mat)
	_add_box(_drawer_slide, "BrassPostL", Vector3(0.010, 0.010, 0.017), Vector3(-0.036, drawer_height * 0.5 - 0.006, pull_z + 0.0085), brass_mat)
	_add_box(_drawer_slide, "BrassPostR", Vector3(0.010, 0.010, 0.017), Vector3(0.036, drawer_height * 0.5 - 0.006, pull_z + 0.0085), brass_mat)

	# Interior placement grid (children move physically with the drawer)
	_interior_grid_root = Node3D.new()
	_interior_grid_root.name = "InteriorGridRoot"
	_interior_grid_root.position = Vector3(0.0, floor_t + 0.001, 0.0)
	_drawer_slide.add_child(_interior_grid_root)

	for c in range(grid_cols + 1):
		var gx: float = -inner_w * 0.5 + float(c) * cell_size
		_add_box(_interior_grid_root, "GridV_%d" % c, Vector3(0.0025, 0.0015, inner_d), Vector3(gx, 0.0008, 0.0), grid_line_mat)
	for r in range(grid_rows + 1):
		var gz: float = -inner_d * 0.5 + float(r) * cell_size
		_add_box(_interior_grid_root, "GridH_%d" % r, Vector3(inner_w, 0.0015, 0.0025), Vector3(0.0, 0.0010, gz), grid_line_mat)

	# 3D placement preview highlight mesh for Hold & Drag targeting
	_drag_preview_mat = StandardMaterial3D.new()
	_drag_preview_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drag_preview_mat.albedo_color = Color(0.24, 0.88, 0.48, 0.48)
	_drag_preview_mat.emission_enabled = true
	_drag_preview_mat.emission = Color(0.24, 0.88, 0.48, 1.0)
	_drag_preview_mat.emission_energy_multiplier = 0.65
	_drag_preview_mat.roughness = 0.4

	_drag_preview_mesh = MeshInstance3D.new()
	_drag_preview_mesh.name = "DragPreviewHighlight"
	_drag_preview_mesh.mesh = BoxMesh.new()
	_drag_preview_mesh.material_override = _drag_preview_mat
	_drag_preview_mesh.visible = false
	_drag_preview_mesh.set_meta(&"whitebox_preserve", true)
	_interior_grid_root.add_child(_drag_preview_mesh)

	_emit_contents_changed()


func get_inspect_pitch_deg() -> float:
	return inspect_pitch_deg


func get_framing_bounds_local(include_open_drawer: bool = true) -> AABB:
	var inner_w: float = float(grid_cols) * cell_size
	var inner_d: float = float(grid_rows) * cell_size
	var wall_t: float = 0.018
	var drawer_outer_w: float = inner_w + wall_t * 2.0
	var drawer_outer_d: float = inner_d + wall_t * 2.0
	var cab_side_t: float = 0.036
	var cab_w: float = drawer_outer_w + cab_side_t * 2.0 + 0.014
	var cab_d: float = drawer_outer_d + 0.045
	var top_t: float = 0.042
	var cavity_h: float = drawer_height + 0.028
	var top_y: float = _drawer_base_y + cavity_h + top_t

	var half_x: float = cab_w * 0.5 + 0.02
	var z_min: float = -(cab_d * 0.5 + 0.02)
	var drawer_front_z: float = (_open_distance if include_open_drawer else 0.0) + inner_d * 0.5 + wall_t + 0.04
	var z_max: float = maxf(cab_d * 0.5 + 0.025, drawer_front_z)
	return AABB(Vector3(-half_x, 0.0, z_min), Vector3(half_x * 2.0, top_y, z_max - z_min))


func get_framing_corners_world(include_open_drawer: bool = true) -> PackedVector3Array:
	var bounds: AABB = get_framing_bounds_local(include_open_drawer)
	var corners := PackedVector3Array()
	corners.resize(8)
	for i in range(8):
		corners[i] = to_global(bounds.get_endpoint(i))
	return corners


func get_drawer_interior_corners_world(assume_open: bool = true) -> PackedVector3Array:
	var inner_w: float = float(grid_cols) * cell_size
	var inner_d: float = float(grid_rows) * cell_size
	var floor_y: float = _drawer_base_y + 0.008 + 0.015
	var slide_z: float = _open_distance if assume_open else (_drawer_slide.position.z if is_instance_valid(_drawer_slide) else 0.0)
	var corners := PackedVector3Array([
		to_global(Vector3(-inner_w * 0.5, floor_y, slide_z - inner_d * 0.5)),
		to_global(Vector3(inner_w * 0.5, floor_y, slide_z - inner_d * 0.5)),
		to_global(Vector3(inner_w * 0.5, floor_y, slide_z + inner_d * 0.5)),
		to_global(Vector3(-inner_w * 0.5, floor_y, slide_z + inner_d * 0.5)),
	])
	return corners


func get_inspect_camera_transform(
	reserve_right_fraction: float = 0.0,
	fov_deg: float = 50.0,
	aspect: float = 16.0 / 9.0
) -> Transform3D:
	var reserve_r: float = clampf(reserve_right_fraction, 0.0, 0.62)
	var safe_fov: float = clampf(fov_deg, 25.0, 90.0)
	var safe_aspect: float = maxf(aspect, 0.5)
	var bounds: AABB = get_framing_bounds_local(true)

	# High top-down pitch (default 64 deg) so every back-row drawer cell is crisp and unoccluded.
	var pitch_rad: float = deg_to_rad(inspect_pitch_deg)
	var cam_right := Vector3(1.0, 0.0, 0.0)
	var cam_up := Vector3(0.0, cos(pitch_rad), -sin(pitch_rad))
	var cam_back := Vector3(0.0, sin(pitch_rad), cos(pitch_rad))

	var u_min: float = 0.05 if reserve_r > 0.001 else 0.10
	var u_max: float = (1.0 - reserve_r - 0.04) if reserve_r > 0.001 else 0.90
	u_max = maxf(u_min + 0.22, u_max)
	# Reserve top vertical band (v_min = 0.17) so top-left HUD never overlaps while maximizing drawer size.
	var v_min: float = 0.17 if reserve_r > 0.001 else 0.15
	var v_max: float = 0.94

	var ndc_x_min: float = 2.0 * u_min - 1.0
	var ndc_x_max: float = 2.0 * u_max - 1.0
	var ndc_x_center: float = 0.5 * (ndc_x_min + ndc_x_max)
	var ndc_x_half: float = 0.5 * (ndc_x_max - ndc_x_min)

	var ndc_y_max: float = 1.0 - 2.0 * v_min
	var ndc_y_min: float = 1.0 - 2.0 * v_max
	var ndc_y_center: float = 0.5 * (ndc_y_min + ndc_y_max)
	var ndc_y_half: float = 0.5 * (ndc_y_max - ndc_y_min)

	var tan_half_v: float = tan(deg_to_rad(safe_fov) * 0.5)
	var tan_half_h: float = tan_half_v * safe_aspect

	var center_local: Vector3 = bounds.get_center()
	var c_rx: float = center_local.dot(cam_right)
	var c_ry: float = center_local.dot(cam_up)
	var c_rz: float = center_local.dot(cam_back)

	var required_dist: float = 0.85
	for i in range(8):
		var pt: Vector3 = bounds.get_endpoint(i)
		var dx: float = pt.dot(cam_right) - c_rx
		var dy: float = pt.dot(cam_up) - c_ry
		var dz: float = pt.dot(cam_back) - c_rz

		var d_x_pos: float = (dx + ndc_x_max * dz * tan_half_h) / maxf(ndc_x_half * tan_half_h, 1e-4)
		var d_x_neg: float = (-dx - ndc_x_min * dz * tan_half_h) / maxf(ndc_x_half * tan_half_h, 1e-4)
		var d_y_pos: float = (dy + ndc_y_max * dz * tan_half_v) / maxf(ndc_y_half * tan_half_v, 1e-4)
		var d_y_neg: float = (-dy - ndc_y_min * dz * tan_half_v) / maxf(ndc_y_half * tan_half_v, 1e-4)
		required_dist = maxf(required_dist, maxf(maxf(d_x_pos, d_x_neg), maxf(d_y_pos, d_y_neg)))
		required_dist = maxf(required_dist, dz + 0.35)

	var shift_x: float = -ndc_x_center * required_dist * tan_half_h
	var shift_y: float = -ndc_y_center * required_dist * tan_half_v
	var cam_local: Vector3 = center_local + cam_right * shift_x + cam_up * shift_y + cam_back * required_dist
	var local_xf := Transform3D(Basis(cam_right, cam_up, cam_back), cam_local)
	var world_xf: Transform3D = global_transform * local_xf
	world_xf.basis = world_xf.basis.orthonormalized()
	return world_xf


func get_stand_position() -> Vector3:
	var inner_d: float = float(grid_rows) * cell_size
	return to_global(Vector3(0.0, 0.02, _open_distance + inner_d * 0.55 + 0.58))


func get_stand_yaw() -> float:
	return global_rotation.y


func apply_visual_state(state: String) -> void:
	if not is_node_ready():
		return
	if state == "open" or state == "active":
		set_open(true, false)
	elif state == "closed" or state == "idle":
		set_open(false, false)


func toggle_drawer() -> void:
	set_open(not is_open, false)


func set_open(open: bool, instant: bool = false) -> void:
	var prev_open: bool = is_open
	is_open = open
	if not is_instance_valid(_drawer_slide):
		if prev_open != is_open or instant:
			drawer_state_changed.emit(is_open)
		return
	var target_z: float = _open_distance if is_open else 0.0
	_slide_gen += 1
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
		_slide_tween = null
	_slide_target_z = target_z
	var current_z: float = _drawer_slide.position.z
	var remain_ratio: float = clampf(absf(target_z - current_z) / maxf(_open_distance, 1e-4), 0.0, 1.0)
	if instant or remain_ratio < 0.005 or Engine.is_editor_hint() or not is_inside_tree():
		_drawer_slide.position.z = target_z
		_slide_spring.reset(target_z, 0.0)
		_slide_active = false
		_slide_detent_latched = not is_open
		_slide_endstop_hit = is_open
		set_physics_process(false)
	else:
		var speed_scale: float = clampf(0.30 / maxf(slide_duration, 0.10), 0.55, 1.65)
		var fill_weight: float = clampf(float(get_occupied_cell_count()) / float(maxi(1, grid_cols * grid_rows)), 0.0, 1.0)
		var weight_factor: float = lerpf(1.0, 0.84, fill_weight)
		if is_open:
			_slide_spring.configure(4.1 * speed_scale * weight_factor, 0.72, 0.35)
			_slide_spring.reset(current_z, maxf(_slide_spring.yd, 0.25))
			_slide_endstop_hit = false
			_slide_detent_latched = false
			emit_feel_latch(&"wood_creak", 0.26, global_transform.basis.z, {"mass_kg": 6.0 + fill_weight * 8.0})
		else:
			_slide_spring.configure(4.5 * speed_scale * weight_factor, 0.86, 0.20)
			_slide_spring.reset(current_z, minf(_slide_spring.yd, -0.22))
			_slide_detent_latched = false
			_slide_endstop_hit = false
			emit_feel_latch(&"wood_creak", 0.22, -global_transform.basis.z, {"mass_kg": 6.0 + fill_weight * 8.0})
		_slide_audio_cadence["dist"] = 0.0
		_slide_active = true
		set_physics_process(true)
	if not is_open and is_instance_valid(_drag_preview_mesh):
		_drag_preview_mesh.visible = false
	if prev_open != is_open or instant:
		drawer_state_changed.emit(is_open)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not _slide_active or not is_instance_valid(_drawer_slide):
		set_physics_process(false)
		return
	var dt := minf(maxf(delta, 0.0), 0.05)
	var target_z := _slide_target_z
	var prev_z := _drawer_slide.position.z
	# Magnetic close detent pulls the drawer firmly shut inside the final 14% travel
	if not is_open and prev_z <= _open_distance * 0.14:
		_slide_spring.configure(7.2, 0.92, 0.15)
	var next_z := _slide_spring.step(dt, target_z)
	# Soft end-stop rebound at full open (+6mm yield) and flush closed stop (0.0)
	var max_overtravel := _open_distance + 0.006
	if next_z > max_overtravel:
		next_z = max_overtravel
		_slide_spring.y = max_overtravel
		_slide_spring.yd = -absf(_slide_spring.yd) * 0.28
	elif next_z < 0.0:
		next_z = 0.0
		_slide_spring.y = 0.0
		_slide_spring.yd = 0.0
	_drawer_slide.position.z = next_z
	var speed := absf((next_z - prev_z) / maxf(dt, 1e-4))
	FeelFeedback.roll_or_slide_tick(self, _drawer_slide.global_position, speed, physical_profile as ObjectProfile, _slide_audio_cadence, dt, {"cue": &"wood_creak", "step_distance": 0.14, "min_speed": 0.12, "silent_ecology": true})
	if is_open and not _slide_endstop_hit and next_z >= _open_distance * 0.985:
		_slide_endstop_hit = true
		emit_feel_latch(&"impact_wood", 0.24, global_transform.basis.z, {"mass_kg": 5.5})
	elif not is_open and not _slide_detent_latched and next_z <= 0.004:
		_slide_detent_latched = true
		emit_feel_latch(&"impact_wood", 0.34, -global_transform.basis.z, {"mass_kg": 7.5})
	if _slide_spring.is_settled(target_z, 0.0008, 0.004):
		_drawer_slide.position.z = target_z
		_slide_spring.reset(target_z, 0.0)
		_slide_active = false
		set_physics_process(false)


func _prune_stale_items() -> void:
	var changed := false
	for i in range(_placed_items.size() - 1, -1, -1):
		var entry: Dictionary = _placed_items[i]
		var node: Variant = entry.get("node", null)
		if is_instance_valid(node) and not (node as Node).is_queued_for_deletion():
			continue
		var item_id: int = int(entry.get("id", -1))
		var col: int = int(entry.get("col", 0))
		var row: int = int(entry.get("row", 0))
		var fp: Vector2i = entry.get("footprint", Vector2i.ONE)
		for r in range(maxi(0, row), mini(grid_rows, row + fp.y)):
			for c in range(maxi(0, col), mini(grid_cols, col + fp.x)):
				if int(_occupancy[r][c]) == item_id:
					_occupancy[r][c] = 0
		_placed_items.remove_at(i)
		changed = true
	if changed:
		_emit_contents_changed()


func get_open_progress() -> float:
	if not is_instance_valid(_drawer_slide):
		return 1.0 if is_open else 0.0
	if _open_distance <= 1e-4:
		return 1.0 if is_open else 0.0
	return clampf(_drawer_slide.position.z / _open_distance, 0.0, 1.0)


func is_fully_open() -> bool:
	return is_open and get_open_progress() >= quick_interact_open_threshold


func is_sliding() -> bool:
	return _slide_active or (_slide_tween != null and _slide_tween.is_valid() and _slide_tween.is_running())


func get_interaction_telemetry() -> Dictionary:
	_prune_stale_items()
	var prog: float = get_open_progress()
	var sliding: bool = is_sliding()
	var total_cells: int = maxi(1, grid_cols * grid_rows)
	var fill: float = clampf(float(get_occupied_cell_count()) / float(total_cells), 0.0, 1.0)
	var detent: StringName = &"partial"
	if prog <= 0.04:
		detent = &"closed"
	elif prog >= 0.96:
		detent = &"end_stop_open"
	elif sliding:
		detent = &"sliding"
	_telemetry["open_progress"] = prog
	_telemetry["is_open"] = is_open
	_telemetry["is_sliding"] = sliding
	_telemetry["detent_zone"] = detent
	_telemetry["creak_intensity"] = clampf(0.25 + 0.55 * fill, 0.0, 1.0) if sliding else 0.0
	_telemetry["item_count"] = _placed_items.size()
	_telemetry["fill_ratio"] = fill
	return _telemetry


func can_quick_store_item(item_data: Dictionary = {}, footprint: Vector2i = Vector2i.ZERO) -> bool:
	_prune_stale_items()
	if not is_fully_open() or not is_instance_valid(_interior_grid_root):
		return false
	if not item_data.is_empty():
		if _ItemData.is_two_handed(item_data):
			return false
		var fit := find_first_fit_item(item_data)
		return bool(fit.get("ok", false))
	if footprint.x > 0 and footprint.y > 0:
		if find_first_fit(footprint).x >= 0:
			return true
		if footprint.x != footprint.y:
			return find_first_fit(Vector2i(footprint.y, footprint.x)).x >= 0
		return false
	return find_first_fit(Vector2i.ONE).x >= 0


func can_quick_pickup_item() -> bool:
	_prune_stale_items()
	return is_fully_open() and not _placed_items.is_empty()


func quick_store_object(
	obj: Node3D,
	item_data: Dictionary = {},
	footprint: Vector2i = Vector2i.ZERO,
	item_height: float = 0.075
) -> Dictionary:
	_prune_stale_items()
	if not is_instance_valid(obj) or obj.is_queued_for_deletion():
		return {"ok": false, "reason": "invalid_object"}
	if not is_fully_open() or not is_instance_valid(_interior_grid_root):
		return {"ok": false, "reason": "drawer_not_open"}
	if obj.has_method("is_throwable") and bool(obj.call("is_throwable")):
		var prop_dim: float = 0.40
		if obj.has_method("get_crate_dimension"):
			prop_dim = float(obj.call("get_crate_dimension"))
		elif obj.has_method("get_diameter"):
			prop_dim = float(obj.call("get_diameter"))
		var max_inner_span: float = float(mini(grid_cols, grid_rows)) * cell_size
		if prop_dim > drawer_height - 0.01 or prop_dim > max_inner_span:
			return {"ok": false, "reason": "item_too_large_for_drawer"}

	var target_col: int = -1
	var target_row: int = -1
	var eff_fp: Vector2i = Vector2i.ONE
	var rotated: bool = false
	var label: String = ""

	if not item_data.is_empty():
		if _ItemData.is_two_handed(item_data):
			return {"ok": false, "reason": "two_handed_not_allowed"}
		var fit := find_first_fit_item(item_data)
		if not bool(fit.get("ok", false)):
			return {"ok": false, "reason": "drawer_full"}
		target_col = int(fit["col"])
		target_row = int(fit["row"])
		eff_fp = fit["footprint"] as Vector2i
		rotated = bool(fit["rotated"])
		label = _ItemData.get_display_name(item_data)
	else:
		var base_fp := footprint if (footprint.x > 0 and footprint.y > 0) else Vector2i.ONE
		var cell := find_first_fit(base_fp)
		if cell.x >= 0:
			target_col = cell.x
			target_row = cell.y
			eff_fp = base_fp
		elif base_fp.x != base_fp.y:
			var rot_fp := Vector2i(base_fp.y, base_fp.x)
			var rot_cell := find_first_fit(rot_fp)
			if rot_cell.x < 0:
				return {"ok": false, "reason": "drawer_full"}
			target_col = rot_cell.x
			target_row = rot_cell.y
			eff_fp = rot_fp
			rotated = true
		else:
			return {"ok": false, "reason": "drawer_full"}
		label = obj.name

	if obj is RigidBody3D:
		var rb := obj as RigidBody3D
		rb.freeze = true
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		rb.collision_layer = 0
		rb.collision_mask = 0

	var item_id: int = place_item_with_id(obj, target_col, target_row, eff_fp, label, item_data, rotated, item_height)
	if item_id <= 0 or not is_instance_valid(obj):
		return {"ok": false, "reason": "place_failed"}
	obj.rotation = Vector3(0.0, -PI * 0.5 if rotated else 0.0, 0.0)
	if obj.has_method("set_drawer_stored_state"):
		obj.call("set_drawer_stored_state", true)
	return {
		"ok": true,
		"item_id": item_id,
		"col": target_col,
		"row": target_row,
		"footprint": eff_fp,
		"rotated": rotated,
		"transform": get_tray_placement_transform(target_col, target_row, eff_fp),
	}


func get_tray_placement_transform(
	col: int = -1,
	row: int = -1,
	footprint: Vector2i = Vector2i.ONE,
	y_offset: float = 0.002
) -> Transform3D:
	var safe_fp := Vector2i(maxi(1, footprint.x), maxi(1, footprint.y))
	if not is_instance_valid(_interior_grid_root):
		var fallback_z: float = _open_distance if is_open else 0.0
		var fallback_local := Transform3D(Basis.IDENTITY, Vector3(0.0, _drawer_base_y + 0.025 + y_offset, fallback_z))
		var fallback_xf: Transform3D = global_transform * fallback_local
		fallback_xf.basis = fallback_xf.basis.orthonormalized()
		return fallback_xf
	var target_col: int = col
	var target_row: int = row
	if target_col < 0 or target_row < 0:
		var best_cell := find_first_fit(safe_fp)
		if best_cell.x >= 0:
			target_col = best_cell.x
			target_row = best_cell.y
		else:
			target_col = maxi(0, (grid_cols - safe_fp.x) / 2)
			target_row = maxi(0, (grid_rows - safe_fp.y) / 2)
	target_col = clampi(target_col, 0, maxi(0, grid_cols - safe_fp.x))
	target_row = clampi(target_row, 0, maxi(0, grid_rows - safe_fp.y))
	var local_pos: Vector3 = _footprint_center_local(target_col, target_row, safe_fp)
	local_pos.y = y_offset
	var world_xf: Transform3D = _interior_grid_root.global_transform * Transform3D(Basis.IDENTITY, local_pos)
	world_xf.basis = world_xf.basis.orthonormalized()
	return world_xf


func get_nearest_placed_item(world_pos: Vector3, max_dist: float = 0.65) -> Dictionary:
	_prune_stale_items()
	if not is_fully_open() or not is_instance_valid(_interior_grid_root):
		return {}
	var best_entry: Dictionary = {}
	var best_dist_sq: float = INF if max_dist <= 0.0 else (max_dist * max_dist)
	for entry in _placed_items:
		var item_id: int = int(entry.get("id", -1))
		if item_id <= 0:
			continue
		var center_world: Vector3 = get_item_world_center(item_id)
		var d_sq: float = world_pos.distance_squared_to(center_world)
		if d_sq <= best_dist_sq:
			best_dist_sq = d_sq
			best_entry = entry
	return best_entry


func can_place_at(col: int, row: int, footprint: Vector2i, ignore_item_id: int = -1) -> bool:
	if footprint.x <= 0 or footprint.y <= 0:
		return false
	if col < 0 or row < 0 or col + footprint.x > grid_cols or row + footprint.y > grid_rows:
		return false
	for r in range(row, row + footprint.y):
		for c in range(col, col + footprint.x):
			var occ_id: int = int(_occupancy[r][c])
			if occ_id != 0 and occ_id != ignore_item_id:
				return false
	return true


func find_first_fit(footprint: Vector2i, ignore_item_id: int = -1) -> Vector2i:
	if footprint.x <= 0 or footprint.y <= 0 or footprint.x > grid_cols or footprint.y > grid_rows:
		return Vector2i(-1, -1)
	for r in range(grid_rows - footprint.y + 1):
		for c in range(grid_cols - footprint.x + 1):
			if can_place_at(c, r, footprint, ignore_item_id):
				return Vector2i(c, r)
	return Vector2i(-1, -1)


func find_first_fit_item(item_data: Dictionary, ignore_item_id: int = -1) -> Dictionary:
	var base_sz: Vector2i = _ItemData.get_grid_size(item_data)
	var allow_rot: bool = _ItemData.can_rotate_item(item_data) and base_sz.x != base_sz.y
	var cell := find_first_fit(base_sz, ignore_item_id)
	if cell.x >= 0:
		return {"ok": true, "col": cell.x, "row": cell.y, "rotated": false, "footprint": base_sz}
	if allow_rot:
		var rot_sz := Vector2i(base_sz.y, base_sz.x)
		var rot_cell := find_first_fit(rot_sz, ignore_item_id)
		if rot_cell.x >= 0:
			return {"ok": true, "col": rot_cell.x, "row": rot_cell.y, "rotated": true, "footprint": rot_sz}
	return {"ok": false}


func place_item(
	item: Node3D,
	col: int,
	row: int,
	footprint: Vector2i,
	label: String = "",
	item_data: Dictionary = {},
	rotated: bool = false,
	item_height: float = 0.085
) -> bool:
	return place_item_with_id(item, col, row, footprint, label, item_data, rotated, item_height) > 0


func place_item_with_id(
	item: Node3D,
	col: int,
	row: int,
	footprint: Vector2i,
	label: String = "",
	item_data: Dictionary = {},
	rotated: bool = false,
	item_height: float = 0.085
) -> int:
	if not is_instance_valid(item) or not is_instance_valid(_interior_grid_root) or not can_place_at(col, row, footprint):
		return -1
	var item_id: int = _next_item_id
	_next_item_id += 1
	for r in range(row, row + footprint.y):
		for c in range(col, col + footprint.x):
			_occupancy[r][c] = item_id

	if item.get_parent() != null:
		item.get_parent().remove_child(item)
	_interior_grid_root.add_child(item)
	item.position = _footprint_center_local(col, row, footprint)

	var resolved_label: String = label
	if resolved_label.is_empty():
		resolved_label = _ItemData.get_display_name(item_data) if not item_data.is_empty() else item.name
	var stored_data: Dictionary = _ItemData.normalize_dict(item_data) if not item_data.is_empty() else _ItemData.make_item(
		"drawer_proxy_%d" % item_id,
		resolved_label,
		_ItemData.SIZE_SMALL if footprint == Vector2i.ONE else _ItemData.SIZE_MEDIUM,
		footprint
	)

	_placed_items.append({
		"id": item_id,
		"node": item,
		"col": col,
		"row": row,
		"footprint": footprint,
		"rotated": rotated,
		"height": item_height,
		"label": resolved_label,
		"item_data": stored_data,
	})
	if not Engine.is_editor_hint() and is_inside_tree():
		emit_feel_latch(&"impact_wood", 0.22, Vector3.DOWN, {"mass_kg": 2.5})
	_emit_contents_changed()
	return item_id


func _category_color(item_data: Dictionary) -> Color:
	var cat: String = str(item_data.get("category", "misc")).to_lower()
	match cat:
		"key":
			return Color(0.84, 0.65, 0.24)
		"tool":
			return Color(0.36, 0.56, 0.72)
		"document":
			return Color(0.76, 0.68, 0.52)
		"consumable":
			return Color(0.32, 0.68, 0.48)
		"weapon":
			return Color(0.68, 0.28, 0.24)
		_:
			return Color(0.58, 0.48, 0.38)


func _build_item_visual(item_data: Dictionary, footprint: Vector2i, height: float) -> Node3D:
	var block := Node3D.new()
	var item_id_str: String = _ItemData.get_item_id(item_data)
	block.name = "Item_%s_%d" % [item_id_str if not item_id_str.is_empty() else "prop", _next_item_id]
	var margin: float = 0.012
	var clamped_h: float = minf(height, drawer_height - 0.025)
	var size := Vector3(
		float(footprint.x) * cell_size - margin,
		clamped_h,
		float(footprint.y) * cell_size - margin
	)
	var color: Color = _category_color(item_data)
	var mat := _make_mat(color, 0.0, 0.14, 0.44)
	_add_box(block, "BlockMesh", size, Vector3(0.0, clamped_h * 0.5, 0.0), mat, false)
	var cap_mat := _make_mat(color.lightened(0.24), 0.0, 0.22, 0.34)
	_add_box(block, "TopCap", Vector3(size.x * 0.82, 0.008, size.z * 0.82), Vector3(0.0, clamped_h + 0.004, 0.0), cap_mat)
	return block


func place_inventory_item(item_data: Dictionary, col: int, row: int, rotated: bool = false, height: float = 0.075) -> int:
	if item_data.is_empty():
		return -1
	var normalized: Dictionary = _ItemData.normalize_dict(item_data)
	var eff: Vector2i = _ItemData.effective_size(_ItemData.get_grid_size(normalized), rotated)
	if not can_place_at(col, row, eff):
		return -1
	var visual := _build_item_visual(normalized, eff, height)
	return place_item_with_id(visual, col, row, eff, _ItemData.get_display_name(normalized), normalized, rotated, height)


func place_proxy_block(footprint: Vector2i, color: Color, label: String = "", height: float = 0.085) -> bool:
	var cell := find_first_fit(footprint)
	if cell.x < 0:
		return false
	var block := Node3D.new()
	block.name = "Proxy_%dx%d_%d" % [footprint.x, footprint.y, _next_item_id]
	var margin: float = 0.012
	var clamped_h: float = minf(height, drawer_height - 0.025)
	var size := Vector3(
		float(footprint.x) * cell_size - margin,
		clamped_h,
		float(footprint.y) * cell_size - margin
	)
	var mat := _make_mat(color, 0.0, 0.12, 0.45)
	_add_box(block, "BlockMesh", size, Vector3(0.0, clamped_h * 0.5, 0.0), mat, false)
	var cap_mat := _make_mat(color.lightened(0.22), 0.0, 0.20, 0.35)
	_add_box(block, "TopCap", Vector3(size.x * 0.84, 0.008, size.z * 0.84), Vector3(0.0, clamped_h + 0.004, 0.0), cap_mat)
	var proxy_data := _ItemData.make_item(
		"proxy_%dx%d_%d" % [footprint.x, footprint.y, _next_item_id],
		label if not label.is_empty() else "Block %dx%d" % [footprint.x, footprint.y],
		_ItemData.SIZE_SMALL if footprint == Vector2i.ONE else _ItemData.SIZE_MEDIUM,
		footprint
	)
	return place_item(block, cell.x, cell.y, footprint, label, proxy_data, false, clamped_h)


func move_item(item_id: int, new_col: int, new_row: int, new_footprint: Vector2i, rotated: bool = false) -> bool:
	var idx: int = _find_entry_index(item_id)
	if idx < 0:
		return false
	if not can_place_at(new_col, new_row, new_footprint, item_id):
		return false
	var entry: Dictionary = _placed_items[idx]
	var old_col: int = int(entry["col"])
	var old_row: int = int(entry["row"])
	var old_fp: Vector2i = entry["footprint"]
	for r in range(old_row, old_row + old_fp.y):
		for c in range(old_col, old_col + old_fp.x):
			if int(_occupancy[r][c]) == item_id:
				_occupancy[r][c] = 0
	for r in range(new_row, new_row + new_footprint.y):
		for c in range(new_col, new_col + new_footprint.x):
			_occupancy[r][c] = item_id

	var old_node: Node3D = entry["node"]
	if new_footprint != old_fp and is_instance_valid(_interior_grid_root):
		if is_instance_valid(old_node):
			if old_node.get_parent() != null:
				old_node.get_parent().remove_child(old_node)
			old_node.queue_free()
		var rebuilt := _build_item_visual(entry["item_data"] as Dictionary, new_footprint, float(entry.get("height", 0.075)))
		_interior_grid_root.add_child(rebuilt)
		rebuilt.position = _footprint_center_local(new_col, new_row, new_footprint)
		entry["node"] = rebuilt
	elif is_instance_valid(old_node):
		old_node.position = _footprint_center_local(new_col, new_row, new_footprint)

	entry["col"] = new_col
	entry["row"] = new_row
	entry["footprint"] = new_footprint
	entry["rotated"] = rotated
	_emit_contents_changed()
	return true


func remove_item_by_id(item_id: int, free_node: bool = true) -> Dictionary:
	var idx: int = _find_entry_index(item_id)
	if idx < 0:
		return {}
	var entry: Dictionary = _placed_items[idx]
	_placed_items.remove_at(idx)
	var col: int = int(entry["col"])
	var row: int = int(entry["row"])
	var fp: Vector2i = entry["footprint"]
	for r in range(row, row + fp.y):
		for c in range(col, col + fp.x):
			if int(_occupancy[r][c]) == item_id:
				_occupancy[r][c] = 0
	var node: Node3D = entry["node"]
	if is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		if free_node:
			node.queue_free()
		elif node.has_method("set_drawer_stored_state"):
			node.call("set_drawer_stored_state", false)
	_emit_contents_changed()
	return entry


func remove_last_item() -> bool:
	_prune_stale_items()
	if _placed_items.is_empty():
		return false
	var last_id: int = int(_placed_items[_placed_items.size() - 1]["id"])
	return not remove_item_by_id(last_id).is_empty()


func clear_items() -> void:
	for entry in _placed_items:
		var node: Node3D = entry["node"]
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	_placed_items.clear()
	_next_item_id = 1
	_init_occupancy()
	_emit_contents_changed()


func _find_entry_index(item_id: int) -> int:
	for i in range(_placed_items.size()):
		if int(_placed_items[i]["id"]) == item_id:
			return i
	return -1


func get_item_by_id(item_id: int) -> Dictionary:
	var idx: int = _find_entry_index(item_id)
	return _placed_items[idx] if idx >= 0 else {}


func get_item_at_cell(col: int, row: int) -> Dictionary:
	if col < 0 or row < 0 or col >= grid_cols or row >= grid_rows:
		return {}
	var occ_id: int = int(_occupancy[row][col])
	if occ_id <= 0:
		return {}
	return get_item_by_id(occ_id)


func get_placed_items() -> Array[Dictionary]:
	_prune_stale_items()
	return _placed_items.duplicate()


func get_cell_world_center(col: int, row: int) -> Vector3:
	if not is_instance_valid(_interior_grid_root):
		return global_position
	var local_pt := _footprint_center_local(col, row, Vector2i.ONE)
	return _interior_grid_root.to_global(local_pt)


func get_item_world_center(item_id: int) -> Vector3:
	var entry := get_item_by_id(item_id)
	if entry.is_empty() or not is_instance_valid(_interior_grid_root):
		return global_position
	var local_pt := _footprint_center_local(int(entry["col"]), int(entry["row"]), entry["footprint"] as Vector2i)
	local_pt.y += float(entry.get("height", 0.075)) * 0.5
	return _interior_grid_root.to_global(local_pt)


func raycast_grid_cell(ray_origin: Vector3, ray_dir: Vector3) -> Dictionary:
	if not is_open or not is_instance_valid(_interior_grid_root):
		return {"hit": false, "col": -1, "row": -1}
	var inv_xf: Transform3D = _interior_grid_root.global_transform.affine_inverse()
	var local_origin: Vector3 = inv_xf * ray_origin
	var local_dir: Vector3 = (inv_xf.basis * ray_dir).normalized()
	if absf(local_dir.y) < 1e-5:
		return {"hit": false, "col": -1, "row": -1}
	var t: float = -local_origin.y / local_dir.y
	if t <= 0.0:
		return {"hit": false, "col": -1, "row": -1}
	var hit_pt: Vector3 = local_origin + local_dir * t
	var inner_w: float = float(grid_cols) * cell_size
	var inner_d: float = float(grid_rows) * cell_size
	if absf(hit_pt.x) > inner_w * 0.5 + 0.002 or absf(hit_pt.z) > inner_d * 0.5 + 0.002:
		return {"hit": false, "col": -1, "row": -1}
	var col: int = clampi(int(floor((hit_pt.x + inner_w * 0.5) / cell_size)), 0, grid_cols - 1)
	var row: int = clampi(int(floor((hit_pt.z + inner_d * 0.5) / cell_size)), 0, grid_rows - 1)
	return {"hit": true, "col": col, "row": row, "local_pos": hit_pt}


func raycast_placed_item(ray_origin: Vector3, ray_dir: Vector3) -> Dictionary:
	_prune_stale_items()
	if not is_open or not is_instance_valid(_interior_grid_root):
		return {}
	var inv_xf: Transform3D = _interior_grid_root.global_transform.affine_inverse()
	var local_origin: Vector3 = inv_xf * ray_origin
	var local_dir: Vector3 = (inv_xf.basis * ray_dir).normalized()

	# First pass: exact 3D AABB ray intersection against each placed item (accurate for tall items at oblique angles)
	var best_t: float = INF
	var best_entry: Dictionary = {}
	for entry in _placed_items:
		var col: int = int(entry["col"])
		var row: int = int(entry["row"])
		var fp: Vector2i = entry["footprint"]
		var h: float = float(entry.get("height", 0.075)) + 0.012
		var center: Vector3 = _footprint_center_local(col, row, fp)
		var half_x: float = float(fp.x) * cell_size * 0.5
		var half_z: float = float(fp.y) * cell_size * 0.5
		var aabb := AABB(Vector3(center.x - half_x, 0.0, center.z - half_z), Vector3(half_x * 2.0, h, half_z * 2.0))
		var hit_v: Variant = aabb.intersects_ray(local_origin, local_dir)
		if hit_v != null:
			var dist: float = local_origin.distance_to(hit_v as Vector3)
			if dist < best_t:
				best_t = dist
				best_entry = entry
	if not best_entry.is_empty():
		return best_entry

	# Fallback: floor plane cell occupancy lookup
	var cell_hit := raycast_grid_cell(ray_origin, ray_dir)
	if bool(cell_hit.get("hit", false)):
		return get_item_at_cell(int(cell_hit["col"]), int(cell_hit["row"]))
	return {}


func set_drag_preview(active: bool, col: int = 0, row: int = 0, footprint: Vector2i = Vector2i.ONE, valid: bool = true) -> void:
	if not is_instance_valid(_drag_preview_mesh):
		return
	if not active or not is_open:
		_drag_preview_mesh.visible = false
		return
	var clamped_col: int = clampi(col, 0, maxi(0, grid_cols - 1))
	var clamped_row: int = clampi(row, 0, maxi(0, grid_rows - 1))
	var bm: BoxMesh = _drag_preview_mesh.mesh as BoxMesh
	if bm != null:
		bm.size = Vector3(
			maxf(0.02, float(footprint.x) * cell_size - 0.008),
			0.024,
			maxf(0.02, float(footprint.y) * cell_size - 0.008)
		)
	_drag_preview_mesh.position = _footprint_center_local(clamped_col, clamped_row, footprint) + Vector3(0.0, 0.014, 0.0)
	if _drag_preview_mat != null:
		var c := Color(0.24, 0.88, 0.48, 0.50) if valid else Color(0.92, 0.26, 0.26, 0.52)
		_drag_preview_mat.albedo_color = c
		_drag_preview_mat.emission = Color(c.r, c.g, c.b, 1.0)
	_drag_preview_mesh.visible = true


func set_item_drag_ghost(item_id: int, ghosted: bool) -> void:
	var entry := get_item_by_id(item_id)
	if entry.is_empty():
		return
	var node: Node3D = entry["node"]
	if is_instance_valid(node):
		node.visible = not ghosted


func get_occupied_cell_count() -> int:
	var count := 0
	for r in range(grid_rows):
		for c in range(grid_cols):
			if int(_occupancy[r][c]) != 0:
				count += 1
	return count


func get_item_count() -> int:
	return _placed_items.size()


func get_occupancy_ascii() -> String:
	var rows_text: PackedStringArray = []
	for r in range(grid_rows):
		var row_str := ""
		for c in range(grid_cols):
			var v: int = int(_occupancy[r][c])
			row_str += ("[.] " if v == 0 else "[%d] " % (v % 10))
		rows_text.append(row_str.strip_edges())
	return "\n".join(rows_text)


func _footprint_center_local(col: int, row: int, footprint: Vector2i) -> Vector3:
	var inner_w: float = float(grid_cols) * cell_size
	var inner_d: float = float(grid_rows) * cell_size
	var cx: float = -inner_w * 0.5 + (float(col) + float(footprint.x) * 0.5) * cell_size
	var cz: float = -inner_d * 0.5 + (float(row) + float(footprint.y) * 0.5) * cell_size
	return Vector3(cx, 0.002, cz)


func _emit_contents_changed() -> void:
	contents_changed.emit(_placed_items.size(), get_occupied_cell_count(), grid_cols * grid_rows)
