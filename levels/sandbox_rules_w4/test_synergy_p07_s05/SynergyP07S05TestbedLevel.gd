extends AcademyLevelBase
class_name SynergyP07S05TestbedLevel
## P-07 × S-05 synergy testbed (levels/sandbox_rules_w4/test_synergy_p07_s05/test_synergy_p07_s05.tscn):
##   - Once `frozen_hall` flash-freezes (`supercooled_frozen_frozen_hall = true`), the main exit
##     `FrozenHallExit` seals shut with solid ice!
##   - The player enters the adjacent S-05 LiminalTransitZone3D (`ice_revolver`) and dwells 2.8s
##     to shift into unfrozen liminal layer 1 (`transit_layer_ice_revolver == 1`), opening
##     `LiminalEscapeGate` to escape cleanly!

var root: Node3D
var player: ShoulderPlayer3D
var p07_rule: SupercooledRule
var s05_rule: TransitRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_p07_s05_testbed",
		"title": "Synergy P-07 x S-05 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_freeze", "how": "E 触发过冷大厅瞬冻", "source_id": "p07_nucleate_frozen_hall", "condition": "主出口随瞬冻被冰墙封死", "effect": "supercooled_frozen_frozen_hall = true，主门封锁", "dialogue_id": ""},
			{"id": "trg_transit", "how": "步入旋转门滞留 2.8 秒切入夹层 1", "source_id": "ice_revolver", "condition": "位于旋转门过渡区内", "effect": "transit_layer_ice_revolver == 1，未冰封夹层出口敞开", "dialogue_id": "dlg_escaped"},
		],
		"dialogues": [
			{"id": "dlg_escaped", "speaker": "", "text_zh": "顶盘铜针跳至第 1 格！你成功切入未冰封夹层，绕开冰封死门脱身！", "text_en": "Brass needle ticked to layer 1! You shifted into the unfrozen liminal wing to escape!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("94d8f2"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("P-07 × S-05 联动关 · 大厅瞬冻冰封后，利用旋转门停脚 2.8s 切入未冰封夹层 1 脱身", "P-07 × S-05 Synergy · After flash-freeze seals the hall, dwell 2.8s in the revolving door to escape via layer 1"), 5.5)

func _on_world_rules_attached() -> void:
	p07_rule = world_rules.system("P-07") as SupercooledRule
	s05_rule = world_rules.system("S-05") as TransitRule
	if s05_rule != null:
		s05_rule.layer_ticked.connect(func(_zone: LiminalTransitZone3D, _old_layer: int, layer: int):
			if layer == 1:
				play_dialogue("dlg_escaped")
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
		if p07_rule != null and p07_rule.handle_action(action_id):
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
	if not _exit_reached and is_instance_valid(player) and player.global_position.z > 8.3:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "P-07 frozen=%s\nS-05 layer=%s dwell=%.1fs" % [
		str(f.get("supercooled_frozen_frozen_hall", false)),
		str(f.get("transit_layer_ice_revolver", 0)),
		float(f.get("transit_dwell_ice_revolver", 0.0)),
	]
