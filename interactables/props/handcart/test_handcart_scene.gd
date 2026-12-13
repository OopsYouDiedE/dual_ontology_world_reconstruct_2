extends "res://interactables/InteractableTest.gd"
## Playable F6 whitebox test scene controller for HandcartProp (`test_handcart.tscn`).
## Controls:
##   [E]     Grab / release rear push handle (yields to cargo pickup beside loaded deck)
##   [WASD]  Push / pull / steer cart (or steer & brake while scooter-riding)
##   [Space] Hop onto deck for scooter-ride / brake or hop off while riding
##   [Shift] Sprint push / brake boost
##   [R]     Reset handcarts & loading bay crates

const HandcartPropScript := preload("res://interactables/props/handcart/Handcart.gd")

@onready var _handcart: HandcartPropScript = $Handcart
@onready var _ramp_handcart: HandcartPropScript = $RampHandcart
@onready var _crates_root: Node3D = $LoadingBayCrates

var _active_cart: HandcartPropScript = null
var _hud_refresh_accum: float = 0.0
var _last_feedback: String = "Stand behind rear handle and press [E] to push, or jump onto deck [Space] for slope scooter-ride."

var _initial_cart_xf: Transform3D = Transform3D.IDENTITY
var _initial_ramp_cart_xf: Transform3D = Transform3D.IDENTITY
var _initial_crate_xfs: Dictionary = {}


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


func get_handcart() -> HandcartPropScript:
	return _handcart


func _on_level_ready() -> void:

	if is_instance_valid(_handcart):
		_initial_cart_xf = _handcart.global_transform
	if is_instance_valid(_ramp_handcart):
		_initial_ramp_cart_xf = _ramp_handcart.global_transform
	if is_instance_valid(_crates_root):
		_initial_crate_xfs.clear()
		for child in _crates_root.get_children():
			if child is RigidBody3D:
				_initial_crate_xfs[child] = (child as RigidBody3D).global_transform

	_secure_initial_load()
	_update_hud()


func _secure_initial_load() -> void:
	for child in _initial_crate_xfs:
		if is_instance_valid(child) and child.name in [&"CrateDeckFL", &"CrateDeckFR"]:
			_handcart.secure_cargo(child, 0 if child.name == &"CrateDeckFL" else 1)


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id.begins_with("carry_ball::") or action_id.begins_with("carry_crate::"):
		_carry_cargo(action_id)
		return
	if not action_id.begins_with("push_handcart::") or _player.is_mounted_on_prop():
		return
	var cart := instance_from_id(int(action_id.get_slice("::", 1))) as HandcartPropScript
	if not is_instance_valid(cart):
		return
	var result := cart.resolve_interact_action(_player, _player.global_position)
	if result.action == "grab_handle":
		if _player.mount_interactive_prop(cart):
			_active_cart = cart
			_last_feedback = "已握住扶手"
		else:
			cart.end_push()
			runtime.toast("请先腾出双手")
	else:
		runtime.toast("请站到手推车后方，靠近扶手")


func _input(event: InputEvent) -> void:
	if not _has_active_modal() and _player.state == ShoulderPlayer3D.EXPLORE:
		if event.is_action_pressed("jump") and not _player.is_mounted_on_prop():
			var cart := _find_nearest_cart()
			if is_instance_valid(cart) and cart.can_mount_deck_from(_player.global_position, Vector3.FORWARD.rotated(Vector3.UP, _player.yaw)) and _player.mount_interactive_prop(cart):
				_active_cart = cart
				get_viewport().set_input_as_handled()
				return
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R and not _player.is_carrying_two_handed():
			_reset_test_bay()
			get_viewport().set_input_as_handled()
			return
	super._input(event)


func _physics_process(delta: float) -> void:
	if not _player.is_mounted_on_prop():
		_active_cart = null
	_hud_refresh_accum += delta
	if _status_panel.visible and _hud_refresh_accum >= 0.08:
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
	if is_instance_valid(_cargo):
		# Reset returns cargo to its recorded bay even if the selected drop cell is full.
		var held := _cargo
		_player.release_two_handed()
		held.reparent(_crates_root, true)
		held.set_carried_state(false)
		_thrown_cargo(held, Vector3.ZERO, Vector3.ZERO)
	if is_instance_valid(_active_cart):
		_player.dismount_interactive_prop()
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
		for child in _initial_crate_xfs:
			if not is_instance_valid(child) or child.is_queued_for_deletion():
				continue
			var rb := child as RigidBody3D
			_handcart.unregister_cargo_body(rb)
			_ramp_handcart.unregister_cargo_body(rb)
			if rb.get_parent() != _crates_root:
				rb.reparent(_crates_root, true)
			rb.global_transform = _initial_crate_xfs[rb]
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
	_secure_initial_load()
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
