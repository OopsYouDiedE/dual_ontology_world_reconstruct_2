extends AcademyLevelBase
class_name PendulumRuleTestbedLevel
## T-01 single-mechanic testbed (levels/sandbox_rules/test_pendulum_rule/test_pendulum_rule.tscn):
##   - Sync pocket watch at PocketWatchSyncPoint3D (`sync_watch:hall`)
##   - Observe 8.1s distorted pendulum double-tick red bezel & TemporalGate3D brass lamp
##   - Push gate during safe window -> arrives in North Normal Exit (`normal_target`)
##   - Push gate during double-tick window (or manually offset watch +1 beat) -> warps to
##     East Safe Mis-Warped Wing (`wrong_warp_target`), collect Hidden Wing Key, return via
##     one-way Return Door (`t01_return_hall`)

var root: Node3D
var player: ShoulderPlayer3D
var pendulum_rule: PendulumRule
var wing_key_taken := false
var reached_normal_exit := false
var _readout: Label
var _readout_on := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "pendulum_rule_testbed",
		"title": "T-01 Pendulum Rule Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_sync_watch", "how": "E 对摆校准怀表", "source_id": "t01_sync_hall", "condition": "任何时候", "effect": "watch_synced_hall = true, watch_offset_hall = 0", "dialogue_id": "dlg_synced"},
			{"id": "trg_offset_watch", "how": "E 拨偏怀表 1 格", "source_id": "t01_offset_hall", "condition": "主动切入废翼", "effect": "强制进入双跳共振窗，推铁门单向切入隐藏废翼", "dialogue_id": "dlg_offset"},
			{"id": "trg_push_gate", "how": "E 推开主楼共振铁门", "source_id": "t01_gate_main_iron_gate", "condition": "安全窗 vs 双跳窗", "effect": "安全窗进正常出口；双跳窗传送至安全废翼样板间", "dialogue_id": ""},
			{"id": "trg_wing_key", "how": "E 拾取废翼隐藏钥匙", "source_id": "wing_hidden_key", "condition": "进入错位废翼后", "effect": "获得废翼隐藏钥匙奖励", "dialogue_id": "dlg_wing_key"},
			{"id": "trg_return_hall", "how": "E 废翼单向回程门", "source_id": "wing_return_door", "condition": "位于错位废翼", "effect": "安全返回傅科摆大厅（零死档）", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_synced", "speaker": "", "text_zh": "怀表已对准大厅 12.24 米傅科摆。留意双跳红光，顿步两秒再推铁门。", "text_en": "Pocket watch synced to the 12.24m hall pendulum. Wait out any red double-tick before pushing the gate."},
			{"id": "dlg_offset", "speaker": "", "text_zh": "刻意拨偏了怀表一格——门框铜灯泛红双颤，现在推门将切入隐藏废翼！", "text_en": "Watch offset by one beat—the brass lintel flashes red. Pushing the gate now will warp into the hidden wing!"},
			{"id": "dlg_normal_exit", "speaker": "", "text_zh": "安全窗推门成功，稳稳抵达正常北翼出口。", "text_en": "Clean pass through the safe window—arrived at the normal north exit."},
			{"id": "dlg_warped", "speaker": "", "text_zh": "嗒-嗒！踩中双跳共振窗，落入了错位废翼安全样板间。", "text_en": "Tick-tick! Caught the double-tick window and warped into the mis-warped wing."},
			{"id": "dlg_wing_key", "speaker": "", "text_zh": "在错位废翼拿到了隐藏钥匙！可从单向回程门返回大厅。", "text_en": "Claimed the hidden wing key! Use the one-way return door to head back to the hall."},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("f5cf82"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("T-01 测试关 · E 校表/拨偏/推铁门 · F2 规则蓝图 · F3 读数", "T-01 Testbed · E sync/offset/push gate · F2 blueprint · F3 readout"), 5.5)

func _on_world_rules_attached() -> void:
	pendulum_rule = world_rules.system("T-01") as PendulumRule
	if pendulum_rule == null:
		push_error("pendulum_rule_testbed: T-01 did not wake")
		return
	pendulum_rule.watch_synced_changed.connect(func(_pid: String, _s: bool, off: int):
		play_dialogue("dlg_offset" if off != 0 else "dlg_synced")
		runtime.refresh_interactions()
	)
	pendulum_rule.gate_pushed.connect(func(_gid: String, warped: bool):
		if warped:
			play_dialogue("dlg_warped")
		else:
			reached_normal_exit = true
			play_dialogue("dlg_normal_exit")
		runtime.refresh_interactions()
	)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	match action_id:
		"t01_take_wing_key":
			take_wing_key()
			return
		"t01_return_hall":
			if is_instance_valid(player):
				player.global_position = Vector3(5.0, 0.0, 7.0)
			runtime.refresh_interactions()
			return
		"t01_reset":
			reset_testbed()
			return
	if not ctx.get("handled_by_rules", false) and pendulum_rule != null and pendulum_rule.handle_action(action_id):
		world_rules.step(0.0)
		runtime.refresh_interactions()

func take_wing_key() -> bool:
	if wing_key_taken:
		return true
	wing_key_taken = true
	unlocked_flags["wing_key_taken"] = true
	var k := root.get_node_or_null("Rooms/MisWarpedWing/HiddenWingKey") as Node3D
	if k != null:
		k.visible = false
	play_dialogue("dlg_wing_key")
	runtime.refresh_interactions()
	return true

func reset_testbed() -> void:
	if pendulum_rule != null:
		pendulum_rule.reset_all()
	wing_key_taken = false
	reached_normal_exit = false
	unlocked_flags.erase("wing_key_taken")
	var k := root.get_node_or_null("Rooms/MisWarpedWing/HiddenWingKey") as Node3D
	if k != null:
		k.visible = true
	if is_instance_valid(player):
		player.global_position = Vector3(5.0, 0.0, 7.0)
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
	if _readout_on and is_instance_valid(_readout) and pendulum_rule != null:
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "T-01 hall: period=%.1fs drift=%s double_tick=%s\nsynced=%s offset=%s warped=%s key=%s" % [
		float(f.get("pendulum_period_hall", 7.0)),
		str(f.get("pendulum_drifting_hall", false)),
		str(f.get("pendulum_double_tick_hall", false)),
		str(f.get("watch_synced_hall", false)),
		str(f.get("watch_offset_hall", 0)),
		str(f.get("temporal_gate_warped_main_iron_gate", false)),
		"taken" if wing_key_taken else "-",
	]
