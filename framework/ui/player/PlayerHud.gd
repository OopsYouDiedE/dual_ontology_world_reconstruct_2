extends Control
## Presentation only. The scene provides its title and contextual instructions.
const Palette := preload("res://framework/ui/WhiteboxHudTheme.tres")
signal pause_requested
var panel := PanelContainer.new()
var details := Palette.label("", 13, Palette.text)
var _header := PanelContainer.new()
var _guide := PanelContainer.new()
var _actions := HBoxContainer.new()
var _keys := HBoxContainer.new()
var _mode := Palette.label("", 13, Palette.mint)
var _title := Palette.label("", 18, Palette.heading)
var _last_hint := ""
var _player: ShoulderPlayer3D
var _level: Node
var _info: Array
var _mounted: String
var _elapsed := 0.0
var _expanded := false
var _detail_key := Palette.label("F3  详情", 12, Palette.muted)
var _options: Control

func _box(node: PanelContainer, content: Control, padding: Vector2) -> void:
	node.mouse_filter = MOUSE_FILTER_IGNORE
	content.mouse_filter = MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel", Palette.box(Palette.background, padding))
	node.add_child(content)
	add_child(node)

func setup(level: Node, player: ShoulderPlayer3D, info: Array, mounted: String) -> void:
	name = "PlayerHud"
	_level = level
	_player = player
	_info = info
	_mounted = mounted
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_box(_header, row, Vector2(15, 9))
	var mark := ColorRect.new()
	mark.color = Palette.accent
	mark.custom_minimum_size.x = 4
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(mark)
	row.add_child(_title)
	row.add_child(_detail_key)
	_header.position = Vector2(Palette.margin, Palette.margin)
	_keys.add_theme_constant_override("separation", 8)
	_box(_guide, _keys, Vector2(12, 9))
	_actions.mouse_filter = MOUSE_FILTER_IGNORE
	_actions.add_theme_constant_override("separation", 8)
	add_child(_actions)
	var mode_box := PanelContainer.new()
	mode_box.mouse_filter = MOUSE_FILTER_IGNORE
	mode_box.add_theme_stylebox_override("panel", Palette.box(Palette.background))
	mode_box.add_child(_mode)
	_actions.add_child(mode_box)
	var menu := Palette.button("Esc   菜单")
	menu.focus_mode = FOCUS_NONE
	menu.pressed.connect(func(): pause_requested.emit())
	_actions.add_child(menu)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box(panel, scroll, Vector2(15, 12))
	scroll.mouse_filter = MOUSE_FILTER_STOP
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(details)
	panel.hide()
	resized.connect(_layout)

func toggle_details() -> void:
	_expanded = not _expanded
	_options = _level.find_child("RightConfigPanel", true, false)
	_sync_details(not _level._has_active_modal())
	_layout()

func _sync_details(available: bool) -> void:
	panel.visible = _expanded and available
	if is_instance_valid(_options):
		_options.visible = panel.visible

func _layout() -> void:
	_header.reset_size()
	_guide.reset_size()
	_actions.reset_size()
	_actions.position = Vector2(size.x - Palette.margin - _actions.size.x, Palette.margin)
	_guide.position = Vector2(Palette.margin, Palette.margin + _header.size.y + 8)
	panel.position = Vector2(Palette.margin, _guide.position.y + _guide.size.y + 10)
	panel.size = Vector2(clampf(size.x * 0.39, 230, 540), maxf(100, size.y - panel.position.y - 118))

func _hint(text: String) -> void:
	if _last_hint == text:
		return
	_last_hint = text
	for child in _keys.get_children():
		child.free()
	for entry in text.split("     ", false):
		var pair := entry.split("  ", false, 1)
		if pair.size() == 2:
			var key := Palette.label(pair[0], 12, Palette.well)
			key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			key.add_theme_stylebox_override("normal", Palette.box(Palette.accent, Vector2(6, 2), 4))
			_keys.add_child(key)
		_keys.add_child(Palette.label(pair[-1], Palette.font_size, Palette.text))
	_layout()

func _process(dt: float) -> void:
	_elapsed -= dt
	if _elapsed > 0.0 or not is_instance_valid(_player):
		return
	_elapsed = 0.05
	var modal: bool = _level._has_active_modal()
	var exploring := _player.state == ShoulderPlayer3D.EXPLORE and not modal
	_actions.visible = exploring
	_detail_key.visible = not modal
	_sync_details(not modal)
	var surface := _player.state == ShoulderPlayer3D.TABLE_FOCUS
	_header.visible = exploring or surface
	_guide.visible = _header.visible
	if not _guide.visible:
		return
	var locked := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var mode_text := "视角已锁定    Esc  释放" if locked else "右键拖动视角     F1  锁定"
	if size.x < 600:
		mode_text = "Esc  释放" if locked else "右键拖动"
	var title := str(_info[0])
	var hint := str(_info[1])
	if surface:
		if _level.has_method("surface_hint"):
			hint = _level.surface_hint()
			title = "桌面摆放"
		elif _level.has_method("is_dragging_item"):
			hint = "单击  取放     长按  拖动     R  旋转     Esc  返回"
		else:
			hint = "左键  选子 / 落子     Esc  返回"
	elif _player.is_mounted_on_prop():
		hint = _mounted
	elif _player.is_riding_ball():
		hint = "WASD  保持平衡     空格  跳离"
	elif _player.is_carrying_two_handed():
		hint = "Q  放下"
		if _player.held_two_handed.has_method("deploy_smart"):
			hint = "F  架设     Q  放下"
		elif _player.held_two_handed.has_method("is_throwable") and _player.held_two_handed.is_throwable():
			hint = "左键  蓄力投掷     右键  取消     Q  放下"
	elif not hint.contains("Tab"):
		hint += "     Tab  背包"
	if _title.text != title or _mode.text != mode_text:
		_title.text = title
		_mode.text = mode_text
		_layout()
	_hint(hint)
