extends AcademyLevelBase
class_name CelestialRuleTestbedLevel
## T-03 single-mechanic testbed (levels/sandbox_rules_w4/test_celestial_rule/test_celestial_rule.tscn):
##   - Prying StarLockedChest3D off-alignment triggers star-skew backlash (+30s delay).
##   - Calibrating CelestialArmillary3D (`armillary_align:crypt_sky`) aligns stars for 180s,
##     raising TidalStairsDoor so the player can safely open `star_coffer` and unlock ObservatoryExitGate.
##   - Remaining <= 45s triggers `celestial_warning_crypt_sky`; submerging safely evacuates via shaft.

var root: Node3D
var player: ShoulderPlayer3D
var t03_rule: CelestialTideRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "celestial_rule_testbed",
		"title": "T-03 Celestial Tide & Star Coffer Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_align", "how": "E 校准黄铜浑天仪齐列群星", "source_id": "t03_align_crypt_sky", "condition": "非齐列时地下石阶沉岩封死", "effect": "stars_aligned_crypt_sky = true，开启 180s 地下石阶窗口", "dialogue_id": "dlg_aligned"},
			{"id": "trg_chest", "how": "E 在群星齐列窗内开启星位铁匣", "source_id": "t03_chest_star_coffer", "condition": "stars_aligned_crypt_sky == true", "effect": "star_chest_opened_star_coffer = true，解锁出口", "dialogue_id": "dlg_opened"},
		],
		"dialogues": [
			{"id": "dlg_aligned", "speaker": "", "text_zh": "浑天仪星环合拢，群星齐列！地下石阶缓缓浮现，限时 180 秒。", "text_en": "Armillary rings aligned! The tidal crypt stairs rose for 180 seconds."},
			{"id": "dlg_opened", "speaker": "", "text_zh": "星位铁匣应声弹开，速在沉岩前撤回天文台！", "text_en": "The star coffer clicked open—retreat to the observatory before submergence!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("a6b4ff"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("T-03 天象潮汐测试关 · 校准浑天仪齐列群星，开启星位铁匣并在沉岩前撤离", "T-03 Celestial Tide Testbed · Align the armillary, open the star coffer, and escape before submergence"), 5.5)

func _on_world_rules_attached() -> void:
	t03_rule = world_rules.system("T-03") as CelestialTideRule
	if t03_rule != null:
		t03_rule.alignment_changed.connect(func(_aid: String, al: bool):
			if al:
				play_dialogue("dlg_aligned")
			runtime.refresh_interactions()
		)
		t03_rule.star_chest_opened_signal.connect(func(_cid: String, ok: bool):
			if ok:
				play_dialogue("dlg_opened")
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
		if t03_rule != null and t03_rule.handle_action(action_id):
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
	if not _exit_reached and is_instance_valid(player) and bool(world_rules.fact("star_chest_opened_star_coffer", false)) and player.global_position.x < 5.2:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "T-03 aligned=%s left=%.0fs warn=%s\nsubmerged=%s chest=%s" % [
		str(f.get("stars_aligned_crypt_sky", false)),
		float(f.get("celestial_window_left_crypt_sky", 0.0)),
		str(f.get("celestial_warning_crypt_sky", false)),
		str(f.get("celestial_submerged_crypt_sky", false)),
		str(f.get("star_chest_opened_star_coffer", false)),
	]
