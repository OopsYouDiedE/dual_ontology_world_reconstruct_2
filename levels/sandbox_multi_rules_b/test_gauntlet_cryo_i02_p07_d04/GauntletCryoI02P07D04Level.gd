extends AcademyLevelBase
class_name GauntletCryoI02P07D04Level
## Pack B Gauntlet 3 — I-02 × P-07 × D-04 (电报过冷封锁室):
##   1. Pick up copper coins (`pickup_scatter:copper_bowl`) in the vestibule, step into the -12°C
##      supercooled chamber (`cryo_chamber`), and scatter them (`throw_scatter`) to stall the
##      counting daemon (`cryo_counter` -> COUNTING).
##   2. Retreat outside the chamber door and remotely nucleate (`nucleate_zone:cryo_chamber`) to
##      flash-freeze the chamber (`supercooled_frozen_cryo_chamber == true`): the daemon freezes
##      into an ice statue (`daemon_frozen_cryo_counter == true`) and the toxic pool freezes into
##      an IceBridge!
##   3. Cross the IceBridge into the Telegraph Bay, optionally verify blank-dot abort on the
##      hijacked line (`telegraph_send:hijack_line:raw` -> `telegraph_abort:hijack_line`), then
##      copy raw syllables verbatim (`telegraph_send:sluice_desk:raw`) to set `tg_cmd_sluice_open`
##      and unlock the Main Sluice Gate (`packb_i02_exit`).

signal gauntlet_cleared()

var root: Node3D
var player: ShoulderPlayer3D
var i02_rule: TelegraphRule
var p07_rule: SupercooledRule
var d04_rule: CountingDaemonRule

var cleared := false
var _readout: Label
var _readout_on := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "gauntlet_cryo_i02_p07_d04",
		"title": "Gauntlet: I-02 x P-07 x D-04 Cryo Telegraph Lockdown",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_scatter", "how": "拾取碎铜币并在 -12℃ 过冷室内抛撒", "source_id": "d04_supply_copper_bowl", "condition": "计数守护进程进入吸引范围", "effect": "计数守护进程俯身计数停摆", "dialogue_id": "dlg_stalled"},
			{"id": "trg_freeze", "how": "退至门外远程投石成核引爆过冷瞬冻", "source_id": "p07_nucleate_cryo_chamber", "condition": "守护进程正在过冷室内计数", "effect": "守护进程冻成冰雕 + 毒池冻出冰桥", "dialogue_id": "dlg_frozen"},
			{"id": "trg_telegraph", "how": "过冰桥在电报台逐音节照抄原始电码", "source_id": "i02_raw_sluice_desk", "condition": "tg_cmd_sluice_open == true 且 daemon_frozen_cryo_counter == true", "effect": "水闸主门开启通关", "dialogue_id": "dlg_cleared"},
		],
		"dialogues": [
			{"id": "dlg_stalled", "speaker": "", "text_zh": "碎铜币滚落一地，计数守护进程俯身停摆！快退至门外远程投石引爆瞬冻！", "text_en": "Copper coins scattered—the counting daemon is stalled! Retreat outside and nucleate!"},
			{"id": "dlg_frozen", "speaker": "", "text_zh": "轰！-12℃ 过冷室瞬间结冰——守护进程化作冰雕，毒池凝结出通行冰桥！", "text_en": "Flash freeze! The daemon is an ice statue and the toxic pool froze into an ice bridge!"},
			{"id": "dlg_cleared", "speaker": "", "text_zh": "原始电码抄发成功，水闸主门隆隆开启——三规则试炼【电报过冷封锁室】通关！", "text_en": "Raw syllables transmitted and main sluice open—Cryo Telegraph Gauntlet cleared!"},
		],
	}

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	var plaque_font := UiStyle.make_font()
	for n in root.find_children("*", "Label3D", true, false):
		(n as Label3D).font = plaque_font
	_readout = Label.new()
	_readout.name = "RuleReadout"
	_readout.position = Vector2(18, 72)
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("90e6ff"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick(
		"三规则试炼 3 · I-02×P-07×D-04：按[E]拾碎铜币→入室按[E]撒币诱停→门外按[E]投石瞬冻成桥→按[E]照抄电码开闸",
		"Tri-Rule Gauntlet 3 · I-02×P-07×D-04: Pick up coins [E] → Scatter coins [E] inside → Nucleate freeze [E] → Copy raw telegraph [E]"), 6.0)

func _on_world_rules_attached() -> void:
	i02_rule = world_rules.system("I-02") as TelegraphRule
	p07_rule = world_rules.system("P-07") as SupercooledRule
	d04_rule = world_rules.system("D-04") as CountingDaemonRule
	if d04_rule != null:
		d04_rule.daemon_state_changed.connect(func(_did: String, st: String):
			if st == "COUNTING":
				play_dialogue("dlg_stalled")
				runtime.toast(R18n.pick("计数守护进程停摆中！立刻退至门外投石成核引爆瞬冻！", "Counting daemon stalled! Retreat outside and throw nucleation stone!"), 4.0)
			elif st == "FROZEN":
				play_dialogue("dlg_frozen")
				runtime.toast(R18n.pick("守护进程已冻成冰雕 · 毒池冰桥已生成！步过冰桥发报开闸", "Daemon frozen & Ice Bridge formed! Cross to the telegraph desk!"), 4.5)
			runtime.refresh_interactions()
		)
	if i02_rule != null:
		i02_rule.command_executed.connect(func(_did: String, ck: String):
			if ck == "tg_cmd_sluice_open":
				runtime.toast(R18n.pick("原始电码抄发成功！水闸主门已开启，前往通关！", "Raw syllables sent! Main sluice gate is open!"), 4.5)
			runtime.refresh_interactions()
		)
		i02_rule.transmission_aborted.connect(func(_did: String):
			runtime.toast(R18n.pick("总机空点急停成功！已避免区域电网过载断电。", "Emergency cut-off pulled in time! Regional grid overload avoided."), 3.5)
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _route_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "nucleate_zone:cryo_chamber":
		var st := str(world_rules.fact("daemon_state_cryo_counter", "PATROL"))
		if st != "COUNTING" and st != "FROZEN":
			runtime.toast(R18n.pick(
				"计数守护进程仍在警戒，直接投石无法冻住它！请先按[E]拾碎铜币并在过冷室内按[E]撒币诱停！",
				"The counting daemon is still alert! Pick up coins [E] and scatter them [E] inside to stall it first!"), 4.0)
			return
	elif action_id == "throw_scatter" and int(world_rules.fact("scatter_charges", 0)) <= 0:
		runtime.toast(R18n.pick("口袋里没有碎铜币！请先在前厅铜碗按[E]拾取碎铜币。", "No copper coins carried! Pick up coins [E] from the vestibule bowl first."), 3.5)
		return
	super._route_level_action(action_id, ctx)

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "packb_i02_exit":
		_handle_exit()
		return
	if not ctx.get("handled_by_rules", false):
		if d04_rule != null and d04_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif p07_rule != null and p07_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif i02_rule != null and i02_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()

func _handle_exit() -> void:
	if not bool(world_rules.fact("daemon_frozen_cryo_counter", false)):
		runtime.toast(R18n.pick("请先撒铜币诱停守护进程并引爆过冷瞬冻！", "Freeze the counting daemon inside the supercooled chamber first!"), 3.5)
		return
	if not bool(world_rules.fact("tg_cmd_sluice_open", false)):
		runtime.toast(R18n.pick("水闸主门未开启！请先在电报台逐音节照抄原始电码。", "Copy the raw telegraph syllables on the sluice desk first!"), 3.5)
		return
	cleared = true
	play_dialogue("dlg_cleared")
	runtime.toast(R18n.pick("★ 通关成功！I-02 × P-07 × D-04 电报过冷封锁室试炼完成！", "★ CLEARED! I-02 × P-07 × D-04 Cryo Telegraph Gauntlet Complete!"), 6.0)
	gauntlet_cleared.emit()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F3:
		_readout_on = not _readout_on
		if is_instance_valid(_readout):
			_readout.visible = _readout_on
		get_viewport().set_input_as_handled()
		return
	super._input(event)

func _process(_delta: float) -> void:
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "D-04 coins=%s state=%s frozen=%s\nP-07 cryo_frozen=%s\nI-02 sluice=%s hijack_abort=%s overload=%s | cleared=%s" % [
		str(f.get("scatter_charges", 0)),
		str(f.get("daemon_state_cryo_counter", "PATROL")),
		str(f.get("daemon_frozen_cryo_counter", false)),
		str(f.get("supercooled_frozen_cryo_chamber", false)),
		str(f.get("tg_cmd_sluice_open", false)),
		str(f.get("exchange_compromised_hijack_line", false)),
		str(f.get("grid_overload_cryo_wing", false)),
		str(cleared),
	]
