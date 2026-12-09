extends AcademyLevelBase
class_name HilbertRuleTestbedLevel
## M-01 single-mechanic testbed (levels/sandbox_rules_w4/test_hilbert_rule/test_hilbert_rule.tscn):
##   - Shift copper rail forward (`hilbert_shift:dorm_west:forward`) -> doorplates 1/2/3 become 2/3/4,
##     extruding SecretRoom1Door (`hilbert_room1_open_dorm_west = true`) and tallying `debt_m01 = 2`.
##   - Standing inside Room 1 blocks reverting (anti-entombment lock).
##   - Exiting Room 1 and reverting (`hilbert_shift:dorm_west:revert`) closes Room 1, clears `debt_m01 = 0`,
##     and unlocks CorridorExitGate.

var root: Node3D
var player: ShoulderPlayer3D
var m01_rule: HilbertShiftRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "hilbert_rule_testbed",
		"title": "M-01 Hilbert Doorplate Shift Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_shift_fwd", "how": "E 推动宿管铜滑轨顺移门牌 n → n+1", "source_id": "m01_fwd_dorm_west", "condition": "位于走廊铜滑轨旁", "effect": "挤出 1 号密室并记入 debt_m01", "dialogue_id": "dlg_extruded"},
			{"id": "trg_shift_rev", "how": "E 退出密室后逆移归位 n+1 → n", "source_id": "m01_rev_dorm_west", "condition": "玩家已离开 1 号密室防活埋区", "effect": "合拢密室、核销赤字并解锁走廊出口", "dialogue_id": "dlg_reverted"},
		],
		"dialogues": [
			{"id": "dlg_extruded", "speaker": "", "text_zh": "门牌顺号挪动，走廊拉长，西侧凭空挤出了一间 1 号密室！", "text_en": "Doorplates shifted n→n+1—an extruded Room 1 appeared at the west end!"},
			{"id": "dlg_reverted", "speaker": "", "text_zh": "门牌归位，1 号密室轰然合拢，承负赤字已核销。", "text_en": "Doorplates reverted home—Room 1 sealed shut and debt cleared."},
		],
	}

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	_readout = Label.new()
	_readout.name = "RuleReadout"
	_readout.position = Vector2(18, 72)
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("e69d7e"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("M-01 希尔伯特门牌测试关 · 顺移铜滑轨挤出 1 号密室，取物后退出并逆移归位平账", "M-01 Hilbert Testbed · Shift doorplates n→n+1 to extrude Room 1, then exit and revert to clear debt"), 5.5)

func _on_world_rules_attached() -> void:
	m01_rule = world_rules.system("M-01") as HilbertShiftRule
	if m01_rule != null:
		m01_rule.corridor_shifted.connect(func(_cid: String, off: int):
			play_dialogue("dlg_extruded" if off > 0 else "dlg_reverted")
			runtime.refresh_interactions()
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if not ctx.get("handled_by_rules", false):
		if m01_rule != null and m01_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F3:
		_readout_on = not _readout_on
		if is_instance_valid(_readout):
			_readout.visible = _readout_on
		get_viewport().set_input_as_handled()
		return
	super._input(event)

func _process(_delta: float) -> void:
	if not _exit_reached and is_instance_valid(player) and player.global_position.x > 12.3:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "M-01 shift=%s room1_open=%s\nstretch=%.2f debt_m01=%s" % [
		str(f.get("hilbert_shift_dorm_west", 0)),
		str(f.get("hilbert_room1_open_dorm_west", false)),
		float(f.get("hilbert_stretch_dorm_west", 0.0)),
		str(f.get("debt_m01", 0)),
	]
