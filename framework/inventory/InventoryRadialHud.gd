class_name InventoryRadialHud
extends Control
## Wordless, 50%-opacity bottom-left radial hand & quick-select HUD.
##
## Geometry on an imaginary ring of radius R centered at C:
##   - Right Hand (Main Hand):  -X position (C + (-R, 0)), size = 2.0x base slot
##   - Left Hand  (Off Hand):   -Y position (C + (0, -R)), size = 1.5x base slot
##   - Quick-Select slots (0, 1, 3, or N from equipped strap):
##       Distributed evenly along the trailing/back arc (+X -> +Y) of the ring,
##       size = 1.0x base slot. Hidden completely when no strap is equipped (0 slots).
##
## Zero text labels or explanatory sentences: visual hierarchy (2.0x > 1.5x > 1.0x)
## and crisp procedural item silhouettes convey everything immediately.

const UiTheme := preload("res://framework/ui/UiTheme.gd")
const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const _Container := preload("res://framework/inventory/InventoryContainer.gd")
const _SlotInventory := preload("res://framework/inventory/SlotInventory.gd")

signal slot_clicked(slot_id: StringName, slot_index: int)
signal slot_hovered(slot_id: StringName, item: Dictionary)

const BASE_SLOT_PX: float = 36.0
const RIGHT_HAND_SCALE: float = 2.0   # 72 x 72 px (Main Hand)
const LEFT_HAND_SCALE: float = 1.5    # 54 x 54 px (Off Hand)
const QUICK_SLOT_SCALE: float = 1.0   # 36 x 36 px (Quick-select slots)
const BASE_RING_RADIUS: float = 68.0
const PAD_PX: float = 12.0

var _inventory: _SlotInventory = null
var _right_item: Dictionary = {}
var _left_item: Dictionary = {}
var _quick_items: Array[Dictionary] = []
var _quick_slot_count: int = 0
var _active_quick_index: int = -1
var _flash_slot_id: StringName = &""
var _flash_alpha: float = 0.0
var _flash_tween: Tween = null
var _hover_slot_id: StringName = &""


func _init() -> void:
	name = "InventoryRadialHud"
	mouse_filter = Control.MOUSE_FILTER_PASS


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
	var right_sz := BASE_SLOT_PX * RIGHT_HAND_SCALE
	var left_sz := BASE_SLOT_PX * LEFT_HAND_SCALE
	var quick_sz := BASE_SLOT_PX * QUICK_SLOT_SCALE

	var cx := PAD_PX + r + right_sz * 0.5
	var cy := PAD_PX + r + left_sz * 0.5
	var center := Vector2(cx, cy)

	var rects: Dictionary = {}
	# Right Hand (Main Hand): -X on the imaginary ring
	var right_center := center + Vector2(-r, 0.0)
	rects[_SlotInventory.SLOT_RIGHT_HAND] = Rect2(right_center - Vector2.ONE * (right_sz * 0.5), Vector2.ONE * right_sz)

	# Left Hand (Off Hand): -Y on the imaginary ring
	var left_center := center + Vector2(0.0, -r)
	rects[_SlotInventory.SLOT_LEFT_HAND] = Rect2(left_center - Vector2.ONE * (left_sz * 0.5), Vector2.ONE * left_sz)

	# Quick-Select slots (0, 1, 3, or N): trailing/back arc (+X -> +Y) of the imaginary ring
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
	var layout := get_slot_rects()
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
	var layout := get_slot_rects()
	var rects: Dictionary = layout["rects"]
	for sid in rects.keys():
		var rc: Rect2 = rects[sid]
		if rc.has_point(pos):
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
	var layout := get_slot_rects()
	var center: Vector2 = layout["center"]
	var r: float = float(layout["radius"])
	var rects: Dictionary = layout["rects"]

	# Subtle imaginary ring guide connecting the orbital layout (zero text)
	var ring_col := Color(UiTheme.ACCENT_SOFT, 0.26)
	if _quick_slot_count > 0:
		draw_arc(center, r, 0.0, TAU, 48, ring_col, 1.35, true)
		draw_circle(center, 2.5, Color(UiTheme.ACCENT_SOFT, 0.30))
	else:
		draw_arc(center, r, PI, PI * 1.5, 24, ring_col, 1.35, true)

	# 1. Quick-select slots along the trailing arc (0, 1, 3, or N)
	for i: int in range(_quick_slot_count):
		var sid := StringName("strap_%d" % i)
		if not rects.has(sid):
			continue
		var rc: Rect2 = rects[sid]
		var item: Dictionary = _quick_items[i] if i < _quick_items.size() else {}
		_draw_slot_box(rc, item, 0, sid)

	# 2. Left Hand (Off Hand, 1.5x) at -Y
	if rects.has(_SlotInventory.SLOT_LEFT_HAND):
		_draw_slot_box(rects[_SlotInventory.SLOT_LEFT_HAND], _left_item, 1, _SlotInventory.SLOT_LEFT_HAND)

	# 3. Right Hand (Main Hand, 2.0x) at -X
	if rects.has(_SlotInventory.SLOT_RIGHT_HAND):
		_draw_slot_box(rects[_SlotInventory.SLOT_RIGHT_HAND], _right_item, 2, _SlotInventory.SLOT_RIGHT_HAND)


## tier: 2 = Right Main Hand (2.0x), 1 = Left Off Hand (1.5x), 0 = Quick-Select (1.0x)
func _draw_slot_box(rect: Rect2, item: Dictionary, tier: int, slot_id: StringName) -> void:
	var occupied := not item.is_empty()
	var hovered := _hover_slot_id == slot_id
	var flash := _flash_alpha if _flash_slot_id == slot_id else 0.0

	var bg: Color
	var border: Color
	var border_w: float = 1.5

	if tier == 2:
		bg = Color(0.11, 0.09, 0.068, 0.92) if occupied else Color(0.055, 0.048, 0.042, 0.84)
		border = Color(UiTheme.ACCENT, 0.95) if occupied else Color(UiTheme.ACCENT_SOFT, 0.72)
		border_w = 2.4
	elif tier == 1:
		bg = Color(0.095, 0.080, 0.064, 0.90) if occupied else Color(0.048, 0.042, 0.038, 0.80)
		border = Color(UiTheme.ACCENT_SOFT, 0.84) if occupied else Color(UiTheme.TEXT_MUTED, 0.55)
		border_w = 1.8
	else:
		bg = Color(0.085, 0.072, 0.058, 0.88) if occupied else Color(0.042, 0.038, 0.034, 0.76)
		border = Color(UiTheme.ACCENT_SOFT, 0.72) if occupied else Color(UiTheme.TEXT_MUTED, 0.44)
		border_w = 1.3

	if hovered:
		bg = bg.lightened(0.12)
		border = UiTheme.ACCENT
	if flash > 0.01:
		bg = bg.lerp(Color(0.32, 0.24, 0.12, 0.96), flash * 0.65)
		border = border.lerp(Color(1.0, 0.90, 0.62, 1.0), flash)

	draw_rect(rect, bg, true)
	draw_rect(rect, border, false, border_w)

	# Subtle double inner corner accent for Main Hand (tier == 2) so hierarchy is unmistakable
	if tier == 2:
		var inner := rect.grow(-4.0)
		draw_rect(inner, Color(UiTheme.ACCENT, 0.30 if occupied else 0.18), false, 1.0)

	if occupied:
		_draw_item_glyph(rect.grow(-6.0), item, tier)


func _draw_item_glyph(area: Rect2, item: Dictionary, tier: int) -> void:
	# Use custom Texture2D icon if provided on the item dictionary
	if item.has("icon") and item["icon"] is Texture2D:
		draw_texture_rect(item["icon"] as Texture2D, area, false)
		return

	var item_id := _ItemData.get_item_id(item).to_lower()
	var cx := area.position.x + area.size.x * 0.5
	var cy := area.position.y + area.size.y * 0.5
	var s := minf(area.size.x, area.size.y) * 0.44
	var stroke := Color(0.95, 0.87, 0.68, 0.95) if tier == 2 else Color(0.90, 0.82, 0.66, 0.90)
	var fill := Color(0.76, 0.60, 0.34, 0.42)
	var lw := clampf(s * 0.14, 1.4, 2.6)

	if item_id.contains("lantern") or item_id.contains("lamp"):
		# Oil lantern silhouette: bail arch + hood + glowing glass chamber + base
		draw_arc(Vector2(cx, cy - s * 0.55), s * 0.38, PI, TAU, 16, stroke, lw, true)
		var body := Rect2(cx - s * 0.38, cy - s * 0.45, s * 0.76, s * 0.88)
		draw_rect(body, Color(0.96, 0.76, 0.32, 0.38), true)
		draw_rect(body, stroke, false, lw)
		draw_circle(Vector2(cx, cy), s * 0.18, Color(1.0, 0.88, 0.52, 0.92))
		draw_rect(Rect2(cx - s * 0.48, cy + s * 0.43, s * 0.96, s * 0.22), stroke, true)
	elif item_id.contains("key"):
		# Brass key silhouette: bow ring + shaft + teeth
		draw_circle(Vector2(cx - s * 0.42, cy), s * 0.34, fill)
		draw_arc(Vector2(cx - s * 0.42, cy), s * 0.34, 0.0, TAU, 20, stroke, lw, true)
		draw_line(Vector2(cx - s * 0.08, cy), Vector2(cx + s * 0.78, cy), stroke, lw * 1.15, true)
		draw_line(Vector2(cx + s * 0.46, cy), Vector2(cx + s * 0.46, cy + s * 0.30), stroke, lw, true)
		draw_line(Vector2(cx + s * 0.72, cy), Vector2(cx + s * 0.72, cy + s * 0.36), stroke, lw, true)
	elif item_id.contains("crowbar") or item_id.contains("pry"):
		# Diagonal prybar with hooked claw
		draw_line(Vector2(cx - s * 0.62, cy + s * 0.62), Vector2(cx + s * 0.44, cy - s * 0.44), stroke, lw * 1.4, true)
		draw_arc(Vector2(cx + s * 0.52, cy - s * 0.32), s * 0.26, -PI * 0.85, PI * 0.15, 12, stroke, lw * 1.2, true)
	elif item_id.contains("torch") or item_id.contains("flash"):
		# Flashlight / torch cylinder + flared head + beam lines
		draw_line(Vector2(cx - s * 0.60, cy + s * 0.45), Vector2(cx + s * 0.18, cy - s * 0.22), stroke, lw * 2.0, true)
		var head_pts := PackedVector2Array([
			Vector2(cx + s * 0.08, cy - s * 0.32),
			Vector2(cx + s * 0.48, cy - s * 0.55),
			Vector2(cx + s * 0.62, cy - s * 0.16),
			Vector2(cx + s * 0.28, cy - s * 0.08),
		])
		draw_colored_polygon(head_pts, Color(0.98, 0.86, 0.50, 0.65))
		draw_polyline(head_pts, stroke, lw, true)
	elif item_id.contains("knight") or item_id.contains("chess"):
		# Chess piece silhouette
		var pts := PackedVector2Array([
			Vector2(cx - s * 0.42, cy + s * 0.62),
			Vector2(cx + s * 0.42, cy + s * 0.62),
			Vector2(cx + s * 0.26, cy - s * 0.05),
			Vector2(cx + s * 0.40, cy - s * 0.42),
			Vector2(cx - s * 0.04, cy - s * 0.64),
			Vector2(cx - s * 0.40, cy - s * 0.24),
			Vector2(cx - s * 0.16, cy - s * 0.08),
		])
		draw_colored_polygon(pts, fill)
		draw_polyline(pts, stroke, lw, true)
	elif item_id.contains("news") or item_id.contains("paper") or item_id.contains("ledger") or item_id.contains("note"):
		# Folded document / journal
		var doc := Rect2(cx - s * 0.52, cy - s * 0.60, s * 1.04, s * 1.20)
		draw_rect(doc, fill, true)
		draw_rect(doc, stroke, false, lw)
		for row in [-0.26, 0.04, 0.32]:
			draw_line(Vector2(cx - s * 0.30, cy + s * row), Vector2(cx + s * 0.30, cy + s * row), stroke, lw * 0.8)
	elif item_id.contains("med") or item_id.contains("kit"):
		# Medkit cross
		var box := Rect2(cx - s * 0.56, cy - s * 0.44, s * 1.12, s * 0.88)
		draw_rect(box, fill, true)
		draw_rect(box, stroke, false, lw)
		draw_line(Vector2(cx, cy - s * 0.24), Vector2(cx, cy + s * 0.24), Color(0.92, 0.38, 0.36, 0.95), lw * 1.5)
		draw_line(Vector2(cx - s * 0.24, cy), Vector2(cx + s * 0.24, cy), Color(0.92, 0.38, 0.36, 0.95), lw * 1.5)
	else:
		# Generic proportional footprint silhouette
		var gsz := _ItemData.get_grid_size(item)
		var aspect := clampf(float(gsz.x) / maxf(1.0, float(gsz.y)), 0.45, 2.0)
		var rw := s * 1.1 * minf(1.0, aspect)
		var rh := s * 1.1 / maxf(1.0, aspect)
		var box := Rect2(cx - rw * 0.5, cy - rh * 0.5, rw, rh)
		draw_rect(box, fill, true)
		draw_rect(box, stroke, false, lw)
		draw_circle(Vector2(cx, cy), s * 0.16, stroke)
