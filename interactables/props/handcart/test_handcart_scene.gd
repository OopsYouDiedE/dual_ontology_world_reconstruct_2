extends AcademyLevelBase
## Playable F6 whitebox test scene controller for HandcartProp (`test_handcart.tscn`).
## Controls:
##   [E]     Grab / release rear push handle (yields to cargo pickup beside loaded deck)
##   [WASD]  Push / pull / steer cart (or steer & brake while scooter-riding)
##   [Space] Hop onto deck for scooter-ride / brake or hop off while riding
##   [Shift] Sprint push / brake boost
##   [R]     Reset handcarts & loading bay crates

const HandcartPropScript := preload("res://interactables/props/handcart/Handcart.gd")
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")

@onready var _handcart: HandcartPropScript = $Handcart
@onready var _ramp_handcart: HandcartPropScript = $RampHandcart
@onready var _player: ShoulderPlayer3D = $Player
@onready var _crates_root: Node3D = $LoadingBayCrates

var _inventory: Node = null
var _inventory_hud: CanvasLayer = null
var _status_label: Label = null
var _active_cart: HandcartPropScript = null
var _hud_refresh_accum: float = 0.0
var _last_feedback: String = "Stand behind rear handle and press [E] to push, or jump onto deck [Space] for slope scooter-ride."

var _initial_cart_xf: Transform3D = Transform3D.IDENTITY
var _initial_ramp_cart_xf: Transform3D = Transform3D.IDENTITY
var _initial_crate_xfs: Array[Transform3D] = []


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_handcart",
		"title": "Handcart Prop Whitebox Test",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true,
			"allow_lamp": false,
			"allow_stomp": false,
			"allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [],
		"dialogues": [],
	}


func _configure_level_options() -> void:
	set_meta("disable_whitebox_studio_lights", true)


func get_level_camera() -> Camera3D:
	return _player.camera if is_instance_valid(_player) and is_instance_valid(_player.camera) else super.get_level_camera()


func get_player_position() -> Vector3:
	return _player.global_position if is_instance_valid(_player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return _player


func get_handcart() -> HandcartPropScript:
	return _handcart


func _on_level_ready() -> void:
	_mount_inventory_hud()
	_build_status_overlay()

	if is_instance_valid(_handcart):
		_initial_cart_xf = _handcart.global_transform
	if is_instance_valid(_ramp_handcart):
		_initial_ramp_cart_xf = _ramp_handcart.global_transform
	if is_instance_valid(_crates_root):
		_initial_crate_xfs.clear()
		for child in _crates_root.get_children():
			if child is Node3D:
				_initial_crate_xfs.append((child as Node3D).global_transform)

	if is_instance_valid(_player):
		_player.yaw = 0.0
		_player.body_yaw = 0.0
		_player.pitch = deg_to_rad(-16.0)
	_update_hud()


func _mount_inventory_hud() -> void:
	_inventory = SLOT_INVENTORY_SCRIPT.new()
	_inventory.name = "SlotInventory"
	add_child(_inventory)
	_inventory_hud = INVENTORY_HUD_SCRIPT.new() as CanvasLayer
	_inventory_hud.name = "InventoryHud"
	_inventory_hud.visible = true
	add_child(_inventory_hud)
	if _inventory_hud.has_method("bind_inventory"):
		_inventory_hud.call("bind_inventory", _inventory)


func _build_status_overlay() -> void:
	var panel := PanelContainer.new()
	panel.name = "WhiteboxStatusPanel"
	panel.position = Vector2(16.0, 16.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.068, 0.095, 0.86)
	style.border_color = Color(0.79, 0.64, 0.36, 0.68)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	_status_label = Label.new()
	_status_label.add_theme_font_override("font", UiStyle.make_font())
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color("f2efe9"))
	panel.add_child(_status_label)
	ui_layer.add_child(panel)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_ev := event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return

	if key_ev.physical_keycode == KEY_R:
		_reset_test_bay()
		return

	if not is_instance_valid(_player):
		return

	if key_ev.physical_keycode == KEY_E:
		var target := _find_nearest_cart()
		if is_instance_valid(target):
			var res: Dictionary = target.resolve_interact_action(_player, _player.global_position)
			var action_name := str(res.get("action", ""))
			if bool(res.get("handled", false)):
				if action_name == "grab_handle":
					_active_cart = target
					_last_feedback = "Pushing cart — [WASD] steer/push, [Shift] sprint, [E] or [Space] release."
				elif action_name == "release_handle":
					_active_cart = null
					_last_feedback = "Released cart handle."
				_update_hud()
			elif action_name == "yield_to_cargo":
				_last_feedback = "Side of loaded deck: [E] yielded to cargo pickup."
				_update_hud()
	elif key_ev.physical_keycode == KEY_SPACE:
		if is_instance_valid(_active_cart) and _active_cart.is_being_ridden():
			var launch_v: Vector3 = _active_cart.request_rider_dismount(_player)
			_player.velocity = launch_v
			_active_cart = null
			_last_feedback = "Hopped off cart!"
			_update_hud()
		elif is_instance_valid(_active_cart) and _active_cart.is_being_pushed():
			_active_cart.request_rider_dismount(_player)
			_active_cart = null
			_last_feedback = "Released handle."
			_update_hud()
		else:
			var target := _find_nearest_cart()
			if is_instance_valid(target) and target.can_mount_deck_from(_player.global_position):
				if target.begin_ride(_player):
					_active_cart = target
					_last_feedback = "Scooter-ride active! [A/D] carve, [S] brake, [Shift] brake boost, [Space] hop off."
					_update_hud()


func _physics_process(delta: float) -> void:
	if is_instance_valid(_active_cart) and is_instance_valid(_player):
		if not _active_cart.is_being_pushed() and not _active_cart.is_being_ridden():
			_active_cart = null
		else:
			var move_x := 0.0
			var move_y := 0.0
			if Input.is_physical_key_pressed(KEY_A):
				move_x -= 1.0
			if Input.is_physical_key_pressed(KEY_D):
				move_x += 1.0
			if Input.is_physical_key_pressed(KEY_W):
				move_y -= 1.0
			if Input.is_physical_key_pressed(KEY_S):
				move_y += 1.0
			var sprint_held := Input.is_physical_key_pressed(KEY_SHIFT)
			_active_cart.apply_rider_input(Vector2(move_x, move_y), false, sprint_held, delta)

			if _active_cart.is_being_pushed():
				var handle_xf: Transform3D = _active_cart.get_handle_world_transform()
				var back_dir := _active_cart.global_transform.basis.z
				back_dir.y = 0.0
				back_dir = back_dir.normalized() if back_dir.length_squared() > 0.001 else Vector3.BACK
				var target_pos := Vector3(handle_xf.origin.x, _active_cart.global_position.y, handle_xf.origin.z) + back_dir * 0.45
				_player.global_position = _player.global_position.lerp(target_pos, 1.0 - exp(-14.0 * delta))
				_player.velocity = Vector3.ZERO
			elif _active_cart.is_being_ridden():
				var anchor := _active_cart.get_ride_anchor_world_position()
				_player.global_position = _player.global_position.lerp(anchor, 1.0 - exp(-18.0 * delta))
				_player.velocity = _active_cart.linear_velocity

	_hud_refresh_accum += delta
	if _hud_refresh_accum >= 0.08:
		_hud_refresh_accum = 0.0
		_update_hud()


func _find_nearest_cart() -> HandcartPropScript:
	if not is_instance_valid(_player):
		return _handcart
	var best: HandcartPropScript = null
	var best_d := 9999.0
	for c in [_handcart, _ramp_handcart]:
		if is_instance_valid(c):
			var d := _player.global_position.distance_to(c.global_position)
			if d < best_d:
				best_d = d
				best = c
	return best


func _reset_test_bay() -> void:
	if is_instance_valid(_active_cart):
		_active_cart.end_push()
		_active_cart.end_ride(false)
		_active_cart = null
	if is_instance_valid(_handcart):
		_handcart.global_transform = _initial_cart_xf
		_handcart.linear_velocity = Vector3.ZERO
		_handcart.angular_velocity = Vector3.ZERO
	if is_instance_valid(_ramp_handcart):
		_ramp_handcart.global_transform = _initial_ramp_cart_xf
		_ramp_handcart.linear_velocity = Vector3.ZERO
		_ramp_handcart.angular_velocity = Vector3.ZERO
	if is_instance_valid(_crates_root):
		var idx := 0
		for child in _crates_root.get_children():
			if child is RigidBody3D and idx < _initial_crate_xfs.size():
				var rb := child as RigidBody3D
				rb.global_transform = _initial_crate_xfs[idx]
				rb.linear_velocity = Vector3.ZERO
				rb.angular_velocity = Vector3.ZERO
			idx += 1
	_last_feedback = "Reset handcarts and loading bay crates."
	_update_hud()


func _update_hud() -> void:
	if not is_instance_valid(_status_label):
		return
	var cart := _active_cart if is_instance_valid(_active_cart) else _find_nearest_cart()
	var mode_str := "Idle"
	var speed := 0.0
	var cargo_cnt := 0
	var cargo_kg := 0.0
	var load_pct := 0
	var audio_line := "roll=0.00 creak=0.00 rattle=0.00 screech=0.00"
	if is_instance_valid(cart):
		if cart.is_being_pushed():
			mode_str = "Push / Pull"
		elif cart.is_being_ridden():
			mode_str = "Scooter-Ride"
		var telem: Dictionary = cart.get_interaction_telemetry()
		speed = float(telem.get("speed", 0.0))
		cargo_cnt = cart.get_cargo_count()
		cargo_kg = cart.get_cargo_mass()
		load_pct = int(round(cart.get_load_factor() * 100.0))
		var a: Dictionary = telem.get("audio", {})
		audio_line = "roll=%.2f creak=%.2f rattle=%.2f screech=%.2f" % [
			float(a.get("plank_roll_gain", 0.0)),
			float(a.get("iron_axle_creak", 0.0)),
			float(a.get("cargo_rattle", 0.0)),
			float(a.get("brake_screech", 0.0)),
		]

	_status_label.text = (
		"HANDCART WHITEBOX TEST (F6)\n"
		+ "[E] Grab/Release Handle  |  [WASD] Push/Steer  |  [Space] Ride/Hop Off  |  [Shift] Sprint/Brake Boost  |  [R] Reset\n"
		+ "Mode: %s  |  Speed: %.2f m/s  |  Cargo: %d (%.1f kg, %d%%)\n" % [mode_str, speed, cargo_cnt, cargo_kg, load_pct]
		+ "Telemetry: %s\n" % audio_line
		+ "Note: %s" % _last_feedback
	)
