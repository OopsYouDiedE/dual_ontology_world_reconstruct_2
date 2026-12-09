extends AcademyLevelBase
class_name SynergyI01C01TestbedLevel
## I-01 × C-01 synergy testbed (levels/sandbox_rules_w3/test_synergy_i01_c01/test_synergy_i01_c01.tscn):
##   - Harbor Inn Lobby wakes both I-01 (PHASE_SENSOR = 10) and C-01 (PHASE_WORLD = 50).
##   - Player holds RoomKey3D (`room_101`) while checked into `harbor_inn`.
##   - If player collides on GuestLedger3D (`inn_register`), `identity_living` drops to false:
##     C-01 front desk refuses key deposit and bell ring!
##   - GhostNotaryGate opens (`identity_voided == true`), allowing player to reach NotaryReissueDesk3D
##     (`inn_notary`), restore `identity_living = true`, and then drop key + ring bell to open InnExitGate!

var root: Node3D
var player: ShoulderPlayer3D
var reg_rule: RegistryNameRule
var checkout_rule: CheckoutRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_i01_c01_testbed",
		"title": "Synergy I-01 x C-01 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_reissue", "how": "E 经无籍暗道在公证台补录复籍", "source_id": "i01_notary_inn_notary", "condition": "撞名销户后旅馆前台不认活人身份", "effect": "恢复 identity_living = true，前台恢复受理", "dialogue_id": ""},
			{"id": "trg_checkout", "how": "E 归还房钥并摇响退房铃", "source_id": "c01_bell_harbor_inn", "condition": "已恢复在册活人身份且房钥归盘", "effect": "完成 C-01 退房闭环，大堂出口解锁", "dialogue_id": "dlg_checkout"},
		],
		"dialogues": [
			{"id": "dlg_checkout", "speaker": "", "text_zh": "复籍后前台重新认出你的住客身份，退房铃响起，大门顺利开启！", "text_en": "Living status restored—front desk accepted your checkout and unlocked the exit!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("8fb4ff"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("I-01 × C-01 联动关 · 销户态前台拒认退房，须先赴公证台复籍再还钥摇铃", "I-01 × C-01 Synergy · Deregistered ghosts cannot check out; reissue living status first, then return key & ring bell"), 5.5)

func _on_world_rules_attached() -> void:
	reg_rule = world_rules.system("I-01") as RegistryNameRule
	checkout_rule = world_rules.system("C-01") as CheckoutRule
	if checkout_rule != null:
		checkout_rule.bell_rung.connect(func(_hid: String, ok: bool):
			if ok:
				play_dialogue("dlg_checkout")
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
		if reg_rule != null and reg_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif checkout_rule != null and checkout_rule.handle_action(action_id):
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
	return "I-01 state=%s living=%s\nC-01 pending=%s keys_returned=%s" % [
		str(f.get("identity_state", "living")),
		str(f.get("identity_living", true)),
		str(f.get("checkout_pending", false)),
		str(f.get("keys_returned_harbor_inn", false)),
	]
