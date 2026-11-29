extends SceneTree
## Rule / environment testbed end to end (levels/testbeds/rule_env_testbed.tscn), headless:
## manifest + environment audits, routes merged from the scene, and room by room the field,
## the player's rules and their consequences (prologue faint + reset), Hale's blind spots with
## a stoppable ≥ 3 s wind-up, and the physical axiom consequences.
##   Godot --headless --path . -s res://tests/e2e/rule_env_testbed_test.gd

const SCENE := "res://levels/testbeds/rule_env_testbed.tscn"

var failed := 0
var s: Node3D
var lv: Node
var v: Node3D

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func wait(t: float) -> void:
	await create_timer(t).timeout

## Stand at `from` looking at `target` and let the level judge a few ticks.
func place(from: Vector3, target: Vector3, settle := 0.5) -> void:
	v.look_from(from, target)
	await wait(settle)

func last() -> String:
	return str(lv.consequences[-1]) if not lv.consequences.is_empty() else ""

func count() -> int:
	return lv.consequences.size()

## Wait for the faint-and-reset fade to finish.
func recover() -> void:
	await wait(1.6)

func run() -> void:
	s = (load(SCENE) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await frames(10)
	lv = s.get_node("Level")
	v = s.get_node("Visitor")
	await wait(0.6)
	check(lv.audit_report.ok, "manifest audit passes (%s)" % str(lv.audit_report.get("errors", [])))
	check(lv.env_audit_report.ok and lv.env_audit_report.checked.size() >= 10, "environment audit F1–F8 + P5 passes (%s)" % str(lv.env_audit_report.errors))
	var route: Dictionary = lv.level_manifest.ai_routes[0]
	var mistakes: Array = route.waypoints.filter(func(w): return w.is_rule_mistake)
	check(route.actor_id == "hale" and mistakes.size() == 4 and mistakes.all(func(w): return float(w.foreshadow_sec) >= 3.0), "Hale's route comes from the scene: 4 blind-spot beats, each ≥ 3 s")
	check(lv.sys.graph.rooms.size() == 11, "11 rooms in the field's room graph")

	# 1 hall: g_eff 7.37 → 8.1 s; the open outside door blows: the lean is the draught, 04 stays quiet.
	var pend := s.get_node("Instruments/FoucaultPendulum")
	check(pend.get_pendulum_period_sec() == 8.1 and pend.drifting, "hall pendulum: 8.1 s and off centre")
	await place(Vector3(1.5, 0, 4.0), Vector3(-1, 1.6, 4.0))
	check(not lv.player_facts.room_no_draught and not lv.player_result.active.has("04"), "hall: a lean in a draught does not trigger 04")

	# 4 archive: still air, pocket → 04: douse + stand; turning the wick up breaks it.
	await place(Vector3(13.2, 0, 19.6), Vector3(14.5, 1.0, 20.5), 0.8)
	check(lv.player_facts.room_no_draught and (lv.player_facts.lantern_pale or lv.player_facts.lantern_leaning), "archive: still air and the lantern pales / leans")
	check(lv.player_result.active.has("04") and lv.player_result.instant.has("douse_lantern") and lv.player_result.move == "stand_adapt", "04 holds: douse at once, stay standing")
	var n := count()
	lv._on_level_action("wick_up", {})
	check(count() == n + 1 and last() == "04:faint_reset", "turning the wick up breaks 04 → prologue: faint (%s)" % last())
	await recover()
	check(v.global_position.distance_to(s.get_node("Anchors/PlayerSpawn").global_position) < 0.5 and lv.sys.clock_text() == "03:38", "…and wake at the start, 03:38")

	# 5 clock rooms: two stopped clocks in a row → 08; checking the watch breaks it.
	await place(Vector3(25, 0, 4), Vector3(25, 1.6, 0))
	await place(Vector3(25, 0, 12), Vector3(25, 1.6, 16))
	check(s.get_node("Instruments/Clock_A").stopped and s.get_node("Instruments/Clock_B").stopped and not s.get_node("Instruments/Clock_Duty").stopped, "clock rooms A / B stopped, duty room running")
	check(lv.player_facts.clocks_stopped_pair and lv.player_result.active.has("08") and lv.player_result.move == "retreat_clock_zone", "08 holds: stop exploring, back to running clocks")
	n = count()
	lv.check_watch()
	check(count() == n + 1 and last() == "08:faint_reset", "checking the watch there breaks 08")
	await recover()
	lv.check_watch()
	check(count() == n + 1, "outside the stopped rooms the watch may be checked")

	# Hale's blind spot 08: he reaches for his watch with a ≥ 3 s wind-up; Stop! prevents it.
	var hale := s.get_node("Hale")
	hale.global_position = Vector3(25, 0, 4)
	await wait(0.8)
	hale.global_position = Vector3(25, 0, 12)
	hale.state = hale.State.HOLD
	await wait(0.9)
	check(hale.staging_rule == "08" and hale.telegraph >= 3.0, "Hale walks into 08 (blind): wind-up %.1f s" % hale.telegraph)
	var orders: Array = hale.teammate_orders()
	check(orders.size() == 1 and orders[0].id == "stop" and orders[0].urgent, "his only order now is an urgent Stop! hotspot")
	var trust: int = hale.trust
	hale.on_teammate_order("stop", {})
	check(hale.staging_rule == "" and hale.trust == trust + 1, "Stop! during the wind-up prevents it (trust +1)")
	# Blind spot 04, not stopped: the consequence happens.
	hale.global_position = Vector3(13.2, 0, 19.6)
	hale.state = hale.State.HOLD
	await wait(1.0)
	check(hale.staging_rule == "04", "in the archive his pale lantern sets off 04 (blind)")
	var hn := count()
	await wait(hale.foreshadow + 1.2)
	check(count() > hn and lv.consequences.has("hale:04") and s.get_node("Environment/ArchivePocket")._boost > 0.0, "nobody stopped him: he turns the wick up, the pocket swells")
	await wait(3.2)
	# Park Hale so his own blind spots don't interleave with the player's checks below.
	hale.global_position = Vector3(33, 0, 4)
	hale.process_mode = Node.PROCESS_MODE_DISABLED

	# 6 glass gallery: the reflection lags → 06; keep looking and it is broken. Lowered gaze: fine.
	await place(Vector3(5, 0, 21.5), Vector3(5, 1.5, 23.9), 0.4)
	check(lv.player_facts.reflection_lag and lv.player_result.active.has("06") and lv.player_result.instant.has("lower_gaze"), "glass gallery: the reflection lags; 06 → lower gaze, leave")
	n = count()
	await wait(1.8)
	check(count() == n + 1 and last() == "06:faint_reset", "staring on at the glass breaks 06")
	await recover()
	lv.gaze_lowered = true
	await place(Vector3(5, 0, 21.5), Vector3(5, 1.5, 23.9), 2.0)
	check(count() == n + 1 and not lv.player_facts.reflection_lag, "with the gaze lowered the glass is not watched")
	lv.gaze_lowered = false

	# Boundary (axiom V / H2): looking out during the horn merges; the drawn shutter blocks it.
	var horn := s.get_node("Environment/SeaHorn")
	lv.sys.elapsed = fposmod(-horn.phase_offset, horn.period) + horn.telegraph_seconds + 0.5
	n = count()
	await place(Vector3(2.0, 0, 20), Vector3(-2, 1.6, 20), 0.9)
	check(count() == n + 1 and last() == "H2:boundary_merge", "looking out of the sea window while the horn sounds pulls the sides together (%s)" % last())
	await recover()
	s.get_node("Movers/SeaShutter").open()
	await wait(1.0)
	lv.sys.elapsed = fposmod(-horn.phase_offset, horn.period) + horn.telegraph_seconds + 0.5
	n = count()
	await place(Vector3(2.0, 0, 20), Vector3(-2, 1.6, 20), 0.9)
	check(count() == n, "with the shutter drawn the view is blocked: nothing happens")
	s.get_node("Movers/SeaShutter").close()

	# 2 wet corridor: the tide rises past the standing mouth → inhalation.
	await place(Vector3(5, 0, 12), Vector3(5, 1.6, 15))
	s.get_node("Environment/WetTide").begin_rise(0.05)
	lv.sys.elapsed += 2.0
	await wait(0.4)
	check(lv.player_facts.mist_above_shoes and lv.player_result.move == "go_high", "wet corridor: mist above the shoes → 01: go to high ground")
	lv.sys.elapsed += 40.0
	n = count()
	await wait(3.6)
	check(count() >= n + 1 and lv.consequences.slice(n).has("01:inhalation"), "the layer over the standing mouth: inhalation (axiom III)")
	await recover()

	# 4 archive door: shut by hand, the custodian's wake springs it, going through breaks 07.
	var door := s.get_node("Movers/ArchiveDoor")
	var latch := door.get_node("Latch")
	door.open()
	await wait(1.0)
	latch.shut_by_hand()
	await wait(1.0)
	s.get_node("Environment/CustodianDoorway").active = true
	lv.sys.refresh()
	var waited := 0.0
	while not latch.sprung and waited < 16.0:
		await wait(0.5)
		waited += 0.5
	check(latch.sprung and door.is_open, "the custodian passes: the latch you shut springs open (%.1f s)" % waited)
	s.get_node("Environment/CustodianDoorway").active = false
	await place(Vector3(15, 0, 14.8), Vector3(15, 1.6, 18))
	check(lv.player_facts.door_reopened and lv.player_result.active.has("07") and lv.player_result.move == "detour", "07 holds: take another way")
	n = count()
	v.look_from(Vector3(15, 0, 17.0), Vector3(15, 1.45, 18.2))
	await wait(0.4)
	check(lv._entity_custodian != null and lv._entity_custodian.entity_revealed() and count() == n, "07: crossing reopened door reveals motionless unconverged entity (no instant blackout)")
	await wait(3.0)
	check(count() == n + 1 and last() == "07:faint_reset", "07: staring continuously >= 2.8 s triggers cognitive overload")
	await recover()

	# 6 anomaly zone: H4 cavity / replacement, H6 chime.
	var slot_chest := s.get_node("Props/Slot_Chest")
	var spare := s.get_node("Props/Spare_Crate")
	var slot_pos: Vector3 = slot_chest.global_position
	lv._on_level_action("take:" + str(spare.get_path()), {})
	await place(Vector3(25, 0, 19.5), slot_pos)
	lv._put_down(Vector3(28, 0, 17))  # set the spare down inside the zone first
	lv._on_level_action("take:" + str(slot_chest.get_path()), {})
	check(lv.carrying == slot_chest and lv.carrying_from_anomaly, "you pick up the chest from the unanchored zone")
	await wait(0.6)
	var az := s.get_node("Environment/AnomalyZone")
	check(not az.open_cavities().is_empty(), "its slot opens a cavity (air warps, things are drawn in)")
	spare.global_position = slot_pos
	await wait(0.6)
	check(az.open_cavities().is_empty(), "a same-class replacement in the slot settles it (H4)")
	n = count()
	spare.set_meta(&"carried", true)
	await wait(az.cavity_grace + 0.8)
	check(count() >= n + 1 and lv.consequences.slice(n).has("H4:cavity_collapse"), "left empty: the zone collapses inward")
	spare.remove_meta(&"carried")
	lv._put_down(Vector3(26, 0, 18))
	await recover()
	az.collapsed = false
	var crate := s.get_node("Props/Partition0")
	var before: Vector3 = crate.global_position
	await place(Vector3(25, 0, 23.4), Vector3(25, 1.6, 20))
	n = count()
	lv.sys.ring_chime()
	await wait(0.3)
	check(count() == n and crate.global_position.distance_to(before) > 0.5, "the chime rearranges the zone; braced on the bearing wall you stay (H6)")
	await place(Vector3(25, 0, 20), Vector3(25, 1.6, 23))
	lv.sys.ring_chime()
	await wait(0.3)
	check(count() == n + 1 and last() == "H6:rearranged", "standing free in the zone at the chime: rearranged")
	await recover()

	# 7 loop corridor (03).
	s.get_node("Environment/LoopCorridor").active = true
	await place(Vector3(32, 0, 21.0), Vector3(32, 1.6, 26))
	check(lv.player_facts.corridor_repeated and lv.player_result.active.has("03") and lv.player_result.move == "retreat_numbered", "the same stretch again: 03 → back to the numbered passage")
	n = count()
	v.global_position = Vector3(32, 0, 21.0)
	await wait(0.5)
	check(count() == n + 1 and last() == "03:faint_reset", "walking on into the loop again breaks 03")
	await recover()

	# Main phase: the written consequence instead of the faint cap.
	lv.toggle_phase()
	await place(Vector3(25, 0, 4), Vector3(25, 1.6, 0))
	await place(Vector3(25, 0, 12), Vector3(25, 1.6, 16))
	lv.check_watch()
	check(last() == "08:memory_lock" and lv.sys.is_lethal(), "main phase: breaking 08 locks the sense of time (written consequence)")
	await recover()
	# Verify EnvAnchorZone3D rearrangement produces 3 distinct positions (no in-place overwrite overlap bug).
	var p0: Vector3 = s.get_node("Props/Partition0").global_position
	var p1: Vector3 = s.get_node("Props/Partition1").global_position
	var p2: Vector3 = s.get_node("Props/Partition2").global_position
	check(p0.distance_to(p1) > 1.0 and p1.distance_to(p2) > 1.0 and p0.distance_to(p2) > 1.0, "H6 rearrangement keeps all 3 partitions at distinct positions (no overlap)")

	# Rule 03 retreat reset: stepping back to duty room clears corridor_repeated.
	s.get_node("Environment/LoopCorridor").active = true
	await place(Vector3(32, 0, 21.0), Vector3(32, 1.6, 26))
	check(lv.player_facts.corridor_repeated, "03: loop triggered")
	await place(Vector3(33, 0, 4.0), Vector3(33, 1.6, 0.0))
	check(not lv.player_facts.corridor_repeated, "03: retreating to duty room clears loop state")
	s.get_node("Environment/LoopCorridor").active = false

	# H3 reversible ink-bleed window: analyze in anomaly zone, close_notes recovers cleanly.
	await place(Vector3(23, 0, 19), Vector3(21.6, 1.2, 17.0))
	lv._on_level_action("analyze", {})
	await wait(0.6)
	check(lv.analysis_left > 0.0 and lv.analysis_left < lv.ANALYSIS_WINDOW, "H3: reversible ink-bleed warning active")
	lv._on_level_action("close_notes", {})
	await wait(0.2)
	check(lv.analysis_left < 0.0, "H3: closing notebook recovers cleanly without penalty")

	# H5 pickable drift bottle: pushing with brass rule resolves safely.
	lv._on_level_action("drift_push", {})
	check(lv._drift_pushed and not s.get_node("Props/DriftBottle").visible, "H5: pushing drift bottle aside resolves safely")

	# Hale real doorway pathfinding: hall (4.5, 0, 4) -> c1 (14.5, 0, 4) through V10_Hall_C1 door at (10, 0, 4).
	hale.process_mode = Node.PROCESS_MODE_INHERIT
	hale.global_position = Vector3(4.5, 0, 4.0)
	var path: Array[Vector3] = hale._compute_room_path(Vector3(4.5, 0, 4.0), Vector3(14.5, 0, 4.0))
	check(path.size() >= 3 and path.any(func(pt): return absf(pt.x - 10.0) < 0.8 and absf(pt.z - 4.0) < 0.8), "Hale room-graph BFS routes through the V10 doorway instead of straight into walls")

	check(hale.teammate_orders().any(func(o): return o.id == "patrol"), "Hale offers to walk his authored route")
	print("consequences: ", lv.consequences)
	print("rule_env_testbed_test: %d failed" % failed)
	quit(1 if failed > 0 else 0)
