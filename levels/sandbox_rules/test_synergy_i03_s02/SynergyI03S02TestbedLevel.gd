extends AcademyLevelBase
class_name SynergyI03S02TestbedLevel
## I-03 × S-02 synergy testbed (levels/sandbox_rules/test_synergy_i03_s02/test_synergy_i03_s02.tscn):
##   - North wall has ObservedSector3D (`north_exit`, Wall <-> Door).
##   - Left switch (`real_anchor_lamp`) drives QuantumAnchor3D targeting `north_exit`;
##     Right switch (`decoy_lamp`) is a decoy.
##   - AnnotatedMapBoard3D (`circuit_map`) physical crease always reveals LEFT = TRUE ANCHOR.
##   - Replaying WaxCylinderPlayer3D (`tech_tape`) > 3 times pollutes the two MisleadingSign3D
##     switch plaques behind the player's back, swapping TRUE / DECOY labels!
##   - Player must trust the physical map crease or cleanse the stylus to flip the true anchor
##     switch and lock `north_exit` as Door.

var root: Node3D
var player: ShoulderPlayer3D
var media_rule: UnreliableMediaRule
var director: ObservationDirector
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_i03_s02_testbed",
		"title": "Synergy I-03 x S-02 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_circuit_map", "how": "E 提灯透视电路旧图折痕", "source_id": "i03_map_circuit_map", "condition": "任何时候", "effect": "显现物理折痕：左侧电闸才是真锚点（永不被蜡筒污染）", "dialogue_id": "dlg_map_truth"},
			{"id": "trg_tech_wax", "how": "E 重播技师蜡筒", "source_id": "i03_play_tech_tape", "condition": "超 3 遍污染", "effect": "背对时左右电闸铭牌静默互换真/假标签", "dialogue_id": ""},
			{"id": "trg_real_anchor", "how": "E 拉开左侧真锚点电闸", "source_id": "real_anchor_lamp", "condition": "北门为 Door 形态时", "effect": "anchored_north_exit = true，锁定北墙逃生门", "dialogue_id": "dlg_anchored"},
		],
		"dialogues": [
			{"id": "dlg_map_truth", "speaker": "", "text_zh": "物理折痕清晰指向左侧电闸——那是真正连向北门的电路锚点。", "text_en": "The physical crease points unmistakably to the LEFT switch—the true anchor circuit for the north exit."},
			{"id": "dlg_anchored", "speaker": "", "text_zh": "左侧真锚点通电，北侧量子逃生门已稳稳锁死！", "text_en": "True left anchor engaged—the north quantum exit is locked open!"},
			{"id": "dlg_anchored_wall", "speaker": "", "text_zh": "左侧真锚点在北门仍是实墙时合闸了——请先关闭电闸、移开视线等它切换为门后再重新锚定！", "text_en": "True left anchor engaged while exit is a solid wall—switch it off, look away to flip it to a door, then re-anchor!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("f09c86"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("I-03 × S-02 联动关 · 借折痕或净化蜡筒识别真锚点，锁定北门", "I-03 × S-02 Synergy · Trust physical crease or cleanse wax to spot the real anchor switch"), 5.5)

func _on_world_rules_attached() -> void:
	media_rule = world_rules.system("I-03") as UnreliableMediaRule
	var qrule := world_rules.system("S-02")
	if qrule != null:
		director = qrule.director
	if media_rule != null:
		media_rule.map_inspected.connect(func(_mid: String, _r: bool):
			play_dialogue("dlg_map_truth")
			runtime.refresh_interactions()
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "obs_lamp:real_anchor_lamp" and director != null:
		if not ctx.get("handled_by_rules", false):
			director.handle_action(action_id)
		world_rules.step(0.0)
		if bool(world_rules.fact("anchored_north_exit", false)):
			var sec := director.sector("north_exit") as ObservedSector3D
			if sec != null and sec.variant_name() == "Door":
				play_dialogue("dlg_anchored")
			else:
				play_dialogue("dlg_anchored_wall")
		runtime.refresh_interactions()
		return
	if not ctx.get("handled_by_rules", false):
		if media_rule != null and media_rule.handle_action(action_id):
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
	if not _exit_reached and is_instance_valid(player) and player.global_position.z < -0.5:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达北侧安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "I-03 map=%s wax_polluted=%s\nS-02 anchored_north_exit=%s" % [
		str(f.get("map_truth_revealed_circuit_map", false)),
		str(f.get("wax_polluted_tech_tape", false)),
		str(f.get("anchored_north_exit", false)),
	]
