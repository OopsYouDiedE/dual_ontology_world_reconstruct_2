extends SceneTree
## Spin-rule testbed end to end (levels/sandbox/test_spin_rule/test_spin_rule.tscn), headless: both rules wake
## on the room's tags (S-06 on the cuts and seams, S-02 on the one anchor), every room badges what
## it wakes, and the player is walked round in short steps with one rule step each:
##   spin ½    one lap → the other leaf (clocks 180°, cold light, iron door wood, portrait turned),
##             720° home, clockwise back; the door waits while you look at it
##   spin ⅓    three leaves, 1080°; the hall forgets the laps when you walk out (and the gate round
##             the corner shuts unseen); the pillar beam holds the phase through the corridor; the
##             hatch wants the red leaf with the beam off and stays open
##   winding   3 left round A + 2 right round B open the vault (latched); L L L R R round A opens
##             the niche; a lap round both counts for both
##   ring      three corners and you are back, both ways round; the seam carries heading and side
##   F2        frozen, cut sheets shown; the reset bell puts everything back
## Spec: docs/design/world-rules-quantum-spin.md §3.
##   Godot --headless --path . -s res://tests/e2e/spin_rule_testbed_test.gd

const SCENE := "res://levels/sandbox/test_spin_rule/test_spin_rule.tscn"
const NOBODY := Transform3D(Basis.IDENTITY, Vector3(0, -100, 0))

var failed := 0
var s: Node3D
var lv: SpinRuleTestbedLevel
var host: WorldRuleHost
var spin
var d: ObservationDirector
var eye := NOBODY

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func blind() -> void:
	eye = NOBODY

func look(from: Vector3, at: Vector3) -> void:
	eye = Transform3D(Basis.looking_at(at - from, Vector3.UP), from)

func act(id: String) -> void:
	lv._route_level_action(id, {})

func fact(k: String):
	return host.fact(k)

func node(path: String) -> Node:
	return s.get_node(path)

## Put the player somewhere (a jump: the rule loses track, no crossing is judged).
func place(at: Vector3) -> void:
	lv.player.global_position = Vector3(at.x, 0, at.z)
	host.step(0.1)

## Walk the player to `to` in 0.3 m steps, one rule step each. True when a seam carried it.
func walk(to: Vector3) -> bool:
	var trips: int = spin.seam_trips
	var p := lv.player
	for i in 600:
		var at := p.global_position
		var dv := Vector3(to.x - at.x, 0, to.z - at.z)
		if dv.length() < 0.01:
			return false
		var st := dv.limit_length(0.3)
		p.global_position = Vector3(at.x + st.x, 0, at.z + st.z)
		host.step(0.1)
		if spin.seam_trips != trips:
			return true
	return false

func route(points: Array) -> void:
	for pt in points:
		walk(pt)

## One square lap round `c` (half-side `h`), starting and ending at its south point.
func lap(c: Vector3, h: float, ccw := true) -> void:
	var south := Vector3(c.x, 0, c.z + h)
	walk(south)
	var corners := [Vector3(c.x + h, 0, c.z + h), Vector3(c.x + h, 0, c.z - h), Vector3(c.x - h, 0, c.z - h), Vector3(c.x - h, 0, c.z + h)]
	if not ccw:
		corners.reverse()
	route(corners + [south])

func laps(c: Vector3, h: float, n: int, ccw := true) -> void:
	for i in n:
		lap(c, h, ccw)

func open_scene() -> void:
	s = (load(SCENE) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait(0.8)
	await physics_frame
	lv = s.get_node("Level") as SpinRuleTestbedLevel
	host = lv.world_rules
	host.set_physics_process(false)
	host.eye_provider = func(): return eye
	spin = host.system("S-06")
	if spin != null:
		spin.sounds = false
	d = lv.director
	if d != null:
		d.eye_provider = func(): return eye
		d.sounds = false

func badge(path: String) -> ActiveRulesProbe3D:
	var b := node(path + "/RuleBadge") as ActiveRulesProbe3D
	b.refresh()
	return b

func run() -> void:
	root.size = Vector2i(1280, 720)
	await open_scene()
	check(bool(lv.audit_report.get("ok", false)), "manifest audit passes")
	check(host.is_attached and host.awake_ids() == PackedStringArray(["S-02", "S-06"]) and not host.dormant.has("S-02") and not host.dormant.has("S-06"),
		"both rules woke on the room's tags: %s" % ", ".join(host.awake_ids()))
	check(spin != null and spin.cuts.size() == 4 and spin.seams.size() == 2, "S-06 took 4 cuts and 2 seam sides")
	check(d != null and host.system("S-02").made_director and d.anchors.size() == 1 and d.lamps.size() == 1,
		"S-02 made its own director for the pillar beam and its anchor")
	check(host.audit().is_empty(), "the room passes both rules' checks (every cut has a gauge): %s" % ", ".join(host.audit()))
	check(badge("Rooms/Hub").rule_ids().is_empty() and badge("Rooms/Atrium").rule_ids() == PackedStringArray(["S-06"])
		and badge("Rooms/Atrium3").rule_ids() == PackedStringArray(["S-02", "S-06"]) and badge("Rooms/Winding").rule_ids() == PackedStringArray(["S-06"])
		and badge("Rooms/Ring").rule_ids() == PackedStringArray(["S-06"]), "badges: hub none, ½ S-06, ⅓ S-02 + S-06, winding S-06, ring S-06")
	host.step(0.1)
	check(fact("phase_atrium") == 0 and fact("phase_atrium3") == 0 and fact("winding_a") == 0 and fact("anchored_atrium3") == false
		and fact("pillar_orbit_complete") == false, "facts on the board from the start")

	# ── spin ½ ──
	var pillar := Vector3(3, 0, -6)
	var relic := node("Rooms/Atrium/RelicDoor") as PortalPort3D
	var portrait := node("Rooms/Atrium/Portrait") as FactSwitch3D
	var clock := node("Rooms/Atrium/ClockSouth") as PhaseIndicator3D
	var hub_clock := node("Rooms/Hub/HubClock") as PhaseIndicator3D
	var hall := node("Rooms/Atrium/HallLightWest") as Light3D
	check(relic.current_name() == "Iron" and portrait.current_name() == "Facing" and hall.light_color.is_equal_approx(Color("ffe2bd")),
		"leaf 0: iron door, portrait facing, warm light")
	place(Vector3(3, 0, -3.4))
	blind()
	lap(pillar, 2.2)
	check(fact("phase_atrium") == 1 and fact("winding_atrium") == 1 and fact("tail_atrium") == "L" and fact("pillar_orbit_complete") == true,
		"one lap left (360°): the other leaf (phase 1, winding +1, tail L)")
	check(relic.current_name() == "Wood" and relic.get_node_or_null("Iron") == null and relic.get_node_or_null("Wood") != null,
		"the iron door is wood now (only that shape in the tree)")
	check(portrait.current_name() == "TurnedAway" and hall.light_color.is_equal_approx(Color("b2c6ff")), "the portrait faces the wall, the light is cold")
	check(clock.value == 1 and hub_clock.value == 1, "the clocks read leaf 1 (the hub clock too)")
	await wait(0.8)
	check(is_equal_approx(clock.needle_degrees(), 180.0), "the hour hand settled six hours on (180°)")
	check(lv._said.has("dlg_other_leaf"), "the line plays when the door changes")
	lap(pillar, 2.2)
	check(fact("phase_atrium") == 0 and fact("winding_atrium") == 2 and relic.current_name() == "Iron" and portrait.current_name() == "Facing",
		"a second lap (720°): home — iron door, portrait facing")
	lap(pillar, 2.2, false)
	check(fact("phase_atrium") == 1 and fact("winding_atrium") == 1 and fact("tail_atrium") == "LLR", "a lap right turns it back the other way (tail LLR)")
	look(Vector3(1.4, 1.6, -6.0), Vector3(-1.0, 1.05, -6.0))
	lap(pillar, 2.2)
	check(fact("phase_atrium") == 0 and relic.current_name() == "Wood" and relic.pending == 0, "watched: the door waits (still wood, change pending)")
	blind()
	host.step(0.1)
	check(relic.current_name() == "Iron" and relic.pending == -1, "looked away: iron again")

	# ── spin ⅓ ──
	var p3 := Vector3(12, 0, 3)
	var globes := node("Rooms/Atrium3/GlobesPillar") as PhaseIndicator3D
	var gate := node("Rooms/Atrium3/GoalGate") as PortalPort3D
	var hatch := node("Rooms/Atrium3/CellarHatch") as PortalPort3D
	var tint := node("Rooms/Atrium3/HallLight") as Light3D
	place(Vector3(9.6, 0, 5.2))
	check(globes.value == 0 and globes.lit_count() == 1 and gate.current_name() == "Shut" and hatch.current_name() == "Shut", "leaf 0: white globe, gate and hatch shut")
	look(Vector3(10.0, 1.6, 6.2), Vector3(14.0, 0.8, 7.0))   # watching the hatch
	lap(p3, 2.2)
	check(fact("phase_atrium3") == 1 and globes.value == 1 and globes.lit_count() == 1 and tint.light_color.is_equal_approx(Color("f2b2a2")),
		"one lap: the red leaf (red globe, the hall light reddens)")
	check(hatch.current_name() == "Shut" and hatch.pending == 1, "the hatch would open, but it is being watched")
	act("obs_lamp:pillar_beam")
	host.step(0.1)
	check(d.lamp("pillar_beam").lit and fact("anchored_atrium3") == true and d.is_anchored("atrium3") and hatch.pending == -1,
		"beam on: the cut is anchored, so the hatch no longer wants to open")
	blind()
	host.step(0.1)
	check(hatch.current_name() == "Shut", "unwatched, red leaf, beam on: the hatch stays shut")
	act("obs_lamp:pillar_beam")
	host.step(0.1)
	check(fact("anchored_atrium3") == false and hatch.current_name() == "Open" and hatch.latched, "beam off: the hatch opens, and stays open")
	lap(p3, 2.2)
	check(fact("phase_atrium3") == 2 and globes.value == 2 and gate.current_name() == "Open", "a second lap: the blue leaf; the gate round the corner opens")
	lap(p3, 2.2)
	check(fact("phase_atrium3") == 0 and fact("winding_atrium3") == 3 and hatch.current_name() == "Open", "a third lap (1080°): home; the hatch stays open")
	laps(p3, 2.2, 2)
	check(fact("phase_atrium3") == 2 and gate.current_name() == "Open", "two more: blue again, gate open")
	# Out through the north door without the beam: the hall forgets you, the gate shuts unseen.
	route([Vector3(9.6, 0, 5.2), Vector3(9.6, 0, 0.4), Vector3(14, 0, 0.4), Vector3(14, 0, -0.8)])
	look(Vector3(14, 1.6, -1.2), Vector3(14, 1.6, -4.0))   # looking up the corridor, as you would
	walk(Vector3(14, 0, -1.4))
	check(fact("phase_atrium3") == 0 and fact("winding_atrium3") == 0 and globes.value == 0, "out of the hall without the beam: back to leaf 0, laps forgotten")
	check(gate.current_name() == "Shut", "the gate round the corner shut while the wall hid it")
	check(lv._said.has("dlg_home_reset"), "the line plays when the hall forgets")
	blind()
	route([Vector3(14, 0, 0.4), Vector3(9.6, 0, 0.4), Vector3(9.6, 0, 5.2)])
	laps(p3, 2.2, 2)
	act("obs_lamp:pillar_beam")
	host.step(0.1)
	check(fact("phase_atrium3") == 2 and fact("anchored_atrium3") == true, "two laps, beam on: blue, held")
	lap(p3, 2.2)
	check(fact("phase_atrium3") == 2 and fact("winding_atrium3") == 2, "held: another lap turns nothing")
	route([Vector3(9.6, 0, 5.2), Vector3(9.6, 0, 0.4), Vector3(14, 0, 0.4), Vector3(14, 0, -4.2), Vector3(10.0, 0, -4.2)])
	check(fact("phase_atrium3") == 2 and gate.current_name() == "Open", "held through the corridor: the gate is open, you walk into the goal room")
	act("obs_lamp:pillar_beam")
	host.step(0.1)
	check(fact("phase_atrium3") == 0 and gate.current_name() == "Shut", "beam off with you in the goal room: the hall forgets, the gate shuts")
	check(host.audit().is_empty() and (node("Rooms/Atrium3/Goal/RoofExit") as PortalPort3D).safe_exit, "the goal room has its own way out (ROOF STAIRS)")

	# ── winding ──
	var a := Vector3(1, 0, 12)
	var b := Vector3(5, 0, 12)
	var vault := node("Rooms/Winding/WindingVaultDoor") as PortalPort3D
	var niche := node("Rooms/Winding/SequenceNiche") as FactSwitch3D
	var board_a := node("Rooms/Winding/BoardA") as PhaseIndicator3D
	var board_b := node("Rooms/Winding/BoardB") as PhaseIndicator3D
	place(Vector3(3, 0, 9.5))
	route([Vector3(3, 0, 13.4)])
	laps(a, 1.6, 3)
	check(fact("winding_a") == 3 and fact("tail_a") == "LLL" and board_a.lit_count() == 3 and fact("winding_b") == 0, "three laps left round A: board A shows three white")
	check(vault.current_name() == "Shut", "the vault waits for B")
	walk(Vector3(5, 0, 13.4))
	laps(b, 1.6, 2, false)
	check(fact("winding_b") == -2 and board_b.lit_count() == 2 and (board_b._lamp_mats[0] as StandardMaterial3D).albedo_color.is_equal_approx(board_b.minus_color),
		"two laps right round B: board B shows two cyan")
	check(vault.current_name() == "Open" and vault.latched and lv._said.has("dlg_vault_winding"), "3 left round A and 2 right round B: the vault opens and stays open")
	walk(Vector3(1, 0, 13.4))
	lap(a, 1.6, false)
	check(fact("winding_a") == 2 and vault.current_name() == "Open" and niche.current_name() == "Bricked", "a lap right round A: the vault stays open (latched); the niche is still bricked (LLLR)")
	lap(a, 1.6, false)
	check(fact("tail_a") == "LLLRR" and niche.current_name() == "Open" and niche.latched and lv._said.has("dlg_niche"), "L L L R R round A: the niche opens")
	route([Vector3(3, 0, 14.6), Vector3(7.2, 0, 14.6), Vector3(7.2, 0, 9.0), Vector3(-1.2, 0, 9.0), Vector3(-1.2, 0, 14.6), Vector3(3, 0, 14.6)])
	check(fact("winding_a") == 2 and fact("winding_b") == -1, "a lap round both pillars counts for both")

	# ── ring ──
	place(Vector3(-1.5, 0, 3))
	walk(Vector3(-3.25, 0, 3))
	var yaw0: float = lv.player.yaw
	route([Vector3(-3.25, 0, -0.75), Vector3(-10.75, 0, -0.75)])
	var carried := walk(Vector3(-10.75, 0, 6.75))
	var at := lv.player.global_position
	check(carried and spin.seam_trips == 1 and at.distance_to(Vector3(-7, 0, 6.75)) < 0.4, "left round the ring: the west leg's seam puts you in the south leg (%.2f, %.2f)" % [at.x, at.z])
	check(is_equal_approx(wrapf(lv.player.yaw - yaw0, -PI, PI), PI * 0.5), "heading south became heading east (+90°)")
	route([Vector3(-3.25, 0, 6.75), Vector3(-3.25, 0, 3)])
	check(spin.seam_trips == 1 and lv._said.has("dlg_ring"), "three corners and you are back at the door")
	walk(Vector3(-3.25, 0, 6.75))
	carried = walk(Vector3(-10.75, 0, 6.75))
	at = lv.player.global_position
	check(carried and spin.seam_trips == 2 and at.distance_to(Vector3(-10.75, 0, 3)) < 0.4 and is_equal_approx(wrapf(lv.player.yaw - yaw0, -PI, PI), 0.0),
		"right round: the south leg's seam puts you in the west leg, heading north")
	route([Vector3(-10.75, 0, -0.75), Vector3(-3.25, 0, -0.75), Vector3(-3.25, 0, 3)])
	check(spin.seam_trips == 2, "three corners the other way round, back again")
	route([Vector3(-3.25, 0, -0.75), Vector3(-10.5, 0, -0.75)])
	walk(Vector3(-10.5, 0, 6.75))
	at = lv.player.global_position
	check(spin.seam_trips == 3 and absf(at.z - 6.5) < 0.1, "walking the core side of the west leg, you come out on the core side of the south leg")

	# ── F2: frozen, cut sheets shown ──
	place(Vector3(3, 0, -3.4))
	var before: int = fact("phase_atrium")
	lv.set_blueprint_inspector_visible(true)
	lap(pillar, 2.2)
	check(host.is_suspended() and fact("phase_atrium") == before, "F2 open: a lap turns nothing")
	check((node("Rooms/Atrium/Cut_Atrium/RuleGizmo") as Node3D).visible and (node("Rooms/Ring/SeamWest/RuleGizmo") as Node3D).visible,
		"F2 open: the cut sheet and the seam frame are drawn")
	check(lv._inspector_text.text.contains("S-06") and lv._inspector_text.text.contains("atrium3"), "F2 blueprint lists the spin rule and its cuts")
	lv.set_blueprint_inspector_visible(false)
	check(not host.is_suspended() and not (node("Rooms/Atrium/Cut_Atrium/RuleGizmo") as Node3D).visible, "F2 closed: running, drawings hidden")

	# ── the reset bell ──
	act("spin_reset")
	host.step(0.1)
	check(fact("phase_atrium") == 0 and fact("winding_a") == 0 and fact("winding_b") == 0 and fact("tail_a") == "" and fact("phase_atrium3") == 0,
		"reset: every cut home")
	check(vault.current_name() == "Shut" and not vault.latched and niche.current_name() == "Bricked" and hatch.current_name() == "Shut" and not d.lamp("pillar_beam").lit,
		"reset: vault, niche and hatch shut again, beam off")
	check(lv.player.global_position.distance_to(SpinRuleTestbedLevel.START) < 0.05 and lv._said.is_empty(), "reset: back in the hub, lines can play again")

	print("ALL PASS (0 failed)" if failed == 0 else "FAILED (%d)" % failed)
	quit(1 if failed > 0 else 0)
