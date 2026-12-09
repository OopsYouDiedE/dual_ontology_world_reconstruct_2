extends AcademyLevelBase
class_name ObservationTestbedLevel
## Observation-hold testbed (levels/sandbox/test_observation/test_observation.tscn): one room where each holder
## of the mechanic can be tried on its own — the desk lamp holds the door, the work light only
## lets you see, the chair in the dark east end drifts even under your eyes, the mirror shows the
## door behind you (and folds the beam lamp onto it), the coin and the wedge pin through anything.
## Spec: docs/design/observation-hold.md.
##
## Keys: WASD walk · mouse look · E use · hold B close your eyes · F3 readout · F2 blueprint
## (judging freezes while it is open) · the bell on the desk resets the room.
##
## The level never starts the mechanic itself: the sectors carry the "quantum" tag, so the
## resident quantum rule (S-02, gameplay/observation/QuantumRule.gd) wakes, binds the director
## authored here and answers the obs_* actions before they reach `_on_level_action`.


var root: Node3D
var player: ShoulderPlayer3D
var director: ObservationDirector
var _readout: Label
var _readout_on := false
var _first_flip := true
var _was_pinned := false
var _resetting := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "observation_testbed",
		"title": "Observation Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_lamp", "how": "E 开关台灯 / 射灯", "source_id": "desk_lamp+beam_lamp", "condition": "可开关的灯", "effect": "强光范围内的片区被稳住", "dialogue_id": ""},
			{"id": "trg_drift", "how": "无钉、无强光、无人注视", "source_id": "testbed_door+dark_chair", "condition": "不稳度累积到 1", "effect": "片区换成下一形态（门↔墙，椅子挪位）", "dialogue_id": "dlg_first_change"},
			{"id": "trg_close_eyes", "how": "长按 B 闭眼", "source_id": "player", "condition": "允许闭眼", "effect": "视线全部撤除，漂移加速；全部落定后一声落锁", "dialogue_id": ""},
			{"id": "trg_pin", "how": "E 在门槛插槽压铜元 / 楔木楔", "source_id": "testbed_door_sill", "condition": "门形态在场且手里有钉", "effect": "门被钉死：黑暗、闭眼、隔墙都不再变", "dialogue_id": "dlg_pinned"},
			{"id": "trg_reset", "how": "E 复位铃", "source_id": "reset_bell", "condition": "任何时候", "effect": "房间回到开场状态", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_first_change", "speaker": "", "text_zh": "刚才那里……不是这样的。", "text_en": "That wasn't like that a moment ago."},
			{"id": "dlg_pinned", "speaker": "", "text_zh": "压住了。这回它哪儿也去不了。", "text_en": "Pinned. It isn't going anywhere now."},
		],
	}

# ── setup ────────────────────────────────────────────────────────────────────

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	director = root.get_node("ObservationDirector") as ObservationDirector
	director.sector_flipped.connect(_on_sector_flipped)
	director.pins_changed.connect(_on_pins_changed)
	director.lamp_switched.connect(func(_l): runtime.refresh_interactions())
	_readout = Label.new()
	_readout.name = "ObservationReadout"
	_readout.position = Vector2(18, 64)
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("cfe3f2"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("长按 B 闭眼 · F3 读数 · 桌上的铃复位房间", "Hold B to close your eyes · F3 readout · the bell on the desk resets the room"), 5.0)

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
	if action_id == "obs_reset":
		_resetting = true
		director.restore()
		_resetting = false
		_was_pinned = not director.room_unpinned()
		_first_flip = true
		runtime.refresh_interactions()
		return
	# The quantum rule answers obs_* first; called directly (tests), the level hands it on.
	if not ctx.get("handled_by_rules", false) and director.handle_action(action_id):
		runtime.refresh_interactions()

func _on_pins_changed() -> void:
	runtime.refresh_interactions()
	var pinned := not director.room_unpinned()
	if pinned and not _was_pinned and not _resetting:
		play_dialogue("dlg_pinned")
	_was_pinned = pinned

func _on_sector_flipped(_sector: Node, _from: int, _to: int) -> void:
	runtime.refresh_interactions()
	if _first_flip and not director.eyes_closed:
		_first_flip = false
		play_dialogue("dlg_first_change")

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
		_readout.text = readout_text()

func readout_text() -> String:
	var s := director.snapshot()
	var lines := PackedStringArray()
	lines.append("eyes %s (%.2f)%s · pocket %s" % ["shut" if s.eyes_closed else "open", s.eye_amount,
		" · FROZEN" if s.suspended else "", ", ".join(PackedStringArray(s.carried)) if not s.carried.is_empty() else "-"])
	for id in s.sectors:
		var r: Dictionary = s.sectors[id]
		lines.append("%s: %s · %s [%s] · drift %.2f · light %d" % [id, r.variant, r.hold, ",".join(r.holders), r.instability, r.light])
	var lit := PackedStringArray()
	for id in s.lamps:
		lit.append("%s %s" % [id, "on" if s.lamps[id] else "off"])
	lines.append("lamps: " + " · ".join(lit))
	return "\n".join(lines)
