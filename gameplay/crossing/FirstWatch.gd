extends Control
## The Night Watch. Orchestrates seeded expedition runs, crossing choices, camp autonomy, and first-sortie transitions.

const House := preload("res://app/HouseMap.cs")
const Room := preload("res://gameplay/room_view/RogueRoomView.tscn")
const Crossing := preload("Crossing.gd")
const Rooms := preload("Rooms.gd")
const Cast := preload("Roster.gd")
const Witnesses := preload("HallWitnesses.gd")
const HeroCast := preload("ProductionCast.gd")
const Crew := preload("res://gameplay/crew/ExpeditionCrew.gd")
const Camp := preload("res://gameplay/camp/CampResidents.gd")
const R18n := preload("res://framework/ui/R18n.gd")
const VoiceSynth := preload("res://framework/ui/VoiceSynth.gd")
const UiStyle := preload("res://framework/ui/UiTheme.gd")
const Hud := preload("WatchHud.gd")
const Storage := preload("WatchStorage.gd")
const FirstExpedition := preload("res://levels/expedition_01/Sortie.tscn")
const NorthWingScene := preload("res://levels/chapter1/chapter1_north_wing/chapter1_north_wing.tscn")
const HallOpening := preload("HallOpeningSequence.gd")
const WakeRoom := preload("res://levels/chapter1/wake_room/wake_room.tscn")
const HallStory := preload("HallStoryDriver.gd")
const Stage := preload("res://framework/rendering/AcademyStage.gd")
const TowerSound := preload("HallTowerSound.gd")
const LevelPipeline := preload("res://framework/level/AcademyLevelPipeline.gd")
const LevelRuntime := preload("res://framework/level/AcademyLevelRuntime.gd")
const InteractionSchema := preload("res://framework/interaction/AcademyInteractionSchema.gd")
const DialoguePresenter := preload("res://framework/ui/UnifiedDialoguePresenter.gd")
const Teammate := preload("res://framework/interaction/TeammateInteractable.gd")

const MARGINS := Storage.MARGINS
const FIRST_SEAL := Storage.FIRST_SEAL
## Three-beat timing window around each bottom pass (s; < 0 early, > 0 late). Perfect and good
## both count; the 300 ms pass window leans late (a reaction lands just after what the eye saw).
const TIMING_PERFECT := Vector2(-0.075, 0.085)
const TIMING_GOOD := Vector2(-0.140, 0.160)
## A press further than this from any bottom pass is a stray tap: marked, otherwise ignored.
const TIMING_IGNORE := 0.28
## The press that took the watch out is not the first beat: presses this soon are ignored.
const TIMING_ENTRY_GUARD := 0.28
## Hall story beats that slow the walk (just woken, Hale talking, timing the pendulum).
const CAREFUL_AFTER_WAKE_S := 5.0
const PendulumRing := preload("PendulumTimingRing.gd")
const PickupSound := preload("HallPickupSound.gd")
## Auto-put away the watch if the player walks this far (m, XZ) from the pendulum while timing.
const PENDULUM_TIMING_MAX_DIST := 5.5

var first_sortie
var first_returned := false
var pendulum_measured := false
var pendulum_note_recorded := false
var north_draft_inspected := false
var watch_desk_inspected := false
var pendulum_measured_sec := 8.1
var _pendulum_measuring := false
var _pendulum_timing_started_near := false
var field_notes: Array[String] = []
var _wrpg_panel: PanelContainer
var _wrpg_title: Label
var _wrpg_body: Label
var _wrpg_choices: VBoxContainer
var _wrpg_actions: Array[Callable] = []
var _opening: CanvasLayer
var _opening_played := false
var _wake_room: Node3D
var _wake_handoff := {}
## The Hall's story: every line comes from gameplay/screenplay/AcademyStoryScript.gd via this driver.
var _story := HallStory.new()
var _story_run := -1
var _tower: Node
## Counted beats of the current timing (game time of each); a miss keeps them.
var _timing_taps: Array[float] = []
var _timing_started_at := -100.0
var _timing_ring: Control
var _pickup_audio: AudioStreamPlayer
var _props_held := {}
var _readout_clock := ""
var _game_time := 0.0
var runtime: AcademyLevelRuntime
var dual_ui: DualModeInteractionHud
var dialogue_presenter: DialoguePresenter
var level_capabilities: Dictionary = LevelPipeline.capabilities_hall()

var pack := {"felt": 0, "ratchet": 0}
var recalled := false
var house: RefCounted
var room_view
var run_seed: int
var current := ""
var phase := "camp"
var rooms := {}
var cleared := {}
var destinations := PackedStringArray()
var party: Array[String] = []
var roster: Array[String] = []
var agreed := {}
var facts := {}
var depositions := {}
var prospect := 0
var hp := 9
var nerve := 100
var clock := 4.0
var message := ""
var handbook := false
var moves := 0
var crew := Crew.new()
var camp := Camp.new()
var camp_actors: Node3D
var hall_hale: Node3D
var _hall_voice: Node
var camp_time := 0.0
var margins := ""
var inherited := false
var _no_save := false
var modal := ""
var _acting := -1
var _performing := false
var _watch_number := 0

var _storage := Storage.new()
var _backdrop: ColorRect
var _hud: Hud
var _flow: HFlowContainer
var _status: Label
var _place: Label
var _kit: Label
var _card: PanelContainer
var _footer: VBoxContainer
var _font: Font
var _instruction: Label
var _overlay: ColorRect
var _sheet: VBoxContainer
var _scroll: ScrollContainer
var _entry: LineEdit

func _ready() -> void:
	_no_save = "--no-rule-save" in OS.get_cmdline_user_args()
	_storage = Storage.new(_no_save)
	margins = _storage.load_margins()
	first_returned = _storage.has_first_seal() or ("--post-first-sortie" in OS.get_cmdline_user_args())
	_make_hud()
	resized.connect(_on_viewport_resized)
	var chosen_seed := int(randi())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--run-seed=") and arg.get_slice("=", 1).is_valid_int():
			chosen_seed = int(arg.get_slice("=", 1))
	new_run(chosen_seed)

func _make_hud() -> void:
	_backdrop = ColorRect.new()
	_backdrop.color = Color("111816")
	_backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	room_view = Room.instantiate()
	room_view.expedition_view = true
	room_view.campaign_view = true
	room_view.field_model = Cast.attach
	add_child(room_view)
	room_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	room_view.exit_selected.connect(travel)
	room_view.crossing_selected.connect(_inspect)
	room_view.witness_selected.connect(_take_deposition)

	_hud = Hud.new()
	add_child(_hud)
	_hud.build()
	_font = _hud.font
	_card = _hud.card
	_place = _hud.place_label
	_status = _hud.status_label
	_kit = _hud.kit_label
	_footer = _hud.footer
	_instruction = _hud.instruction
	_flow = _hud.flow
	_overlay = _hud.overlay
	_scroll = _hud.scroll
	_sheet = _hud.sheet

	var skin := Theme.new()
	skin.default_font = _font
	skin.default_font_size = 16
	skin.set_color("font_color", "Label", UiStyle.TEXT_MAIN)
	theme = skin

	_opening = HallOpening.new()
	add_child(_opening)
	_opening.finished.connect(_on_opening_finished)

func _button(parent: Container, label: String, callback: Callable) -> Button:
	return _hud.add_button(parent, label, callback) if is_instance_valid(_hud) else null

func _label(text: String, text_size := 16, gold := false) -> void:
	if is_instance_valid(_hud):
		_hud.add_sheet_label(text, text_size, gold)

func _open(kind: String, title: String, folio: String) -> void:
	if is_instance_valid(room_view) and room_view.has_method("close_plan"):
		room_view.close_plan()
	modal = kind
	if is_instance_valid(_hud):
		_hud.open_sheet(title, folio)
	room_view.set_modal(true)

func _on_viewport_resized() -> void:
	if not is_instance_valid(_hud):
		return
	_hud.fit_instruction(get_viewport_rect().size.x)
	if not modal.is_empty():
		_hud.fit_sheet()

func _close() -> void:
	modal = ""
	_acting = -1
	if is_instance_valid(_hud):
		_hud.close_sheet()
	room_view.set_modal(_performing or phase in ["lost", "won"])

func new_run(value: int) -> void:
	_remove_wake_room()
	_wake_handoff.clear()
	if is_instance_valid(_opening) and _opening.active:
		_opening.skip()
	_close()
	_leave_hall()
	run_seed = value
	house = House.new()
	if not house.generate_expedition(value):
		push_error("Expedition chart could not be seated")
		return
	current = house.start_room()
	room_view.set_instance_id("")
	phase = "camp"
	rooms.clear()
	cleared.clear()
	cleared[current] = true
	recalled = false
	pack = {"felt": 0, "ratchet": 0}
	party.clear()
	roster.clear()
	agreed.clear()
	facts.clear()
	depositions.clear()
	prospect = 0
	hp = 9
	nerve = 100
	clock = 4.0
	moves = 0
	crew = Crew.new()
	camp = Camp.new()
	handbook = first_returned  # before the first sortie: only once the bedside copy has been read
	inherited = false
	_performing = false
	_watch_number += 1
	pendulum_measured = false
	pendulum_note_recorded = false
	_pendulum_measuring = false
	_pendulum_timing_started_near = false
	field_notes.clear()
	_opening_played = false
	_story.stop()
	_story_run = -1
	_door_blocked = false
	_door_block_at = -100.0
	_timing_taps.clear()
	_props_held.clear()
	if is_instance_valid(_timing_ring):
		_timing_ring.end()
	message = ""
	if not first_returned and not _should_skip_opening():
		_start_wake_room()
	else:
		_refresh()

func _start_wake_room() -> void:
	_backdrop.hide()
	_hud.hide()
	room_view.hide()
	room_view.set_modal(true)
	room_view.process_mode = Node.PROCESS_MODE_DISABLED
	_wake_room = WakeRoom.instantiate()
	_wake_room.get_node("Level").enter_hall.connect(_finish_wake_room, CONNECT_DEFERRED)
	add_child(_wake_room)

func _remove_wake_room() -> void:
	if not is_instance_valid(_wake_room):
		return
	remove_child(_wake_room)
	_wake_room.queue_free()
	_wake_room = null
	_backdrop.show()
	_hud.show()
	room_view.show()
	room_view.process_mode = Node.PROCESS_MODE_INHERIT

func _finish_wake_room(state: Dictionary) -> void:
	if not is_instance_valid(_wake_room):
		return
	_wake_handoff = state
	_remove_wake_room()
	_opening_played = true
	_refresh()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _stage() -> String:
	return house.room_stage(current)

func _variant() -> bool:
	if current in ["turntable", house.goal_room()]:
		return false
	return ((str(run_seed) + "/" + current + "/" + _stage()).sha256_buffer()[0] & 1) == 0

func _room() -> Crossing:
	if not rooms.has(current):
		rooms[current] = Crossing.new(_stage(), _variant())
	return rooms[current]

func _protocol(member: String) -> String:
	return agreed.get(member, Cast.edition(member))

func _protocols() -> Array[String]:
	var result: Array[String] = ["Ivory"]
	for id in party:
		result.append(_protocol(id))
	return result

func _can_agree() -> bool:
	if _stage() != "relay" or party.is_empty():
		return false
	if _protocols().all(func(p): return p == "Ivory"):
		return false
	if depositions.size() >= 2 and facts.size() >= 2:
		return true
	return prospect >= 4 and party.all(func(id): return crew.people[id].trust >= 3 and crew.people[id].stress < 3)

func _input(event: InputEvent) -> void:
	if is_instance_valid(_wake_room):
		return
	if is_instance_valid(first_sortie) or (is_instance_valid(_opening) and _opening.active):
		return
	if _performing or house == null:
		return
	if _pendulum_measuring and event is InputEventKey and event.pressed and not event.echo and phase == "camp" and modal.is_empty():
		if event.physical_keycode == KEY_E:
			if _pendulum_timing_started_near and not _is_near_pendulum():
				_stop_pendulum_timing()
			else:
				_pendulum_tap()
				get_viewport().set_input_as_handled()
				return
		elif event.physical_keycode == KEY_ESCAPE:
			_stop_pendulum_timing()
			get_viewport().set_input_as_handled()
			return
	if _handle_dual_ui_input(event):
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_T and phase == "camp" and modal.is_empty():
		_story_interact("watch_check")
	elif event.physical_keycode == KEY_F8:
		R18n.toggle_locale()
		var was_guide := modal == "guide"
		_refresh()
		if was_guide:
			_read_guide()
	elif (event.physical_keycode == KEY_TAB or event.physical_keycode == KEY_I) and handbook and modal != "margin":
		if modal == "guide":
			_close()
		else:
			_read_guide()
	elif event.physical_keycode == KEY_ESCAPE:
		if not modal.is_empty():
			_close()
		elif is_instance_valid(room_view) and room_view.has_method("is_plan_open") and room_view.is_plan_open():
			room_view.close_plan()
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()

func _read_guide() -> void:
	if _performing:
		return
	_open(
		"guide",
		R18n.pick("夜间值守外勤守则", "Night watch field manual"),
		R18n.pick("学院印务  /  象牙版  /  第 04 号", "ACADEMY PRESS  /  IVORY  /  No. 04")
	)
	for line in Rooms.ivory_lines():
		_label(line)
	# The per-copy field lines belong to the expedition ledger: not in the bedside copy.
	for id in (party if first_returned else []):
		var edition := _protocol(id)
		var ed_disp := Cast.edition_localized(edition, R18n.is_en())
		_label(R18n.pick("%s · %s", "%s · %s copy") % [id, ed_disp], 15, true)
		_label("  ·  ".join(Rooms.version_lines(edition)), 14)
	if not field_notes.is_empty():
		_label(R18n.pick("随身笔记", "Field notes"), 15, true)
		for note_line in field_notes:
			_label(note_line, 14)
	if not margins.is_empty():
		_label(R18n.pick("前任留下的铅笔批注 / ", "Inherited pencil note / ") + margins, 14)
	_button(_sheet, R18n.pick("合上手册 · Tab / I", "Fold manual · Tab / I"), _close)

func _inspect(group: int) -> void:
	if _performing or phase in ["won", "lost"] or not modal.is_empty() or group not in [0, 1, 2]:
		return
	var r := _room()
	var title: String = Rooms.FIXTURES[_stage()][group]
	_open("apparatus", title, "%s   /   %s" % [Rooms.TITLES[_stage()].to_upper(), "FILED" if cleared.has(current) else "NIGHT SERVICE"])
	_acting = group
	_label(r.read(group))
	if _stage() in ["exchange", "airlock", "relay"]:
		for id in party:
			var edition := _protocol(id)
			_label("%s / %s: %s" % [id, edition, Rooms.VERSIONS[edition][1 if _stage() == "airlock" else 0]], 14, true)
		if _stage() == "relay" and not _can_agree() and _protocols().any(func(p): return p != "Ivory"):
			_label("A joint order needs two depositions and two field traces, or the crew’s confidence in your record.", 13)
	if not cleared.has(current):
		for tool in pack:
			if r.tool_group(tool) == group:
				var b := _button(_sheet, r.tool_label(tool), _act.bind(current, group, tool))
				b.disabled = pack[tool] < 1 or r.flags.has("felt") or r.flags.has("ratchet")
		for option: Dictionary in r.options(group, _protocols(), _can_agree()):
			_button(_sheet, option.text, _act.bind(current, group, option.id))
	_button(_sheet, "Put it down · Esc", _close)

func _act(room_id: String, group: int, id: String) -> void:
	if _performing or room_id != current or modal != "apparatus" or _acting != group or cleared.has(current):
		return
	var r := _room()
	var result := r.use_tool(group, id, pack) if pack.has(id) else r.act(group, id, _protocols(), _can_agree(), depositions.size())
	if result.is_empty():
		return
	_close()
	room_view.show_crossing_action(group, id, result)
	message = result.line
	if result.get("agree", false):
		for member in party:
			agreed[member] = "Ivory"
	if result.damage > 0:
		hp = maxi(0, hp - int(result.damage))
		nerve = maxi(10, nerve - 12 * int(result.damage))
		crew.pressure(party, 1)
		if phase == "expedition" and not party.is_empty() and crew.people[party[-1]].stress >= 3:
			var rear: String = party.pop_back()
			crew.wound(rear, 24.0)
			message += " %s falls back to the Hall clinic." % rear
		message += "  −%d health. The crossing is still closed." % result.damage
		if hp == 0:
			phase = "lost"
	elif result.clear:
		var reservations: Array = result.manifest
		if not reservations.is_empty() and not party.is_empty():
			var watch := _watch_number
			_performing = true
			if is_instance_valid(_hud):
				_hud.set_flow_disabled(true)
			room_view.set_modal(true)
			for beat in range(1 + int(reservations[-1].beat)):
				var operations := PackedStringArray()
				var actors := {}
				for i in reservations.size():
					var occupant: Dictionary = reservations[i]
					if occupant.beat != beat:
						continue
					var who := "Captain" if i == 0 else party[i - 1]
					operations.append("%s · %s" % [who, occupant.operation])
					if i > 0:
						actors[who] = occupant.slot
				if is_instance_valid(_hud):
					_instruction.text = "Turn %d   /   %s" % [beat + 1, "     ·     ".join(operations)]
					_hud.fit_instruction(get_viewport_rect().size.x)
				room_view.show_crossing_turn(actors, beat)
				await get_tree().create_timer(.62).timeout
				if watch != _watch_number:
					return
			_performing = false
		cleared[current] = true
		var reward := _reward(current)
		if not reward.is_empty():
			pack[reward] += 1
			message += "  Packed one " + reward + "."
		if r.looked and _stage() != "meridian":
			facts[_stage()] = true
		if r.moves.size() <= 4:
			prospect += 1
		crew.supplies += result.bonus + 1
		clock += float(result.minutes) / 60.0
		if _stage() == "meridian":
			phase = "won"
		if not r.report.is_empty():
			var stances := PackedStringArray(["Captain"])
			stances.append_array(PackedStringArray(party))
			for i in mini(stances.size(), r.report.size()):
				message += "\n%s: %s" % [stances[i], r.report[i]]
	_refresh()

func _speak_hall_mumble(text: String, speaker_profile: String = "resident", speaker_name: String = "") -> void:
	_ensure_dual_ui()
	var display_speaker := speaker_name
	if display_speaker.is_empty():
		display_speaker = R18n.pick("霍铎", "Hale") if speaker_profile == "hale" else R18n.pick("学员", "Resident")
	if is_instance_valid(dialogue_presenter):
		dialogue_presenter.say("hall_" + speaker_profile, display_speaker, text, speaker_profile)
		return
	if not is_instance_valid(_hall_voice):
		_hall_voice = VoiceSynth.new()
		add_child(_hall_voice)
	_hall_voice.speak_line(text, speaker_profile)

func _take_deposition(id: String) -> void:
	if phase != "camp" or not modal.is_empty():
		return
	# Foucault Pendulum observation & single-pass period measurement
	if id == "FoucaultPendulum":
		_story_interact("pendulum")
		return

	# Pre-sortie Hale: Unified bottom subtitle + voice + Q-call hint (no popup modal)
	if id == "Hale" and not first_returned:
		_story_interact("hale")
		return

	if id not in Cast.NAMES:
		return
	depositions[id] = true
	var ed := _protocol(id)
	var ed_disp := Cast.edition_localized(ed, R18n.is_en())
	var job_disp := Cast.job_localized(id, R18n.is_en())
	var acct := Cast.witness(id)
	var v_prof := "elder" if (Cast.NAMES.find(id) % 3 == 0) else "resident"
	_speak_hall_mumble(acct, v_prof, id)

	_open(
		"witness",
		"%s · %s" % [id, job_disp],
		R18n.pick("已录证词   /   %s守则副本", "SIGNED DEPOSITION   /   %s COPY") % (ed.to_upper() if R18n.is_en() else ed_disp)
	)
	_label(acct)
	if roster.has(id) and crew.people.has(id):
		var member = crew.people[id]
		var status_str := R18n.pick("待命可出征", "Ready to deploy") if crew.deployable(id) else str(crew.status(id))
		_label(R18n.pick("当前状态：%s   ·   信任 %d   ·   压力 %d   ·   出征小队 %d/3", "Status: %s   ·   Trust %d   ·   Stress %d   ·   Party %d/3") % [status_str, member.trust, member.stress, party.size()], 14, true)
	else:
		_label(R18n.pick("证词已收入档案夹。集齐两份独立签名可在中继站下达联合指令。", "Filed in your evidence wallet. Two independent signatures can support a common relay order."), 14)

	# One-stop recruit & direct party deploy right inside the resident conversation
	if not roster.has(id):
		_button(_sheet, R18n.pick("招募进入大厅名册", "Recruit to the Hall roster"), _hall_recruit.bind(id, false))
		if party.size() < 3:
			_button(_sheet, R18n.pick("招募并直接编入出征小队（%d/3）", "Recruit & deploy to party (%d/3)") % party.size(), _hall_recruit.bind(id, true))
	else:
		if party.has(id):
			_button(_sheet, R18n.pick("移出出征小队（留厅休整）", "Stand down from party"), _toggle_party_from_sheet.bind(id))
		else:
			var dep_btn := _button(_sheet, R18n.pick("编入本次出征小队（%d/3）", "Deploy to expedition party (%d/3)") % party.size(), _toggle_party_from_sheet.bind(id))
			dep_btn.disabled = not crew.deployable(id) or party.size() >= 3
	_button(_sheet, R18n.pick("返回大厅", "Return to the Hall"), _close)

func _toggle_party_from_sheet(id: String) -> void:
	if phase != "camp" or id not in roster:
		return
	if party.has(id):
		party.erase(id)
		message = R18n.pick("%s 已退回大厅休整。", "%s stands down to rest in the Hall.") % id
	elif party.size() < 3 and crew.deployable(id):
		party.append(id)
		message = R18n.pick("%s 已编入本次出征小队（%d/3）。", "%s joins your expedition party (%d/3).") % [id, party.size()]
	_close()
	_refresh()

func _hall_recruit(id: String, also_deploy := false) -> void:
	if phase != "camp" or id not in Cast.NAMES:
		return
	if not roster.has(id):
		roster.append(id)
		crew.recruit(id)
	if also_deploy and not party.has(id) and party.size() < 3 and crew.deployable(id):
		party.append(id)
		message = R18n.pick("%s 已入册并编入出征小队（%d/3）。", "%s signs into the Hall roster and joins your party (%d/3).") % [id, party.size()]
	else:
		message = R18n.pick("%s 已签入大厅名册，可在「人员与设施」或再次交谈时编入小队。", "%s signs into the Hall roster. Assign their expedition duty in Crew & facilities.") % id
	_close()
	_refresh()

func _team() -> void:
	if phase != "camp":
		return
	_open("crew", R18n.pick("大厅点名与设施", "Hall roll call"), R18n.pick("人员与设施   /   %d 补给箱", "CREW AND FACILITIES   /   %d CRATES") % crew.supplies)
	_button(_sheet, R18n.pick("返回大厅", "Back to the floor"), _close)
	for id in roster:
		var state_note := "" if crew.deployable(id) else (" · " + crew.status(id))
		var act_label := R18n.pick("退回休整", "Stand down") if party.has(id) else R18n.pick("编入出征", "Deploy")
		var ed_disp := Cast.edition_localized(_protocol(id), R18n.is_en())
		var b := _button(_sheet, "%s · %s · %s%s" % [act_label, id, ed_disp, state_note], _deploy.bind(id))
		b.disabled = not crew.deployable(id) or (party.size() >= 3 and not party.has(id))
	_label(R18n.pick("在大厅中走近任意居民按 E 即可录证词、招募或直接编队。", "Speak to a witness in the room to record their account, recruit, or deploy directly."), 14)
	for name in crew.upgrades:
		var status_txt := R18n.pick("已安装", "installed") if crew.upgrades[name] else R18n.pick("需 3 补给箱", "3 crates")
		var b := _button(_sheet, "%s / %s" % [name, status_txt], _improve.bind(name))
		b.disabled = crew.upgrades[name] or crew.supplies < 3

func _deploy(id: String) -> void:
	if phase != "camp" or id not in roster:
		return
	if party.has(id):
		party.erase(id)
	elif party.size() < 3 and crew.deployable(id):
		party.append(id)
	_team()
	_refresh()

func _improve(name: String) -> void:
	if phase != "camp" or not crew.build(name):
		return
	if name == "Watch lamp":
		nerve = 100
	_team()
	_refresh()

func _leave_hall() -> void:
	camp.leave_camp()
	if is_instance_valid(camp_actors):
		camp_actors.queue_free()
	camp_actors = null
	camp_time = 0.0

func _enter_hall() -> void:
	_begin_story()
	if not first_returned:
		_post_hall_hale()
		return
	if is_instance_valid(hall_hale):
		hall_hale.queue_free()
	if is_instance_valid(camp_actors):
		return
	var layout: Dictionary = room_view.camp_layout(Cast.NAMES)
	assert(layout.people.size() == Cast.NAMES.size(), "The Hall must seat all original actors")
	if not camp.setup("Captain", layout.graph, layout.people, layout.objects) or not camp.enter_camp():
		return
	camp_actors = Witnesses.new()
	room_view.mount_viewport_node(camp_actors)
	_update_hall(0.0)

func _post_hall_hale() -> void:
	if is_instance_valid(hall_hale):
		return
	var anchors: Dictionary = room_view.hall_opening_anchors()
	if anchors.is_empty():
		return
	hall_hale = Node3D.new()
	hall_hale.name = "HallHale"
	room_view.mount_viewport_node(hall_hale)
	# He woke a few minutes earlier and is beside the pendulum, re-timing its second round.
	hall_hale.position = anchors.pendulum + Vector3(2.6, 0.0, -0.4)
	hall_hale.rotation.y = -1.75
	if not ("--logic-lite" in OS.get_cmdline_user_args()):
		HeroCast.attach_hero(hall_hale, "hale")
	var hale_tag := Label3D.new()
	hale_tag.name = "HaleTag"
	hale_tag.visible = first_returned
	hale_tag.text = R18n.pick("霍铎", "Hale")
	hale_tag.modulate = Color("f4dca8")
	hale_tag.pixel_size = 0.0022
	hale_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hale_tag.position.y = 1.94
	hall_hale.add_child(hale_tag)
	var orders := Teammate.new()
	orders.name = "HaleOrders"
	orders.interactable_id = "Hale"
	orders.title_zh = "霍铎"
	orders.title_en = "Hale"
	hall_hale.add_child(orders)
	orders.provider_path = orders.get_path_to(self)
	var hale_target: Array[Dictionary] = [
		{"kind": "witness", "id": "Hale", "label": R18n.pick("霍铎 (Hale)", "Hale"), "position": hall_hale.position},
		{"kind": "witness", "id": "FoucaultPendulum", "label": R18n.pick("傅科摆", "Foucault Pendulum"), "position": anchors.pendulum + Vector3(0.0, 0.85, 0.0)},
	]
	room_view.set_witness_targets(hale_target)

func _update_hall(dt: float) -> void:
	var rows: Array[Dictionary] = camp_actors.sync(camp.snapshot().residents, dt)
	room_view.set_witness_targets(rows)

func _set_hall_active(active: bool) -> void:
	var mode := Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	for node in [_backdrop, room_view]:
		if is_instance_valid(node):
			node.process_mode = mode
			node.visible = active
	if is_instance_valid(_hud):
		_hud.set_sortie_mode(not active)

func _expedition_target() -> Node:
	if not is_instance_valid(first_sortie):
		return null
	return first_sortie.get_node("Level") if first_sortie.has_node("Level") else first_sortie

func _depart_first() -> void:
	_close()
	if _pendulum_measuring:
		_stop_pendulum_timing()
	if is_instance_valid(dialogue_presenter):
		dialogue_presenter.clear()  # the Hall's captions and voice stop at the door
	if is_instance_valid(_hall_voice):
		_hall_voice.stop_voice()
	if is_instance_valid(room_view) and is_instance_valid(room_view._player):
		room_view._player.set_pace_limit(INF)
		room_view._player.set_focus_pull(0.0)
	if is_instance_valid(room_view) and room_view.has_method("close_plan"):
		room_view.close_plan()
	phase = "first_expedition"
	room_view.set_modal(true)
	_set_hall_active(false)
	if is_instance_valid(hall_hale):
		hall_hale.queue_free()
	hall_hale = null
	var hall_context := {
		"hale_named": bool(_story.var_of("hale.named")) if _story.active else true,
		"hale_met": bool(_story.var_of("hale.met")) if _story.active else true,
		"knows_gravity": bool(_story.var_of("player.knows_gravity")) if _story.active else true,
		"pendulum_measured": bool(_story.var_of("pendulum.timed")) if _story.active else pendulum_measured,
		"rules_held": bool(_story.var_of("rules.held")) if _story.active else handbook,
		"watch_held": bool(_story.var_of("watch.held")) if _story.active else true,
		"lamp_held": bool(_story.var_of("lamp.held")) if _story.active else true,
		"hale_trust": float(_story.var_of("hale.trust")) if _story.active else 0.0,
	}
	var use_legacy := "--legacy-expedition" in OS.get_cmdline_user_args()
	first_sortie = (FirstExpedition if use_legacy else NorthWingScene).instantiate()
	var target := _expedition_target()
	if target != null and target.has_method("apply_hall_context"):
		target.apply_hall_context(hall_context)
	if target != null and target.has_signal("returned"):
		target.returned.connect(_return_first, CONNECT_DEFERRED)
	add_child(first_sortie)

func _return_first(_summary: Dictionary = {}) -> void:
	if is_instance_valid(first_sortie):
		if first_sortie.get_parent() == self:
			remove_child(first_sortie)
		first_sortie.queue_free()
	first_sortie = null
	first_returned = true
	_story.stop()
	_story_run = -1
	_door_blocked = false
	_door_block_at = -100.0
	pendulum_measured = false
	pendulum_measured_sec = _hall_pendulum_period()
	_storage.mark_first_seal()
	_set_hall_active(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	phase = "camp"
	message = R18n.pick("霍铎已将北翼勘察记录归档，外勤路线图现已开放。", "Hale filed the North Wing watch log. The expedition chart is open.")
	_refresh()

func travel(index: int) -> void:
	if _performing or phase in ["lost", "won"] or not modal.is_empty() or not cleared.has(current) or index < 0 or index >= destinations.size():
		return
	if not first_returned and phase == "camp":
		_attempt_north_door()
		return
	_leave_hall()
	var previous := current
	current = destinations[index]
	if previous == "turntable" and current == house.camp_room():
		recalled = true
	moves += 1
	clock += .20
	message = ""
	if current == house.camp_room():
		phase = "camp"
		hp = 9
		nerve = 100 if crew.upgrades["Watch lamp"] else 90
		crew.return_to_camp()
	else:
		phase = "expedition"
	_refresh()

func _death_note() -> void:
	if phase != "lost" or inherited:
		return
	_open("margin", "Leave a pencil note", "THE NEXT WATCH WILL INHERIT THIS COPY")
	_label("Write one instruction from what you saw at %s." % Rooms.TITLES[_stage()])
	if is_instance_valid(_hud):
		_entry = _hud.add_margin_entry(margins, _file_note)
	_button(_sheet, "Leave it in the margin", _file_note)
	_button(_sheet, "Close", _close)

func _file_note() -> void:
	if inherited or modal != "margin" or phase != "lost":
		return
	margins = _entry.text.strip_edges()
	_storage.save_margins(margins)
	inherited = true
	_close()
	_refresh()

func _reward(id: String) -> String:
	if id.begins_with("west_"):
		return "felt"
	if id.begins_with("east_"):
		return "ratchet"
	return ""

func _routes() -> PackedStringArray:
	if phase == "camp" and recalled:
		return PackedStringArray(["turntable"])
	var choices := PackedStringArray(house.forward(current))
	if phase == "camp" and not first_returned:
		return choices.slice(0, 1)
	if current == "turntable" and not recalled:
		choices.append(house.camp_room())
	return choices

func _route_name(id: String) -> String:
	if phase == "camp" and not first_returned:
		var named := bool(_story.var_of("hale.named")) if _story.active else true
		return R18n.pick("首次出征 · 霍铎" if named else "首次出征 · 北翼门廊", "First Expedition · Hale" if named else "First Expedition · North Wing")
	if id == house.camp_room():
		return R18n.pick("返回大厅 · 休整", "Return to camp · recover")
	if id == "turntable":
		return R18n.pick("折返闸", "Return Junction")
	var reward := _reward(id)
	return Rooms.TITLES[house.room_stage(id)] + (" / +1 " + reward if reward else "")

func _chart() -> void:
	if _performing:
		return
	_open("chart", "Expedition chart", "PUBLIC HALL   /   WATCH %d" % run_seed)
	_button(_sheet, "Fold chart", _close)
	if phase == "camp" and not first_returned:
		_label(R18n.pick("公共大厅  →  北翼编号门廊  →  下沉档案廊  →  北翼值班室", "Public Hall  →  North Wing Porch  →  Sunken Archive  →  North Watch Room"), 16)
		return
	var map := preload("RouteChart.gd").new()
	map.chart = house
	map.here = current
	map.visited = cleared
	map.custom_minimum_size = Vector2(600, 160)
	_sheet.add_child(map)
	_label("West: felt protects salvage for camp upgrades. East: a ratchet locks a shaft for fast passage. Fit one tool per room, or save it for the bell. The junction tram offers one return and resumes here.", 15)
	for id in [house.camp_room(), "west_1", "east_1", "west_2", "east_2", "turntable", "west_3", "east_3"]:
		var names := PackedStringArray()
		for dest in house.forward(id):
			names.append(_route_name(dest))
		_label(("HERE · " if id == current else "") + ("Return Junction" if id == "turntable" else Rooms.TITLES[house.room_stage(id)]) + "   →   " + "  |  ".join(names), 14, id == current)

func _refresh() -> void:
	if is_instance_valid(_hud):
		_hud.clear_container(_flow)
	var alive := phase not in ["lost", "won"]
	destinations = _routes() if cleared.has(current) and alive else PackedStringArray()
	var labels := []
	for id in _routes():
		labels.append(_route_name(id))
	room_view.set_hour(clock)
	room_view.set_instance_id(current)
	room_view.release_routes(cleared.has(current))
	var title: String = "Return Junction" if current == "turntable" else Rooms.TITLES[_stage()]
	# Every room is an editable Godot structure scene (LevelStructure3D).
	var template: String = "public_nave" if phase == "camp" else str(house.template_id(current))
	var path := "res://levels/_shared/structures/%s.tscn" % template
	var err: Error = room_view.set_blueprint_room(title, labels, path)
	assert(err == OK, "Missing native room blueprint " + path)
	if phase != "camp":
		room_view.set_crossing(_stage(), "", _variant(), nerve, cleared.has(current))
	room_view.set_field_party([] if phase == "camp" else party)
	room_view.set_modal(not modal.is_empty() or not alive)
	if phase == "camp":
		room_view.set_pendulum_drifting(not first_returned)
		_enter_hall()
		if not first_returned and not _opening_played and not _should_skip_opening():
			play_hall_opening.call_deferred()
	if not is_instance_valid(_hud):
		return
	if phase == "camp" and not first_returned:
		_update_story_readout(true)
	else:
		_hud.update_readout(R18n.pick("公共大厅", "Public Hall") if phase == "camp" else title, clock, hp, nerve, party.size(), crew.supplies, pack)
	if phase == "won":
		_instruction.text = message + "\nMorning. The Hall has a name for everyone who returned."
	elif phase == "lost":
		_instruction.text = message + "\nYour watch ends here. Leave a margin for the next captain."
		if not inherited:
			_button(_flow, "Edit field margin", _death_note)
	else:
		_instruction.text = message if not message.is_empty() else Rooms.BRIEF[_stage()]
		if current == "turntable" and message.is_empty():
			_instruction.text = "The return tram is behind this shutter. Release the drawbar to board or push on."
		if cleared.has(current):
			_instruction.text += R18n.pick("\n通道已开启 · 前往标牌门洞按 E 出发。", "\nPassage open · Follow a named doorway and press E.")
		if phase == "camp" and message.is_empty():
			_instruction.text = R18n.pick("选择一条补给路线。出发前可与大厅居民交谈招募队员。", "Choose a supply route. Speak to a resident to recruit before leaving.")
		if phase == "camp" and not first_returned:
			_instruction.text = ""  # the corner shows only place and time before the first sortie
		# Before the first sortie the way out is the north door itself, not a button.
		for i in (destinations.size() if (first_returned or phase != "camp") else 0):
			_button(_flow, _route_name(destinations[i]), travel.bind(i))
		if first_returned or phase != "camp":
			_button(_flow, R18n.pick("路线图", "Route chart"), _chart).disabled = _performing
		if phase == "camp" and first_returned:
			_button(_flow, R18n.pick("人员与设施", "Crew & facilities"), _team)
	if not alive:
		_button(_flow, "Replay this watch", new_run.bind(run_seed))
		_button(_flow, "Start a new watch", func(): new_run(int(randi())))
	_hud.fit_instruction(get_viewport_rect().size.x)

func _process(dt: float) -> void:
	if is_instance_valid(_wake_room):
		return
	_game_time += dt
	_sync_dual_ui()
	_tick_awakening(dt)
	if _pendulum_measuring and phase == "camp" and _pendulum_timing_started_near and not _is_near_pendulum():
		_stop_pendulum_timing()
		_post_pendulum_feedback("pendulum_measure", R18n.pick("已收起怀表", "Put the watch away"), 1.6)
	if phase == "camp" and is_instance_valid(hall_hale) and is_instance_valid(room_view) and is_instance_valid(room_view._player):
		var p_pos: Vector3 = room_view._player.position
		var d := Vector2(p_pos.x - hall_hale.position.x, p_pos.z - hall_hale.position.z)
		var hale_anim := hall_hale.get_meta("character_animator") as CharacterAnimator if hall_hale.has_meta("character_animator") else null
		if hale_anim != null:
			hale_anim.drive_locomotion(0.0, dt)
		if d.length() < 5.0 and d.length() > 0.35:
			if hale_anim != null:
				hale_anim.set_look_target(p_pos + Vector3(0.0, 1.55, 0.0))
			var want_yaw := atan2(d.x, d.y)
			if absf(angle_difference(hall_hale.rotation.y, want_yaw)) > 0.72:
				hall_hale.rotation.y = lerp_angle(hall_hale.rotation.y, want_yaw, 1.0 - exp(-3.8 * dt))
		elif hale_anim != null:
			hale_anim.clear_look_target()
	if phase != "camp" or not is_instance_valid(camp_actors):
		return
	crew.rest(dt)
	if not modal.is_empty():
		return
	camp_time += dt
	if camp_time >= Camp.TICK_SECONDS:
		camp_time = fmod(camp_time, Camp.TICK_SECONDS)
		camp.step()
		_update_hall(Camp.TICK_SECONDS)

func mcp_observe() -> Dictionary:
	if is_instance_valid(_wake_room):
		var state: Dictionary = _wake_room.get_node("Level").mcp_observe()
		state["seed"] = run_seed
		return state
	if is_instance_valid(first_sortie):
		return _expedition_target().mcp_observe()
	var opening_active: bool = is_instance_valid(_opening) and bool(_opening.active)
	var buttons := _hud.visible_buttons(not modal.is_empty()) if (is_instance_valid(_hud) and not opening_active) else []
	var r := _room()
	return {"phase": phase, "stage": _stage(), "room": current, "camp": house.camp_room(), "goal": house.goal_room(),
		"pack": pack.duplicate(), "recalled": recalled, "seed": run_seed, "moves": moves, "health": hp, "nerve": nerve, "supplies": crew.supplies, "modal": modal,
		"roster": roster, "party": party, "protocols": _protocols(), "depositions": depositions.keys(), "facts": facts.keys(),
		"exits": Array(destinations), "cleared": cleared.keys(), "route": r.route, "actions": r.moves, "reports": r.report,
		"walk_grid": room_view.viewport_routes(), "witness_count": camp_actors.actors.size() if is_instance_valid(camp_actors) else 0,
		"handbook": handbook, "performing": _performing, "buttons": buttons, "prompt": _instruction.text if is_instance_valid(_hud) else "", "player_observation": room_view.player_observation()}

func _should_skip_opening() -> bool:
	var args := OS.get_cmdline_user_args()
	if "--play-intro" in args:  # headless playtest batches still wake up on the cot
		return false
	return DisplayServer.get_name() == "headless" or "--skip-intro" in args

func play_hall_opening(force := false) -> bool:
	if not is_instance_valid(_opening) or (_opening_played and not force):
		return false
	var anchors: Dictionary = room_view.hall_opening_anchors()
	if anchors.is_empty():
		return false
	_opening_played = true
	room_view.set_modal(true)
	if is_instance_valid(_hud):
		_hud.hide_for_opening()
	room_view.set_cinematic(true)
	if is_instance_valid(hall_hale):
		hall_hale.hide()
	room_view.place_player(anchors.cot + HallOpening.STAND_EYE * Vector3(1, 0, 1), HallOpening.STAND_FACING, HallOpening.STAND_PITCH)
	_opening.start(anchors.viewport, anchors.camera, anchors.cot, anchors.pendulum, anchors.gate, room_view.set_essence_instability)
	return true

func skip_hall_opening() -> void:
	if is_instance_valid(_opening) and _opening.active:
		_opening.skip()

func _on_opening_finished() -> void:
	if is_instance_valid(_hud):
		_hud.restore_after_opening()
	room_view.set_cinematic(false)
	if is_instance_valid(hall_hale):
		hall_hale.show()
	room_view.set_essence_instability(room_view.essence_baseline())
	room_view.set_modal(not modal.is_empty() or phase in ["lost", "won"])
	if phase == "camp" and not first_returned:
		# Opening beat already spoke "……我在哪？"; avoid firing wake_where a second time unless skipped.
		if is_instance_valid(_opening) and not _opening.last_skipped and _story.active:
			_story.engine.state.fired["wake_where"] = true
			_story.engine.set_var("story.quiet_s", 0.0)
		else:
			_wake_story()

## ---- Hall story (every line from gameplay/screenplay/AcademyStoryScript.gd) ----

## Load the hall's story scene once per run: the opening at 03:38 before the first sortie, the
## quieter after-scene once the first sortie has been filed.
func _begin_story() -> void:
	if _story_run == _watch_number or phase != "camp":
		return
	var anchors: Dictionary = room_view.hall_opening_anchors()
	if anchors.is_empty():
		return
	_story_run = _watch_number
	if not _story.engine.hook.is_connected(_on_story_hook):
		_story.engine.hook.connect(_on_story_hook)
	if not is_instance_valid(_tower):
		_tower = TowerSound.new()
		_tower.name = "HallTowerSound"
		add_child(_tower)
	_story.begin("public_hall_after" if first_returned else "public_hall", _story_points(anchors))
	if not _wake_handoff.is_empty():
		var fields := {"letter_held": "opening.letter_held", "watch_held": "watch.held",
			"lamp_held": "lamp.held", "hale_met": "hale.met", "rules_read": "rules.read",
			"rules_shared": "opening.rules_shared", "side_door_latched": "opening.side_door_latched",
			"g02_cleared": "opening.g02_cleared", "g03_counterweight_ready": "opening.g03_counterweight_ready",
			"g03_safe": "opening.g03_safe", "g03_rested": "opening.g03_rested",
			"g03_evacuating": "opening.g03_evacuating", "g03_crisis": "opening.g03_crisis",
			"hale_entered_room": "opening.hale_entered_room",
			"player_stopped_hale": "opening.g03_hale_stopped"}
		for source: String in fields:
			_story.engine.set_var(fields[source], bool(_wake_handoff.get(source, false)))
		_story.engine.set_var("rules.held", bool(_wake_handoff.get("letter_held", false)))
		_story.engine.set_var("hale.named", bool(_wake_handoff.get("hale_met", false)))
		if _wake_handoff.has("hale_trust"):
			_story.engine.set_var("hale.trust", clampf(float(_wake_handoff.get("hale_trust", 0)), -1.0, 1.0))
		_story.engine.set_clock(float(_wake_handoff.get("clock_minutes", _story.engine.state.clock_minutes)))
		_story.engine.set_var("player.from_wake_room", bool(_wake_handoff.get("from_wake_room", true)))
		_story.engine.set_var("player.amnesia", true)
		_story.engine.set_var("player.left_wing", true)
		_story.engine.state.fired["wake_where"] = true
		_props_held.merge({"watch": true, "lamp": true, "rules": true}, true)
		_sync_story_props()
	_timing_taps.clear()
	_pendulum_measuring = false
	if not first_returned and (_should_skip_opening() or _opening_played and not (is_instance_valid(_opening) and _opening.active)):
		_wake_story()

func _wake_story() -> void:
	if _story.active and not _story.engine.state.fired.has("wake_where"):
		_story.event("wake")

## World points the story sensor watches: the wake cot and what lies within reach of it, the
## other beds of the west wing, the watch desk, the north door and the pendulum.
func _story_points(anchors: Dictionary) -> Dictionary:
	var cot: Vector3 = anchors.cot
	var pts := {"cot": cot, "pendulum": anchors.pendulum, "gate": anchors.gate + Vector3(0.0, 0.35, 0.65),
		"desk": anchors.get("lectern", anchors.pendulum) + Vector3(0.0, 1.05, 0.0)}
	for item in _wake_bedside_items(cot):
		pts[str(item.id).trim_prefix("wake_")] = item.pos
	var beds: Array = []
	var neighbor := Vector3(INF, 0.0, INF)
	for bed_name in ["Bed1", "Bed2", "Bed3", "Bed4"]:
		var bed := room_view.find_child(bed_name, true, false) as Node3D
		if bed == null:
			continue
		var d := Vector2(bed.global_position.x - cot.x, bed.global_position.z - cot.z).length()
		if d > 0.6:
			var top := bed.global_position + Vector3(0.0, 0.45, 0.0)
			beds.append(top)
			if not is_finite(neighbor.x) or d < Vector2(neighbor.x - cot.x, neighbor.z - cot.z).length():
				neighbor = top
	var refectory := room_view.find_child("RefectoryTable", true, false) as Node3D
	if refectory != null:
		pts["refectory"] = refectory.global_position + Vector3(0.0, 0.8, 0.0)
	var hale_bed := room_view.find_child("Bed4", true, false) as Node3D
	if hale_bed != null:
		neighbor = hale_bed.global_position + Vector3(0.0, 0.45, 0.0)
	pts["beds"] = beds
	pts["neighbor_bed"] = neighbor
	return pts

## Bedside things the wake cot keeps within reach: the watch and the rules copy on the bedside
## cabinet between the two cots, the caged lamp on the low chest at the foot. All three are
## scene nodes (levels/_shared/structures/public_nave.tscn); offsets from the cot are only a fallback.
func _wake_bedside_items(cot: Vector3) -> Array[Dictionary]:
	var watch := room_view.find_child("WakeWatch", true, false) as Node3D
	var rules := room_view.find_child("WakeRules", true, false) as Node3D
	var lamp := room_view.find_child("WakeBedLamp", true, false) as Node3D
	var watch_pos := (watch.global_position if watch != null else cot + Vector3(-0.15, 0.6, 1.0)) + Vector3(0.0, 0.03, 0.0)
	var rules_pos := (rules.global_position if rules != null else cot + Vector3(0.15, 0.6, 1.1)) + Vector3(0.0, 0.03, 0.0)
	var lamp_pos := (lamp.global_position if lamp != null else cot + Vector3(1.45, 0.4, 0.0)) + Vector3(0.0, 0.30, 0.0)
	return [
		{"id": "wake_watch", "pos": watch_pos},
		{"id": "wake_rules", "pos": rules_pos},
		{"id": "wake_lamp", "pos": lamp_pos},
	]

func _tick_awakening(dt: float) -> void:
	if not _story.active:
		return
	if phase != "camp" or is_instance_valid(first_sortie):
		return
	# The open rules copy does not pause the story: the thought that answers taking it, and
	# anything Hale says meanwhile, still reaches the bottom subtitle.
	if (not modal.is_empty() and modal != "guide") or (is_instance_valid(_opening) and _opening.active) or not is_instance_valid(room_view) or not is_instance_valid(room_view._player):
		return
	_ensure_dual_ui()
	var busy := is_instance_valid(dialogue_presenter) and dialogue_presenter.has_active_caption()
	var post: Dictionary = _story.tick(dt, room_view._player.camera(), room_view._player.global_position, busy)
	if not post.is_empty():
		_show_story_post(post)
	_update_story_readout(false)
	_sync_story_props()
	_sync_hale_name()
	_sync_story_feel()
	_track_timing_ring()

## Story-paced feel: a careful walk (no sprint) right after waking, while Hale is talking and
## while timing; the eye draws in a little as a gaze settles on a small prop; the crosshair
## shows how far that gaze has charged.
func _sync_story_feel() -> void:
	var player = room_view._player
	var careful := _pendulum_measuring or (not first_returned and float(_story.var_of("player.awake_s")) < CAREFUL_AFTER_WAKE_S)
	if not careful and is_instance_valid(dialogue_presenter):
		careful = dialogue_presenter.get_active_speakers().any(func(k): return str(k) != "")
	player.set_pace_limit(player.CAREFUL_SPEED if careful else INF)
	var gaze: Dictionary = _story.gaze_progress()
	var small := str(gaze.get("target", "")) in HallStory.SMALL_GAZE_TARGETS
	var k := smoothstep(0.25, 1.0, float(gaze.get("progress", 0.0)))
	player.set_focus_pull(Stage.FOCUS_FOV_PULL * k if small else 0.0)
	if room_view.has_method("set_gaze_progress"):
		room_view.set_gaze_progress(float(gaze.get("progress", 0.0)))

func _show_story_post(post: Dictionary) -> void:
	if not is_instance_valid(dialogue_presenter):
		return
	if bool(post.get("replace", false)):
		dialogue_presenter.clear()  # a player action answers at once instead of waiting its turn
	match str(post.by):
		"thought":
			dialogue_presenter.thought(post.id, post.text)
		"hale":
			_hale_gesture()
			dialogue_presenter.say(post.id, post.speaker, post.text, "hale")
		_:
			dialogue_presenter.say(post.id, post.speaker, post.text, "resident")

## The corner readout: place and the story clock; partner and kit only once met / picked up.
func _update_story_readout(force: bool) -> void:
	if not is_instance_valid(_hud) or phase != "camp" or first_returned:
		return
	var clock_text := _story.engine.clock_text() if _story.active else "03:38"
	var status := (R18n.pick("同行：", "With: ") + _story.engine.speaker_name("hale")) if bool(_story.var_of("hale.met")) else ""
	var kit := PackedStringArray()
	if bool(_story.var_of("lamp.held")):
		kit.append(R18n.pick("煤油提灯", "Kerosene lantern"))
	if bool(_story.var_of("watch.held")):
		kit.append(R18n.pick("机械怀表 [T]", "Pocket watch [T]"))
	if bool(_story.var_of("rules.held")):
		kit.append(R18n.pick("守则抄本 [Tab]", "Rules copy [Tab]"))
	var kit_text := (R18n.pick("随身：", "Carried: ") + " · ".join(kit)) if not kit.is_empty() else ""
	var key := "%s|%s|%s" % [clock_text, status, kit_text]
	if key == _readout_clock and not force:
		return
	_readout_clock = key
	_hud.update_pre_sortie_readout(R18n.pick("公共大厅", "Public Hall"), clock_text, status, kit_text)

## Hale's name tag and HUD title follow the story: no tag until he has said his name, and the
## order group is titled by what the captions call him.
func _sync_hale_name() -> void:
	if not is_instance_valid(hall_hale) or first_returned:
		return
	var named := bool(_story.var_of("hale.named"))
	var tag := hall_hale.get_node_or_null("HaleTag") as Label3D
	if tag != null:
		tag.text = R18n.pick("霍铎", "Hale")
		tag.visible = named
	var orders := hall_hale.get_node_or_null("HaleOrders")
	if orders != null:
		var zh_en := ["霍铎", "Hale"] if named else ["那人", "The man"]
		orders.title_zh = zh_en[0]
		orders.title_en = zh_en[1]

## Things the player has picked up leave the bedside.
func _sync_story_props() -> void:
	for pair in [["WakeBedLamp", "lamp"], ["WakeWatch", "watch"], ["WakeRules", "rules"]]:
		var held := bool(_story.var_of(pair[1] + ".held")) and not first_returned
		var node := room_view.find_child(pair[0], true, false) as Node3D
		if node != null:
			node.visible = not held
		if held and not bool(_props_held.get(pair[1], false)):
			_play_pickup(pair[1])
		_props_held[pair[1]] = held

func _play_pickup(kind: String) -> void:
	if not is_instance_valid(_pickup_audio):
		_pickup_audio = AudioStreamPlayer.new()
		_pickup_audio.volume_db = -13.0
		add_child(_pickup_audio)
	_pickup_audio.stream = PickupSound.stream("paper" if kind == "rules" else kind)
	_pickup_audio.play()

func _story_interact(target: String) -> void:
	_ensure_dual_ui()
	if not _story.active:
		_begin_story()
	if target == "pendulum" and _pendulum_measuring:
		_pendulum_tap()
		return
	_story.interact(target)

func _hale_gesture() -> void:
	if is_instance_valid(hall_hale):
		var hale_anim := hall_hale.get_meta("character_animator") as CharacterAnimator if hall_hale.has_meta("character_animator") else null
		if hale_anim != null:
			hale_anim.play_gesture(&"talk", 2.9)
		elif hall_hale.has_meta("animation_player"):
			var ap := hall_hale.get_meta("animation_player") as AnimationPlayer
			if ap != null and ap.has_animation(&"signal"):
				ap.play(&"signal", 0.25)

var _door_blocked := false
## Scene time (story.scene_s) of Hale's last bar at the door. He stands in the door frame while
## he speaks: pushes are ignored for DOOR_BLOCK_HOLD s, then for as long as his line is still on
## screen (at most DOOR_BLOCK_MAX s), so a quick double-tap cannot skip what he says.
var _door_block_at := -100.0
const DOOR_BLOCK_HOLD := 1.5
const DOOR_BLOCK_MAX := 12.0

func _door_held() -> bool:
	if not _story.active:
		return false
	if _story.owes_lines():
		return true  # what he still owes you is said before the door opens
	var since := float(_story.var_of("story.scene_s")) - _door_block_at
	if since < DOOR_BLOCK_HOLD:
		return true
	var talking := _story.has_pending() or (is_instance_valid(dialogue_presenter) and dialogue_presenter.has_active_caption())
	return since < DOOR_BLOCK_MAX and talking

## Pushing the north door: the script decides (no lantern → Hale stops you; never talked to him
## → he briefs you once; watch or booklet left behind → one soft reminder; otherwise it opens).
func _attempt_north_door() -> void:
	if first_returned or phase != "camp":
		_depart_first()
		return
	if _door_held():
		return
	_door_blocked = false
	_story_interact_event("door_try")

func _story_interact_event(name: String) -> void:
	_ensure_dual_ui()
	if not _story.active:
		_begin_story()
	_story.event(name)

func _on_story_hook(name: String, _cue_id: String) -> void:
	match name:
		"hale_stand", "hale_wave", "hale_step", "hale_look_up", "hale_join":
			_hale_gesture()
		"hale_block_door":
			_door_blocked = true
			_door_block_at = float(_story.var_of("story.scene_s"))
		"start_timing":
			_start_pendulum_timing()
		"open_handbook":
			handbook = true
			# Taking the copy opens it at once, on the eight rules; Tab / Esc folds it again.
			if modal.is_empty():
				_read_guide()
		"open_north_door":
			if not _door_blocked:
				_depart_first.call_deferred()
		"mist_spread":
			var mist: Node = room_view.find_child("NorthGateMist", true, false)
			if mist != null and mist.has_method("set_level"):
				mist.set_level(float(_story.var_of("north_gate.mist")))
		"tower_click":
			if is_instance_valid(_tower):
				_tower.click()
		"bell_toll":
			if is_instance_valid(_tower):
				_tower.toll(4)
		"dust_fall":
			pass  # the vault sheds a few grains: the hall itself stays rock-steady

## ---- Compact Western-RPG Bottom Action Menu (Pendulum & Hale) ----
func _ensure_wrpg_menu() -> void:
	if is_instance_valid(_wrpg_panel):
		return
	var font := UiStyle.make_font()
	_wrpg_panel = PanelContainer.new()
	_wrpg_panel.name = "WrpgActionMenu"
	_wrpg_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_wrpg_panel.offset_left = -310.0
	_wrpg_panel.offset_right = 310.0
	_wrpg_panel.offset_bottom = -28.0
	_wrpg_panel.offset_top = -230.0
	_wrpg_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.065, 0.085, 0.90)
	sb.border_color = Color("cfa04c")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	_wrpg_panel.add_theme_stylebox_override("panel", sb)
	add_child(_wrpg_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_wrpg_panel.add_child(vbox)

	_wrpg_title = Label.new()
	UiStyle.style_label(_wrpg_title, font, 15, Color("f0c475"), 2)
	vbox.add_child(_wrpg_title)

	_wrpg_body = Label.new()
	_wrpg_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.style_label(_wrpg_body, font, 14, Color("e6e1d6"), 2)
	vbox.add_child(_wrpg_body)

	var sep := HSeparator.new()
	sep.modulate = Color(0.81, 0.63, 0.30, 0.45)
	vbox.add_child(sep)

	_wrpg_choices = VBoxContainer.new()
	_wrpg_choices.add_theme_constant_override("separation", 5)
	vbox.add_child(_wrpg_choices)
	_wrpg_panel.hide()

func _open_wrpg(title: String, body: String, options: Array[Dictionary]) -> void:
	_ensure_wrpg_menu()
	modal = "wrpg"
	room_view.set_modal(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_wrpg_title.text = title
	_wrpg_body.text = body
	for c in _wrpg_choices.get_children():
		c.queue_free()
	_wrpg_actions.clear()
	var font := UiStyle.make_font()
	for i in options.size():
		var opt: Dictionary = options[i]
		var cb: Callable = opt.cb
		_wrpg_actions.append(cb)
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "[%d]  %s" % [i + 1, str(opt.label)]
		btn.add_theme_font_override("font", font)
		btn.add_theme_font_size_override("font_size", 14)
		btn.add_theme_color_override("font_color", Color("f2efe9"))
		btn.add_theme_color_override("font_hover_color", Color("f0c475"))
		var b_norm := StyleBoxFlat.new()
		b_norm.bg_color = Color(0.11, 0.13, 0.17, 0.72)
		b_norm.content_margin_left = 12; b_norm.content_margin_right = 12
		b_norm.content_margin_top = 6; b_norm.content_margin_bottom = 6
		var b_hov := b_norm.duplicate() as StyleBoxFlat
		b_hov.bg_color = Color(0.22, 0.19, 0.13, 0.92)
		b_hov.border_color = Color("cfa04c"); b_hov.set_border_width_all(1)
		btn.add_theme_stylebox_override("normal", b_norm)
		btn.add_theme_stylebox_override("hover", b_hov)
		btn.add_theme_stylebox_override("pressed", b_hov)
		btn.pressed.connect(cb)
		_wrpg_choices.add_child(btn)
	if is_instance_valid(_instruction):
		_instruction.hide()
	if is_instance_valid(_flow):
		_flow.hide()
	_wrpg_panel.show()

func _close_wrpg() -> void:
	if is_instance_valid(_wrpg_panel):
		_wrpg_panel.hide()
	if is_instance_valid(_instruction):
		_instruction.show()
	if is_instance_valid(_flow):
		_flow.show()
	_wrpg_actions.clear()
	if modal == "wrpg":
		modal = ""
		room_view.set_modal(false)

func _unhandled_key_input(event: InputEvent) -> void:
	if modal != "wrpg" or not event is InputEventKey or not event.pressed or event.echo:
		return
	var code := (event as InputEventKey).physical_keycode
	if code == KEY_ESCAPE:
		_close_wrpg()
		get_viewport().set_input_as_handled()
		return
	var idx := -1
	match code:
		KEY_1: idx = 0
		KEY_2: idx = 1
		KEY_3: idx = 2
		KEY_4: idx = 3
	if idx >= 0 and idx < _wrpg_actions.size():
		_wrpg_actions[idx].call()
		get_viewport().set_input_as_handled()

func _hall_pendulum_period() -> float:
	var gothic: Node = room_view.find_child("PublicHallGothic", true, false) if is_instance_valid(room_view) else null
	if gothic != null and gothic.has_method("get_pendulum_period_sec"):
		return float(gothic.get_pendulum_period_sec())
	return 7.0 if first_returned else 8.1

func _pendulum_from_bottom() -> float:
	var gothic: Node = room_view.find_child("PublicHallGothic", true, false) if is_instance_valid(room_view) else null
	if gothic != null and gothic.has_method("pendulum_seconds_from_bottom"):
		return float(gothic.pendulum_seconds_from_bottom())
	return 0.0

## Game time (sum of frame deltas): the same clock the pendulum swings on.
func _now() -> float:
	return _game_time

## Watch readout while timing (UI, not dialogue).
func _post_pendulum_feedback(_id: String, text: String, duration := 2.8) -> void:
	_ensure_dual_ui()
	if is_instance_valid(dual_ui):
		dual_ui.show_toast(text, duration)

## Three-beat timing (story hook start_timing): press E each time the bob passes the lowest point.
## The read-out is a charge ring right of centre (PendulumTimingRing) so the bob itself stays in
## clear view. A press inside TIMING_GOOD counts a beat; one outside it but within TIMING_IGNORE
## is a miss — marked early/late on the ring, the story hears timing_fail, and the beats already
## counted are kept; anything further off is a stray tap and only leaves a mark.
func _is_near_pendulum(max_dist := PENDULUM_TIMING_MAX_DIST) -> bool:
	if not is_instance_valid(room_view) or not is_instance_valid(room_view._player):
		return false
	var anchors: Dictionary = room_view.hall_opening_anchors()
	if not anchors.has("pendulum"):
		return false
	var p: Vector3 = room_view._player.position
	var pend: Vector3 = anchors.pendulum
	return Vector2(p.x - pend.x, p.z - pend.z).length() <= max_dist

func _start_pendulum_timing() -> void:
	if _pendulum_measuring or phase != "camp":
		return
	_pendulum_measuring = true
	_pendulum_timing_started_near = _is_near_pendulum()
	_timing_taps.clear()
	_timing_started_at = _now()
	_ensure_timing_ring()
	_timing_ring.begin()
	_post_pendulum_feedback("pendulum_measure", R18n.pick("摆锤过最低点时按 E，共三拍 · Esc 放下", "Press E as the bob passes the bottom, three beats · Esc to stop"), 3.2)

func _stop_pendulum_timing() -> void:
	_pendulum_measuring = false
	_pendulum_timing_started_near = false
	_timing_taps.clear()
	_story.engine.set_var("pendulum.timing", false)
	if is_instance_valid(_timing_ring):
		_timing_ring.end()

func _ensure_timing_ring() -> void:
	if is_instance_valid(_timing_ring):
		return
	_timing_ring = PendulumRing.new()
	_timing_ring.name = "PendulumTimingRing"
	(dual_ui.get_parent() if is_instance_valid(dual_ui) else self).add_child(_timing_ring)

func _track_timing_ring() -> void:
	if not _pendulum_measuring or not is_instance_valid(_timing_ring):
		return
	var gothic: Node = room_view.find_child("PublicHallGothic", true, false)
	var prog := float(gothic.pendulum_bottom_progress()) if gothic != null and gothic.has_method("pendulum_bottom_progress") else 0.0
	_timing_ring.view_rect = room_view._pixels.get_global_rect()
	_timing_ring.track(prog, (1.0 - prog) * _hall_pendulum_period() * 0.5, _timing_taps.size())

## Signed seconds from the nearest bottom pass (< 0 early, > 0 late).
func _pendulum_offset() -> float:
	var gothic: Node = room_view.find_child("PublicHallGothic", true, false) if is_instance_valid(room_view) else null
	if gothic != null and gothic.has_method("pendulum_signed_seconds_from_bottom"):
		return float(gothic.pendulum_signed_seconds_from_bottom())
	return _pendulum_from_bottom()

func _pendulum_tap() -> void:
	var t := _now()
	if t - _timing_started_at < TIMING_ENTRY_GUARD:
		return
	_ensure_timing_ring()
	var off := _pendulum_offset()
	if absf(off) > TIMING_IGNORE:
		_timing_ring.mark(off, false)
		return
	if off < TIMING_GOOD.x or off > TIMING_GOOD.y:
		_timing_ring.mark(off, false)
		_post_pendulum_feedback("pendulum_measure", R18n.pick("偏早", "Early") if off < 0.0 else R18n.pick("偏晚", "Late"), 0.9)
		_story.event("timing_fail")
		return
	if not _timing_taps.is_empty() and t - _timing_taps[-1] < _hall_pendulum_period() * 0.25:
		return  # the same bottom pass twice
	_timing_taps.append(t)
	_timing_ring.mark(off, true)
	match _timing_taps.size():
		1:
			_timing_ring.elapsed_text = "0.00 s"
		2:
			_timing_ring.elapsed_text = "%.2f s" % (t - _timing_taps[0])
		_:
			pendulum_measured = true
			pendulum_measured_sec = _hall_pendulum_period()
			_timing_ring.elapsed_text = "%.1f s" % pendulum_measured_sec
			_post_pendulum_feedback("pendulum_measure", "%.1f s" % pendulum_measured_sec, 2.4)
			_pendulum_measuring = false
			_pendulum_timing_started_near = false
			_timing_taps.clear()
			_timing_ring.end.call_deferred()
			_story.event("timing_success")

func _record_pendulum_note() -> void:
	if not pendulum_note_recorded:
		pendulum_note_recorded = true
		var traj := R18n.pick("摆迹掠过中心铜钉", "crossing center pin") if first_returned else R18n.pick("摆迹绕开中心铜钉", "missing center pin")
		var entry := R18n.pick(
			"03:38 · 公共大厅傅科摆完好无损，实测完整周期 %.1f 秒，%s。",
			"03:38 · Public Hall Foucault pendulum intact; measured %.1f s per cycle, %s."
		) % [pendulum_measured_sec, traj]
		field_notes.append(entry)
		message = R18n.pick(
			"已记入随身笔记（%.1f 秒）。按 Tab / I 可在守则中查看。",
			"Recorded in notebook (%.1f s). Press Tab / I to view in manual."
		) % pendulum_measured_sec
		_post_pendulum_feedback("pendulum_note", message, 3.0)
	else:
		var latest := field_notes[-1] if not field_notes.is_empty() else R18n.pick("随身笔记已有记录。", "Already recorded in notebook.")
		_post_pendulum_feedback("pendulum_note", latest, 3.0)

## ---- Dual-Mode Three-State Spatial Interaction UI (Unified Across Hall & All Campaign Rooms) ----
func _ensure_dual_ui() -> void:
	level_capabilities = LevelPipeline.capabilities_hall() if phase == "camp" else LevelPipeline.capabilities_campaign_room()
	if is_instance_valid(runtime):
		runtime.set_capabilities(level_capabilities)
		return
	# One runtime for the Hall and every campaign room: the host only publishes interaction
	# descriptors (hall provider + room targets) and a view; the runtime owns all UI.
	runtime = LevelRuntime.install(self, self, level_capabilities, {"mode_pill_y": 62.0, "caption_bottom": -98.0, "auto_refresh": false})
	dual_ui = runtime.dual_ui
	dialogue_presenter = runtime.dialogue
	runtime.set_view_provider(_hall_interaction_view)
	runtime.interactions.register_provider("hall_landmarks", _hall_interaction_groups)
	runtime.interactions.register_provider("room_targets", _room_interaction_groups)
	if is_instance_valid(room_view):
		room_view.unified_hud_active = true
		if not ("FoucaultPendulum" in room_view.suppressed_prompt_ids):
			room_view.suppressed_prompt_ids.append("FoucaultPendulum")

## TeammateInteractable provider for the pre-sortie Hall Hale: his orders are hotspots of one
## group in the shared HUD (Q calls him up; E / 1-4 / mouse wheel pick, or aim at the part).
## Before you have met him the only order is to walk up to him; after that the orders are
## exactly what the story script lets you say to him now (ON choice hale) — or, while he still
## owes a reply, only "hear him out".
func teammate_orders() -> Array:
	if phase != "camp" or first_returned or not modal.is_empty() or _performing:
		return []
	var orders: Array = []
	if not bool(_story.var_of("hale.met")):
		var named := bool(_story.var_of("hale.named"))
		orders.append({"id": "greet", "verb_zh": "走近霍铎" if named else "走近那人", "verb_en": "Walk up to Hale" if named else "Walk up to him", "part": "head", "urgent": false, "needs_point": false})
		return orders
	# While he still owes an answer the menu is closed: E only brings his reply up, so a fast
	# double-tap can never skip what he says or pick the next question over it.
	if _story.reply_owed():
		orders.append({"id": "hear", "verb_zh": "听他说", "verb_en": "Hear him out", "part": "head", "urgent": false, "needs_point": false})
		return orders
	for cue in _story.choices("hale"):
		orders.append({"id": "say:" + cue.id, "verb_zh": cue.choice_zh, "verb_en": cue.choice_en, "part": "head", "urgent": false, "needs_point": false})
	# No "go to the door" order: leaving the hall is the player walking up and pushing the door.
	return orders

func on_teammate_order(order_id: String, _ctx: Dictionary) -> void:
	if order_id.begins_with("say:"):
		_story.choose(order_id.trim_prefix("say:"))
		return
	match order_id:
		"greet": _story_interact("hale")
		"hear": _story.hurry()

func _sync_dual_ui() -> void:
	_ensure_dual_ui()
	runtime.refresh_interactions()

func _hall_interaction_view() -> Dictionary:
	var can_show: bool = (
		phase not in ["lost", "won", "first_expedition"]
		and modal.is_empty()
		and not _performing
		and not (is_instance_valid(_opening) and _opening.active)
		and is_instance_valid(room_view)
		and is_instance_valid(room_view._player)
		and not room_view.is_plan_open()
	)
	if not can_show:
		return {"can_show": false}
	return {
		"camera": room_view._player.camera(),
		"rect": room_view._pixels.get_global_rect(),
		"vp_size": Vector2(room_view._viewport.size),
		"player_pos": room_view._player.position,
		"can_show": true,
	}

## Hall landmarks (pendulum, north draft, watch desk) as UI-agnostic descriptors.
func _hall_interaction_groups() -> Array:
	var groups: Array[Dictionary] = []
	if phase == "camp":
		var anchors: Dictionary = room_view.hall_opening_anchors()
		if not anchors.is_empty():
			var pend_base: Vector3 = anchors.pendulum
			var pin_pos := pend_base + Vector3(0.0, 0.14, 0.0)
			var ring_pos := pend_base + Vector3(-1.35, 0.08, 0.35)
			var hale_pos := (hall_hale.position + Vector3(0.0, 1.45, 0.0)) if is_instance_valid(hall_hale) else (pend_base + Vector3(1.25, 0.35, -0.35))
			if first_returned:
				groups.append({
					"id": "FoucaultPendulum",
					"title": R18n.pick("傅科摆", "Foucault Pendulum"),
					"anchor_world": pin_pos,
					"hotspots": [
						{"id": "pin", "part_name": R18n.pick("中心铜钉", "Center Brass Pin"), "verb": R18n.pick("看摆锤过底", "Watch the bob pass"), "world_pos": pin_pos, "callback": _story_interact.bind("pendulum")},
						{"id": "ring", "part_name": R18n.pick("刻度外环", "Outer Degree Ring"), "verb": R18n.pick("查看笔记记录", "Review note") if pendulum_note_recorded else R18n.pick("记入笔记", "Record in notebook"), "world_pos": ring_pos, "callback": _dual_ui_record_note},
					],
				})
			# Pre-sortie hall: every hotspot only reports a story trigger; the script answers.
			if not first_returned:
				var timing_unlocked := bool(_story.var_of("hale.offered_test")) or bool(_story.var_of("pendulum.seen"))
				var pin_verb := R18n.pick("观察摆锤与刻度", "Look at the bob and ring")
				if _pendulum_measuring:
					pin_verb = R18n.pick("摆锤过最低点 · 按下计时", "Bob at the bottom · press to time")
				elif timing_unlocked:
					pin_verb = R18n.pick("用怀表掐周期", "Time it with the watch")
				# While timing, E is read by _input and the ring is the read-out: no diamond label
				# over the pin to hide the bob as it passes the bottom.
				if not _pendulum_measuring:
					groups.append({
						"id": "FoucaultPendulum",
						"title": R18n.pick("傅科摆", "Foucault Pendulum"),
						"anchor_world": pin_pos,
						"hotspots": [{"id": "pin", "part_name": R18n.pick("中心铜钉", "Center Brass Pin"), "verb": pin_verb, "world_pos": pin_pos, "callback": _story_interact.bind("pendulum")}],
					})
				# Bedside: one thing per group, anchored on the thing itself, with a narrow enter
				# cone and a wider keep cone — look at the lamp and the lamp is what E takes.
				var wake_labels := {
					"wake_watch": ["WakeWatch", "watch.held", R18n.pick("怀表", "Pocket Watch"), R18n.pick("拿起怀表", "Pick up watch"), "watch"],
					"wake_lamp": ["WakeLamp", "lamp.held", R18n.pick("提灯", "Lantern"), R18n.pick("拎起提灯", "Pick up lantern"), "lamp"],
					"wake_rules": ["WakeRules", "rules.held", R18n.pick("守则抄本", "Rules Copy"), R18n.pick("翻开抄本", "Open the copy"), "rules"],
				}
				for item in _wake_bedside_items(anchors.cot):
					var meta: Array = wake_labels[item.id]
					if bool(_story.var_of(meta[1])):
						continue
					groups.append(_bedside_group(meta[0], meta[2], item.id, meta[3], item.pos, meta[4]))
				var neighbor: Vector3 = _story.points.get("neighbor_bed", Vector3(INF, 0, INF))
				if is_finite(neighbor.x):
					groups.append(_bedside_group("NeighborCot", R18n.pick("隔壁行军床", "Next cot"), "neighbor_bed", R18n.pick("摸一下床铺", "Touch the bedding"), neighbor, "neighbor_bed"))
				var draft_pos: Vector3 = anchors.gate + Vector3(0.0, 0.35, 0.65)
				groups.append({
					"id": "NorthGateDraft",
					"title": R18n.pick("北翼门", "North Wing Door"),
					"anchor_world": draft_pos,
					"hotspots": [
						{"id": "north_draft", "part_name": R18n.pick("门底缝", "Door gap"), "verb": R18n.pick("查看门缝", "Look at the gap"), "world_pos": draft_pos, "callback": _story_interact.bind("north_gate")},
						{"id": "north_door", "part_name": R18n.pick("北翼厚木门", "North Wing door"), "verb": R18n.pick("推开北翼门", "Push the door open"), "world_pos": draft_pos + Vector3(0.0, 1.1, -0.25), "callback": _attempt_north_door},
					],
				})
				var desk_pos: Vector3 = anchors.get("lectern", pend_base) + Vector3(0.0, 1.05, 0.0)
				groups.append({
					"id": "WatchOfficerDesk",
					"title": R18n.pick("值班书案", "Watch Officer's Desk"),
					"anchor_world": desk_pos,
					"hotspots": [{
						"id": "watch_desk",
						"part_name": R18n.pick("值班簿", "Watch log"),
						"verb": R18n.pick("翻到末页", "Turn to the last page"),
						"world_pos": desk_pos,
						"callback": _story_interact.bind("log"),
					}],
				})
			else:
				# After the first sortie the watch desk holds the roll, the route chart and the
				# field manual (also on the watch panel buttons; the manual also on Tab / I).
				var roll_pos: Vector3 = anchors.get("lectern", pend_base) + Vector3(0.0, 1.05, 0.0)
				var desk_items: Array[Dictionary] = [
					{"id": "open_team", "part_name": R18n.pick("值班名册", "Hall roll"), "verb": R18n.pick("人员与编队", "Crew & Party"), "world_pos": roll_pos, "callback": _team},
					{"id": "open_chart", "part_name": R18n.pick("路线图", "Route Chart"), "verb": R18n.pick("查看路线图", "Open Route Chart"), "world_pos": roll_pos + Vector3(0.28, 0.0, 0.0), "callback": _chart},
				]
				if handbook:
					desk_items.append({"id": "open_manual", "part_name": R18n.pick("外勤手册", "Field Manual"), "verb": R18n.pick("翻阅外勤手册", "Read Field Manual"), "world_pos": roll_pos + Vector3(-0.28, 0.0, 0.0), "callback": _read_guide})
				groups.append({
					"id": "WatchOfficerDesk",
					"title": R18n.pick("值班书案", "Watch Officer's Desk"),
					"anchor_world": roll_pos,
					"hotspots": desk_items,
				})

	return groups

## One bedside thing as its own interaction group.
func _bedside_group(gid: String, title: String, hid: String, verb: String, pos: Vector3, target: String) -> Dictionary:
	return {
		"id": gid, "title": title, "anchor_world": pos, "aim_half_angle": 12.0, "aim_keep": 20.0,
		"hotspots": [{"id": hid, "part_name": title, "verb": verb, "world_pos": pos, "aim_half_angle": 12.0, "aim_keep": 20.0, "callback": _story_interact.bind(target)}],
	}

## Every remaining room target (Hale, residents, crossing stations, fixtures, exits).
func _room_interaction_groups() -> Array:
	if not is_instance_valid(room_view):
		return []
	var exclude := PackedStringArray(["FoucaultPendulum"])
	if phase == "camp" and not first_returned:
		exclude.append("Hale")  # Hale is his own TeammateInteractable group (HallHale/HaleOrders)
	return room_view.unified_room_targets(exclude)

func _dual_ui_record_note() -> void:
	if first_returned and not pendulum_measured:
		pendulum_measured = true
		pendulum_measured_sec = _hall_pendulum_period()
	if not pendulum_measured:
		if is_instance_valid(dual_ui):
			dual_ui.show_toast(R18n.pick("先对准中心铜钉按 E 统计周期，再记入笔记", "Measure the pendulum period first before recording"))
		return
	_record_pendulum_note()

func _handle_dual_ui_input(event: InputEvent) -> bool:
	if not modal.is_empty():
		return false
	if not is_instance_valid(runtime):
		return false
	return runtime.handle_input(event)
