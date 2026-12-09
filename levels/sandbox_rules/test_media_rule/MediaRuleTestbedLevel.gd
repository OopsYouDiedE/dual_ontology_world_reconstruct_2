extends AcademyLevelBase
class_name MediaRuleTestbedLevel
## I-03 single-mechanic testbed (levels/sandbox_rules/test_media_rule/test_media_rule.tscn):
##   - Backlight AnnotatedMapBoard3D (`inspect_map:wing_map`) to reveal physical crease & pencil truth
##   - Play WaxCylinderPlayer3D (`play_wax:tape_01`) 1..3 times for progressive clues;
##     4th replay triggers `wax_polluted_tape_01 = true` and silently flips MisleadingSign3D behind player's back
##   - Clean stylus (`clean_wax:tape_01`) resets pollution & restores sign when unseen

var root: Node3D
var player: ShoulderPlayer3D
var media_rule: UnreliableMediaRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "media_rule_testbed",
		"title": "I-03 Unreliable Media Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_inspect_map", "how": "E 提灯透视旧图折痕", "source_id": "i03_map_wing_map", "condition": "任何时候", "effect": "map_truth_revealed_wing_map = true，显现西侧真出口铅笔批注", "dialogue_id": "dlg_map_revealed"},
			{"id": "trg_play_wax", "how": "E 倒转重播蜡筒", "source_id": "i03_play_tape_01", "condition": "1–3 遍安全，第 4 遍污染", "effect": "超 3 遍后 wax_polluted_tape_01 = true，背对时走廊路标静默反转", "dialogue_id": ""},
			{"id": "trg_clean_wax", "how": "E 湿绒布净化唱针", "source_id": "i03_clean_tape_01", "condition": "污染态或任意时候", "effect": "清零重播计数与污染，防软锁", "dialogue_id": "dlg_wax_cleaned"},
		],
		"dialogues": [
			{"id": "dlg_map_revealed", "speaker": "", "text_zh": "灯影透出纸面深折痕与铅笔批注：西侧档案门才是真活路，东门印刷墨线是过时陷阱。", "text_en": "Backlight reveals the physical crease and pencil notes: West Archive is the true exit, East is an outdated trap."},
			{"id": "dlg_wax_cleaned", "speaker": "", "text_zh": "用湿绒布拭净了唱针，蜡筒污染已清零。", "text_en": "Stylus cleaned with damp cloth—wax contamination cleared."},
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
	runtime.toast(R18n.pick("I-03 测试关 · E 透视旧图 / 重播蜡筒 / 净化唱针 · F3 读数", "I-03 Testbed · E backlight map / play wax / clean stylus · F3 readout"), 5.5)

func _on_world_rules_attached() -> void:
	media_rule = world_rules.system("I-03") as UnreliableMediaRule
	if media_rule == null:
		push_error("media_rule_testbed: I-03 did not wake")
		return
	media_rule.map_inspected.connect(func(_mid: String, _rev: bool):
		play_dialogue("dlg_map_revealed")
		runtime.refresh_interactions()
	)
	media_rule.wax_played.connect(func(_cid: String, count: int, polluted: bool, line: String):
		var prefix := "[污染 #%d] " % count if polluted else "[第 %d 遍] " % count
		runtime.toast(prefix + line, 4.5)
		runtime.refresh_interactions()
	)
	media_rule.wax_cleansed.connect(func(_cid: String):
		play_dialogue("dlg_wax_cleaned")
		runtime.refresh_interactions()
	)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "i03_reset":
		if media_rule != null:
			media_rule.reset_all()
		world_rules.step(0.0)
		runtime.refresh_interactions()
		return
	if not ctx.get("handled_by_rules", false) and media_rule != null and media_rule.handle_action(action_id):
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
	if not _exit_reached and is_instance_valid(player) and player.global_position.x < -0.5:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达西侧真档案室出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "I-03 map_truth=%s · wax_replays=%s · polluted=%s (lvl %s)" % [
		str(f.get("map_truth_revealed_wing_map", false)),
		str(f.get("wax_replays_tape_01", 0)),
		str(f.get("wax_polluted_tape_01", false)),
		str(f.get("media_pollution_level", 0)),
	]
