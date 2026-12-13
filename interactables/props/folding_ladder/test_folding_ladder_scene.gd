extends "res://interactables/InteractableTest.gd"
## Playable F6 whitebox test controller for FoldingLadder.tscn:
##   - Carry folded ladder two-handed ([E]), drop ([Q]), or smart-deploy ([F]/[E])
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


func _input(event: InputEvent) -> void:
	if not _has_active_modal() and not _player.is_mounted_on_prop() and event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if is_instance_valid(_carried_ladder) and (key == KEY_F or event.is_action_pressed("interact")):
			_deploy_carried_ladder_smart()
			get_viewport().set_input_as_handled()
			return
		if key == KEY_R and not _player.is_carrying_two_handed():
			var near := _find_nearest_ladder(2.6)
			if is_instance_valid(near) and not near.is_carryable():
				_recover_ladder(near)
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("interact") and not _player.is_carrying_two_handed():
			# The waist-height prompt is below the camera when descending from the ledge.
			for ladder in [_ladder_folded, _ladder_climb]:
				if is_instance_valid(ladder) and ladder.get_ladder_state() == FoldingLadderScript.LadderState.DEPLOYED_CLIMB:
					if ladder.get_top_dismount_pos().distance_to(_player.global_position) < 1.05:
						_try_climb_ladder(ladder)
						get_viewport().set_input_as_handled()
						return
	super._input(event)


func _recover_ladder(ladder: FoldingLadderScript) -> void:
	if ladder.is_climbing() or _player.is_carrying_two_handed():
		return
	if ladder.is_passable_bridge():
		var local := ladder.to_local(_player.global_position)
		if local.z < -0.30 and local.z > -ladder.get_deployed_length() + 0.30 and absf(local.x) < 0.46:
			runtime.toast("先走到岸上，再收梯")
			return
	ladder.stow_and_fold(true)
	_try_carry_ladder(ladder)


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
			_recover_ladder(ladder)


func _ladder_from_action(action_id: String, prefix: String) -> FoldingLadderScript:
	var id_str := action_id.trim_prefix(prefix)
	if id_str.is_valid_int():
		return instance_from_id(int(id_str)) as FoldingLadderScript
	return null


func _try_carry_ladder(ladder: FoldingLadderScript) -> void:
	if is_instance_valid(_carried_ladder) or not ladder.is_carryable() or _inventory == null:
		return
	if _player.is_carrying_two_handed() or _player.is_mounted_on_prop():
		return
	_prepare_hands_for_two_handed()
	var item: Dictionary = ladder.make_inventory_item()
	var uid := str(_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, item))
	if uid.is_empty():
		_restore_stowed_hands()
		runtime.toast("请先腾出双手")
		_update_hud()
		return
	ladder.set_carried_state(true)
	_player.hold_two_handed(ladder)
	_carried_ladder = ladder
	_last_feedback = "Carrying %s. Face 2.5m Wall or 2.0m Gap & press [F]/[E] to deploy, or [Q] to drop." % ladder.name
	_update_hud()


func _try_climb_ladder(ladder: FoldingLadderScript) -> void:
	if is_instance_valid(_carried_ladder):
		_last_feedback = "Drop or deploy carried ladder before climbing."
		_update_hud()
		return
	if ladder.is_transitioning():
		runtime.toast("等待梯子展开")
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
	var exclude: Array[RID] = [_player.get_rid()]
	var plan := ladder.plan_deployment(_player.global_position, _get_player_forward(), exclude, true, true)
	if not plan.ok:
		runtime.toast(deployment_hint(plan))
		return
	var hand := SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND
	var record: Dictionary = _inventory.get_storage_container(hand).get_placement_in_slot(0)
	if record.is_empty() or record.get("locked", false) or _player.held_two_handed != ladder:
		return
	# Reparent first. Removing the node during its unfold tween cancels the hinge animation.
	_player.release_two_handed()
	ladder.reparent(self, true)
	var result := ladder.apply_deployment(plan, false, exclude)
	if not result.ok:
		ladder.set_carried_state(true)
		_player.hold_two_handed(ladder)
		runtime.toast("架设失败，检查两端高度")
		return
	_carried_ladder = null
	_inventory.remove_item_by_uid(hand, record.uid)
	_restore_stowed_hands()
	runtime.toast("已架桥，走到岸上按 R 收梯" if ladder.is_passable_bridge() else "按 E 攀爬，W 上行，S 下行")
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
	_restore_stowed_hands()
	_last_feedback = "Dropped %s (FOLDED)." % ladder.name
	_update_hud()


func _get_player_forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _player.yaw)


func deployment_hint(plan: Dictionary) -> String:
	if plan.ok:
		return "F  架桥" if plan.recommended_state == FoldingLadderScript.LadderState.DEPLOYED_BRIDGE else "F  靠墙架梯"
	match plan.reason:
		"no_landing": return "梯顶没有可站立的平台"
		"obstructed": return "梯身或出口被挡住，稍向侧面移动"
		"unsupported_bridge": return "正对沟沿，让两端都落在岸上"
	return "靠近并面向矮墙或沟沿"


func _find_nearest_ladder(max_dist: float) -> FoldingLadderScript:
	var best: FoldingLadderScript = null
	var best_d := max_dist
	for node in get_tree().get_nodes_in_group(&"folding_ladder"):
		var ld := node as FoldingLadderScript
		if not is_instance_valid(ld) or ld == _carried_ladder:
			continue
		var d := ld.global_position.distance_to(_player.global_position)
		if ld.is_passable_bridge():
			d = minf(d, _player.global_position.distance_to(ld.get_bridge_endpoints().end))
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
		+ "Keys: [E] Carry/Climb/Fold  [F]/[E] Deploy/Toggle/Fold  [W/S+Shift] Climb/Slide  [Space] Jump-Off/Mantle  [Q] Drop\n"
		+ "Status: %s" % _last_feedback
	)
