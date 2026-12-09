extends AcademyLevelBase
class_name VolumeRuleTestbedLevel
## P-03 single-mechanic testbed (levels/sandbox_rules_w2/test_volume_rule/test_volume_rule.tscn):
##   - Slot A (req = 2, medium): 1:1 replacement with spare medium block, or overload test,
##     or 6.0s cavitation collapse (locks Vault Exit & emits debt_p03 = 2) + refill recovery.
##   - Slot B (req = 3, large): holds the Large Vault Chest; room provides medium(2) + small(1)
##     for combinational 2 + 1 = 3 replacement!

var root: Node3D
var player: ShoulderPlayer3D
var vol_rule: VolumeConservationRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "volume_rule_testbed",
		"title": "P-03 Equal-Volume Conservation Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_slot_a", "how": "E 取走槽位 A 中件 (2) 并在 6 秒内补位", "source_id": "p03_slot_slot_a", "condition": "req=2", "effect": "严丝合缝维持 balanced，超时 6s 内爆锁门并记 debt_p03=+2", "dialogue_id": ""},
			{"id": "trg_slot_b", "how": "E 组合放入中件(2)+小件(1) 替换槽位 B 大件(3)", "source_id": "p03_slot_slot_b", "condition": "2 + 1 = 3", "effect": "组合等体积补位成功，零坍缩取走大箱", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_collapsed", "speaker": "", "text_zh": "空腔内爆！灯光熄灭、门禁锁死，因果账本记入了一笔债务——快补足等量体积解除封锁！", "text_en": "Cavity imploded! Lights dimmed, exit locked, and causal debt recorded—refill equal volume to recover!"},
			{"id": "dlg_balanced", "speaker": "", "text_zh": "严丝合缝，气压回稳！", "text_en": "Exact volume matched—pressure stabilized!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("f09c86"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("P-03 测试关 · E 拾取/放入槽位 · G 放下 · F3 读数", "P-03 Testbed · E pick/place on slot · G drop · F3 readout"), 5.5)

func _on_world_rules_attached() -> void:
	vol_rule = world_rules.system("P-03") as VolumeConservationRule
	if vol_rule == null:
		push_error("volume_rule_testbed: P-03 did not wake")
		return
	vol_rule.slot_state_changed.connect(func(_sid: String, prev: String, nxt: String):
		if nxt == "collapsed":
			play_dialogue("dlg_collapsed")
		elif prev == "collapsed" and nxt == "balanced":
			play_dialogue("dlg_balanced")
		runtime.refresh_interactions()
	)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "p03_reset":
		if vol_rule != null:
			vol_rule.reset_all()
		_exit_reached = false
		world_rules.step(0.0)
		_sync_slot_visuals()
		runtime.refresh_interactions()
		return
	if not ctx.get("handled_by_rules", false) and vol_rule != null and vol_rule.handle_action(action_id):
		world_rules.step(0.0)
		_sync_slot_visuals()
		if action_id.begins_with("vol_place:"):
			_announce_slot_status(action_id.substr(10))
		runtime.refresh_interactions()
	elif ctx.get("handled_by_rules", false):
		_sync_slot_visuals()
		if action_id.begins_with("vol_place:"):
			_announce_slot_status(action_id.substr(10))

func _sync_slot_visuals() -> void:
	for n in get_tree().get_nodes_in_group("volume_slot"):
		if n.has_method("sync_visuals"):
			n.call("sync_visuals")

func _announce_slot_status(sid: String) -> void:
	var cur := int(world_rules.fact("volume_cur_" + sid, 0))
	var req := int(world_rules.fact("volume_req_" + sid, 0))
	var st := str(world_rules.fact("volume_state_" + sid, "balanced"))
	runtime.toast(R18n.pick("槽位 %s：%d/%d（%s）" % [sid, cur, req, st], "Slot %s: %d/%d (%s)" % [sid, cur, req, st]), 3.0)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).physical_keycode
		if kc == KEY_F3:
			_readout_on = not _readout_on
			if is_instance_valid(_readout):
				_readout.visible = _readout_on
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_G and vol_rule != null:
			if vol_rule.handle_action("vol_drop"):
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
	return "P-03 slot_a=%s/%s (%s) | slot_b=%s/%s (%s)\ncavity_open=%s collapsed=%s debt_p03=%s" % [
		str(f.get("volume_cur_slot_a", 0)), str(f.get("volume_req_slot_a", 0)), str(f.get("volume_state_slot_a", "-")),
		str(f.get("volume_cur_slot_b", 0)), str(f.get("volume_req_slot_b", 0)), str(f.get("volume_state_slot_b", "-")),
		str(f.get("volume_cavity_open", false)),
		str(f.get("volume_any_collapsed", false)),
		str(f.get("debt_p03", 0)),
	]
