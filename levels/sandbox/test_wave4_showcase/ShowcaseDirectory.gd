extends CanvasLayer
## Modal zone directory for the Wave 4 Dream-City & Ecology Showcase Hall.
## Registered with /root/WindowFocusMouseGuard via push_modal / pop_modal.

signal travel_zone(zone_index: int)
signal reset_zone_requested

const Palette := preload("res://framework/ui/WhiteboxHudTheme.tres")
const ID := &"wave4_showcase_directory"

const ZONES := [
	{
		"index": 1,
		"key": "1",
		"code": "Z1",
		"title": "报刊与明灯核验亭",
		"subtitle": "BroadsheetStack + DeskLamp + NewspaperInspectionBridge (Rule I-03)",
	},
	{
		"index": 2,
		"key": "2",
		"code": "Z2",
		"title": "统一物理与配重实验室",
		"subtitle": "PhysicalObjectProfile (纸捆 / 橡木桌 / 铁手推车) + PhysicsCalculator",
	},
	{
		"index": 3,
		"key": "3",
		"code": "Z3",
		"title": "长链重演与结构变形室",
		"subtitle": "ParityReenactmentScenario (NP-04/NP-18) + 隔舱位移 & F5 复位",
	},
	{
		"index": 4,
		"key": "4",
		"code": "Z4",
		"title": "雨世界生态缸",
		"subtitle": "EcologyWorldState + PaperMoth / PipeCrawler / LanternSlug",
	},
	{
		"index": 5,
		"key": "5",
		"code": "Z5",
		"title": "侘寂幻梦之城露台",
		"subtitle": "DreamCityAtmosphere + WabiSabiMaterial (1/2/3 实时氛围切换)",
	},
]

var _buttons: Array[Button] = []
var _guard: Node
var _reset_button: Button


static func zone_badge(zone_index: int) -> String:
	for z in ZONES:
		if int(z["index"]) == zone_index:
			return "%s · %s" % [String(z["code"]), String(z["title"])]
	return "HUB · 中央廊桥入口"


func _ready() -> void:
	layer = 95
	hide()
	_guard = get_node_or_null("/root/WindowFocusMouseGuard")

	var veil := ColorRect.new()
	veil.color = Color("06111bbd")
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.add_child(center)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Palette.box(Palette.background, Vector2(24, 18), 12, Palette.line))
	center.add_child(card)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 8)
	card.add_child(root_col)

	root_col.add_child(Palette.label("Wave 4 幻梦之城与生态演示厅  /  分区索引", 20, Palette.heading))
	root_col.add_child(Palette.label(
		"0 中央入口 · 1–5 传送至对应展区 · F5 复位当前展区 · Esc / M 关闭",
		12,
		Palette.mint
	))

	_buttons.clear()
	for z in ZONES:
		var idx := int(z["index"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		root_col.add_child(row)

		var btn := Palette.button("[%s] %s  %s" % [String(z["key"]), String(z["code"]), String(z["title"])], false, 13)
		btn.custom_minimum_size.x = 240
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_choose.bind(idx))
		row.add_child(btn)
		_buttons.append(btn)

		var desc := Palette.label(String(z["subtitle"]), 12, Palette.muted)
		desc.custom_minimum_size.x = 420
		row.add_child(desc)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root_col.add_child(footer)

	var hub_btn := Palette.button("[0] HUB  返回中央入口", false, 13)
	hub_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hub_btn.pressed.connect(_choose.bind(0))
	footer.add_child(hub_btn)
	_buttons.append(hub_btn)

	_reset_button = Palette.button("[F5] 复位当前展区", false, 13)
	_reset_button.pressed.connect(_trigger_reset)
	footer.add_child(_reset_button)


func open(current_zone: int = 0) -> void:
	if is_instance_valid(_guard) and _guard.has_method("push_modal"):
		_guard.push_modal(ID, close)
	show()
	var idx := (current_zone - 1) if (current_zone >= 1 and current_zone <= ZONES.size()) else (_buttons.size() - 1)
	_select(idx)


func close() -> void:
	if not visible:
		return
	hide()
	if is_instance_valid(_guard) and _guard.has_method("pop_modal"):
		_guard.pop_modal(ID)


func _exit_tree() -> void:
	if visible:
		close()


func _select(index: int) -> void:
	if _buttons.is_empty():
		return
	var clamped := posmod(index, _buttons.size())
	for i in _buttons.size():
		if is_instance_valid(_buttons[i]):
			Palette.style_button(_buttons[i], i == clamped, 13)
	if is_instance_valid(_buttons[clamped]):
		_buttons[clamped].grab_focus()


func _choose(zone_index: int) -> void:
	close()
	travel_zone.emit(zone_index)


func _trigger_reset() -> void:
	close()
	reset_zone_requested.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if is_instance_valid(_guard) and _guard.has_method("is_top_modal") and not _guard.is_top_modal(ID):
		return
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_ESCAPE, KEY_M:
			close()
			get_viewport().set_input_as_handled()
		KEY_0, KEY_KP_0:
			_choose(0)
			get_viewport().set_input_as_handled()
		KEY_1, KEY_KP_1:
			_choose(1)
			get_viewport().set_input_as_handled()
		KEY_2, KEY_KP_2:
			_choose(2)
			get_viewport().set_input_as_handled()
		KEY_3, KEY_KP_3:
			_choose(3)
			get_viewport().set_input_as_handled()
		KEY_4, KEY_KP_4:
			_choose(4)
			get_viewport().set_input_as_handled()
		KEY_5, KEY_KP_5:
			_choose(5)
			get_viewport().set_input_as_handled()
		KEY_F5:
			_trigger_reset()
			get_viewport().set_input_as_handled()
