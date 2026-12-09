extends AcademyLevelBase
class_name CountingDaemonTestbedLevel
## D-04 single-mechanic testbed (levels/sandbox_rules_w5/test_counting_daemon/test_counting_daemon.tscn):
##   - Refill coins at `coin_jar_01`, trigger chase from `counter_01`, and scatter coins onto
##     `FloorPressurePlate` (`throw_scatter`) so the daemon crouches on the plate for 12s, setting
##     `daemon_on_plate_counter_01 = true` and unlocking `PlateExitGate`!

var root: Node3D
var player: ShoulderPlayer3D
var d04_rule: CountingDaemonRule
var _readout: Label
var _readout_on := false
var _exit_toasted := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "counting_daemon_testbed",
		"title": "D-04 Counting Daemon Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_supply", "how": "E 拾取碎铜币/罂粟籽补给", "source_id": "d04_supply_coin_jar_01", "condition": "遇计数守护进程前储备抛撒物", "effect": "scatter_charges = 3", "dialogue_id": ""},
			{"id": "trg_stall", "how": "在重压机关板上按 Q 一键抛撒碎铜币", "source_id": "counter_01", "condition": "守护进程在吸引半径内", "effect": "守护进程俯身报数停摆 12s 并压住机关板开启出口", "dialogue_id": "dlg_stalled"},
		],
		"dialogues": [
			{"id": "dlg_stalled", "speaker": "", "text_zh": "碎铜币滚落一地！计数进程立刻停摆俯身报数，顺势压下了重压机关板！", "text_en": "Coins scattered! The counting daemon crouched to count and held down the pressure plate!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("ff9e9a"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("D-04 计数守护进程测试关 · 拾取碎铜币并在压板上按 Q 抛撒，诱使其俯身计数压开出口", "D-04 Counting Daemon Testbed · Refill coins and press Q on the pressure plate to lure & stall the daemon"), 5.5)

func _on_world_rules_attached() -> void:
	d04_rule = world_rules.system("D-04") as CountingDaemonRule
	if d04_rule != null:
		d04_rule.daemon_state_changed.connect(func(_did: String, st: String):
			if st == "COUNTING":
				play_dialogue("dlg_stalled")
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
		if d04_rule != null and d04_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).physical_keycode
		if kc == KEY_F3:
			_readout_on = not _readout_on
			if is_instance_valid(_readout):
				_readout.visible = _readout_on
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_Q and d04_rule != null:
			d04_rule.handle_action("throw_scatter")
			world_rules.step(0.0)
			get_viewport().set_input_as_handled()
			return
	super._input(event)

func _process(_delta: float) -> void:
	if not _exit_toasted and is_instance_valid(player) and player.global_position.x >= 14.0:
		_exit_toasted = true
		runtime.toast(R18n.pick("★ 通关成功！计数守护进程已压住压力板，成功穿过东侧出口！", "★ CLEARED! Counting daemon held the plate—exited cleanly!"), 5.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "D-04 state=%s stall=%.1fs\ncharges=%s on_plate=%s" % [
		str(f.get("daemon_state_counter_01", "PATROL")),
		float(f.get("daemon_stall_left_counter_01", 0.0)),
		str(f.get("scatter_charges", 0)),
		str(f.get("daemon_on_plate_counter_01", false)),
	]
