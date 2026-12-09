extends AcademyLevelBase
class_name GauntletArchiveU02S06P03Level
## Three-rule concurrent gauntlet: U-02 × S-06 × P-03 (Half-Spin Archive Vault).
##   - Leaf 0 (Kitchen): Acquire oilcloth + cleaver, wrap cleaver (R) for U-02 immunity.
##   - S-06: Orbit central pillar across BranchCutPlane3D -> Leaf 1 (Study, 15s grace window).
##   - Unwrap cleaver -> cut north rope seal -> swap 3-unit Archive Core out of P-03 slot using
##     2 + 1 = 3 spare weights -> re-wrap cleaver before 15s expires -> escape north!

var root: Node3D
var player: ShoulderPlayer3D
var spin_rule: WorldRuleSystem
var contam_rule: ContaminationRule
var vol_rule: VolumeConservationRule
var north_seal_cut := false
var archive_core_retrieved := false
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "gauntlet_archive_u02_s06_p03",
		"title": "Gauntlet: U-02 x S-06 x P-03 Half-Spin Archive",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_wrap_cleaver", "how": "叶 0 厨房拿油布与厨刀并按 R 裹紧", "source_id": "cont_wrap_oilcloth", "condition": "phase_hall == 0", "effect": "携带包裹利刃绕柱切入叶 1 书房零排异", "dialogue_id": "dlg_wrapped"},
			{"id": "trg_cut_seal", "how": "叶 1 书房拆包割断北门麻绳封条", "source_id": "north_rope_seal", "condition": "裸手持有厨刀", "effect": "解除北门封条，启动 15 秒排异倒计时", "dialogue_id": "dlg_seal_cut"},
			{"id": "trg_volume_swap", "how": "取走大号典藏核心并以 2+1=3 补位", "source_id": "p03_slot_archive_slot", "condition": "req=3", "effect": "保持槽位平衡防内爆锁门，随后重新封包脱身", "dialogue_id": ""},
			{"id": "trg_reset", "how": "E 复位铃", "source_id": "reset_bell", "condition": "任何时候", "effect": "重置 U-02 / S-06 / P-03 全部状态", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_wrapped", "speaker": "", "text_zh": "厨刀已用油布裹好。绕中庭石柱一圈切入叶 1 书房吧。", "text_en": "Cleaver wrapped in oilcloth. Orbit the central pillar to shift into Leaf 1 (Study)."},
			{"id": "dlg_wrapped_leaf1", "speaker": "", "text_zh": "厨刀已重新封回油布——确认槽位平衡后立刻从北门撤离！", "text_en": "Cleaver re-sealed in oilcloth—head through the north exit once the slot is balanced!"},
			{"id": "dlg_seal_cut", "speaker": "", "text_zh": "北门封条已割断！快完成 2+1=3 等体积补位并重新封包！", "text_en": "North seal cut! Finish the 2+1=3 volume swap and re-wrap before 15s expires!"},
			{"id": "dlg_collapsed", "speaker": "", "text_zh": "典藏槽位空腔内爆！北门已锁死，快补齐 3 单位体积解除封锁！", "text_en": "Archive slot imploded! Refill 3 volume units to unlock the north exit!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("c4a8ff"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("三规则试炼 · U-02×S-06×P-03：裹刀绕柱 → 割封条 + 2+1=3 换核 → 封包撤离", "3-Rule Gauntlet · U-02×S-06×P-03: Wrap & orbit -> cut seal + 2+1=3 swap -> re-wrap & exit"), 5.5)

func _on_world_rules_attached() -> void:
	spin_rule = world_rules.system("S-06")
	contam_rule = world_rules.system("U-02") as ContaminationRule
	vol_rule = world_rules.system("P-03") as VolumeConservationRule
	if contam_rule != null:
		contam_rule.prop_wrap_toggled.connect(func(_pid: String, w: bool):
			if w:
				play_dialogue("dlg_wrapped_leaf1" if int(world_rules.fact("phase_hall", 0)) == 1 else "dlg_wrapped")
			runtime.refresh_interactions()
		)
	if vol_rule != null:
		vol_rule.slot_state_changed.connect(func(_sid: String, _prev: String, nxt: String):
			if nxt == "collapsed":
				play_dialogue("dlg_collapsed")
			runtime.refresh_interactions()
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "g2_cut_seal":
		try_cut_seal()
		return
	if action_id == "g2_reset":
		reset_testbed()
		return
	if action_id == "vol_pick:archive_core":
		archive_core_retrieved = true
	if not ctx.get("handled_by_rules", false):
		var handled := false
		if contam_rule != null and contam_rule.handle_action(action_id):
			handled = true
		elif vol_rule != null and vol_rule.handle_action(action_id):
			handled = true
		if handled:
			world_rules.step(0.0)
			_sync_slot_visuals()
			_sync_exit_barrier()
			runtime.refresh_interactions()
	else:
		_sync_slot_visuals()
		_sync_exit_barrier()

func try_cut_seal() -> bool:
	if north_seal_cut:
		return true
	if contam_rule == null or not contam_rule.carrying_capability("cut_seal"):
		runtime.toast(R18n.pick("需要裸手持有厨房利刃才能割断封条！", "Need the unwrapped kitchen cleaver to cut the seal!"), 3.0)
		return false
	north_seal_cut = true
	unlocked_flags["north_seal_cut"] = true
	_sync_exit_barrier()
	play_dialogue("dlg_seal_cut")
	runtime.refresh_interactions()
	return true

func is_exit_unsealed() -> bool:
	return north_seal_cut and archive_core_retrieved and bool(world_rules.fact("volume_balanced_archive_slot", false))

func _sync_exit_barrier() -> void:
	var leaf1 := root.get_node_or_null("Rooms/Hall/HallLeafSwitch/Leaf1_Study") as Node3D
	if leaf1 == null:
		return
	var seal_post := leaf1.get_node_or_null("NorthRopeSeal") as Node3D
	if seal_post != null:
		seal_post.visible = not north_seal_cut
		for c in seal_post.get_children():
			if c is AcademyInteractable:
				(c as AcademyInteractable).enabled = not north_seal_cut
	var unsealed := is_exit_unsealed()
	var barrier := leaf1.get_node_or_null("StudyNorthExit/Open/SealBarrier") as Node3D
	if barrier != null:
		barrier.visible = not unsealed
		for col in barrier.find_children("*", "CollisionShape3D", true, false):
			(col as CollisionShape3D).disabled = unsealed

func _sync_slot_visuals() -> void:
	for n in get_tree().get_nodes_in_group("volume_slot"):
		if n.has_method("sync_visuals"):
			n.call("sync_visuals")

func reset_testbed() -> void:
	if contam_rule != null:
		contam_rule.reset_all()
	if vol_rule != null:
		vol_rule.reset_all()
	if spin_rule != null:
		var c = spin_rule.cut("hall")
		if c != null:
			c.reset()
		spin_rule.lose_track()
	north_seal_cut = false
	archive_core_retrieved = false
	_exit_reached = false
	unlocked_flags.erase("north_seal_cut")
	_sync_exit_barrier()
	if is_instance_valid(player):
		player.global_position = Vector3(2.8, 0.0, 7.6)
	world_rules.step(0.0)
	_sync_slot_visuals()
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
		elif kc == KEY_R and contam_rule != null:
			if contam_rule.handle_action("cont_wrap"):
				world_rules.step(0.0)
				runtime.refresh_interactions()
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_G:
			if vol_rule != null and vol_rule.handle_action("vol_drop"):
				world_rules.step(0.0)
				_sync_slot_visuals()
				runtime.refresh_interactions()
			elif contam_rule != null and contam_rule.handle_action("cont_drop"):
				world_rules.step(0.0)
				runtime.refresh_interactions()
			get_viewport().set_input_as_handled()
			return
	super._input(event)

func _process(_delta: float) -> void:
	if not _exit_reached and is_instance_valid(player) and player.global_position.z < -0.5:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达北侧安全出口——三规则试炼通关！", "Exit chamber reached—3-rule gauntlet cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "S-06 phase=%s | U-02 tainted=%s wrap=%s seal=%s\nP-03 slot=%s/%s (%s)" % [
		str(f.get("phase_hall", 0)),
		str(f.get("zone_tainted_hall_study", false)),
		str(f.get("carrying_wrapped_kitchen", false)),
		str(north_seal_cut),
		str(f.get("volume_cur_archive_slot", 0)),
		str(f.get("volume_req_archive_slot", 3)),
		str(f.get("volume_state_archive_slot", "-")),
	]
