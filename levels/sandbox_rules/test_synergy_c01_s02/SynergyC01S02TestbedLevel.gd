extends AcademyLevelBase
class_name SynergyC01S02TestbedLevel
## C-01 × S-02 synergy testbed (levels/sandbox_rules/test_synergy_c01_s02/test_synergy_c01_s02.tscn):
## "Quantum Checkout in a Burning Lobby"
##   - North exit is an ObservedSector3D (Wall <-> Door) whose Door variant carries an
##     AffiliatedDoor3D (hotel_id="inn", STANDARD_AFFILIATED).
##   - West wall has a SwitchLamp3D driving a QuantumAnchor3D (LIGHT_CIRCUIT) targeting north_exit.
##   - South wall (facing AWAY from North!) has CheckoutDesk3D + CheckoutBell3D.
##   - Without anchoring the North quantum exit first, running back to the South desk to drop
##     the key & ring the bell lets north_exit drift back into a solid wall behind your back!

var root: Node3D
var player: ShoulderPlayer3D
var checkout_rule: CheckoutRule
var director: ObservationDirector
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_c01_s02_testbed",
		"title": "Synergy C-01 x S-02 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_anchor_lamp", "how": "E 拉开西侧锚定灯闸", "source_id": "exit_anchor_lamp", "condition": "北侧量子逃生门为 Door 形态时", "effect": "anchored_north_exit = true，背对北墙冲向南侧前台时逃生门不再异变", "dialogue_id": "dlg_anchored"},
			{"id": "trg_south_checkout", "how": "E 南侧前台丢钥 + 摇铃", "source_id": "chk_bell_inn", "condition": "房钥已入盘", "effect": "C-01 事务闭环 CLOSED，北侧联营门保持绿灯畅通", "dialogue_id": "dlg_closed"},
			{"id": "trg_reset", "how": "E 复位铃", "source_id": "reset_bell", "condition": "任何时候", "effect": "重置 S-02 与 C-01 全部状态", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_anchored", "speaker": "", "text_zh": "电路灯亮了，北侧逃生门已锚定！现在可以放心转身去南侧前台办退房。", "text_en": "Circuit lamp on—the north exit is anchored! Safe to turn back and check out at the south desk."},
			{"id": "dlg_closed", "speaker": "", "text_zh": "叮铃！退房闭环，北侧量子联营门正敞开着！", "text_en": "Ding! Checkout closed—the anchored north exit is open!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("f5d799"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("C-01 × S-02 失火大堂 · 先锚定北门，再回南侧前台还钥摇铃", "C-01 × S-02 Burning Lobby · Anchor north exit before turning back to check out"), 5.5)

func _on_world_rules_attached() -> void:
	checkout_rule = world_rules.system("C-01") as CheckoutRule
	var qrule := world_rules.system("S-02")
	if qrule != null:
		director = qrule.director
	if checkout_rule != null:
		checkout_rule.bell_rung.connect(func(_h: String, ok: bool):
			if ok:
				play_dialogue("dlg_closed")
			runtime.refresh_interactions()
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "syn_reset":
		reset_testbed()
		return
	if action_id == "obs_lamp:exit_anchor_lamp" and director != null:
		if not ctx.get("handled_by_rules", false):
			director.handle_action(action_id)
		world_rules.step(0.0)
		if bool(world_rules.fact("anchored_north_exit", false)):
			play_dialogue("dlg_anchored")
		runtime.refresh_interactions()
		return
	if not ctx.get("handled_by_rules", false):
		if checkout_rule != null and checkout_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif director != null and director.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()

func reset_testbed() -> void:
	world_rules.forget_saved()
	if director != null:
		director.restore(director.authored)
		director.rebase_start()
	if checkout_rule != null:
		checkout_rule.reset_all()
	_exit_reached = false
	if is_instance_valid(player):
		player.global_position = Vector3(5.0, 0.0, 4.5)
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
	if not _exit_reached and is_instance_valid(player):
		var p := player.global_position
		if p.z < -0.5 or p.x > 14.0:
			_exit_reached = true
			runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout) and checkout_rule != null:
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	var sec := director.sector("north_exit") if director != null else null
	var vname: String = str(sec.variant_name()) if sec != null else "-"
	return "S-02 north_exit=%s · anchored=%s\nC-01 inn=%s · locked=%s · keys_returned=%s" % [
		vname,
		str(f.get("anchored_north_exit", false)),
		checkout_rule.hotel_state_name("inn") if checkout_rule != null else "-",
		str(f.get("affiliated_locked_inn", false)),
		str(f.get("keys_returned_inn", false)),
	]
