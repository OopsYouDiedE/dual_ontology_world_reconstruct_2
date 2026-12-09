extends AcademyLevelBase
class_name TelegraphRuleTestbedLevel
## I-02 single-mechanic testbed (levels/sandbox_rules_w3/test_telegraph_rule/test_telegraph_rule.tscn):
##   - Safe TelegraphDesk3D (`safe_exchange`): sending raw syllables opens SluiceGate;
##     sending paraphrase triggers a 12s east_wing grid overload blackout.
##   - Hijacked TelegraphDesk3D (`hijacked_exchange`): sending raw triggers blank dots (`telegram_blank_dots`);
##     pulling the cut-off lever within 2.5s aborts cleanly and confirms `exchange_compromised`.

var root: Node3D
var player: ShoulderPlayer3D
var tg_rule: TelegraphRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "telegraph_rule_testbed",
		"title": "I-02 Untranslatable Telegraph Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_raw", "how": "E 在安全电报台逐原始音节照抄发报", "source_id": "i02_raw_safe_exchange", "condition": "严禁白话意译", "effect": "写入 tg_cmd_sluice_open = true，水闸门开启", "dialogue_id": "dlg_sluice"},
			{"id": "trg_abort", "how": "E 纸带连打空点时 2.5s 内拉下急停断电闸", "source_id": "i02_abort_hijacked_exchange", "condition": "telegram_blank_dots == true", "effect": "安全停发并标记总机失守，避免电网过载", "dialogue_id": "dlg_aborted"},
		],
		"dialogues": [
			{"id": "dlg_sluice", "speaker": "", "text_zh": "原始音节无误发报，远端水闸门已应声开启！", "text_en": "Raw syllables transmitted verbatim—the sluice gate opened!"},
			{"id": "dlg_aborted", "speaker": "", "text_zh": "及时拉闸断电！纸带空点已停，成功避开失守总机的电网过载。", "text_en": "Cut-off pulled in time! Blank dots halted and grid overload avoided."},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("f0c478"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("I-02 原始电码测试关 · 逐音节照抄开水闸，空点时 2.5s 内拉闸急停", "I-02 Telegraph Testbed · Copy raw syllables to open the sluice; pull cut-off within 2.5s on blank dots"), 5.5)

func _on_world_rules_attached() -> void:
	tg_rule = world_rules.system("I-02") as TelegraphRule
	if tg_rule != null:
		tg_rule.command_executed.connect(func(_did: String, _ck: String):
			play_dialogue("dlg_sluice")
			runtime.refresh_interactions()
		)
		tg_rule.transmission_aborted.connect(func(_did: String):
			play_dialogue("dlg_aborted")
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
		if tg_rule != null and tg_rule.handle_action(action_id):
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
	if not _exit_reached and is_instance_valid(player) and player.global_position.x > 10.3:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "I-02 sluice=%s blank_dots=%s\ncompromised=%s overload_e=%s" % [
		str(f.get("tg_cmd_sluice_open", false)),
		str(f.get("telegram_blank_dots", false)),
		str(f.get("exchange_compromised_hijacked_exchange", false)),
		str(f.get("grid_overload_east_wing", false)),
	]
