extends AcademyLevelBase
class_name ContaminationRuleTestbedLevel
## U-02 single-mechanic testbed (levels/sandbox_rules/test_contamination_rule/test_contamination_rule.tscn):
##   1. Zero-text tutorial: Dining Hall starts tainted with a muddy boot (home=entry) on the table.
##      Pick up boot -> walk into Entryway -> drop boot (G / cont_drop) -> Dining clears & doors unlock!
##   2. Smuggling loop: Go to Kitchen -> pick up oilcloth (ContainmentWrap3D) + cleaver (home=kitchen,
##      tool_capability="cut_seal") -> press R (cont_wrap) to wrap cleaver -> enter Study cleanly!
##   3. Unwrap inside Study -> 15s rejection countdown begins -> cut rope seal on Study Chest ->
##      re-wrap cleaver (R) before 15s expires so Study door stays open!

var root: Node3D
var player: ShoulderPlayer3D
var contam_rule: ContaminationRule
var seal_cut := false
var _readout: Label
var _readout_on := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "contamination_rule_testbed",
		"title": "U-02 Contamination Rule Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_boot_home", "how": "E 拾取泥靴并到玄关按 G 放下", "source_id": "cont_prop_muddy_boot", "condition": "开局餐厅排异反锁", "effect": "餐厅排异瞬时消散，通往厨房与书房的门弹开", "dialogue_id": "dlg_dining_clean"},
			{"id": "trg_wrap_cleaver", "how": "E 拾取油布与厨房利刃，按 R 裹紧", "source_id": "cont_wrap_oilcloth", "condition": "手持利刃", "effect": "carrying_wrapped_kitchen = true，可安全携刀进入书房", "dialogue_id": "dlg_wrapped"},
			{"id": "trg_cut_seal", "how": "书房内按 R 拆包后 E 割断封条", "source_id": "study_rope_seal", "condition": "裸手持有 cut_seal 利刃", "effect": "解锁书房密匣，须在 15 秒排异锁门前重新按 R 封包", "dialogue_id": "dlg_seal_cut"},
			{"id": "trg_reset", "how": "E 复位铃", "source_id": "reset_bell", "condition": "任何时候", "effect": "重置 U-02 全部排异状态与道具", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_dining_clean", "speaker": "", "text_zh": "泥靴归位玄关，餐厅的青雾与门锁瞬间退散了。", "text_en": "Boot returned to the entryway—the dining hall clears and its doors unlatch."},
			{"id": "dlg_wrapped", "speaker": "", "text_zh": "油布裹紧了。只要不拆开，书房就不会排异这把厨刀。", "text_en": "Wrapped tight in oilcloth. The study won't reject the cleaver while it stays sealed."},
			{"id": "dlg_seal_cut", "speaker": "", "text_zh": "麻绳封条割断了！趁 15 秒排异锁门前赶紧重新裹好油布！", "text_en": "Rope seal cut! Re-wrap the cleaver before the 15-second rejection locks the study!"},
			{"id": "dlg_need_cleaver", "speaker": "", "text_zh": "粗麻绳封得死死的，需要裸手拿一把利刃才能割断。", "text_en": "Bound in thick hemp rope. Needs an unwrapped blade to cut it."},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("9ef0b0"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("U-02 测试关 · E 交互 · R 一键油布包裹/拆包 · G 放下物品 · F3 读数", "U-02 Testbed · E interact · R wrap/unwrap · G drop · F3 readout"), 5.5)

func _on_world_rules_attached() -> void:
	contam_rule = world_rules.system("U-02") as ContaminationRule
	if contam_rule == null:
		push_error("contamination_rule_testbed: U-02 did not wake")
		return
	contam_rule.zone_tainted_changed.connect(_on_zone_tainted_changed)
	contam_rule.prop_wrap_toggled.connect(func(_pid: String, wrapped: bool):
		if wrapped:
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
	match action_id:
		"cont_reset":
			reset_testbed()
			return
		"cont_cut_seal":
			try_cut_seal()
			return
	if not ctx.get("handled_by_rules", false) and contam_rule != null and contam_rule.handle_action(action_id):
		world_rules.step(0.0)
		runtime.refresh_interactions()

func try_cut_seal() -> bool:
	if seal_cut:
		return true
	if contam_rule == null or not contam_rule.carrying_capability("cut_seal"):
		play_dialogue("dlg_need_cleaver")
		return false
	seal_cut = true
	unlocked_flags["study_seal_cut"] = true
	var chest := root.get_node_or_null("Rooms/Study/StudySealChest") as Node3D
	if chest != null:
		var rope := chest.get_node_or_null("RopeBand") as Node3D
		if rope != null:
			rope.visible = false
		for c in chest.get_children():
			if c is AcademyInteractable:
				(c as AcademyInteractable).enabled = false
	play_dialogue("dlg_seal_cut")
	runtime.refresh_interactions()
	return true

func reset_testbed() -> void:
	if contam_rule != null:
		contam_rule.reset_all()
	seal_cut = false
	unlocked_flags.erase("study_seal_cut")
	var chest := root.get_node_or_null("Rooms/Study/StudySealChest") as Node3D
	if chest != null:
		var rope := chest.get_node_or_null("RopeBand") as Node3D
		if rope != null:
			rope.visible = true
		for c in chest.get_children():
			if c is AcademyInteractable:
				(c as AcademyInteractable).enabled = true
	if is_instance_valid(player):
		player.global_position = Vector3(2.2, 0.0, 3.0)
	world_rules.step(0.0)
	runtime.refresh_interactions()

func _on_zone_tainted_changed(zid: String, tainted: bool) -> void:
	if zid == "dining" and not tainted:
		play_dialogue("dlg_dining_clean")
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
	if _readout_on and is_instance_valid(_readout) and contam_rule != null:
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "U-02 dining: grace=%.2f tainted=%s | study: grace=%.2f tainted=%s\ncarry_exp_kitchen=%s carry_wrap_kitchen=%s | seal_cut=%s" % [
		float(f.get("zone_grace_dining", 0.0)),
		str(f.get("zone_tainted_dining", false)),
		float(f.get("zone_grace_study", 0.0)),
		str(f.get("zone_tainted_study", false)),
		str(f.get("carrying_exposed_kitchen", false)),
		str(f.get("carrying_wrapped_kitchen", false)),
		str(seal_cut),
	]
