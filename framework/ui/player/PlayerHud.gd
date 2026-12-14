extends Control
## Presentation only. The scene provides its title and contextual instructions.
const Tuning := preload("res://gameplay/player/GameFeel.tres")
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
var _placement: Node
var _info: Array
var _mounted: String
var _elapsed := 0.0
var _expanded := false
var _detail_key := Palette.label("F3  详情", 12, Palette.muted)
var _options: Control
var _cart_panel := PanelContainer.new()
var _cart_slots: Array[ColorRect] = []
var _jet_panel := PanelContainer.new()
var _jet_time := Palette.label("", 14, Palette.text)
var _jet_bar := ProgressBar.new()
var _jet_fill := Palette.box(Palette.mint, Vector2.ZERO, 3)
var _photo_panel := PanelContainer.new()
var _photo := TextureRect.new()
var _photo_label := Palette.label("", 13, Color("252525"))

func _box(node: PanelContainer, content: Control, padding: Vector2) -> void:
	node.mouse_filter = MOUSE_FILTER_IGNORE
	content.mouse_filter = MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel", Palette.box(Palette.background, padding))
	node.add_child(content)
	add_child(node)

func setup(level: Node, player: ShoulderPlayer3D, info: Array, mounted: String, placement: Node) -> void:
	name = "PlayerHud"
	_level = level
	_placement = placement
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
	var timer := HBoxContainer.new()
	timer.add_theme_constant_override("separation", 10)
	_box(_jet_panel, timer, Vector2(12, 8))
	_jet_panel.hide()
	timer.add_child(Palette.label("Q  弹射", 15, Palette.heading))
	_jet_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_jet_bar.custom_minimum_size = Vector2(136, 8)
	_jet_bar.size_flags_vertical = SIZE_SHRINK_CENTER
	_jet_bar.max_value = 1.0
	_jet_bar.step = 0.0
	_jet_bar.show_percentage = false
	_jet_bar.add_theme_stylebox_override("background", Palette.box(Palette.line, Vector2.ZERO, 3))
	_jet_bar.add_theme_stylebox_override("fill", _jet_fill)
	timer.add_child(_jet_bar)
	_jet_time.custom_minimum_size.x = 46
	timer.add_child(_jet_time)
	var print_column := VBoxContainer.new()
	_box(_photo_panel, print_column, Vector2.ZERO)
	_photo_panel.add_theme_stylebox_override("panel", Palette.box(Color("f3f3f3"), Vector2(7, 7), 3, Color("252525")))
	_photo_panel.hide()
	_photo.mouse_filter = MOUSE_FILTER_IGNORE
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	print_column.add_child(_photo)
	print_column.add_child(_photo_label)
	var deck := VBoxContainer.new()
	_box(_cart_panel, deck, Vector2(12, 9))
	_cart_panel.visible = false
	deck.add_child(Palette.label("车头", 12, Palette.muted))
	var cells := GridContainer.new()
	cells.columns = 2
	cells.mouse_filter = MOUSE_FILTER_IGNORE
	deck.add_child(cells)
	for i in 6:
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(22, 22)
		cell.mouse_filter = MOUSE_FILTER_IGNORE
		_cart_slots.append(cell)
		cells.add_child(cell)
	deck.add_child(Palette.label("扶手", 12, Palette.muted))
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

func set_guide(title: String, hint: String, mounted: String) -> void:
	_info = [title, hint]
	_mounted = mounted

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

func _sync_cart(grid: Node, exploring: bool) -> void:
	_cart_panel.visible = exploring and grid.visible and grid.on_cart and grid.cart_cell >= 0 and not panel.visible
	if not _cart_panel.visible:
		return
	_cart_panel.position = Vector2(Palette.margin, _guide.position.y + _guide.size.y + 10)
	for index in _cart_slots.size():
		var color := Palette.accent if grid.occupied_cells & (1 << index) else Palette.line
		if index == grid.cart_cell:
			color = Palette.mint if grid.valid else Palette.danger
		_cart_slots[index].color = color


func _sync_jet_timer() -> void:
	_jet_panel.visible = _player.water_release_ready() and not _level._has_active_modal()
	if not _jet_panel.visible:
		return
	var fraction: float = _player.water_volume.remaining_fraction()
	_jet_bar.value = fraction
	_jet_fill.bg_color = Palette.mint if fraction > 0.3 else Palette.accent
	_jet_time.text = "%.1f 秒" % (ceilf(fraction * _player.water_volume.WINDOW * 10) * 0.1)
	_jet_panel.position = ((size - _jet_panel.size) * Vector2(0.5, 0.79)).round()


func _sync_photo(exploring: bool) -> void:
	var tool := _player.field_tool
	var still: Texture2D
	if exploring and size.y >= 420 and is_instance_valid(tool) and tool.has_method("photo_preview"):
		still = tool.photo_preview()
	_photo_panel.visible = still != null
	if not still:
		_photo.texture = null
		return
	var width := clampf(size.y * 0.19, 110, 166)
	_photo_label.text = tool.photo_caption()
	_photo.texture = still
	_photo.custom_minimum_size = Vector2(width, width * still.get_height() / still.get_width()).round()
	_photo_panel.reset_size()
	_photo_panel.position = Vector2(size.x - Palette.margin - _photo_panel.size.x, 122)


func _process(dt: float) -> void:
	if not is_instance_valid(_player):
		return
	_sync_jet_timer()
	_elapsed -= dt
	if _elapsed > 0.0:
		return
	_elapsed = 0.05
	var modal: bool = _level._has_active_modal()
	var exploring := _player.state == ShoulderPlayer3D.EXPLORE and not modal
	_sync_cart(_placement, exploring)
	_sync_photo(exploring)
	_actions.visible = exploring
	_detail_key.visible = not modal
	_sync_details(not modal)
	var tool := _player.field_tool
	if modal and is_instance_valid(tool) and tool.has_method("finder_title") and not tool.finder_title().is_empty():
		_header.show()
		_guide.show()
		_title.text = tool.finder_title()
		_hint(tool.hint())
		_layout()
		return
	var surface := _player.state == ShoulderPlayer3D.TABLE_FOCUS
	_header.visible = exploring or surface
	_guide.visible = _header.visible
	if not _guide.visible:
		return
	var locked := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var mode_text := "鼠标转向    Esc / `  释放" if locked else "单击画面或 F1  锁定"
	if panel.visible:
		mode_text = "F3  关闭详情"
	elif not locked and not _level._modal_guard().can_capture_mouse():
		mode_text = "右键拖动视角"
	if size.x < 600:
		mode_text = "Esc / `  释放" if locked else "自由鼠标"
	var title := str(_info[0])
	var hint := str(_info[1])
	var action: StringName = _placement.inventory.active_hand_action() if is_instance_valid(_placement) else &""
	var drop_key := Tuning.place_label if action == &"place" else OS.get_keycode_string(Tuning.key_drop)
	var swap_key := OS.get_keycode_string(Tuning.key_swap)
	var exchange := OS.get_keycode_string(Tuning.key_quick) + "+" + swap_key
	if surface:
		if _level.has_method("surface_hint"):
			hint = _level.surface_hint()
			title = _level.surface_title() if _level.has_method("surface_title") else "桌面摆放"
		elif _level.has_method("is_dragging_item"):
			hint = "单击  取放     长按  拖动     R  旋转     右键 / Esc  返回"
		else:
			hint = "左键  选子 / 落子     右键 / Esc  返回"
	elif _player.is_mounted_on_prop():
		hint = _mounted
		if _player.mounted_prop.has_method("is_being_ridden") and _player.mounted_prop.is_being_ridden():
			hint = "W  蹬地     S  刹车     A / D  转向     空格  跳离     E  停止骑行"
	elif _player.is_riding_ball():
		hint = "WASD  保持平衡     空格  跳离"
	elif _player.is_carrying_two_handed():
		hint = "%s  放下" % Tuning.place_label
		if _player.held_two_handed.has_method("deploy_smart"):
			hint = "%s  架设     %s  放下" % [Tuning.place_label, drop_key]
		elif _player._is_prop_throwable(_player.held_two_handed):
			hint = "%s  放置     %s  轻投 · 按住蓄力" % [Tuning.place_label, Tuning.throw_label]
	elif is_instance_valid(_player.field_tool):
		hint = _player.field_tool.hint()
	elif action == &"toggle_lantern":
		hint = "%s  开关提灯     %s  切换腰挂" % [Tuning.place_label, swap_key]
	elif action == &"support":
		hint = "副手持有     %s  换至主手" % exchange
		if _player._lantern_is_carried():
			hint = "%s  开关提灯     %s  换至主手" % [OS.get_keycode_string(Tuning.key_lamp), exchange]
	elif not hint.contains("背包"):
		hint += "     %s  背包" % OS.get_keycode_string(Tuning.key_bag)
	var grid: Node = _placement
	if is_instance_valid(grid) and grid.visible and not modal and exploring:
		if not grid.deployment.is_empty() and _level.has_method("deployment_hint"):
			hint = _level.deployment_hint(grid.deployment) + ("     %s  放下" % drop_key if grid.valid else "")
		elif grid.on_table and _can_place_on_table():
			var place_hint := "%s  放上桌面 · 第 %d 层" % [drop_key, grid.surface_tier + 1]
			var cycle_hint := "     %s  换格" % OS.get_keycode_string(Tuning.key_rotate)
			if grid.target_table in grid.editor.display_desks:
				hint = place_hint if grid.valid else "桌格被占用"
			else:
				var interact := OS.get_keycode_string(Tuning.key_interact)
				hint = "%s     %s  精细摆放" % [place_hint, interact] if grid.valid else "%s  检查桌面空位" % interact
			hint += cycle_hint
			if action == &"toggle_lantern":
				hint += "     %s  开关提灯" % Tuning.place_label
		elif grid.on_cart and grid.occupied_cells == 0b111111:
			hint = "车斗已满，先从侧面取下货物"
		elif grid.on_cart and grid.cart_cell >= 0:
			hint = ("%s  装车 · 第 %d 层" % [drop_key, grid.surface_tier + 1] if grid.valid else "车格被占用") + "     %s  换格" % OS.get_keycode_string(Tuning.key_rotate)
		elif grid.can_cycle() and not grid.on_table:
			hint = ("%s  放置" % drop_key if grid.valid else "位置被占用") + "     %s  换格" % OS.get_keycode_string(Tuning.key_rotate)
		elif not grid.valid and is_instance_valid(_player.field_tool):
			hint = _player.field_tool.hint()
		elif not grid.valid:
			hint = "落点受阻，移动或转向选择空位"
		elif grid.on_cart:
			hint = "%s  放入车斗" % drop_key
		elif not _player.is_carrying_two_handed():
			hint += "     %s  卸下" % drop_key if is_instance_valid(_player.field_tool) else "     %s  放下" % drop_key
	if exploring and is_instance_valid(_player.water_volume) and not _player.is_mounted_on_prop() and not _player.is_riding_ball():
		var water_hint: String = _player.water_volume.guide(_player)
		if not water_hint.is_empty():
			hint = water_hint
	if exploring and _player._throw_held:
		hint = "松开%s  投出     %s  取消投掷" % [Tuning.throw_label, Tuning.place_label]
	elif exploring and _player._throw_cancelled:
		hint = "已取消投掷，松开%s" % Tuning.throw_label
	if exploring and not _player.is_mounted_on_prop() and not _player.is_riding_ball() and _player.is_hand_item_locked():
		hint = "手中物品已锁定     I  打开背包     L  指向物品解锁"
	if _title.text != title or _mode.text != mode_text:
		_title.text = title
		_mode.text = mode_text
		_layout()
	_hint(hint)


func _can_place_on_table() -> bool:
	var hand: Dictionary = _placement.editor.get_active_hand_placement()
	return not hand.is_empty() and hand.item.get("allow_table_place", true)
