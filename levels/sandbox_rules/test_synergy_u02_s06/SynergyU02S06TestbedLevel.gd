extends AcademyLevelBase
class_name SynergyU02S06TestbedLevel
## U-02 × S-06 synergy testbed (levels/sandbox_rules/test_synergy_u02_s06/test_synergy_u02_s06.tscn):
## "Cross-Leaf Smuggling in the Half-Spin Hall"
##   - Leaf 0 (phase_hall == 0): Central hall is a KITCHEN (`hall_kitchen`) with cleaver + oilcloth.
##   - Walk around the central stone pillar across BranchCutPlane3D -> Leaf 1 (phase_hall == 1):
##     the hall becomes a STUDY (`hall_study`, 15s rejection window) with a rope-sealed North Exit.
##   - Crossing with an unwrapped cleaver immediately starts the 15s Study rejection countdown!
##   - Wrapping the cleaver in oilcloth in Leaf 0 lets you smuggle it into Leaf 1 with 0% rejection,
##     unwrap at the North seal, cut the rope, and re-wrap before the exit locks.

var root: Node3D
var player: ShoulderPlayer3D
var spin_rule: WorldRuleSystem
var contam_rule: ContaminationRule
var north_seal_cut := false
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_u02_s06_testbed",
		"title": "Synergy U-02 x S-06 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_wrap_in_leaf0", "how": "叶 0 厨房拿油布与利刃并按 R 裹紧", "source_id": "cont_wrap_oilcloth", "condition": "phase_hall == 0", "effect": "携带包裹利刃绕柱换叶不触发书房排异", "dialogue_id": "dlg_wrapped"},
			{"id": "trg_orbit_pillar", "how": "绕中庭石柱一圈跨越割线", "source_id": "hall_cut", "condition": "任何时候", "effect": "phase_hall 0 ↔ 1，大厅在厨房与书房之间切换", "dialogue_id": ""},
			{"id": "trg_cut_north_seal", "how": "叶 1 书房拆包并 E 割断北门封条", "source_id": "north_rope_seal", "condition": "phase_hall == 1 且裸手持有 cut_seal 利刃", "effect": "北墙生门解封，速速封包脱身", "dialogue_id": "dlg_north_cut"},
		],
		"dialogues": [
			{"id": "dlg_wrapped", "speaker": "", "text_zh": "厨刀已用油布裹好。现在绕中庭石柱切去叶 1 书房吧。", "text_en": "Cleaver wrapped. Orbit the central pillar to shift into Leaf 1 (Study)."},
			{"id": "dlg_wrapped_leaf1", "speaker": "", "text_zh": "厨刀已重新裹回油布——快从北侧生门撤离！", "text_en": "Cleaver re-sealed in oilcloth—head through the north exit!"},
			{"id": "dlg_north_cut", "speaker": "", "text_zh": "北门麻绳封条已割断！快重新封包或立刻撤离！", "text_en": "North exit rope seal cut! Re-wrap or escape before rejection locks the door!"},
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
	runtime.toast(R18n.pick("U-02 × S-06 半自旋厅 · 叶 0 油布裹刀(R) → 绕柱切叶 1 书房 → 拆包割封条", "U-02 × S-06 Half-Spin Hall · Wrap cleaver (R) in Leaf 0 -> orbit pillar to Leaf 1 Study -> unwrap & cut seal"), 5.5)

func _on_world_rules_attached() -> void:
	spin_rule = world_rules.system("S-06")
	contam_rule = world_rules.system("U-02") as ContaminationRule
	if contam_rule != null:
		contam_rule.prop_wrap_toggled.connect(func(_pid: String, w: bool):
			if w:
				if int(world_rules.fact("phase_hall", 0)) == 1:
					play_dialogue("dlg_wrapped_leaf1")
				else:
					play_dialogue("dlg_wrapped")
			runtime.refresh_interactions()
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "syn_cut_north_seal":
		try_cut_north_seal()
		return
	if action_id == "syn_reset":
		reset_testbed()
		return
	if not ctx.get("handled_by_rules", false) and contam_rule != null and contam_rule.handle_action(action_id):
		world_rules.step(0.0)
		runtime.refresh_interactions()

func try_cut_north_seal() -> bool:
	if north_seal_cut:
		return true
	if contam_rule == null or not contam_rule.carrying_capability("cut_seal"):
		runtime.toast(R18n.pick("需要裸手持有厨房利刃才能割断封条！", "Need the unwrapped kitchen cleaver to cut the seal!"), 3.0)
		return false
	north_seal_cut = true
	unlocked_flags["north_seal_cut"] = true
	_sync_north_seal_visuals(true)
	play_dialogue("dlg_north_cut")
	runtime.refresh_interactions()
	return true

func _sync_north_seal_visuals(is_cut: bool) -> void:
	var leaf1 := root.get_node_or_null("Rooms/Hall/HallLeafSwitch/Leaf1_Study") as Node3D
	if leaf1 == null:
		return
	var seal_post := leaf1.get_node_or_null("NorthRopeSeal") as Node3D
	if seal_post != null:
		seal_post.visible = not is_cut
		for c in seal_post.get_children():
			if c is AcademyInteractable:
				(c as AcademyInteractable).enabled = not is_cut
	var barrier := leaf1.get_node_or_null("StudyNorthExit/Open/SealBarrier") as Node3D
	if barrier != null:
		barrier.visible = not is_cut
		for col in barrier.find_children("*", "CollisionShape3D", true, false):
			(col as CollisionShape3D).disabled = is_cut

func reset_testbed() -> void:
	if contam_rule != null:
		contam_rule.reset_all()
	if spin_rule != null:
		var c = spin_rule.cut("hall")
		if c != null:
			c.reset()
		spin_rule.lose_track()
	north_seal_cut = false
	_exit_reached = false
	unlocked_flags.erase("north_seal_cut")
	_sync_north_seal_visuals(false)
	if is_instance_valid(player):
		player.global_position = Vector3(2.8, 0.0, 7.2)
	world_rules.step(0.0)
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
		elif kc == KEY_G and contam_rule != null:
			if contam_rule.handle_action("cont_drop"):
				world_rules.step(0.0)
				runtime.refresh_interactions()
			get_viewport().set_input_as_handled()
			return
	super._input(event)

func _process(_delta: float) -> void:
	if not _exit_reached and is_instance_valid(player) and player.global_position.z < -0.5:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达北侧安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "S-06 phase_hall=%s | U-02 study_exposed=%s study_grace=%.2f study_tainted=%s\nwrapped_kitchen=%s | north_seal_cut=%s" % [
		str(f.get("phase_hall", 0)),
		str(f.get("zone_exposed_hall_study", false)),
		float(f.get("zone_grace_hall_study", 0.0)),
		str(f.get("zone_tainted_hall_study", false)),
		str(f.get("carrying_wrapped_kitchen", false)),
		str(north_seal_cut),
	]
