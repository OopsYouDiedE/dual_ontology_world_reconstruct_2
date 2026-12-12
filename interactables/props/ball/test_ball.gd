extends AcademyLevelBase

const BallPropScript := preload("res://interactables/props/ball/Ball.gd")
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")

@onready var _ball40: BallPropScript = $Ball40
@onready var _ball80: BallPropScript = $Ball80
@onready var _ball120: BallPropScript = $Ball120
@onready var _player: ShoulderPlayer3D = $Player

var _inventory: Node = null
var _inventory_hud: CanvasLayer = null
var _status_label: Label = null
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


func _configure_level_options() -> void:
	set_meta("disable_whitebox_studio_lights", true)


func get_level_camera() -> Camera3D:
	return _player.camera if is_instance_valid(_player) and is_instance_valid(_player.camera) else super.get_level_camera()


func get_player_position() -> Vector3:
	return _player.global_position if is_instance_valid(_player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return _player


func get_inventory() -> Node:
	return _inventory


func get_inventory_hud() -> CanvasLayer:
	return _inventory_hud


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
	if _hud_refresh_accum >= 0.08:
		_hud_refresh_accum = 0.0
		_update_hud()


func _on_level_ready() -> void:
	_mount_inventory_hud()
	_populate_initial_inventory()
	_build_status_overlay()

	if is_instance_valid(_ball40) and _ball40.has_signal("thrown_impacted"):
		if not _ball40.is_connected("thrown_impacted", Callable(self, "_on_ball_thrown_impacted")):
			_ball40.connect("thrown_impacted", Callable(self, "_on_ball_thrown_impacted"))
	if is_instance_valid(_player):
		_player.yaw = 0.0
		_player.body_yaw = 0.0
		_player.pitch = deg_to_rad(-16.0)
		if _player.has_signal("two_handed_throw_requested"):
			if not _player.is_connected("two_handed_throw_requested", Callable(self, "_on_two_handed_throw_requested")):
				_player.connect("two_handed_throw_requested", Callable(self, "_on_two_handed_throw_requested"))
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


func _build_status_overlay() -> void:
	var panel := PanelContainer.new()
	panel.name = "WhiteboxStatusPanel"
	panel.position = Vector2(16.0, 16.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.068, 0.095, 0.84)
	style.border_color = Color(0.79, 0.64, 0.36, 0.65)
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


func _is_lantern_item(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	var item_id := ITEM_DATA_SCRIPT.get_item_id(item).to_lower()
	if item_id.contains("lantern"):
		return true
	var cat := str(item.get("category", "")).to_lower()
	if cat == "lantern" or cat == "light_source":
		return true
	var tags: Variant = item.get("tags", [])
	if tags is Array:
		for t in tags:
			var ts := str(t).to_lower()
			if ts == "lantern" or ts == "light_source":
				return true
	return false


func _prepare_hands_for_two_handed() -> void:
	if not is_instance_valid(_inventory) or not _inventory.has_method("prepare_hands_for_two_handed"):
		return
	var prep_res: Variant = _inventory.call("prepare_hands_for_two_handed")
	if not (prep_res is Dictionary):
		return
	var stowed: Variant = (prep_res as Dictionary).get("stowed", [])
	if not (stowed is Array):
		return
	for rec_var in stowed:
		if not (rec_var is Dictionary):
			continue
		var rec: Dictionary = rec_var
		var target_cid := StringName(str(rec.get("target_container", "")))
		if target_cid == SLOT_INVENTORY_SCRIPT.CONTAINER_STRAP and _is_lantern_item(rec.get("item", {}) as Dictionary):
			if is_instance_valid(_player) and _player.has_method("mount_lantern_to_belt"):
				_player.call("mount_lantern_to_belt")
			break


func _restore_stowed_hands() -> void:
	if not is_instance_valid(_inventory) or not _inventory.has_method("restore_stowed_hands"):
		return
	var restored: Variant = _inventory.call("restore_stowed_hands")
	if not (restored is Array):
		return
	for rec_var in restored:
		if not (rec_var is Dictionary):
			continue
		var rec: Dictionary = rec_var
		if _is_lantern_item(rec.get("item", {}) as Dictionary):
			if is_instance_valid(_player) and _player.has_method("restore_lantern_from_belt"):
				_player.call("restore_lantern_from_belt")
			break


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
