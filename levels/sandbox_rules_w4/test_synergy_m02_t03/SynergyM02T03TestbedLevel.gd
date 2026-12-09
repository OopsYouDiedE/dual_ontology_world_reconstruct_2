extends AcademyLevelBase
class_name SynergyM02T03TestbedLevel
## M-02 × T-03 synergy testbed (levels/sandbox_rules_w4/test_synergy_m02_t03/test_synergy_m02_t03.tscn):
##   - Capture the observatory door archetype onto your dry plate, calibrate CelestialArmillary3D
##     (`crypt_sky`) to open the tidal crypt stairs, rush to the crypt dead-end target wall
##     (`crypt_dead_wall`), and double-expose a 15s escape doorway before submergence!

var root: Node3D
var player: ShoulderPlayer3D
var m02_rule: DryPlateExposureRule
var t03_rule: CelestialTideRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_m02_t03_testbed",
		"title": "Synergy M-02 x T-03 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_align", "how": "E 校准浑天仪齐列并拍下母版门", "source_id": "t03_align_crypt_sky", "condition": "群星齐列开启地下石阶", "effect": "stars_aligned_crypt_sky = true，可冲入地下通道", "dialogue_id": ""},
			{"id": "trg_shortcut", "how": "E 在沉岩前于地下死墙二次曝光叠拍造门", "source_id": "m02_wall_crypt_dead_wall", "condition": "随身干版已摄入 door 母版", "effect": "地下死墙显影 15 秒捷径门洞脱身通关", "dialogue_id": "dlg_shortcut"},
		],
		"dialogues": [
			{"id": "dlg_shortcut", "speaker": "", "text_zh": "地下死墙在沉岩前被二次曝光劈开临时拱门，15 秒内冲出地窟！", "text_en": "Double exposure opened a 15s shortcut through the crypt dead-end before submergence!"},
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
	runtime.toast(R18n.pick("M-02 × T-03 联动关 · 拍下母版门、齐列群星冲入地窟，在死墙二次曝光造门脱身", "M-02 × T-03 Synergy · Capture door plate, align stars, and double-expose the crypt dead-end wall"), 5.5)

func _on_world_rules_attached() -> void:
	m02_rule = world_rules.system("M-02") as DryPlateExposureRule
	t03_rule = world_rules.system("T-03") as CelestialTideRule
	if m02_rule != null:
		m02_rule.wall_exposed.connect(func(_wid: String, _dur: float):
			play_dialogue("dlg_shortcut")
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
		elif t03_rule != null and t03_rule.handle_action(action_id):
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
	if not _exit_reached and is_instance_valid(player) and player.global_position.x > 13.3:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "T-03 aligned=%s left=%.0fs\nM-02 loaded=%s crypt_door=%s" % [
		str(f.get("stars_aligned_crypt_sky", false)),
		float(f.get("celestial_window_left_crypt_sky", 0.0)),
		str(f.get("dry_plate_loaded", false)),
		str(f.get("plate_wall_open_crypt_dead_wall", false)),
	]
