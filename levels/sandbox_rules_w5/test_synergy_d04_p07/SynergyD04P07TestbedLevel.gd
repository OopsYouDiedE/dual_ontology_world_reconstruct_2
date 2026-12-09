extends AcademyLevelBase
class_name SynergyD04P07TestbedLevel
## D-04 × P-07 synergy testbed (levels/sandbox_rules_w5/test_synergy_d04_p07/test_synergy_d04_p07.tscn):
##   - Refill coins at `coin_jar_01`, scatter coins inside the P-07 SupercooledZone3D (`ice_trap`)
##     to lure `counter_ice` into crouching inside the chamber, then step outside and remotely
##     nucleate (`nucleate_zone:ice_trap`) to flash-freeze the daemon solid (`daemon_frozen_counter_ice = true`),
##     unlocking `FrozenDaemonExitGate`!

var root: Node3D
var player: ShoulderPlayer3D
var d04_rule: CountingDaemonRule
var p07_rule: SupercooledRule
var _readout: Label
var _readout_on := false
var _exit_toasted := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_d04_p07_testbed",
		"title": "Synergy D-04 x P-07 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_lure", "how": "向过冷室内抛撒碎铜币诱使计数进程停摆", "source_id": "d04_supply_coin_jar_01", "condition": "守护进程被吸引步入过冷室", "effect": "daemon_state_counter_ice = COUNTING", "dialogue_id": ""},
			{"id": "trg_freeze", "how": "E 退至门外远程投石成核冰封守护进程", "source_id": "p07_nucleate_ice_trap", "condition": "计数进程正俯身在过冷室内报数", "effect": "daemon_frozen_counter_ice = true，出口解封", "dialogue_id": "dlg_frozen"},
		],
		"dialogues": [
			{"id": "dlg_frozen", "speaker": "", "text_zh": "过冷相变瞬间将俯身数币的守护进程冻成冰雕，走廊封锁彻底解除！", "text_en": "Flash-freeze turned the counting daemon into solid ice—corridor lock released!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("94d8f2"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("D-04 × P-07 联动关 · 撒币诱计数进程进过冷室，再门外投石瞬冻成冰雕！", "D-04 × P-07 Synergy · Lure the counting daemon into the supercooled chamber with coins, then flash-freeze it from outside!"), 5.5)

func _on_world_rules_attached() -> void:
	d04_rule = world_rules.system("D-04") as CountingDaemonRule
	p07_rule = world_rules.system("P-07") as SupercooledRule
	if d04_rule != null:
		d04_rule.daemon_state_changed.connect(func(_did: String, st: String):
			if st == "FROZEN":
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
		if d04_rule != null and d04_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif p07_rule != null and p07_rule.handle_action(action_id):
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
	if not _exit_toasted and is_instance_valid(player) and player.global_position.x >= 12.0:
		_exit_toasted = true
		runtime.toast(R18n.pick("★ 通关成功！计数守护进程已冻成冰雕，安全抵达东侧出口！", "★ CLEARED! Counting daemon frozen solid—reached the east exit!"), 5.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "D-04 state=%s frozen=%s\nP-07 ice_trap_frozen=%s" % [
		str(f.get("daemon_state_counter_ice", "PATROL")),
		str(f.get("daemon_frozen_counter_ice", false)),
		str(f.get("supercooled_frozen_ice_trap", false)),
	]
