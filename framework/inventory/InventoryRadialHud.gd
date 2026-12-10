class_name InventoryRadialHud
extends Control
## Wordless, 50%-opacity bottom-left Belle Epoque watchmaker / astrolabe radial HUD.
##
## Geometry on an imaginary ring of radius R centered at C:
##   - Right Hand (Main Hand):  -X position (C + (-R, 0)), size = 2.0x base slot (72x72)
##   - Left Hand  (Off Hand):   -Y position (C + (0, -R)), size = 1.5x base slot (54x54)
##   - Quick-Select slots (0, 1, 3, or N from equipped strap):
##       Distributed evenly along the trailing/back arc (+X -> +Y) of the ring,
##       size = 1.0x base slot (36x36). Hidden completely when no strap is equipped.
##
## Zero text labels, zero words, zero numbers: circular smoked-obsidian medallions,
## antique-brass / silver-brass bevels, glass specular arcs, and InventoryGlyphDrawer
## silhouettes convey loadout hierarchy immediately at 50% opacity.

const UiTheme := preload("res://framework/ui/UiTheme.gd")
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

# 1900s Watchmaker / Astrolabe palette (high internal contrast for crisp 50% alpha readability)
const _OBSIDIAN_CORE := Color(0.06, 0.07, 0.09, 0.90)
const _OBSIDIAN_OCCUPIED := Color(0.075, 0.085, 0.11, 0.94)
const _OBSIDIAN_RECESS := Color(0.032, 0.038, 0.052, 0.92)
const _VIGNETTE_INK := Color(0.012, 0.015, 0.022, 1.0)
const _BRASS_RICH := Color(0.86, 0.69, 0.42, 0.96)
const _BRASS_SOFT := Color(0.70, 0.57, 0.37, 0.80)
const _CHAMPAGNE_HILITE := Color(0.96, 0.86, 0.64, 0.95)
const _SILVER_BRASS := Color(0.80, 0.77, 0.70, 0.92)
const _SILVER_MUTED := Color(0.60, 0.58, 0.54, 0.74)
const _PEWTER_RIM := Color(0.75, 0.68, 0.54, 0.88)
const _PEWTER_EMPTY := Color(0.54, 0.53, 0.50, 0.64)
const _GLASS_SPECULAR := Color(0.99, 0.97, 0.93, 1.0)

var _inventory: _SlotInventory = null
var _right_item: Dictionary = {}
var _left_item: Dictionary = {}
var _quick_items: Array[Dictionary] = []
var _quick_slot_count: int = 0
var _flash_slot_id: StringName = &""
var _flash_alpha: float = 0.0
var _flash_tween: Tween = null
var _hover_slot_id: StringName = &""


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
	var right_sz := BASE_SLOT_PX * RIGHT_HAND_SCALE
	var left_sz := BASE_SLOT_PX * LEFT_HAND_SCALE
	var quick_sz := BASE_SLOT_PX * QUICK_SLOT_SCALE

	var cx := PAD_PX + r + right_sz * 0.5
	var cy := PAD_PX + r + left_sz * 0.5
	var center := Vector2(cx, cy)

	var rects: Dictionary = {}
	var right_center := center + Vector2(-r, 0.0)
	rects[_SlotInventory.SLOT_RIGHT_HAND] = Rect2(right_center - Vector2.ONE * (right_sz * 0.5), Vector2.ONE * right_sz)

	var left_center := center + Vector2(0.0, -r)
	rects[_SlotInventory.SLOT_LEFT_HAND] = Rect2(left_center - Vector2.ONE * (left_sz * 0.5), Vector2.ONE * left_sz)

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
	var layout := get_slot_rects()
	var center: Vector2 = layout["center"]
	var r: float = float(layout["radius"])
	var rects: Dictionary = layout["rects"]

	# 1. Connecting astrolabe compass arc & fine radial tick marks
	_draw_astrolabe_ring(center, r)

	# 2. Quick-select sockets (only when a strap is equipped)
	for i: int in range(_quick_slot_count):
		var sid := StringName("strap_%d" % i)
		if not rects.has(sid):
			continue
		var rc: Rect2 = rects[sid]
		var item: Dictionary = _quick_items[i] if i < _quick_items.size() else {}
		_draw_medallion(rc, item, 0, sid)

	# 3. Left Hand (Off Hand — 1.5x)
	if rects.has(_SlotInventory.SLOT_LEFT_HAND):
		_draw_medallion(rects[_SlotInventory.SLOT_LEFT_HAND], _left_item, 1, _SlotInventory.SLOT_LEFT_HAND)

	# 4. Right Hand (Main Hand — 2.0x, drawn topmost for visual primacy)
	if rects.has(_SlotInventory.SLOT_RIGHT_HAND):
		_draw_medallion(rects[_SlotInventory.SLOT_RIGHT_HAND], _right_item, 2, _SlotInventory.SLOT_RIGHT_HAND)


func _draw_astrolabe_ring(center: Vector2, r: float) -> void:
	var shadow_col := Color(_VIGNETTE_INK.r, _VIGNETTE_INK.g, _VIGNETTE_INK.b, 0.44)
	var brass_main := Color(_BRASS_RICH.r, _BRASS_RICH.g, _BRASS_RICH.b, 0.62)
	var brass_inner := Color(_CHAMPAGNE_HILITE.r, _CHAMPAGNE_HILITE.g, _CHAMPAGNE_HILITE.b, 0.24)
	var tick_major := Color(_CHAMPAGNE_HILITE.r, _CHAMPAGNE_HILITE.g, _CHAMPAGNE_HILITE.b, 0.56)
	var tick_minor := Color(_BRASS_SOFT.r, _BRASS_SOFT.g, _BRASS_SOFT.b, 0.36)

	if _quick_slot_count > 0:
		# Full astrolabe ring connecting Main Hand (-X) -> Off Hand (-Y) -> back-arc quick slots
		draw_arc(center, r, 0.0, TAU, 64, shadow_col, 3.4, true)
		draw_arc(center, r, 0.0, TAU, 64, brass_main, 1.25, true)
		draw_arc(center, r - 4.0, 0.0, TAU, 56, brass_inner, 0.85, true)

		# 24 fine radial watch-dial ticks around the ring (medallions draw cleanly over occluded ticks)
		for step: int in range(24):
			var ang := float(step) * (TAU / 24.0)
			var is_major := (step % 3) == 0
			var dir := Vector2(cos(ang), sin(ang))
			var inner_r := r - (5.4 if is_major else 3.2)
			var outer_r := r + (1.8 if is_major else 0.8)
			draw_line(center + dir * inner_r, center + dir * outer_r, tick_major if is_major else tick_minor, 1.1 if is_major else 0.8, true)

		# Delicate astrolabe center pivot ornament
		draw_circle(center, 6.2, Color(_VIGNETTE_INK.r, _VIGNETTE_INK.g, _VIGNETTE_INK.b, 0.32))
		draw_arc(center, 4.0, 0.0, TAU, 20, Color(_BRASS_RICH.r, _BRASS_RICH.g, _BRASS_RICH.b, 0.55), 1.0, true)
		draw_circle(center, 1.5, Color(_CHAMPAGNE_HILITE.r, _CHAMPAGNE_HILITE.g, _CHAMPAGNE_HILITE.b, 0.72))
		draw_line(center + Vector2(-6.5, 0.0), center + Vector2(-3.2, 0.0), brass_inner, 0.9, true)
		draw_line(center + Vector2(3.2, 0.0), center + Vector2(6.5, 0.0), brass_inner, 0.9, true)
		draw_line(center + Vector2(0.0, -6.5), center + Vector2(0.0, -3.2), brass_inner, 0.9, true)
		draw_line(center + Vector2(0.0, 3.2), center + Vector2(0.0, 6.5), brass_inner, 0.9, true)
	else:
		# Restrained quarter-arc bridging Main Hand (-X, PI) to Off Hand (-Y, 1.5*PI)
		var arc_start := PI
		var arc_end := PI * 1.5
		draw_arc(center, r, arc_start, arc_end, 28, shadow_col, 3.2, true)
		draw_arc(center, r, arc_start, arc_end, 28, brass_main, 1.25, true)
		draw_arc(center, r - 3.8, arc_start, arc_end, 24, brass_inner, 0.85, true)

		# Fine radial graduation ticks along the quarter-arc
		for step: int in range(1, 6):
			var t := float(step) / 6.0
			var ang := lerpf(arc_start, arc_end, t)
			var is_mid := step == 3
			var dir := Vector2(cos(ang), sin(ang))
			var inner_r := r - (5.6 if is_mid else 3.4)
			var outer_r := r + (2.0 if is_mid else 0.9)
			draw_line(center + dir * inner_r, center + dir * outer_r, tick_major if is_mid else tick_minor, 1.15 if is_mid else 0.8, true)

		# Subtle compass anchor pip at ring center
		draw_circle(center, 4.0, Color(_VIGNETTE_INK.r, _VIGNETTE_INK.g, _VIGNETTE_INK.b, 0.24))
		draw_circle(center, 1.6, Color(_BRASS_SOFT.r, _BRASS_SOFT.g, _BRASS_SOFT.b, 0.45))


func _draw_medallion(rect: Rect2, item: Dictionary, tier: int, slot_id: StringName) -> void:
	var occupied := not item.is_empty()
	var hovered := _hover_slot_id == slot_id
	var flash := _flash_alpha if _flash_slot_id == slot_id else 0.0

	var center := rect.get_center()
	var radius := rect.size.x * 0.5
	var segs := 48 if tier == 2 else (40 if tier == 1 else 32)

	# 1. Soft radial dark vignette halo behind each medallion for crisp contrast on bright or dark floors
	var halo_spread := 11.0 if tier == 2 else (9.0 if tier == 1 else 6.5)
	var halo_layers := [
		[1.00, 0.11],
		[0.72, 0.19],
		[0.44, 0.30],
		[0.18, 0.44],
	]
	for layer in halo_layers:
		var hr := radius + halo_spread * float(layer[0])
		var ha := float(layer[1])
		draw_circle(center, hr, Color(_VIGNETTE_INK.r, _VIGNETTE_INK.g, _VIGNETTE_INK.b, ha))

	# Subtle warm hover / flash outer aura
	if hovered or flash > 0.01:
		var aura_a := maxf(0.24 if hovered else 0.0, flash * 0.50)
		draw_circle(center, radius + 3.5, Color(_CHAMPAGNE_HILITE.r, _CHAMPAGNE_HILITE.g, _CHAMPAGNE_HILITE.b, aura_a))

	# 2. Smoked-obsidian medallion body & recessed inner well
	var body_col := _OBSIDIAN_OCCUPIED if occupied else _OBSIDIAN_CORE
	var recess_col := _OBSIDIAN_RECESS
	var outer_rim_col: Color
	var inner_rim_col: Color
	var rim_w: float
	var recess_inset: float

	if tier == 2:
		outer_rim_col = _BRASS_RICH if occupied else _BRASS_SOFT
		inner_rim_col = Color(_CHAMPAGNE_HILITE.r, _CHAMPAGNE_HILITE.g, _CHAMPAGNE_HILITE.b, 0.54 if occupied else 0.28)
		rim_w = 2.25
		recess_inset = 4.6
	elif tier == 1:
		outer_rim_col = _SILVER_BRASS if occupied else _SILVER_MUTED
		inner_rim_col = Color(_SILVER_BRASS.r, _SILVER_BRASS.g, _SILVER_BRASS.b, 0.34 if occupied else 0.18)
		rim_w = 1.75
		recess_inset = 3.4
	else:
		outer_rim_col = _PEWTER_RIM if occupied else _PEWTER_EMPTY
		inner_rim_col = Color(_PEWTER_RIM.r, _PEWTER_RIM.g, _PEWTER_RIM.b, 0.26 if occupied else 0.14)
		rim_w = 1.35
		recess_inset = 2.5

	if hovered:
		body_col = body_col.lightened(0.10)
		recess_col = recess_col.lightened(0.08)
		outer_rim_col = _CHAMPAGNE_HILITE
		inner_rim_col = Color(_CHAMPAGNE_HILITE.r, _CHAMPAGNE_HILITE.g, _CHAMPAGNE_HILITE.b, 0.70)
	if flash > 0.01:
		body_col = body_col.lerp(Color(0.28, 0.22, 0.12, 0.96), flash * 0.65)
		recess_col = recess_col.lerp(Color(0.20, 0.16, 0.09, 0.95), flash * 0.55)
		outer_rim_col = outer_rim_col.lerp(Color(1.0, 0.94, 0.72, 1.0), flash)
		inner_rim_col = inner_rim_col.lerp(Color(1.0, 0.94, 0.72, 0.90), flash)

	draw_circle(center, radius, body_col)
	draw_circle(center, maxf(4.0, radius - recess_inset), recess_col)

	# 3. Precision bevels & watchmaker detailing by tier
	# Outer dark hairline framing the metallic bezel so it separates cleanly from bright backgrounds
	draw_arc(center, radius + 0.8, 0.0, TAU, segs, Color(_VIGNETTE_INK.r, _VIGNETTE_INK.g, _VIGNETTE_INK.b, 0.78), 1.1, true)
	# Main metallic bevel
	draw_arc(center, radius - rim_w * 0.45, 0.0, TAU, segs, outer_rim_col, rim_w, true)
	# Fine recessed inner ring
	draw_arc(center, radius - recess_inset, 0.0, TAU, segs, inner_rim_col, 1.0, true)

	if tier == 2:
		# Double-rim brass groove + cardinal compass ticks & diagonal micro-pips on Main Hand
		draw_arc(center, radius - 2.6, 0.0, TAU, segs, Color(_VIGNETTE_INK.r, _VIGNETTE_INK.g, _VIGNETTE_INK.b, 0.65), 0.9, true)
		var tick_col := Color(_CHAMPAGNE_HILITE.r, _CHAMPAGNE_HILITE.g, _CHAMPAGNE_HILITE.b, 0.88 if occupied else 0.56)
		for k: int in range(8):
			var ang := float(k) * (TAU / 8.0)
			var dir := Vector2(cos(ang), sin(ang))
			if (k % 2) == 0:
				# Crisp cardinal compass ticks (N, E, S, W)
				draw_line(center + dir * (radius - 6.2), center + dir * (radius + 0.6), tick_col, 1.45, true)
			else:
				# Subtle intercardinal brass bezel pips
				draw_circle(center + dir * (radius - 2.3), 1.05, Color(outer_rim_col.r, outer_rim_col.g, outer_rim_col.b, 0.72))
	elif tier == 1:
		# Restrained cardinal micro-notches on Off Hand silver-brass bezel
		var notch_col := Color(outer_rim_col.r, outer_rim_col.g, outer_rim_col.b, 0.78 if occupied else 0.46)
		for k: int in range(4):
			var ang := float(k) * (TAU / 4.0)
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(center + dir * (radius - 4.2), center + dir * (radius - 0.5), notch_col, 1.1, true)

	# 4. Curved domed-glass specular highlight arc (top-left inner rim) + subtle warm counter-glint
	var glass_r := radius - recess_inset - 1.2
	if glass_r > 6.0:
		var spec_alpha := 0.36 if tier >= 1 else 0.28
		draw_arc(
			center,
			glass_r,
			deg_to_rad(-150.0),
			deg_to_rad(-96.0),
			16,
			Color(_GLASS_SPECULAR.r, _GLASS_SPECULAR.g, _GLASS_SPECULAR.b, spec_alpha),
			1.35 if tier == 2 else 1.05,
			true
		)
		draw_arc(
			center,
			glass_r - 1.6,
			deg_to_rad(-142.0),
			deg_to_rad(-106.0),
			12,
			Color(_GLASS_SPECULAR.r, _GLASS_SPECULAR.g, _GLASS_SPECULAR.b, spec_alpha * 0.48),
			0.85,
			true
		)
		draw_arc(
			center,
			glass_r,
			deg_to_rad(28.0),
			deg_to_rad(68.0),
			10,
			Color(_CHAMPAGNE_HILITE.r, _CHAMPAGNE_HILITE.g, _CHAMPAGNE_HILITE.b, 0.18 if occupied else 0.11),
			0.9,
			true
		)

	# 5. High-contrast item silhouette with subtle dark backing glow, or refined empty reticle
	if occupied:
		var glow_r := maxf(6.0, radius - recess_inset - 2.0)
		draw_circle(center, glow_r, Color(_VIGNETTE_INK.r, _VIGNETTE_INK.g, _VIGNETTE_INK.b, 0.48))
		draw_circle(center, glow_r * 0.68, Color(_CHAMPAGNE_HILITE.r, _CHAMPAGNE_HILITE.g, _CHAMPAGNE_HILITE.b, 0.13 if tier == 2 else 0.08))
		var glyph_span := radius * (1.28 if tier == 2 else (1.30 if tier == 1 else 1.32))
		var glyph_rect := Rect2(center - Vector2.ONE * (glyph_span * 0.5), Vector2.ONE * glyph_span)
		_Glyphs.draw_item_glyph(self, glyph_rect, item, tier, false)
	else:
		# Wordless empty-socket watchmaker reticle
		var ret_a := 0.22 if tier == 2 else (0.16 if tier == 1 else 0.13)
		var ret_col := Color(_CHAMPAGNE_HILITE.r, _CHAMPAGNE_HILITE.g, _CHAMPAGNE_HILITE.b, ret_a)
		var arm := 4.0 if tier == 2 else (3.0 if tier == 1 else 2.2)
		draw_line(center + Vector2(-arm, 0.0), center + Vector2(arm, 0.0), ret_col, 0.9, true)
		draw_line(center + Vector2(0.0, -arm), center + Vector2(0.0, arm), ret_col, 0.9, true)
		if tier == 2:
			draw_arc(center, arm * 1.45, 0.0, TAU, 16, Color(ret_col.r, ret_col.g, ret_col.b, ret_a * 0.75), 0.8, true)

	# 6. Active flash pulse ring
	if flash > 0.01:
		draw_arc(
			center,
			radius + (1.0 - flash) * 5.0,
			0.0,
			TAU,
			segs,
			Color(1.0, 0.92, 0.68, flash * 0.85),
			1.6,
			true
		)
