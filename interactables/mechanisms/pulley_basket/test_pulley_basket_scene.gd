extends AcademyLevelBase

const PulleyBasketScript := preload("res://interactables/mechanisms/pulley_basket/PulleyBasket.gd")
const BallPropScript := preload("res://interactables/props/ball/Ball.gd")
const CrateScript := preload("res://interactables/furniture/crate/Crate.gd")
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")

@onready var _pulley: PulleyBasketScript = $PulleyBasket
@onready var _linked_gate: AnimatableBody3D = $LinkedGate
@onready var _player: ShoulderPlayer3D = $Player

var _inventory: Node = null
var _inventory_hud: CanvasLayer = null
var _status_label: Label = null
var _carried_prop: Node3D = null
var _props: Array[Node3D] = []
var _prop_spawn_xforms: Dictionary = {}
var _hud_refresh_accum: float = 0.0
var _last_feedback: String = "Pick up [E] a 40x40 Ball (4kg) or Crate (8kg) and hold [LMB] to throw it into the basket, or walk up the left ramp to ride it (65kg)."


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_pulley_basket",
		"title": "Pulley Basket Counterweight Mechanism Test",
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


func get_pulley_basket() -> PulleyBasketScript:
	return _pulley


func _process(delta: float) -> void:
	_hud_refresh_accum += delta
	if _hud_refresh_accum >= 0.08:
		_hud_refresh_accum = 0.0
		_update_hud()


func _on_level_ready() -> void:
	_mount_inventory_hud()
	_build_status_overlay()

	for child in get_children():
		if child is BallPropScript or child is CrateScript:
			var prop_node := child as Node3D
			_props.append(prop_node)
			_prop_spawn_xforms[prop_node.get_instance_id()] = prop_node.global_transform
			if prop_node.has_signal("thrown_impacted"):
				if not prop_node.is_connected("thrown_impacted", Callable(self, "_on_prop_thrown_impacted")):
					prop_node.connect("thrown_impacted", Callable(self, "_on_prop_thrown_impacted"))

	if is_instance_valid(_pulley):
		_pulley.weight_changed.connect(_on_pulley_weight_changed)
		_pulley.threshold_crossed.connect(_on_pulley_threshold_crossed)
		_pulley.basket_item_caught.connect(_on_pulley_item_caught)
		_pulley.ratchet_lock_changed.connect(_on_pulley_ratchet_lock_changed)

	if is_instance_valid(_player):
		_player.yaw = 0.0
		_player.body_yaw = 0.0
		_player.pitch = deg_to_rad(-12.0)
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


func _build_status_overlay() -> void:
	var panel := PanelContainer.new()
	panel.name = "WhiteboxStatusPanel"
	panel.position = Vector2(16.0, 16.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.068, 0.095, 0.86)
	style.border_color = Color(0.79, 0.64, 0.36, 0.70)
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
	if is_instance_valid(_pulley) and _pulley.handle_interact_action(action_id):
		_last_feedback = "Pulled right-stanchion ratchet lever — lock released!"
		_update_hud()
		return
	if action_id.begins_with("carry_ball::"):
		var id_str := action_id.trim_prefix("carry_ball::")
		if id_str.is_valid_int():
			var ball := instance_from_id(int(id_str)) as BallPropScript
			if is_instance_valid(ball):
				try_carry_prop(ball)
		return
	if action_id.begins_with("carry_crate::"):
		var id_str := action_id.trim_prefix("carry_crate::")
		if id_str.is_valid_int():
			var crate := instance_from_id(int(id_str)) as CrateScript
			if is_instance_valid(crate):
				try_carry_prop(crate)


func try_carry_prop(prop: Node3D) -> Dictionary:
	if not is_instance_valid(prop):
		return {"ok": false, "reason": "invalid_prop"}
	if prop.has_method("is_carryable") and not bool(prop.call("is_carryable")):
		_last_feedback = "%s is too heavy to carry." % String(prop.name)
		_update_hud()
		return {"ok": false, "reason": "not_carryable"}
	if _inventory == null or not is_instance_valid(_player):
		return {"ok": false, "reason": "missing_runtime"}
	if is_instance_valid(_carried_prop) or _player.is_carrying_two_handed():
		_last_feedback = "Already carrying a two-handed object."
		_update_hud()
		return {"ok": false, "reason": "already_carrying"}

	if _inventory.has_method("prepare_hands_for_two_handed"):
		_inventory.call("prepare_hands_for_two_handed")

	var item: Dictionary = prop.call("make_inventory_item")
	if item.is_empty():
		return {"ok": false, "reason": "invalid_item"}

	var uid := str(_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, item))
	if uid.is_empty():
		_last_feedback = "Both hands must be empty! Press [H] to stow hand item first."
		_update_hud()
		return {"ok": false, "reason": "hands_busy"}

	if prop.has_method("set_carried_state"):
		prop.call("set_carried_state", true)
	_player.hold_two_handed(prop)
	_carried_prop = prop
	_last_feedback = "Carrying %s. Hold [LMB] to throw into the basket, or press [Q] to drop." % String(prop.name)
	_update_hud()
	return {"ok": true, "uid": uid}


func _on_hands_busy(_item: Dictionary) -> void:
	_last_feedback = "Hands busy: press [H] to stow hand item before carrying."
	_update_hud()


func _on_items_dropped_to_world(items: Array[Dictionary]) -> void:
	for item in items:
		if not is_instance_valid(_carried_prop):
			continue
		var prop_id := int(item.get("prop_instance_id", -1))
		if prop_id == _carried_prop.get_instance_id() or ITEM_DATA_SCRIPT.is_two_handed(item):
			_release_carried_prop()
			return


func _release_carried_prop() -> void:
	if not is_instance_valid(_carried_prop) or not is_instance_valid(_player):
		_carried_prop = null
		return
	var prop := _carried_prop
	_carried_prop = null
	_player.release_two_handed()
	if prop.get_parent() != self:
		prop.reparent(self, true)

	if prop is BallPropScript:
		var ball := prop as BallPropScript
		ball.global_transform = _player.compute_drop_transform(0.85, ball.get_radius())
		ball.set_carried_state(false)
		var forward := Vector3(-sin(_player.body_yaw), 0.0, -cos(_player.body_yaw)).normalized()
		ball.apply_drop_roll_impulse(forward)
	elif prop is CrateScript:
		var crate := prop as CrateScript
		var half_h := crate.get_half_height()
		var drop_xf := _player.compute_drop_transform(0.85, half_h)
		drop_xf.origin.y = maxf(0.01, drop_xf.origin.y - half_h)
		crate.global_transform = drop_xf
		crate.set_carried_state(false)
	else:
		prop.global_transform = _player.compute_drop_transform(0.85, 0.20)
		if prop.has_method("set_carried_state"):
			prop.call("set_carried_state", false)

	if is_instance_valid(_inventory) and _inventory.has_method("restore_stowed_hands"):
		_inventory.call("restore_stowed_hands")
	_last_feedback = "Dropped %s." % String(prop.name)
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
		if ITEM_DATA_SCRIPT.is_two_handed(item_dict):
			_inventory.call("remove_item_by_uid", cid, str(p.get("uid", "")))


func _on_two_handed_throw_requested(
	prop: Node3D,
	impulse_velocity: Vector3,
	_angular_vel: Vector3
) -> void:
	var label: String = String(prop.name) if is_instance_valid(prop) else "cargo"
	if prop == _carried_prop:
		_carried_prop = null
	_clear_two_handed_from_inventory()
	if is_instance_valid(_inventory) and _inventory.has_method("restore_stowed_hands"):
		_inventory.call("restore_stowed_hands")
	_last_feedback = "Threw %s (%.1f m/s)!" % [label, impulse_velocity.length()]
	_update_hud()


func _on_prop_thrown_impacted(speed: float, collider: Node) -> void:
	var hit_name: String = str(collider.name) if is_instance_valid(collider) else "surface"
	_last_feedback = "Thrown prop impacted %s (%.1f m/s)." % [hit_name, speed]
	_update_hud()


func _on_pulley_weight_changed(total_mass: float, ratio: float) -> void:
	_last_feedback = "Basket load: %.1f kg (target descent %.0f%%)." % [total_mass, ratio * 100.0]
	_update_hud()


func _on_pulley_threshold_crossed(activated: bool) -> void:
	if activated:
		_last_feedback = "Threshold crossed! Linked gate raised!"
	else:
		_last_feedback = "Basket rose above threshold — linked gate lowered."
	_update_hud()


func _on_pulley_item_caught(body: Node3D) -> void:
	if is_instance_valid(body):
		_last_feedback = "Basket caught %s!" % String(body.name)
		_update_hud()


func _on_pulley_ratchet_lock_changed(locked: bool) -> void:
	if locked:
		_last_feedback = "Ratchet pawl LOCKED! Walk to the right stanchion lever and press [E] to release."
	else:
		_last_feedback = "Ratchet pawl released — basket free to rebound."
	_update_hud()


func _on_inventory_changed() -> void:
	_update_hud()


func _reset_arena() -> void:
	if is_instance_valid(_carried_prop):
		_release_carried_prop()
		_clear_two_handed_from_inventory()
	for prop in _props:
		if not is_instance_valid(prop):
			continue
		var xf: Transform3D = _prop_spawn_xforms.get(prop.get_instance_id(), prop.global_transform)
		prop.global_transform = xf
		if prop is RigidBody3D:
			var rb := prop as RigidBody3D
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
	if is_instance_valid(_pulley):
		_pulley.reset_mechanism()
	_last_feedback = "Arena & pulley mechanism reset."
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if _has_active_modal():
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			var code := ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
			if code == KEY_R:
				_reset_arena()
				get_viewport().set_input_as_handled()
			elif code == KEY_F4 and is_instance_valid(_player):
				_player.toggle_view()
				get_viewport().set_input_as_handled()


func _update_hud() -> void:
	if not is_instance_valid(_status_label) or not is_instance_valid(_pulley):
		return
	var mass_kg := _pulley.get_total_mass()
	var tip_kg := _pulley.counterweight_mass * _pulley.balance_mass_factor
	var ratio_pct := _pulley.get_current_ratio() * 100.0
	var gate_y: float = _linked_gate.position.y if is_instance_valid(_linked_gate) else 0.0
	var carried_str: String = String(_carried_prop.name) if is_instance_valid(_carried_prop) else "None"
	_status_label.text = (
		"Pulley Basket Counterweight Arena (F6 Playable Test)\n"
		+ "Basket Load: %.1f / %.1f kg | Descent: %.0f%% | Gate: %s (y=%.2fm) | Ratchet: %s | Carrying: %s\n" % [
			mass_kg,
			tip_kg,
			ratio_pct,
			"OPEN" if _pulley.is_threshold_activated() else "CLOSED",
			gate_y,
			"LOCKED" if _pulley.is_ratchet_locked() else "FREE",
			carried_str,
		]
		+ "Controls: [WASD] Move  [Space] Jump into Basket (65kg)  [E] Carry 40x40 / Pull Right-Stanchion Ratchet Lever  [Hold LMB] Throw  [Q] Drop  [R] Reset\n"
		+ "Status: %s" % _last_feedback
	)
