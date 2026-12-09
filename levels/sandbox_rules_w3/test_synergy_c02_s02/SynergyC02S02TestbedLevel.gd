extends AcademyLevelBase
class_name SynergyC02S02TestbedLevel
## C-02 × S-02 synergy testbed (levels/sandbox_rules_w3/test_synergy_c02_s02/test_synergy_c02_s02.tscn):
##   - Mid-section of the WainscotChain3D (`sanctum_rail`) is bridged by an S-02 ObservedSector3D
##     (`gap_wall`, variants ["Broken", "Intact"]) via `bridge_expression = "variant_gap_wall == 1"`.
##   - Let `gap_wall` drift to `Intact`, anchor it with the Tea Room `SwitchLamp3D` (`gap_anchor_lamp`),
##     then start at the auspicious plaque and trace continuously into `OminousWard3D` (`purple_sanctum`)
##     to open `SanctumExitGate`.

var root: Node3D
var player: ShoulderPlayer3D
var chain_rule: WainscotChainRule
var director: ObservationDirector
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_c02_s02_testbed",
		"title": "Synergy C-02 x S-02 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_anchor_wall", "how": "E 拉开茶室锚定灯锁定完好墙裙形态", "source_id": "gap_anchor_lamp", "condition": "gap_wall 处于 Intact 态", "effect": "anchored_gap_wall = true 且 chain_bridged_sanctum_rail = true", "dialogue_id": ""},
			{"id": "trg_trace_in", "how": "E 吉位起手扶墙连步跨入紫雾圣殿", "source_id": "c02_start_sanctum_rail", "condition": "量子墙裙已锚定补全", "effect": "ward_exempt_purple_sanctum = true，圣殿出口解锁", "dialogue_id": "dlg_exempt"},
		],
		"dialogues": [
			{"id": "dlg_exempt", "speaker": "", "text_zh": "量子墙裙已被锚定贯通，吉位连步成功豁免紫雾禁区！", "text_en": "Quantum wainscot anchored intact—auspicious trace exempted the purple ward!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("c49cff"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("C-02 × S-02 联动关 · 锚定完好量子墙裙后，从吉位起手连步跨入紫雾禁区", "C-02 × S-02 Synergy · Anchor the intact quantum wainscot, then trace from the auspicious start into the purple ward"), 5.5)

func _on_world_rules_attached() -> void:
	chain_rule = world_rules.system("C-02") as WainscotChainRule
	var qrule := world_rules.system("S-02")
	if qrule != null:
		director = qrule.director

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
		elif director != null and director.handle_action(action_id):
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
	if not _exit_reached and is_instance_valid(player) and player.global_position.x > 13.3:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "S-02 gap_wall=%s anchored=%s\nC-02 bridged=%s active=%s exempt=%s" % [
		str(f.get("variant_gap_wall", 0)),
		str(f.get("anchored_gap_wall", false)),
		str(f.get("chain_bridged_sanctum_rail", false)),
		str(f.get("chain_active_sanctum_rail", false)),
		str(f.get("ward_exempt_purple_sanctum", false)),
	]
