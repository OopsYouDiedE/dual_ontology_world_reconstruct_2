extends Node
## One input and inventory session per playable level. The host owns world actions.
const Tuning := preload("res://gameplay/player/GameFeel.tres")

const Palette := preload("res://framework/ui/WhiteboxHudTheme.tres")
const Hud := preload("res://framework/ui/player/PlayerHud.gd")
const PAUSE := &"player_pause"
var inventory := preload("res://framework/inventory/SlotInventory.gd").new()
var bag := preload("res://framework/inventory/InventoryHud.gd").new()
var hud := Hud.new()
var placement := preload("res://framework/ui/player/WorldPlacement.gd").new()
var _player: ShoulderPlayer3D
var _host: Node
var _pause := CanvasLayer.new()
var _guard: Node
var _resume: Button

func bind(host: Node, player: ShoulderPlayer3D, info: Array, mounted := OS.get_keycode_string(Tuning.key_interact) + "  离开") -> void:
	name = "PlayerInterface"
	_host = host
	_player = player
	host.add_child(self)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_guard = get_node("/root/WindowFocusMouseGuard")
	_guard.set_mouse_look(true)
	_guard.modal_stack_changed.connect(_on_modal)
	inventory.name = "SlotInventory"
	add_child(inventory)
	player.set_slot_inventory(inventory)
	add_child(placement)
	placement.bind(player, inventory)
	player.placement_requested.connect(_place_carried)
	add_child(bag)
	bag.bind_inventory(inventory)
	hud.setup(host, player, info, mounted, placement)
	hud.pause_requested.connect(open_pause)
	_build_pause()

func attach(layer: CanvasLayer) -> void:
	layer.add_child(hud)
	_host.dual_ui.show_mode_pill = true

func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return
	_guard.sync_mouse_look(_player.controls and _player.state == ShoulderPlayer3D.EXPLORE
		and not hud.panel.visible and not get_viewport().gui_is_dragging()
		and not get_viewport().gui_get_focus_owner() is LineEdit)

func _on_modal(open: bool) -> void:
	if open and is_instance_valid(_player):
		_player.cancel_pending_throw()
	var radial := bag.get_radial_hud()
	if is_instance_valid(radial):
		radial.visible = not open

func _exit_tree() -> void:
	if _pause.visible:
		close_pause()
	if is_instance_valid(_guard):
		_guard.set_mouse_look(false)

func _build_pause() -> void:
	_pause.name = "PauseMenu"
	_pause.layer = 120
	_pause.process_mode = PROCESS_MODE_ALWAYS
	_pause.hide()
	add_child(_pause)
	var veil := ColorRect.new()
	veil.color = Color("06111bbd")
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Palette.box(Palette.background, Vector2(28, 24), 14, Palette.line))
	center.add_child(card)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 300
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	col.add_child(Palette.label("已暂停", 26, Palette.heading))
	col.add_child(Palette.label("鼠标转向     Esc  释放鼠标     F1  切换锁定", 14, Palette.mint))
	col.add_child(Palette.label("Tab  背包     F2  蓝图     F3  详情     F4  视角", 13, Palette.muted))
	_resume = Palette.button("继续测试    Esc", true, 16)
	_resume.pressed.connect(close_pause)
	col.add_child(_resume)
	var reset := Palette.button("重新开始")
	reset.pressed.connect(restart)
	col.add_child(reset)
	var leave := Palette.button("退出测试")
	leave.name = "ExitTest"
	leave.pressed.connect(func():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().quit()
	)
	col.add_child(leave)

func open_pause() -> void:
	if get_tree().paused or _guard.has_modal():
		return
	_guard.push_modal(PAUSE, close_pause)
	_pause.show()
	get_tree().paused = true
	_resume.grab_focus()

func close_pause() -> void:
	if not _pause.visible:
		return
	_pause.hide()
	get_tree().paused = false
	_guard.pop_modal(PAUSE)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func restart() -> void:
	close_pause()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().call_deferred("reload_current_scene")

func _place_carried() -> void:
	if _guard.has_modal() or not _player.is_carrying_two_handed() or _player.is_mounted_on_prop():
		return
	if placement.on_table:
		placement.place_on_table()
	else:
		inventory.drop_hand_item()


func _input(event: InputEvent) -> void:
	# Cancel on press before any Control or UI shortcut can consume the right button.
	if event is InputEventMouseButton and event.button_index == Tuning.cancel_button and event.pressed:
		if not _guard.has_modal() and _player.water_release_ready():
			_player.water_volume.cancel()
			_player.cancel_pending_throw()
			get_viewport().set_input_as_handled()
			return
		if _player.cancel_pending_throw() and not _guard.has_modal():
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"ui_cancel") and hud.panel.visible and not _guard.has_modal():
		hud.toggle_details()
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	var vp := get_viewport()
	if _guard.has_modal() or vp.gui_is_dragging() or vp.gui_get_focus_owner() is LineEdit:
		return
	if key == Tuning.key_drop and _player.release_on_jet():
		vp.set_input_as_handled()
		return
	if _player.state == ShoulderPlayer3D.EXPLORE and placement.visible:
		if key == Tuning.key_rotate and placement.on_cart and placement.select_next_slot():
			vp.set_input_as_handled()
			return
		if key == Tuning.key_drop and placement.on_table:
			placement.place_on_table()
			vp.set_input_as_handled()
			return
	if event.is_action_pressed(&"ui_cancel"):
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			_guard.set_mouse_look(false)
			_player.cancel_pending_throw()
		elif _player.cancel_pending_throw():
			vp.set_input_as_handled()
			return
		elif _player.state != ShoulderPlayer3D.EXPLORE:
			return
		else:
			open_pause()
	elif key == Tuning.key_details:
		hud.toggle_details()
		if hud.panel.visible and _host.has_method("_update_hud"):
			_host.call("_update_hud")
	elif key == Tuning.key_view and _player.state == ShoulderPlayer3D.EXPLORE:
		_player.toggle_view()
	elif key == KEY_BACKSPACE and event.shift_pressed:
		restart()
	else:
		return
	vp.set_input_as_handled()

func bind_surface(table: Node3D, snap_to_free := false) -> Node:
	var surface := preload("res://framework/ui/player/SurfacePlacement.gd").new()
	surface.name = "SurfacePlacement"
	add_child(surface)
	surface.snap_to_free = snap_to_free
	surface.bind(_host, table, _player, inventory, bag)
	placement.editor = surface
	return surface


func bind_drawer(drawer: Node3D) -> Node:
	var placement := preload("res://framework/ui/player/DrawerPlacement.gd").new()
	placement.name = "DrawerPlacement"
	add_child(placement)
	placement.bind(_host, drawer, _player, inventory, bag)
	return placement
