extends SceneTree
## Room 302 opening end to end (levels/sandbox/test_room302_opening/test_room302_opening.tscn), headless, sped up: the flat
## film (blizzard, hotel door, register, the slip, half of it torn off to light the cigarette), the
## walk into 302 (door, bed, lamp off, eyes shut), the night (the room heard rebuilding; sleeping is
## the ritual that collapses the room's quantum state — rule S-02 — into its morning shape for
## good), waking (another shape, no door, a column), the walk round the room (round the column, over
## its branch cut — rule S-06, spin ½: the other leaf, the clock six hours on, the vent in the wall
## and the daylight through it, the room's bounce turned cold), the vent noticed, round again
## (720°: wall again), round the other way, the climb.
##   Godot --headless --path . -s res://tests/e2e/room302_opening_test.gd

const SCENE := "res://levels/sandbox/test_room302_opening/test_room302_opening.tscn"
const Film := preload("res://levels/sandbox/test_room302_opening/Room302OpeningFilm.gd")

var failed := 0
var s: Node3D
var lv: Room302OpeningLevel
var d: ObservationDirector
var host: WorldRuleHost
var cams := {}
## Whether the player had the controls when each beat fired.
var ctl := {}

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
	lv.story_beat.connect(func(b):
		cams[b] = cam_name()
		ctl[b] = lv.player.controls)
	check(bool(lv.audit_report.get("ok", false)), "manifest audit passes")
	for dl in lv.level_manifest.dialogues:
		if str(dl.text_en).is_empty():
			check(false, "dialogue %s has English text" % dl.id)
	host = lv.world_rules
	var layout := lv.layout
	check(host.awake_ids() == PackedStringArray(["S-02", "S-06"]) and not host.dormant.has("S-02") and not host.dormant.has("S-06"),
		"both resident rules woke on the room's tags (the morning column's cut too, though out of the tree)")
	check(not lv.quantum.made_director and d == s.get_node("ObservationDirector"), "the quantum rule took the room's own director")
	var q := layout.quantum()
	check(d.sectors.size() == 1 and q.is_one_shot() and q.confirm == QuantumSubject.Confirm.RITUAL and not q.superposed
		and layout.variant_name() == "Night" and not layout.is_collapsed(), "the room's shape is one quantum subject: a one-shot lock held in its night shape until the ritual")
	check(lv.spin.cuts.size() == 1 and not lv.spin.cuts[0].is_inside_tree(), "the morning column's cut waits out of the tree")
	check(host.audit().is_empty(), "no stranding either way: night door → corridor stairs, morning → the vent: %s" % ", ".join(host.audit()))
	var badge := s.get_node("Room302/RuleBadge") as ActiveRulesProbe3D
	badge.refresh()
	check(badge.rule_ids() == PackedStringArray(["S-02", "S-06"]), "the room's badge lists both rules")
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
	var hinge := lv.root.get_node("Room302/Layout/Night/Door/Hinge") as Node3D
	check(absf(rad_to_deg(hinge.rotation.y) + 80.0) < 1.0, "the leaf swung in")
	check(await wait_beat("on_bed", 5.0) and cam_name() == "SleepCam", "on the bed: the shot lies down")
	check(await wait_beat("lamp_off", 5.0) and not d.lamp("bedside_lamp").lit, "the bedside lamp goes off")
	check(await wait_beat("eyes_closed", 5.0) and d.eyes_closed, "the eyes close")

	# ── 3 the night ──
	check(await wait_beat("room_changed", 5.0), "eyes shut: the room changes")
	await physics_frame
	await physics_frame
	check(layout.is_collapsed() and layout.variant_name() == "Morning" and (layout.holders & ObservedSector3D.BY_LOCK) != 0,
		"the ritual: the room's state collapsed into its morning shape, for good")
	check(lv.root.get_node_or_null("Room302/Layout/Night") == null and not lv._night.is_inside_tree(), "the night shape left the tree")
	var morning := lv.root.get_node("Room302/Layout/Morning") as Node3D
	check(morning.is_inside_tree() and morning.visible and lv.spin.cuts[0].is_inside_tree(), "the morning room is there, its column's cut with it")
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
	check(host.fact("phase_room302") == 0 and lv.vent_sheet.current_name() == "Plaster", "leaf 0: the north wall is plain plaster")
	var clock := morning.get_node("WallClock") as PhaseIndicator3D
	var bounce := morning.get_node("VentBounce") as Light3D
	var daylight := lv.vent_sheet.variant_nodes()[1].get_node("Daylight/VentMorningLight") as Light3D
	check(not daylight.is_inside_tree() and bounce.light_color.is_equal_approx(Color("b4ada3")),
		"sealed: no daylight in the room, its bounce stale and grey")

	# Round the room: round the column, over its cut.
	await walk_round(true)
	check(host.fact("phase_room302") == 1 and host.fact("winding_room302") == 1, "round the room once (round the column): the other leaf")
	check(clock.value == 1 and bounce.light_color.is_equal_approx(Color("9ab2cc")), "the clock jumped six hours, the bounce turned cold")
	check(lv.vent_open() and lv.beats.has("vent_shown") and daylight.is_inside_tree(), "behind his back the plaster became a vent, the daylight through it")
	check(await wait_beat("vent_noticed", 2.0), "the vent is noticed")
	check(cams.get("vent_noticed", "") == "VentCam" and not ctl.get("vent_noticed", true), "the shot looks up at it")
	check(await wait_until(func(): return lv.phase == "vent_noticed", 5.0), "back to the player")
	check(lv.unlocked_flags.get("vent_noticed", false) and lv.player.controls, "the vent can be climbed now")

	# Round again: 720° and the room is home — the vent is wall again; the other way brings it back.
	await walk_round(true)
	check(host.fact("phase_room302") == 0 and lv.vent_sheet.current_name() == "Plaster" and lv.beats.has("vent_hidden"), "round again (720°): the vent is wall again")
	lv._on_level_action("climb_vent", {})
	check(lv.phase == "vent_noticed", "no climbing into a wall")
	await walk_round(false)
	check(host.fact("phase_room302") == 1 and host.fact("winding_room302") == 1 and lv.vent_open(), "round the other way: the vent is back")

	lv._on_level_action("climb_vent", {})
	check(await wait_beat("opening_end", 5.0), "up into the vent: the opening ends")
	check(ui_node("EndCard").visible, "end card")
	var story := ["cigarette_lit", "enter", "door_open", "on_bed", "lamp_off", "eyes_closed", "rebuild", "room_changed",
		"rebuilt", "morning", "door_gone", "awake", "vent_shown", "vent_noticed", "vent_hidden", "climb", "opening_end"]
	check(in_order(story), "beats in story order: %s" % str(lv.beats))

	print("\n%s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILURES", failed])
	quit(1 if failed > 0 else 0)

## Walk once round the morning column (in 0.25 m steps, a physics frame each), facing south so the
## north wall is behind: `ccw` crosses the cut eastward, otherwise westward. Starts and ends north-west of it.
func walk_round(ccw: bool) -> void:
	var pts := [Vector3(1.0, 0, 4.2), Vector3(1.1, 0, 5.9), Vector3(3.4, 0, 5.9), Vector3(3.4, 0, 4.2), Vector3(1.0, 0, 4.2)]
	if not ccw:
		pts = [Vector3(1.0, 0, 4.2), Vector3(3.4, 0, 4.2), Vector3(3.4, 0, 5.9), Vector3(1.1, 0, 5.9), Vector3(1.0, 0, 4.2)]
	var p := lv.player
	p.spawn_at(pts[0], PI)
	await physics_frame
	await physics_frame
	for i in range(1, pts.size()):
		var from: Vector3 = pts[i - 1]
		var to: Vector3 = pts[i]
		var n := int(ceil(from.distance_to(to) / 0.25))
		for k in range(1, n + 1):
			var at := from.lerp(to, float(k) / float(n))
			p.global_position = Vector3(at.x, p.global_position.y, at.z)
			await physics_frame
			if not p.controls:
				return   # the story took over (the vent is noticed)
	await physics_frame
	await physics_frame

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
