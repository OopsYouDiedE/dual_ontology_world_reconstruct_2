extends "res://interactables/InteractableTest.gd"
## Playable F6 whitebox test controller for FoldingLadder.tscn:
##   - Carry folded ladder two-handed ([E]), drop ([Q]), or smart-deploy ([F]/[R])
##   - Auto-snaps 72 deg against the 2.5m wall/ledge, or lays flat across the 2.0m chasm
##   - Climb with [W/S] + [Shift] fast-climb/slide, [Space] jump-off or top-mantle, [E] dismount

const FoldingLadderScript := preload("res://interactables/props/folding_ladder/FoldingLadder.gd")

@onready var _ladder_folded: FoldingLadderScript = $FoldingLadderFolded
@onready var _ladder_climb: FoldingLadderScript = $FoldingLadderClimb

var _carried_ladder: FoldingLadderScript = null
var _climbing_ladder: FoldingLadderScript = null
var _hud_refresh_accum: float = 0.0
var _last_feedback: String = "Walk to FoldingLadderFolded [E] Carry -> face 2.5m Wall or 2.0m Gap & press [F] to deploy, or [E] on leaned ladder to climb."


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_folding_ladder",
		"title": "Folding Ladder Whitebox Test",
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


func _on_level_ready() -> void:
	_inventory_hud.reserved_world_keys.assign([KEY_F])
	_bind_test_inventory()
	_player.interactive_prop_dismounted.connect(_on_dismounted)
	if is_instance_valid(_player):
		_player.pitch = deg_to_rad(-14.0)
	_update_hud()


func _bind_test_inventory() -> void:
	if _inventory.has_signal("inventory_changed"):
		_inventory.connect("inventory_changed", Callable(self, "_update_hud"))
	if _inventory.has_signal("hands_busy"):
		_inventory.connect("hands_busy", Callable(self, "_on_hands_busy"))
	if _inventory.has_signal("items_dropped_to_world"):
		_inventory.connect("items_dropped_to_world", Callable(self, "_on_items_dropped_to_world"))


func _process(delta: float) -> void:
	_hud_refresh_accum += delta
	if _status_panel.visible and _hud_refresh_accum >= 0.08:
		_hud_refresh_accum = 0.0
		_update_hud()


func _on_dismounted(_prop: Node3D, _velocity: Vector3) -> void:
	_climbing_ladder = null
	_last_feedback = "已离开梯子"
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if _has_active_modal():
		return
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	var code := ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode

	if _player.is_mounted_on_prop():
		return
	if code == KEY_F or code == KEY_R:
		if is_instance_valid(_carried_ladder):
			_deploy_carried_ladder_smart()
			get_viewport().set_input_as_handled()
			return
		var near := _find_nearest_ladder(2.6)
		if is_instance_valid(near):
			if code == KEY_R and near.get_ladder_state() != FoldingLadderScript.LadderState.FOLDED:
				near.stow_and_fold(false)
				_last_feedback = "Folded %s via [R]. Press [E] to carry." % near.name
				_update_hud()
				get_viewport().set_input_as_handled()
			elif code == KEY_F:
				var fwd := _get_player_forward()
				var res: Dictionary = near.toggle_deploy_mode(_player.global_position, fwd, false)
				_last_feedback = "Toggled %s -> %s (%s)." % [near.name, near.get_state_name(), "OK" if bool(res.get("ok", false)) else str(res.get("reason", "blocked"))]
				_update_hud()
				get_viewport().set_input_as_handled()


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id.begins_with("carry_ball::") or action_id.begins_with("carry_crate::"):
		_carry_cargo(action_id)
		return
	if action_id.begins_with("carry_ladder::"):
		var ladder := _ladder_from_action(action_id, "carry_ladder::")
		if is_instance_valid(ladder):
			_try_carry_ladder(ladder)
	elif action_id.begins_with("climb_ladder::"):
		var ladder := _ladder_from_action(action_id, "climb_ladder::")
		if is_instance_valid(ladder):
			_try_climb_ladder(ladder)
	elif action_id.begins_with("fold_ladder::"):
		var ladder := _ladder_from_action(action_id, "fold_ladder::")
		if is_instance_valid(ladder):
			ladder.stow_and_fold(false)
			_last_feedback = "Folded bridge %s back to 1.35m bundle." % ladder.name
			_update_hud()


func _ladder_from_action(action_id: String, prefix: String) -> FoldingLadderScript:
	var id_str := action_id.trim_prefix(prefix)
	if id_str.is_valid_int():
		return instance_from_id(int(id_str)) as FoldingLadderScript
	return null


func _try_carry_ladder(ladder: FoldingLadderScript) -> void:
	if is_instance_valid(_carried_ladder) or not ladder.is_carryable() or _inventory == null:
		return
	var item: Dictionary = ladder.make_inventory_item()
	var uid := str(_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, item))
	if uid.is_empty():
		_last_feedback = "Both hands must be empty to carry ladder!"
		_update_hud()
		return
	ladder.set_carried_state(true)
	_player.hold_two_handed(ladder)
	_carried_ladder = ladder
	_last_feedback = "Carrying %s. Face 2.5m Wall or 2.0m Gap & press [F]/[R] to deploy, or [Q] to drop." % ladder.name
	_update_hud()


func _try_climb_ladder(ladder: FoldingLadderScript) -> void:
	if is_instance_valid(_carried_ladder):
		_last_feedback = "Drop or deploy carried ladder before climbing."
		_update_hud()
		return
	if _player.mount_interactive_prop(ladder):
		_climbing_ladder = ladder
		_player.global_position = ladder.get_climb_position_at(ladder.get_climb_progress())
		_player.velocity = Vector3.ZERO
		_last_feedback = "Climbing %s: [W/S] Climb | [Shift] Fast/Slide | [Space] Jump-Off/Mantle | [E] Dismount." % ladder.name
		_update_hud()


func _deploy_carried_ladder_smart() -> void:
	if not is_instance_valid(_carried_ladder) or not is_instance_valid(_player):
		return
	var ladder := _carried_ladder
	var fwd := _get_player_forward()
	var exclude_rids: Array[RID] = [_player.get_rid()]
	var res: Dictionary = ladder.deploy_smart(_player.global_position, fwd, false, exclude_rids, true)
	if not bool(res.get("ok", false)):
		ladder.set_deploy_readiness_hint(false)
		_last_feedback = "Cannot deploy here: %s. Step back or turn toward wall/gap." % str(res.get("reason", "obstructed"))
		_update_hud()
		return
	ladder.set_deploy_readiness_hint(true)
	_carried_ladder = null
	_player.release_two_handed()
	if _inventory != null:
		_inventory.call("drop_hand_item", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, false)
	if ladder.get_parent() != self:
		ladder.reparent(self, true)
	_last_feedback = "Deployed %s as %s! Press [R] nearby to fold back up." % [ladder.name, ladder.get_state_name()]
	_update_hud()


func _on_hands_busy(_item: Dictionary) -> void:
	_last_feedback = "Hands busy: empty both hands before carrying the folding ladder."
	_update_hud()


func _on_items_dropped_to_world(_items: Array[Dictionary]) -> void:
	if not is_instance_valid(_carried_ladder) or not is_instance_valid(_player):
		return
	var ladder := _carried_ladder
	_carried_ladder = null
	_player.release_two_handed()
	if ladder.get_parent() != self:
		ladder.reparent(self, true)
	var drop_xf := _player.compute_drop_transform(0.95, 0.05)
	drop_xf.origin.y = maxf(0.02, drop_xf.origin.y)
	ladder.global_transform = drop_xf
	ladder.set_carried_state(false)
	_last_feedback = "Dropped %s (FOLDED)." % ladder.name
	_update_hud()


func _get_player_forward() -> Vector3:
	if is_instance_valid(_player) and is_instance_valid(_player.facing):
		var f := -_player.facing.global_transform.basis.z
		f.y = 0.0
		if f.length_squared() > 0.0001:
			return f.normalized()
	return Vector3(-sin(_player.body_yaw), 0.0, -cos(_player.body_yaw)).normalized()


func _find_nearest_ladder(max_dist: float) -> FoldingLadderScript:
	var best: FoldingLadderScript = null
	var best_d := max_dist
	for node in get_tree().get_nodes_in_group(&"folding_ladder"):
		var ld := node as FoldingLadderScript
		if not is_instance_valid(ld) or ld == _carried_ladder:
			continue
		var d := ld.global_position.distance_to(_player.global_position)
		if d < best_d:
			best_d = d
			best = ld
	return best


func _update_hud() -> void:
	if not is_instance_valid(_status_label):
		return
	var carry_str: String = String(_carried_ladder.name) if is_instance_valid(_carried_ladder) else "None"
	var climb_str := "None"
	if is_instance_valid(_climbing_ladder):
		climb_str = "%s (Rung %d/8, %.0f%%)" % [
			_climbing_ladder.name,
			_climbing_ladder.get_current_rung_index() + 1,
			_climbing_ladder.get_climb_progress() * 100.0,
		]
	_status_label.text = (
		"Folding Ladder Playable Whitebox (2.5m Climb Wall + 2.0m Bridge Gap)\n"
		+ "Carrying: %s | Climbing: %s\n" % [carry_str, climb_str]
		+ "Keys: [E] Carry/Climb/Fold  [F]/[R] Deploy/Toggle/Fold  [W/S+Shift] Climb/Slide  [Space] Jump-Off/Mantle  [Q] Drop\n"
		+ "Status: %s" % _last_feedback
	)
