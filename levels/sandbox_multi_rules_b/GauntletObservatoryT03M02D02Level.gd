extends AcademyLevelBase
class_name GauntletObservatoryT03M02D02Level
## Pack B Gauntlet 2 — T-03 × M-02 × D-02 (星象暗房巡检廊):
##   1. Align the brass celestial armillary (`armillary_align:star_hall`) to raise the subterranean
##      stone stairs (`stars_aligned_star_hall == true`) into the basement patrol corridor.
##   2. When the straight-line patrol daemon (`inspector_01`) charges down the corridor, deploy the
##      folding screen (`toggle_screen:corridor_screen`) to snag it at the corner for 10s.
##   3. During the 10s snag window, capture the master door onto your dry plate
##      (`capture_plate:master_door`) and rush to the basement dead-end target wall to double-expose
##      (`expose_plate:crypt_escape_wall`) a 15s escape doorway and clear the gauntlet (`packb_t03_exit`).

signal gauntlet_cleared()

var root: Node3D
var player: ShoulderPlayer3D
var t03_rule: CelestialTideRule
var m02_rule: DryPlateExposureRule
var d02_rule: LinearPatrolRule

var cleared := false
var _readout: Label
var _readout_on := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "gauntlet_observatory_t03_m02_d02",
		"title": "Gauntlet: T-03 x M-02 x D-02 Observatory Darkroom Patrol",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_align", "how": "E 校准黄铜浑天仪齐列", "source_id": "t03_align_star_hall", "condition": "群星齐列开启 180s 退潮窗口", "effect": "地下石阶浮现，打通巡检廊入口", "dialogue_id": "dlg_aligned"},
			{"id": "trg_snag", "how": "E 在廊端展开折叠屏风卡角", "source_id": "d02_screen_corridor_screen", "condition": "直线巡检进程逼近", "effect": "巡检进程 100% 拐角卡死 10s", "dialogue_id": "dlg_snagged"},
			{"id": "trg_expose", "how": "拍母版门并在地下室尽头二次曝光造门脱身", "source_id": "m02_wall_crypt_escape_wall", "condition": "干版已摄入 door 母版", "effect": "显影 15s 逃生门洞并通关", "dialogue_id": "dlg_cleared"},
		],
		"dialogues": [
			{"id": "dlg_aligned", "speaker": "", "text_zh": "黄铜浑天仪群星齐列！地下石阶浮现，巡检廊通道已开启。", "text_en": "Celestial armillary aligned! The subterranean stone stairs have risen."},
			{"id": "dlg_snagged", "speaker": "", "text_zh": "折叠屏风成功卡死直线巡检进程 10 秒！抓紧窗口拍门并冲入地下室尽头曝光！", "text_en": "Linear patrol snagged for 10s! Capture the master door and double-expose the basement wall!"},
			{"id": "dlg_cleared", "speaker": "", "text_zh": "趁 10 秒卡角窗口完成银盐二次曝光造门脱身——三规则试炼【星象暗房巡检廊】通关！", "text_en": "Escaped through the 15s double-exposed doorway—Observatory Darkroom Gauntlet cleared!"},
		],
	}

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	var plaque_font := UiStyle.make_font()
	for n in root.find_children("*", "Label3D", true, false):
		(n as Label3D).font = plaque_font
	_readout = Label.new()
	_readout.name = "RuleReadout"
	_readout.position = Vector2(18, 72)
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("9ec5ff"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick(
		"三规则试炼 2 · T-03×M-02×D-02 星象暗房巡检廊：校准浑天仪→屏风卡角10s→拍门二次曝光脱身",
		"Tri-Rule Gauntlet 2 · T-03×M-02×D-02: Align armillary → snag patrol with screen → capture & double-expose escape!"), 6.0)

func _on_world_rules_attached() -> void:
	t03_rule = world_rules.system("T-03") as CelestialTideRule
	m02_rule = world_rules.system("M-02") as DryPlateExposureRule
	d02_rule = world_rules.system("D-02") as LinearPatrolRule
	if t03_rule != null:
		t03_rule.alignment_changed.connect(func(_aid: String, aligned: bool):
			if aligned:
				play_dialogue("dlg_aligned")
				runtime.toast(R18n.pick("群星齐列！地下石阶已浮现，注意走廊直线巡检进程！", "Stars aligned! Basement stairs risen—watch for the linear patrol daemon!"), 4.0)
			runtime.refresh_interactions()
		)
	if d02_rule != null:
		d02_rule.daemon_state_changed.connect(func(_did: String, st: String):
			if st != "SNAGGED_CORNER":
				return
			play_dialogue("dlg_snagged")
			runtime.toast(R18n.pick("巡检进程已卡角停滞 10s！速拍母版门并赴尽头靶墙二次曝光！", "Patrol daemon snagged for 10s! Capture master door & double-expose now!"), 4.5)
			runtime.refresh_interactions()
		)
	if m02_rule != null:
		m02_rule.wall_exposed.connect(func(_wid: String, _dur: float):
			runtime.toast(R18n.pick("银盐二次曝光成功！15s 门洞已显影，立刻穿过脱身！", "Double exposure complete! 15s doorway open—slip through to clear!"), 4.5)
			runtime.refresh_interactions()
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "packb_t03_exit":
		_handle_exit()
		return
	if not ctx.get("handled_by_rules", false):
		if t03_rule != null and t03_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif d02_rule != null and d02_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif m02_rule != null and m02_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()

func _handle_exit() -> void:
	if not bool(world_rules.fact("stars_aligned_star_hall", false)):
		runtime.toast(R18n.pick("地下石阶尚未浮现！请先校准黄铜浑天仪。", "Align the brass armillary first to raise the basement stairs!"), 3.5)
		return
	if not bool(world_rules.fact("plate_wall_open_crypt_escape_wall", false)):
		runtime.toast(R18n.pick("尽头靶墙尚未二次曝光造门！请拍下母版门后对靶墙曝光。", "Double-expose the basement target wall with a door plate first!"), 3.5)
		return
	cleared = true
	play_dialogue("dlg_cleared")
	runtime.toast(R18n.pick("★ 通关成功！T-03 × M-02 × D-02 星象暗房巡检廊试炼完成！", "★ CLEARED! T-03 × M-02 × D-02 Observatory Darkroom Gauntlet Complete!"), 6.0)
	gauntlet_cleared.emit()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F3:
		_readout_on = not _readout_on
		if is_instance_valid(_readout):
			_readout.visible = _readout_on
		get_viewport().set_input_as_handled()
		return
	super._input(event)

func _process(_delta: float) -> void:
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "T-03 aligned=%s left=%.0fs\nD-02 state=%s snag=%.1fs\nM-02 loaded=%s wall_open=%s decay=%.1fs | cleared=%s" % [
		str(f.get("stars_aligned_star_hall", false)),
		float(f.get("celestial_window_left_star_hall", 0.0)),
		str(f.get("linear_daemon_state_inspector_01", "PATROL")),
		float(f.get("linear_snag_left_inspector_01", 0.0)),
		str(f.get("dry_plate_loaded", false)),
		str(f.get("plate_wall_open_crypt_escape_wall", false)),
		float(f.get("plate_decay_left_crypt_escape_wall", 0.0)),
		str(cleared),
	]
