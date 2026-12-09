extends AcademyLevelBase
class_name GauntletVaultI01C03S07Level
## Three-rule concurrent gauntlet: I-01 × C-03 × S-07 (Deregistered Notary Bulk Vault).
##   - I-01: In the South Foyer, deliberately sign a deceased name in GuestLedger3D (`vault_register`)
##           to deregister (`identity_living == false`, `identity_voided == true`).
##   - C-03: Walk legally into the Central Vault Hall guarded by a `NO_LIVING_ENTRY` LiteralPlaque3D
##           (entering while living violates and ejects back to foyer!).
##   - S-07: Inside the hall, cut both copper BoundaryNode3D busbars to unlock the central BulkLock3D
##           safe and claim the Notary Seal Stamp (`g3_take_stamp`).
##   - Restore living identity at the North Vestibule NotaryReissueDesk3D (`notary_reissue:notary_desk`)
##     to open LivingExitGate (`identity_living and boundary_solved_vault_hall`) and escape!

var root: Node3D
var player: ShoulderPlayer3D
var id_rule: WorldRuleSystem
var plaque_rule: WorldRuleSystem
var bnd_rule: BoundaryRule
var seal_stamp_taken := false
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "gauntlet_vault_i01_c03_s07",
		"title": "Gauntlet: I-01 x C-03 x S-07 Deregistered Notary Vault",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_deregister", "how": "E 在签客簿故意签下逝者全名撞名销户", "source_id": "i01_sign_full_vault_register", "condition": "前厅安全区", "effect": "identity_living = false，合法踏入「严禁活人入内」公证大厅", "dialogue_id": "dlg_voided"},
			{"id": "trg_cut_busbars", "how": "E 切断大厅东西两侧黄铜母线边界阀", "source_id": "s07_vault_hall_west_bus", "condition": "处于无籍态合法入厅", "effect": "boundary_solved_vault_hall = true，中央死封保险箱解封", "dialogue_id": "dlg_vault_open"},
			{"id": "trg_take_stamp", "how": "E 取走保险箱内公证印信", "source_id": "vault_seal_stamp", "condition": "保险箱已解封", "effect": "获得公证印信", "dialogue_id": "dlg_stamp"},
			{"id": "trg_reissue", "how": "E 在北前廊公证复籍台恢复活人身份", "source_id": "i01_reissue_notary_desk", "condition": "离开公证铁牌区后", "effect": "identity_living = true，开启北侧活人出口", "dialogue_id": "dlg_reissued"},
			{"id": "trg_reset", "how": "E 复位铃", "source_id": "reset_bell", "condition": "任何时候", "effect": "重置 I-01 / C-03 / S-07 全部状态", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_voided", "speaker": "", "text_zh": "笔墨撞中亡者旧籍——你的活人户籍已注销！现在可合法踏入「严禁活人入内」的公证大厅。", "text_en": "Ink collided with a deceased entry—you are deregistered! You may now legally enter the NO LIVING ENTRY hall."},
			{"id": "dlg_vault_open", "speaker": "", "text_zh": "两侧黄铜母线均已断开，中央死封保险箱弹开了！", "text_en": "Both copper boundary busbars cut—the central bulk vault just unsealed!"},
			{"id": "dlg_stamp", "speaker": "", "text_zh": "取得了公证印信！前往北侧公证复籍台恢复活人身份即可开启出口。", "text_en": "Claimed the Notary Seal Stamp! Head to the north reissue desk to restore living status and open the exit."},
			{"id": "dlg_reissued", "speaker": "", "text_zh": "铜印验身通过，活人户籍已恢复——北侧出口门已放行！", "text_en": "Living identity reissued—the north living-only exit gate is now open!"},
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
	runtime.toast(R18n.pick("三规则试炼 · I-01×C-03×S-07：签客簿撞名销户 → 穿公证大厅断母线取印信 → 北廊复籍脱身", "3-Rule Gauntlet · I-01×C-03×S-07: Collide name -> cross NO LIVING hall & cut busbars -> reissue & exit"), 5.5)

func _on_world_rules_attached() -> void:
	id_rule = world_rules.system("I-01")
	plaque_rule = world_rules.system("C-03")
	bnd_rule = world_rules.system("S-07") as BoundaryRule
	if bnd_rule != null:
		bnd_rule.room_solved_changed.connect(func(_rk: String, solved: bool):
			if solved:
				play_dialogue("dlg_vault_open")
			runtime.refresh_interactions()
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "g3_reset":
		reset_testbed()
		return
	if action_id == "g3_take_stamp":
		take_seal_stamp()
		return
	var handled := bool(ctx.get("handled_by_rules", false))
	if not handled:
		if id_rule != null and id_rule.has_method("handle_action") and id_rule.call("handle_action", action_id):
			handled = true
		elif plaque_rule != null and plaque_rule.has_method("handle_action") and plaque_rule.call("handle_action", action_id):
			handled = true
		elif bnd_rule != null and bnd_rule.handle_action(action_id):
			handled = true
		if handled:
			world_rules.step(0.0)
	if action_id.begins_with("ledger_sign:") and not bool(world_rules.fact("identity_living", true)):
		play_dialogue("dlg_voided")
	elif action_id.begins_with("notary_reissue:") and bool(world_rules.fact("identity_living", false)):
		play_dialogue("dlg_reissued")
	if handled:
		runtime.refresh_interactions()

func take_seal_stamp() -> bool:
	if seal_stamp_taken:
		return true
	seal_stamp_taken = true
	unlocked_flags["seal_stamp_taken"] = true
	var stamp := root.get_node_or_null("Rooms/VaultHall/VaultBulkLock/Unlocked/VaultSealStamp") as Node3D
	if stamp != null:
		stamp.visible = false
		for c in stamp.get_children():
			if c is AcademyInteractable:
				(c as AcademyInteractable).enabled = false
	play_dialogue("dlg_stamp")
	runtime.refresh_interactions()
	return true

func reset_testbed() -> void:
	if id_rule != null and id_rule.has_method("reset_all"):
		id_rule.call("reset_all")
	if plaque_rule != null and plaque_rule.has_method("reset_all"):
		plaque_rule.call("reset_all")
	if bnd_rule != null:
		bnd_rule.reset_all()
	seal_stamp_taken = false
	_exit_reached = false
	unlocked_flags.erase("seal_stamp_taken")
	var stamp := root.get_node_or_null("Rooms/VaultHall/VaultBulkLock/Unlocked/VaultSealStamp") as Node3D
	if stamp != null:
		stamp.visible = true
		for c in stamp.get_children():
			if c is AcademyInteractable:
				(c as AcademyInteractable).enabled = true
	if is_instance_valid(player):
		player.global_position = Vector3(5.0, 0.0, 10.6)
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
	if not _exit_reached and is_instance_valid(player) and player.global_position.z < -4.4:
		_exit_reached = true
		runtime.toast(R18n.pick("已携印信复籍并抵达北侧安全出口——三规则试炼通关！", "Exit chamber reached—3-rule gauntlet cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "I-01 living=%s | C-03 plaque_ok=%s viol=%s\nS-07 vault_solved=%s stamp=%s" % [
		str(f.get("identity_living", true)),
		str(f.get("plaque_loophole_ok_vault_plaque", false)),
		str(f.get("plaque_violated_vault_plaque", false)),
		str(f.get("boundary_solved_vault_hall", false)),
		str(seal_stamp_taken),
	]
