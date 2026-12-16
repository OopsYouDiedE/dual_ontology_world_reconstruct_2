extends Control
## 报刊阅览入口。图版与按期排版的正文共用此场景。
const PAGES: Array[Texture2D] = [
	preload("res://assets/newspaper/charter_1912/cover.webp"),
	preload("res://assets/newspaper/charter_1912/charter.webp"),
	preload("res://assets/newspaper/charter_1912/charter_2.webp"),
	preload("res://assets/newspaper/charter_1912/charter_3.webp"),
]

const PROOFS = preload("res://assets/newspaper/proofs/index.json")
const FACE = preload("res://assets/newspaper/proofs/PressText.tres")
const DIRECTORY := "res://assets/newspaper/proofs/"
enum Scale { FIT, WIDTH, ACTUAL }

var _publication := 20
var _page := 0
var _scale := Scale.FIT
var _picker: OptionButton
var _bar: HFlowContainer
var _read_btn: Button
var _zoom_btn: Button
var _open := false
var _reading := false
var _text: Label
var _center: CenterContainer
const READ_PAGES = preload("res://assets/newspaper/charter_1912/reading.json")
var _paper: TextureRect
var _scroll: ScrollContainer
var _status: Label
var _panel: VBoxContainer

var _reader := NewspaperReaderOverlay.new()
var _catalog := PopupPanel.new()
var _query := LineEdit.new()
var _results := ItemList.new()
var _issues: Array = []


func _build_catalog() -> void:
	add_child(_reader)
	add_child(_catalog)
	var box := VBoxContainer.new()
	_catalog.add_child(box)
	_query.placeholder_text = "搜索刊名、日期、档号或主标题"
	box.add_child(_query)
	_results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_results)
	for id in NewspaperCatalog.list_issue_ids():
		var issue := NewspaperCatalog.get_issue(id)
		_issues.append([id, issue.title, issue.front_page.headline])
	const PATH := "res://artifacts/press/issues.catalog"
	if FileAccess.file_exists(PATH):
		var rows = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if rows is Array:
			_issues.append_array(rows)
	else:
		var hint := Label.new()
		hint.text = "更多期次请先运行 python -X utf8 tools/press/typeset.py"
		box.add_child(hint)
	_query.text_changed.connect(_filter)
	_query.text_submitted.connect(func(_value: String):
		if _results.item_count > 0:
			_open_result(0))
	_results.item_activated.connect(_open_result)
	_button("按期阅读", func():
		_filter(_query.text)
		_catalog.popup_centered_ratio(0.75)
		_query.grab_focus()
		_query.select_all())


func _filter(query: String) -> void:
	_results.clear()
	for row: Array in _issues:
		var caption := "　".join(row)
		if query.is_empty() or caption.containsn(query.strip_edges()):
			var index := _results.add_item(caption)
			_results.set_item_metadata(index, row[0])


func _open_result(index: int) -> void:
	var id: String = _results.get_item_metadata(index)
	_catalog.hide()
	if not _reader.open_issue_by_id(id):
		_status.text = "无法读取 %s，请重新生成阅读稿。" % id


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#242523")
	theme = Theme.new()
	theme.default_font = FACE
	theme.default_font_size = 17
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = VBoxContainer.new()
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = 32
	_panel.offset_right = -32
	_panel.offset_top = 20
	_panel.offset_bottom = -44
	_panel.add_theme_constant_override("separation", 12)
	_bar = HFlowContainer.new()
	_bar.alignment = FlowContainer.ALIGNMENT_CENTER
	_bar.add_theme_constant_override("h_separation", 10)
	_panel.add_child(_bar)
	_button("←", _apply_key.bind(KEY_LEFT))
	_picker = OptionButton.new()
	_picker.focus_mode = Control.FOCUS_NONE
	_picker.get_popup().add_theme_font_override("font", FACE)
	_bar.add_child(_picker)
	for record: Dictionary in PROOFS.data:
		_picker.add_item(record.id + "　" + record.name)
	_picker.add_item("1912　帝国官报　宪章")
	_picker.item_selected.connect(_select)
	_button("→", _apply_key.bind(KEY_RIGHT))
	_zoom_btn = _button("适宽", _apply_key.bind(KEY_SPACE))
	_read_btn = _button("阅读底稿", _apply_key.bind(KEY_R))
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
	_paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_center.add_child(_paper)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 25)
	_text.add_theme_constant_override("line_spacing", 9)
	_text.add_theme_color_override("font_color", Color("#faf9f2"))
	_center.add_child(_text)
	_status = Label.new()
	_status.add_theme_color_override("font_color", Color("#ded4bf"))
	_status.add_theme_font_size_override("font_size", 15)
	_status.clip_text = true
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_status)
	_status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_status.offset_top = -38
	_status.offset_bottom = -9
	_scroll.resized.connect(_layout_page)
	_build_catalog()
	_open = true
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--press="):
			for i in PROOFS.data.size():
				if PROOFS.data[i].id == arg.trim_prefix("--press="):
					_publication = i
	if "--verify-print" in args or "--press=1912" in args:
		_publication = PROOFS.data.size()
	_select(_publication)
	if "--verify-print" in args:
		_verify.call_deferred()
	elif "--verify-proofs" in args:
		_verify_proofs.call_deferred()


func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(54, 36)
	button.pressed.connect(action)
	_bar.add_child(button)
	return button


func _select(index: int) -> void:
	_publication = index
	_picker.select(index)
	_page = 0
	_scale = Scale.FIT
	_refresh()


func _layout_page() -> void:
	if not _paper.texture:
		return
	var area := (_scroll.size - Vector2(22, 12)).max(Vector2(100, 100))
	var src := _paper.texture.get_size()
	var factor := minf(area.x / src.x, area.y / src.y)
	if _scale == Scale.WIDTH:
		factor = area.x / src.x
	elif _scale == Scale.ACTUAL:
		factor = 1.0
	_paper.custom_minimum_size = (src * factor).floor()
	_text.custom_minimum_size.x = minf(area.x, 810)


func _refresh() -> void:
	_panel.visible = _open
	_paper.visible = not _reading
	_text.visible = _reading
	_read_btn.text = "返回图版  R" if _reading else "阅读底稿  R"
	_zoom_btn.disabled = _reading
	_zoom_btn.text = ["适宽", "原大", "整页"][_scale] + "  Space"
	_scroll.scroll_horizontal = 0
	_scroll.scroll_vertical = 0
	if _publication == PROOFS.data.size():
		_text.text = READ_PAGES.data[_page] if _reading else ""
		_paper.texture = PAGES[_page]
		_status.text = "1912　帝国官报　｜　第 %d / 4 页" % (_page + 1)
	else:
		var entry: Dictionary = PROOFS.data[_publication]
		var leaf: Dictionary = entry if _page == 0 else entry.continuations[_page - 1]
		_text.text = leaf.reading if _reading else ""
		_paper.texture = load(DIRECTORY + leaf.file)
		_status.text = "%s　%s　｜　%s　｜　%s" % [entry.date, entry.issue, entry.theme, entry.status]
		if entry.has("continuations"):
			_status.text += "　%d / %d" % [_page + 1, entry.continuations.size() + 1]
	_status.text = _status.text + "　　 Esc 放下" if _open else "E 重新查看"
	_layout_page()


func _apply_key(key: Key) -> bool:
	if not _open:
		if key != KEY_E:
			return false
		_open = true
	else:
		match key:
			KEY_LEFT, KEY_RIGHT:
				var step := 1 if key == KEY_RIGHT else -1
				if _publication < PROOFS.data.size():
					var limit: int = PROOFS.data[_publication].get("continuations", []).size()
					if _page + step >= 0 and _page + step <= limit:
						_page += step
						_refresh()
						return true
					_select(wrapi(_publication + step, 0, PROOFS.data.size()))
					return true
				_page = clampi(_page + step, 0, PAGES.size() - 1)
			KEY_SPACE:
				if not _reading:
					_scale = ((_scale + 1) % 3) as Scale
			KEY_R: _reading = not _reading
			KEY_ESCAPE:
				_open = false
				_scale = Scale.FIT
				_reading = false
			_: return false
	_refresh()
	return true


func _unhandled_key_input(event: InputEvent) -> void:
	if _reader.is_open() or _catalog.visible:
		return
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
	ok = ok and _panel.visible and _page == 3 and _scale == Scale.FIT
	print("PRINT_INSPECTION_PASSED" if ok else "PRINT_INSPECTION_FAILED")
	get_tree().quit(0 if ok else 1)


func _verify_proofs() -> void:
	await get_tree().process_frame
	var ok: bool = PROOFS.data.size() == 39 and not FACE.base_font.allow_system_fallback and _picker.item_count == 40
	var missing := {}
	for i in _picker.item_count:
		_select(i)
		var before := ok
		var caption := _picker.get_item_text(i) + _status.text + _zoom_btn.text + _read_btn.text
		if i < 39:
			var record: Dictionary = PROOFS.data[i]
			var code := "NP-%02d" % (i + 1) if i < 38 else "SP-01"
			ok = ok and code == record.id and _paper.texture != null
			ok = ok and _paper.texture.get_width() == 1800
			# Chromium rounds the clip outwards before scaling by 1.8.
			ok = ok and absf(_paper.texture.get_height() - record.height * 1.8) < 3.0
			ok = ok and _paper.custom_minimum_size.y <= _scroll.size.y
			if before and not ok:
				print("Fit failed: ", record.id, " ", _paper.texture.get_size(), " ", _paper.custom_minimum_size)
		_apply_key(KEY_SPACE)
		_apply_key(KEY_SPACE)
		ok = ok and _paper.custom_minimum_size == _paper.texture.get_size()
		_apply_key(KEY_R)
		ok = ok and _text.visible and not _paper.visible and not _text.text.is_empty()
		if before and not ok:
			print("Record failed ", i, " ", _text.text.length(), " ", _paper.custom_minimum_size)
		for c in caption + _text.text + _read_btn.text + _zoom_btn.text:
			if c != "\n" and not FACE.has_char(c.unicode_at(0)):
				missing[c] = true
		_apply_key(KEY_R)
	_select(18)
	_apply_key(KEY_R)
	for leaf in range(4):
		ok = ok and _publication == 18 and _page == leaf and _paper.texture.get_width() == 1800
		ok = ok and _text.text.length() > 400
		for c in _text.text:
			if c not in ["\n", "\t"] and not FACE.has_char(c.unicode_at(0)):
				missing[c] = true
		if leaf < 3:
			_apply_key(KEY_RIGHT)
	_apply_key(KEY_LEFT)
	ok = ok and _page == 2
	_apply_key(KEY_R)
	_select(0)
	_apply_key(KEY_LEFT)
	ok = ok and _publication == 38
	_apply_key(KEY_RIGHT)
	ok = ok and _publication == 0
	var reader := NewspaperReaderOverlay.new()
	add_child(reader)
	for issue_id in NewspaperCatalog.list_issue_ids():
		if not reader.open_issue_by_id(issue_id):
			ok = false
			continue
		var has_cover := issue_id == NewspaperCatalog.ISSUE_DELAYED_GAZETTE_094
		ok = ok and reader._cover_btn.visible == has_cover
		if has_cover:
			reader._cover_btn.pressed.emit()
			ok = ok and reader._content_box.get_child(0) is TextureRect
			reader._cover_btn.pressed.emit()
			ok = ok and reader._content_box.get_child(0) is Label
		for page in reader.get_current_issue().get_page_count():
			ok = ok and reader.get_current_page() == page
			for label in reader._sheet.find_children("*", "Label", true, false):
				for c in label.text:
					if c != "\n" and not FACE.has_char(c.unicode_at(0)):
						missing[c] = true
			reader.next_page()
		reader.close_reader()
	reader.queue_free()
	ok = ok and missing.is_empty()
	print("PROOFS_PASSED" if ok else "PROOFS_FAILED", " count=", PROOFS.data.size(), " missing=", missing)
	get_tree().quit(0 if ok else 1)
