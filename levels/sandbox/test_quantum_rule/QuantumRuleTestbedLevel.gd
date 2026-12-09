extends AcademyLevelBase
class_name QuantumRuleTestbedLevel
## Quantum-rule testbed (levels/sandbox/test_quantum_rule/test_quantum_rule.tscn): the resident rule S-02 with
## both lifecycles and all three anchors, nothing switched on by this script — the pieces carry
## the "quantum" tag and the rule wakes by itself (it even makes its own director).
## Spec: docs/design/world-rules-quantum-spin.md §2.
##
##   vault door     one-shot. Dark recess: it only changes while the VAULT CIRCUIT lets go of it
##                  (light circuit anchor: lamp on = held, wherever you look). Walk through while
##                  it is a door and it stays a door — for good, saved.
##   side door      cyclic Wall → Door → Grate, one step per look away; the mirror on the west wall
##                  holds it while you look into the glass (mirror frustum anchor).
##   chalkboard     cyclic Blank → Half → Code; the photograph pinned beside it holds it (snapshot
##                  anchor). Read the code, open the strongbox.
##   exits          STAIRS (west) and SERVICE STAIRS (behind the side door): the rule never touches them.
##
## Keys: WASD · mouse · E use · hold B close your eyes · F3 readout · F2 blueprint (rules frozen,
## their drawings and the room badge shown) · the bell on the desk resets everything, the save too.

const CODE := "7 - 3 - 1"

var root: Node3D
var player: ShoulderPlayer3D
var director: ObservationDirector
var code_seen := false
var box_open := false
var _door_seen := false
var _readout: Label
var _readout_on := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "quantum_rule_testbed",
		"title": "Quantum Rule Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_vault_circuit", "how": "E 拉下电闸", "source_id": "vault_circuit", "condition": "任何时候", "effect": "灯亮期间无论看向哪里，暗处的门都保持现状；灯灭后它才会变", "dialogue_id": ""},
			{"id": "trg_vault_through", "how": "门形态时走过门洞", "source_id": "vault_door", "condition": "门尚未定形", "effect": "门永久定为门，写入存档", "dialogue_id": "dlg_vault_settled"},
			{"id": "trg_side_cycle", "how": "移开视线", "source_id": "side_door", "condition": "没有被看着、没有被镜子照住", "effect": "墙 → 门 → 铁栅 → 墙，严格按序一步", "dialogue_id": "dlg_door_appeared"},
			{"id": "trg_mirror_hold", "how": "站在镜前看镜子", "source_id": "side_mirror", "condition": "镜中照见侧门", "effect": "背对侧门它也不变", "dialogue_id": ""},
			{"id": "trg_photo", "how": "E 钉上 / 取下照片", "source_id": "board_photo", "condition": "任何时候", "effect": "钉着照片时黑板保持现状", "dialogue_id": ""},
			{"id": "trg_box", "how": "E 试密码", "source_id": "strongbox", "condition": "看到过完整的数字", "effect": "箱子打开", "dialogue_id": "dlg_box_open"},
			{"id": "trg_reset", "how": "E 复位铃", "source_id": "reset_bell", "condition": "任何时候", "effect": "全部回到开场，存档里的定形也清掉", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_door_appeared", "speaker": "", "text_zh": "……那里刚才是墙。", "text_en": "...That was a wall a moment ago."},
			{"id": "dlg_vault_settled", "speaker": "", "text_zh": "走过来了。它不会再变回去。", "text_en": "I walked through. It won't go back now."},
			{"id": "dlg_box_locked", "speaker": "", "text_zh": "三位数。我还不知道是哪三个。", "text_en": "Three digits. I don't know which yet."},
			{"id": "dlg_box_open", "speaker": "", "text_zh": "七、三、一。开了。", "text_en": "Seven, three, one. Open."},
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
	runtime.toast(R18n.pick("长按 B 闭眼 · F2 看规则 · F3 读数 · 桌上的铃复位", "Hold B to close your eyes · F2 rules · F3 readout · the bell on the desk resets"), 5.0)

func _on_world_rules_attached() -> void:
	var rule := world_rules.system("S-02")
	if rule == null:
		push_error("quantum testbed: S-02 did not wake")
		return
	director = rule.director
	director.sector_flipped.connect(_on_sector_flipped)
	director.sector_collapsed.connect(_on_sector_collapsed)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

# ── actions ──────────────────────────────────────────────────────────────────

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if director == null:
		return
	match action_id:
		"obs_reset":
			reset_room()
			return
		"qtb_strongbox":
			try_strongbox()
			return
	if not ctx.get("handled_by_rules", false) and director.handle_action(action_id):
		runtime.refresh_interactions()

## Everything back to the first visit: the authored room, and the save slot forgotten.
func reset_room() -> void:
	world_rules.forget_saved()
	director.restore(director.authored)
	director.rebase_start()
	code_seen = false
	box_open = false
	_door_seen = false
	unlocked_flags.erase("strongbox_open")
	_show_note(false)
	runtime.refresh_interactions()

func try_strongbox() -> bool:
	if box_open:
		return true
	if not code_seen:
		play_dialogue("dlg_box_locked")
		return false
	box_open = true
	unlocked_flags["strongbox_open"] = true
	_show_note(true)
	play_dialogue("dlg_box_open")
	runtime.refresh_interactions()
	return true

## What lay in the box: a note, set on its lid once it is open.
func _show_note(on: bool) -> void:
	var note := root.get_node_or_null("Rooms/Foyer/Strongbox/Note") as Node3D
	if note != null:
		note.visible = on

func _on_sector_flipped(s: Node, _from: int, _to: int) -> void:
	runtime.refresh_interactions()
	if not _door_seen and s.variant_name() == "Door":
		_door_seen = true
		play_dialogue("dlg_door_appeared")

func _on_sector_collapsed(s: Node) -> void:
	runtime.refresh_interactions()
	if not director.is_quiet() and s.resolved_id() == "vault_door":
		play_dialogue("dlg_vault_settled")

## The code is read when the board shows it and the player's eyes are on it (directly or in a mirror).
func _physics_process(_delta: float) -> void:
	if director == null or code_seen:
		return
	var board := director.sector("chalkboard")
	if board != null and board.variant_name() == "Code" and (board.holders & (ObservedSector3D.BY_GAZE | ObservedSector3D.BY_MIRROR_GAZE)) != 0:
		code_seen = true
		runtime.toast(CODE, 2.5)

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
	if _readout_on and is_instance_valid(_readout) and director != null:
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var s := director.snapshot()
	var lines := PackedStringArray()
	lines.append("eyes %s · code %s · box %s" % ["shut" if s.eyes_closed else "open", "seen" if code_seen else "-", "open" if box_open else "shut"])
	for id in s.sectors:
		var r: Dictionary = s.sectors[id]
		lines.append("%s [%s%s]: %s · %s [%s] · drift %.2f" % [id, r.lifecycle, " ✓" if r.collapsed else "", r.variant, r.hold,
			",".join(r.holders), r.instability])
	var held := PackedStringArray()
	for id in s.anchored:
		if s.anchored[id]:
			held.append(id)
	lines.append("anchored: " + (", ".join(held) if not held.is_empty() else "-"))
	for r in world_rules.summary().awake:
		lines.append("%s · %s" % [r.rule_id, r.line])
	return "\n".join(lines)
