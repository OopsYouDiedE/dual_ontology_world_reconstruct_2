extends SceneTree
## Environment field (framework/environment + world/environment + world/instruments):
## sampling, room graph and doorway blending, draught, floor tide, metric zones (pendulum
## period from g_eff, co-located clocks), boundary pulses, custodian wake springing a latch,
## loop corridor, anchor-zone cavity / collapse and chime sweep, and the environment audit.
##   Godot --headless --path . -s res://tests/world/env_field_test.gd

const EnvSystem := preload("res://framework/environment/AcademyEnvironmentSystem.gd")
const EnvAudit := preload("res://framework/level/AcademyEnvironmentAudit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const Wall := preload("res://world/building/recipes/Walls/SmartWall3D.gd")
const FloorZone := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")
const Mover := preload("res://world/structure/LevelMover3D.gd")

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func rect(w: float, d: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-w / 2, -d / 2), Vector2(w / 2, -d / 2), Vector2(w / 2, d / 2), Vector2(-w / 2, d / 2)])

func add(parent: Node, n: Node, pos := Vector3.ZERO) -> Node:
	parent.add_child(n)
	if n is Node3D:
		n.position = pos
	return n

func room(s: Node, id: String, centre: Vector3, w: float, d: float) -> void:
	var f = FloorZone.new()
	f.room_id = id
	f.polygon = rect(w, d)
	f.name = "Floor_" + id
	add(s, f, centre)

func wall(s: Node, a: Vector2, b: Vector2, openings: Array[Dictionary] = []) -> Node:
	var w = Wall.new()
	w.end_point = Vector3(b.x - a.x, 0, b.y - a.y)
	w.wall_height = 3.0
	w.wall_thickness = 0.2
	w.grid_snap = 0.0
	w.openings = openings
	return add(s, w, Vector3(a.x, 0, a.y))

func run() -> void:
	# Two rooms: west (x 0–6) and east (x 6–12), z 0–6, door in the middle of x = 6.
	var s: Node3D = Structure.new()
	s.name = "EnvTest"
	root.add_child(s)
	room(s, "west", Vector3(3, 0, 3), 6, 6)
	room(s, "east", Vector3(9, 0, 3), 6, 6)
	wall(s, Vector2(6, 0), Vector2(6, 6), [{"from": 2.4, "to": 3.6, "bottom": 0.0, "top": 2.2}])
	var door: Node3D = Mover.new()
	door.plan_size = Vector2(0.2, 1.2)
	door.open_offset = Vector3(0, 0, 1.3)
	door.duration = 0.1
	add(s, door, Vector3(6, 0, 3))
	var outer := wall(s, Vector2(0, 0), Vector2(0, 6), [{"from": 2.5, "to": 3.5, "bottom": 0.0, "top": 2.2, "open": false}])
	var climate = add(s, load("res://world/environment/EnvClimate3D.gd").new(), Vector3(0.5, 0, 0.5))
	var pocket = add(s, load("res://world/environment/EnvGaussPocket3D.gd").new(), Vector3(3, 0, 3))
	pocket.peak = 1.0
	pocket.sigma = 0.8
	pocket.centre_height = 0.8
	await frames(3)
	var sys := EnvSystem.of(s)
	sys.refresh()
	check(sys != null and sys.get_parent() == s and s.get_node_or_null(EnvSystem.NODE_NAME) != null, "one field system per scene, an internal child of the scene root")
	check(sys.graph.rooms.size() == 2 and sys.graph.portals.size() == 2, "room graph: 2 rooms, 1 inner door + 1 outer door (%d rooms, %d portals)" % [sys.graph.rooms.size(), sys.graph.portals.size()])
	var inner: Dictionary = sys.graph.portals.filter(func(p): return p.b >= 0)[0]
	check(inner.mover == door, "the door mover sits in the inner opening")
	# Closed door: nothing spreads; open: the east room gets a share.
	var east_probe := Vector3(9.5, 0.8, 3)
	check(sys.sample(east_probe).phi < 0.01, "closed door: conductance 0, the east room stays clear (φ %.3f)" % sys.sample(east_probe).phi)
	door.open()
	await create_timer(0.3).timeout
	sys.refresh()
	var phi_open := sys.sample(east_probe).phi
	check(phi_open > 0.02, "open door: the field diffuses along the room graph (φ %.3f)" % phi_open)
	var at_pocket := sys.sample(Vector3(3, 0.8, 3))
	check(at_pocket.phi > 0.95 and at_pocket.room_id == "west", "pocket centre φ ≈ peak (%.2f) in room 'west'" % at_pocket.phi)
	var side := sys.sample(Vector3(3.6, 0.8, 3))
	check(side.grad_phi.x < -0.1, "−∇φ points away from the pocket centre (∇φx %.2f)" % side.grad_phi.x)
	# Doorway band: continuous across the opening (no jump > 50 % between 5 cm steps).
	var prev := sys.sample(Vector3(5.4, 0.8, 3)).phi
	var smooth := true
	var x := 5.45
	while x <= 6.6:
		var v := sys.sample(Vector3(x, 0.8, 3)).phi
		if absf(v - prev) > maxf(0.05, prev * 0.5):
			smooth = false
		prev = v
		x += 0.05
	check(smooth, "doorway band: φ changes smoothly through the opening")
	# Draught: the outer door is shut → still air; opening it blows inward.
	check(sys.sample(Vector3(1, 1, 3)).draught_free, "all openings closed to the outside: no draught (rule 04's premise)")
	var ops: Array[Dictionary] = [{"from": 2.5, "to": 3.5, "bottom": 0.0, "top": 2.2, "open": true}]
	outer.openings = ops
	sys.refresh()
	var w := sys.sample(Vector3(1, 1, 3))
	check(not w.draught_free and w.wind.x > 0.1, "open outside door: draught blows inward (wind %s)" % str(w.wind))
	# Metric: g from the pendulum period; co-located clocks agree, time_rate only shows remotely.
	var zone = add(s, load("res://world/environment/EnvMetricZone3D.gd").new(), Vector3(9, 0, 3))
	zone.polygon = rect(6, 6)
	zone.hall_pendulum_period = 8.1
	zone.time_rate = 0.0
	sys.refresh()
	var m := sys.sample(Vector3(9, 1, 3))
	check(absf(m.g_magnitude() - 7.365) < 0.01 and absf(m.pendulum_period(12.24) - 8.1) < 0.01, "g_eff 7.37 m/s² ⇒ 12.24 m pendulum 8.1 s (g %.3f)" % m.g_magnitude())
	check(absf(sys.sample(Vector3(3, 1, 3)).pendulum_period(12.24) - 7.02) < 0.01, "standard gravity: 7.02 s")
	var clock_e = add(s, load("res://world/instruments/CorridorClock3D.gd").new(), Vector3(9, 2, 0.2))
	var clock_w = add(s, load("res://world/instruments/CorridorClock3D.gd").new(), Vector3(3, 2, 0.2))
	await frames(2)
	clock_e.sample_now()
	clock_w.sample_now()
	sys.elapsed += 30.0
	await create_timer(0.5).timeout
	clock_e.sample_now()
	clock_w.sample_now()
	check(clock_e.stopped and not clock_e.ticking and not clock_w.stopped, "time_rate 0: that room's clock stops and falls silent; the other runs")
	check(clock_w.in_step() and not clock_e.in_step(), "only the remote comparison with the tower shows it (stopped %s vs tower %s)" % [clock_e.reading_text(), sys.clock_text()])
	# Floor tide: rises at its rate; P5 audit catches a too-fast rise.
	var tide = add(s, load("res://world/environment/EnvFloorTide3D.gd").new(), Vector3(3, 0, 3))
	tide.polygon = rect(6, 6)
	tide.start_height = 0.05
	tide.rise_rate = 0.04
	sys.refresh()
	var t0: float = tide.env_tide_height(sys.elapsed)
	check(absf(tide.env_tide_height(sys.elapsed + 10.0) - t0 - 0.4) < 0.001, "floor tide rises 0.04 m/s")
	check(sys.sample(Vector3(4.5, 0.05, 1)).phi > 0.5 and sys.sample(Vector3(4.5, 1.9, 1)).phi < 0.3, "below the tide line the heavy layer counts in φ, above it does not")
	# Boundary pulse: 1.8 s wind-up (window trembles) before the sound.
	var horn = add(s, load("res://world/environment/EnvBoundaryEmitter3D.gd").new(), Vector3(-1, 0, 3))
	horn.phase_offset = 0.0
	check(horn.envelope(0.5).telegraph and not horn.envelope(2.5).telegraph and horn.envelope(2.5).pressure == 1.0 and horn.envelope(20.0).pressure == 0.0, "pulse: wind-up first (telegraph), then full pressure, then quiet")
	# Custodian wake springs a latch the player shut by hand (rule 07).
	var latch = add(door, load("res://world/instruments/EnvLatch3D.gd").new(), Vector3(0, 1, 0.2))
	await frames(2)
	latch.shut_by_hand()
	await create_timer(0.3).timeout
	check(not door.is_open and latch.closed_by_hand, "shut by hand: the latch holds")
	var cust = add(s, load("res://world/environment/CustodianPresence3D.gd").new(), Vector3(6, 0, 1.5))
	cust.path = PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, 3)])
	cust.speed = 2.0
	sys.refresh()
	await create_timer(2.2).timeout
	check(latch.sprung and door.is_open and latch.reopened_after_hand(), "the custodian's undispersed wake springs it open (rule 07)")
	check(cust.get_node("UnownedShadow").cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and cust.get_node("GlassFigure").layers == 1 << 19, "custodian: shadow-only caster + glass-only figure")
	# Loop corridor carries a walker back one segment.
	var walker := Node3D.new()
	walker.add_to_group(&"env_tracked_body")
	add(s, walker, Vector3(20, 0, 0.5))
	var loop = add(s, load("res://world/environment/EnvLoopCorridor3D.gd").new(), Vector3(20, 0, 0))
	loop.segment_length = 4.0
	sys.refresh()
	walker.global_position = Vector3(20, 0, 8.6)
	await frames(3)
	check(loop.loop_count == 1 and absf(walker.global_position.z - 4.6) < 0.01, "loop corridor: past the last-but-one segment you are carried back one segment (z %.2f)" % walker.global_position.z)
	# Anchor zone: cavity → collapse, and the chime sweeps the unbraced.
	var az = add(s, load("res://world/environment/EnvAnchorZone3D.gd").new(), Vector3(30, 0, 3))
	az.polygon = rect(6, 6)
	az.cavity_grace = 0.6
	var item := Node3D.new()
	add(s, item, Vector3(30, 0, 3))
	var tag = add(item, load("res://world/environment/EnvVolumeItem3D.gd").new())
	tag.volume_class = "medium"
	var bearing := wall(s, Vector2(27, 6), Vector2(33, 6))
	var bw: Array[NodePath] = [az.get_path_to(bearing)]
	az.bearing_walls = bw
	sys.refresh()
	await frames(3)
	check(az.slots.size() == 1, "anchor zone records its occupied slots")
	var opened := [false]
	var collapsed := [false]
	az.cavity_opened.connect(func(_i): opened[0] = true)
	az.cavity_collapsed.connect(func(_i): collapsed[0] = true)
	item.set_meta(&"carried", true)
	await create_timer(0.3).timeout
	check(opened[0] and not collapsed[0], "taking the item opens a cavity")
	item.remove_meta(&"carried")
	await create_timer(0.3).timeout
	check(az.open_cavities().is_empty(), "putting a same-class item back settles it")
	item.set_meta(&"carried", true)
	await create_timer(1.0).timeout
	check(collapsed[0] and az.collapsed, "left empty past the grace time, the zone collapses (H4)")
	var swept := []
	az.swept.connect(func(b): swept.append(b))
	walker.global_position = Vector3(30, 0, 3)
	var braced_one := Node3D.new()
	braced_one.add_to_group(&"env_tracked_body")
	add(s, braced_one, Vector3(30, 0, 5.6))
	sys.ring_chime()
	check(swept.has(walker) and not swept.has(braced_one), "the chime sweeps whoever stands free in the zone; pressed to the bearing wall you stay (H6)")
	# Environment audit.
	var rep := EnvAudit.validate(s)
	check(rep.checked.has("F1") and rep.checked.has("P5"), "environment audit runs F1–F8 and P5 (%s)" % ", ".join(rep.checked))
	check(rep.errors.any(func(e): return e.begins_with("F5")), "F5: an anchor zone without small / large replacements fails")
	tide.rise_rate = 0.08
	check(EnvAudit.validate(s).errors.any(func(e): return e.begins_with("P5")), "P5: a tide rising faster than 0.05 m/s fails")
	climate.queue_free()
	await frames(2)
	check(EnvAudit.validate(s).errors.any(func(e): return e.begins_with("env.climate")), "a field without its EnvClimate3D fails")
	print("env_field_test: %d failed" % failed)
	quit(1 if failed > 0 else 0)
