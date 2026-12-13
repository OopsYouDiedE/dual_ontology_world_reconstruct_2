extends Control
## Standalone print-inspection sample; not a campaign inventory binding.
const PAGES: Array[Texture2D] = [
	preload("res://assets/newspaper/charter_1912/cover.webp"),
	preload("res://assets/newspaper/charter_1912/charter.webp"),
	preload("res://assets/newspaper/charter_1912/charter_2.webp"),
	preload("res://assets/newspaper/charter_1912/charter_3.webp"),
]

var _page := 0
var _zoom := false
var _open := false
var _reading := false
var _text: Label
var _center: CenterContainer
const READ_PAGES = preload("res://assets/newspaper/charter_1912/reading.json")
var _paper: TextureRect
var _scroll: ScrollContainer
var _status: Label
var _panel: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#262624")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = VBoxContainer.new()
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = 32
	_panel.offset_right = -32
	_panel.offset_top = 20
	_panel.offset_bottom = -20
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(_scroll)
	_center = CenterContainer.new()
	_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_center)
	_paper = TextureRect.new()
	_paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_center.add_child(_paper)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_override("font", preload("res://assets/newspaper/charter_1912/CharterReaderSerif.ttf"))
	_text.add_theme_font_size_override("font_size", 25)
	_text.add_theme_constant_override("line_spacing", 9)
	_text.add_theme_color_override("font_color", Color("#faf9f2"))
	_center.add_child(_text)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_status)
	_status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_status.offset_top = -38
	_status.offset_bottom = -9
	resized.connect(_refresh)
	_open = true
	_refresh()
	if "--verify-print" in OS.get_cmdline_user_args():
		_verify.call_deferred()

func _refresh() -> void:
	if not is_instance_valid(_paper):
		return
	_panel.visible = _open
	_paper.visible = not _reading
	_text.visible = _reading
	_text.custom_minimum_size.x = clampf(size.x - 135, 200, 810)
	_text.text = READ_PAGES.data[_page] if _reading else ""
	_paper.texture = PAGES[_page]
	var area := Vector2(maxf(size.x - 68.0, 100.0), maxf(size.y - 67.0, 100.0))
	var src := _paper.texture.get_size()
	var fit := minf(area.x / src.x, area.y / src.y)
	_paper.custom_minimum_size = src * (maxf(fit * 1.9, 1.0) if _zoom else fit)
	_status.text = ("%d/%d    ← → Page    Space Zoom    R Text    Esc Put down" % [_page + 1, PAGES.size()]) if _open else "E Inspect newspaper"

func _apply_key(key: Key) -> bool:
	if not _open:
		if key != KEY_E:
			return false
		_open = true
	else:
		match key:
			KEY_LEFT: _page = maxi(0, _page - 1)
			KEY_RIGHT: _page = mini(PAGES.size() - 1, _page + 1)
			KEY_SPACE: _zoom = not _zoom
			KEY_R: _reading = not _reading
			KEY_ESCAPE:
				_open = false
				_zoom = false
				_reading = false
			_: return false
	_scroll.scroll_horizontal = 0
	_scroll.scroll_vertical = 0
	_refresh()
	return true

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and _apply_key(event.keycode):
		get_viewport().set_input_as_handled()

func _verify() -> void:
	await get_tree().process_frame
	var fitted := _paper.custom_minimum_size
	var ok := _paper.texture == PAGES[0] and fitted.y > 0
	_apply_key(KEY_RIGHT)
	ok = ok and _paper.texture == PAGES[1]
	_apply_key(KEY_SPACE)
	ok = ok and _paper.custom_minimum_size.y > fitted.y
	_apply_key(KEY_R)
	ok = ok and _text.visible and not _paper.visible and _text.text.contains("第一条")
	_apply_key(KEY_R)
	ok = ok and _paper.visible and not _text.visible
	for i in range(5):
		_apply_key(KEY_RIGHT)
	ok = ok and _page == 3
	_apply_key(KEY_ESCAPE)
	ok = ok and not _panel.visible
	_apply_key(KEY_E)
	ok = ok and _panel.visible and _page == 3 and not _zoom
	print("PRINT_INSPECTION_PASSED" if ok else "PRINT_INSPECTION_FAILED")
	get_tree().quit(0 if ok else 1)
