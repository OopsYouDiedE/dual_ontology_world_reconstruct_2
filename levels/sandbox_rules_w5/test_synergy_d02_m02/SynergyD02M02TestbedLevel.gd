extends AcademyLevelBase
class_name SynergyD02M02TestbedLevel
## D-02 × M-02 synergy testbed (levels/sandbox_rules_w5/test_synergy_d02_m02/test_synergy_d02_m02.tscn):
##   - Deploy `corridor_screen` to snag the charging LinearPatrolDaemon3D (`patrol_01`) for 10s.
##   - During the 10s snag window, capture the door archetype (`arch_door_src`) onto your dry plate
##     and double-expose `escape_target_wall` to open a 15s escape doorway and slip away!

var root: Node3D
var player: ShoulderPlayer3D
var d02_rule: LinearPatrolRule
var m02_rule: DryPlateExposureRule
var _readout: Label
var _readout_on := false
var _exit_toasted := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_d02_m02_testbed",
		"title": "Synergy D-02 x M-02 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_snag", "how": "E 展开走廊折叠屏风卡死直线巡检进程", "source_id": "d02_screen_corridor_screen", "condition": "巡检进程沿廊逼近", "effect": "赢得 10s 停滞窗口进行摄影造门", "dialogue_id": ""},
			{"id": "trg_expose", "how": "E 拍下母版门并在尽头感光靶墙二次曝光造门脱身", "source_id": "m02_wall_escape_target_wall", "condition": "干版已摄入 door 母版", "effect": "尽头死墙显影 15s 逃生门通关", "dialogue_id": "dlg_escaped"},
		],
		"dialogues": [
			{"id": "dlg_escaped", "speaker": "", "text_zh": "趁屏风卡死巡检进程的十秒空隙，二次曝光造出逃生门成功甩脱！", "text_en": "While the screen snagged the patrol daemon, double exposure opened a 15s escape doorway!"},
		],
	}

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	if is_instance_valid(player):
		player.rotation.y = 0.0
		player.spawn_at(player.global_position, -PI * 0.5)
	_readout = Label.new()
	_readout.name = "RuleReadout"
	_readout.position = Vector2(18, 72)
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("f0a478"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("D-02 × M-02 联动关 · 展开屏风卡住直线巡检进程，趁机拍门并在尽头靶墙二次曝光逃生", "D-02 × M-02 Synergy · Snag the linear daemon with the screen, capture the door plate, and double-expose an escape!"), 5.5)

func _on_world_rules_attached() -> void:
	d02_rule = world_rules.system("D-02") as LinearPatrolRule
	m02_rule = world_rules.system("M-02") as DryPlateExposureRule
	if m02_rule != null:
		m02_rule.wall_exposed.connect(func(_wid: String, _dur: float):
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
		if d02_rule != null and d02_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif m02_rule != null and m02_rule.handle_action(action_id):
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
	if not _exit_toasted and is_instance_valid(player) and player.global_position.x <= 0.0:
		_exit_toasted = true
		runtime.toast(R18n.pick("★ 通关成功！趁屏风卡角完成银盐二次曝光脱身！", "★ CLEARED! Escaped through the double-exposed doorway!"), 5.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "D-02 state=%s snag=%.1fs\nM-02 loaded=%s wall_open=%s" % [
		str(f.get("linear_daemon_state_patrol_01", "PATROL")),
		float(f.get("linear_snag_left_patrol_01", 0.0)),
		str(f.get("dry_plate_loaded", false)),
		str(f.get("plate_wall_open_escape_target_wall", false)),
	]
