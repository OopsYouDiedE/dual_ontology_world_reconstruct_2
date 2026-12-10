class_name InventoryGlyphDrawer
extends RefCounted
## Shared icon-first procedural vector silhouette renderer for all inventory surfaces
## (InventoryRadialHud, InventoryGridView, InventorySlotView, and drag previews).
##
## Features:
##   - Renders custom item["icon"] Texture2D when provided
##   - Otherwise draws crisp, proportional Belle Epoque vector silhouettes
##   - Respects 90-degree rotation cleanly via CanvasItem.draw_set_transform()
##   - Renders a subtle screen-space drop shadow before rotating so lighting stays top-down
##   - Zero text labels inside grid cells or slot boxes

const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")

const CATEGORY_TINTS := {
	"tool": Color(0.56, 0.72, 0.84, 1.0),
	"key": Color(0.86, 0.71, 0.40, 1.0),
	"light": Color(0.95, 0.78, 0.38, 1.0),
	"document": Color(0.78, 0.72, 0.62, 1.0),
	"medical": Color(0.78, 0.44, 0.42, 1.0),
	"default": Color(0.78, 0.67, 0.46, 1.0),
}


static func get_category_tint(item: Dictionary) -> Color:
	var item_id := _ItemData.get_item_id(item).to_lower()
	if item_id.contains("lantern") or item_id.contains("lamp") or item_id.contains("torch") or item_id.contains("flash"):
		return CATEGORY_TINTS["light"]
	if item_id.contains("key") or item_id.contains("fuse"):
		return CATEGORY_TINTS["key"]
	if item_id.contains("crowbar") or item_id.contains("pry") or item_id.contains("tool") or item_id.contains("oil"):
		return CATEGORY_TINTS["tool"]
	if item_id.contains("med") or item_id.contains("kit"):
		return CATEGORY_TINTS["medical"]
	if item_id.contains("news") or item_id.contains("paper") or item_id.contains("ledger") or item_id.contains("note"):
		return CATEGORY_TINTS["document"]
	return CATEGORY_TINTS["default"]


static func draw_item_glyph(
	canvas: CanvasItem,
	area: Rect2,
	item: Dictionary,
	accent_tier: int = 1,
	rotated: bool = false
) -> void:
	if canvas == null or item.is_empty():
		return
	if area.size.x < 4.0 or area.size.y < 4.0:
		return

	# Custom Texture2D icon takes precedence when provided
	if item.has("icon") and item["icon"] is Texture2D:
		var tex := item["icon"] as Texture2D
		if rotated:
			var c := area.get_center()
			canvas.draw_set_transform(c, PI * 0.5, Vector2.ONE)
			var unrot := Rect2(-Vector2(area.size.y, area.size.x) * 0.5, Vector2(area.size.y, area.size.x))
			canvas.draw_texture_rect(tex, unrot, false)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			canvas.draw_texture_rect(tex, area, false)
		return

	var item_id := _ItemData.get_item_id(item).to_lower()
	var tint := get_category_tint(item)
	var stroke := tint.lightened(0.35) if accent_tier >= 2 else tint.lightened(0.24)
	stroke.a = 0.96 if accent_tier >= 2 else 0.90
	var fill := Color(tint.r, tint.g, tint.b, 0.34)

	var center := area.get_center()
	var unrot_size := Vector2(area.size.y, area.size.x) if rotated else area.size
	var half_w := maxf(4.0, unrot_size.x * 0.44)
	var half_h := maxf(4.0, unrot_size.y * 0.44)
	var s := minf(half_w, half_h)
	var angle := PI * 0.5 if rotated else 0.0

	# 1. Screen-space drop shadow (keeps top-down lighting consistent when rotated)
	canvas.draw_set_transform(center + Vector2(0.0, 1.5), angle, Vector2.ONE)
	_draw_primitives(canvas, item_id, item, half_w, half_h, s, Color(0.0, 0.0, 0.0, 0.42), Color(0.0, 0.0, 0.0, 0.36), true)

	# 2. Foreground silhouette
	canvas.draw_set_transform(center, angle, Vector2.ONE)
	_draw_primitives(canvas, item_id, item, half_w, half_h, s, stroke, fill, false)

	# 3. Reset transform so subsequent screen-space badges stay upright
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_primitives(
	canvas: CanvasItem,
	item_id: String,
	item: Dictionary,
	hw: float,
	hh: float,
	s: float,
	stroke: Color,
	fill: Color,
	shadow_only: bool
) -> void:
	var lw := clampf(s * 0.13, 1.35, 2.4)

	if item_id.contains("lantern") or item_id.contains("lamp"):
		var bw := minf(hw * 0.72, hh * 0.52)
		var bh := minf(hh * 0.86, bw * 1.45)
		canvas.draw_arc(Vector2(0.0, -bh * 0.58), bw * 0.52, PI, TAU, 16, stroke, lw, true)
		var chamber := Rect2(-bw * 0.52, -bh * 0.46, bw * 1.04, bh * 0.88)
		var glow := Color(0.98, 0.78, 0.34, 0.36) if not shadow_only else fill
		canvas.draw_rect(chamber, glow, true)
		canvas.draw_rect(chamber, stroke, false, lw)
		if not shadow_only:
			canvas.draw_circle(Vector2(0.0, -bh * 0.02), bw * 0.24, Color(1.0, 0.90, 0.55, 0.92))
		canvas.draw_rect(Rect2(-bw * 0.66, bh * 0.42, bw * 1.32, bh * 0.22), stroke, true)
		canvas.draw_rect(Rect2(-bw * 0.44, -bh * 0.60, bw * 0.88, bh * 0.14), stroke, true)

	elif item_id.contains("key"):
		var bow_r := s * 0.34
		canvas.draw_circle(Vector2(-hw * 0.40, 0.0), bow_r, fill)
		canvas.draw_arc(Vector2(-hw * 0.40, 0.0), bow_r, 0.0, TAU, 20, stroke, lw, true)
		canvas.draw_line(Vector2(-hw * 0.40 + bow_r, 0.0), Vector2(hw * 0.76, 0.0), stroke, lw * 1.15, true)
		canvas.draw_line(Vector2(hw * 0.40, 0.0), Vector2(hw * 0.40, s * 0.34), stroke, lw, true)
		canvas.draw_line(Vector2(hw * 0.68, 0.0), Vector2(hw * 0.68, s * 0.40), stroke, lw, true)

	elif item_id.contains("crowbar") or item_id.contains("pry"):
		var span := maxf(hw, hh) * 0.78
		if hh >= hw:
			canvas.draw_line(Vector2(-hw * 0.18, span), Vector2(hw * 0.14, -span * 0.68), stroke, lw * 1.45, true)
			canvas.draw_arc(Vector2(hw * 0.26, -span * 0.56), minf(hw * 0.42, span * 0.24), -PI * 0.95, PI * 0.15, 12, stroke, lw * 1.3, true)
			canvas.draw_line(Vector2(-hw * 0.18, span), Vector2(-hw * 0.34, span * 0.84), stroke, lw * 1.3, true)
		else:
			canvas.draw_line(Vector2(-span, hh * 0.18), Vector2(span * 0.68, -hh * 0.14), stroke, lw * 1.45, true)
			canvas.draw_arc(Vector2(span * 0.56, -hh * 0.26), minf(hh * 0.42, span * 0.24), -PI * 0.5, PI * 0.65, 12, stroke, lw * 1.3, true)

	elif item_id.contains("torch") or item_id.contains("flash"):
		var body_w := minf(hw * 0.34, s * 0.34)
		var body_h := hh * 0.68
		canvas.draw_rect(Rect2(-body_w * 0.5, -body_h * 0.15, body_w, body_h * 0.95), fill, true)
		canvas.draw_rect(Rect2(-body_w * 0.5, -body_h * 0.15, body_w, body_h * 0.95), stroke, false, lw)
		var head := PackedVector2Array([
			Vector2(-body_w * 0.95, -body_h * 0.78),
			Vector2(body_w * 0.95, -body_h * 0.78),
			Vector2(body_w * 0.55, -body_h * 0.15),
			Vector2(-body_w * 0.55, -body_h * 0.15),
		])
		var lens_col := Color(0.98, 0.88, 0.52, 0.55) if not shadow_only else fill
		canvas.draw_colored_polygon(head, lens_col)
		var head_loop := head.duplicate()
		head_loop.append(head[0])
		canvas.draw_polyline(head_loop, stroke, lw, true)

	elif item_id.contains("knight") or item_id.contains("chess"):
		var pts := PackedVector2Array([
			Vector2(-s * 0.46, s * 0.66),
			Vector2(s * 0.46, s * 0.66),
			Vector2(s * 0.28, -s * 0.06),
			Vector2(s * 0.42, -s * 0.44),
			Vector2(-s * 0.04, -s * 0.68),
			Vector2(-s * 0.44, -s * 0.26),
			Vector2(-s * 0.16, -s * 0.08),
		])
		canvas.draw_colored_polygon(pts, fill)
		var closed := pts.duplicate()
		closed.append(pts[0])
		canvas.draw_polyline(closed, stroke, lw, true)

	elif item_id.contains("news") or item_id.contains("paper") or item_id.contains("ledger") or item_id.contains("note"):
		var rw := minf(hw * 0.78, s * 0.92)
		var rh := minf(hh * 0.84, s * 1.05)
		var doc := Rect2(-rw, -rh, rw * 2.0, rh * 2.0)
		canvas.draw_rect(doc, fill, true)
		canvas.draw_rect(doc, stroke, false, lw)
		if not shadow_only:
			for row in [-0.42, -0.05, 0.32, 0.62]:
				canvas.draw_line(Vector2(-rw * 0.58, rh * row), Vector2(rw * 0.58, rh * row), stroke, lw * 0.75)

	elif item_id.contains("toolbox") or item_id.contains("tool"):
		var rw := hw * 0.82
		var rh := hh * 0.58
		canvas.draw_arc(Vector2(0.0, -rh), rw * 0.40, PI, TAU, 14, stroke, lw, true)
		var box := Rect2(-rw, -rh, rw * 2.0, rh * 2.0)
		canvas.draw_rect(box, fill, true)
		canvas.draw_rect(box, stroke, false, lw)
		canvas.draw_line(Vector2(-rw, -rh * 0.20), Vector2(rw, -rh * 0.20), stroke, lw)
		canvas.draw_rect(Rect2(-rw * 0.16, -rh * 0.34, rw * 0.32, rh * 0.28), stroke, true)

	elif item_id.contains("flask") or item_id.contains("oil"):
		var rw := minf(hw * 0.68, hh * 0.56)
		var rh := hh * 0.68
		canvas.draw_rect(Rect2(-rw * 0.26, -rh * 0.96, rw * 0.52, rh * 0.34), stroke, false, lw)
		var body := Rect2(-rw, -rh * 0.62, rw * 2.0, rh * 1.48)
		canvas.draw_rect(body, fill, true)
		canvas.draw_rect(body, stroke, false, lw)
		if not shadow_only:
			canvas.draw_circle(Vector2(0.0, rh * 0.12), rw * 0.32, Color(stroke.r, stroke.g, stroke.b, 0.45))

	elif item_id.contains("med") or item_id.contains("kit"):
		var rw := hw * 0.78
		var rh := hh * 0.64
		var box := Rect2(-rw, -rh, rw * 2.0, rh * 2.0)
		canvas.draw_rect(box, fill, true)
		canvas.draw_rect(box, stroke, false, lw)
		var cross_col := Color(0.94, 0.40, 0.38, 0.95) if not shadow_only else stroke
		var arm := minf(rw, rh) * 0.52
		canvas.draw_line(Vector2(0.0, -arm), Vector2(0.0, arm), cross_col, lw * 1.7)
		canvas.draw_line(Vector2(-arm, 0.0), Vector2(arm, 0.0), cross_col, lw * 1.7)

	elif item_id.contains("fuse"):
		var rw := s * 0.28
		var rh := s * 0.62
		canvas.draw_rect(Rect2(-rw, -rh, rw * 2.0, rh * 2.0), fill, true)
		canvas.draw_rect(Rect2(-rw, -rh, rw * 2.0, rh * 2.0), stroke, false, lw)
		canvas.draw_rect(Rect2(-rw, -rh, rw * 2.0, rh * 0.40), stroke, true)
		canvas.draw_rect(Rect2(-rw, rh * 0.60, rw * 2.0, rh * 0.40), stroke, true)
		if not shadow_only:
			canvas.draw_line(Vector2(0.0, -rh * 0.55), Vector2(0.0, rh * 0.55), Color(1.0, 0.88, 0.50, 0.95), lw)

	else:
		var gsz := _ItemData.get_grid_size(item)
		var aspect := clampf(float(gsz.x) / maxf(1.0, float(gsz.y)), 0.45, 2.0)
		var rw := s * 0.75 * minf(1.0, aspect)
		var rh := s * 0.75 / maxf(1.0, aspect)
		var box := Rect2(-rw, -rh, rw * 2.0, rh * 2.0)
		canvas.draw_rect(box, fill, true)
		canvas.draw_rect(box, stroke, false, lw)
		canvas.draw_circle(Vector2.ZERO, s * 0.16, stroke)
