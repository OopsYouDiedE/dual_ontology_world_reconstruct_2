extends AcademyLevelBase
class_name TransitRuleTestbedLevel
## S-05 single-mechanic testbed (levels/sandbox_rules_w2/test_transit_rule/test_transit_rule.tscn):
##   - Revolving Door (`revolving_door`, thresholds 2.5s / 5.5s):
##       Layer 0 (normal lobby), Layer 1 (Mezzanine with hidden key & pursuit_severed),
##       Layer 2 (Displaced Wing with debt_s05=1 and built-in safe return door)
##   - Elevator (`service_lift`, ELEVATOR mode): glancing back >= 135 deg for 0.6s shifts layers
##   - Strictly honors `world_rules.set_suspended(...)` (timers freeze when paused/F2)

var root: Node3D
var player: ShoulderPlayer3D
var transit_rule: TransitRule
var mezzanine_key_taken := false
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "transit_rule_testbed",
		"title": "S-05 Liminal Transit Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_revolving", "how": "进入旋转门停脚 2.5s / 5.5s", "source_id": "revolving_door", "condition": "未暂停", "effect": "顶盘铜针跳格切 Layer 0 -> Layer 1 隐廊夹层 -> Layer 2 错层", "dialogue_id": ""},
			{"id": "trg_elevator", "how": "在电梯内回头 >=135° 持续 0.6s", "source_id": "service_lift", "condition": "轿厢内", "effect": "电梯层位递进，切入隐藏夹层", "dialogue_id": ""},
			{"id": "trg_mezz_key", "how": "E 拾取夹层隐藏钥匙", "source_id": "mezzanine_key", "condition": "Layer 1 夹层", "effect": "获得夹层钥匙", "dialogue_id": "dlg_mezz_key"},
			{"id": "trg_return", "how": "E 错层回程门", "source_id": "displaced_return", "condition": "Layer 2 错层", "effect": "安全复位回 Layer 0 大厅（防软锁）", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_layer1", "speaker": "", "text_zh": "顶盘铜针跳至第二格！已切入隐藏夹层，廊间追索已被切断。", "text_en": "Overhead brass dial ticked to Layer 1! Slipped into the hidden mezzanine—pursuit severed."},
			{"id": "dlg_layer2", "speaker": "", "text_zh": "跳满三格！门外已化作无名错层，可从北侧回程门脱身。", "text_en": "Third pip lit—displaced layer reached! Use the north return door to get back safely."},
			{"id": "dlg_mezz_key", "speaker": "", "text_zh": "拿到了隐藏夹层的黄铜钥匙！", "text_en": "Claimed the hidden mezzanine brass key!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("f0ba78"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("S-05 测试关 · 旋转门停脚 2.5s/5.5s 或电梯回头换层 · F3 读数", "S-05 Testbed · Dwell in revolving door (2.5s/5.5s) or glance back in lift · F3 readout"), 5.5)

func _on_world_rules_attached() -> void:
	transit_rule = world_rules.system("S-05") as TransitRule
	if transit_rule == null:
		push_error("transit_rule_testbed: S-05 did not wake")
		return
	transit_rule.layer_ticked.connect(func(_z: LiminalTransitZone3D, _from: int, to_l: int):
		if to_l == 1:
			play_dialogue("dlg_layer1")
		elif to_l >= 2:
			play_dialogue("dlg_layer2")
		runtime.refresh_interactions()
	)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"s05_take_key":
			mezzanine_key_taken = true
			unlocked_flags["mezzanine_key_taken"] = true
			play_dialogue("dlg_mezz_key")
			runtime.refresh_interactions()
		"s05_return_lobby", "s05_reset":
			if transit_rule != null:
				transit_rule.reset_all()
			_exit_reached = false
			if is_instance_valid(player):
				player.global_position = Vector3(5.0, 0.0, 6.2)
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
	if not _exit_reached and is_instance_valid(player) and player.global_position.z < -1.0:
		var l_rev := int(world_rules.fact("transit_layer_revolving_door", 0))
		var l_lift := int(world_rules.fact("transit_layer_service_lift", 0))
		if l_rev >= 1 or l_lift >= 1:
			_exit_reached = true
			runtime.toast(R18n.pick("已进入过渡夹层北室——本关核心验证完成！", "Transit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "S-05 revolving: L%s (%.1fs) | lift: L%s\nin_transit=%s displaced=%s severed=%s debt_s05=%s" % [
		str(f.get("transit_layer_revolving_door", 0)),
		float(f.get("transit_dwell_revolving_door", 0.0)),
		str(f.get("transit_layer_service_lift", 0)),
		str(f.get("in_transitional_space", false)),
		str(f.get("transit_displaced", false)),
		str(f.get("pursuit_severed", false)),
		str(f.get("debt_s05", 0)),
	]
