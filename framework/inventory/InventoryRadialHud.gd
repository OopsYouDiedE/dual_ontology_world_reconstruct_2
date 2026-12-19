class_name InventoryRadialHud
extends Control
## Compact hand and strap shortcuts. Empty slots show their names.
const Palette := preload("res://framework/ui/WhiteboxHudTheme.tres")
const _SlotInventory := preload("res://framework/inventory/SlotInventory.gd")
const _Glyphs := preload("res://framework/inventory/InventoryGlyphDrawer.gd")

signal slot_clicked(slot_id: StringName, slot_index: int)
signal slot_hovered(slot_id: StringName, item: Dictionary)

const DEFAULT_HUD_ALPHA: float = 0.50
const BASE_SLOT_PX: float = 36.0
const RIGHT_HAND_SCALE: float = 2.0   # 72 x 72 px (Main Hand)
const LEFT_HAND_SCALE: float = 1.5    # 54 x 54 px (Off Hand)
const QUICK_SLOT_SCALE: float = 1.0   # 36 x 36 px (Quick-select slots)
const BASE_RING_RADIUS: float = 68.0
const PAD_PX: float = 14.0

var _inventory: _SlotInventory = null
var _right_item: Dictionary = {}
var _left_item: Dictionary = {}
var _quick_items: Array[Dictionary] = []
var _quick_slot_count: int = 0
var _flash_slot_id: StringName = &""
var _flash_alpha: float = 0.0
var _flash_tween: Tween = null
var _hover_slot_id: StringName = &""
var _cached_layout: Dictionary = {}


func _init() -> void:
	name = "InventoryRadialHud"
	mouse_filter = Control.MOUSE_FILTER_PASS
	modulate = Color(1.0, 1.0, 1.0, DEFAULT_HUD_ALPHA)


func setup(inv: _SlotInventory) -> void:
	_inventory = inv
	refresh()


func refresh() -> void:
	_right_item = {}
	_left_item = {}
	_quick_items.clear()
	_quick_slot_count = 0

	if _inventory != null and is_instance_valid(_inventory):
		var right_c := _inventory.get_storage_container(_SlotInventory.SLOT_RIGHT_HAND)
		var left_c := _inventory.get_storage_container(_SlotInventory.SLOT_LEFT_HAND)
		if right_c != null:
			_right_item = right_c.get_item_in_slot(0)
		if left_c != null:
			_left_item = left_c.get_item_in_slot(0)

		var strap_c := _inventory.get_storage_container(_SlotInventory.CONTAINER_STRAP)
		if strap_c != null:
			_quick_slot_count = maxi(0, strap_c.max_items)
			for i: int in range(_quick_slot_count):
				_quick_items.append(strap_c.get_item_in_slot(i))

	_update_bounds()
	queue_redraw()


func flash_slot(slot_id: StringName) -> void:
	_flash_slot_id = slot_id
	_flash_alpha = 1.0
	queue_redraw()
	if not is_inside_tree():
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash_alpha, 1.0, 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_flash_alpha(v: float) -> void:
	_flash_alpha = v
	queue_redraw()


func get_ring_radius() -> float:
	if _quick_slot_count <= 3:
		return BASE_RING_RADIUS
	return BASE_RING_RADIUS + float(_quick_slot_count - 3) * 11.0


func get_slot_rects() -> Dictionary:
	var r := get_ring_radius()
	var left_sz := BASE_SLOT_PX * LEFT_HAND_SCALE
	var right_sz := BASE_SLOT_PX * RIGHT_HAND_SCALE
	var quick_sz := BASE_SLOT_PX * QUICK_SLOT_SCALE

	var cx := PAD_PX + r + left_sz * 0.5
	var cy := PAD_PX + r + right_sz * 0.5
	var center := Vector2(cx, cy)

	var rects: Dictionary = {}
	var left_center := center + Vector2(-r, 0.0)
	rects[_SlotInventory.SLOT_LEFT_HAND] = Rect2(left_center - Vector2.ONE * (left_sz * 0.5), Vector2.ONE * left_sz)

	var right_center := center + Vector2(0.0, -r)
	rects[_SlotInventory.SLOT_RIGHT_HAND] = Rect2(right_center - Vector2.ONE * (right_sz * 0.5), Vector2.ONE * right_sz)

	var angles := _compute_quick_angles(_quick_slot_count)
	for i: int in range(angles.size()):
		var ang := angles[i]
		var q_center := center + Vector2(cos(ang), sin(ang)) * r
		var sid := StringName("strap_%d" % i)
		rects[sid] = Rect2(q_center - Vector2.ONE * (quick_sz * 0.5), Vector2.ONE * quick_sz)

	return {
		"center": center,
		"radius": r,
		"rects": rects,
	}


func _compute_quick_angles(count: int) -> Array[float]:
	var result: Array[float] = []
	if count <= 0:
		return result
	if count == 1:
		result.append(deg_to_rad(32.0))
		return result
	var start_deg := -12.0 if count <= 3 else -20.0
	var end_deg := 76.0 if count <= 3 else 96.0
	for i: int in range(count):
		var t := float(i) / float(count - 1)
		result.append(deg_to_rad(lerpf(start_deg, end_deg, t)))
	return result


func _update_bounds() -> void:
	_cached_layout = get_slot_rects()
	var layout := _cached_layout
	var rects: Dictionary = layout["rects"]
	var max_x := 0.0
	var max_y := 0.0
	for rect_v in rects.values():
		var rc: Rect2 = rect_v
		max_x = maxf(max_x, rc.end.x)
		max_y = maxf(max_y, rc.end.y)
	var target_size := Vector2(max_x + PAD_PX, max_y + PAD_PX)
	custom_minimum_size = target_size
	if anchor_top >= 0.99 and anchor_bottom >= 0.99:
		offset_right = offset_left + target_size.x
		offset_top = offset_bottom - target_size.y
	size = target_size


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var hit := _hit_test(mm.position)
		if hit != _hover_slot_id:
			_hover_slot_id = hit
			slot_hovered.emit(hit, _get_item_for_slot(hit))
			queue_redraw()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var hit := _hit_test(mb.position)
			if hit != &"":
				var idx := -1
				var s := String(hit)
				if s.begins_with("strap_"):
					idx = int(s.get_slice("_", 1))
				slot_clicked.emit(hit, idx)
				accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		if _hover_slot_id != &"":
			_hover_slot_id = &""
			slot_hovered.emit(&"", {})
			queue_redraw()


func _hit_test(pos: Vector2) -> StringName:
	var layout := _cached_layout if not _cached_layout.is_empty() else get_slot_rects()
	var rects: Dictionary = layout["rects"]
	for sid in rects.keys():
		var rc: Rect2 = rects[sid]
		if pos.distance_to(rc.get_center()) <= rc.size.x * 0.52:
			return sid
	return &""


func _get_item_for_slot(slot_id: StringName) -> Dictionary:
	if slot_id == _SlotInventory.SLOT_RIGHT_HAND:
		return _right_item
	if slot_id == _SlotInventory.SLOT_LEFT_HAND:
		return _left_item
	var s := String(slot_id)
	if s.begins_with("strap_"):
		var idx := int(s.get_slice("_", 1))
		if idx >= 0 and idx < _quick_items.size():
			return _quick_items[idx]
	return {}


func _draw() -> void:
	var layout := _cached_layout if not _cached_layout.is_empty() else get_slot_rects()
	var slots: Dictionary = layout.rects
	draw_arc(layout.center, layout.radius, PI, PI * 1.5, 28, Palette.background, 4, true)
	for id in slots:
		var r: Rect2 = slots[id]
		var item := _get_item_for_slot(id)
		var tier := 2 if id == _SlotInventory.SLOT_RIGHT_HAND else (1 if id == _SlotInventory.SLOT_LEFT_HAND else 0)
		var rim := Palette.accent if tier == 2 else Palette.muted
		if id == _hover_slot_id:
			rim = Palette.mint
		var bg := Palette.well.lerp(Palette.accent, _flash_alpha if id == _flash_slot_id else 0.0)
		draw_circle(r.get_center(), r.size.x * 0.5, bg)
		draw_arc(r.get_center(), r.size.x * 0.5 - 2, 0, TAU, 48, rim, 2, true)
		if not item.is_empty():
			_Glyphs.draw_item_glyph(self, r.grow(-r.size.x * 0.21), item, tier, false)
		var caption := "主手" if tier == 2 else ("副手" if tier == 1 else str(int(String(id).get_slice("_", 1)) + 1))
		if item.is_empty() or tier == 0:
			var pos := r.position + Vector2(0, r.size.y * 0.5 + 5) if item.is_empty() else r.position + Vector2(0, -2)
			draw_string(Palette.font, pos, caption, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Palette.text)
