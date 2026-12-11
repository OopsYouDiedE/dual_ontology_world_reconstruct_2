extends Control
class_name ExamineOverlay
## What the eye needs while a prop is held up close: a quiet key line at the bottom and, for
## writing, a plain-text reading page ([F]) in a 1900s frame — fine dark rule, matte gold
## (#C9A24B) corner flourishes. Art Nouveau lives here in 2D, never on the 3D scene
## (docs/design/desk-calibration-level.md §4.4). Pure presenter: the level sets the text.

const UiStyle := preload("res://framework/ui/UiTheme.gd")
const MODAL_ID := &"examine_reading_page"
const GOLD := Color("c9a24b")
const PAGE := Color("efe6d2")
const PAGE_INK := Color("1c2230")

var _font: Font
var _keys: Label
var _page: Control
var _page_text: Label
var _page_title: Label
var reading := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UiStyle.make_font()
	_keys = Label.new()
	_keys.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_keys.offset_top = -46.0
	_keys.offset_bottom = -20.0
	_keys.offset_left = -520.0
	_keys.offset_right = 520.0
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style_label(_keys, _font, 15, UiStyle.TEXT_MUTED, 3)
	add_child(_keys)
	_page = Control.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_page.offset_left = -300.0
	_page.offset_right = 300.0
	_page.offset_top = -250.0
	_page.offset_bottom = 230.0
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.draw.connect(_draw_page)
	add_child(_page)
	_page_title = Label.new()
	_page_title.position = Vector2(48, 34)
	_page_title.size = Vector2(504, 28)
	UiStyle.style_label(_page_title, _font, 14, Color("7a5a2a"), 0)
	_page.add_child(_page_title)
	_page_text = Label.new()
	_page_text.position = Vector2(48, 70)
	_page_text.size = Vector2(504, 370)
	_page_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.style_label(_page_text, _font, 21, PAGE_INK, 0)
	_page_text.add_theme_constant_override("line_spacing", 8)
	_page.add_child(_page_text)
	set_page("", "")
	show_keys("")

func show_keys(text: String) -> void:
	_keys.text = text
	_keys.visible = not text.is_empty()

func set_page(title: String, text: String) -> void:
	_page_title.text = title
	_page_text.text = text
	set_reading(reading and not text.is_empty())

func _modal_guard() -> Node:
	return get_tree().root.get_node_or_null("WindowFocusMouseGuard") if is_inside_tree() else null

func _exit_tree() -> void:
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", MODAL_ID)

func set_reading(on: bool) -> void:
	reading = on and not _page_text.text.is_empty()
	_page.visible = reading
	_page.queue_redraw()
	var guard := _modal_guard()
	if guard != null:
		if reading:
			guard.call("push_modal", MODAL_ID, Callable(self, "set_reading").bind(false))
		else:
			guard.call("pop_modal", MODAL_ID)

func has_page() -> bool:
	return not _page_text.text.is_empty()

func _draw_page() -> void:
	var r := Rect2(Vector2.ZERO, _page.size)
	_page.draw_rect(r, PAGE)
	var inset := r.grow(-14.0)
	_page.draw_rect(inset, Color(0.12, 0.1, 0.08, 0.85), false, 1.0)
	_page.draw_rect(inset.grow(-5.0), Color(GOLD, 0.9), false, 1.0)
	# Corner flourishes: a quarter whiplash curve and a small sun-dial dot in each corner.
	for c in 4:
		var sx := 1.0 if c in [0, 3] else -1.0
		var sy := 1.0 if c in [0, 1] else -1.0
		var o := Vector2(inset.position.x if sx > 0 else inset.end.x, inset.position.y if sy > 0 else inset.end.y)
		# Quadratic whiplash from one edge to the other, bowing into the corner.
		var p0 := o + Vector2(sx * 6.0, sy * 52.0)
		var p1 := o + Vector2(sx * 8.0, sy * 8.0)
		var p2 := o + Vector2(sx * 52.0, sy * 6.0)
		var pts := PackedVector2Array()
		for i in 17:
			var t := float(i) / 16.0
			pts.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))
		_page.draw_polyline(pts, GOLD, 1.4, true)
		_page.draw_circle(o + Vector2(sx, sy) * 11.0, 2.6, GOLD)
		_page.draw_line(o + Vector2(sx * 18.0, sy * 4.0), o + Vector2(sx * 58.0, sy * 4.0), Color(GOLD, 0.7), 1.0, true)
		_page.draw_line(o + Vector2(sx * 4.0, sy * 18.0), o + Vector2(sx * 4.0, sy * 58.0), Color(GOLD, 0.7), 1.0, true)
