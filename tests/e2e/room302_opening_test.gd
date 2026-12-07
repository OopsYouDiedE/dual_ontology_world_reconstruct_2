extends SceneTree
## Room 302 opening end to end (levels/sandbox/room302_opening.tscn), headless, sped up: the flat
## film (blizzard, hotel door, register, the slip, half of it torn off to light the cigarette), the
## walk into 302 (door, bed, lamp off, eyes shut), the night (the room heard rebuilding; the night
## room goes, the morning room comes), waking (another shape, no door), the lap round the room,
## the vent noticed, the climb up.
##   Godot --headless --path . -s res://tests/e2e/room302_opening_test.gd

const SCENE := "res://levels/sandbox/room302_opening.tscn"
const Film := preload("res://levels/sandbox/Room302OpeningFilm.gd")

var failed := 0
var s: Node3D
var lv: Room302OpeningLevel
var d: ObservationDirector
var cams := {}

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func wait_until(cond: Callable, limit := 10.0) -> bool:
	var t := 0.0
	while not cond.call() and t < limit:
		await process_frame
		t += 1.0 / 60.0
	return cond.call()

func wait_beat(b: String, limit := 10.0) -> bool:
	return await wait_until(func(): return lv.beats.has(b), limit)

func cam_name() -> String:
	var c := root.get_viewport().get_camera_3d()
	return str(c.name) if c != null else ""

func run() -> void:
	root.size = Vector2i(1280, 720)
	await film_skip()
	s = (load(SCENE) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	lv = s.get_node("Level") as Room302OpeningLevel
	check(await wait_until(func(): return lv.director != null, 5.0), "level set up")
	lv.pace = 0.05
	d = lv.director
	d.sounds = false
	lv.story_beat.connect(func(b): cams[b] = cam_name())
	check(bool(lv.audit_report.get("ok", false)), "manifest audit passes")
	for dl in lv.level_manifest.dialogues:
		if str(dl.text_en).is_empty():
			check(false, "dialogue %s has English text" % dl.id)
	check(d.sectors.is_empty(), "nothing in the room is left to the observation rules: the night is told")
	check(not lv.player.controls and not lv.player.visible, "no control during the opening")
	check(not d.allow_close_eyes, "no closing your eyes by hand in the opening")

	# ── 1 the flat film ──
	var film := ui_node("OpeningFilm") as Control
	check(film != null and await wait_until(func(): return film.visible, 2.0), "the opening starts with the flat film")
	check(await wait_beat("cigarette_lit", 5.0), "the film runs to the cigarette lit with half the slip")
	var film_beats := ["storm", "hotel_door", "entered", "desk", "register", "slip_given", "slip", "slip_torn", "slip_burning", "cigarette_lit"]
	check(in_order(film_beats), "film in story order: blizzard, hotel door, register, the slip given, torn, burning, the cigarette")

	# ── 2 into 302 ──
	check(await wait_beat("enter", 5.0), "after the film: into 302")
	check(not film.visible, "the film is put away")
	check(cams.get("enter", "") == "EnterCam", "the walk in starts in the corridor")
	check(await wait_beat("door_open", 5.0), "the door of 302 opens")
	var hinge := lv.root.get_node("Room302/Night/Door/Hinge") as Node3D
	check(absf(rad_to_deg(hinge.rotation.y) + 80.0) < 1.0, "the leaf swung in")
	check(await wait_beat("on_bed", 5.0) and cam_name() == "SleepCam", "on the bed: the shot lies down")
	check(await wait_beat("lamp_off", 5.0) and not d.lamp("bedside_lamp").lit, "the bedside lamp goes off")
	check(await wait_beat("eyes_closed", 5.0) and d.eyes_closed, "the eyes close")

	# ── 3 the night ──
	check(await wait_beat("room_changed", 5.0), "eyes shut: the room changes")
	await process_frame
	check(lv.root.get_node_or_null("Room302/Night") == null, "the night room is gone")
	var morning := lv.root.get_node("Room302/Morning") as Node3D
	check(morning.visible, "the morning room is there")
	check(d.eyes_closed, "it all happened behind closed eyes")
	check(await wait_beat("rebuilt", 5.0), "the rebuilding ends")

	# ── 4 morning ──
	check(await wait_beat("door_gone", 5.0) and cams.get("door_gone", "") == "SleepCam", "eyes open on the bed, looking where the door was")
	check(not d.eyes_closed, "eyes open")
	var plan: PackedVector2Array = (morning.get_node("Floors/Floor_room302_morning")).get("polygon")
	check(plan.size() == 6, "the room has another shape (six corners, not four)")
	var doors := lv.root.find_children("Door*", "", true, false)
	check(doors.is_empty(), "no door anywhere: %s" % str(doors.map(func(n): return n.name)))
	var openings: Array = morning.get_node("Walls/N_302_Morning").get("openings")
	check(openings.size() == 1 and float(openings[0].bottom) > 2.0, "the only hole in the north wall is the vent under the ceiling")
	check(await wait_beat("awake", 5.0), "awake: the room is the player's")
	check(lv.player.controls and lv.player.visible and lv.player.camera.current, "player in control, first-person camera")
	check(not lv.unlocked_flags.get("vent_noticed", false), "the vent is not on offer yet")

	# Round the room.
	var lap := morning.get_node("Lap").get_children()
	for i in lap.size():
		lv.player.spawn_at((lap[i] as Node3D).global_position + Vector3(0.2, 0, 0.2), 0.0)
		await physics_frame
		await physics_frame
		if i < lap.size() - 1:
			check(lv.lap_visited.size() == i + 1 and not lv.beats.has("vent_noticed"), "lap %d/%d: %s" % [i + 1, lap.size(), lap[i].name])
	check(await wait_beat("vent_noticed", 2.0), "round the room once: the vent is noticed")
	check(cams.get("vent_noticed", "") == "VentCam" and not lv.player.controls, "the shot looks up at it")
	check(await wait_until(func(): return lv.phase == "vent_noticed", 5.0), "back to the player")
	check(lv.unlocked_flags.get("vent_noticed", false) and lv.player.controls, "the vent can be climbed now")

	lv._on_level_action("climb_vent", {})
	check(await wait_beat("opening_end", 5.0), "up into the vent: the opening ends")
	check(ui_node("EndCard").visible, "end card")
	var story := ["cigarette_lit", "enter", "door_open", "on_bed", "lamp_off", "eyes_closed", "rebuild", "room_changed",
		"rebuilt", "morning", "door_gone", "awake", "vent_noticed", "climb", "opening_end"]
	check(in_order(story), "beats in story order: %s" % str(lv.beats))

	print("\n%s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILURES", failed])
	quit(1 if failed > 0 else 0)

## The film alone: skipping still gives every beat, in order, and ends it.
func film_skip() -> void:
	var f := Film.new()
	root.add_child(f)
	var got: Array[String] = []
	f.beat.connect(func(b): got.append(b))
	f.sound_allowed = func(): return false
	f.play()
	await process_frame
	f.skip()
	check(not f.playing and got.size() == Film.BEATS.size() and got[0] == "storm" and got[-1] == "cigarette_lit", "film skip: every beat, then done")
	f.queue_free()

func ui_node(n: String) -> Node:
	return lv.ui_layer.find_child(n, true, false)

func in_order(order: Array) -> bool:
	var idx := order.map(func(b): return lv.beats.find(b))
	var sorted := idx.duplicate()
	sorted.sort()
	return idx.all(func(x): return x >= 0) and idx == sorted
