extends AcademyLevelBase
class_name DryPlateRuleTestbedLevel
## M-02 single-mechanic testbed (levels/sandbox_rules_w4/test_dry_plate_rule/test_dry_plate_rule.tscn):
##   - Capture `arch_door_src` onto blank dry plate -> double-expose onto `dead_end_wall` for 15s.
##   - Standing inside the aperture when 15s expires triggers `plate_truncated_dead_end_wall` and
##     safely knocks back to SafeKnockbackMarker; recoat at `darkroom_tray` to try again cleanly!

var root: Node3D
var player: ShoulderPlayer3D
var m02_rule: DryPlateExposureRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "dry_plate_rule_testbed",
		"title": "M-02 Dry Plate Exposure Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_capture", "how": "E 拍摄拱门母版存入随身银盐干版", "source_id": "m02_src_arch_door_src", "condition": "随身持有空白干版", "effect": "dry_plate_loaded = true，dry_plate_kind = door", "dialogue_id": ""},
			{"id": "trg_expose", "how": "E 在银盐感光靶墙二次曝光叠拍造门", "source_id": "m02_wall_dead_end_wall", "condition": "干版已摄入 door 母版", "effect": "15 秒倒计时门洞敞开，超时门合截断并安全弹射", "dialogue_id": "dlg_exposed"},
		],
		"dialogues": [
			{"id": "dlg_exposed", "speaker": "", "text_zh": "银盐微光在薄壁上显影出临时拱门！15 秒内务必穿过！", "text_en": "Silver-halide light developed a doorway on the wall—cross within 15 seconds!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("e8d8b8"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("M-02 银盐干版测试关 · 拍摄母版门并在感光靶墙二次曝光造门（15 秒衰减）", "M-02 Dry Plate Testbed · Capture the door archetype and double-expose onto the target wall (15s decay)"), 5.5)

func _on_world_rules_attached() -> void:
	m02_rule = world_rules.system("M-02") as DryPlateExposureRule
	if m02_rule != null:
		m02_rule.wall_exposed.connect(func(_wid: String, _dur: float):
			play_dialogue("dlg_exposed")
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
		if m02_rule != null and m02_rule.handle_action(action_id):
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
	if not _exit_reached and is_instance_valid(player) and player.global_position.x > 10.3:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "M-02 loaded=%s kind=%s\nwall_open=%s decay=%.1fs trunc=%s" % [
		str(f.get("dry_plate_loaded", false)),
		str(f.get("dry_plate_kind", "")),
		str(f.get("plate_wall_open_dead_end_wall", false)),
		float(f.get("plate_decay_left_dead_end_wall", 0.0)),
		str(f.get("plate_truncated_dead_end_wall", false)),
	]
