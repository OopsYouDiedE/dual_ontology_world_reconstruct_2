extends AcademyLevelBase
class_name SynergyT03T01TestbedLevel
## T-03 × T-01 synergy testbed (levels/sandbox_rules_w4/test_synergy_t03_t01/test_synergy_t03_t01.tscn):
##   - Align CelestialArmillary3D (`crypt_sky`) to raise the crypt stairs and unlock `star_coffer`.
##   - After grabbing the coffer treasure, escape through the T-01 TemporalGate3D (`crypt_iron_gate`)
##     during a safe non-double-tick pendulum window to reach SafeEscapeTarget instead of ScrapWingTarget!

var root: Node3D
var player: ShoulderPlayer3D
var t03_rule: CelestialTideRule
var t01_rule: PendulumRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_t03_t01_testbed",
		"title": "Synergy T-03 x T-01 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_align", "how": "E 校准浑天仪并开启星位铁匣", "source_id": "t03_align_crypt_sky", "condition": "群星齐列窗内安全开匣", "effect": "star_chest_opened_star_coffer = true", "dialogue_id": ""},
			{"id": "trg_gate", "how": "E 在傅科摆非双跳安全窗推开共振铁门撤离", "source_id": "t01_gate_crypt_iron_gate", "condition": "已取星位铁匣且非双跳窗", "effect": "安全抵达地窟出口，避免被传送至错位废翼", "dialogue_id": "dlg_escaped"},
		],
		"dialogues": [
			{"id": "dlg_escaped", "speaker": "", "text_zh": "趁群星齐列夺得铁匣，并卡准傅科摆安全窗口穿门撤离！", "text_en": "Claimed the star coffer during alignment and cleared the resonance gate safely!"},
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
	runtime.toast(R18n.pick("T-03 × T-01 联动关 · 齐列群星取星位铁匣，再卡准傅科摆非双跳窗口穿门撤离", "T-03 × T-01 Synergy · Align stars for the coffer, then pass the pendulum gate during a safe window"), 5.5)

func _on_world_rules_attached() -> void:
	t03_rule = world_rules.system("T-03") as CelestialTideRule
	t01_rule = world_rules.system("T-01") as PendulumRule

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
		elif t01_rule != null and t01_rule.handle_action(action_id):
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
	if not _exit_reached and is_instance_valid(player) and player.global_position.x > 14.2 and player.global_position.z < 4.0:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "T-03 aligned=%s chest=%s\nT-01 double_tick=%s synced=%s" % [
		str(f.get("stars_aligned_crypt_sky", false)),
		str(f.get("star_chest_opened_star_coffer", false)),
		str(f.get("pendulum_double_tick", false)),
		str(f.get("watch_synced", false)),
	]
