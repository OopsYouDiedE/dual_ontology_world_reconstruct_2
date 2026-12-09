extends AcademyLevelBase
class_name RegistryRuleTestbedLevel
## I-01 single-mechanic testbed (levels/sandbox_rules_w3/test_registry_rule/test_registry_rule.tscn):
##   - Lobby GuestLedger3D offers 3 ink-signing options: full name (collides with deceased archive),
##     missing-stroke taboo (safe), homophone substitution (safe).
##   - Colliding voids living status (`identity_living = false`, `identity_voided = true`):
##     LivingMainGate locks, but GhostPassageGate opens to the Notary Annex.
##   - Reissuing at NotaryReissueDesk3D restores `identity_living = true`, opening LivingMainGate.

var root: Node3D
var player: ShoulderPlayer3D
var reg_rule: RegistryNameRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "registry_rule_testbed",
		"title": "I-01 Registry Name Taboo Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_sign", "how": "E 在签客簿三选一蘸墨落款", "source_id": "i01_lobby_register_full", "condition": "对照左页旧档故人名", "effect": "避讳落款保活人身份，撞名则销户开启无籍暗道", "dialogue_id": "dlg_voided"},
			{"id": "trg_notary", "how": "E 在公证复籍台盖印补录", "source_id": "i01_notary_notary_desk_01", "condition": "经无籍暗道抵达公证侧室", "effect": "identity_living = true，活人主门重新放行", "dialogue_id": "dlg_reissued"},
		],
		"dialogues": [
			{"id": "dlg_voided", "speaker": "", "text_zh": "红印透纸！你与旧档故人重名遭销户，活人门禁已拒认，但西侧无籍暗道敞开了。", "text_en": "Crimson seal! Name collision deregistered you—living gates ignore you, yet the west ghost passage opened."},
			{"id": "dlg_reissued", "speaker": "", "text_zh": "公证处鲜红活印落定，你已恢复在册活人身份！", "text_en": "Notary seal stamped—your living registry status is restored!"},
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
	runtime.toast(R18n.pick("I-01 签簿避讳测试关 · 缺笔/同音安全通行，撞名销户可走西侧无籍暗道赴公证台复籍", "I-01 Registry Testbed · Missing-stroke/homophone stays living; colliding opens west ghost passage to Notary Desk"), 5.5)

func _on_world_rules_attached() -> void:
	reg_rule = world_rules.system("I-01") as RegistryNameRule
	if reg_rule != null:
		reg_rule.ledger_signed_signal.connect(func(_lid: String, _mode: String, collided: bool):
			if collided:
				play_dialogue("dlg_voided")
			runtime.refresh_interactions()
		)
		reg_rule.identity_reissued.connect(func(_did: String):
			play_dialogue("dlg_reissued")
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
	return "I-01 state=%s living=%s voided=%s\nledger_signed=%s risk=%s" % [
		str(f.get("identity_state", "living")),
		str(f.get("identity_living", true)),
		str(f.get("identity_voided", false)),
		str(f.get("ledger_signed_lobby_register", false)),
		str(f.get("name_collision_risk", false)),
	]
