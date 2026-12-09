extends AcademyLevelBase
class_name SynergyS07S02TestbedLevel
## S-07 × S-02 synergy testbed (levels/sandbox_rules_w2/test_synergy_s07_s02/test_synergy_s07_s02.tscn):
##   - North wall breaker sits inside an ObservedSector3D (`north_breaker`, variants: ["Sealed", "Cut"]).
##     `Sealed` carries an active BoundaryNode3D (flux=1); `Cut` carries a zero BoundaryNode3D (flux=0).
##   - South wall has a normal BoundaryNode3D (`drain_s`, states=[1, 0]).
##   - Without anchoring `north_breaker` in `Cut` via West SwitchLamp3D (`breaker_anchor_lamp`),
##     turning around to toggle `drain_s` lets `north_breaker` drift back to `Sealed`, keeping the
##     central BulkLock3D sealed!
##   - Anchoring `north_breaker` in `Cut` (`anchored_north_breaker == true`) lets you turn south,
##     cut `drain_s`, and unlock the central BulkLock3D!

var root: Node3D
var player: ShoulderPlayer3D
var bnd_rule: BoundaryRule
var director: ObservationDirector
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_s07_s02_testbed",
		"title": "Synergy S-07 x S-02 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_anchor_north", "how": "E 拉开西侧锚定灯锁定北墙断开态", "source_id": "breaker_anchor_lamp", "condition": "north_breaker 处于 Cut 态", "effect": "anchored_north_breaker = true，背对北墙不再复封", "dialogue_id": ""},
			{"id": "trg_cut_south", "how": "E 旋开南墙地漏旋阀", "source_id": "s07_sanctum_drain_s", "condition": "北墙保持 Cut 态", "effect": "boundary_active_sanctum == 0，中央死封门解锁", "dialogue_id": "dlg_unlocked"},
		],
		"dialogues": [
			{"id": "dlg_unlocked", "speaker": "", "text_zh": "南北边界同时断开，中央死封门彻底解封！", "text_en": "Both north and south boundaries cleared—the central bulk lock opened!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("8be0cf"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("S-07 × S-02 联动关 · 锚定北墙断开态后转身断开南墙地漏", "S-07 × S-02 Synergy · Anchor north breaker in Cut state before turning to cut south drain"), 5.5)

func _on_world_rules_attached() -> void:
	bnd_rule = world_rules.system("S-07") as BoundaryRule
	var qrule := world_rules.system("S-02")
	if qrule != null:
		director = qrule.director
	if bnd_rule != null:
		bnd_rule.room_solved_changed.connect(func(_rk: String, solved: bool):
			if solved:
				play_dialogue("dlg_unlocked")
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
		if bnd_rule != null and bnd_rule.handle_action(action_id):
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
		runtime.toast(R18n.pick("已抵达东侧安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "S-02 north_breaker=%s anchored=%s\nS-07 sanctum active=%s solved=%s" % [
		str(f.get("variant_north_breaker", 0)),
		str(f.get("anchored_north_breaker", false)),
		str(f.get("boundary_active_sanctum", 0)),
		str(f.get("boundary_solved_sanctum", false)),
	]
