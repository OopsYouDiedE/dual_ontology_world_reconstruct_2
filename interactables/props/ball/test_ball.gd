extends "res://interactables/InteractableTest.gd"

const BallPropScript := preload("res://interactables/props/ball/Ball.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")

@onready var _ball40: BallPropScript = $Ball40
@onready var _ball80: BallPropScript = $Ball80
@onready var _ball120: BallPropScript = $Ball120

var _carried_ball: BallPropScript = null
var _hands_busy_count: int = 0
var _hud_refresh_accum: float = 0.0
var _last_feedback: String = "Press [H] to stow compass, [E] to carry 40x40, [Space] near 80/120 ball to mount & pedal."


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_ball",
		"title": "Ball Prop Whitebox Test",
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


func get_carried_ball() -> BallPropScript:
	return _carried_ball


func get_ball40() -> BallPropScript:
	return _ball40


func get_ball80() -> BallPropScript:
	return _ball80


func get_ball120() -> BallPropScript:
	return _ball120


func get_hands_busy_count() -> int:
	return _hands_busy_count


func _process(delta: float) -> void:
	_hud_refresh_accum += delta
	if _status_panel.visible and _hud_refresh_accum >= 0.08:
		_hud_refresh_accum = 0.0
		_update_hud()


func _on_level_ready() -> void:
	_bind_test_inventory()
	_populate_initial_inventory()

	if is_instance_valid(_ball40) and _ball40.has_signal("thrown_impacted"):
		if not _ball40.is_connected("thrown_impacted", Callable(self, "_on_ball_thrown_impacted")):
			_ball40.connect("thrown_impacted", Callable(self, "_on_ball_thrown_impacted"))
	if is_instance_valid(_player):
		if _player.has_signal("two_handed_throw_requested"):
			if not _player.is_connected("two_handed_throw_requested", Callable(self, "_on_two_handed_throw_requested")):
				_player.connect("two_handed_throw_requested", Callable(self, "_on_two_handed_throw_requested"))
	_update_hud()


func _bind_test_inventory() -> void:
	if _inventory.has_signal("inventory_changed"):
		_inventory.connect("inventory_changed", Callable(self, "_on_inventory_changed"))
	if _inventory.has_signal("hands_busy"):
		_inventory.connect("hands_busy", Callable(self, "_on_hands_busy"))
	if _inventory.has_signal("items_dropped_to_world"):
		_inventory.connect("items_dropped_to_world", Callable(self, "_on_items_dropped_to_world"))


func _populate_initial_inventory() -> void:
	if _inventory == null:
		return
	var compass := ITEM_DATA_SCRIPT.make_item(
		"pocket_compass",
		"Pocket Compass",
		ITEM_DATA_SCRIPT.SIZE_SMALL,
		Vector2i(1, 1),
		"",
		0,
		"Brass 1900s pocket compass (1x1)",
		"",
		Vector2i.ZERO,
		true
	)
	compass["category"] = "tool"
	_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, compass)


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id.begins_with("carry_ball::"):
		var id_str := action_id.trim_prefix("carry_ball::")
		if id_str.is_valid_int():
			var ball := instance_from_id(int(id_str)) as BallPropScript
			if is_instance_valid(ball):
				try_carry_ball(ball)


func try_carry_ball(ball: BallPropScript) -> Dictionary:
	if not is_instance_valid(ball):
		return {"ok": false, "reason": "invalid_ball"}
	if not ball.is_carryable():
		_last_feedback = "%s ball is too heavy to carry (push-only)." % ball.size_preset
		_update_hud()
		return {"ok": false, "reason": "not_carryable"}
	if _inventory == null or not is_instance_valid(_player):
		return {"ok": false, "reason": "missing_runtime"}
	if is_instance_valid(_carried_ball) or _player.is_carrying_two_handed():
		_last_feedback = "Already carrying a two-handed object."
		_update_hud()
		return {"ok": false, "reason": "already_carrying"}

	_prepare_hands_for_two_handed()

	var item: Dictionary = ball.make_inventory_item()
	var uid := str(_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, item))
	if uid.is_empty():
		_last_feedback = "Both hands must be empty! Press [H] to stow hand item first."
		_update_hud()
		return {"ok": false, "reason": "hands_busy"}

	ball.set_carried_state(true)
	_player.hold_two_handed(ball)
	_carried_ball = ball
	_last_feedback = "Carrying %s ball two-handed. Press [Q] to drop & roll, or hold [LMB] to throw." % ball.size_preset
	_update_hud()
	return {"ok": true, "uid": uid}


func _on_hands_busy(_item: Dictionary) -> void:
	_hands_busy_count += 1
	_last_feedback = "Hands busy: press [H] to stow hand item before carrying two-handed ball."
	_update_hud()


func _on_items_dropped_to_world(items: Array[Dictionary]) -> void:
	for item in items:
		if not is_instance_valid(_carried_ball):
			continue
		var prop_id := int(item.get("prop_instance_id", -1))
		if prop_id == _carried_ball.get_instance_id() or str(item.get("grip_mode", "")) == "two_handed":
			_release_and_roll_carried_ball()
			return


func _release_and_roll_carried_ball() -> void:
	if not is_instance_valid(_carried_ball) or not is_instance_valid(_player):
		_carried_ball = null
		return
	var ball := _carried_ball
	_carried_ball = null
	_player.release_two_handed()
	if ball.get_parent() != self:
		ball.reparent(self, true)
	var drop_xf := _player.compute_drop_transform(0.85, ball.get_radius())
	ball.global_transform = drop_xf
	ball.set_carried_state(false)
	var facing_forward := Vector3(-sin(_player.body_yaw), 0.0, -cos(_player.body_yaw)).normalized()
	if is_instance_valid(_player.facing):
		facing_forward = -_player.facing.global_transform.basis.z
		facing_forward.y = 0.0
		if facing_forward.length_squared() > 0.0001:
			facing_forward = facing_forward.normalized()
	ball.apply_drop_roll_impulse(facing_forward)
	_restore_stowed_hands()
	_last_feedback = "Dropped %s ball with a gentle forward roll." % ball.size_preset
	_update_hud()


func _clear_two_handed_from_inventory() -> void:
	if not is_instance_valid(_inventory):
		return
	for cid in [SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, SLOT_INVENTORY_SCRIPT.SLOT_LEFT_HAND]:
		var c = _inventory.call("get_storage_container", cid)
		if c == null:
			continue
		var p: Dictionary = c.get_placement_in_slot(0)
		if p.is_empty():
			continue
		var item_dict: Dictionary = p.get("item", {})
		if str(item_dict.get("grip_mode", "")) == "two_handed":
			_inventory.call("remove_item_by_uid", cid, str(p.get("uid", "")))


func _on_two_handed_throw_requested(
	prop: Node3D,
	impulse_velocity: Vector3,
	_angular_vel: Vector3
) -> void:
	var preset_name: String = "40x40"
	if prop is BallPropScript:
		var ball := prop as BallPropScript
		preset_name = ball.size_preset
		if ball == _carried_ball:
			_carried_ball = null
	elif is_instance_valid(_carried_ball):
		preset_name = _carried_ball.size_preset
		_carried_ball = null
	_clear_two_handed_from_inventory()
	_restore_stowed_hands()
	var throw_speed: float = impulse_velocity.length()
	if throw_speed > 0.1:
		_last_feedback = "Threw %s ball (%.1f m/s)!" % [preset_name, throw_speed]
	else:
		_last_feedback = "Threw %s ball!" % preset_name
	_update_hud()


func _on_ball_thrown_impacted(speed: float, collider: Node) -> void:
	var hit_name: String = str(collider.name) if is_instance_valid(collider) else "surface"
	_last_feedback = "Thrown ball impacted %s (%.1f m/s)." % [hit_name, speed]
	_update_hud()


func _on_inventory_changed() -> void:
	_update_hud()


func _update_hud() -> void:
	if not is_instance_valid(_status_label):
		return
	var both_empty := bool(_inventory.call("are_both_hands_empty")) if _inventory != null else false
	var carried_str := _carried_ball.size_preset if is_instance_valid(_carried_ball) else "None"
	var riding_str := "None"
	var riding_speed := 0.0
	if is_instance_valid(_player) and _player.has_method("get_riding_ball"):
		var rb: RigidBody3D = _player.call("get_riding_ball")
		if is_instance_valid(rb):
			riding_str = str(rb.get("size_preset"))
			riding_speed = Vector2(rb.linear_velocity.x, rb.linear_velocity.z).length()
	_status_label.text = (
		"Ball Prop & Riding Arena (40x40 / 80x80 / 120x120)\n"
		+ "Hands Empty: %s | Carrying: %s | Riding: %s (%.2f m/s)\n" % ["YES" if both_empty else "NO", carried_str, riding_str, riding_speed]
		+ "Controls: [WASD] Move/Push/Pedal  [Shift] Sprint  [Space] Mount/Dismount 80/120  [H] Stow  [E] Carry 40x40  [Q] Drop\n"
		+ "Status: %s" % _last_feedback
	)
