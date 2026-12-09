extends AcademyLevelBase
class_name WainscotRuleTestbedLevel
## C-02 single-mechanic testbed (levels/sandbox_rules_w3/test_wainscot_rule/test_wainscot_rule.tscn):
##   - Left: Auspicious Tea Room with WainscotChain3D start plaque + gap bridge panel (`c02_bridge:study_rail`).
##   - Right: Sealed Study (OminousWard3D, purple mist). Entering directly triggers 0.6s backlash & eviction.
##   - Close the gap panel to bridge the wainscot, press E at the auspicious start, and trace continuously
##     around the 90° corner into the Sealed Study to unlock the east WardVaultDoor.

var root: Node3D
var player: ShoulderPlayer3D
var chain_rule: WainscotChainRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "wainscot_rule_testbed",
		"title": "C-02 Wainscot Chain Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_bridge", "how": "E 闭合墙裙断口木门", "source_id": "c02_bridge_study_rail", "condition": "断口开启时墙裙中断", "effect": "chain_bridged_study_rail = true，墙裙全线贯通", "dialogue_id": "dlg_bridged"},
			{"id": "trg_start", "how": "E 从吉位起手扶墙", "source_id": "c02_start_study_rail", "condition": "位于凶煞禁区外的吉位起点", "effect": "chain_active_study_rail = true，可连步跨入紫雾书房", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_bridged", "speaker": "", "text_zh": "木门合拢，断口两侧的黄铜墙裙严丝合缝地接通了。", "text_en": "The panel shut flush, bridging both sides of the wainscot rail."},
			{"id": "dlg_breached", "speaker": "", "text_zh": "紫雾反噬！未扶吉位墙裙擅闯或中途断链，已被遣返至安全吉位。", "text_en": "Purple-mist backlash! Entering unchained or breaking contact evicted you to safety."},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("d4a8ff"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("C-02 扶墙连步测试关 · 闭合断口木门，从吉位起手扶墙跨入紫雾书房", "C-02 Wainscot Testbed · Close the gap panel, start at the auspicious plaque, and trace into the sealed study"), 5.5)

func _on_world_rules_attached() -> void:
	chain_rule = world_rules.system("C-02") as WainscotChainRule
	if chain_rule != null:
		chain_rule.bridge_toggled.connect(func(_cid: String, closed: bool):
			if closed:
				play_dialogue("dlg_bridged")
			runtime.refresh_interactions()
		)
		chain_rule.ward_breached_signal.connect(func(_wid: String):
			play_dialogue("dlg_breached")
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
		if chain_rule != null and chain_rule.handle_action(action_id):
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
	if not _exit_reached and is_instance_valid(player) and bool(world_rules.fact("ward_exempt_sealed_study", false)) and player.global_position.x > 11.2:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "C-02 active=%s bridged=%s\nward_exempt=%s broken=%s" % [
		str(f.get("chain_active_study_rail", false)),
		str(f.get("chain_bridged_study_rail", false)),
		str(f.get("ward_exempt_sealed_study", false)),
		str(f.get("auspicious_chain_broken", false)),
	]
