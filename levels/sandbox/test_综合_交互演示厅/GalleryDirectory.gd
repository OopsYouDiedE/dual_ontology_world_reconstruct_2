extends CanvasLayer
## Modal directory uses the same palette and cancellation stack as the player interface.
signal travel(station: int)
const Palette := preload("res://framework/ui/WhiteboxHudTheme.tres")
const Design := preload("GalleryDesign.gd")
const ID := &"gallery_directory"
var _buttons: Array[Button] = []
var _guard: Node

func _ready() -> void:
	layer = 95
	hide()
	_guard = get_node("/root/WindowFocusMouseGuard")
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
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)
	column.add_child(Palette.label("交互演示厅    /    展位索引", 22, Palette.heading))
	column.add_child(Palette.label("点击展位前往，01 至 09 可用数字键      ·      右键 / Esc / M  返回", 13, Palette.mint))
	for i in Design.BAYS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		column.add_child(row)
		var button := Palette.button("%02d    %s" % [i+1, Design.BAYS[i][0]])
		button.custom_minimum_size.x = 158
		button.pressed.connect(_choose.bind(i+1))
		row.add_child(button)
		_buttons.append(button)
		row.add_child(Palette.label(Design.BAYS[i][2], 14, Palette.text))
	var entrance := Palette.button("0    返回入口")
	entrance.pressed.connect(_choose.bind(0))
	column.add_child(entrance)

func open(station: int) -> void:
	for i in _buttons.size():
		Palette.style_button(_buttons[i], station == i+1)
	_guard.push_modal(ID, close)
	show()

func close() -> void:
	hide()
	_guard.pop_modal(ID)

func _exit_tree() -> void:
	if visible and is_instance_valid(_guard):
		close()

func _choose(station: int) -> void:
	close()
	travel.emit(station)

func _input(event: InputEvent) -> void:
	if not visible or not _guard.is_top_modal(ID) or not event is InputEventKey or event.echo or not event.pressed:
		return
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if key == KEY_M:
		close()
	elif key >= KEY_0 and key <= KEY_9:
		_choose(key - KEY_0)
	else:
		return
	get_viewport().set_input_as_handled()
