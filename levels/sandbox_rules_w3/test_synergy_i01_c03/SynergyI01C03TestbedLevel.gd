extends AcademyLevelBase
class_name SynergyI01C03TestbedLevel
## I-01 × C-03 synergy testbed (levels/sandbox_rules_w3/test_synergy_i01_c03/test_synergy_i01_c03.tscn):
##   - Vault Hall displays a NO_LIVING_ENTRY literal plaque ("严禁在册活人入内").
##   - Walking in as a registered living guest triggers C-03 violation & eviction.
##   - Deliberately signing the deceased archive name on GuestLedger3D (`vault_register`) voids
##     living status (`identity_living = false`), letting the player walk legally through the
##     NO_LIVING_ENTRY hall (`plaque_loophole_ok_vault_hall = true`).
##   - At the far wing, NotaryReissueDesk3D (`vault_notary`) restores `identity_living = true`,
##     unlocking LivingExitGate!

var root: Node3D
var player: ShoulderPlayer3D
var reg_rule: RegistryNameRule
var lit_rule: LiteralPlaqueRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_i01_c03_testbed",
		"title": "Synergy I-01 x C-03 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_deregister", "how": "E 在签客簿故意签下故人全名自我销户", "source_id": "i01_vault_register_full", "condition": "前方大厅严禁在册活人入内", "effect": "identity_living = false，合法穿过 NO_LIVING_ENTRY 铁牌区", "dialogue_id": ""},
			{"id": "trg_reissue_exit", "how": "E 在终点侧公证台盖印复籍", "source_id": "i01_notary_vault_notary", "condition": "已穿过严禁活人大厅", "effect": "identity_living = true，活人出口大门解锁", "dialogue_id": "dlg_cleared"},
		],
		"dialogues": [
			{"id": "dlg_cleared", "speaker": "", "text_zh": "先销户钻空过铁牌，再复籍刷开活人主门——完美利用字面规则！", "text_en": "Deregistered past the literal plaque and reissued at the notary desk—flawless loophole!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("e6c884"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("I-01 × C-03 联动关 · 故意撞名销户穿过“严禁活人入内”大厅，再赴公证台复籍通关", "I-01 × C-03 Synergy · Deliberately deregister to cross NO_LIVING_ENTRY hall, then reissue at the notary desk"), 5.5)

func _on_world_rules_attached() -> void:
	reg_rule = world_rules.system("I-01") as RegistryNameRule
	lit_rule = world_rules.system("C-03") as LiteralPlaqueRule
	if reg_rule != null:
		reg_rule.identity_reissued.connect(func(_did: String):
			if bool(world_rules.fact("plaque_loophole_ok_vault_hall", false)):
				play_dialogue("dlg_cleared")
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
		elif lit_rule != null and lit_rule.handle_action(action_id):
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
	if not _exit_reached and is_instance_valid(player) and bool(world_rules.fact("plaque_loophole_ok_vault_hall", false)) and bool(world_rules.fact("identity_living", false)) and player.global_position.x > 15.0:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "I-01 state=%s living=%s\nC-03 vault_ok=%s violated=%s" % [
		str(f.get("identity_state", "living")),
		str(f.get("identity_living", true)),
		str(f.get("plaque_loophole_ok_vault_hall", false)),
		str(f.get("plaque_violated_vault_hall", false)),
	]
