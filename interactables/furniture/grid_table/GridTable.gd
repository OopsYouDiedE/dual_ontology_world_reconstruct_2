@tool
class_name GridTable
extends "res://interactables/InteractablePropBase.gd"
## 1900s sturdy wooden table with a parameterized subdivided snap-grid placement surface.
## Supports runtime & @tool resizing, 90° and opt-in 45° item placement, directional preview,
## and automatic item reconciliation when resized.

const SurfaceImpact := preload("res://framework/interaction/SurfaceImpact.gd")
const LooseSurfaceProp := preload("res://framework/interaction/LooseSurfaceProp.gd")
const PlacementSurface := preload("res://framework/interaction/PlacementSurface.gd")

signal object_placed(obj: Node3D, cell: Vector2i, footprint: Vector2i)
signal object_removed(obj: Node3D)
signal object_evicted(obj: Node3D, reason: String)
signal table_resized(cols: int, rows: int, step: float, height: float)

@export_range(2, 64, 1) var grid_cols: int = 16:
	set(v):
		var nv := maxi(2, v)
		if grid_cols == nv:
			return
		grid_cols = nv
		_request_rebuild()

@export_range(2, 64, 1) var grid_rows: int = 8:
	set(v):
		var nv := maxi(2, v)
		if grid_rows == nv:
			return
		grid_rows = nv
		_request_rebuild()

@export_range(0.05, 0.50, 0.01) var grid_step: float = 0.10:
	set(v):
		var nv := clampf(v, 0.05, 0.50)
		if is_equal_approx(grid_step, nv):
			return
		grid_step = nv
		_request_rebuild()

@export_range(0.30, 1.40, 0.01) var table_height: float = 0.78:
	set(v):
		var nv := clampf(v, 0.30, 1.40)
		if is_equal_approx(table_height, nv):
			return
		table_height = nv
		_request_rebuild()

@export_range(0.04, 0.3, 0.01, "suffix:s") var settle_time := 0.13
@export var show_grid_overlay: bool = true:
	set(v):
		show_grid_overlay = v
		if is_instance_valid(_grid_overlay):
			_grid_overlay.visible = show_grid_overlay

var _visual_root: Node3D = null
var _placed_items: Node3D = null
var _grid_overlay: MeshInstance3D = null
var _preview_root: Node3D = null
var _preview_mesh: MeshInstance3D = null
var _preview_border: MeshInstance3D = null
var _preview_dir_pivot: Node3D = null
var _preview_dir_stem: MeshInstance3D = null
var _preview_dir_head: MeshInstance3D = null
var _preview_mat: StandardMaterial3D = null
var _preview_border_mat: StandardMaterial3D = null
var _preview_dir_mat: StandardMaterial3D = null
var _preview_angle_deg: float = 0.0
var _preview_display_angle_deg: float = 0.0
var _preview_rot_tween: Tween = null
var _preview_pos_tween: Tween = null
var _last_preview_cell: Vector2i = Vector2i(-999, -999)
var _preview_border_w: float = -1.0
var _preview_border_d: float = -1.0
var _last_recommended_rot_steps: int = 0

var _suppress_rebuild: bool = false
var _rebuild_pending: bool = false
var _rebuild_lock: bool = false
var _rebuild_count: int = 0

## Maps Vector2i(col, row) -> Node3D occupant
var _occupied_cells: Dictionary = {}
## Maps Node3D -> Dictionary { "cell": Vector2i, "footprint": Vector2i, "base_footprint": Vector2i, "rot_steps": int, "rotation_deg": float, "item_data": Dictionary }
var _object_records: Dictionary = {}
## Maps Node3D -> Tween for guarded placement settle micro-bounce
var _settle_tweens: Dictionary = {}


func _init() -> void:
	prop_material = &"wood"
	title_key = "[ID:grid_table_title]"
	verb_key = "[ID:grid_table_verb]"


func _build_visuals() -> void:
	_ensure_placed_items_node()
	_rebuild_table_geometry()


func configure_table_interactable(
	p_action_id: String,
	p_title_key: String = "[ID:grid_table_title]",
	p_verb_key: String = "[ID:grid_table_verb]",
	p_interactable_id: String = "",
	p_enabled: bool = true,
	p_offset: Vector3 = Vector3.ZERO
) -> Node:
	action_id = p_action_id
	title_key = p_title_key
	verb_key = p_verb_key
	interactable_id = p_interactable_id if not p_interactable_id.is_empty() else p_action_id
	interact_enabled = p_enabled
	if p_offset != Vector3.ZERO:
		anchor_offset = p_offset
	var inter := get_interactable()
	if is_instance_valid(inter):
		_sync_interactable_props(inter)
	return inter


func _request_rebuild() -> void:
	if _suppress_rebuild or not is_node_ready():
		return
	if _rebuild_pending:
		return
	_rebuild_pending = true
	call_deferred(&"_flush_deferred_rebuild")


func _flush_deferred_rebuild() -> void:
	if not _rebuild_pending:
		return
	_rebuild_pending = false
	if not is_inside_tree():
		return
	_rebuild_table_geometry()
	_reconcile_placed_items_after_resize()
	_sync_interactable_height()
	table_resized.emit(grid_cols, grid_rows, grid_step, table_height)


## Atomically resizes the table in a single debounced geometry rebuild.
## Keeps in-bounds placed items snapped, relocates out-of-bounds items when possible,
## and safely evicts items that no longer fit.
func resize_table(
	new_cols: int,
	new_rows: int,
	new_step: float = -1.0,
	new_height: float = -1.0
) -> Dictionary:
	var target_cols := maxi(2, new_cols)
	var target_rows := maxi(2, new_rows)
	var target_step := grid_step if new_step <= 0.0 else clampf(new_step, 0.05, 0.50)
	var target_height := table_height if new_height <= 0.0 else clampf(new_height, 0.30, 1.40)

	var changed := (
		target_cols != grid_cols
		or target_rows != grid_rows
		or not is_equal_approx(target_step, grid_step)
		or not is_equal_approx(target_height, table_height)
	)
	if not changed and is_instance_valid(_visual_root):
		return {"changed": false, "relocated": 0, "evicted": 0}

	_suppress_rebuild = true
	_rebuild_pending = false
	grid_cols = target_cols
	grid_rows = target_rows
	grid_step = target_step
	table_height = target_height
	_suppress_rebuild = false

	_rebuild_table_geometry()
	var stats := _reconcile_placed_items_after_resize()
	_sync_interactable_height()
	table_resized.emit(grid_cols, grid_rows, grid_step, table_height)
	stats["changed"] = true
	return stats


func get_rebuild_count() -> int:
	return _rebuild_count


func _sync_interactable_height() -> void:
	anchor_offset = Vector3(0.0, table_height + 0.07, 0.0)
	var inter := get_node_or_null("Interactable")
	if is_instance_valid(inter):
		inter.set("anchor_offset", anchor_offset)


func _ensure_placed_items_node() -> Node3D:
	if is_instance_valid(_placed_items):
		return _placed_items
	var existing := get_node_or_null("PlacedItems") as Node3D
	if existing != null:
		_placed_items = existing
		return _placed_items
	_placed_items = Node3D.new()
	_placed_items.name = "PlacedItems"
	add_child(_placed_items)
	return _placed_items


func _cleanup_existing_visuals() -> void:
	if _preview_rot_tween != null and _preview_rot_tween.is_valid():
		_preview_rot_tween.kill()
		_preview_rot_tween = null
	if is_instance_valid(_visual_root):
		if _visual_root.get_parent() == self:
			remove_child(_visual_root)
		_visual_root.queue_free()
		_visual_root = null
	for child in get_children():
		if child.name == "TableVisuals" or String(child.name).begins_with("TableVisuals"):
			remove_child(child)
			child.queue_free()
	_grid_overlay = null
	_preview_root = null
	_preview_mesh = null
	_preview_border = null
	_preview_border_mat = null
	_preview_border_w = -1.0
	_preview_border_d = -1.0
	_preview_dir_pivot = null
	_preview_dir_stem = null
	_preview_dir_head = null


func _rebuild_table_geometry() -> void:
	if _rebuild_lock:
		return
	_rebuild_lock = true
	_rebuild_count += 1

	_cleanup_existing_visuals()

	_visual_root = Node3D.new()
	_visual_root.name = "TableVisuals"
	add_child(_visual_root)

	var width := float(grid_cols) * grid_step
	var depth := float(grid_rows) * grid_step
	var top_thick := 0.055
	var apron_h := minf(0.085, maxf(0.04, table_height - top_thick - 0.08))
	var apron_inset := minf(0.045, minf(width, depth) * 0.12)
	var leg_w := minf(0.068, minf(width, depth) * 0.20)
	var apron_t := minf(0.036, maxf(0.016, leg_w - 0.014))
	var leg_h := maxf(0.10, table_height - top_thick)
	var foot_h := minf(0.045, leg_h * 0.40)
	var upper_leg_h := maxf(0.04, leg_h - foot_h)

	var walnut_top := Finish.wood(Finish.timber)
	var walnut_frame := Finish.wood(Finish.frame)
	var brass_foot := Finish.hardware()

	# 1. Colliding tabletop slab (top face at exact y = table_height)
	_add_box(
		_visual_root,
		"TableTop",
		Vector3(width, top_thick, depth),
		Vector3(0.0, table_height - top_thick * 0.5, 0.0),
		walnut_top,
		true
	)

	# 2. Four sturdy legs + brass foot ferrules (stacked cleanly with zero Z-fighting)
	var leg_x := maxf(leg_w * 0.5 + 0.01, width * 0.5 - apron_inset - leg_w * 0.5)
	var leg_z := maxf(leg_w * 0.5 + 0.01, depth * 0.5 - apron_inset - leg_w * 0.5)
	var leg_corners := [
		["NW", -leg_x, -leg_z],
		["NE", leg_x, -leg_z],
		["SW", -leg_x, leg_z],
		["SE", leg_x, leg_z],
	]
	for corner in leg_corners:
		var tag := str(corner[0])
		var lx := float(corner[1])
		var lz := float(corner[2])
		_add_box(
			_visual_root,
			"Leg_%s" % tag,
			Vector3(leg_w, upper_leg_h, leg_w),
			Vector3(lx, foot_h + upper_leg_h * 0.5, lz),
			walnut_frame,
			true
		)
		_add_box(
			_visual_root,
			"Foot_%s" % tag,
			Vector3(leg_w + 0.006, foot_h, leg_w + 0.006),
			Vector3(lx, foot_h * 0.5, lz),
			brass_foot,
			true
		)

	# 3. Recessed 1900s apron frame spanning strictly between legs (zero coplanar Z-fighting)
	var apron_y := table_height - top_thick - apron_h * 0.5
	var span_x := (leg_x - leg_w * 0.5) * 2.0
	var span_z := (leg_z - leg_w * 0.5) * 2.0
	if span_x > 0.02:
		_add_box(_visual_root, "Apron_N", Vector3(span_x, apron_h, apron_t), Vector3(0.0, apron_y, -leg_z), walnut_frame, false)
		_add_box(_visual_root, "Apron_S", Vector3(span_x, apron_h, apron_t), Vector3(0.0, apron_y, leg_z), walnut_frame, false)
	if span_z > 0.02:
		_add_box(_visual_root, "Apron_W", Vector3(apron_t, apron_h, span_z), Vector3(-leg_x, apron_y, 0.0), walnut_frame, false)
		_add_box(_visual_root, "Apron_E", Vector3(apron_t, apron_h, span_z), Vector3(leg_x, apron_y, 0.0), walnut_frame, false)

	# 4. Subdivided grid line overlay (ArrayMesh PRIMITIVE_LINES)
	_grid_overlay = _build_grid_overlay_mesh(width, depth)
	_grid_overlay.visible = show_grid_overlay
	_visual_root.add_child(_grid_overlay)

	# 5. Dynamic snap preview (footprint pad + directional orientation arrow)
	_build_preview_nodes()

	_rebuild_lock = false


func _build_preview_nodes() -> void:
	_preview_mat = StandardMaterial3D.new()
	_preview_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_mat.albedo_color = Color(0.16, 0.94, 0.46, 0.50)
	_preview_mat.no_depth_test = false
	_preview_mat.render_priority = 1

	_preview_border_mat = StandardMaterial3D.new()
	_preview_border_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_border_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_border_mat.albedo_color = Color(0.42, 1.0, 0.64, 0.96)
	_preview_border_mat.no_depth_test = false
	_preview_border_mat.render_priority = 2

	_preview_dir_mat = StandardMaterial3D.new()
	_preview_dir_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_dir_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_dir_mat.albedo_color = Color(1.0, 0.97, 0.72, 0.96)
	_preview_dir_mat.no_depth_test = false
	_preview_dir_mat.render_priority = 2

	_preview_root = Node3D.new()
	_preview_root.name = "PlacementPreview"
	_preview_root.visible = false
	_visual_root.add_child(_preview_root)

	_preview_mesh = MeshInstance3D.new()
	_preview_mesh.name = "FootprintPad"
	var pbox := BoxMesh.new()
	pbox.size = Vector3(grid_step, 0.005, grid_step)
	_preview_mesh.mesh = pbox
	_preview_mesh.position = Vector3(0.0, 0.0065, 0.0)
	_preview_mesh.material_override = _preview_mat
	_preview_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_preview_mesh.set_meta(&"whitebox_preserve", true)
	_preview_root.add_child(_preview_mesh)

	_preview_border = MeshInstance3D.new()
	_preview_border.name = "FootprintBorder"
	_preview_border.mesh = _build_preview_border_mesh(grid_step, grid_step)
	_preview_border_w = grid_step
	_preview_border_d = grid_step
	_preview_border.position = Vector3(0.0, 0.0105, 0.0)
	_preview_border.material_override = _preview_border_mat
	_preview_border.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_border.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_preview_border.set_meta(&"whitebox_preserve", true)
	_preview_root.add_child(_preview_border)

	_preview_dir_pivot = Node3D.new()
	_preview_dir_pivot.name = "PreviewDirection"
	_preview_dir_pivot.position = Vector3(0.0, 0.012, 0.0)
	_preview_root.add_child(_preview_dir_pivot)

	_preview_dir_stem = MeshInstance3D.new()
	_preview_dir_stem.name = "DirStem"
	var stem_box := BoxMesh.new()
	stem_box.size = Vector3(0.016, 0.004, grid_step * 0.55)
	_preview_dir_stem.mesh = stem_box
	_preview_dir_stem.position = Vector3(0.0, 0.0, -grid_step * 0.22)
	_preview_dir_stem.material_override = _preview_dir_mat
	_preview_dir_stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_dir_stem.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_preview_dir_stem.set_meta(&"whitebox_preserve", true)
	_preview_dir_pivot.add_child(_preview_dir_stem)

	_preview_dir_head = MeshInstance3D.new()
	_preview_dir_head.name = "DirHead"
	var head_box := BoxMesh.new()
	head_box.size = Vector3(0.044, 0.005, 0.018)
	_preview_dir_head.mesh = head_box
	_preview_dir_head.position = Vector3(0.0, 0.001, -grid_step * 0.45)
	_preview_dir_head.material_override = _preview_dir_mat
	_preview_dir_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_dir_head.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_preview_dir_head.set_meta(&"whitebox_preserve", true)
	_preview_dir_pivot.add_child(_preview_dir_head)


func _build_preview_border_mesh(pad_w: float, pad_d: float) -> ArrayMesh:
	var hx := pad_w * 0.5
	var hz := pad_d * 0.5
	var verts := PackedVector3Array([
		Vector3(-hx, 0.0, -hz), Vector3(hx, 0.0, -hz),
		Vector3(hx, 0.0, -hz), Vector3(hx, 0.0, hz),
		Vector3(hx, 0.0, hz), Vector3(-hx, 0.0, hz),
		Vector3(-hx, 0.0, hz), Vector3(-hx, 0.0, -hz),
	])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	return mesh


func _build_grid_overlay_mesh(width: float, depth: float) -> MeshInstance3D:
	var half_w := width * 0.5
	var half_d := depth * 0.5
	var y := table_height + 0.003

	var verts := PackedVector3Array()
	for c in range(grid_cols + 1):
		var x := -half_w + float(c) * grid_step
		verts.append(Vector3(x, y, -half_d))
		verts.append(Vector3(x, y, half_d))
	for r in range(grid_rows + 1):
		var z := -half_d + float(r) * grid_step
		verts.append(Vector3(-half_w, y, z))
		verts.append(Vector3(half_w, y, z))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)

	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_mat.albedo_color = Color(0.98, 0.90, 0.70, 0.66)
	line_mat.render_priority = 0

	var mi := MeshInstance3D.new()
	mi.name = "GridOverlay"
	mi.mesh = mesh
	mi.material_override = line_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.set_meta(&"whitebox_preserve", true)
	return mi


func _prune_stale_records() -> void:
	var stale_objs: Array = []
	for obj in _object_records.keys():
		if not is_instance_valid(obj) or not (obj is Node3D) or (obj as Node).is_queued_for_deletion():
			stale_objs.append(obj)
	for s in stale_objs:
		_object_records.erase(s)

	var stale_cells: Array = []
	for cell_key in _occupied_cells.keys():
		var occ: Variant = _occupied_cells[cell_key]
		if not is_instance_valid(occ) or not (occ is Node3D) or not _object_records.has(occ):
			stale_cells.append(cell_key)
	for c in stale_cells:
		_occupied_cells.erase(c)

	var stale_tween_ids: Array[int] = []
	for obj_id_var in _settle_tweens.keys():
		var obj_id: int = int(obj_id_var)
		var inst := instance_from_id(obj_id)
		var tw: Variant = _settle_tweens[obj_id_var]
		if not is_instance_valid(inst) or not (tw is Tween) or not (tw as Tween).is_valid():
			if tw is Tween and (tw as Tween).is_valid():
				(tw as Tween).kill()
			stale_tween_ids.append(obj_id)
	for tid in stale_tween_ids:
		_settle_tweens.erase(tid)


func _reconcile_placed_items_after_resize() -> Dictionary:
	var relocated := 0
	var evicted := 0
	_kill_all_settle_tweens()
	_prune_stale_records()
	_occupied_cells.clear()

	var in_bounds: Array = []
	var out_of_bounds: Array = []

	for obj in _object_records.keys():
		var rec: Dictionary = _object_records[obj]
		var cell: Vector2i = rec["cell"]
		var fp: Vector2i = rec["footprint"]
		if cell.x >= 0 and cell.y >= 0 and cell.x + fp.x <= grid_cols and cell.y + fp.y <= grid_rows and rec.get("below") not in out_of_bounds:
			in_bounds.append(obj)
		else:
			out_of_bounds.append(obj)

	# 1. Re-register all in-bounds items and update their local positions for new step/size/height
	for obj in in_bounds:
		var node := obj as Node3D
		var rec: Dictionary = _object_records[obj]
		var cell: Vector2i = rec["cell"]
		var fp: Vector2i = rec["footprint"]
		node.position = cell_to_local_center(cell, fp) + Vector3.UP * rec.rise
		_mark_object_occupancy(node, cell, fp)

	# 2. Relocate out-of-bounds items to nearest valid free cell, or safely evict if no fit
	for obj in out_of_bounds:
		var node := obj as Node3D
		var rec: Dictionary = _object_records[obj]
		var old_cell: Vector2i = rec["cell"]
		var fp: Vector2i = rec["footprint"]
		var new_cell := _find_nearest_free_cell(old_cell, fp)
		if new_cell.x >= 0:
			var level := placement_level(new_cell, fp)
			rec["cell"] = new_cell
			rec.below = get_object_at_cell(new_cell)
			rec.tier = int(level.x)
			rec.rise = level.y
			node.position = cell_to_local_center(new_cell, fp) + Vector3.UP * level.y
			_mark_object_occupancy(node, new_cell, fp)
			relocated += 1
		else:
			_kill_settle_tween(node)
			if node.has_method("set_table_placed_state"):
				node.call("set_table_placed_state", false)
			var evicted_item: Dictionary = (rec.get("item_data", {}) as Dictionary).duplicate(true)
			if not evicted_item.is_empty():
				node.set_meta(&"grid_table_item_data", evicted_item)
			_object_records.erase(obj)
			if is_instance_valid(_placed_items) and node.get_parent() == _placed_items:
				_placed_items.remove_child(node)
			object_evicted.emit(node, "out_of_bounds_after_resize")
			object_removed.emit(node)
			node.queue_free()
			evicted += 1

	return {"relocated": relocated, "evicted": evicted}


func find_first_free_cell(footprint: Vector2i) -> Vector2i:
	if footprint.x < 1 or footprint.y < 1 or footprint.x > grid_cols or footprint.y > grid_rows:
		return Vector2i(-1, -1)
	for r in range(grid_rows - footprint.y + 1):
		for c in range(grid_cols - footprint.x + 1):
			var cand := Vector2i(c, r)
			if can_place(cand, footprint):
				return cand
	return Vector2i(-1, -1)


func find_best_open_cell(
	footprint: Vector2i,
	preferred_cell: Vector2i = Vector2i(-1, -1),
	ignore_obj: Node3D = null,
	allow_rotate_90: bool = false
) -> Vector2i:
	_last_recommended_rot_steps = 0
	var cell := _search_best_cell_for_footprint(footprint, preferred_cell, ignore_obj)
	if cell.x >= 0 or not allow_rotate_90 or footprint.x == footprint.y:
		return cell
	var rot_fp := Vector2i(footprint.y, footprint.x)
	var rot_cell := _search_best_cell_for_footprint(rot_fp, preferred_cell, ignore_obj)
	if rot_cell.x >= 0:
		_last_recommended_rot_steps = 1
	return rot_cell


func find_best_open_cell_with_rotation(
	footprint: Vector2i,
	preferred_cell: Vector2i = Vector2i(-1, -1),
	allow_rotate_90: bool = true,
	ignore_obj: Node3D = null
) -> Dictionary:
	_last_recommended_rot_steps = 0
	var direct_cell := _search_best_cell_for_footprint(footprint, preferred_cell, ignore_obj)
	if direct_cell.x >= 0:
		return {
			"ok": true,
			"cell": direct_cell,
			"footprint": footprint,
			"rot_steps": 0,
			"rotated": false,
		}
	if allow_rotate_90 and footprint.x != footprint.y:
		var rot_fp := Vector2i(footprint.y, footprint.x)
		var rot_cell := _search_best_cell_for_footprint(rot_fp, preferred_cell, ignore_obj)
		if rot_cell.x >= 0:
			_last_recommended_rot_steps = 1
			return {
				"ok": true,
				"cell": rot_cell,
				"footprint": rot_fp,
				"rot_steps": 1,
				"rotated": true,
			}
	return {
		"ok": false,
		"cell": Vector2i(-1, -1),
		"footprint": footprint,
		"rot_steps": 0,
		"rotated": false,
	}


func get_last_recommended_rot_steps() -> int:
	return _last_recommended_rot_steps


func _search_best_cell_for_footprint(
	footprint: Vector2i,
	preferred_cell: Vector2i,
	ignore_obj: Node3D
) -> Vector2i:
	if footprint.x < 1 or footprint.y < 1 or footprint.x > grid_cols or footprint.y > grid_rows:
		return Vector2i(-1, -1)
	var max_col := grid_cols - footprint.x
	var max_row := grid_rows - footprint.y
	var anchor := preferred_cell
	if anchor.x < 0 or anchor.y < 0:
		anchor = Vector2i(max_col / 2, max_row / 2)
	var clamped := Vector2i(clampi(anchor.x, 0, max_col), clampi(anchor.y, 0, max_row))
	if can_place(clamped, footprint, ignore_obj):
		return clamped
	var best_cell := Vector2i(-1, -1)
	var best_dist_sq := INF
	var best_manhattan := 2147483647
	for r in range(max_row + 1):
		for c in range(max_col + 1):
			var cand := Vector2i(c, r)
			if not can_place(cand, footprint, ignore_obj):
				continue
			var dx := c - clamped.x
			var dy := r - clamped.y
			var dist_sq := float(dx * dx + dy * dy)
			var manhattan := absi(dx) + absi(dy)
			if dist_sq < best_dist_sq or (is_equal_approx(dist_sq, best_dist_sq) and manhattan < best_manhattan):
				best_dist_sq = dist_sq
				best_manhattan = manhattan
				best_cell = cand
	return best_cell


func find_nearest_free_cell(preferred: Vector2i, fp: Vector2i) -> Vector2i:
	return find_best_open_cell(fp, preferred)


func _find_nearest_free_cell(preferred: Vector2i, fp: Vector2i) -> Vector2i:
	return find_best_open_cell(fp, preferred)


# ── Snap-Grid Placement API ──

func get_table_size() -> Vector2:
	return Vector2(float(grid_cols) * grid_step, float(grid_rows) * grid_step)


func get_tabletop_world_corners() -> PackedVector3Array:
	var half_w := float(grid_cols) * grid_step * 0.5
	var half_d := float(grid_rows) * grid_step * 0.5
	var y := table_height
	return PackedVector3Array([
		to_global(Vector3(-half_w, y, -half_d)),
		to_global(Vector3(half_w, y, -half_d)),
		to_global(Vector3(-half_w, y, half_d)),
		to_global(Vector3(half_w, y, half_d)),
	])


func get_rotated_footprint(base_fp: Vector2i, rot_steps: int) -> Vector2i:
	var steps := posmod(rot_steps, 4)
	if (steps % 2) == 1:
		return Vector2i(base_fp.y, base_fp.x)
	return base_fp


## Computes grid footprint for arbitrary 45° / 90° angles.
## Square items (e.g. 2x2 DeskLamp with circular base) keep their exact stable footprint at 45°.
## Non-square rectangular items at 45° diagonal expand to their bounding square to prevent overlap.
func get_rotated_footprint_for_angle(base_fp: Vector2i, angle_deg: float) -> Vector2i:
	var norm_deg := fposmod(angle_deg, 360.0)
	var step45 := posmod(roundi(norm_deg / 45.0), 8)
	if (step45 % 2) == 0:
		return get_rotated_footprint(base_fp, step45 / 2)
	if base_fp.x == base_fp.y:
		return base_fp
	var diag := maxi(maxi(base_fp.x, base_fp.y), ceili((float(base_fp.x) + float(base_fp.y)) * 0.70710678))
	return Vector2i(diag, diag)


func world_to_cell(world_pos: Vector3, footprint: Vector2i) -> Vector2i:
	var local_pos := to_local(world_pos)
	var width := float(grid_cols) * grid_step
	var depth := float(grid_rows) * grid_step
	var fp_x := maxi(1, footprint.x)
	var fp_y := maxi(1, footprint.y)
	var fx := (local_pos.x + width * 0.5) / grid_step - float(fp_x) * 0.5
	var fz := (local_pos.z + depth * 0.5) / grid_step - float(fp_y) * 0.5
	var max_col := maxi(0, grid_cols - fp_x)
	var max_row := maxi(0, grid_rows - fp_y)
	return Vector2i(clampi(roundi(fx), 0, max_col), clampi(roundi(fz), 0, max_row))


func world_to_raw_cell(world_pos: Vector3) -> Vector2i:
	var local_pos := to_local(world_pos)
	var width := float(grid_cols) * grid_step
	var depth := float(grid_rows) * grid_step
	var col := floori((local_pos.x + width * 0.5) / grid_step)
	var row := floori((local_pos.z + depth * 0.5) / grid_step)
	return Vector2i(col, row)


func is_world_point_over_table(world_pos: Vector3, margin: float = 0.0) -> bool:
	var local_pos := to_local(world_pos)
	var half_w := float(grid_cols) * grid_step * 0.5 + margin
	var half_d := float(grid_rows) * grid_step * 0.5 + margin
	return absf(local_pos.x) <= half_w and absf(local_pos.z) <= half_d


func cell_to_local_center(cell: Vector2i, footprint: Vector2i) -> Vector3:
	var width := float(grid_cols) * grid_step
	var depth := float(grid_rows) * grid_step
	var lx := -width * 0.5 + (float(cell.x) + float(footprint.x) * 0.5) * grid_step
	var lz := -depth * 0.5 + (float(cell.y) + float(footprint.y) * 0.5) * grid_step
	return Vector3(lx, table_height, lz)


func cell_to_world_center(cell: Vector2i, footprint: Vector2i) -> Vector3:
	return to_global(cell_to_local_center(cell, footprint))


func configure_placement(surface: PlacementSurface, footprint: Vector2i) -> void:
	surface.size.x = footprint.x * grid_step
	surface.size.z = footprint.y * grid_step
	surface.grid(global_transform.translated_local(Vector3.UP * table_height),
		get_table_size(), Vector2.ONE * grid_step)
	surface.level_at = placement_level.bind(footprint)
	var cargo: Array[RigidBody3D] = []
	for prop in _object_records:
		if is_instance_valid(prop) and prop is RigidBody3D:
			cargo.append(prop)
	surface.ignore_for_reach(cargo)


## Every covered cell must have the same support. Never bridge gaps or steps.
func placement_level(cell: Vector2i, footprint: Vector2i, ignore_obj: Node3D = null) -> Vector2:
	if footprint.x < 1 or footprint.y < 1 or cell.x < 0 or cell.y < 0 or cell.x + footprint.x > grid_cols or cell.y + footprint.y > grid_rows:
		return PlacementSurface.BLOCKED
	var base: Node3D
	for dx in footprint.x:
		for dy in footprint.y:
			var occupant := get_object_at_cell(cell + Vector2i(dx, dy))
			if occupant == ignore_obj and is_instance_valid(occupant):
				occupant = _object_records[occupant].get("below")
			if dx == 0 and dy == 0:
				base = occupant
			elif occupant != base:
				return PlacementSurface.BLOCKED
	return PlacementSurface.above(_object_records.get(base, {}))


func can_place(cell: Vector2i, footprint: Vector2i, ignore_obj: Node3D = null) -> bool:
	return placement_level(cell, footprint, ignore_obj).x >= 0


func top_object(obj: Node3D) -> Node3D:
	while _object_records.has(obj):
		var rec: Dictionary = _object_records[obj]
		var top := obj
		for dx in rec.footprint.x:
			for dy in rec.footprint.y:
				var other := get_object_at_cell(rec.cell + Vector2i(dx, dy))
				if other != null and _object_records[other].tier > _object_records[top].tier:
					top = other
		if top == obj:
			break
		obj = top
	return obj


func resolve_object_footprint(obj: Node3D, fallback: Vector2i = Vector2i.ONE) -> Vector2i:
	if is_instance_valid(obj):
		for method_name in ["get_table_footprint_cells", "get_table_footprint"]:
			if obj.has_method(method_name):
				var res: Variant = obj.call(method_name)
				if res is Vector2i and (res as Vector2i).x >= 1 and (res as Vector2i).y >= 1:
					return res as Vector2i
	return Vector2i(maxi(1, fallback.x), maxi(1, fallback.y))


func can_object_rotate(obj: Node3D) -> bool:
	if is_instance_valid(obj) and obj.has_method("can_rotate_on_table"):
		return bool(obj.call("can_rotate_on_table"))
	return true


func place_prop_auto(
	obj: Node3D,
	preferred_cell: Vector2i = Vector2i(-1, -1),
	item_data: Dictionary = {}
) -> Dictionary:
	if not is_instance_valid(obj):
		return {"ok": false, "cell": Vector2i(-1, -1), "footprint": Vector2i.ZERO, "rot_steps": 0, "rotated": false}
	var base_fp := resolve_object_footprint(obj)
	var allow_rot := can_object_rotate(obj)
	var fit := find_best_open_cell_with_rotation(base_fp, preferred_cell, allow_rot, obj)
	if not bool(fit.get("ok", false)):
		return fit
	var cell: Vector2i = fit["cell"]
	var eff_fp: Vector2i = fit["footprint"]
	var rot_steps: int = int(fit.get("rot_steps", 0))
	var ok := place_item_with_angle(obj, item_data, cell, eff_fp, float(rot_steps) * 90.0, base_fp)
	fit["ok"] = ok
	return fit


func place_object(obj: Node3D, cell: Vector2i, footprint: Vector2i, rot_steps: int = 0) -> bool:
	var norm_steps := posmod(rot_steps, 4)
	return place_object_with_angle(obj, cell, footprint, float(norm_steps) * 90.0)


func place_object_with_angle(obj: Node3D, cell: Vector2i, footprint: Vector2i, angle_deg: float = 0.0) -> bool:
	return place_item_with_angle(obj, {}, cell, footprint, angle_deg, footprint)


func place_item_with_angle(
	obj: Node3D,
	item_data: Dictionary,
	cell: Vector2i,
	footprint: Vector2i,
	angle_deg: float = 0.0,
	base_footprint: Vector2i = Vector2i.ZERO
) -> bool:
	if not is_instance_valid(obj):
		return false
	var level := placement_level(cell, footprint, obj)
	if level.x < 0 or top_object(obj) != obj:
		return false

	if _object_records.has(obj):
		_clear_object_occupancy(obj)

	var container := _ensure_placed_items_node()
	if obj.get_parent() != container:
		if obj.get_parent() != null:
			obj.get_parent().remove_child(obj)
		container.add_child(obj)

	var norm_deg := fposmod(angle_deg, 360.0)
	if is_equal_approx(norm_deg, 360.0):
		norm_deg = 0.0
	var target_pos := cell_to_local_center(cell, footprint) + Vector3.UP * level.y
	obj.position = target_pos
	obj.rotation = Vector3(0.0, -deg_to_rad(norm_deg), 0.0)
	if obj.has_method("set_table_placed_state"):
		obj.call("set_table_placed_state", true)

	var stored_item := item_data.duplicate(true)
	if not stored_item.is_empty():
		obj.set_meta(&"grid_table_item_data", stored_item)
	var eff_base := base_footprint if (base_footprint.x > 0 and base_footprint.y > 0) else footprint

	var below := get_object_at_cell(cell)
	_mark_object_occupancy(obj, cell, footprint)
	_object_records[obj] = {
		"below": below,
		"tier": int(level.x),
		"rise": level.y,
		"height": float(item_data.get("prop_height", 0.0)),
		"stackable": item_data.get("supports_stack", false),
		"cell": cell,
		"footprint": footprint,
		"base_footprint": eff_base,
		"rot_steps": posmod(roundi(norm_deg / 90.0), 4),
		"rotation_deg": norm_deg,
		"item_data": stored_item,
	}
	_play_placement_settle_bounce(obj, target_pos)
	object_placed.emit(obj, cell, footprint)
	return true


func _kill_all_settle_tweens() -> void:
	for obj_id_var in _settle_tweens.keys():
		var tw: Variant = _settle_tweens[obj_id_var]
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()
	_settle_tweens.clear()


func _kill_settle_tween(obj: Node3D) -> void:
	if not is_instance_valid(obj):
		return
	var obj_id: int = obj.get_instance_id()
	if _settle_tweens.has(obj_id):
		var tw: Variant = _settle_tweens[obj_id]
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()
		_settle_tweens.erase(obj_id)


func _play_placement_settle_bounce(obj: Node3D, target_pos: Vector3) -> void:
	_kill_settle_tween(obj)
	if Engine.is_editor_hint() or not is_inside_tree() or not is_instance_valid(obj) or obj.is_queued_for_deletion():
		return
	var obj_id: int = obj.get_instance_id()
	# Zero-clip magnetic snap-down: drop cleanly onto tabletop, micro-rebound upward, then rest flush.
	var drop_t := clampf(settle_time * 0.52, 0.035, 0.10)
	var bounce_up_t := clampf(settle_time * 0.24, 0.020, 0.05)
	var settle_down_t := clampf(settle_time * 0.24, 0.020, 0.05)
	obj.position = target_pos + Vector3(0.0, 0.022, 0.0)
	var tw := create_tween()
	tw.bind_node(obj)
	tw.tween_property(obj, "position", target_pos, drop_t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if is_instance_valid(self) and is_inside_tree():
			emit_feel_latch(&"impact_wood", 0.30, Vector3.DOWN, {"mass_kg": 4.0})
	)
	tw.tween_property(obj, "position", target_pos + Vector3(0.0, 0.004, 0.0), bounce_up_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(obj, "position", target_pos, settle_down_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.finished.connect(func() -> void:
		if is_instance_valid(self) and _settle_tweens.get(obj_id, null) == tw:
			_settle_tweens.erase(obj_id)
	)
	_settle_tweens[obj_id] = tw


func get_object_item_data(obj: Node3D) -> Dictionary:
	if obj == null:
		return {}
	if _object_records.has(obj):
		var rec: Dictionary = _object_records[obj]
		var d: Variant = rec.get("item_data", {})
		if d is Dictionary and not (d as Dictionary).is_empty():
			return (d as Dictionary).duplicate(true)
	if is_instance_valid(obj) and obj.has_meta(&"grid_table_item_data"):
		var m: Variant = obj.get_meta(&"grid_table_item_data")
		if m is Dictionary:
			return (m as Dictionary).duplicate(true)
	return {}


func get_object_record(obj: Node3D) -> Dictionary:
	if obj == null or not _object_records.has(obj):
		return {}
	return (_object_records[obj] as Dictionary).duplicate(true)


func get_placed_objects() -> Array[Node3D]:
	_prune_stale_records()
	var out: Array[Node3D] = []
	for obj in _object_records.keys():
		out.append(obj as Node3D)
	return out


func get_object_rotation_deg(obj: Node3D) -> float:
	if obj == null or not _object_records.has(obj):
		return 0.0
	return float(_object_records[obj].get("rotation_deg", 0.0))


func on_thrown_prop_impact(_thrower: Node, _prop: Node3D, velocity: Vector3, point: Vector3, mass: float) -> void:
	if SurfaceImpact.strong(velocity, mass):
		scatter_load.call_deferred(velocity, point)


func scatter_load(velocity: Vector3, point: Vector3) -> void:
	if not is_inside_tree():
		return
	var objects := get_placed_objects()
	objects.sort_custom(func(a, b): return _object_records[a].tier > _object_records[b].tier)
	for obj in objects:
		var record: Dictionary = _object_records[obj]
		var pose := obj.global_transform
		if not remove_object(obj):
			continue
		get_parent().add_child(obj)
		obj.global_transform = pose
		var body := obj as RigidBody3D
		if not body:
			var span := Vector2(record.footprint) * grid_step
			var loose := LooseSurfaceProp.new()
			loose.attach(obj, Vector3(span.x, maxf(0.1, record.height), span.y))
			body = loose
		SurfaceImpact.release(body, velocity, point, record.tier)


func remove_object(obj: Node3D, free_node: bool = false) -> bool:
	if obj == null or not _object_records.has(obj) or top_object(obj) != obj:
		return false
	_kill_settle_tween(obj)
	_clear_object_occupancy(obj)
	_object_records.erase(obj)
	if is_instance_valid(obj):
		if is_instance_valid(_placed_items) and obj.get_parent() == _placed_items:
			_placed_items.remove_child(obj)
		if free_node:
			obj.queue_free()
		elif obj.has_method("set_table_placed_state"):
			obj.call("set_table_placed_state", false)
		object_removed.emit(obj)
	return true


func get_object_at_cell(cell: Vector2i) -> Node3D:
	if cell.x < 0 or cell.y < 0 or cell.x >= grid_cols or cell.y >= grid_rows:
		return null
	if not _occupied_cells.has(cell):
		return null
	var occ: Variant = _occupied_cells[cell]
	if is_instance_valid(occ) and occ is Node3D and _object_records.has(occ):
		return occ as Node3D
	_occupied_cells.erase(cell)
	return null


func get_nearest_placed_object(world_pos: Vector3, max_dist: float = 1.25) -> Node3D:
	_prune_stale_records()
	var best_obj: Node3D = null
	var best_dist_sq := INF if max_dist <= 0.0 else (max_dist * max_dist)
	for obj in _object_records.keys():
		var node := obj as Node3D
		var obj_pos := node.global_position if node.is_inside_tree() else to_global(node.position)
		var d_sq := world_pos.distance_squared_to(obj_pos)
		if d_sq <= best_dist_sq:
			best_dist_sq = d_sq
			best_obj = node
	return best_obj


func get_placed_count() -> int:
	_prune_stale_records()
	return _object_records.size()


func update_preview(
	cell: Vector2i,
	footprint: Vector2i,
	valid: bool,
	angle_deg: float = 0.0,
	snapped: bool = false,
	auto_rotated: bool = false
) -> void:
	if not is_instance_valid(_preview_root) or not is_instance_valid(_preview_mesh) or _preview_mat == null:
		return
	var was_hidden := not _preview_root.visible
	var pad_w := maxf(0.02, float(footprint.x) * grid_step - 0.008)
	var pad_d := maxf(0.02, float(footprint.y) * grid_step - 0.008)
	var pbox := _preview_mesh.mesh as BoxMesh
	if pbox != null:
		pbox.size = Vector3(pad_w, 0.005, pad_d)
	if is_instance_valid(_preview_border):
		if _preview_border.mesh == null or not is_equal_approx(_preview_border_w, pad_w) or not is_equal_approx(_preview_border_d, pad_d):
			_preview_border.mesh = _build_preview_border_mesh(pad_w, pad_d)
			_preview_border_w = pad_w
			_preview_border_d = pad_d

	var norm_deg := fposmod(angle_deg, 360.0)
	if is_equal_approx(norm_deg, 360.0):
		norm_deg = 0.0
	var angle_changed := not is_equal_approx(_preview_angle_deg, norm_deg)
	_preview_angle_deg = norm_deg

	var center := cell_to_local_center(cell, footprint)
	var target_preview_pos := center + Vector3.UP * placement_level(cell, footprint).y
	var cell_changed := (_last_preview_cell != cell)
	_last_preview_cell = cell
	if was_hidden or Engine.is_editor_hint() or not is_inside_tree():
		if _preview_pos_tween != null and _preview_pos_tween.is_valid():
			_preview_pos_tween.kill()
			_preview_pos_tween = null
		_preview_root.position = target_preview_pos
	elif _preview_root.position.distance_squared_to(target_preview_pos) > 0.000004:
		if _preview_pos_tween != null and _preview_pos_tween.is_valid():
			_preview_pos_tween.kill()
		_preview_pos_tween = create_tween()
		_preview_pos_tween.bind_node(_preview_root)
		_preview_pos_tween.set_trans(Tween.TRANS_QUART)
		_preview_pos_tween.set_ease(Tween.EASE_OUT)
		_preview_pos_tween.tween_property(_preview_root, "position", target_preview_pos, 0.065)
	if not was_hidden and not Engine.is_editor_hint() and is_inside_tree() and (cell_changed or angle_changed):
		emit_feel_latch(&"tick", 0.14 if valid else 0.09, Vector3.ZERO, {"mass_kg": 0.8})
	if not valid:
		_preview_mat.albedo_color = Color(Finish.blocked, 0.60)
		if _preview_border_mat != null:
			_preview_border_mat.albedo_color = Color(1.0, 0.48, 0.48, 0.98)
	elif auto_rotated:
		_preview_mat.albedo_color = Color(Finish.focus, 0.54)
		if _preview_border_mat != null:
			_preview_border_mat.albedo_color = Color(1.0, 0.88, 0.42, 0.98)
	elif snapped:
		_preview_mat.albedo_color = Color(0.18, 0.84, 0.88, 0.52)
		if _preview_border_mat != null:
			_preview_border_mat.albedo_color = Color(0.55, 0.98, 1.0, 0.98)
	else:
		_preview_mat.albedo_color = Color(Finish.valid, 0.58)
		if _preview_border_mat != null:
			_preview_border_mat.albedo_color = Color(0.45, 1.0, 0.66, 0.98)

	if is_instance_valid(_preview_dir_pivot):
		if was_hidden or Engine.is_editor_hint() or not is_inside_tree():
			if _preview_rot_tween != null and _preview_rot_tween.is_valid():
				_preview_rot_tween.kill()
				_preview_rot_tween = null
			_preview_display_angle_deg = norm_deg
			_preview_dir_pivot.rotation = Vector3(0.0, -deg_to_rad(norm_deg), 0.0)
		elif angle_changed:
			if _preview_rot_tween != null and _preview_rot_tween.is_valid():
				_preview_rot_tween.kill()
			var start_rad := deg_to_rad(_preview_display_angle_deg)
			var target_rad := deg_to_rad(norm_deg)
			var delta_rad := wrapf(target_rad - start_rad, -PI, PI)
			var end_deg := _preview_display_angle_deg + rad_to_deg(delta_rad)
			_preview_rot_tween = create_tween()
			_preview_rot_tween.set_trans(Tween.TRANS_CUBIC)
			_preview_rot_tween.set_ease(Tween.EASE_OUT)
			_preview_rot_tween.tween_method(_apply_preview_display_angle, _preview_display_angle_deg, end_deg, 0.14)
		var min_span := minf(pad_w, pad_d)
		var stem_len := clampf(min_span * 0.46, 0.03, 0.14)
		var stem_w := clampf(min_span * 0.12, 0.010, 0.024)
		if is_instance_valid(_preview_dir_stem) and _preview_dir_stem.mesh is BoxMesh:
			(_preview_dir_stem.mesh as BoxMesh).size = Vector3(stem_w, 0.004, stem_len)
			_preview_dir_stem.position = Vector3(0.0, 0.0, -stem_len * 0.5)
		if is_instance_valid(_preview_dir_head) and _preview_dir_head.mesh is BoxMesh:
			(_preview_dir_head.mesh as BoxMesh).size = Vector3(clampf(min_span * 0.34, 0.026, 0.068), 0.005, clampf(stem_w * 1.15, 0.012, 0.026))
			_preview_dir_head.position = Vector3(0.0, 0.001, -stem_len)
	if _preview_dir_mat != null:
		_preview_dir_mat.albedo_color = Color(1.0, 0.97, 0.72, 0.96) if valid else Color(1.0, 0.72, 0.72, 0.92)

	_preview_root.visible = true


func _apply_preview_display_angle(angle_deg: float) -> void:
	_preview_display_angle_deg = fposmod(angle_deg, 360.0)
	if is_instance_valid(_preview_dir_pivot):
		_preview_dir_pivot.rotation = Vector3(0.0, -deg_to_rad(_preview_display_angle_deg), 0.0)


func get_preview_rotation_deg() -> float:
	return _preview_angle_deg


func get_preview_direction_node() -> Node3D:
	return _preview_dir_pivot


func hide_preview() -> void:
	if _preview_rot_tween != null and _preview_rot_tween.is_valid():
		_preview_rot_tween.kill()
		_preview_rot_tween = null
	if is_instance_valid(_preview_root):
		_preview_root.visible = false


func _mark_object_occupancy(obj: Node3D, cell: Vector2i, fp: Vector2i) -> void:
	for dx in range(fp.x):
		for dy in range(fp.y):
			_occupied_cells[Vector2i(cell.x + dx, cell.y + dy)] = obj


func _clear_object_occupancy(obj: Node3D) -> void:
	var rec: Dictionary = _object_records.get(obj, {})
	if rec.is_empty():
		return
	var cell: Vector2i = rec["cell"]
	var fp: Vector2i = rec["footprint"]
	for dx in range(fp.x):
		for dy in range(fp.y):
			var c := Vector2i(cell.x + dx, cell.y + dy)
			if _occupied_cells.get(c, null) == obj:
				var below: Node3D = rec.get("below")
				if is_instance_valid(below) and _object_records.has(below):
					_occupied_cells[c] = below
				else:
					_occupied_cells.erase(c)
