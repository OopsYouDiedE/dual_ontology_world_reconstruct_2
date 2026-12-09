extends AcademyLevelBase
class_name SpinRuleTestbedLevel
## Spin-rule testbed (levels/sandbox/test_spin_rule/test_spin_rule.tscn): the resident rule S-06 in four rooms
## off one hub, nothing switched on by this script — the branch cuts and seams carry their tags and
## the rule wakes by itself (the quantum rule too, for the one anchor). Every leaf you are on shows
## in the world: clock hands, a tinted hall light, glass globes, lamp boards.
## Spec: docs/design/world-rules-quantum-spin.md §3.
##
##   SPIN 1/2   north. One lap round the pillar and the hall is on its other leaf: the clocks jump
##              six hours, the light turns cold, the iron door in the west wall is wood and opens
##              (to the relic), the portrait has turned to the wall. A second lap (720°) brings it all home.
##   SPIN 1/3   east. Three leaves (globes: white, red, blue), 1080° to come home, and the hall forgets
##              your laps the moment you leave it — unless the lamp on the pillar holds its phase (a
##              quantum anchor): two laps, lamp on, and the door at the end of the north corridor is
##              still open when you get there. The cellar hatch wants the red leaf and the lamp off.
##   WINDING    south. Two pillars, two lamp boards: three laps left round A and two right round B open
##              the vault; three left and two right round A alone open the niche in the west wall.
##   RING       west. A square corridor round a block: walk it and you are back after three corners.
##
## Keys: WASD · mouse · E use · F3 readout · F2 blueprint (cut sheets, seams, badges) · the bell resets.

const START := Vector3(3.0, 0.0, 4.5)

var root: Node3D
var player: ShoulderPlayer3D
var spin
var director: ObservationDirector
var _start := {}
var _said := {}
var _readout: Label
var _readout_on := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "spin_rule_testbed",
		"title": "Spin Rule Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_half_lap", "how": "绕北厅石柱走一圈", "source_id": "cut_atrium", "condition": "穿过柱北的割面", "effect": "换到另一叶：钟针跳半圈、灯变冷、铁门变木门、肖像转向墙", "dialogue_id": "dlg_other_leaf"},
			{"id": "trg_third_lap", "how": "绕东厅石柱走圈", "source_id": "cut_atrium3", "condition": "穿过柱东的割面", "effect": "三叶轮换（白、红、蓝），三圈回原叶", "dialogue_id": ""},
			{"id": "trg_home_reset", "how": "离开东厅", "source_id": "cut_atrium3", "condition": "柱灯没开", "effect": "东厅忘掉圈数，回到原叶", "dialogue_id": "dlg_home_reset"},
			{"id": "trg_pillar_lamp", "how": "E 开柱灯", "source_id": "pillar_beam", "condition": "任何时候", "effect": "相位被定住：绕圈不再换叶，离开东厅也不复位", "dialogue_id": "dlg_held"},
			{"id": "trg_winding", "how": "绕 A 左三圈、绕 B 右两圈", "source_id": "cut_a+cut_b", "condition": "两块灯板分别显示", "effect": "南墙的门打开并保持", "dialogue_id": "dlg_vault_winding"},
			{"id": "trg_sequence", "how": "绕 A 左三圈接右两圈", "source_id": "cut_a", "condition": "最近五次转向", "effect": "西墙的砖龛打开", "dialogue_id": "dlg_niche"},
			{"id": "trg_ring", "how": "沿环廊一直走", "source_id": "seam_west+seam_south", "condition": "穿过西段的接缝", "effect": "接到南段，三个拐角回到原处", "dialogue_id": "dlg_ring"},
			{"id": "trg_reset", "how": "E 复位铃", "source_id": "reset_bell", "condition": "任何时候", "effect": "全部回到开场，人回到大厅", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_other_leaf", "speaker": "", "text_zh": "这扇门……刚才是铁的。", "text_en": "This door... it was iron a moment ago."},
			{"id": "dlg_home_reset", "speaker": "", "text_zh": "一出门，它就不记得我绕过几圈了。", "text_en": "Step out and it forgets how many times I went round."},
			{"id": "dlg_held", "speaker": "", "text_zh": "灯照着柱子，它就不转了。", "text_en": "With the lamp on the pillar, it stops turning."},
			{"id": "dlg_vault_winding", "speaker": "", "text_zh": "左三圈，右两圈。开了。", "text_en": "Three to the left, two to the right. Open."},
			{"id": "dlg_niche", "speaker": "", "text_zh": "左、左、左，右、右。", "text_en": "Left, left, left. Right, right."},
			{"id": "dlg_ring", "speaker": "", "text_zh": "只拐了三个弯。", "text_en": "Only three corners."},
		],
	}

# ── setup ────────────────────────────────────────────────────────────────────

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	_readout = Label.new()
	_readout.name = "RuleReadout"
	_readout.position = Vector2(18, 72)
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("cfe3f2"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("F2 看割面与接缝 · F3 读数 · 桌上的铃复位", "F2 cut sheets and seams · F3 readout · the bell on the desk resets"), 5.0)

func _on_world_rules_attached() -> void:
	spin = world_rules.system("S-06")
	if spin == null:
		push_error("spin testbed: S-06 did not wake")
		return
	spin.reset_home.connect(_on_reset_home)
	spin.seamed.connect(func(_p): _say_once("dlg_ring"))
	var q = world_rules.system("S-02")
	if q != null:
		director = q.director
		director.lamp_switched.connect(_on_lamp_switched)
	_watch_gate("Rooms/Atrium/RelicDoor", "dlg_other_leaf")
	_watch_gate("Rooms/Winding/WindingVaultDoor", "dlg_vault_winding")
	_watch_gate("Rooms/Winding/SequenceNiche", "dlg_niche")
	_start = world_rules.capture()

func _watch_gate(path: String, dialogue_id: String) -> void:
	var g := root.get_node_or_null(path)
	if g != null:
		g.switched.connect(func(_from: int, to: int):
			runtime.refresh_interactions()
			if to != 0:
				_say_once(dialogue_id))

func _say_once(dialogue_id: String) -> void:
	if not _said.has(dialogue_id):
		_said[dialogue_id] = true
		play_dialogue(dialogue_id)

func _on_reset_home(cut: Node) -> void:
	if cut.fact_id() == "atrium3":
		_say_once("dlg_home_reset")

func _on_lamp_switched(lamp: Node) -> void:
	runtime.refresh_interactions()
	if lamp.resolved_id() == "pillar_beam" and lamp.lit:
		_say_once("dlg_held")

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

# ── actions ──────────────────────────────────────────────────────────────────

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "spin_reset":
		reset_all()
		return
	if not ctx.get("handled_by_rules", false) and director != null and director.handle_action(action_id):
		runtime.refresh_interactions()

## Every leaf home, every lock shut, the lamp off, the player back in the hub.
func reset_all() -> void:
	if _start.is_empty():
		return
	world_rules.restore(_start)
	_said.clear()
	if is_instance_valid(player):
		player.spawn_at(START, 0.0)
	if spin != null:
		spin.lose_track()
	runtime.refresh_interactions()

# ── readout ──────────────────────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F3:
		_readout_on = not _readout_on
		if is_instance_valid(_readout):
			_readout.visible = _readout_on
		get_viewport().set_input_as_handled()
		return
	super._input(event)

func _process(_delta: float) -> void:
	if _readout_on and is_instance_valid(_readout) and world_rules != null:
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var lines := PackedStringArray()
	for r in world_rules.summary().awake:
		lines.append("%s · %s" % [r.rule_id, r.line])
	var f: Dictionary = world_rules.facts
	var keys := f.keys()
	keys.sort()
	var row := PackedStringArray()
	for k in keys:
		row.append("%s=%s" % [k, str(f[k])])
		if row.size() >= 4:
			lines.append("  ".join(row))
			row.clear()
	if not row.is_empty():
		lines.append("  ".join(row))
	return "\n".join(lines)
