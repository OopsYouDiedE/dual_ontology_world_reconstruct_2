extends AcademyLevelBase
class_name SynergyP03S02TestbedLevel
## P-03 × S-02 synergy testbed (levels/sandbox_rules_w2/test_synergy_p03_s02/test_synergy_p03_s02.tscn):
##   - North alcove is an ObservedSector3D (`north_alcove`, variants: ["Present", "Empty"]).
##     Inside `Present` sits a medium (2) `VolumeProp3D` (`quantum_globe`).
##   - South pedestal is a P-03 `VolumeSlot3D` (`core_slot`, req=2) holding the `core_key_box` (medium=2).
##   - If you move `quantum_globe` onto `core_slot` WITHOUT anchoring `north_alcove` via the West
##     SwitchLamp3D (`alcove_anchor_lamp`), looking away lets `north_alcove` drift to `Empty` —
##     vanishing `quantum_globe` right off the pedestal and triggering P-03 cavitation collapse!
##   - Anchoring `north_alcove` first (`anchored_north_alcove == true`) keeps `quantum_globe` stable
##     on `core_slot` forever so you can safely walk out with `core_key_box`!

var root: Node3D
var player: ShoulderPlayer3D
var vol_rule: VolumeConservationRule
var director: ObservationDirector
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_p03_s02_testbed",
		"title": "Synergy P-03 x S-02 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_anchor_alcove", "how": "E 拉开北侧锚定灯闸", "source_id": "alcove_anchor_lamp", "condition": "北侧量子壁龛处于 Present 态", "effect": "anchored_north_alcove = true，量子地球仪不再随背对消失", "dialogue_id": "dlg_anchored"},
			{"id": "trg_swap_globe", "how": "E 搬取量子地球仪补入南侧槽位并取走核心钥匙匣", "source_id": "p03_slot_core_slot", "condition": "已锚定", "effect": "槽位稳守 2/2 balanced，安全脱身", "dialogue_id": ""},
			{"id": "trg_reset", "how": "E 复位铃", "source_id": "reset_bell", "condition": "任何时候", "effect": "重置 S-02 与 P-03 全部状态（防软锁）", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_anchored", "speaker": "", "text_zh": "北侧量子壁龛已锚定！现在可以把地球仪搬去补位，它不会在背对时消失了。", "text_en": "North quantum alcove anchored! Safe to place the globe in the slot without it vanishing behind your back."},
			{"id": "dlg_anchored_empty", "speaker": "", "text_zh": "锚定灯在壁龛为空时合闸了——请先关闸、背对片刻等量子地球仪重新出现后再锚定！", "text_en": "Alcove anchor engaged while empty—switch it off, look away so the quantum globe returns, then re-anchor!"},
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
	runtime.toast(R18n.pick("P-03 × S-02 联动关 · 先锚定北侧量子地球仪，再搬去补位取钥匙", "P-03 × S-02 Synergy · Anchor quantum globe before using it to replace the core key box"), 5.5)

func _on_world_rules_attached() -> void:
	vol_rule = world_rules.system("P-03") as VolumeConservationRule
	var qrule := world_rules.system("S-02")
	if qrule != null:
		director = qrule.director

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
	if action_id == "obs_lamp:alcove_anchor_lamp" and director != null:
		if not ctx.get("handled_by_rules", false):
			director.handle_action(action_id)
		world_rules.step(0.0)
		if bool(world_rules.fact("anchored_north_alcove", false)):
			var sec := director.sector("north_alcove") as ObservedSector3D
			if sec != null and sec.variant_name() == "Present":
				play_dialogue("dlg_anchored")
			else:
				play_dialogue("dlg_anchored_empty")
		runtime.refresh_interactions()
		return
	if not ctx.get("handled_by_rules", false):
		if vol_rule != null and vol_rule.handle_action(action_id):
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
	if vol_rule != null:
		vol_rule.reset_all()
	_exit_reached = false
	if is_instance_valid(player):
		player.global_position = Vector3(5.0, 0.0, 4.8)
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
		runtime.toast(R18n.pick("已抵达东侧安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "S-02 alcove=%s anchored=%s\nP-03 core_slot=%s/%s (%s) collapsed=%s" % [
		str(f.get("variant_north_alcove", 0)),
		str(f.get("anchored_north_alcove", false)),
		str(f.get("volume_cur_core_slot", 0)),
		str(f.get("volume_req_core_slot", 0)),
		str(f.get("volume_state_core_slot", "-")),
		str(f.get("volume_collapsed_core_slot", false)),
	]
