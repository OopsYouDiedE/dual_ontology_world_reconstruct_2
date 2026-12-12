extends AcademyLevelBase
## Playable F6 whitebox test controller for FoldingLadder.tscn:
##   - Carry folded ladder two-handed ([E]), drop ([Q]), or smart-deploy ([F]/[R])
##   - Auto-snaps 72 deg against the 2.5m wall/ledge, or lays flat across the 2.0m chasm
##   - Climb with [W/S] + [Shift] fast-climb/slide, [Space] jump-off or top-mantle, [E] dismount

const FoldingLadderScript := preload("res://interactables/props/folding_ladder/FoldingLadder.gd")
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")

@onready var _player: ShoulderPlayer3D = $Player
@onready var _ladder_folded: FoldingLadderScript = $FoldingLadderFolded
@onready var _ladder_climb: FoldingLadderScript = $FoldingLadderClimb

var _inventory: Node = null
var _inventory_hud: CanvasLayer = null
var _status_label: Label = null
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


func _configure_level_options() -> void:
	set_meta("disable_whitebox_studio_lights", true)


func get_level_camera() -> Camera3D:
	return _player.camera if is_instance_valid(_player) and is_instance_valid(_player.camera) else super.get_level_camera()


func get_player_position() -> Vector3:
	return _player.global_position if is_instance_valid(_player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return _player


func _on_level_ready() -> void:
	_mount_inventory_hud()
	_build_status_overlay()
	if is_instance_valid(_player):
		_player.yaw = 0.0
		_player.body_yaw = 0.0
		_player.pitch = deg_to_rad(-14.0)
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
		_inventory.connect("inventory_changed", Callable(self, "_update_hud"))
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
	style.border_color = Color(0.79, 0.64, 0.36, 0.72)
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


func _process(delta: float) -> void:
	_hud_refresh_accum += delta
	if _hud_refresh_accum >= 0.08:
		_hud_refresh_accum = 0.0
		_update_hud()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_climbing_ladder) or not is_instance_valid(_player):
		_climbing_ladder = null
		return
	if not _climbing_ladder.is_climbing():
		_climbing_ladder = null
		return

	var input_y := 0.0
	if Input.is_action_pressed("move_up") or Input.is_key_pressed(KEY_W):
		input_y += 1.0
	if Input.is_action_pressed("move_down") or Input.is_key_pressed(KEY_S):
		input_y -= 1.0
	var sprint_held := Input.is_key_pressed(KEY_SHIFT)
	var jump_pressed := Input.is_action_just_pressed("jump") or Input.is_key_pressed(KEY_SPACE)

	var res: Dictionary = _climbing_ladder.apply_rider_input(Vector2(0.0, input_y), jump_pressed, sprint_held, delta)
	if bool(res.get("ok", false)):
		_player.global_position = res["position"] as Vector3
		_player.velocity = Vector3.ZERO
		if bool(res.get("dismounted", false)):
			var mode: StringName = res.get("dismount_mode", &"none")
			if mode == &"jump_off":
				_player.velocity = res.get("jump_impulse", Vector3.ZERO) as Vector3
				_last_feedback = "Jumped off ladder!"
			elif mode == &"top_mantle":
				_last_feedback = "Mantled onto 2.5m upper ledge!"
			else:
				_last_feedback = "Stepped off bottom of ladder."
			_climbing_ladder = null
			_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	var code := ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode

	if is_instance_valid(_climbing_ladder):
		if code == KEY_E:
			var pos: Vector3 = _climbing_ladder.request_rider_dismount(_player)
			_player.global_position = pos
			_player.velocity = Vector3.ZERO
			_climbing_ladder = null
			_last_feedback = "Dismounted ladder via [E]."
			_update_hud()
			get_viewport().set_input_as_handled()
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
	var res: Dictionary = ladder.begin_climb(_player)
	if bool(res.get("ok", false)):
		_climbing_ladder = ladder
		_player.global_position = res["position"] as Vector3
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
