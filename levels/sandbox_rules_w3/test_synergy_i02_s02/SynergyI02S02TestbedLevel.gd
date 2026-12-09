extends AcademyLevelBase
class_name SynergyI02S02TestbedLevel
## I-02 × S-02 synergy testbed (levels/sandbox_rules_w3/test_synergy_i02_s02/test_synergy_i02_s02.tscn):
##   - An unreachable always-lit SwitchLamp3D (`distant_anchor_lamp`) pins the doorway ObservedSector3D
##     (`exit_wall`, variants ["Blocked", "OpenDoor"]) permanently in Blocked state (`anchored_exit_wall = true`).
##   - Deliberately paraphrasing on TelegraphDesk3D (`relay_desk`) triggers a 12s regional grid overload
##     blackout (`grid_overload_relay_hall = true`), cutting power to `distant_anchor_lamp`!
##   - With S-02 anchoring broken, looking away lets `exit_wall` drift to `OpenDoor`!

var root: Node3D
var player: ShoulderPlayer3D
var tg_rule: TelegraphRule
var director: ObservationDirector
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_i02_s02_testbed",
		"title": "Synergy I-02 x S-02 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_overload", "how": "E 在电报机故意按白话意译发报", "source_id": "i02_para_relay_desk", "condition": "远端常亮灯将门口量子障碍墙死死锚定", "effect": "触发 12 秒电网过载断电熄灯，解除 S-02 量子锚定，转身即可切出逃生门", "dialogue_id": "dlg_blackout"},
		],
		"dialogues": [
			{"id": "dlg_blackout", "speaker": "", "text_zh": "电网过载全区熄灯 12 秒！远端锚定灯已灭，趁现在背对门口切出逃生门！", "text_en": "Grid overload blackout for 12s! The distant anchor lamp went dark—turn away to shift the exit!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("f0c478"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("I-02 × S-02 联动关 · 故意误译电报触发 12 秒断电，掐灭远端锚定灯切出逃生门", "I-02 × S-02 Synergy · Deliberately paraphrase the telegram to black out the distant anchor lamp and shift the exit"), 5.5)

func _on_world_rules_attached() -> void:
	tg_rule = world_rules.system("I-02") as TelegraphRule
	var qrule := world_rules.system("S-02")
	if qrule != null:
		director = qrule.director
	if tg_rule != null:
		tg_rule.grid_overload_triggered.connect(func(_zid: String, _reason: String):
			play_dialogue("dlg_blackout")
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
		if tg_rule != null and tg_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif director != null and director.handle_action(action_id):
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
	return "I-02 overload=%s\nS-02 exit_wall=%s anchored=%s" % [
		str(f.get("grid_overload_relay_hall", false)),
		str(f.get("variant_exit_wall", 0)),
		str(f.get("anchored_exit_wall", false)),
	]
