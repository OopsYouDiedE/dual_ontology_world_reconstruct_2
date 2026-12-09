extends AcademyLevelBase
class_name SupercooledRuleTestbedLevel
## P-07 single-mechanic testbed (levels/sandbox_rules_w4/test_supercooled_rule/test_supercooled_rule.tscn):
##   - Solution A: Hold breath (`breath_hold_toggle`) and tiptoe (`<= 1.45 m/s`) through `ice_cellar`
##     without bumping `silver_needle` -> zero flash freeze!
##   - Solution B: Step back to the vestibule nucleation spot (`nucleate_zone:ice_cellar`) and toss
##     a pebble to flash-freeze `ice_cellar`, solidifying ToxicPoolBridge into SolidIceBridge!

var root: Node3D
var player: ShoulderPlayer3D
var p07_rule: SupercooledRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "supercooled_rule_testbed",
		"title": "P-07 Supercooled Metastable Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_nucleate", "how": "E 在门外投石点远程投石成核", "source_id": "p07_nucleate_ice_cellar", "condition": "位于过冷室门外安全区", "effect": "触发全屋瞬冻，将毒池凝结为可通行的冰桥", "dialogue_id": "dlg_frozen"},
		],
		"dialogues": [
			{"id": "dlg_frozen", "speaker": "", "text_zh": "轰咔！成核相变波半秒内席卷全屋，毒水池已凝结成坚实冰桥！", "text_en": "Crack! Flash-freeze swept the room in half a second, solidifying the toxic pool into an ice bridge!"},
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
	runtime.toast(R18n.pick("P-07 过冷瞬冻测试关 · 屏息踮脚静步潜入，或退至门外远程投石冻出冰桥", "P-07 Supercooled Testbed · Hold breath and tiptoe silently, or toss a pebble from outside to freeze an ice bridge"), 5.5)

func _on_world_rules_attached() -> void:
	p07_rule = world_rules.system("P-07") as SupercooledRule
	if p07_rule != null:
		p07_rule.zone_flash_frozen.connect(func(_zid: String, _reason: String):
			play_dialogue("dlg_frozen")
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
	if not _exit_reached and is_instance_valid(player) and player.global_position.x > 12.3:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "P-07 breath=%s still=%s\ndisturbance=%.2f frozen=%s" % [
		str(f.get("breath_holding", false)),
		str(f.get("supercooled_still", false)),
		float(f.get("supercooled_disturbance_ice_cellar", 0.0)),
		str(f.get("supercooled_frozen_ice_cellar", false)),
	]
