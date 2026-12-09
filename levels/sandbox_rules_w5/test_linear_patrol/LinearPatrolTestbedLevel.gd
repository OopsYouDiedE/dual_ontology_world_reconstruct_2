extends AcademyLevelBase
class_name LinearPatrolTestbedLevel
## D-02 single-mechanic testbed (levels/sandbox_rules_w5/test_linear_patrol/test_linear_patrol.tscn):
##   - Axis-aligned LinearPatrolDaemon3D (`patrol_01`) charges down the corridor.
##   - Deploying `corner_screen_01` (`toggle_screen:corner_screen_01`) deterministically snags
##     the daemon in `SNAGGED_CORNER` for 10s (unlocking `SnagWindowExitGate`), before high-frequency
##     vibration topples the screen and the daemon recovers.

var root: Node3D
var player: ShoulderPlayer3D
var d02_rule: LinearPatrolRule
var _readout: Label
var _readout_on := false
var _exit_toasted := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "linear_patrol_testbed",
		"title": "D-02 Linear Patrol & Folding Screen Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_screen", "how": "E 展开廊端折叠屏风阻挡直线巡检进程", "source_id": "d02_screen_corner_screen_01", "condition": "直线巡检进程沿走廊逼近", "effect": "100% 触发 SNAGGED_CORNER 卡角停滞 10s，出口解锁", "dialogue_id": "dlg_snagged"},
		],
		"dialogues": [
			{"id": "dlg_snagged", "speaker": "", "text_zh": "折叠屏风精准卡死了巡检进程的拐角直线寻路！屏风受震只能撑十秒，快走！", "text_en": "Folding screen snagged the linear daemon! Vibration will topple it in 10s—move!"},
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
	runtime.toast(R18n.pick("D-02 直线巡检测试关 · 展开廊端折叠屏风卡住直线巡检进程 10s 脱身", "D-02 Linear Patrol Testbed · Deploy the folding screen to snag the linear daemon for 10s"), 5.5)

func _on_world_rules_attached() -> void:
	d02_rule = world_rules.system("D-02") as LinearPatrolRule
	if d02_rule != null:
		d02_rule.daemon_state_changed.connect(func(_did: String, st: String):
			if st == "SNAGGED_CORNER":
				play_dialogue("dlg_snagged")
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

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F3:
		_readout_on = not _readout_on
		if is_instance_valid(_readout):
			_readout.visible = _readout_on
		get_viewport().set_input_as_handled()
		return
	super._input(event)

func _process(_delta: float) -> void:
	if not _exit_toasted and is_instance_valid(player) and player.global_position.x >= 14.0:
		_exit_toasted = true
		runtime.toast(R18n.pick("★ 通关成功！屏风卡死直线巡检进程，成功冲出东侧出口！", "★ CLEARED! Snagged the linear patrol daemon and reached the exit!"), 5.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "D-02 state=%s snag_left=%.1fs\ndeployed=%s collapsed=%s" % [
		str(f.get("linear_daemon_state_patrol_01", "PATROL")),
		float(f.get("linear_snag_left_patrol_01", 0.0)),
		str(f.get("screen_deployed_corner_screen_01", false)),
		str(f.get("screen_collapsed_corner_screen_01", false)),
	]
