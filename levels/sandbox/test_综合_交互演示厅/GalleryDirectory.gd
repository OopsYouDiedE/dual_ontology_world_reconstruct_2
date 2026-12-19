extends CanvasLayer
## Modal directory grouped by functional zones, preserving legacy _buttons[0..11] contract.
signal travel(station: int)
signal travel_giant
signal reset_bay_requested
signal toggle_telemetry_requested

const Palette := preload("res://framework/ui/WhiteboxHudTheme.tres")
const Design := preload("GalleryDesign.gd")
const ID := &"gallery_directory"

## Functional zone groupings covering all 11 bays + Giant Swing.
const ZONES := [
	{
		"code": "A",
		"name": "基础交互与陈列",
		"column": 0,
		"entries": [
			{"station": 1, "giant": false, "key": "1"},
			{"station": 2, "giant": false, "key": "2"},
			{"station": 3, "giant": false, "key": "3"},
		],
	},
	{
		"code": "B",
		"name": "搬运与力学",
		"column": 0,
		"entries": [
			{"station": 5, "giant": false, "key": "5"},
			{"station": 6, "giant": false, "key": "6"},
			{"station": 8, "giant": false, "key": "8"},
		],
	},
	{
		"code": "C",
		"name": "立体穿越与高空",
		"column": 1,
		"entries": [
			{"station": 7, "giant": false, "key": "7"},
			{"station": 7, "giant": true, "key": "G"},
			{"station": 9, "giant": false, "key": "9"},
			{"station": 10, "giant": false, "key": "Q/-"},
		],
	},
	{
		"code": "D",
		"name": "流体与浮力",
		"column": 1,
		"entries": [
			{"station": 11, "giant": false, "key": "W/="},
		],
	},
	{
		"code": "E",
		"name": "暗房照明",
		"column": 1,
		"entries": [
			{"station": 4, "giant": false, "key": "4"},
		],
	},
]

const STATION_TO_ZONE := {
	1: "A · 基础交互与陈列",
	2: "A · 基础交互与陈列",
	3: "A · 基础交互与陈列",
	4: "E · 暗房照明",
	5: "B · 搬运与力学",
	6: "B · 搬运与力学",
	7: "C · 立体穿越与高空",
	8: "B · 搬运与力学",
	9: "C · 立体穿越与高空",
	10: "C · 立体穿越与高空",
	11: "D · 流体与浮力",
}

## Legacy contract: _buttons[0..10] = stations 1..11, _buttons[11] = Hub (0), _buttons[12] = Giant Swing.
var _buttons: Array[Button] = []
var _targets: Array[Dictionary] = []
var _guard: Node
var _reset_button: Button
var _telemetry_button: Button


static func zone_badge(station: int, outside := false) -> String:
	if outside:
		return "C · 7B 20 米大秋千"
	if station <= 0 or station > Design.BAYS.size():
		return "HUB · 00 中央入口"
	var z: String = STATION_TO_ZONE.get(station, "")
	var code := z.get_slice(" ", 0)
	return "%s · %02d %s" % [code, station, Design.BAYS[station - 1][0]]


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
	card.add_theme_stylebox_override("panel", Palette.box(Palette.background, Vector2(22, 16), 12, Palette.line))
	center.add_child(card)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 8)
	card.add_child(root_col)

	root_col.add_child(Palette.label("交互演示厅    /    分区展位索引", 21, Palette.heading))
	root_col.add_child(Palette.label(
		"0 入口 · 1–9 直达 · Q/- 10 · W/= 11 · G 大秋千 · F5 复位本展位 · F3 遥测 · Esc/M 返回",
		12,
		Palette.mint
	))

	# Pre-allocate 13 slots so _buttons[0..10] stay stations 1..11, [11] Hub, [12] Giant Swing.
	_buttons.resize(13)
	_targets.resize(13)

	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 20)
	root_col.add_child(grid)

	var cols: Array[VBoxContainer] = []
	for _c in 2:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		grid.add_child(col)
		cols.append(col)

	for zone in ZONES:
		var col: VBoxContainer = cols[int(zone["column"])]
		var header := Palette.label("ZONE %s  ·  %s" % [zone["code"], zone["name"]], 13, Palette.accent)
		col.add_child(header)
		for entry in zone["entries"]:
			var station: int = int(entry["station"])
			var giant: bool = bool(entry["giant"])
			var shortcut: String = str(entry["key"])
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			col.add_child(row)

			var label_text := "[%s] 7B  20 米大秋千" % shortcut if giant else "[%s] %02d  %s" % [shortcut, station, Design.BAYS[station - 1][0]]
			var desc_text := "室外 20 米大秋千测距场与抛物试炼" if giant else String(Design.BAYS[station - 1][2])
			var button := Palette.button(label_text, false, 13)
			button.custom_minimum_size.x = 186
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if giant:
				button.pressed.connect(_choose_giant)
			else:
				button.pressed.connect(_choose.bind(station))
			row.add_child(button)
			var desc := Palette.label(desc_text, 12, Palette.muted)
			desc.custom_minimum_size.x = 260
			row.add_child(desc)

			var slot_idx := 12 if giant else (station - 1)
			_buttons[slot_idx] = button
			_targets[slot_idx] = {"station": station, "giant": giant}

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root_col.add_child(footer)

	var entrance := Palette.button("[0] 00  返回中央入口 (Hub)", false, 13)
	entrance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entrance.pressed.connect(_choose.bind(0))
	footer.add_child(entrance)
	_buttons[11] = entrance
	_targets[11] = {"station": 0, "giant": false}

	_reset_button = Palette.button("[F5] 复位当前展位", false, 13)
	_reset_button.pressed.connect(_trigger_reset_bay)
	footer.add_child(_reset_button)

	_telemetry_button = Palette.button("[F3] 切换 QA 遥测", false, 13)
	_telemetry_button.pressed.connect(_trigger_telemetry)
	footer.add_child(_telemetry_button)


func open(station: int, is_giant := false) -> void:
	_guard.push_modal(ID, close)
	show()
	if is_giant:
		_select(12)
	elif station <= 0:
		_select(11)
	else:
		_select(station - 1)


func _select(index: int) -> void:
	index = posmod(index, _buttons.size())
	for i in _buttons.size():
		if is_instance_valid(_buttons[i]):
			Palette.style_button(_buttons[i], index == i, 13)
	if is_instance_valid(_buttons[index]):
		_buttons[index].grab_focus()


func close() -> void:
	hide()
	_guard.pop_modal(ID)


func _exit_tree() -> void:
	if visible and is_instance_valid(_guard):
		close()


func _choose(station: int) -> void:
	close()
	travel.emit(station)


func _choose_giant() -> void:
	close()
	travel_giant.emit()


func _trigger_reset_bay() -> void:
	close()
	reset_bay_requested.emit()


func _trigger_telemetry() -> void:
	toggle_telemetry_requested.emit()


func _input(event: InputEvent) -> void:
	if not visible or not _guard.is_top_modal(ID) or not event is InputEventKey or event.echo or not event.pressed:
		return
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if key == KEY_M:
		close()
	elif key in [KEY_UP, KEY_DOWN]:
		var current := _buttons.find(get_viewport().gui_get_focus_owner())
		if current < 0:
			current = 11
		_select(current + (1 if key == KEY_DOWN else -1))
	elif key in [KEY_ENTER, KEY_KP_ENTER]:
		var current := _buttons.find(get_viewport().gui_get_focus_owner())
		if current >= 0 and current < _targets.size():
			var target: Dictionary = _targets[current]
			if bool(target.get("giant", false)):
				_choose_giant()
			else:
				_choose(int(target.get("station", 0)))
	elif key >= KEY_0 and key <= KEY_9:
		_choose(key - KEY_0)
	elif key == KEY_MINUS or key == KEY_Q:
		_choose(10)
	elif key == KEY_EQUAL or key == KEY_W:
		_choose(11)
	elif key == KEY_G:
		_choose_giant()
	elif key == KEY_F5:
		_trigger_reset_bay()
	elif key == KEY_F3:
		_trigger_telemetry()
	else:
		return
	get_viewport().set_input_as_handled()
