extends AcademyLevelBase
class_name SynergyE02D04I02TestbedLevel
## E-02 × D-04 × I-02 grand finale 3-rule climax testbed (levels/sandbox_rules_w5/test_synergy_e02_d04_i02/test_synergy_e02_d04_i02.tscn):
##   1) Corridor (D-04): Refill coins at `finale_coins` and scatter to stall `finale_counter` 12s.
##   2) Telegraph (I-02): Copy raw syllables on `finale_telegraph` -> `tg_cmd_sanctum_open = true`,
##      opening `SanctumInnerDoor` into the Essence Sanctum.
##   3) Sanctum (E-02): Choose either to soothe strain with tea (`MortalFinaleExit`) or intentionally
##      cross stages 1 -> 2 -> 3 to unlock `AscendedFinaleExit`!

var root: Node3D
var player: ShoulderPlayer3D
var e02_rule: EssenceAssimilationRule
var d04_rule: CountingDaemonRule
var i02_rule: TelegraphRule
var _readout: Label
var _readout_on := false
var _exit_toasted := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_e02_d04_i02_testbed",
		"title": "Synergy E-02 x D-04 x I-02 Finale Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_stall", "how": "拾取碎铜币并抛撒钉死走廊计数守护进程 D-04", "source_id": "d04_supply_finale_coins", "condition": "守护进程在吸引范围内", "effect": "counting_daemon_stalled = true，安全操作电报台", "dialogue_id": ""},
			{"id": "trg_tg", "how": "E 在电报台逐原始音节照抄发报 I-02", "source_id": "i02_raw_finale_telegraph", "condition": "逐音节照抄严禁意译", "effect": "tg_cmd_sanctum_open = true，开启终局禁室门", "dialogue_id": ""},
			{"id": "trg_finale", "how": "E 在禁室内以烟茶守凡人或跨过三阶异化飞升 E-02", "source_id": "e02_altar_finale_altar", "condition": "禁室已开启", "effect": "自主抉择凡人终局或三阶非人飞升终局", "dialogue_id": "dlg_finale"},
		],
		"dialogues": [
			{"id": "dlg_finale", "speaker": "", "text_zh": "三律汇流——终局圣殿已向你的最终抉择敞开！", "text_en": "Three rules converged—the finale sanctum opened to your ultimate choice!"},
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
	runtime.toast(R18n.pick("终局三律联动 · 撒币钉死 D-04 → 照抄电报 I-02 开门 → 在禁室抉择 E-02 终局！", "Grand Finale Synergy · Stall D-04 → Transmit raw I-02 → Choose E-02 ending!"), 5.5)

func _on_world_rules_attached() -> void:
	e02_rule = world_rules.system("E-02") as EssenceAssimilationRule
	d04_rule = world_rules.system("D-04") as CountingDaemonRule
	i02_rule = world_rules.system("I-02") as TelegraphRule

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
		elif d04_rule != null and d04_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif i02_rule != null and i02_rule.handle_action(action_id):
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
	if not _exit_toasted and is_instance_valid(player) and player.global_position.x >= 18.0:
		_exit_toasted = true
		runtime.toast(R18n.pick("★ 终局通关！E-02 × D-04 × I-02 三规则终局试炼完成！", "★ FINALE CLEARED! E-02 × D-04 × I-02 Tri-Rule Finale Complete!"), 5.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "D-04 stalled=%s | I-02 open=%s\nE-02 stage=%s/3 ascended=%s" % [
		str(f.get("counting_daemon_stalled", false)),
		str(f.get("tg_cmd_sanctum_open", false)),
		str(f.get("essence_stage", 0)),
		str(f.get("essence_ascended", false)),
	]
