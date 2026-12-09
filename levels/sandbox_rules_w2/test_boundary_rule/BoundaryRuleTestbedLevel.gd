extends AcademyLevelBase
class_name BoundaryRuleTestbedLevel
## S-07 single-mechanic testbed (levels/sandbox_rules_w2/test_boundary_rule/test_boundary_rule.tscn):
##   - West Hall (`circuit_hall`, ALL_ZERO): knock on central sealed coffer -> pulses 3 brass busbars
##     to skirting breaker, window track pull, and floor drain valve -> cut all 3 -> coffer unlocks!
##   - East Hall (`flux_hall`, FLUX_SUM target = 0): two +1/+0/-1 boundary valves starting at +1, +1
##     (sum = +2) -> flip one to -1 so (+1) + (-1) = 0 -> East bulk door unlocks!

var root: Node3D
var player: ShoulderPlayer3D
var bnd_rule: BoundaryRule
var _readout: Label
var _readout_on := false
var _all_cleared := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "boundary_rule_testbed",
		"title": "S-07 Bulk-Boundary Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_knock", "how": "E 检视死封铁箱", "source_id": "s07_bulk_circuit_hall", "condition": "未解封", "effect": "辐射导引光波沿黄铜母线流向四壁边界节点", "dialogue_id": "dlg_knock"},
			{"id": "trg_cut_all", "how": "E 断开踢脚线铜闸 / 窗框拉环 / 地漏旋阀", "source_id": "s07_circuit_hall_skirting_w", "condition": "ALL_ZERO 模式", "effect": "全部归零后中央死封铁箱自动解锁", "dialogue_id": ""},
			{"id": "trg_flux", "how": "E 调节东厅通量旋阀至总和为 0", "source_id": "s07_flux_hall_valve_a", "condition": "FLUX_SUM target=0", "effect": "净通量归零后东厅死封门自动解封", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_knock", "speaker": "", "text_zh": "铁箱刀枪不入……底座的三条暗亮黄铜母线连向四周墙脚，去改写边界试试。", "text_en": "The coffer won't budge... Three glowing brass busbars run from its base to the walls."},
			{"id": "dlg_solved", "speaker": "", "text_zh": "边界环路已破，中央死封锁栓自动弹开了！", "text_en": "Boundary circuit rewritten—the central bulk lock retracted on its own!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("8be0cf"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("S-07 测试关 · E 检视铁箱辐射导引线 / 切换四壁边界节点 · F3 读数", "S-07 Testbed · E inspect coffer / toggle boundary nodes · F3 readout"), 5.5)

func _on_world_rules_attached() -> void:
	bnd_rule = world_rules.system("S-07") as BoundaryRule
	if bnd_rule == null:
		push_error("boundary_rule_testbed: S-07 did not wake")
		return
	bnd_rule.bulk_knocked.connect(func(_rk: String, solved: bool):
		if not solved:
			play_dialogue("dlg_knock")
	)
	bnd_rule.room_solved_changed.connect(func(_rk: String, solved: bool):
		if solved:
			play_dialogue("dlg_solved")
		runtime.refresh_interactions()
	)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "s07_reset":
		if bnd_rule != null:
			bnd_rule.reset_all()
		_all_cleared = false
		world_rules.step(0.0)
		runtime.refresh_interactions()
		return
	if not ctx.get("handled_by_rules", false) and bnd_rule != null and bnd_rule.handle_action(action_id):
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
	if not _all_cleared and bool(world_rules.fact("boundary_solved_circuit_hall", false)) and bool(world_rules.fact("boundary_solved_flux_hall", false)):
		_all_cleared = true
		runtime.toast(R18n.pick("两座大厅边界均已解封——本关通关！", "Both boundary halls unlocked—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "S-07 circuit_hall: active=%s solved=%s | flux_hall: flux=%s solved=%s" % [
		str(f.get("boundary_active_circuit_hall", 0)),
		str(f.get("boundary_solved_circuit_hall", false)),
		str(f.get("boundary_flux_flux_hall", 0)),
		str(f.get("boundary_solved_flux_hall", false)),
	]
