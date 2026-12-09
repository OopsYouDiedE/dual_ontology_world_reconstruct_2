extends AcademyLevelBase
class_name EssenceRuleTestbedLevel
## E-02 single-mechanic testbed (levels/sandbox_rules_w5/test_essence_rule/test_essence_rule.tscn):
##   - Dual ending branches:
##     Branch A (Human Privilege): Invoke arcane rite once, soothe acute strain at `hearth_tea_01`
##       to preserve `human_privilege_intact = true` and exit via `MortalExitGate`.
##     Branch B (Non-Human Ascension): Invoke repeatedly with 2nd-confirmation across stages 1 -> 2 -> 3
##       (verifying tea/smoke cannot revert crossed stages), unlocking `AscensionGate` (`essence_ascended`)!

var root: Node3D
var player: ShoulderPlayer3D
var e02_rule: EssenceAssimilationRule
var _readout: Label
var _readout_on := false
var _exit_toasted := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "essence_rule_testbed",
		"title": "E-02 Essence Assimilation Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_soothe", "how": "E 在烟茶台饮茶抽烟压制急性压力", "source_id": "e02_tea_hearth_tea_01", "condition": "呼气结霜预警期间压制压力", "effect": "保住 human_privilege_intact = true，通行凡人主门", "dialogue_id": ""},
			{"id": "trg_ascend", "how": "E 在异化祭坛预警期间二次确认跨过三阶", "source_id": "e02_altar_winter_altar", "condition": "essence_warning == true 时主动再调用", "effect": "不可逆跨越阶梯 0→1→2→3，三阶解锁非人飞升门", "dialogue_id": "dlg_ascended"},
		],
		"dialogues": [
			{"id": "dlg_ascended", "speaker": "", "text_zh": "三阶异化不可逆落定——人类特权永久剥夺，苍白飞升之门为你敞开。", "text_en": "Stage 3 assimilation sealed irreversibly—human privilege lost, Ascension Gate unlocked."},
		],
	}

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	if is_instance_valid(player):
		player.rotation.y = 0.0
		player.spawn_at(player.global_position, -PI * 0.5)
	_readout = Label.new()
	_readout.name = "RuleReadout"
	_readout.position = Vector2(18, 72)
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("cbb8f2"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("E-02 异化阶梯测试关 · 以烟茶守住凡人特权，或主动二次确认跨过三阶踏入飞升", "E-02 Essence Testbed · Soothe strain with tea to stay mortal, or confirm crossing all 3 stages to ascend"), 5.5)

func _on_world_rules_attached() -> void:
	e02_rule = world_rules.system("E-02") as EssenceAssimilationRule
	if e02_rule != null:
		e02_rule.stage_crossed.connect(func(st: int):
			if st >= 3:
				play_dialogue("dlg_ascended")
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
		if e02_rule != null and e02_rule.handle_action(action_id):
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
	if not _exit_toasted and is_instance_valid(player) and player.global_position.x >= 10.0:
		_exit_toasted = true
		runtime.toast(R18n.pick("★ 飞升通关！三阶异化穿越非人飞升之门！", "★ ASCENDED CLEAR! Passed through the Ascension Gate!") if player.global_position.z >= 4.0 else R18n.pick("★ 凡人通关！坚守人类特权穿过凡人出口！", "★ MORTAL CLEAR! Preserved human privilege through the Mortal Exit!"), 5.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "E-02 stage=%s/3 strain=%.2f warn=%s\nhuman=%s ascended=%s" % [
		str(f.get("essence_stage", 0)),
		float(f.get("essence_strain", 0.0)),
		str(f.get("essence_warning", false)),
		str(f.get("human_privilege_intact", true)),
		str(f.get("essence_ascended", false)),
	]
