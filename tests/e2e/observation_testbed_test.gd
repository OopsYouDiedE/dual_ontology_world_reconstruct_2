extends SceneTree
## Observation-hold testbed end to end (levels/sandbox/test_observation/test_observation.tscn), headless: the
## truth table of the four holders (pin / light / gaze / mirror), the drift and its one-change-
## per-look rule, closing the eyes and the "settled" latch, the frozen blueprint, the doorway
## nobody is walled into, loose things set down instead of swallowed, local reset, and the
## exhaustive state graph (no dead end, always a way back). Spec: docs/design/observation-hold.md.
##   Godot --headless --path . -s res://tests/e2e/observation_testbed_test.gd

const SCENE := "res://levels/sandbox/test_observation/test_observation.tscn"
const Graph := preload("res://gameplay/observation/ObservationStateGraph.gd")
const Sector := preload("res://world/observation/ObservedSector3D.gd")

var failed := 0
var s: Node3D
var lv: ObservationTestbedLevel
var d: ObservationDirector
var eye := Transform3D.IDENTITY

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

## Advance the judging by `seconds` in 0.1 s steps.
func sim(seconds: float) -> void:
	for i in int(round(seconds / 0.1)):
		d.step(0.1)

func door() -> Node:
	return d.sector("testbed_door")

func chair() -> Node:
	return d.sector("dark_chair")

func holders(sec: Node) -> PackedStringArray:
	return ObservationDirector.holder_names(sec.holders)

func run() -> void:
	root.size = Vector2i(1280, 720)
	s = (load(SCENE) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait(0.8)
	await physics_frame
	lv = s.get_node("Level") as ObservationTestbedLevel
	d = lv.director
	check(bool(lv.audit_report.get("ok", false)), "manifest audit passes")
	check(d != null and d.scope == lv.root, "director authored in the scene and bound to the room")
	# Tests drive the judging step by step from a known eye.
	d.set_physics_process(false)
	lv.world_rules.set_physics_process(false)
	d.eye_provider = func(): return eye
	d.sounds = false
	check(d.sectors.size() == 2 and d.lamps.size() == 3 and d.mirrors.size() == 1 and d.sockets.size() == 3,
		"bind found 2 sectors, 3 lamps, 1 mirror, 3 sockets (incl. the sill inside the door shape)")
	check(InputMap.has_action(&"close_eyes"), "close-eyes action registered (hold B)")
	check(lv.ui_layer.get_node_or_null("EyelidVeil") != null, "eyelid veil mounted under the level UI")
	var start := d.capture()

	# ── light: the desk lamp holds the door ──
	look(Vector3(5, 1.6, 4), Vector3(5, 1.6, 8))   # back to the door
	sim(1.0)
	check(door().hold_state == Sector.Hold.HELD and "light" in holders(door()), "lit desk lamp holds the door (2.8 m, in hold range)")
	sim(40.0)
	check(door().variant_name() == "Door", "held door stays a door, unwatched, 40 s")

	# ── gaze: lamp off, the work light only lets you see ──
	lv._route_level_action("obs_lamp:desk_lamp", {})
	check(not d.lamp("desk_lamp").lit, "E on the desk lamp switches it off")
	check(str(d.lamp("desk_lamp").get_node("Switch").verb_en) == "Turn it on", "lamp switch verb follows the state")
	look(Vector3(5, 1.6, 4), Vector3(5, 1.05, 0.1))
	sim(1.0)
	check(door().hold_state == Sector.Hold.WATCHED and "gaze" in holders(door()), "watched in the work light's glow: frozen, not held")
	sim(40.0)
	check(door().variant_name() == "Door" and door().instability == 0.0, "watched door does not drift")

	# ── drift: back to it ──
	look(Vector3(5, 1.6, 4), Vector3(5, 1.6, 8))
	sim(0.3)
	check("gaze" in holders(door()), "gaze grace: a glance away keeps it for 0.4 s")
	sim(0.4)
	check(door().hold_state == Sector.Hold.DRIFT, "unheld and unwatched: drifting")
	sim(7.0)
	check(door().stage >= 1 and door().variant_name() == "Door", "past T1 it creeps but is still a door")
	sim(14.0)
	check(door().variant_name() == "Wall", "after its drift time the door is a wall")
	check(d.socket("testbed_door_sill").is_inside_tree() == false, "the sill (and its socket) left with the door shape")
	check(lv.root.get_node("Observation/TestbedDoor/Wall/Plaster") != null, "wall shape carries its own collider")
	sim(60.0)
	check(door().variant_name() == "Wall" and door().spent, "one change per look: unseen, it waits as a wall")
	look(Vector3(5, 1.6, 4), Vector3(5, 1.05, 0.1))
	sim(0.5)
	check(not door().spent, "seen again, it may change again")
	look(Vector3(5, 1.6, 4), Vector3(5, 1.6, 8))
	sim(22.0)
	check(door().variant_name() == "Door", "unwatched again: the wall becomes the door again")

	# ── the dark: gaze needs light (the chair changed long ago and, unseen, waits: start over) ──
	d.restore()
	lv._route_level_action("obs_lamp:desk_lamp", {})
	look(Vector3(7, 1.6, 4.5), Vector3(9, 0.5, 7))
	var before: String = chair().variant_name()
	sim(1.0)
	check(chair().light_grade == 0 and chair().hold_state == Sector.Hold.DRIFT, "chair in the dark: stared at, still drifting")
	sim(7.0)
	check(chair().variant_name() != before, "the chair moved under your eyes, in the dark")

	# ── mirror: gaze over the glass ──
	d.restore()
	lv._route_level_action("obs_lamp:desk_lamp", {})
	look(Vector3(5, 1.6, 4), Vector3(9.88, 1.35, 2.0))
	sim(1.0)
	check(holders(door()) == PackedStringArray(["mirror-gaze"]), "door seen in the mirror behind you: watched by mirror only")
	sim(30.0)
	check(door().variant_name() == "Door", "mirror gaze keeps it still")
	d.mirror("east_mirror").fogged = true
	sim(1.0)
	check(door().hold_state == Sector.Hold.DRIFT, "fogged mirror relays nothing")
	d.mirror("east_mirror").fogged = false

	# ── mirror: light round the corner ──
	look(Vector3(5, 1.6, 4), Vector3(5, 1.6, 8))
	lv._route_level_action("obs_lamp:beam_lamp", {})
	sim(1.0)
	check("mirror-light" in holders(door()) and not "light" in holders(door()), "beam lamp folded over the mirror holds the door")
	lv._route_level_action("obs_mirror:east_mirror:right", {})
	sim(1.0)
	check(d.mirror("east_mirror").turn_deg == 15.0 and not "mirror-light" in holders(door()), "turn the mirror 15°: the fold misses the door")
	lv._route_level_action("obs_mirror:east_mirror:left", {})
	lv._route_level_action("obs_lamp:beam_lamp", {})

	# ── pins: coin through the dark, eyes shut ──
	d.restore()
	lv._route_level_action("obs_lamp:desk_lamp", {})
	lv._route_level_action("obs_socket:tray", {})
	check(d.carried.size() == 1 and d.carried[0] == "coin" and d.socket("tray").pin_kind == "", "took the coin from the tray")
	check(str(d.socket("testbed_door_sill").get_node("Interactable").verb_en) == "Set the coin here", "the sill offers the coin")
	lv._route_level_action("obs_socket:testbed_door_sill", {})
	check(d.socket("testbed_door_sill").pin_kind == "coin" and not d.room_unpinned(), "coin set on the sill: the room is pinned")
	check(d.facts().room_unanchored == false, "rule fact room_unanchored follows the pin")
	var settled := [0]
	d.settled.connect(func(): settled[0] += 1)
	d.force_eyes(true)
	sim(0.5)
	check(d.eyes_closed and is_equal_approx(lv.ui_layer.get_node("EyelidVeil").amount, 1.0), "forced shut: eyes closed, lids down")
	sim(30.0)
	check(door().variant_name() == "Door" and holders(door()) == PackedStringArray(["pin"]), "pinned: dark, eyes shut, 30 s, still a door")
	check(settled[0] == 1, "eyes shut: the chair rearranged once, then one latch (settled)")
	d.force_eyes(false)
	sim(0.5)
	check(not d.eyes_closed, "eyes open again")
	lv._route_level_action("obs_socket:testbed_door_sill", {})
	check(d.carried.size() == 1 and d.room_unpinned(), "coin taken back: pins are never used up")

	# ── frozen while the blueprint is open ──
	d.restore()
	lv._route_level_action("obs_lamp:desk_lamp", {})
	look(Vector3(5, 1.6, 4), Vector3(5, 1.6, 8))
	lv.set_blueprint_inspector_visible(true)
	sim(60.0)
	check(d.is_suspended() and door().instability == 0.0 and door().variant_name() == "Door", "F2 blueprint open: nothing drifts")
	check(not d.switch_lamp("desk_lamp"), "no hands on the room while frozen")
	lv.set_blueprint_inspector_visible(false)
	check(not d.is_suspended(), "blueprint closed: judging resumes")

	# ── the doorway: nobody is walled in ──
	var player := lv.player
	player.global_position = Vector3(5, 0.0, 0.15)
	sim(40.0)
	check(door().variant_name() == "Door" and door().instability > 0.99, "player in the doorway: the change waits at the brink")
	player.global_position = Vector3(5, 0.0, 6.5)
	sim(0.2)
	check(door().variant_name() == "Wall", "player out of the doorway: it changes")

	# ── loose things are set down, not swallowed ──
	d.restore()
	lv._route_level_action("obs_lamp:desk_lamp", {})
	var case_node := lv.root.get_node("Observation/Suitcase") as Node3D
	case_node.global_position = Vector3(5.1, 0.19, 0.05)
	door().flip()
	check(door().variant_name() == "Wall", "flip: wall")
	check(case_node.global_position.distance_to(lv.root.get_node("Observation/DoorEvict").global_position) < 0.01,
		"the suitcase in the doorway is set down beside it, not walled in")

	# ── local reset ──
	lv._route_level_action("obs_reset", {})
	check(d.capture() == start, "the bell puts the room back exactly as it began")

	# ── the state graph ──
	var model := Graph.model_of(d)
	var report := Graph.analyse(model, func(st): return st.variants.testbed_door == "Door")
	print("graph: ", report)
	check(report.ok, "every reachable state can still get the door back (no dead end)")
	check(report.can_return, "every reachable state can return to the start")
	check(not report.truncated and report.states > 8, "graph searched exhaustively (%d states)" % report.states)
	var lamp_model: Dictionary = model.lamps.filter(func(l): return l.id == "desk_lamp")[0]
	check((lamp_model.holds as PackedInt32Array).size() == 1, "graph sees the desk lamp holding exactly the door")

	print("\n%s (%d failed)" % ["ALL PASS" if failed == 0 else "FAILURES", failed])
	quit(1 if failed > 0 else 0)
