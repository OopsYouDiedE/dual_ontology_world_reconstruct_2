extends SceneTree
## Rule / environment testbed end to end (levels/sandbox/test_rule_env/test_rule_env.tscn), headless:
## manifest + environment audits, routes merged from the scene, and room by room the field,
## the player's rules and what their breaking does to the WORLD (each consequence plays a staging
## in the scene's own nodes: lamps, lanterns, door and bolt, custodian, tide, clocks, glass …;
## asserted on those nodes at the staging's peak and after the reset), Hale's blind spots with a
## stoppable ≥ 3 s wind-up, his collapse / walk back, his patrol, and the physical consequences.
##   Godot --headless --path . -s res://tests/e2e/rule_env_testbed_test.gd

const SCENE := "res://levels/sandbox/test_rule_env/test_rule_env.tscn"
const HALE_HOME := Vector3(4.5, 0, 2.0)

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

## Wait until the level has recorded one more consequence than `n` (the staging has begun).
func happened(n: int, limit := 8.0) -> bool:
	var t := 0.0
	while count() <= n and t < limit:
		await wait(0.05)
		t += 0.05
	return count() > n

## Wait until the staging is at its fullest (all that was changed in the world is changed).
func peak() -> bool:
	var t := 0.0
	while lv.stage_phase != "peaked" and t < 10.0:
		await wait(0.03)
		t += 0.03
	return lv.stage_phase == "peaked"

## Wait for the faint-and-reset fade to finish (the reset has put the world back by then).
func recover() -> void:
	var t := 0.0
	while lv.fainting and t < 14.0:
		await wait(0.05)
		t += 0.05
	await wait(0.15)

func woke_at_start() -> bool:
	return v.global_position.distance_to(s.get_node("Anchors/PlayerSpawn").global_position) < 0.5 and lv.sys.clock_text() == "03:38"

func lamp(lamp_name: String) -> OmniLight3D:
	return s.get_node("Lamps/" + lamp_name) as OmniLight3D

func hour_gap(a: float, b: float) -> float:
	return absf(fposmod(a - b + 720.0, 1440.0) - 720.0)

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
	# Hotspots are scene nodes (authored by the builder), not attached at run time.
	check(s.get_node("Movers/ArchiveDoor/Interactable").get_child_count() == 2 and s.get_node("Instruments/ArchiveLantern/Interactable").get_child_count() == 2
		and s.get_node("Notes/Note_6/Interactable").get_child_count() == 3 and s.get_node("Props/Slot_Chest/Interactable").action_id == "take",
		"door, lantern, readings and the volume items carry authored hotspots")

	# 1 hall: g_eff 7.37 → 8.1 s; the open outside door blows: the lean is the draught, 04 stays quiet.
	var pend := s.get_node("Instruments/FoucaultPendulum")
	check(pend.get_pendulum_period_sec() == 8.1 and pend.drifting, "hall pendulum: 8.1 s and off centre")
	await place(Vector3(1.5, 0, 4.0), Vector3(-1, 1.6, 4.0))
	check(not lv.player_facts.room_no_draught and not lv.player_result.active.has("04"), "hall: a lean in a draught does not trigger 04")
	# Timing the pendulum: the hall clock shows the watch's time in red; the pendulum's glow pulses.
	var hall_clock := s.get_node("Instruments/Clock_Hall")
	lv._on_level_action("time_pendulum", {})
	await wait(0.2)
	check(hall_clock.comparing and absf(hall_clock.reference_minutes() - lv.sys.clock_minutes()) < 0.5, "timing the pendulum: the hall clock's red hands read the watch (%.1f)" % hall_clock.reference_minutes())

	# 4 archive: still air, pocket → 04: douse + stand; turning the wick up breaks it.
	await place(Vector3(13.2, 0, 19.6), Vector3(14.5, 1.0, 20.5), 0.8)
	check(lv.player_facts.room_no_draught and (lv.player_facts.lantern_pale or lv.player_facts.lantern_leaning), "archive: still air and the lantern pales / leans")
	check(lv.player_result.active.has("04") and lv.player_result.instant.has("douse_lantern") and lv.player_result.move == "stand_adapt", "04 holds: douse at once, stay standing")
	var arch := s.get_node("Instruments/ArchiveLantern")
	var pocket := s.get_node("Environment/ArchivePocket")
	var haze := s.get_node("Stage/PocketHaze")
	var archive_lamp := lamp("Lamp_Archive")
	var lamp0 := archive_lamp.light_energy
	var n := count()
	lv._on_level_action("wick_up", {})
	check(count() == n + 1 and last() == "04:faint_reset", "turning the wick up breaks 04 → prologue: faint (%s)" % last())
	check(await peak() and lv.stage_kind == "layer_stirred", "04 plays 'layer_stirred' (%s)" % lv.stage_kind)
	check(not arch.lit and not lv.lantern.lit and arch.flame_energy() == 0.0, "04 staging: the table lantern and yours have thrashed and gone out")
	check(archive_lamp.light_energy < lamp0 * 0.1, "04 staging: the room lamp is dark (%.2f of %.2f)" % [archive_lamp.light_energy, lamp0])
	check(haze.visible and haze.scale.x >= 1.7 and pocket.boost() >= 1.0, "04 staging: the pocket swells into view (haze %.2f, boost %.2f)" % [haze.scale.x, pocket.boost()])
	await recover()
	check(woke_at_start(), "…and wake at the start, 03:38")
	check(arch.lit and lv.lantern.lit and absf(archive_lamp.light_energy - lamp0) < 0.01 and not haze.visible and pocket.boost() < 0.01, "reset puts the flames, lamp, haze and pocket back")

	# 5 clock rooms: two stopped clocks in a row → 08; checking the watch breaks it.
	await place(Vector3(25, 0, 4), Vector3(25, 1.6, 0))
	await place(Vector3(25, 0, 12), Vector3(25, 1.6, 16))
	var clock_a := s.get_node("Instruments/Clock_A")
	var clock_b := s.get_node("Instruments/Clock_B")
	check(clock_a.stopped and clock_b.stopped and not s.get_node("Instruments/Clock_Duty").stopped, "clock rooms A / B stopped, duty room running")
	check(lv.player_facts.clocks_stopped_pair and lv.player_result.active.has("08") and lv.player_result.move == "retreat_clock_zone", "08 holds: stop exploring, back to running clocks")
	n = count()
	lv.check_watch()
	check(count() == n + 1 and last() == "08:faint_reset", "checking the watch there breaks 08")
	check(await peak() and lv.stage_kind == "memory_lock", "08 plays 'memory_lock' (%s)" % lv.stage_kind)
	check(clock_a.locked and clock_b.locked and clock_a.spun >= 4.0 and hour_gap(clock_b.reading, lv.sys.clock_minutes()) > 30.0, "08 staging: the clocks whirled (%.1f turns) and lock on a wrong time (%s vs tower %s)" % [clock_b.spun, clock_b.reading_text(), lv.sys.clock_text()])
	await recover()
	check(woke_at_start() and not clock_a.locked and not clock_b.locked, "…the clocks follow the field again after the reset")
	lv.check_watch()
	check(count() == n + 1, "outside the stopped rooms the watch may be checked")
	await wait(0.2)
	check(hall_clock.comparing and absf(hall_clock.reference_minutes() - lv.sys.clock_minutes()) < 0.5, "…and the nearest clock shows the watch's time in red hands")

	# Hale's blind spot 08: he reaches for his watch with a ≥ 3 s wind-up; Stop! prevents it.
	var hale := s.get_node("Hale")
	hale.global_position = Vector3(25, 0, 4)
	await wait(0.8)
	hale.global_position = Vector3(25, 0, 12)
	hale.state = hale.State.HOLD
	await wait(0.9)
	check(hale.staging_rule == "08" and hale.telegraph >= 3.0, "Hale walks into 08 (blind): wind-up %.1f s" % hale.telegraph)
	var focus = lv.actor_focus(hale, "08")
	check(focus is Vector3 and (focus as Vector3).distance_to(clock_b.global_position) < 0.01, "his wind-up looks at the nearest stopped clock")
	var orders: Array = hale.teammate_orders()
	check(orders.size() == 1 and orders[0].id == "stop" and orders[0].urgent, "his only order now is an urgent Stop! hotspot")
	var trust: int = hale.trust
	hale.on_teammate_order("stop", {})
	check(hale.staging_rule == "" and hale.trust == trust + 1, "Stop! during the wind-up prevents it (trust +1)")
	# Blind spot 04, not stopped: the consequence happens where he stands, then he falls.
	hale.global_position = Vector3(13.2, 0, 19.6)
	hale.state = hale.State.HOLD
	await wait(1.0)
	check(hale.staging_rule == "04", "in the archive his pale lantern sets off 04 (blind)")
	var hn := count()
	var hale_recovered := [false]
	lv.actor_stage_ended.connect(func(): hale_recovered[0] = true)
	await wait(hale.foreshadow + 1.2)
	check(count() > hn and lv.consequences.has("hale:04") and pocket._boost > 0.0, "nobody stopped him: he turns the wick up, the pocket swells")
	await wait(1.0)
	check(hale.is_down and hale.state == hale.State.DOWN, "…and he is taken down where he stood (no teleport): %s" % str(hale.global_position))
	var fell_at: Vector3 = hale.global_position
	await wait(2.0)
	check(not arch.lit and lv.actor_stage_kind == "layer_stirred" and archive_lamp.light_energy < lamp0 * 0.1 and haze.visible, "Hale's 04 plays where he is: lantern out, room dark, pocket visible")
	var waited := 0.0
	while not hale_recovered[0] and waited < 60.0:
		await wait(0.25)
		waited += 0.25
	check(hale_recovered[0] and not hale.is_down and hale.state == hale.State.HOLD and hale.global_position.distance_to(HALE_HOME) < 1.2 and hale.global_position.distance_to(fell_at) > 5.0,
		"he got up and walked himself back to the hall (%.1f s, now %s)" % [waited, str(hale.global_position)])
	check(arch.lit and absf(archive_lamp.light_energy - lamp0) < 0.01 and not haze.visible, "…and the room is back as he reaches it")
	# Park Hale so his own blind spots don't interleave with the player's checks below.
	hale.global_position = Vector3(33, 0, 4)
	hale.process_mode = Node.PROCESS_MODE_DISABLED

	# 6 glass gallery: the reflection lags → 06; keep looking and it is broken. Lowered gaze: fine.
	await place(Vector3(5, 0, 21.5), Vector3(5, 1.5, 23.9), 0.4)
	check(lv.player_facts.reflection_lag and lv.player_result.active.has("06") and lv.player_result.instant.has("lower_gaze"), "glass gallery: the reflection lags; 06 → lower gaze, leave")
	var pane := s.get_node("Instruments/InnerGlass")
	var gap0: float = absf((v.global_position - pane.global_position).dot(pane.global_basis.z))
	var glass_lamp := lamp("Lamp_Glass")
	var glass_lamp0 := glass_lamp.light_energy
	n = count()
	check(await happened(n) and last() == "06:faint_reset", "staring on at the glass breaks 06")
	check(await peak() and lv.stage_kind == "cognitive_overload", "06 plays 'cognitive_overload' in the glass")
	check(gap0 > 1.5 and pane.lunge_amount() > 0.95 and pane.double_gap() < 0.8, "06 staging: the figure in the glass caught up from your %.1f m to %.2f m of the pane" % [gap0, pane.double_gap()])
	check(glass_lamp.light_energy < glass_lamp0 * 0.5, "06 staging: the gallery lamp gutters (%.2f of %.2f)" % [glass_lamp.light_energy, glass_lamp0])
	await recover()
	check(pane.lunge_amount() == 0.0 and absf(glass_lamp.light_energy - glass_lamp0) < 0.01 and woke_at_start(), "reset: the figure is back where it lags, the lamp steady")
	lv.gaze_lowered = true
	await place(Vector3(5, 0, 21.5), Vector3(5, 1.5, 23.9), 2.0)
	check(count() == n + 1 and not lv.player_facts.reflection_lag, "with the gaze lowered the glass is not watched")
	lv.gaze_lowered = false

	# Boundary (axiom V / H2): looking out during the horn merges; the drawn shutter blocks it.
	var horn := s.get_node("Environment/SeaHorn")
	var sea_light := s.get_node("Stage/SeaLight")
	lv.sys.elapsed = fposmod(-horn.phase_offset, horn.period) + horn.telegraph_seconds + 0.5
	n = count()
	v.look_from(Vector3(2.0, 0, 20), Vector3(-2, 1.6, 20))
	check(await happened(n) and last() == "H2:boundary_merge", "looking out of the sea window while the horn sounds pulls the sides together (%s)" % last())
	check(await peak(), "H2 staging reaches its peak")
	var s_win: EnvSample = lv.sys.sample(v.global_position + Vector3(0, 1.6, 0))
	check(sea_light.light_energy >= 8.0 and horn.forced and s_win.boundary_pressure >= 0.5, "H2 staging: the far side's light floods in (%.1f), the horn holds (pressure %.2f)" % [sea_light.light_energy, s_win.boundary_pressure])
	await recover()
	check(sea_light.light_energy == 0.0 and not horn.forced, "reset: the window is dark again")
	s.get_node("Movers/SeaShutter").open()
	await wait(1.0)
	lv.sys.elapsed = fposmod(-horn.phase_offset, horn.period) + horn.telegraph_seconds + 0.5
	n = count()
	await place(Vector3(2.0, 0, 20), Vector3(-2, 1.6, 20), 0.9)
	check(count() == n, "with the shutter drawn the view is blocked: nothing happens")
	s.get_node("Movers/SeaShutter").close()

	# 2 wet corridor: the tide rises past the standing mouth → inhalation.
	var tide := s.get_node("Environment/WetTide")
	await place(Vector3(5, 0, 12), Vector3(5, 1.6, 15))
	tide.begin_rise(0.05)
	lv.sys.elapsed += 2.0
	await wait(0.4)
	check(lv.player_facts.mist_above_shoes and lv.player_result.move == "go_high", "wet corridor: mist above the shoes → 01: go to high ground")
	lv.sys.elapsed += 40.0
	n = count()
	check(await happened(n) and lv.consequences.slice(n).has("01:inhalation"), "the layer over the standing mouth: inhalation (axiom III)")
	check(await peak() and lv.stage_kind == "inhalation", "01 plays 'inhalation'")
	var head_h: float = lv.sys.sample(v.global_position + Vector3(0, 0.05, 0)).tide_height
	check(head_h >= 1.9 and tide.env_tide_height(lv.sys.elapsed) >= 2.2, "01 staging: the layer closes over your head (%.2f m, a 1.75 m figure)" % head_h)
	await recover()
	check(woke_at_start() and lv.sys.sample(Vector3(5, 0.05, 12)).tide_height < 0.2, "reset: the floor layer is back to a skin of mist (%.2f)" % lv.sys.sample(Vector3(5, 0.05, 12)).tide_height)

	# 2 wet corridor shadow (05): the custodian walks ahead of the lamp; turning to it breaks 05.
	var cw := s.get_node("Environment/CustodianWet")
	var e0: float = lv.sys.elapsed
	var cp: Vector3 = cw.position_at(e0 + 0.6)
	var heading: Vector3 = cw.position_at(e0 + 1.6) - cp
	heading.y = 0.0
	heading = heading.normalized()
	v.look_from(cp + heading * 1.7, cp + Vector3(0, 1.2, 0))
	await wait(0.5)
	check(lv.player_facts.extra_shadow and lv.player_result.active.has("05") and lv.player_result.forbid.has("look_toward_shadow"), "wet corridor: an unowned shadow ahead; 05 forbids turning to it")
	var d_before: float = cw.position_at(lv.sys.elapsed).distance_to(v.global_position)
	n = count()
	check(await happened(n) and last() == "05:faint_reset", "turning to the shadow breaks 05 (%s)" % last())
	check(await peak() and lv.stage_kind == "cognitive_overload", "05 plays 'cognitive_overload' with the custodian")
	var d_peak: float = cw.position_at(lv.sys.elapsed).distance_to(lv.stage_point)
	check(cw.approaching() and d_peak <= 0.8 and d_before - d_peak >= 0.4, "05 staging: the custodian left its route and walked up to you (%.1f m → %.2f m)" % [d_before, d_peak])
	await recover()
	check(not cw.approaching() and cw.active, "reset: the custodian is back on its route")

	# 4 archive door: shut by hand, the custodian's wake springs it, going through breaks 07.
	var door := s.get_node("Movers/ArchiveDoor")
	var latch := door.get_node("Latch")
	var doorway := s.get_node("Environment/CustodianDoorway")
	door.open()
	await wait(1.0)
	latch.shut_by_hand()
	await wait(1.0)
	doorway.active = true
	lv.sys.refresh()
	waited = 0.0
	while not latch.sprung and waited < 16.0:
		await wait(0.5)
		waited += 0.5
	check(latch.sprung and door.is_open, "the custodian passes: the latch you shut springs open (%.1f s)" % waited)
	doorway.active = false
	await place(Vector3(15, 0, 14.8), Vector3(15, 1.6, 18))
	check(lv.player_facts.door_reopened and lv.player_result.active.has("07") and lv.player_result.move == "detour", "07 holds: take another way")
	n = count()
	v.look_from(Vector3(15, 0, 17.0), Vector3(15, 1.45, 18.2))
	await wait(0.4)
	check(lv._entity_custodian != null and lv._entity_custodian.entity_revealed() and count() == n, "07: crossing reopened door reveals motionless unconverged entity (no instant blackout)")
	check(await happened(n, 5.0) and count() == n + 1 and last() == "07:faint_reset", "07: staring continuously >= 2.8 s triggers cognitive overload")
	check(await peak() and lv.stage_kind == "cognitive_overload", "07 plays 'cognitive_overload' at the door")
	var cpos: Vector3 = doorway.position_at(lv.sys.elapsed)
	check(not door.is_open and latch.locked and latch.bolt_extension() > 0.9, "07 staging: the door slammed itself shut and the bolt is home (%.2f)" % latch.bolt_extension())
	check(doorway.active and cpos.distance_to(door.global_position) < 1.3 and cpos.z < door.global_position.z, "07 staging: the custodian stands on the far side of the door (%s)" % str(cpos))
	await recover()
	check(not door.is_open and not latch.locked and latch.bolt_extension() < 0.05 and not doorway.active and not doorway.approaching(), "reset: bolt drawn, custodian gone")

	# 6 anomaly zone: H4 cavity / replacement, H6 chime.
	var slot_chest := s.get_node("Props/Slot_Chest")
	var spare := s.get_node("Props/Spare_Crate")
	var slot_pos: Vector3 = slot_chest.global_position
	lv._on_level_action("take", {"node": spare.get_node("Interactable")})
	await place(Vector3(25, 0, 19.5), slot_pos)
	lv._put_down(Vector3(28, 0, 17))  # set the spare down inside the zone first
	lv._on_level_action("take", {"node": slot_chest.get_node("Interactable")})
	check(lv.carrying == slot_chest and lv.carrying_from_anomaly, "you pick up the chest from the unanchored zone")
	await wait(0.6)
	var az := s.get_node("Environment/AnomalyZone")
	check(not az.open_cavities().is_empty(), "its slot opens a cavity (air warps, things are drawn in)")
	spare.global_position = slot_pos
	await wait(0.6)
	check(az.open_cavities().is_empty(), "a same-class replacement in the slot settles it (H4)")
	var crate0 := s.get_node("Props/Partition0")
	var crate_pos0: Vector3 = crate0.global_position
	var crate_scale0: float = crate0.scale.x
	var anomaly_lamp := lamp("Lamp_Anomaly")
	var anomaly_lamp0 := anomaly_lamp.light_energy
	n = count()
	spare.set_meta(&"carried", true)
	check(await happened(n, az.cavity_grace + 3.0) and lv.consequences.slice(n).has("H4:cavity_collapse"), "left empty: the zone collapses inward")
	check(await peak() and lv.stage_kind == "cavity_collapse", "H4 plays 'cavity_collapse'")
	check(crate0.global_position.distance_to(slot_pos) < 0.5 * crate_pos0.distance_to(slot_pos) and crate0.scale.x < crate_scale0 * 0.7 and anomaly_lamp.light_energy < anomaly_lamp0 * 0.1,
		"H4 staging: the partition is drawn into the slot (%.1f m → %.1f m), shrinks (%.2f) and the zone lamp dies" % [crate_pos0.distance_to(slot_pos), crate0.global_position.distance_to(slot_pos), crate0.scale.x])
	spare.remove_meta(&"carried")
	lv._put_down(Vector3(26, 0, 18))
	await recover()
	check(crate0.global_position.distance_to(crate_pos0) < 0.05 and absf(crate0.scale.x - crate_scale0) < 0.001 and absf(anomaly_lamp.light_energy - anomaly_lamp0) < 0.01, "reset: partition, scale and lamp are back")
	az.collapsed = false
	var crate := s.get_node("Props/Partition0")
	var before: Vector3 = crate.global_position
	await place(Vector3(25, 0, 23.4), Vector3(25, 1.6, 20))
	n = count()
	lv.sys.ring_chime()
	await wait(0.3)
	check(count() == n and crate.global_position.distance_to(before) > 0.5, "the chime rearranges the zone; braced on the bearing wall you stay (H6)")
	await place(Vector3(25, 0, 20), Vector3(25, 1.6, 23))
	var p_free := v.global_position
	lv.sys.ring_chime()
	await wait(0.3)
	check(count() == n + 1 and last() == "H6:rearranged", "standing free in the zone at the chime: rearranged")
	check(await peak() and lv.stage_kind == "rearranged", "H6 plays 'rearranged'")
	check(v.global_position.distance_to(p_free) >= 2.0, "H6 staging: you were carried to another partition's place (%.1f m)" % v.global_position.distance_to(p_free))
	await recover()
	check(woke_at_start(), "…and wake at the start")

	# 7 loop corridor (03).
	var loop_lamps := [lamp("Lamp_Loop0"), lamp("Lamp_Loop1"), lamp("Lamp_Loop2")]
	var loop_base := loop_lamps.map(func(l): return l.light_energy)
	s.get_node("Environment/LoopCorridor").active = true
	await place(Vector3(32, 0, 21.0), Vector3(32, 1.6, 26))
	check(lv.player_facts.corridor_repeated and lv.player_result.active.has("03") and lv.player_result.move == "retreat_numbered", "the same stretch again: 03 → back to the numbered passage")
	n = count()
	v.global_position = Vector3(32, 0, 21.0)
	check(await happened(n) and last() == "03:faint_reset", "walking on into the loop again breaks 03")
	check(await peak() and lv.stage_kind == "topology_lost", "03 plays 'topology_lost'")
	check(loop_lamps.all(func(l): return l.light_energy < 0.05), "03 staging: the corridor's lamps went out one by one (%s)" % str(loop_lamps.map(func(l): return snappedf(l.light_energy, 0.01))))
	await recover()
	check(range(3).all(func(i): return absf(loop_lamps[i].light_energy - loop_base[i]) < 0.01), "reset: the corridor lamps burn again")
	s.get_node("Environment/LoopCorridor").active = false

	# H3 in the anomaly zone: copy is harmless (the stripe turns green); working it out lets the ink in.
	var stripe := s.get_node("Notes/Note_6/Page/Stripe") as MeshInstance3D
	var accent_g: float = (stripe.material_override as StandardMaterial3D).albedo_color.g
	var blot := s.get_node("Notes/Note_6/InkBlot") as Node3D
	var body := s.get_node("Notes/Note_6/Page/Body") as Label3D
	var blot_full: Vector3 = blot.scale
	await place(Vector3(23.0, 0, 19.5), Vector3(21.6, 0.9, 17.0), 0.7)
	check(lv.player_facts.in_anomaly_zone, "H3: the notes stand in the anomaly zone")
	lv._on_level_action("record", {})
	check(lv.notes_copied and (stripe.material_override as StandardMaterial3D).albedo_color.g > accent_g + 0.05, "copying the readings changes the plaque (stripe %.2f → %.2f)" % [accent_g, (stripe.material_override as StandardMaterial3D).albedo_color.g])
	n = count()
	lv._on_level_action("analyze", {})
	await wait(2.5)
	check(blot.visible and blot.scale.x > blot_full.x * 0.3 and blot.scale.x < blot_full.x * 0.9, "working them out: the ink creeps over the board (%.2f of full)" % (blot.scale.x / blot_full.x))
	lv._on_level_action("close_notes", {})
	await wait(1.5)
	check(not blot.visible and count() == n, "closing the notebook in time: the ink recedes and nothing happens")
	lv._on_level_action("analyze", {})
	check(await happened(n, 8.0) and last() == "H3:clue_corruption", "working it out to the end: clue corruption")
	check(await peak() and lv.stage_kind == "clue_corruption", "H3 plays 'clue_corruption'")
	check(blot.visible and blot.scale.x >= blot_full.x * 0.95 and body.modulate.a < 0.2, "H3 staging: the ink covers the board and the writing is gone (text alpha %.2f)" % body.modulate.a)
	await recover()
	check(not blot.visible and body.modulate.a > 0.95 and not lv.notes_copied and absf((stripe.material_override as StandardMaterial3D).albedo_color.g - accent_g) < 0.01, "reset: clean board, text back, copy mark gone")

	# Main phase: the written consequence instead of the faint cap.
	lv.toggle_phase()
	await place(Vector3(25, 0, 4), Vector3(25, 1.6, 0))
	await place(Vector3(25, 0, 12), Vector3(25, 1.6, 16))
	lv.check_watch()
	check(last() == "08:memory_lock" and lv.sys.is_lethal(), "main phase: breaking 08 locks the sense of time (written consequence)")
	check(await peak() and clock_a.locked and clock_b.locked and hour_gap(clock_a.reading, lv.sys.clock_minutes()) > 30.0, "main phase: the same staging, clocks locked on %s" % clock_a.reading_text())
	await recover()
	check(not clock_a.locked, "main phase: the testbed resets after the written outcome")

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

	# Hale walks his authored route: he really moves, reaches a beat and keeps going.
	hale.process_mode = Node.PROCESS_MODE_INHERIT
	hale.global_position = HALE_HOME
	hale.reset_staging()
	hale.state = hale.State.HOLD
	await wait(0.3)
	check(hale.teammate_orders().any(func(o): return o.id == "patrol"), "Hale offers to walk his authored route")
	hale.on_teammate_order("patrol", {})
	var travelled := 0.0
	var prev: Vector3 = hale.global_position
	var beat_reached := false
	var moved_clips := false
	for i in 140:
		await wait(0.1)
		travelled += prev.distance_to(hale.global_position)
		prev = hale.global_position
		beat_reached = beat_reached or hale._beat >= 1
		moved_clips = moved_clips or str(hale.current_clip()) in ["walk", "run"]
	check(beat_reached and travelled >= 4.0 and moved_clips and hale.global_position.distance_to(HALE_HOME) > 2.0,
		"patrol: he reached beat 1 (the pendulum) and walked on (%.1f m travelled, clip walk/run seen: %s)" % [travelled, str(moved_clips)])
	print("consequences: ", lv.consequences)
	print("rule_env_testbed_test: %d failed" % failed)
	quit(1 if failed > 0 else 0)
