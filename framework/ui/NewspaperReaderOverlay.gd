class_name NewspaperReaderOverlay
extends CanvasLayer
## Full-screen parchment newspaper reader overlay with WindowFocusMouseGuard modal stack integration.
## Supports front-page masthead view, multi-column body spread, censorship/fuseji metadata,
## keyboard navigation (Left/Right/A/D/PageUp/PageDown/Esc), and hotkey interception.

signal opened(issue_id: String)
signal closed(issue_id: String)
signal page_changed(page_index: int, page_count: int)
signal take_requested(issue_id: String)

const MODAL_ID := &"newspaper_reader"
const BLOCKED_KEYS := [
	KEY_I, KEY_TAB, KEY_B, KEY_F, KEY_H, KEY_Q, KEY_E, KEY_R,
	KEY_1, KEY_2, KEY_3, KEY_4, KEY_5
]

var _issue: NewspaperIssueData = null
var _page_index: int = 0
var _is_open: bool = false
var _allow_take: bool = false
var _modal_id: StringName

var _backdrop: ColorRect
var _sheet: PanelContainer
var _masthead_title: Label
var _masthead_meta: Label
var _page_label: Label
var _content_scroll: ScrollContainer
var _content_box: VBoxContainer
var _prev_btn: Button
var _next_btn: Button
var _take_btn: Button
var _close_btn: Button
var _cover_btn: Button
var _show_cover := false
var _press_theme := Theme.new()


func _ready() -> void:
	_modal_id = StringName("%s_%d" % [MODAL_ID, get_instance_id()])
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	get_viewport().size_changed.connect(_fit_sheet)
	visible = false


func _fit_sheet() -> void:
	if not is_instance_valid(_sheet) or not is_inside_tree():
		return
	var target := Vector2(920, 620)
	var vp := get_viewport()
	if vp != null:
		target = target.min((vp.get_visible_rect().size - Vector2(24, 24)).max(Vector2(320, 240)))
	_sheet.custom_minimum_size = target


func _exit_tree() -> void:
	if _is_open:
		_pop_modal()


func _modal_guard() -> Node:
	return get_node_or_null("/root/WindowFocusMouseGuard")


func _push_modal() -> void:
	var guard := _modal_guard()
	if guard != null and guard.has_method("push_modal"):
		guard.call("push_modal", _modal_id, Callable(self, "close_reader"), {
			"fullscreen": true,
			"keep_captions_visible": false,
		})


func _pop_modal() -> void:
	var guard := _modal_guard()
	if guard != null and guard.has_method("pop_modal"):
		guard.call("pop_modal", _modal_id)


func is_open() -> bool:
	return _is_open


func get_current_issue() -> NewspaperIssueData:
	return _issue


func get_current_page() -> int:
	return _page_index


func open_issue(issue: NewspaperIssueData, allow_take: bool = false) -> bool:
	if issue == null or not issue.validate():
		return false
	_issue = issue
	_fit_sheet()
	_show_cover = false
	_sheet.theme = _press_theme if issue.front_page.has("selection") or NewspaperCatalog.has_issue(issue.issue_id) else null
	_page_index = 0
	_allow_take = allow_take
	_is_open = true
	visible = true
	_push_modal()
	_refresh_page()
	opened.emit(_issue.issue_id)
	return true


func open_issue_by_id(issue_id: String, allow_take: bool = false) -> bool:
	var issue := NewspaperCatalog.get_issue(issue_id)
	return open_issue(issue, allow_take)


func close_reader() -> void:
	if not _is_open:
		return
	var closed_id := _issue.issue_id if _issue != null else ""
	_is_open = false
	visible = false
	_pop_modal()
	closed.emit(closed_id)


func next_page() -> void:
	if not _is_open or _issue == null:
		return
	if _page_index + 1 < _issue.get_page_count():
		_page_index += 1
		_refresh_page()
		page_changed.emit(_page_index, _issue.get_page_count())


func prev_page() -> void:
	if not _is_open or _issue == null:
		return
	if _page_index > 0:
		_page_index -= 1
		_refresh_page()
		page_changed.emit(_page_index, _issue.get_page_count())


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	var guard := _modal_guard()
	if guard != null and not guard.call("is_top_modal", _modal_id):
		return
	if event is InputEventKey:
		var key_ev := event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			var code := key_ev.physical_keycode if key_ev.physical_keycode != KEY_NONE else key_ev.keycode
			match code:
				KEY_LEFT, KEY_A, KEY_PAGEUP:
					prev_page()
					get_viewport().set_input_as_handled()
					return
				KEY_RIGHT, KEY_D, KEY_PAGEDOWN:
					next_page()
					get_viewport().set_input_as_handled()
					return
				KEY_ESCAPE:
					close_reader()
					get_viewport().set_input_as_handled()
					return
			if code in BLOCKED_KEYS:
				get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.05, 0.05, 0.07, 0.78)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.add_child(center)

	_sheet = PanelContainer.new()
	_press_theme.default_font = preload("res://docs/newspaper/proofs/PressText.tres")
	_sheet.name = "ParchmentSheet"
	_sheet.custom_minimum_size = Vector2(920.0, 620.0)
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.953, 0.922, 0.851, 1.0)
	style.border_color = Color(0.18, 0.14, 0.10, 1.0)
	style.set_border_width_all(3)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 20.0
	style.content_margin_bottom = 18.0
	_sheet.add_theme_stylebox_override("panel", style)
	center.add_child(_sheet)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	_sheet.add_child(root_vbox)

	_masthead_title = Label.new()
	_masthead_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_masthead_title.add_theme_font_size_override("font_size", 30)
	_masthead_title.add_theme_color_override("font_color", Color(0.10, 0.09, 0.08))
	root_vbox.add_child(_masthead_title)

	_masthead_meta = Label.new()
	_masthead_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_masthead_meta.add_theme_font_size_override("font_size", 13)
	_masthead_meta.add_theme_color_override("font_color", Color(0.28, 0.24, 0.20))
	root_vbox.add_child(_masthead_meta)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = Color(0.18, 0.14, 0.10)
	root_vbox.add_child(rule)

	_content_scroll = ScrollContainer.new()
	_content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(_content_scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 10)
	_content_scroll.add_child(_content_box)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 12)
	root_vbox.add_child(nav)

	_prev_btn = _make_nav_button("← 上一版", Callable(self, "prev_page"))
	nav.add_child(_prev_btn)

	_page_label = Label.new()
	_page_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.add_theme_font_size_override("font_size", 14)
	_page_label.add_theme_color_override("font_color", Color(0.20, 0.17, 0.14))
	nav.add_child(_page_label)

	_cover_btn = _make_nav_button("看封面", _toggle_cover)
	nav.add_child(_cover_btn)

	_take_btn = _make_nav_button("收入行囊", Callable(self, "_on_take_pressed"))
	nav.add_child(_take_btn)

	_next_btn = _make_nav_button("下一版 →", Callable(self, "next_page"))
	nav.add_child(_next_btn)

	_close_btn = _make_nav_button("合上报纸 [ESC]", Callable(self, "close_reader"))
	nav.add_child(_close_btn)


func _make_nav_button(label_text: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(cb)
	return btn


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close_reader()


func _on_take_pressed() -> void:
	if _issue == null:
		return
	var id := _issue.issue_id
	close_reader()
	take_requested.emit(id)


func _toggle_cover() -> void:
	_show_cover = not _show_cover
	_refresh_page()


func _refresh_page() -> void:
	if _issue == null:
		return
	for child in _content_box.get_children():
		_content_box.remove_child(child)
		child.queue_free()

	_masthead_title.text = _issue.title
	var meta_parts: Array[String] = [
		_issue.publish_date,
		_issue.edition_code,
		"第 %d 号" % _issue.issue_number,
	]
	if not _issue.price_stamp.is_empty():
		meta_parts.append(_issue.price_stamp)
	if not _issue.press_code.is_empty():
		meta_parts.append(_issue.press_code)
	_masthead_meta.text = " ｜ ".join(meta_parts)
	if _issue.front_page.has("selection"):
		var entry: Dictionary = _issue.front_page if _page_index == 0 else _issue.body_sections[_page_index - 1]
		_masthead_meta.text = "%s ｜ 选读 · 原刊第 %d 面" % [_issue.publish_date, entry.selection.folio]

	var total := _issue.get_page_count()
	_page_label.text = "第 %d / %d 版" % [_page_index + 1, total]
	_prev_btn.disabled = _page_index <= 0
	_next_btn.disabled = _page_index >= total - 1
	_take_btn.visible = _allow_take
	# A publisher match alone would put the wrong date and headlines on other issues.
	_cover_btn.visible = (_page_index == 0 and _issue.issue_id == NewspaperCatalog.ISSUE_DELAYED_GAZETTE_094
		and _issue.press_code == "NP-18" and _issue.issue_number == 94)
	_show_cover = _show_cover and _cover_btn.visible
	_cover_btn.text = "读头版" if _show_cover else "看封面"
	_content_scroll.scroll_vertical = 0

	if _show_cover:
		var cover := TextureRect.new()
		cover.texture = load("res://docs/newspaper/proofs/np_18.webp")
		cover.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cover.custom_minimum_size.y = 420
		_content_box.add_child(cover)
	elif _issue.front_page.has("selection"):
		_render_selection()
	elif _page_index == 0:
		_render_front_page()
	else:
		_render_body_section(_issue.body_sections[_page_index - 1])


func _selection_label(parent: Control, value: String, pixels: int) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_constant_override("line_spacing", 4)
	label.add_theme_color_override("font_color", Color(0.14, 0.12, 0.10))
	parent.add_child(label)
	return label


func _render_selection() -> void:
	var entry: Dictionary = _issue.front_page if _page_index == 0 else _issue.body_sections[_page_index - 1]
	var page: Dictionary = entry.selection
	_selection_label(_content_box, page.title, 36 if _page_index == 0 else 28)
	if _page_index == 0:
		_selection_label(_content_box, entry.subhead, 24)
	for block in page.blocks:
		if block is String:
			_selection_label(_content_box, block, 24)
		elif block is Array and not block.is_empty():
			var scroll := ScrollContainer.new()
			scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			_content_box.add_child(scroll)
			var grid := GridContainer.new()
			grid.columns = block[0].size()
			grid.add_theme_constant_override("h_separation", 16)
			scroll.add_child(grid)
			for row in block:
				for cell in row:
					var label := _selection_label(grid, cell, 20)
					label.custom_minimum_size.x = 180


func _render_front_page() -> void:
	var fp: Dictionary = _issue.front_page
	if not _issue.censorship_stamps.is_empty():
		var stamp := Label.new()
		stamp.text = "【检阅戳记】" + " / ".join(_issue.censorship_stamps)
		stamp.add_theme_font_size_override("font_size", 13)
		stamp.add_theme_color_override("font_color", Color(0.62, 0.14, 0.12))
		_content_box.add_child(stamp)

	var hl := Label.new()
	hl.text = str(fp.get("headline", ""))
	hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hl.add_theme_font_size_override("font_size", 24)
	hl.add_theme_color_override("font_color", Color(0.09, 0.08, 0.07))
	_content_box.add_child(hl)

	var sub := str(fp.get("subhead", fp.get("subheadline", "")))
	if not sub.is_empty():
		var sl := Label.new()
		sl.text = sub
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.add_theme_font_size_override("font_size", 16)
		sl.add_theme_color_override("font_color", Color(0.28, 0.22, 0.18))
		_content_box.add_child(sl)

	var lead := Label.new()
	lead.text = str(fp.get("lead", ""))
	lead.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lead.add_theme_font_size_override("font_size", 15)
	lead.add_theme_color_override("font_color", Color(0.14, 0.12, 0.10))
	_content_box.add_child(lead)

	var illus: Dictionary = fp.get("illustration", {}) if fp.get("illustration") is Dictionary else {}
	var cap := str(illus.get("caption", fp.get("illustration_caption", "")))
	if not cap.is_empty():
		var cap_lbl := Label.new()
		cap_lbl.text = "【铜版图注】" + cap
		cap_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cap_lbl.add_theme_font_size_override("font_size", 13)
		cap_lbl.add_theme_color_override("font_color", Color(0.32, 0.26, 0.20))
		_content_box.add_child(cap_lbl)


func _render_body_section(sec: Dictionary) -> void:
	var title := Label.new()
	title.text = str(sec.get("section_title", "正文"))
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.10, 0.09, 0.08))
	_content_box.add_child(title)

	var cols_box := HBoxContainer.new()
	cols_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols_box.add_theme_constant_override("separation", 18)
	_content_box.add_child(cols_box)

	var col_count := clampi(int(sec.get("column_count", 2)), 1, 3)
	var col_nodes: Array[VBoxContainer] = []
	for _i in range(col_count):
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 8)
		cols_box.add_child(col)
		col_nodes.append(col)

	var articles: Array = sec.get("articles", [])
	for idx in range(articles.size()):
		var art: Dictionary = articles[idx]
		var target_col: VBoxContainer = col_nodes[idx % col_count]
		var a_hl := Label.new()
		a_hl.text = str(art.get("headline", ""))
		a_hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		a_hl.add_theme_font_size_override("font_size", 16)
		a_hl.add_theme_color_override("font_color", Color(0.11, 0.10, 0.09))
		target_col.add_child(a_hl)

		var body := Label.new()
		body.text = str(art.get("body", ""))
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", 14)
		body.add_theme_color_override("font_color", Color(0.16, 0.14, 0.12))
		target_col.add_child(body)
