extends RefCounted
## Keyboard and pointer routing after GUI controls, surface placement and menus.
## A world click never captures. Only an explicit, non-repeated F1 press may do so.
static func route(player: ShoulderPlayer3D, event: InputEvent) -> void:
	if not player.controls or not player._is_window_focused() or player._has_active_modal():
		return
	var exploring := player.state == ShoulderPlayer3D.EXPLORE
	if event is InputEventMouseMotion:
		var drag_look: bool = (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0 and player._rmb_throw_cancel_grace <= 0.0
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or drag_look:
			player.look(event.relative * player.camera_feel.mouse_gain)
		return
	if event is InputEventMouseButton:
		player.handle_pointer_action(event)
		return
	if exploring and event.is_action_pressed("jump"):
		player.request_jump()
		player.get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if exploring and key == KEY_F1:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		player.get_viewport().set_input_as_handled()
		return
	player.handle_player_key(key)


static func lantern_inspect_pressed() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) or (
		Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	)
