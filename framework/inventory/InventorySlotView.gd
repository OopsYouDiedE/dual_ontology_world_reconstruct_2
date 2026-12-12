class_name InventorySlotView
extends Control
## Wordless, icon-first custom _draw() slot widget for fixed slots (Right Main Hand,
## Left Off Hand, and Strap quick-select slots) inside the open inventory menu.
##
## Features:
##   - Zero verbose text labels or "(2x3)" size suffixes
##   - Subtle corner hotkey pip (1/2/3) for strap slots; double brass rim for Main Hand
##   - Full Godot 4 drag-and-drop (_get_drag_data / _can_drop_data / _drop_data)
##   - Hover inspection signal + left-click quick action

const UiTheme := preload("res://framework/ui/UiTheme.gd")
const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const _Container := preload("res://framework/inventory/InventoryContainer.gd")
const _SlotInventory := preload("res://framework/inventory/SlotInventory.gd")
const _Glyphs := preload("res://framework/inventory/InventoryGlyphDrawer.gd")

signal slot_hovered(container: _Container, placement: Dictionary)
signal slot_clicked(slot_id: StringName, slot_index: int)
signal slot_right_clicked(container: _Container, placement: Dictionary, slot_id: StringName, slot_index: int)
signal slot_double_clicked(container: _Container, placement: Dictionary, slot_id: StringName, slot_index: int)
signal interaction_feedback(kind: StringName)

var _inventory: _SlotInventory = null
var _container: _Container = null
var _slot_id: StringName = &""
var _slot_index: int = 0
var _tier: int = 0 # 2 = Main Hand, 1 = Off Hand, 0 = Strap quick slot
var _hotkey_num: int = 0
var _font: Font = null
var _hovered: bool = false
var _drag_valid: int = 0 # 0 = none, 1 = valid empty, 2 = valid swap, -1 = invalid
var _flash_alpha: float = 0.0
var _flash_tween: Tween = null
var _lmb_press_active: bool = false
var _lmb_press_pos: Vector2 = Vector2.ZERO
var _rmb_press_active: bool = false
var _rmb_press_pos: Vector2 = Vector2.ZERO


func setup(
	inv: _SlotInventory,
	container: _Container,
	slot_id: StringName,
	slot_index: int,
	slot_px: float,
	tier: int,
	hotkey_num: int,
	font: Font
) -> void:
	_inventory = inv
	_container = container
	_slot_id = slot_id
	_slot_index = slot_index
	_tier = tier
	_hotkey_num = hotkey_num
	_font = font
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(slot_px, slot_px)
	size = custom_minimum_size
	queue_redraw()


func flash() -> void:
	_flash_alpha = 1.0
	queue_redraw()
	if not is_inside_tree():
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash, 1.0, 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_flash(v: float) -> void:
	_flash_alpha = v
	queue_redraw()


func _get_placement() -> Dictionary:
	if _container == null:
		return {}
	return _container.get_placement_in_slot(_slot_index)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if not _hovered:
			_hovered = true
			slot_hovered.emit(_container, _get_placement())
			queue_redraw()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mb.double_click:
					var dp := _get_placement()
					if not dp.is_empty():
						slot_double_clicked.emit(_container, dp, _slot_id, _slot_index)
						accept_event()
						return
				if mb.ctrl_pressed and _inventory != null and _container != null:
					var p := _get_placement()
					if not p.is_empty():
						var moved := _inventory.quick_transfer(_container, str(p["uid"]))
						interaction_feedback.emit(&"snap" if not moved.is_empty() else &"invalid")
						accept_event()
						return
				_lmb_press_active = true
				_lmb_press_pos = mb.position
			else:
				var was_click := _lmb_press_active
				_lmb_press_active = false
				var dragging := get_viewport() != null and get_viewport().gui_is_dragging()
				if was_click and not dragging and mb.position.distance_to(_lmb_press_pos) <= 6.0:
					slot_clicked.emit(_slot_id, _slot_index)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_rmb_press_active = true
				_rmb_press_pos = mb.position
			else:
				var was_rmb := _rmb_press_active
				_rmb_press_active = false
				var dragging := get_viewport() != null and get_viewport().gui_is_dragging()
				if was_rmb and not dragging and mb.position.distance_to(_rmb_press_pos) <= 6.0:
					var p := _get_placement()
					if not p.is_empty():
						slot_right_clicked.emit(_container, p, _slot_id, _slot_index)
						accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hovered = false
		_drag_valid = 0
		_lmb_press_active = false
		_rmb_press_active = false
		slot_hovered.emit(_container, {})
		queue_redraw()
	elif what == NOTIFICATION_DRAG_END:
		_drag_valid = 0
		_lmb_press_active = false
		_rmb_press_active = false
		queue_redraw()


func _get_drag_data(_at_position: Vector2) -> Variant:
	_lmb_press_active = false
	if _container == null:
		return null
	var p := _get_placement()
	if p.is_empty() or bool(p.get("locked", false)):
		return null
	var item: Dictionary = p["item"]
	var preview := _make_icon_preview(item)
	set_drag_preview(preview)
	interaction_feedback.emit(&"pickup")
	return {
		"source_container": _container,
		"uid": str(p["uid"]),
		"item": item.duplicate(true),
		"rotated": false,
		"source_slot_index": _slot_index,
		"preview_node": preview,
	}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if _container == null or not (data is Dictionary):
		_drag_valid = 0
		return false
	var d: Dictionary = data
	if not d.has("item"):
		_drag_valid = 0
		return false
	var state := 0
	var src: _Container = d.get("source_container", null) as _Container
	var uid := str(d.get("uid", ""))
	if _inventory != null and src != null and not uid.is_empty():
		state = _inventory.can_drop_or_swap(src, uid, _container, Vector2i(_slot_index, 0), false)
	else:
		state = 1 if _container.can_accept_item(d["item"] as Dictionary) else 0
	_drag_valid = state if state > 0 else -1
	queue_redraw()
	return state > 0


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	_drag_valid = 0
	if _inventory == null or _container == null or not (data is Dictionary):
		queue_redraw()
		return
	var d: Dictionary = data
	var src: _Container = d.get("source_container", null) as _Container
	var uid := str(d.get("uid", ""))
	if src == null or uid.is_empty():
		queue_redraw()
		return
	if src == _container and int(d.get("source_slot_index", -1)) == _slot_index:
		queue_redraw()
		return

	var res := _inventory.drop_or_swap_item(src, uid, _container, Vector2i(_slot_index, 0), false)
	if bool(res.get("ok", false)):
		interaction_feedback.emit(&"snap")
	else:
		interaction_feedback.emit(&"invalid")
	queue_redraw()


func _make_icon_preview(item: Dictionary) -> Control:
	var box := _DragGlyphPreview.new()
	box.item = item.duplicate(true)
	box.custom_minimum_size = Vector2(44.0, 44.0)
	box.size = box.custom_minimum_size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var p := _get_placement()
	var item: Dictionary = p.get("item", {}) if not p.is_empty() else {}
	var occupied := not item.is_empty()

	# Recessed dark cell base
	draw_rect(r, Color(0.065, 0.072, 0.088, 0.92), true)
	var inner := r.grow(-1.0)
	var cat_col := _Glyphs.get_category_tint(item) if occupied else UiTheme.ACCENT_SOFT
	var fill := Color(0.095, 0.105, 0.125, 0.94).lerp(cat_col, 0.18 if occupied else 0.0)
	if _hovered:
		fill = fill.lightened(0.08)
	if _flash_alpha > 0.01:
		fill = fill.lerp(Color(0.32, 0.24, 0.12, 0.96), _flash_alpha * 0.65)
	draw_rect(inner, fill, true)

	# Crisp 1px top inner shadow (empty) or top highlight (occupied)
	if occupied:
		var hi := cat_col.lightened(0.42)
		hi.a = 0.50 if _hovered else 0.30
		draw_rect(Rect2(inner.position.x + 1.0, inner.position.y + 1.0, inner.size.x - 2.0, 1.0), hi, true)
	else:
		draw_rect(Rect2(inner.position.x, inner.position.y, inner.size.x, 1.0), Color(0.0, 0.0, 0.0, 0.45), true)

	# Outer border hierarchy: Main Hand (tier 2) > Off Hand (tier 1) > Strap (tier 0)
	var border_col := Color(UiTheme.TEXT_MUTED, 0.32)
	var border_w := 1.0
	if _drag_valid == 1:
		border_col = Color(0.32, 0.88, 0.54, 0.95)
		border_w = 2.0
	elif _drag_valid == 2:
		border_col = Color(0.98, 0.78, 0.30, 0.95)
		border_w = 2.0
	elif _drag_valid < 0:
		border_col = Color(0.92, 0.30, 0.32, 0.95)
		border_w = 2.0
	elif _tier == 2:
		border_col = Color(UiTheme.ACCENT, 0.92 if (occupied or _hovered) else 0.62)
		border_w = 2.0
	elif _tier == 1:
		border_col = Color(UiTheme.ACCENT_SOFT, 0.78 if (occupied or _hovered) else 0.46)
		border_w = 1.5
	else:
		border_col = Color(cat_col, 0.62 if (occupied or _hovered) else 0.32)
		border_w = 1.0
	draw_rect(r, border_col, false, border_w)

	if _tier == 2:
		draw_rect(r.grow(-4.0), Color(UiTheme.ACCENT, 0.26 if occupied else 0.14), false, 1.0)

	if occupied:
		_Glyphs.draw_item_glyph(self, r.grow(-6.0), item, _tier, false)

	# Tiny screen-space corner hotkey pip (1/2/3) for strap slots only
	if _hotkey_num > 0 and _font != null:
		var pip := Rect2(Vector2(3.0, 3.0), Vector2(13.0, 13.0))
		draw_rect(pip, Color(0.04, 0.05, 0.07, 0.86), true)
		draw_rect(pip, Color(UiTheme.ACCENT_SOFT, 0.42), false, 1.0)
		draw_string(_font, Vector2(pip.position.x, pip.position.y + 10.5), str(_hotkey_num), HORIZONTAL_ALIGNMENT_CENTER, pip.size.x, 9, UiTheme.TEXT_MAIN)


class _DragGlyphPreview extends Control:
	var item: Dictionary = {}
	var rotated: bool = false

	func sync_rotation(p_rot: bool, cell_px: float, gap_px: float) -> void:
		rotated = p_rot
		var sz: Vector2i = _ItemData.effective_size(_ItemData.get_grid_size(item), rotated)
		var w := float(sz.x) * cell_px + float(maxi(0, sz.x - 1)) * gap_px
		var h := float(sz.y) * cell_px + float(maxi(0, sz.y - 1)) * gap_px
		custom_minimum_size = Vector2(maxf(44.0, w), maxf(44.0, h))
		size = custom_minimum_size
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.08, 0.09, 0.11, 0.88), true)
		draw_rect(r, Color(UiTheme.ACCENT, 0.88), false, 1.5)
		_Glyphs.draw_item_glyph(self, r.grow(-5.0), item, 2, rotated)
