extends SceneTree
## Room 302 opening whitebox end to end (levels/sandbox/room302_opening.tscn), headless, sped up:
## the counter (slip torn, cigarette lit), the cut to 302 (lamp off, the shot on the lamp, eyes
## shut), the one certain change (door → wall, the chain on the floor, one latch), the half slip
## read with the room frozen, then the way out: lamp, mirror, wedge, lamp off and eyes shut until
## the door is back, pin it, go out into north_corridor; plus the state graph of the room.
##   Godot --headless --path . -s res://tests/e2e/room302_opening_test.gd

const SCENE := "res://levels/sandbox/room302_opening.tscn"
const Graph := preload("res://gameplay/observation/ObservationStateGraph.gd")
const Sector := preload("res://world/observation/ObservedSector3D.gd")

var failed := 0
var s: Node3D
var lv: Room302OpeningLevel
var d: ObservationDirector
var eye := Transform3D.IDENTITY
var cams := {}

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func look(from: Vector3, at: Vector3) -> void:
	eye = Transform3D(Basis.looking_at(at - from, Vector3.UP), from)

func sim(seconds: float) -> void:
	for i in int(round(seconds / 0.1)):
		d.step(0.1)

func door() -> Node:
	return d.sector("room302_door")

func holders(sec: Node) -> PackedStringArray:
	return ObservationDirector.holder_names(sec.holders)

func wait_beat(b: String, limit := 30.0) -> bool:
	var t := 0.0
	while not lv.beats.has(b) and t < limit:
		await process_frame
		t += 1.0 / 60.0
	return lv.beats.has(b)

func run() -> void:
	root.size = Vector2i(1280, 720)
	s = (load(SCENE) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait(0.8)
	await physics_frame
	lv = s.get_node("Level") as Room302OpeningLevel
	d = lv.director
	d.sounds = false
	check(bool(lv.audit_report.get("ok", false)), "manifest audit passes")
	check(lv.phase == "lobby" and lv.beats.has("lobby"), "starts in the lobby")
	check(d.is_suspended(), "302 is frozen while the guest is downstairs")
	check(d.sectors.size() == 1, "one sector in the whole opening: the door (one certain change)")
	check(not d.allow_close_eyes, "no closing your eyes before the room")
	for dl in lv.level_manifest.dialogues:
		if str(dl.text_en).is_empty():
			check(false, "dialogue %s has English text" % dl.id)
	var mgr: Array = lv.level_manifest.dialogues.filter(func(x): return x.speaker != "")
	check(mgr.all(func(x): return x.speaker == "前台"), "the only speaker label is a role (no name before it is given)")
	lv.story_beat.connect(func(b): cams[b] = root.get_viewport().get_camera_3d().name if root.get_viewport().get_camera_3d() else "")

	# ── Acts 1–2, sped up ──
	lv.pace = 0.1
	Engine.time_scale = 3.0
	lv._on_level_action("check_in", {})
	check(lv.phase == "check_in" and not lv.player.controls, "check in: the counter takes over")
	check(await wait_beat("cigarette_lit", 10.0), "the slip is torn and a half lights the cigarette")
	check(cams.get("slip_torn", "") == "CounterCam", "the counter seen first person")
	check(not lv.root.get_node("Lobby/Counter/Slip/Burnt").visible and lv.root.get_node("Lobby/Counter/Ember").visible, "one half gone in the flame, the ember lit")
	check(await wait_beat("lamp_off", 10.0), "cut to 302: he lies down and the lamp goes off")
	check(cams.get("room302", "") == "SleepCam", "the walk upstairs is skipped: on the bed")
	check(not d.lamp("bedside_lamp").lit, "the bedside lamp is off: the room is dark")
	check(await wait_beat("eyes_closed", 10.0), "the shot rests on the lamp, then the eyes close")
	check(cams.get("eyes_closed", "") == "SleepCam", "still on the lamp when the lids come down")
	check(await wait_beat("door_gone", 10.0), "eyes shut, nothing holding it: the door goes")
	check(await wait_beat("settled", 6.0), "one latch: it is over")
	var order := ["check_in", "slip_torn", "cigarette_lit", "room302", "lamp_off", "eyes_closed", "door_gone", "settled"]
	var idx := order.map(func(b): return lv.beats.find(b))
	check(idx.all(func(x): return x >= 0) and idx == _sorted(idx), "beats in story order: %s" % str(lv.beats))
	check(await wait_beat("awake", 6.0), "awake")
	Engine.time_scale = 1.0
	await wait(0.2)

	# ── Act 3 ──
	check(door().variant_name() == "Wall", "the door is a wall")
	var wall := lv.root.get_node("Room302/Observation/Room302Door/Wall")
	check(wall.is_inside_tree() and wall.get_node("CoatHook") != null and wall.get_node("Doormat") != null and wall.get_node("FallenChain") != null,
		"what the door left: coat hook, doormat, the chain on the floor")
	check(not d.socket("room302_door_sill").is_inside_tree(), "the sill went with the door")
	check(lv.player.controls and lv.player.visible and lv.player.camera.current, "the room is the player's")
	check(d.allow_close_eyes and d.forced_eyes == -1 and not d.eyes_closed, "eyes open, the B key has them now")
	check(lv.unlocked_flags.get("slip_kept", false), "the half slip is on the cabinet to read")
	lv._on_level_action("read_slip", {})
	check(lv._slip_panel.visible and d.is_suspended(), "reading the half slip freezes the room")
	check(lv._slip_label.text.contains("coin or a wedge under the thr") and not lv._slip_label.text.contains("threshold"), "every rule lost its ending")
	lv.show_slip(false)
	check(not d.is_suspended(), "slip put down: the room runs again")

	# The test drives the eye from here.
	d.set_physics_process(false)
	d.eye_provider = func(): return eye
	var wake := lv.root.get_node("Room302/WakeSpot") as Node3D
	var eye_at := wake.global_position + Vector3(0, 1.6, 0)
	var door_c: Vector3 = door().global_transform * door().sample_offset
	look(eye_at, door_c)
	sim(0.5)
	await process_frame
	check(lv.beats.has("wall_seen") and "gaze" in holders(door()), "looked at in the street glow: the wall is seen")
	lv._on_level_action("obs_lamp:bedside_lamp", {})
	sim(0.5)
	check("light" in holders(door()) and door().hold_state == Sector.Hold.HELD, "the lamp on: the wall is held")
	look(eye_at, eye_at + Vector3(0, 0, 3))
	sim(40.0)
	check(door().variant_name() == "Wall", "held by the lamp, the wall stays, watched or not")

	# Lamp off, eyes shut (hold B): the door comes back.
	lv._on_level_action("obs_lamp:bedside_lamp", {})
	d.force_eyes(true)
	sim(4.0)
	check(door().variant_name() == "Door" and lv.beats.has("door_back"), "lamp off, eyes shut: the door is back")
	d.force_eyes(null)
	sim(0.5)

	# The mirror over the washstand shows it behind you.
	var spot := lv.root.get_node("Room302/MirrorSpot") as Node3D
	look(spot.global_position + Vector3(0, 1.6, 0), Vector3(1.4, 1.45, 5.47))
	sim(0.6)
	check(holders(door()) == PackedStringArray(["mirror-gaze"]), "from the mirror spot the door is watched over the glass only")

	# Going out unpinned is refused; the wedge from the window pins it.
	lv._on_level_action("room_exit", {})
	check(lv.phase == "awake", "not yet: nothing on the threshold")
	lv._on_level_action("obs_socket:window_wedge", {})
	check(d.carried.size() == 1 and d.carried[0] == "wedge", "the wedge pulled out of the window sash")
	lv._on_level_action("obs_socket:room302_door_sill", {})
	check(d.socket("room302_door_sill").pin_kind == "wedge" and lv.unlocked_flags.get("door_pinned", false), "wedge driven under the door")
	look(eye_at, eye_at + Vector3(0, 0, 3))
	d.force_eyes(true)
	sim(30.0)
	check(door().variant_name() == "Door" and holders(door()) == PackedStringArray(["pin"]), "pinned: dark, eyes shut, it stays a door")
	d.force_eyes(null)
	sim(0.5)

	# ── the state graph of 302 as the player has it now ──
	var report := Graph.analyse(Graph.model_of(d), func(st): return st.variants.room302_door == "Door" and st.pins.room302_door_sill != "")
	print("graph: ", report)
	check(report.ok and report.can_return and report.dead_count == 0, "302 can never lock itself: every state reaches a pinned door and the start (%d states)" % report.states)
	d.restore()
	check(door().variant_name() == "Door" and d.lamp("bedside_lamp").lit and d.socket("window_wedge").pin_kind == "wedge", "local reset: the room as it was before sleep")
	var graph_from_start := Graph.analyse(Graph.model_of(d), func(st): return st.variants.room302_door == "Door" and st.pins.room302_door_sill != "")
	check(graph_from_start.ok, "from the start too, no dead end")
	# Back to where the player had it, then out.
	lv._on_level_action("obs_socket:ashtray", {})
	lv._on_level_action("obs_socket:room302_door_sill", {})
	check(d.socket("room302_door_sill").pin_kind == "coin", "or the holed coin from the ashtray")

	lv.pace = 0.1
	lv._on_level_action("room_exit", {})
	check(await wait_beat("north_corridor", 6.0), "out into north_corridor")
	var arrive := lv.root.get_node("NorthCorridor/ArriveSpot") as Node3D
	check(lv.player.global_position.distance_to(arrive.global_position) < 0.4 and lv.unlocked_flags.get("north_corridor", false), "standing in north_corridor, 302 behind")

	print("\n%s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILURES", failed])
	quit(1 if failed > 0 else 0)

func _sorted(a: Array) -> Array:
	var b := a.duplicate()
	b.sort()
	return b
