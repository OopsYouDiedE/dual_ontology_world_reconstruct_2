extends AcademyLevelBase
class_name SynergyT01S06TestbedLevel
## T-01 × S-06 synergy testbed (levels/sandbox_rules/test_synergy_t01_s06/test_synergy_t01_s06.tscn):
##   1. Offset pocket watch (+1 beat) at PocketWatchSyncPoint3D in Hall to trigger T-01 double-tick.
##   2. Push MainIronGate (TemporalGate3D) -> warps into Mis-Warped Wing (`temporal_gate_warped_main_iron_gate = true`).
##   3. Inside the Mis-Warped Wing, orbit the central stone pillar 1 lap across BranchCutPlane3D (`axis_id="wing"`)
##      -> `phase_wing == 1 and temporal_gate_warped_main_iron_gate` activates FactSwitch3D, revealing the
##      Return PortalPort3D to the Escape Landing!

var root: Node3D
var player: ShoulderPlayer3D
var pendulum_rule: PendulumRule
var spin_rule: WorldRuleSystem
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_t01_s06_testbed",
		"title": "Synergy T-01 x S-06 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_offset_warp", "how": "E 拨偏怀表并推共振铁门", "source_id": "t01_gate_main_iron_gate", "condition": "双跳共振窗内", "effect": "切入错位废翼并写入 temporal_gate_warped_main_iron_gate = true", "dialogue_id": "dlg_warped"},
			{"id": "trg_wing_orbit", "how": "在废翼绕中庭石柱 1 圈", "source_id": "wing_spin_cut", "condition": "temporal_gate_warped_main_iron_gate == true", "effect": "phase_wing == 1 触发 FactSwitch3D 显露回程生门", "dialogue_id": "dlg_portal_revealed"},
		],
		"dialogues": [
			{"id": "dlg_warped", "speaker": "", "text_zh": "成功卡双跳切入错位废翼！绕中央石柱转一圈唤醒回程生门。", "text_en": "Warped into the mis-warped wing! Orbit the central pillar once to reveal the return portal."},
			{"id": "dlg_portal_revealed", "speaker": "", "text_zh": "石柱相位翻转，北墙回程生门浮现了！", "text_en": "Pillar phase turned—the return portal on the north wall just appeared!"},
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
	runtime.toast(R18n.pick("T-01 × S-06 联动关 · 拨偏怀表切入废翼 → 绕柱 1 圈显露回程生门", "T-01 × S-06 Synergy · Offset watch to warp into wing -> orbit pillar to reveal return portal"), 5.5)

func _on_world_rules_attached() -> void:
	pendulum_rule = world_rules.system("T-01") as PendulumRule
	spin_rule = world_rules.system("S-06")
	if pendulum_rule != null:
		pendulum_rule.gate_pushed.connect(func(_gid: String, warped: bool):
			if warped:
				if spin_rule != null:
					spin_rule.lose_track()
				play_dialogue("dlg_warped")
			runtime.refresh_interactions()
		)
	if spin_rule != null:
		spin_rule.crossed.connect(func(_c: Node, _d: int):
			play_dialogue("dlg_portal_revealed")
			runtime.refresh_interactions()
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if not ctx.get("handled_by_rules", false) and pendulum_rule != null and pendulum_rule.handle_action(action_id):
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
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "T-01 double_tick=%s warped=%s\nS-06 phase_wing=%s winding_wing=%s" % [
		str(f.get("pendulum_double_tick_hall", false)),
		str(f.get("temporal_gate_warped_main_iron_gate", false)),
		str(f.get("phase_wing", 0)),
		str(f.get("winding_wing", 0)),
	]
