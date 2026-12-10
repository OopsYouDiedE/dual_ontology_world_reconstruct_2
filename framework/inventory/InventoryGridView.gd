class_name InventoryGridView
extends Control
## Single-Control custom _draw() renderer & interactive drag-and-drop surface for
## any 2D grid InventoryContainer (Pocket 1x2, Backpack WxH, Crate/Drawer WxH).
##
## Eliminates per-cell PanelContainer node churn while providing:
##   - Native Godot 4 _get_drag_data / _can_drop_data / _drop_data
##   - Live R / RMB 90-degree rotation while dragging
##   - Colorblind-safe multi-channel drop preview (solid+check valid, amber swap, crimson+hatch invalid)
##   - Ctrl+LMB quick-transfer, Alt+LMB quick-equip, P pin, L lock
##   - Safe refusal horizontal shake tween on invalid drop

const UiTheme := preload("res://framework/ui/UiTheme.gd")
const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const _Container := preload("res://framework/inventory/InventoryContainer.gd")
const _SlotInventory := preload("res://framework/inventory/SlotInventory.gd")

signal item_hovered(container: _Container, placement: Dictionary)
signal interaction_feedback(kind: StringName)

var _inventory: _SlotInventory = null
var _container: _Container = null
var _font: Font = null
var _cell_px: float = 38.0
var _gap_px: float = 3.0

var _hover_cell: Vector2i = Vector2i(-1, -1)
var _hover_uid: String = ""
var _drag_preview_cell: Vector2i = Vector2i(-1, -1)
var _drag_preview_size: Vector2i = Vector2i.ZERO
var _drag_preview_state: int = 0 # 0=none, 1=valid, 2=swap, 3=invalid
var _shake_offset_x: float = 0.0
var _shake_tween: Tween = null


func setup(inv: _SlotInventory, container: _Container, font: Font, cell_px: float = 38.0, gap_px: float = 3.0) -> void:
	_inventory = inv
	_container = container
	_font = font
	_cell_px = cell_px
	_gap_px = gap_px
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_update_min_size()
	queue_redraw()


func set_container(container: _Container) -> void:
	_container = container
	_update_min_size()
	queue_redraw()


func _update_min_size() -> void:
	if _container == null:
		custom_minimum_size = Vector2.ZERO
		return
	var cols := maxi(_container.grid_size.x, 1)
	var rows := maxi(_container.grid_size.y, 1)
	custom_minimum_size = Vector2(
		float(cols) * _cell_px + float(cols - 1) * _gap_px,
		float(rows) * _cell_px + float(rows - 1) * _gap_px
	)


func _cell_from_local(local_pos: Vector2) -> Vector2i:
	if _container == null:
		return Vector2i(-1, -1)
	var step := _cell_px + _gap_px
	var cx := int(floor(local_pos.x / step))
	var cy := int(floor(local_pos.y / step))
	if cx < 0 or cy < 0 or cx >= _container.grid_size.x or cy >= _container.grid_size.y:
		return Vector2i(-1, -1)
	return Vector2i(cx, cy)


func _rect_for_footprint(pos: Vector2i, sz: Vector2i) -> Rect2:
	var step := _cell_px + _gap_px
	return Rect2(
		Vector2(float(pos.x) * step + _shake_offset_x, float(pos.y) * step),
		Vector2(float(sz.x) * _cell_px + float(sz.x - 1) * _gap_px, float(sz.y) * _cell_px + float(sz.y - 1) * _gap_px)
	)


func _gui_input(event: InputEvent) -> void:
	if _container == null or _inventory == null:
		return

	if event is InputEventMouseMotion:
		var cell := _cell_from_local((event as InputEventMouseMotion).position)
		if cell != _hover_cell:
			_hover_cell = cell
			var p := _container.get_placement_at_cell(cell) if cell.x >= 0 else {}
			_hover_uid = str(p.get("uid", ""))
			item_hovered.emit(_container, p)
			queue_redraw()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var cell := _cell_from_local(mb.position)
			var p := _container.get_placement_at_cell(cell) if cell.x >= 0 else {}
			if p.is_empty():
				return
			var uid := str(p["uid"])
			if mb.ctrl_pressed:
				var moved := _inventory.quick_transfer(_container, uid)
				interaction_feedback.emit(&"snap" if not moved.is_empty() else &"invalid")
				if moved.is_empty():
					_play_refusal_shake()
				accept_event()
				return
			if mb.alt_pressed:
				var eq := _inventory.quick_equip_hand(_container, uid)
				interaction_feedback.emit(&"snap" if not eq.is_empty() else &"invalid")
				if eq.is_empty():
					_play_refusal_shake()
				accept_event()
				return

	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and not _hover_uid.is_empty():
			if ke.keycode == KEY_P:
				_inventory.toggle_pin(_container, _hover_uid)
				interaction_feedback.emit(&"click")
				accept_event()
			elif ke.keycode == KEY_L:
				_inventory.toggle_lock(_container, _hover_uid)
				interaction_feedback.emit(&"click")
				accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_cell = Vector2i(-1, -1)
		_hover_uid = ""
		_drag_preview_state = 0
		queue_redraw()
	elif what == NOTIFICATION_DRAG_END:
		_drag_preview_state = 0
		queue_redraw()


func _get_drag_data(at_position: Vector2) -> Variant:
	if _container == null or _inventory == null:
		return null
	var cell := _hover_cell if at_position == Vector2.INF else _cell_from_local(at_position)
	if cell.x < 0:
		return null
	var p := _container.get_placement_at_cell(cell)
	if p.is_empty():
		return null

	var payload := {
		"source_container": _container,
		"uid": str(p["uid"]),
		"item": p["item"],
		"base_size": p["base_size"],
		"rotated": bool(p["rotated"]),
		"origin_pos": p["pos"],
	}
	set_drag_preview(_make_drag_preview(payload))
	interaction_feedback.emit(&"pickup")
	return payload


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if _container == null or not (data is Dictionary):
		_drag_preview_state = 0
		return false
	var payload: Dictionary = data
	if not payload.has("item") or not payload.has("source_container"):
		_drag_preview_state = 0
		return false

	var cell := _hover_cell if at_position == Vector2.INF else _cell_from_local(at_position)
	if cell.x < 0:
		_drag_preview_state = 0
		queue_redraw()
		return false

	var item: Dictionary = payload["item"]
	var rot := bool(payload.get("rotated", false))
	var src_c: _Container = payload["source_container"] as _Container
	var ignore_uid := str(payload["uid"]) if src_c == _container else ""
	var eff := _ItemData.effective_size(_ItemData.get_grid_size(item), rot)
	_drag_preview_cell = cell
	_drag_preview_size = eff

	var overlaps := _container.get_overlapping_uids(item, cell, rot, ignore_uid)
	if overlaps.is_empty():
		_drag_preview_state = 1 # Valid
		queue_redraw()
		return true
	if overlaps.size() == 1 and overlaps[0] != "__OOB__" and not _container.is_locked(overlaps[0]):
		_drag_preview_state = 2 # 1-for-1 Hot-Swap
		queue_redraw()
		return true

	_drag_preview_state = 3 # Invalid
	queue_redraw()
	return false


func _drop_data(at_position: Vector2, data: Variant) -> void:
	_drag_preview_state = 0
	if _container == null or _inventory == null or not (data is Dictionary):
		queue_redraw()
		return
	var payload: Dictionary = data
	var cell := _hover_cell if at_position == Vector2.INF else _cell_from_local(at_position)
	var src_c: _Container = payload.get("source_container", null) as _Container
	var uid := str(payload.get("uid", ""))
	var rot := bool(payload.get("rotated", false))

	var res := _inventory.drop_or_swap_item(src_c, uid, _container, cell, rot)
	if bool(res.get("ok", false)):
		interaction_feedback.emit(&"snap")
	else:
		interaction_feedback.emit(&"invalid")
		_play_refusal_shake()
	queue_redraw()


func _make_drag_preview(payload: Dictionary) -> Control:
	var item: Dictionary = payload["item"]
	var eff := _ItemData.effective_size(_ItemData.get_grid_size(item), bool(payload.get("rotated", false)))
	var preview := PanelContainer.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.custom_minimum_size = Vector2(
		float(eff.x) * _cell_px + float(eff.x - 1) * _gap_px,
		float(eff.y) * _cell_px + float(eff.y - 1) * _gap_px
	)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.20, 0.15, 0.08, 0.88)
	sb.border_color = UiTheme.ACCENT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	preview.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = "%s\n%s" % [_ItemData.get_display_name(item), _ItemData.format_grid_size(eff)]
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font != null:
		UiTheme.style_label(lbl, _font, 11, UiTheme.TEXT_MAIN, 2)
	preview.add_child(lbl)
	return preview


func _play_refusal_shake() -> void:
	if not is_inside_tree():
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_offset_x = 0.0
	_shake_tween = create_tween()
	_shake_tween.tween_method(_set_shake_x, 0.0, -5.0, 0.035)
	_shake_tween.tween_method(_set_shake_x, -5.0, 5.0, 0.05)
	_shake_tween.tween_method(_set_shake_x, 5.0, -3.0, 0.04)
	_shake_tween.tween_method(_set_shake_x, -3.0, 0.0, 0.035)


func _set_shake_x(val: float) -> void:
	_shake_offset_x = val
	queue_redraw()


func _exit_tree() -> void:
	_shake_offset_x = 0.0


func _draw() -> void:
	if _container == null:
		return
	var cols := maxi(_container.grid_size.x, 1)
	var rows := maxi(_container.grid_size.y, 1)
	var empty_bg := Color(0.035, 0.030, 0.026, 0.72)
	var empty_border := Color(UiTheme.TEXT_MUTED, 0.28)

	# 1. Background cells
	for y: int in range(rows):
		for x: int in range(cols):
			var r := _rect_for_footprint(Vector2i(x, y), Vector2i(1, 1))
			draw_rect(r, empty_bg, true)
			draw_rect(r.grow(-0.5), empty_border, false, 1.0)

	# 2. Placed items spanning exact W x H footprint
	for p in _container.get_placements():
		var uid := str(p["uid"])
		var pos: Vector2i = p["pos"]
		var sz: Vector2i = p["size"]
		var item: Dictionary = p["item"]
		var pinned := bool(p.get("pinned", false))
		var locked := bool(p.get("locked", false))
		var is_hovered := (uid == _hover_uid)
		var r := _rect_for_footprint(pos, sz)

		var bg := Color(0.11, 0.09, 0.068, 0.90) if is_hovered else Color(0.085, 0.070, 0.054, 0.88)
		var border := UiTheme.ACCENT if is_hovered else Color(UiTheme.ACCENT, 0.58)
		draw_rect(r, bg, true)
		draw_rect(r.grow(-0.5), border, false, 2.0 if is_hovered else 1.0)

		# Pin / Lock corner markers (shape-paired for colorblind safety)
		if pinned:
			draw_circle(r.position + Vector2(6.0, 6.0), 2.5, UiTheme.ACCENT)
		if locked:
			draw_rect(Rect2(r.end - Vector2(9.0, 9.0), Vector2(5.0, 5.0)), UiTheme.WARN, true)

		if _font != null:
			var label_text := _ItemData.get_display_name(item)
			var font_size := 11 if (sz.x == 1 and sz.y == 1) else 12
			var text_pos := Vector2(r.position.x + 4.0, r.position.y + r.size.y * 0.5 + 3.0)
			if sz.x > 1 or sz.y > 1:
				text_pos.y = r.position.y + r.size.y * 0.45 + 2.0
			draw_string(_font, text_pos, label_text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, font_size, UiTheme.TEXT_MAIN)
			if sz.x > 1 or sz.y > 1:
				var dim_text := _ItemData.format_grid_size(sz)
				draw_string(_font, Vector2(r.position.x + 4.0, r.end.y - 6.0), dim_text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, 10, UiTheme.ACCENT_SOFT)

	# 3. Colorblind-safe multi-channel drag preview overlay
	if _drag_preview_state > 0 and _drag_preview_cell.x >= 0:
		var pr := _rect_for_footprint(_drag_preview_cell, _drag_preview_size)
		if _drag_preview_state == 1:
			draw_rect(pr, Color(0.24, 0.62, 0.36, 0.28), true)
			draw_rect(pr.grow(-1.0), Color(0.45, 0.90, 0.56, 0.95), false, 2.0)
		elif _drag_preview_state == 2:
			draw_rect(pr, Color(0.85, 0.62, 0.18, 0.28), true)
			draw_rect(pr.grow(-1.0), Color(0.98, 0.78, 0.30, 0.95), false, 2.0)
			draw_rect(pr.grow(-4.0), Color(0.98, 0.78, 0.30, 0.65), false, 1.0)
		else:
			draw_rect(pr, Color(0.76, 0.20, 0.20, 0.32), true)
			draw_rect(pr.grow(-1.0), UiTheme.DANGER, false, 2.0)
			# Diagonal hatch lines so invalid placement never relies on red color alone
			var step := 10.0
			var span := pr.size.x + pr.size.y
			var d := 0.0
			while d < span:
				var p1 := Vector2(pr.position.x + minf(d, pr.size.x), pr.position.y + maxf(0.0, d - pr.size.x))
				var p2 := Vector2(pr.position.x + maxf(0.0, d - pr.size.y), pr.position.y + minf(d, pr.size.y))
				draw_line(p1, p2, Color(UiTheme.DANGER, 0.72), 1.2)
				d += step
