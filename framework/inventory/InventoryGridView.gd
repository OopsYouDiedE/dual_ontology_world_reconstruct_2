class_name InventoryGridView
extends Control
## Single-Control custom _draw() 2D spatial grid renderer (icon-first, zero text clutter).
##
## Design aligned with Resident Evil 4, Dredge, Escape from Tarkov & Zero Sievert:
##   - Grid cells themselves communicate container capacity (zero "4x4 · 14/16" text)
##   - Items render purely as proportional rotated vector silhouettes (zero clipped text inside cells)
##   - Dark recessed empty wells + soft category-tinted occupied tiles + 1px top highlight
##   - Screen-space corner badges only (gold pin dot top-right, procedural padlock bottom-right)
##   - Full drag-and-drop, R/RMB live rotation, Ctrl+LMB quick-transfer, Alt+LMB quick-equip,
##     P pin, L lock, colorblind-safe drop previews & refusal shake tween

const UiTheme := preload("res://framework/ui/UiTheme.gd")
const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const _Container := preload("res://framework/inventory/InventoryContainer.gd")
const _SlotInventory := preload("res://framework/inventory/SlotInventory.gd")
const _Glyphs := preload("res://framework/inventory/InventoryGlyphDrawer.gd")

signal item_hovered(container: _Container, placement: Dictionary)
signal item_clicked(container: _Container, placement: Dictionary, button: int)
signal item_double_clicked(container: _Container, placement: Dictionary)
signal interaction_feedback(kind: StringName)

var _inventory: _SlotInventory = null
var _container: _Container = null
var _font: Font = null
var _cell_px: float = 44.0
var _gap_px: float = 2.0

var _hover_uid: String = ""
var _lmb_press_active: bool = false
var _lmb_press_pos: Vector2 = Vector2.ZERO
var _lmb_press_uid: String = ""
var _drag_preview_active: bool = false
var _last_drag_local_pos: Vector2 = Vector2.ZERO
var _drag_preview_pos: Vector2i = Vector2i.ZERO
var _drag_preview_size: Vector2i = Vector2i.ONE
var _drag_preview_state: int = 0 # 0 = invalid, 1 = valid empty, 2 = valid swap
var _shake_tween: Tween = null


func setup(inv: _SlotInventory, container: _Container, font: Font, cell_px: float = 44.0, gap_px: float = 2.0) -> void:
	_inventory = inv
	_container = container
	_font = font
	_cell_px = cell_px
	_gap_px = gap_px
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_update_min_size()
	queue_redraw()


func _update_min_size() -> void:
	if _container == null:
		custom_minimum_size = Vector2.ZERO
		return
	var cols := maxi(1, _container.grid_size.x)
	var rows := maxi(1, _container.grid_size.y)
	var w := cols * _cell_px + maxi(0, cols - 1) * _gap_px + 4.0
	var h := rows * _cell_px + maxi(0, rows - 1) * _gap_px + 4.0
	custom_minimum_size = Vector2(w, h)


func _cell_from_local(pos: Vector2) -> Vector2i:
	var stride := _cell_px + _gap_px
	var cx := int(floor((pos.x - 2.0) / stride))
	var cy := int(floor((pos.y - 2.0) / stride))
	return Vector2i(cx, cy)


func _rect_for_grid(grid_pos: Vector2i, grid_sz: Vector2i) -> Rect2:
	var stride := _cell_px + _gap_px
	var x := 2.0 + float(grid_pos.x) * stride
	var y := 2.0 + float(grid_pos.y) * stride
	var w := float(grid_sz.x) * _cell_px + float(maxi(0, grid_sz.x - 1)) * _gap_px
	var h := float(grid_sz.y) * _cell_px + float(maxi(0, grid_sz.y - 1)) * _gap_px
	return Rect2(x, y, w, h)


func _gui_input(event: InputEvent) -> void:
	if _container == null:
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var cell := _cell_from_local(mm.position)
		var hit_p := _container.get_placement_at_cell(cell)
		var uid: String = str(hit_p.get("uid", ""))
		if uid != _hover_uid:
			_hover_uid = uid
			var p := _container.get_placement(uid) if not uid.is_empty() else {}
			item_hovered.emit(_container, p)
			queue_redraw()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var cell := _cell_from_local(mb.position)
		var hit_p := _container.get_placement_at_cell(cell)
		var uid: String = str(hit_p.get("uid", ""))
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if uid.is_empty():
					return
				var p := _container.get_placement(uid)
				if mb.double_click:
					_lmb_press_active = false
					item_double_clicked.emit(_container, p)
					accept_event()
					return
				if _inventory != null and mb.ctrl_pressed:
					var moved := _inventory.quick_transfer(_container, uid)
					if not moved.is_empty():
						interaction_feedback.emit(&"snap")
					else:
						_trigger_refusal_shake()
						interaction_feedback.emit(&"invalid")
					accept_event()
					return
				if _inventory != null and mb.alt_pressed:
					var eq := _inventory.quick_equip_hand(_container, uid)
					if not eq.is_empty():
						interaction_feedback.emit(&"snap")
					else:
						_trigger_refusal_shake()
						interaction_feedback.emit(&"invalid")
					accept_event()
					return
				_lmb_press_active = true
				_lmb_press_pos = mb.position
				_lmb_press_uid = uid
			else:
				var was_click := _lmb_press_active
				var click_uid := _lmb_press_uid
				_lmb_press_active = false
				_lmb_press_uid = ""
				var dragging := get_viewport() != null and get_viewport().gui_is_dragging()
				if was_click and not dragging and mb.position.distance_to(_lmb_press_pos) <= 6.0 and not click_uid.is_empty():
					var p := _container.get_placement(click_uid)
					if not p.is_empty():
						item_clicked.emit(_container, p, MOUSE_BUTTON_LEFT)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var dragging := get_viewport() != null and get_viewport().gui_is_dragging()
			if not dragging and not uid.is_empty():
				var p := _container.get_placement(uid)
				if not p.is_empty():
					item_clicked.emit(_container, p, MOUSE_BUTTON_RIGHT)
					accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_lmb_press_active = false
		_lmb_press_uid = ""
		if not _hover_uid.is_empty():
			_hover_uid = ""
			item_hovered.emit(_container, {})
			queue_redraw()
	elif what == NOTIFICATION_DRAG_END:
		_lmb_press_active = false
		_lmb_press_uid = ""
		_drag_preview_active = false
		queue_redraw()


func refresh_drag_preview(data: Dictionary) -> void:
	if not _drag_preview_active or _container == null or not is_visible_in_tree():
		return
	_can_drop_data(_last_drag_local_pos, data)
	queue_redraw()


func _get_drag_data(at_position: Vector2) -> Variant:
	if _container == null:
		return null
	var cell := _cell_from_local(at_position)
	var hit_p := _container.get_placement_at_cell(cell)
	var uid: String = str(hit_p.get("uid", ""))
	if uid.is_empty():
		return null
	var p := _container.get_placement(uid)
	if p.is_empty() or bool(p.get("locked", false)):
		_trigger_refusal_shake()
		interaction_feedback.emit(&"invalid")
		return null

	var item: Dictionary = p["item"]
	var rotated: bool = bool(p.get("rotated", false))
	var preview := _make_drag_preview(item, rotated)
	set_drag_preview(preview)
	interaction_feedback.emit(&"pickup")
	return {
		"source_container": _container,
		"uid": uid,
		"item": item.duplicate(true),
		"rotated": rotated,
		"preview_node": preview,
	}


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if _container == null or not (data is Dictionary):
		_drag_preview_active = false
		return false
	var d: Dictionary = data
	if not d.has("item"):
		_drag_preview_active = false
		return false

	var item: Dictionary = d["item"]
	var rotated: bool = bool(d.get("rotated", false))
	var sz: Vector2i = _ItemData.effective_size(_ItemData.get_grid_size(item), rotated)
	var cell := _cell_from_local(at_position)
	var ignore_uid := str(d.get("uid", "")) if d.get("source_container", null) == _container else ""

	# Sync drag preview rotation if changed via R/RMB mid-drag
	var pnode: Variant = d.get("preview_node", null)
	if pnode != null and is_instance_valid(pnode) and pnode.has_method("sync_rotation"):
		pnode.call("sync_rotation", rotated, _cell_px, _gap_px)

	_last_drag_local_pos = at_position
	_drag_preview_active = true
	_drag_preview_pos = cell
	_drag_preview_size = sz

	if not _container.can_accept_item(item):
		_drag_preview_state = 0
		queue_redraw()
		return false

	if _container.can_place_at(item, cell, rotated, ignore_uid):
		_drag_preview_state = 1
		queue_redraw()
		return true

	var overlaps := _container.get_overlapping_uids(item, cell, rotated, ignore_uid)
	if overlaps.size() == 1 and not _container.is_locked(overlaps[0]):
		_drag_preview_state = 2
		queue_redraw()
		return true

	_drag_preview_state = 0
	queue_redraw()
	return false


func _drop_data(at_position: Vector2, data: Variant) -> void:
	_drag_preview_active = false
	if _inventory == null or _container == null or not (data is Dictionary):
		queue_redraw()
		return
	var d: Dictionary = data
	var src: _Container = d.get("source_container", null) as _Container
	var uid := str(d.get("uid", ""))
	var rotated: bool = bool(d.get("rotated", false))
	var cell := _cell_from_local(at_position)

	var res := _inventory.drop_or_swap_item(src, uid, _container, cell, rotated)
	if bool(res.get("ok", false)):
		interaction_feedback.emit(&"snap")
	else:
		_trigger_refusal_shake()
		interaction_feedback.emit(&"invalid")
	queue_redraw()


func _make_drag_preview(item: Dictionary, rotated: bool) -> Control:
	var preview := _GridDragPreview.new()
	preview.item = item.duplicate(true)
	preview.rotated = rotated
	preview.sync_rotation(rotated, _cell_px, _gap_px)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return preview


func _trigger_refusal_shake() -> void:
	if not is_inside_tree():
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	var base_x := position.x
	_shake_tween = create_tween()
	_shake_tween.tween_property(self, "position:x", base_x - 4.0, 0.04)
	_shake_tween.tween_property(self, "position:x", base_x + 4.0, 0.05)
	_shake_tween.tween_property(self, "position:x", base_x - 2.0, 0.04)
	_shake_tween.tween_property(self, "position:x", base_x, 0.04)


func _draw() -> void:
	if _container == null:
		return

	var cols := maxi(1, _container.grid_size.x)
	var rows := maxi(1, _container.grid_size.y)

	# 1. Recessed tray backing + empty cell wells
	var grid_w_px := float(cols) * _cell_px + float(maxi(0, cols - 1)) * _gap_px + 4.0
	var grid_h_px := float(rows) * _cell_px + float(maxi(0, rows - 1)) * _gap_px + 4.0
	draw_rect(Rect2(Vector2.ZERO, Vector2(grid_w_px, grid_h_px)), Color(0.055, 0.062, 0.076, 0.94), true)
	for y: int in range(rows):
		for x: int in range(cols):
			var r := _rect_for_grid(Vector2i(x, y), Vector2i.ONE)
			draw_rect(r, Color(0.088, 0.098, 0.118, 0.92), true)
			# Crisp 1px top inner shadow & subtle bottom catchlight
			draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1.0), Color(0.0, 0.0, 0.0, 0.42), true)
			draw_rect(Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1.0), Color(1.0, 1.0, 1.0, 0.04), true)
			draw_rect(r, Color(1.0, 1.0, 1.0, 0.065), false, 1.0)

	# 2. Occupied item footprints: icon-first silhouettes, zero text inside cells
	for p in _container.get_placements():
		var uid := str(p["uid"])
		var pos: Vector2i = p["pos"]
		var sz: Vector2i = p["size"]
		var item: Dictionary = p["item"]
		var rotated: bool = bool(p.get("rotated", false))
		var is_hover := (uid == _hover_uid)
		var is_pinned := bool(p.get("pinned", false))
		var is_locked := bool(p.get("locked", false))
		var r := _rect_for_grid(pos, sz).grow(-1.0)

		var cat_col := _Glyphs.get_category_tint(item)
		var fill := Color(0.105, 0.120, 0.148, 0.95).lerp(cat_col, 0.24 if is_hover else 0.15)
		var border := Color(cat_col, 0.90 if is_hover else 0.44)
		draw_rect(r, fill, true)
		draw_rect(r, border, false, 1.5 if is_hover else 1.0)

		# Crisp 1px top highlight edge
		var hi := cat_col.lightened(0.45)
		hi.a = 0.56 if is_hover else 0.30
		draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, r.size.x - 2.0, 1.0), hi, true)

		# Proportional rotated item silhouette (zero text!)
		_Glyphs.draw_item_glyph(self, r.grow(-5.0), item, 2 if is_hover else 1, rotated)

		# Screen-space corner badges only (Top-Right gold pin dot, Bottom-Right padlock)
		if is_pinned:
			var pc := Vector2(r.end.x - 6.0, r.position.y + 6.0)
			draw_circle(pc, 4.0, Color(0.05, 0.06, 0.08, 0.85))
			draw_circle(pc, 2.4, Color(0.95, 0.78, 0.42, 0.96))
		if is_locked:
			var lb := Vector2(r.end.x - 11.0, r.end.y - 11.0)
			draw_rect(Rect2(lb - Vector2(1.0, 1.0), Vector2(10.0, 11.0)), Color(0.05, 0.06, 0.08, 0.78), true)
			draw_arc(lb + Vector2(4.0, 3.5), 2.4, PI, TAU, 10, Color(0.86, 0.88, 0.92, 0.94), 1.25, true)
			draw_rect(Rect2(lb + Vector2(1.0, 3.5), Vector2(6.0, 5.0)), Color(0.86, 0.88, 0.92, 0.94), true)

	# 3. Colorblind-safe multi-channel drag preview overlay
	if _drag_preview_active:
		var pr := _rect_for_grid(_drag_preview_pos, _drag_preview_size)
		if _drag_preview_state == 1:
			draw_rect(pr, Color(0.24, 0.78, 0.46, 0.28), true)
			draw_rect(pr, Color(0.32, 0.90, 0.56, 0.92), false, 2.0)
		elif _drag_preview_state == 2:
			draw_rect(pr, Color(0.92, 0.68, 0.20, 0.28), true)
			draw_rect(pr, Color(0.98, 0.78, 0.30, 0.95), false, 2.0)
			draw_rect(pr.grow(-4.0), Color(0.98, 0.78, 0.30, 0.75), false, 1.0)
		else:
			draw_rect(pr, Color(0.86, 0.22, 0.24, 0.30), true)
			draw_rect(pr, Color(0.95, 0.32, 0.34, 0.92), false, 2.0)
			var step := 10.0
			var d := 0.0
			while d < pr.size.x + pr.size.y:
				var p1 := Vector2(pr.position.x + maxf(0.0, d - pr.size.y), pr.position.y + minf(d, pr.size.y))
				var p2 := Vector2(pr.position.x + minf(d, pr.size.x), pr.position.y + maxf(0.0, d - pr.size.x))
				draw_line(p1, p2, Color(0.95, 0.36, 0.36, 0.55), 1.0)
				d += step


class _GridDragPreview extends Control:
	var item: Dictionary = {}
	var rotated: bool = false

	func sync_rotation(p_rot: bool, cell_px: float, gap_px: float) -> void:
		rotated = p_rot
		var sz: Vector2i = _ItemData.effective_size(_ItemData.get_grid_size(item), rotated)
		var w := float(sz.x) * cell_px + float(maxi(0, sz.x - 1)) * gap_px
		var h := float(sz.y) * cell_px + float(maxi(0, sz.y - 1)) * gap_px
		custom_minimum_size = Vector2(w, h)
		size = custom_minimum_size
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var cat := _Glyphs.get_category_tint(item)
		draw_rect(r, Color(0.09, 0.10, 0.13, 0.88).lerp(cat, 0.20), true)
		draw_rect(r, Color(cat, 0.92), false, 1.8)
		_Glyphs.draw_item_glyph(self, r.grow(-5.0), item, 2, rotated)
