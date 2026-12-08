extends SceneTree
## Resident world rules, headless (framework/rules + S-02 quantum, S-06 spin): the registry in
## project settings, rules that stay dormant without their tags, tag adsorption, the quantum
## lifecycles (one-shot collapse by walking through, saved and put back; cyclic strict order;
## anchors), the no-stranding validator's negative cases, branch cuts (spin ½ / ⅓, winding, turn
## tails, the anchor lock, home reset, teleports ignored), seams (the body comes out of the
## partner port, turned), the fact readers (gates, swap only unseen, latches, gauges), expression
## checks and the active-rules badge. Spec: docs/design/world-rules-quantum-spin.md.
##   Godot --headless --path . -s res://tests/framework/world_rule_host_test.gd

const SAVE_KEY := "world_rule_host_test"

var failed := 0
var eye := Transform3D(Basis.looking_at(Vector3(0, -1, 0.001), Vector3.UP), Vector3(0, 30, 0))

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func look(from: Vector3, at: Vector3) -> void:
	eye = Transform3D(Basis.looking_at(at - from, Vector3.UP), from)

func scope_named(n: String) -> Node3D:
	var s := Node3D.new()
	s.name = n
	root.add_child(s)
	return s

func host_for(scope: Node, save_key := "") -> WorldRuleHost:
	var h := WorldRuleHost.new()
	h.name = "Host" + str(scope.name)
	root.add_child(h)
	h.save_key = save_key
	h.eye_provider = func(): return eye
	h.attach(scope)
	h.set_physics_process(false)   # the test steps it
	var q = h.system("S-02")
	if q != null:
		q.director.sounds = false
	var sp = h.system("S-06")
	if sp != null:
		sp.sounds = false
	return h

func body_in(scope: Node, at: Vector3) -> Node3D:
	var b := Node3D.new()
	b.name = "Body"
	b.add_to_group(&"player")
	scope.add_child(b)
	b.global_position = at
	return b

func sector(parent: Node, id: String, variants: Array, lifecycle := -1, collapse := "", zone := "") -> ObservedSector3D:
	var s := ObservedSector3D.new()
	s.name = id.to_pascal_case()
	s.sector_id = id
	s.variant_names = PackedStringArray(variants)
	for v in variants:
		var n := Node3D.new()
		n.name = v
		s.add_child(n)
	if lifecycle >= 0:
		var q := QuantumSubject.new()
		q.name = "Quantum"
		q.lifecycle = lifecycle
		q.collapse_variant = collapse
		q.zone = zone
		s.add_child(q)
	parent.add_child(s)
	return s

## A sector's shape by name, in the tree or not (ports go in before it ever shows).
func shape(sec: ObservedSector3D, vname: String) -> Node3D:
	return sec.variant_nodes()[sec.variant_index(vname)]

func port(parent: Node, id: String, zone: String, to: String, safe := false) -> PortalPort3D:
	var p := PortalPort3D.new()
	p.name = id.to_pascal_case()
	p.port_id = id
	p.zone = zone
	p.leads_to = to
	p.safe_exit = safe
	parent.add_child(p)
	return p

func steps(h: WorldRuleHost, seconds: float) -> void:
	for i in int(round(seconds / 0.1)):
		h.step(0.1)

func walk(h: WorldRuleHost, b: Node3D, points: Array) -> void:
	for p in points:
		b.global_position = p
		h.step(0.1)

## Round the far side of a pillar at x (outside its cut) from z_from to z_to, crossing nothing.
func round_to(h: WorldRuleHost, b: Node3D, x: float, z_from: float, z_to: float) -> void:
	walk(h, b, [Vector3(x + 1.4, 0, z_from), Vector3(x + 2.6, 0, z_from), Vector3(x + 2.6, 0, z_to),
		Vector3(x + 1.4, 0, z_to), Vector3(x, 0, z_to)])

## One lap round the pillar at x along the cut's arrow (+1) or against it (-1); the body starts and
## ends on the side it crosses from.
func lap(h: WorldRuleHost, b: Node3D, x: float, dir := 1) -> void:
	var a := -0.4 * dir
	walk(h, b, [Vector3(x, 0, -a)])
	round_to(h, b, x, -a, a)

func has_issue(list: PackedStringArray, part: String) -> bool:
	for it in list:
		if it.contains(part):
			return true
	return false

func run() -> void:
	WorldRuleHost.override_registry(PackedStringArray())
	# ── registry ──
	var reg := WorldRuleHost.registered()
	check(reg.size() == 21 and reg[0].rule_id == "S-02" and reg[1].rule_id == "S-06" and reg[18].rule_id == "E-02" and reg[20].rule_id == "D-02",
		"registry (project settings academy/world_rules/systems) lists all 21 ROLLOUT_TIER1 resident rules")
	check(Array(reg[0].tags).has("quantum") and Array(reg[0].tags).has("quantum_anchor") and Array(reg[1].tags).has("branch_cut") and Array(reg[1].tags).has("portal_seam"),
		"each rule declares the tags that wake it")

	# ── dormant ──
	var bare := scope_named("BareRoom")
	bare.add_child(MeshInstance3D.new())
	var h0 := host_for(bare)
	check(h0.systems.is_empty() and h0.dormant.size() == reg.size() and h0.dormant.has("S-02") and h0.dormant.has("S-06") and h0.get_child_count() == 0,
		"a room with no tagged node: both rules dormant, never instantiated")
	h0.attach(bare)
	check(not h0.is_physics_processing(), "a host with nothing awake does not process")

	# ── quantum: tag adsorption, one-shot collapse, persistence ──
	var hall := scope_named("QuantumHall")
	var gate := sector(hall, "gate", ["Wall", "Door"], QuantumSubject.Lifecycle.ONE_SHOT_LOCK, "Door", "hall")
	gate.clearance_size = Vector3(1.4, 2.2, 0.8)
	gate.clearance_offset = Vector3(0, 1.1, 0)
	port(shape(gate, "Door"), "gate_way", "hall", "vault")
	port(hall, "street_door", "hall", "street", true)
	var clue := sector(hall, "clue", ["Blank", "Half", "Code"], QuantumSubject.Lifecycle.CYCLIC_ORDER)
	clue.position = Vector3(5, 0, 0)
	(clue.quantum() as QuantumSubject).cycle_seconds = 1.5
	var photo := QuantumAnchor3D.new()
	photo.name = "Photo"
	photo.anchor_id = "photo"
	photo.mode = QuantumAnchor3D.Mode.STATIC_SNAPSHOT
	photo.toggleable = true
	photo.engaged = false
	hall.add_child(photo)
	photo.targets = [photo.get_path_to(clue)]
	var body := body_in(hall, Vector3(0, 0, -4))
	var probe_file := WorldRuleHost.SAVE_DIR + SAVE_KEY + ".json"
	if FileAccess.file_exists(probe_file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(probe_file))
	var hq := host_for(hall, SAVE_KEY)
	check(hq.awake_ids() == PackedStringArray(["S-02"]) and hq.dormant.has("S-06") and not hq.dormant.has("S-02"),
		"quantum pieces and an anchor wake S-02 alone (no cut: S-06 dormant)")
	var qr = hq.system("S-02")
	check(qr.made_director and qr.director.sectors.size() == 2 and qr.director.anchors.size() == 1,
		"no director authored: the rule makes one and adsorbs 2 pieces + 1 anchor")
	check(hq.facts.get("variant_gate") == 0 and hq.facts.get("collapsed_gate") == false and hq.facts.get("anchored_clue") == false
		and hq.facts.get("room_unanchored") == true, "facts: variant_gate, collapsed_gate, anchored_clue, room_unanchored")
	check(hq.audit().is_empty(), "a sound layout: the quantum audit finds nothing (%s)" % ", ".join(hq.audit()))
	gate.variant = 1   # it drifted into a door
	steps(hq, 0.3)
	check(not gate.is_collapsed(), "a door you have not walked through is still superposed")
	body.global_position = Vector3(0, 0, 0)   # walking through the doorway
	hq.step(0.1)
	check(gate.is_collapsed() and gate.variant_name() == "Door" and hq.facts.get("collapsed_gate") == true,
		"walking through it while it is a door collapses it for good")
	check(FileAccess.file_exists(probe_file), "the collapse is written to the level's save at once")
	body.global_position = Vector3(0, 0, -4)
	steps(hq, 40.0)
	check(gate.variant_name() == "Door" and gate.hold_state == ObservedSector3D.Hold.HELD
		and "lock" in ObservationDirector.holder_names(gate.holders), "collapsed: held by its own lock, 40 s unwatched, never drifts")

	# cyclic, strictly in order; the snapshot anchor
	clue.reset_to(0)   # it drifted once (unwatched) while the door was being tested
	var seen := PackedStringArray()
	var order_ok := true
	for i in 3:
		var pinned := hq.handle_action("obs_anchor:photo") and photo.engaged
		if i == 0:
			check(pinned, "E on the photograph pins it (obs_anchor:photo, answered by the rule)")
		var before: String = clue.variant_name()
		steps(hq, 3.0)
		order_ok = order_ok and clue.variant_name() == before and hq.facts.get("anchored_clue") == true
		hq.handle_action("obs_anchor:photo")
		steps(hq, 1.7)
		seen.append(clue.variant_name())
	check(order_ok, "pinned photograph: the clue holds 3 s at a time, anchored_clue on the board")
	check(seen == PackedStringArray(["Half", "Code", "Blank"]), "cyclic piece steps strictly in order, one step per unseen spell: %s" % ", ".join(seen))
	check(hq.facts.get("room_unanchored") == true, "photograph down: room_unanchored again")

	# the save comes back
	var hall2 := scope_named("QuantumHall2")
	var gate2 := sector(hall2, "gate", ["Wall", "Door"], QuantumSubject.Lifecycle.ONE_SHOT_LOCK, "Door", "hall")
	port(shape(gate2, "Door"), "gate_way", "hall", "vault")
	port(hall2, "street_door", "hall", "street", true)
	var hq2 := host_for(hall2, SAVE_KEY)
	check(gate2.is_collapsed() and gate2.variant_name() == "Door", "a new visit puts the saved collapse back (quietly)")
	hq2.system("S-02").director.restore()
	check(gate2.is_collapsed(), "a room reset keeps a saved collapse (it is part of the start now)")
	hq2.system("S-02").director.restore(hq2.system("S-02").director.authored)
	check(not gate2.is_collapsed() and gate2.variant_name() == "Wall", "the authored start (a testbed's full reset) undoes it")
	hq2.forget_saved()
	check(not FileAccess.file_exists(probe_file), "forget_saved deletes the slot")

	# ritual confirmation, no superposition
	var cell := scope_named("RitualRoom")
	var ritual := sector(cell, "ritual", ["Before", "After"], QuantumSubject.Lifecycle.ONE_SHOT_LOCK, "After", "cell")
	(ritual.quantum() as QuantumSubject).confirm = QuantumSubject.Confirm.RITUAL
	(ritual.quantum() as QuantumSubject).superposed = false
	(ritual.quantum() as QuantumSubject).persist = false
	port(cell, "cell_exit", "cell", "corridor", true)
	var hr := host_for(cell)
	steps(hr, 60.0)
	check(ritual.variant_name() == "Before", "not superposed: holds its authored shape until the ritual (60 s)")
	check(hr.handle_action("obs_collapse:ritual") and ritual.variant_name() == "After" and ritual.is_collapsed(), "the ritual action collapses it")
	check(not hr.handle_action("obs_collapse:ritual"), "a collapse happens once")

	# ── the no-stranding validator, negative cases ──
	var bad1 := scope_named("BadSafeExit")
	var side := sector(bad1, "side", ["Wall", "Door"], QuantumSubject.Lifecycle.CYCLIC_ORDER)
	port(shape(side, "Door"), "only_way", "room", "street", true)
	check(has_issue(QuantumConnectivity.audit(bad1), "lies in cycling quantum subject 'side'"), "validator: a safe exit inside a cycling door is refused")
	var bad2 := scope_named("BadCollapse")
	var trap := sector(bad2, "trap", ["Open", "Sealed"], QuantumSubject.Lifecycle.ONE_SHOT_LOCK, "Sealed", "cell")
	port(shape(trap, "Open"), "cell_door", "cell", "hall")
	port(bad2, "hall_exit", "hall", "street", true)
	var bad2_issues := QuantumConnectivity.audit(bad2)
	check(has_issue(bad2_issues, "Collapsing 'trap' into 'Sealed' would leave 'cell' with no way to a safe exit"),
		"validator: a one-shot collapse that seals the room off is refused")
	check(has_issue(QuantumConnectivity.audit(bad2, trap), "trap") and QuantumConnectivity.audit(bad2, side).is_empty(),
		"validator: issues filter to the piece they are about")
	var bad3 := scope_named("BadTear")
	var bridge := sector(bad3, "bridge", ["Up", "Down"], QuantumSubject.Lifecycle.ONE_SHOT_LOCK, "Down", "east")
	port(shape(bridge, "Up"), "span", "east", "west")
	port(bad3, "east_exit", "east", "street", true)
	port(bad3, "west_exit", "west", "yard", true)
	check(has_issue(QuantumConnectivity.audit(bad3), "would tear 'east' and 'west' apart"), "validator: a collapse that tears two joined places apart is refused")
	var bad4 := scope_named("NoExit")
	sector(bad4, "lonely", ["A", "B"], QuantumSubject.Lifecycle.CYCLIC_ORDER)
	check(has_issue(QuantumConnectivity.audit(bad4), "No safe exit"), "validator: a level with quantum pieces and no safe exit is refused")

	# ── spin: cuts, gauges, gates ──
	var atrium := scope_named("Atrium")
	var cut := BranchCutPlane3D.new()
	cut.name = "Cut"
	cut.axis_id = "hall"
	cut.modulus = 2
	cut.size = Vector2(2, 3)
	cut.home_size = Vector3(12, 6, 12)
	cut.home_offset = Vector3(0, 2, 0)
	atrium.add_child(cut)
	var cut3 := BranchCutPlane3D.new()
	cut3.name = "Cut3"
	cut3.axis_id = "tri"
	cut3.modulus = 3
	cut3.size = Vector2(2, 3)
	atrium.add_child(cut3)
	cut3.position = Vector3(40, 0, 0)
	var dial := PhaseIndicator3D.new()
	dial.name = "Dial"
	dial.expression = "phase_hall"
	dial.settle = 0.0
	var needle := Node3D.new()
	needle.name = "Needle"
	dial.add_child(needle)
	atrium.add_child(dial)
	var board := PhaseIndicator3D.new()
	board.name = "Board"
	board.expression = "winding_hall"
	board.style = PhaseIndicator3D.Style.LAMPS
	var lamps := Node3D.new()
	lamps.name = "Lamps"
	for i in 4:
		lamps.add_child(MeshInstance3D.new())
	board.add_child(lamps)
	atrium.add_child(board)
	var globes := PhaseIndicator3D.new()
	globes.name = "Globes"
	globes.expression = "phase_tri"
	globes.style = PhaseIndicator3D.Style.SELECT
	var gl := Node3D.new()
	gl.name = "Lamps"
	for i in 3:
		gl.add_child(MeshInstance3D.new())
	globes.add_child(gl)
	atrium.add_child(globes)
	var gate_a := FactSwitch3D.new()
	gate_a.name = "PhaseDoor"
	gate_a.expression = "phase_hall == 1"
	gate_a.variant_names = PackedStringArray(["Shut", "Open"])
	gate_a.swap_unseen = false
	for v in ["Shut", "Open"]:
		var n := Node3D.new()
		n.name = v
		gate_a.add_child(n)
	atrium.add_child(gate_a)
	var shy := FactSwitch3D.new()
	shy.name = "Shy"
	shy.expression = "phase_hall == 1"
	shy.variant_names = PackedStringArray(["Shut", "Open"])
	for v in ["Shut", "Open"]:
		var n := Node3D.new()
		n.name = v
		shy.add_child(n)
	atrium.add_child(shy)
	shy.position = Vector3(0, 0, -8)
	var vault := FactSwitch3D.new()
	vault.name = "Vault"
	vault.expression = "winding_hall >= 2"
	vault.variant_names = PackedStringArray(["Shut", "Open"])
	vault.swap_unseen = false
	vault.latch = true
	for v in ["Shut", "Open"]:
		var n := Node3D.new()
		n.name = v
		vault.add_child(n)
	atrium.add_child(vault)
	var walker := body_in(atrium, Vector3(0, 0, -1))
	var hs := host_for(atrium)
	check(hs.awake_ids() == PackedStringArray(["S-06"]) and hs.dormant.has("S-02") and not hs.dormant.has("S-06"), "branch cuts wake S-06 alone")
	check(hs.readers.size() == 6, "six fact readers adsorbed (3 gauges, 3 gates)")
	check(cut.crossing(Vector3(0, 1, -0.5), Vector3(0, 1, 0.5)) == 1 and cut.crossing(Vector3(0, 1, 0.5), Vector3(0, 1, -0.5)) == -1
		and cut.crossing(Vector3(3, 1, -0.5), Vector3(3, 1, 0.5)) == 0 and cut.crossing(Vector3(0, 4, -0.5), Vector3(0, 4, 0.5)) == 0,
		"a crossing is signed by the arrow and only counts inside the sheet")
	look(Vector3(0, 1.6, 0), Vector3(0, 1.4, -8))   # looking at the shy door
	walk(hs, walker, [Vector3(0, 0, -0.4), Vector3(0, 0, 0.4)])
	check(cut.phase == 1 and cut.winding == 1 and cut.tail == "L" and hs.facts.get("phase_hall") == 1 and hs.facts.get("pillar_orbit_complete") == true,
		"one lap along the arrow: other leaf (phase 1), winding +1, tail L")
	check(is_equal_approx(dial.needle_degrees(), 180.0) and board.lit_count() == 1, "the clock hand jumped 180°, one lamp lit on the board")
	check(gate_a.index == 1 and gate_a.current_name() == "Open" and gate_a.get_node_or_null("Shut") == null, "the phase door opened (Shut left the tree)")
	check(shy.index == 0 and shy.pending == 1, "a door the player is looking at waits for a blind spot")
	look(Vector3(0, 1.6, 0), Vector3(0, 1.4, 8))
	hs.step(0.1)
	check(shy.index == 1, "looked away: it swaps unseen")
	walk(hs, walker, [Vector3(0, 0, -0.4)])
	check(cut.phase == 0 and cut.winding == 0 and cut.tail == "LR", "back against the arrow: home leaf, winding 0, tail LR")
	lap(hs, walker, 0.0)
	check(cut.phase == 1 and cut.winding == 1 and gate_a.index == 1, "one lap round the pillar (360°): still the other leaf")
	lap(hs, walker, 0.0)
	check(cut.phase == 0 and cut.winding == 2 and board.lit_count() == 2 and cut.tail == "LRLL", "spin ½: the second lap (720°) brings the leaf home; winding 2, tail LRLL")
	check(vault.index == 1, "winding lock (winding_hall >= 2) opened")
	round_to(hs, walker, 0.0, -0.4, 0.4)
	walk(hs, walker, [Vector3(0, 0, -0.4)])
	check(cut.winding == 1 and vault.index == 1 and vault.latched, "a latched lock stays open when the count drops")
	walker.global_position = Vector3(0, 0, 5)
	hs.step(0.1)
	check(cut.phase == 1 and cut.winding == 1, "a jump of more than 1.5 m is not walking (no crossing)")
	walker.global_position = Vector3(0, 0, 30)
	hs.step(0.1)
	check(cut.at_start(), "out of its home box: the cut forgets the laps")
	walker.global_position = Vector3(40, 0, -0.4)
	hs.step(0.1)
	var tri := PackedInt32Array()
	for i in 3:
		lap(hs, walker, 40.0)
		tri.append(cut3.phase)
	check(tri == PackedInt32Array([1, 2, 0]), "spin ⅓: three laps (1080°) to come back: %s" % str(tri))
	check(globes.lit_count() == 1, "one glass globe lit for the leaf")
	check(hs.audit().is_empty(), "every cut has a gauge reading it; expressions read against the board (%s)" % ", ".join(hs.audit()))

	# ── spin × quantum: an anchor pins the phase ──
	var lock_room := scope_named("LockRoom")
	var lcut := BranchCutPlane3D.new()
	lcut.name = "Cut"
	lcut.axis_id = "lock"
	lcut.home_size = Vector3(8, 6, 8)
	lcut.home_offset = Vector3(0, 2, 0)
	lock_room.add_child(lcut)
	var gauge := PhaseIndicator3D.new()
	gauge.name = "Gauge"
	gauge.expression = "phase_lock"
	lock_room.add_child(gauge)
	var hatch := FactSwitch3D.new()
	hatch.name = "Hatch"
	hatch.expression = "phase_lock == 1 and not anchored_lock"
	hatch.variant_names = PackedStringArray(["Shut", "Open"])
	hatch.swap_unseen = false
	for v in ["Shut", "Open"]:
		var n := Node3D.new()
		n.name = v
		hatch.add_child(n)
	lock_room.add_child(hatch)
	var pin := QuantumAnchor3D.new()
	pin.name = "Pin"
	pin.anchor_id = "pin"
	pin.mode = QuantumAnchor3D.Mode.STATIC_SNAPSHOT
	pin.toggleable = true
	pin.engaged = false
	lock_room.add_child(pin)
	pin.targets = [pin.get_path_to(lcut)]
	var lw := body_in(lock_room, Vector3(0, 0, -1))
	var hl := host_for(lock_room)
	check(hl.awake_ids() == PackedStringArray(["S-02", "S-06"]), "an anchor on a cut wakes both rules, quantum first")
	walk(hl, lw, [Vector3(0, 0, -0.4), Vector3(0, 0, 0.4)])
	check(lcut.phase == 1 and hatch.index == 1, "unanchored: the lap turns the leaf and the counter-winding hatch opens")
	hl.handle_action("obs_anchor:pin")
	hl.step(0.1)
	check(hl.facts.get("anchored_lock") == true and hatch.index == 0, "anchor engaged: anchored_lock on the board, the hatch shuts again")
	walk(hl, lw, [Vector3(0, 0, -0.4), Vector3(0, 0, 0.4), Vector3(0, 0, -0.4)])
	check(lcut.phase == 1 and lcut.winding == 1, "anchored: crossings no longer turn the leaf")
	lw.global_position = Vector3(30, 0, 0)
	hl.step(0.1)
	check(lcut.phase == 1, "anchored: leaving home does not reset the cut")
	hl.handle_action("obs_anchor:pin")
	hl.step(0.1)
	check(lcut.at_start(), "anchor released while away: the cut resets")

	# ── seams: the corridor that closes after three corners ──
	var ring := scope_named("Ring")
	var pa := port(ring, "seam_a", "ring", "")
	var pb := port(ring, "seam_b", "ring", "")
	pa.position = Vector3(20, 0, 0)
	pb.position = Vector3(30, 0, 0)
	pb.rotation.y = PI / 2
	pa.link = pa.get_path_to(pb)
	pb.link = pb.get_path_to(pa)
	port(ring, "ring_exit", "ring", "hub", true)
	var rw := body_in(ring, Vector3(20, 0, 0.6))
	var hring := host_for(ring)
	check(hring.awake_ids() == PackedStringArray(["S-06"]) and pa.is_in_group(&"portal_seam"), "linked ports are seams and wake S-06")
	var heading_before := -rw.global_basis.z
	walk(hring, rw, [Vector3(20, 0, 0.3), Vector3(20, 0, -0.3)])
	check(rw.global_position.distance_to(Vector3(30.3, 0, 0)) < 0.01, "walked into seam A against its arrow: out of B, just in front of it (%s)" % str(rw.global_position))
	check((-rw.global_basis.z).distance_to(Basis(Vector3.UP, PI / 2 + PI) * heading_before) < 0.01, "the body turned with the seam")
	check(hring.system("S-06").seam_trips == 1, "one trip through the seam")
	walk(hring, rw, [Vector3(30.6, 0, 0), Vector3(30.9, 0, 0)])
	check(hring.system("S-06").seam_trips == 1, "walking on from B does not bounce back")
	walk(hring, rw, [Vector3(30.3, 0, 0), Vector3(29.7, 0, 0)])
	check(hring.system("S-06").seam_trips == 2 and rw.global_position.distance_to(Vector3(20, 0, 0.3)) < 0.01, "the seam works both ways")
	check(pa.rule_warnings().is_empty(), "a mutual seam has no warnings")
	pb.link = NodePath("")
	check(has_issue(pa.rule_warnings(), "one-sided"), "a one-sided seam is flagged")

	# ── expressions ──
	var fx := FactExpression.new("tail_a.ends_with(\"LLLRR\")")
	check(fx.evaluate({"tail_a": "RLLLRR"}, false) == true and fx.evaluate({"tail_a": "LLRR"}, false) == false, "a turn sequence lock reads the tail")
	check(FactExpression.new("phase_x == 1").evaluate({}, null) == null, "a fact nobody publishes yet: the default comes back")
	check(FactExpression.check("phase_x == 1 and not anchored_x", PackedStringArray(["phase_x"])).contains("anchored_x"), "check names an unknown fact")
	check(FactExpression.check("tail_a.ends_with(\"LL\") or abs(winding_a) > 2", PackedStringArray(["tail_a", "winding_a"])) == "", "methods, calls and strings are not facts")
	check(QuantumRule_key("Room-302 Layout") == "room_302_layout", "piece ids become fact names")
	var odd := FactSwitch3D.new()
	odd.name = "Odd"
	odd.expression = "phase_nowhere == 1"
	atrium.add_child(odd)
	hs.attach(atrium)
	check(has_issue(hs.audit(), "phase_nowhere"), "host audit: a reader naming a fact no rule publishes")

	# ── the room badge ──
	var mixed := scope_named("MixedRoom")
	sector(mixed, "m", ["A", "B"], QuantumSubject.Lifecycle.CYCLIC_ORDER)
	var mc := BranchCutPlane3D.new()
	mc.axis_id = "m"
	mixed.add_child(mc)
	var probe := ActiveRulesProbe3D.new()
	probe.max_rules = 1
	mixed.add_child(probe)
	var hm := host_for(mixed)
	probe.refresh()
	check(probe.rule_ids() == PackedStringArray(["S-02", "S-06"]), "the badge lists the rules the room wakes")
	check(not probe.report.warnings.is_empty() and str(probe.report.warnings[0]).contains("2 resident rules"), "more rules than max_rules in one room: warned")
	check(probe.badge_text().contains("S-06") and not probe.get_node("Badge").visible, "badge text drawn; hidden in the game until F2")
	hm.set_debug_visible(true)
	check(probe.get_node("Badge").visible and mc.get_node("RuleGizmo").visible, "debug on (F2): rule drawings show")
	hm.set_debug_visible(false)
	check(not mc.get_node("RuleGizmo").visible, "debug off: hidden again")

	# ── rules and readers inside a shape kept out of the tree ──
	# The morning room that is not there yet: a sector whose second shape holds a cut, a gauge and
	# a gate. Built whole, then added (everything enters the tree once, as a loaded scene does).
	var later := scope_named("LaterRoom")
	var lay := ObservedSector3D.new()
	lay.name = "Lay"
	lay.sector_id = "lay"
	lay.variant_names = PackedStringArray(["Before", "After"])
	var before := Node3D.new()
	before.name = "Before"
	lay.add_child(before)
	var after := Node3D.new()
	after.name = "After"
	lay.add_child(after)
	var lq := QuantumSubject.new()
	lq.name = "Quantum"
	lq.lifecycle = QuantumSubject.Lifecycle.ONE_SHOT_LOCK
	lq.collapse_variant = "After"
	lq.confirm = QuantumSubject.Confirm.RITUAL
	lq.superposed = false
	lq.zone = "later"
	lay.add_child(lq)
	var lc := BranchCutPlane3D.new()
	lc.name = "Cut"
	lc.axis_id = "later"
	after.add_child(lc)
	var lg := PhaseIndicator3D.new()
	lg.name = "Gauge"
	lg.expression = "phase_later"
	lg.style = PhaseIndicator3D.Style.TINT
	after.add_child(lg)
	var lsw := FactSwitch3D.new()
	lsw.name = "Sheet"
	lsw.expression = "phase_later == 1"
	lsw.variant_names = PackedStringArray(["Shut", "Open"])
	lsw.swap_unseen = false
	for v in ["Shut", "Open"]:
		var n := Node3D.new()
		n.name = v
		lsw.add_child(n)
	after.add_child(lsw)
	later.add_child(lay)
	check(lay.variant_name() == "Before" and not after.is_inside_tree(), "the second shape waits out of the tree")
	check(WorldRuleHost.tagged_in(later, PackedStringArray(["branch_cut"])) == [lc] and WorldRuleHost.shapes_out_of_tree(later).get(after) == lay,
		"tagged_in looks inside shapes kept out of the tree (and knows who keeps them)")
	var hx := host_for(later)
	check(hx.awake_ids() == PackedStringArray(["S-02", "S-06"]), "a cut that is not there yet still wakes the spin rule")
	check(hx.readers.has(lg) and hx.readers.has(lsw) and hx.reader_key(lsw) == "Lay/After/Sheet", "its readers are taken, named by the path they will have")
	hx.set_debug_visible(true)
	check(lc.get_node("RuleGizmo").visible, "F2 shows the drawings of shapes out of the tree too")
	hx.set_debug_visible(false)
	var snap_out := hx.capture()
	check(snap_out.readers.has("Lay/After/Sheet"), "captured while out of the tree")
	lc.cross(1)   # the leaf turned (as a lap would, once the shape is in)
	check(hx.system("S-02").director.collapse("lay") and after.is_inside_tree() and str(later.get_path_to(lsw)) == hx.reader_key(lsw),
		"the ritual brings the shape in: the reader's key is now its real path")
	hx.step(0.1)
	check(hx.fact("phase_later") == 1 and lsw.current_name() == "Open", "in the tree: the gate reads the cut")
	hx.restore(snap_out)
	check(lsw.current_name() == "Shut", "a snapshot taken out of the tree restores it in the tree")

	# ── mirror frustum anchor verifies reflected sightline & probe collects anchor warnings ──
	var mroom := scope_named("MirrorAnchorRoom")
	var mtarget := sector(mroom, "mtarget", ["A", "B"], QuantumSubject.Lifecycle.CYCLIC_ORDER)
	mtarget.position = Vector3(0, 0, 4)
	port(mroom, "mexit", "mroom", "out", true)
	var mir := RelayMirror3D.new()
	mir.name = "Mir"
	mir.reflect = false
	mir.position = Vector3(0, 0, -2)
	mir.size = Vector2(1.0, 1.4)
	var swivel := Node3D.new()
	swivel.name = "Swivel"
	swivel.position = Vector3(0, 1.3, 0)
	mir.add_child(swivel)
	mroom.add_child(mir)
	var ma := QuantumAnchor3D.new()
	ma.anchor_id = "m_anchor"
	ma.mode = QuantumAnchor3D.Mode.MIRROR_FRUSTUM
	ma.reach = 5.0
	mroom.add_child(ma)
	ma.targets = [ma.get_path_to(mtarget)]
	ma.mirror = ma.get_path_to(mir)
	var mprobe := ActiveRulesProbe3D.new()
	mroom.add_child(mprobe)
	var hm2 := host_for(mroom)
	hm2.eye_provider = func(): return Transform3D(Basis.IDENTITY, Vector3(0, 1.4, 0)) # facing -Z into mirror
	hm2.step(0.1)
	check(hm2.fact("anchored_mtarget") == true, "mirror frustum anchors target when mirror reflects it")
	mir.turn_deg = 60.0 # turned away so target is no longer reflected in the glass
	hm2.step(0.1)
	check(hm2.fact("anchored_mtarget") == false, "mirror frustum lets go when mirror does not reflect target")
	ma.targets = []
	mprobe.refresh()
	check(has_issue(mprobe.report.warnings, "needs at least one target"), "probe surfaces QuantumAnchor3D warnings")
	check(WorldRuleHost.published_facts_in(later).has("phase_later") and WorldRuleHost.published_facts_in(later).has("variant_lay"),
		"published_facts_in collects facts from awake/out-of-tree rule nodes")

	if FileAccess.file_exists(probe_file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(probe_file))
	# ── Wave 0: phase_priority ordering, FactExpression cache, one_way, hysteresis, mirror FactSwitch, S-02 room_unanchored, Dock registry ──
	# 1) phase_priority: even with reversed registry [S-06, S-02], S-02 (Sensor=10) runs before S-06 (World=50)
	WorldRuleHost.override_registry(PackedStringArray([
		"res://gameplay/topology/SpinRule.gd",
		"res://gameplay/observation/QuantumRule.gd",
	]))
	var hprio := host_for(lock_room)
	check(hprio.awake_ids() == PackedStringArray(["S-02", "S-06"])
		and hprio.system("S-02").phase_priority() == WorldRuleSystem.PHASE_SENSOR
		and hprio.system("S-06").phase_priority() == WorldRuleSystem.PHASE_WORLD,
		"phase_priority orders S-02 (Sensor=10) before S-06 (World=50) regardless of registry order")
	WorldRuleHost.override_registry(PackedStringArray())

	# 2) FactExpression cached evaluation & source mutation
	var fxc := FactExpression.new("phase_a == 1 and not anchored_a")
	check(fxc.evaluate({"phase_a": 1, "anchored_a": false}, false) == true
		and fxc.evaluate({"phase_a": 1, "anchored_a": true}, false) == false
		and fxc.evaluate({"phase_a": 1}, null) == null,
		"FactExpression cached eval handles changing values and missing facts")
	fxc.source = "phase_a + 2"
	check(fxc.evaluate({"phase_a": 3}, 0) == 5, "FactExpression recompiles when source changes")

	# 3) PortalPort3D.one_way enforced in SpinRule.follow()
	pb.link = pb.get_path_to(pa)
	pa.one_way = true
	check(pa.can_carry() and not pb.can_carry(), "one_way seam allows forward carry and blocks reverse")
	var trips_before: int = hring.system("S-06").seam_trips
	rw.global_position = Vector3(20, 0, 0.6)
	hring.system("S-06").lose_track()
	hring.step(0.1)
	walk(hring, rw, [Vector3(20, 0, 0.3), Vector3(20, 0, -0.3)])
	check(hring.system("S-06").seam_trips == trips_before + 1, "one_way seam carries forward A -> B")
	walk(hring, rw, [Vector3(30.3, 0, 0), Vector3(29.7, 0, 0)])
	check(hring.system("S-06").seam_trips == trips_before + 1, "one_way seam blocks reverse B -> A")
	pb.link = NodePath("")
	check(not has_issue(pa.rule_warnings(), "one-sided"), "one_way seam with one-sided link emits no one-sided warning")
	pa.one_way = false

	# 4) BranchCutPlane3D hysteresis anti-scrubbing
	var hroom := scope_named("HysteresisRoom")
	var hcut := BranchCutPlane3D.new()
	hcut.name = "HCut"
	hcut.axis_id = "hyst"
	hcut.modulus = 2
	hcut.hysteresis = 0.25
	hroom.add_child(hcut)
	var hgauge := PhaseIndicator3D.new()
	hgauge.expression = "phase_hyst"
	hroom.add_child(hgauge)
	var hw := body_in(hroom, Vector3(0, 0, -0.1))
	var hh := host_for(hroom)
	hh.step(0.1)
	walk(hh, hw, [Vector3(0, 0, 0.1), Vector3(0, 0, -0.1), Vector3(0, 0, 0.1), Vector3(0, 0, -0.1)])
	check(hcut.winding == 1 and hcut.phase == 1, "hysteresis blocks repeated jitter inside ±0.25m deadband (winding=%d)" % hcut.winding)
	walk(hh, hw, [Vector3(0, 0, 0.35), Vector3(0, 0, -0.35)])
	check(hcut.winding == 0 and hcut.phase == 0, "clearing hysteresis deadband re-arms cut cleanly")

	# 5) FactSwitch3D mirror sightline consistency via reader_context()
	var fsroom := scope_named("MirrorSwitchRoom")
	var fscut := BranchCutPlane3D.new()
	fscut.axis_id = "msw"
	fsroom.add_child(fscut)
	var fsgauge := PhaseIndicator3D.new()
	fsgauge.expression = "phase_msw"
	fsroom.add_child(fsgauge)
	var fsmir := RelayMirror3D.new()
	fsmir.name = "Mir"
	fsmir.reflect = false
	fsmir.position = Vector3(0, 0, -2)
	fsmir.size = Vector2(1.2, 1.6)
	var fsswivel := Node3D.new()
	fsswivel.name = "Swivel"
	fsswivel.position = Vector3(0, 1.3, 0)
	fsmir.add_child(fsswivel)
	fsroom.add_child(fsmir)
	var fsanchor := QuantumAnchor3D.new()
	fsanchor.anchor_id = "fs_a"
	fsanchor.mode = QuantumAnchor3D.Mode.STATIC_SNAPSHOT
	fsanchor.engaged = false
	fsroom.add_child(fsanchor)
	var fssw := FactSwitch3D.new()
	fssw.name = "MirrorDoor"
	fssw.expression = "phase_msw == 1"
	fssw.variant_names = PackedStringArray(["Shut", "Open"])
	fssw.swap_unseen = true
	fssw.position = Vector3(0, 0, 4)
	for v in ["Shut", "Open"]:
		var n := Node3D.new()
		n.name = v
		fssw.add_child(n)
	fsroom.add_child(fssw)
	var hfs := host_for(fsroom)
	hfs.eye_provider = func(): return Transform3D(Basis.IDENTITY, Vector3(0, 1.4, 0)) # facing -Z into mirror, back to door
	fscut.cross(1)
	hfs.step(0.1)
	check(fssw.index == 0 and fssw.pending == 1, "FactSwitch3D waits while visible in RelayMirror3D behind player")
	fsmir.turn_deg = 60.0
	hfs.step(0.1)
	check(fssw.index == 1 and fssw.pending == -1, "FactSwitch3D swaps once mirror turns away")

	# 6) S-02 peripheral FOV & room_unanchored with strong light + normalized IDs
	var lroom := scope_named("LightAnchorRoom")
	var lsec := sector(lroom, "Vault-Door", ["Wall", "Door"], QuantumSubject.Lifecycle.CYCLIC_ORDER)
	port(lroom, "lexit", "lroom", "out", true)
	var llamp := SwitchLamp3D.new()
	llamp.lamp_id = "main_lamp"
	llamp.lit = true
	llamp.hold_range = 5.0
	llamp.glow_range = 8.0
	llamp.position = Vector3(0, 1.5, 1.0)
	lroom.add_child(llamp)
	var hlight := host_for(lroom)
	var ld: ObservationDirector = hlight.system("S-02").director
	hlight.step(0.1)
	check(ld.effective_view_half_angle() >= 52.0, "ObservationDirector widens view_half_angle (>= 52°) against peripheral pop-in")
	check(hlight.fact("room_unanchored") == false, "strong holding light anchors the room (room_unanchored=false)")
	llamp.lit = false
	hlight.step(0.1)
	check(hlight.fact("room_unanchored") == true, "light off: room_unanchored returns to true")
	ld.anchored["Vault-Door"] = true
	check(ld.is_anchored("vault_door") and ld.is_anchored("Vault-Door"), "is_anchored normalizes fact IDs consistently")
	ld.anchored["Vault-Door"] = false

	# 7) ArchBuilder rule_modifier_panel data-driven registry checks
	var panel_script := load("res://addons/archbuilder/rule_modifier_panel.gd") as Script
	var panel: Node = panel_script.new()
	var specs: Array = panel.registered_specs()
	var keys := specs.map(func(x): return str(x.key))
	check(keys.has("subject") and keys.has("socket"), "Dock registry includes QuantumSubject and PinSocket3D")
	var sock_spec: Dictionary = specs.filter(func(x): return str(x.key) == "socket")[0]
	check(str(sock_spec.label) == "铜元/木楔槽", "PinSocket3D label fixed to 铜元/木楔槽")
	var ind_spec: Dictionary = specs.filter(func(x): return str(x.key) == "indicator")[0]
	var style_field: Dictionary = (ind_spec.fields as Array).filter(func(f): return str(f.prop) == "style")[0]
	check((style_field.items as Array).size() == 4, "PhaseIndicator3D style enum exposes all 4 modes")
	var sec_spec: Dictionary = specs.filter(func(x): return str(x.key) == "sector")[0]
	check(str(panel._build_hint_text(lsec, sec_spec)).contains("variant_vault_door"), "Dock Fact hint applies FactExpression.sanitize_id")
	panel.free()

	print("world rule host: %s (%d failed)" % ["OK" if failed == 0 else "FAILED", failed])
	quit(1 if failed > 0 else 0)

static func QuantumRule_key(id: String) -> String:
	return (load("res://gameplay/observation/QuantumRule.gd") as GDScript).call("key", id)
