extends AcademyLevelBase
class_name SynergyS05S06TestbedLevel
## S-05 × S-06 synergy testbed (levels/sandbox_rules_w2/test_synergy_s05_s06/test_synergy_s05_s06.tscn):
##   1. Orbit the central stone pillar 1 lap across BranchCutPlane3D (`axis_id="atrium"`) -> `phase_atrium == 1`.
##   2. Step into the North Revolving Door (`transit_id="north_revolving"`) and dwell 2.5s -> `transit_layer_north_revolving == 1`.
##   3. FactSwitch3D (`phase_atrium == 1 and transit_layer_north_revolving == 1`) unlocks the Secret Vault Door!

var root: Node3D
var player: ShoulderPlayer3D
var spin_rule: WorldRuleSystem
var transit_rule: TransitRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_s05_s06_testbed",
		"title": "Synergy S-05 x S-06 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_spin_leaf1", "how": "绕中庭石柱 1 圈切到叶 1", "source_id": "atrium_cut", "condition": "任何时候", "effect": "phase_atrium == 1", "dialogue_id": ""},
			{"id": "trg_revolving_layer1", "how": "在北侧旋转门内停脚 2.5s", "source_id": "north_revolving", "condition": "phase_atrium == 1", "effect": "同时满足叶 1 与夹层 1，开启终局密室门", "dialogue_id": "dlg_vault_open"},
			{"id": "trg_reset", "how": "E 复位铃", "source_id": "reset_bell", "condition": "超时误入 Layer 2 或任意时刻", "effect": "重置 S-05 与 S-06 全部状态（防软锁）", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_vault_open", "speaker": "", "text_zh": "叶 1 与旋转门夹层重叠——终局密室门打开了！", "text_en": "Leaf 1 aligned with Mezzanine Layer 1—the secret vault door opened!"},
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
	runtime.toast(R18n.pick("S-05 × S-06 联动关 · 先绕柱切叶 1，再在旋转门停脚 2.5s 开终局密室", "S-05 × S-06 Synergy · Orbit pillar to Leaf 1, then dwell 2.5s in revolving door"), 5.5)

func _on_world_rules_attached() -> void:
	spin_rule = world_rules.system("S-06")
	transit_rule = world_rules.system("S-05") as TransitRule

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id == "syn_reset":
		reset_testbed()

func reset_testbed() -> void:
	if transit_rule != null:
		transit_rule.reset_all()
	if spin_rule != null:
		var c = spin_rule.cut("atrium")
		if c != null:
			c.reset()
		spin_rule.lose_track()
	_exit_reached = false
	if is_instance_valid(player):
		player.global_position = Vector3(2.8, 0.0, 8.0)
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
		runtime.toast(R18n.pick("已抵达北侧终局密室——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "S-06 phase_atrium=%s · S-05 layer=%s (%.1fs)" % [
		str(f.get("phase_atrium", 0)),
		str(f.get("transit_layer_north_revolving", 0)),
		float(f.get("transit_dwell_north_revolving", 0.0)),
	]
