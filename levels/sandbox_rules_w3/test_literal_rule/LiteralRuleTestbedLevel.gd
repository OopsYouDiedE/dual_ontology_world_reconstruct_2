extends AcademyLevelBase
class_name LiteralRuleTestbedLevel
## C-03 single-mechanic testbed (levels/sandbox_rules_w3/test_literal_rule/test_literal_rule.tscn):
##   - Grand Hall displays NO_FEET_ON_FLOOR literal plaque ("午夜后严禁双足踏入大厅").
##   - Walking in on foot triggers a 0.35s grace violation alarm and evicts to EjectMarker.
##   - Mounting LuggageCart3D (`cart_toggle:hall_cart_01`) sets `on_luggage_cart` & `feet_off_floor`,
##     letting the player glide across Grand Hall without violation and unlocking HallExitGate.

var root: Node3D
var player: ShoulderPlayer3D
var lit_rule: LiteralPlaqueRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "literal_rule_testbed",
		"title": "C-03 Literal Plaque & Cart Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_cart", "how": "E 登乘/离开黄铜行李手推车", "source_id": "c03_cart_hall_cart_01", "condition": "位于手推车旁", "effect": "on_luggage_cart = true 且 feet_off_floor = true，可合法滑行穿越大厅", "dialogue_id": "dlg_passed"},
		],
		"dialogues": [
			{"id": "dlg_passed", "speaker": "", "text_zh": "双足未沾大厅地板，公证铁牌判定合规，东侧出口已解锁！", "text_en": "Two feet off the hall floor—literal plaque satisfied and east exit unlocked!"},
			{"id": "dlg_violated", "speaker": "", "text_zh": "违约警报！双足踏入铁牌禁区，已记双倍违约并遣返入口。", "text_en": "Violation alarm! Stepping on foot triggered double breach penalty and eviction."},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("e6c884"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("C-03 公证铁牌测试关 · 登乘黄铜行李手推车滑行穿过“严禁双足踏入”大厅", "C-03 Literal Plaque Testbed · Mount the brass luggage cart to glide across the NO_FEET_ON_FLOOR hall"), 5.5)

func _on_world_rules_attached() -> void:
	lit_rule = world_rules.system("C-03") as LiteralPlaqueRule
	if lit_rule != null:
		lit_rule.plaque_loophole_passed.connect(func(_pid: String):
			play_dialogue("dlg_passed")
			runtime.refresh_interactions()
		)
		lit_rule.plaque_violated_signal.connect(func(_pid: String):
			play_dialogue("dlg_violated")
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
		if lit_rule != null and lit_rule.handle_action(action_id):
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
	return "C-03 on_cart=%s feet_off=%s\nloophole_ok=%s violated=%s debt=%s" % [
		str(f.get("on_luggage_cart", false)),
		str(f.get("feet_off_floor", false)),
		str(f.get("plaque_loophole_ok_grand_hall", false)),
		str(f.get("plaque_violated_grand_hall", false)),
		str(f.get("debt_c03", 0)),
	]
