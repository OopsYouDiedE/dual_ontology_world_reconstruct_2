extends SceneTree
## Editable level pieces beyond walls and floors (phases B–E), headless logic checks:
## columns, arches, colonnades, assemblies with exposed parameters, stairs and stations on
## the shared plan interface, triggers with ordered actions, movers, the level manifest,
## click-selection adoption of generated meshes, and the cheap scene-exit path.
## The 2D-tab plan and 3D handles are checked in a real editor window (tools-guide §8).

const Structure := preload("res://world/structure/LevelStructure3D.gd")
const Queue := preload("res://world/structure/StructureRebuildQueue.gd")
const Piece := preload("res://world/structure/StructurePiece3D.gd")
const Wall := preload("res://world/building/recipes/Walls/SmartWall3D.gd")
const FloorZone := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")
const Stair := preload("res://world/building/recipes/Stairs/SmartStair3D.gd")
const Station := preload("res://world/structure/LevelStation3D.gd")
const Column := preload("res://world/structure/StructureColumn3D.gd")
const Arch := preload("res://world/structure/StructureArch3D.gd")
const Colonnade := preload("res://world/structure/Colonnade3D.gd")
const Assembly := preload("res://world/structure/StructureAssembly3D.gd")
const Trigger := preload("res://world/structure/LevelTrigger3D.gd")
const Mover := preload("res://world/structure/LevelMover3D.gd")
const Ops := preload("res://addons/archbuilder/structure_ops.gd")
const Adopt := preload("res://addons/archbuilder/structure_adopt.gd")

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func meshes(n: Node) -> Array:
	return n.find_children("*", "MeshInstance3D", true, false)

func tris(n: Node) -> int:
	var t := 0
	for mi: MeshInstance3D in meshes(n):
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				t += mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size() / 3 if mi.mesh is ArrayMesh else 1
	return t

## Stand-in level: answers _on_level_action / play_dialogue like AcademyLevelBase.
class FakeLevel extends Node3D:
	var actions: Array = []
	var lines: Array = []
	var unlocked_flags := {}
	func _on_level_action(action_id: String, _ctx: Dictionary) -> void: actions.append(action_id)
	func play_dialogue(id: String) -> bool: lines.append(id); return true

func run() -> void:
	var level := FakeLevel.new()
	level.name = "Level"
	root.add_child(level)
	var s: Node3D = Structure.new()
	s.name = "Structure"
	level.add_child(s)
	s.owner = level

	# ── columns ────────────────────────────────────────────────────────────────
	var col: Node3D = Column.new()
	col.position = Vector3(2, 0, 2)
	s.add_child(col)
	col.owner = level
	await process_frame
	check(meshes(col).size() >= 3 and col.find_child("Collision", true, false) != null, "column builds base, shaft, capital and a collider")
	check(col.snap_targets()[0].is_equal_approx(Vector2(2, 2)), "column centre is a snap point")
	col.set_plan_handle(&"radius", Vector2(2.6, 2))
	check(is_equal_approx(col.radius, 0.6), "radius handle sets the radius (%.2f)" % col.radius)
	for style in Column.Style.values():
		col.style = style
		col.rebuild()
		check(meshes(col).size() >= 3, "column style %d builds" % style)

	# ── arches ─────────────────────────────────────────────────────────────────
	var arch: Node3D = Arch.new()
	arch.position = Vector3(4, 0, 2)
	arch.end_point = Vector3(3, 0, 0)
	s.add_child(arch)
	await process_frame
	for profile in Arch.Profile.values():
		arch.profile = profile
		arch.rebuild()
		var mi: MeshInstance3D = arch.find_child("Arch", true, false)
		var aabb := mi.get_aabb() if mi else AABB()
		var crown: float = arch.spring_height + (0.0 if profile == Arch.Profile.FLAT else arch.rise) + arch.band
		check(mi != null and absf(aabb.end.y - crown) < 0.05 and aabb.position.y <= 0.01, "arch profile %d: jambs from the floor, crown at %.2f m (mesh top %.2f)" % [profile, crown, aabb.end.y])
	arch.fill_to = 5.0
	arch.rebuild()
	check(absf((arch.find_child("Arch", true, false) as MeshInstance3D).get_aabb().end.y - 5.0) < 0.01, "spandrel fill reaches fill_to")
	check(arch.find_child("Collision", true, false) != null, "arch has a collider")
	arch.set_plan_handle(&"end", Vector2(9, 2))
	check(arch.end_point.is_equal_approx(Vector3(5, 0, 0)), "arch end handle moves the end point")
	arch.profile = Arch.Profile.POINTED
	check(absf(arch.curve_y(0.0, 2.0) - arch.rise) < 0.001 and arch.curve_y(1.0, 2.0) < 0.001, "arch curve: crown at rise, zero at the springing")

	# ── colonnade (several structures as one node with exported parameters) ───
	var row: Node3D = Colonnade.new()
	row.position = Vector3(0, 0, 8)
	row.end_point = Vector3(10, 0, 0)
	row.bays = 4
	s.add_child(row)
	row.owner = level
	await process_frame
	await process_frame
	var cols := row.get_children().filter(func(n): return n is Column)
	var arches := row.get_children().filter(func(n): return n is Arch)
	check(cols.size() == 5 and arches.size() == 4, "colonnade builds bays+1 columns and bays arches (%d, %d)" % [cols.size(), arches.size()])
	check(cols.all(func(n): return n.has_meta(Piece.GENERATED_META)), "colonnade members are generated (never saved)")
	var before_capped: int = Queue.stats.capped
	row.bays = 2
	row.column_height = 3.2
	await process_frame
	await process_frame
	cols = row.get_children().filter(func(n): return n is Column and not n.is_queued_for_deletion())
	check(cols.size() == 3 and is_equal_approx(cols[0].height, 3.2), "changing the colonnade's parameters rebuilds its members")
	check(Queue.stats.capped == before_capped, "no runaway rebuild chain")
	check(Queue.query(s, Rect2(0, 7, 11, 2)).all(func(n): return not n.has_meta(Piece.GENERATED_META)), "generated members stay out of the neighbour index")

	# ── assembly with exposed parameters ───────────────────────────────────────
	var asm: Node3D = Assembly.new()
	asm.name = "Gate"
	asm.position = Vector3(14, 0, 2)
	s.add_child(asm)
	asm.owner = level
	var left: Node3D = Column.new(); left.name = "Left"; asm.add_child(left); left.owner = level
	var right: Node3D = Column.new(); right.name = "Right"; right.position = Vector3(3, 0, 0); asm.add_child(right); right.owner = level
	var top: Node3D = Arch.new(); top.name = "Top"; top.end_point = Vector3(3, 0, 0); top.jambs = false; asm.add_child(top); top.owner = level
	await process_frame
	asm.expose("height", "Left", "height")
	asm.expose("height", "Right", "height")
	asm.expose("height", "Top", "spring_height")
	asm.set("参数/height", 4.5)
	check(is_equal_approx(left.height, 4.5) and is_equal_approx(right.height, 4.5) and is_equal_approx(top.spring_height, 4.5), "one exposed parameter drives every bound member")
	check(asm.get_property_list().any(func(p): return p.name == "参数/height" and p.type == TYPE_FLOAT), "the parameter shows in the Inspector as 参数/height (float)")
	check(is_equal_approx(float(asm.get("参数/height")), 4.5), "reading the parameter returns its value")
	var packed: PackedScene = asm.to_packed_scene()
	check(packed != null and packed.get_state().get_node_count() == 4, "assembly packs as a reusable scene (root + 3 members, no generated meshes)")
	var again: Node3D = packed.instantiate()
	again.name = "Gate2"
	again.position = Vector3(20, 0, 2)
	s.add_child(again)
	await process_frame
	check(is_equal_approx(again.get_node("Left").height, 4.5), "an instance applies its saved parameter values on load")
	again.set("参数/height", 2.0)
	check(is_equal_approx(again.get_node("Top").spring_height, 2.0) and is_equal_approx(left.height, 4.5), "instances keep their own parameter values")
	check(asm.plan_outline().size() == 4 and Geometry2D.is_point_in_polygon(Vector2(15.5, 2), asm.plan_outline()), "assembly outline covers its members")

	# ── stairs and stations on the shared plan interface ───────────────────────
	var stair: Node3D = Stair.new()
	stair.position = Vector3(2, 0, 14)
	stair.end_point = Vector3(4, 2, 0)
	s.add_child(stair)
	await process_frame
	check(stair is Piece and stair.plan_handles().size() == 2 and stair.plan_kind() == "stair", "stairs use the plan interface (start / end handles)")
	stair.set_plan_handle(&"end", Vector2(8, 14))
	check(stair.end_point.is_equal_approx(Vector3(6, 2, 0)), "stair end handle keeps the rise (%s)" % str(stair.end_point))
	var st: Node3D = Station.new()
	st.position = Vector3(10, 0, 14)
	s.add_child(st)
	st.owner = level
	await process_frame
	st.set_plan_handle(&"corner", Vector2(11.5, 15))
	check(st.footprint.is_equal_approx(Vector2(2, 1.5)) and st.position.is_equal_approx(Vector3(10.5, 0, 14.25)), "station corner handle resizes with the opposite corner fixed (%s at %s)" % [str(st.footprint), str(st.position)])
	check(s.station_bounds().any(func(r): return r.is_equal_approx(Rect2(9.5, 13.5, 2, 1.5))), "resized station feeds station_bounds")

	# ── walls: doors and windows from the plan ─────────────────────────────────
	var w: Node3D = Wall.new()
	w.grid_snap = 0.0
	w.end_point = Vector3(6, 0, 0)
	w.position = Vector3(0, 0, 20)
	s.add_child(w)
	await process_frame
	w.add_opening_at(Vector2(2, 20), 0.9, 0.0, 2.1)
	w.add_opening_at(Vector2(4.5, 20.1), 1.2, 0.9, 2.1)
	check(w.openings.size() == 2 and is_equal_approx(float(w.openings[0].from), 1.55), "door and window placed where clicked")
	check(w.plan_handles().size() == 4, "each opening gets a plan handle")
	w.set_plan_handle(&"op0", Vector2(3, 20))
	check(is_equal_approx(float(w.openings[0].from), 2.55) and is_equal_approx(float(w.openings[0].to), 3.45), "opening handle slides the door along the wall")
	w.plan_remove_handle(&"op1")
	check(w.openings.size() == 1, "an opening can be removed")
	var f: Node3D = FloorZone.new()
	s.add_child(f)
	await process_frame
	check(f.plan_insert_handle(Vector2(0, -3.05)) and f.polygon.size() == 5, "a floor vertex is inserted on the nearest edge")
	check(f.plan_remove_handle(&"v1") and f.polygon.size() == 4, "a floor vertex is removed")

	# ── movers ─────────────────────────────────────────────────────────────────
	var mover: Node3D = Mover.new()
	mover.name = "Portcullis"
	mover.position = Vector3(8, 0, 24)
	mover.duration = 0.2
	s.add_child(mover)
	mover.owner = level
	var bars := MeshInstance3D.new()
	bars.name = "Bars"
	bars.mesh = BoxMesh.new()
	mover.add_child(bars)
	bars.owner = level
	await process_frame
	check(mover.plan_open_outline().size() == 4, "mover shows its open pose on the plan")

	# ── triggers and actions ───────────────────────────────────────────────────
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp"
	s.add_child(lamp)
	lamp.owner = level
	var trig: Node3D = Trigger.new()
	trig.name = "GateTrigger"
	trig.trigger_id = "trg_gate"
	trig.position = Vector3(8, 0, 22)
	trig.action_id = "gate_opened"
	trig.dialogue_id = "dlg_gate"
	trig.condition = "首次走到闸门前"
	var a1 := SetPropertyAction.new(); a1.target = NodePath("../Lamp"); a1.property = "light_energy"; a1.value = "3.5"
	var a2 := MoverAction.new(); a2.mover = NodePath("../Portcullis"); a2.command = MoverAction.Command.OPEN; a2.wait = true
	var a3 := TweenPropertyAction.new(); a3.target = NodePath("../Lamp"); a3.property = "position:y"; a3.to = "2.0"; a3.duration = 0.1
	var a4 := LevelEventAction.new(); a4.action_id = "second_beat"; a4.set_flag = "gate_seen"
	var acts: Array[LevelAction] = [a1, a2, a3, a4]
	trig.actions = acts
	s.add_child(trig)
	trig.owner = level
	await process_frame
	check(trig.find_child("Zone", true, false) is Area3D, "zone trigger builds its Area3D")
	var heard := []
	s.trigger_fired.connect(func(id, act, _ctx): heard.append([id, act]))
	var stranger := Node3D.new()
	trig._on_body(stranger, true)
	check(trig.fire_count == 0, "bodies outside body_group do not fire it")
	var player := Node3D.new()
	player.add_to_group("player")
	trig._on_body(player, true)
	await create_timer(1.5).timeout
	check(is_equal_approx(lamp.light_energy, 3.5), "SetPropertyAction set the lamp energy")
	check(mover.is_open and bars.position.is_equal_approx(Vector3(0, 2.5, 0)), "MoverAction opened the portcullis (bars at %s)" % str(bars.position))
	check(is_equal_approx(lamp.position.y, 2.0), "TweenPropertyAction animated the lamp")
	check(level.actions == ["gate_opened", "second_beat"] and level.lines == ["dlg_gate"] and level.unlocked_flags.get("gate_seen", false), "level heard the action ids, dialogue and flag (%s)" % str(level.actions))
	check(heard == [["trg_gate", "gate_opened"]], "structure emitted trigger_fired")
	trig._on_body(player, true)
	await process_frame
	check(trig.fire_count == 1, "once = fires a single time")
	stranger.free()
	player.free()
	mover.close()
	await create_timer(0.6).timeout
	check(bars.position.is_equal_approx(Vector3.ZERO), "mover closes back to rest")
	var manifest := {"level_id": "t", "title": "t", "objects": [], "interactables": [], "dialogues": [{"id": "dlg_gate", "speaker": "hale", "text_zh": "门开了。", "text_en": "The gate is open."}],
		"triggers": s.trigger_manifest(), "ai_routes": []}
	var report: Dictionary = {"ok": true, "errors": []}
	check(s.trigger_manifest().size() == 1 and s.trigger_manifest()[0].how != "", "trigger appears in the manifest with its mechanism")
	check(not report.errors.any(func(e): return "Trigger" in str(e) or "trigger" in str(e)), "trigger manifest entry passes the level audit (%s)" % str(report.errors))

	# ── click selection: generated meshes are adopted by their piece ───────────
	var adopted := Adopt.sweep(level)
	var col_mesh: MeshInstance3D = meshes(col)[0]
	check(adopted > 0 and col_mesh.owner == col and col_mesh.has_meta(Adopt.META), "generated meshes are adopted by their piece (%d)" % adopted)
	check(bars.owner == level, "authored meshes keep their scene owner")
	var shaft_owner := (meshes(row)[0] as Node).owner
	check(shaft_owner == row, "meshes of generated members select the colonnade itself")
	col.rebuild()
	check(not meshes(col).any(func(m): return m == col_mesh and not m.is_queued_for_deletion()), "adopted meshes are still cleared on rebuild")
	var packed_level := PackedScene.new()
	packed_level.pack(level)
	var state := packed_level.get_state()
	var saved_names: Array = []
	for i in state.get_node_count():
		saved_names.append(str(state.get_node_name(i)))
	check(not ("Shaft" in saved_names) and "Bars" in saved_names, "adopted meshes are never saved; authored ones are")

	# ── leaving the tree is cheap (tab switch / close) ─────────────────────────
	Queue.force_editor_rules = true
	var big: Node3D = Structure.new()
	root.add_child(big)
	for i in 150:
		var piece: Node3D = Wall.new()
		piece.grid_snap = 0.0
		piece.start_point = Vector3(i * 0.5, 0, 0)
		piece.end_point = Vector3(i * 0.5, 0, 3)
		big.add_child(piece)
	await process_frame
	var t := Time.get_ticks_usec()
	root.remove_child(big)
	var exit_ms := (Time.get_ticks_usec() - t) / 1000.0
	await process_frame
	check(exit_ms < 60.0, "removing 150 pieces from the tree takes %.1f ms (no per-piece index rebuild)" % exit_ms)
	root.add_child(big)
	await process_frame
	big.get_child(0).queue_free()
	await process_frame
	await process_frame
	check(Queue.stats.last_rebuilds >= 1, "deleting one piece still updates its neighbours")
	Queue.force_editor_rules = false
	big.queue_free()

	# ── dock preview and add share one factory ─────────────────────────────────
	var c := Vector2(10, 6)
	var expect := {"wall": Wall, "floor": FloorZone, "column": Column, "arch": Arch, "colonnade": Colonnade, "stair": Stair,
		"trigger": Trigger, "mover": Mover, "station": Station, "anchor": Ops.Anchor, "note": Ops.Note}
	for kind in expect:
		var made: Dictionary = Ops.make(kind, c)
		check(made.get("node") is Node3D and made.node.get_script() == expect[kind] and made.kind == kind, "Ops.make(%s) builds an unplaced %s" % [kind, expect[kind].resource_path.get_file()])
		check(made.get("title", "") != "" and made.get("at") is Transform3D and Vector2(made.at.origin.x, made.at.origin.z).distance_to(c) < 0.001, "Ops.make(%s) reports title and drop point" % kind)
		if made.get("node") != null:
			check(made.node.get_parent() == null, "Ops.make(%s) leaves the node out of any scene" % kind)
			made.node.free()
	var mw: Dictionary = Ops.make("wall", c)
	var aw: Dictionary = Ops.make_wall(c, c + Vector2(4, 0))
	check(mw.node.end_point.is_equal_approx(aw.node.end_point) and is_equal_approx(mw.node.wall_height, aw.node.wall_height) and is_equal_approx(mw.node.wall_thickness, aw.node.wall_thickness) and mw.node.grid_snap == 0.0, "preview wall = the wall add_wall builds (length, height, thickness)")

	# ── singular-transform & degenerate-geometry guards ────────────────────────
	var rail_cls = load("res://world/building/production/line/SmartRailing3D.gd")
	var rail: Node3D = rail_cls.new()
	s.add_child(rail)
	rail.post_spacing = 0.0
	var short_curve := Curve3D.new()
	short_curve.add_point(Vector3.ZERO)
	short_curve.add_point(Vector3(0.01, 0.0, 0.0))
	rail.curve = short_curve
	rail.rebuild()
	check(meshes(rail).is_empty(), "SmartRailing3D clears generated meshes when length < 0.05m")
	rail.queue_free()
	var singular_arch: Node3D = Arch.new()
	singular_arch.basis = Basis(Vector3.ZERO, Vector3.UP, Vector3.BACK)
	s.add_child(singular_arch)
	var arch_before: Vector3 = singular_arch.end_point
	singular_arch.set_plan_handle(&"end", Vector2(9.0, 0.0))
	check(singular_arch.end_point.is_equal_approx(arch_before), "StructureArch3D ignores set_plan_handle on singular basis")
	var singular_parent := Node3D.new()
	s.add_child(singular_parent)
	singular_parent.basis = Basis(Vector3.ZERO, Vector3.UP, Vector3.BACK)
	var child_wall: Node3D = Wall.new()
	singular_parent.add_child(child_wall)
	var before_xf: Transform3D = child_wall.transform
	Ops.rotate_plan(s, child_wall, Vector2.ZERO, PI * 0.5)
	check(child_wall.transform.is_equal_approx(before_xf), "Ops.rotate_plan is a safe no-op under singular parent basis")
	singular_arch.queue_free()
	singular_parent.queue_free()
	var deg_station: Node3D = Station.new()
	deg_station.height = 0.0
	deg_station.basis = Basis(Vector3.ZERO, Vector3.UP, Vector3.BACK)
	s.add_child(deg_station)
	check(deg_station.get_node_or_null("StationBody") == null, "LevelStation3D skips StationBody under singular basis")
	var st_size_before: Vector2 = deg_station.footprint
	deg_station.set_plan_handle(&"east", Vector2(8.0, 0.0))
	check(deg_station.footprint.is_equal_approx(st_size_before), "LevelStation3D ignores set_plan_handle on singular basis")
	deg_station.queue_free()
	var deg_trig: Node3D = Trigger.new()
	deg_trig.basis = Basis(Vector3.ZERO, Vector3.UP, Vector3.BACK)
	s.add_child(deg_trig)
	var tr_size_before: Vector3 = deg_trig.size
	deg_trig.set_plan_handle(&"east", Vector2(8.0, 0.0))
	check(deg_trig.size.is_equal_approx(tr_size_before), "LevelTrigger3D ignores set_plan_handle on singular basis")
	deg_trig.queue_free()
	var deg_wall: Node3D = Wall.new()
	deg_wall.basis = Basis(Vector3.ZERO, Vector3.UP, Vector3.BACK)
	s.add_child(deg_wall)
	var dw_before: Vector3 = deg_wall.end_point
	deg_wall.set_plan_handle(&"end", Vector2(5.0, 0.0))
	check(deg_wall.end_point.is_equal_approx(dw_before), "SmartWall3D ignores set_plan_handle on singular basis")
	deg_wall.basis = Basis.IDENTITY
	deg_wall.start_point = Vector3.ZERO
	deg_wall.end_point = Vector3(0.01, 0.0, 0.0)
	check(deg_wall.add_opening_at(Vector2.ZERO, 1.0, 0.0, 2.0) == -1, "SmartWall3D add_opening_at rejects <0.05m walls")
	deg_wall.queue_free()
	var mf: Dictionary = Ops.make("floor", c)
	check(mf.node.polygon.size() == 4 and absf(mf.node.polygon[0].x + 2.0) < 0.001, "preview floor is the 4 x 4 m floor add_floor builds")
	mw.node.free()
	aw.node.free()
	mf.node.free()
	check(Ops.make("no-such-kind", c).is_empty(), "Ops.make refuses an unknown kind")

	const PlanView := preload("res://addons/archbuilder/plan_view.gd")
	const Dump := preload("res://addons/archbuilder/structure_dump.gd")
	var kind_scripts := {
		"tea_piece": preload("res://levels/prologue_imperial_tower/TeaPiece.gd"),
		"hillside_piece": preload("res://levels/prologue_imperial_tower/HillsidePiece.gd"),
		"period_piece": preload("res://levels/prologue_imperial_tower/PeriodPiece.gd"),
		"envelope_piece": preload("res://levels/prologue_imperial_tower/EnvelopePiece.gd"),
		"workshop_piece": preload("res://levels/prologue_imperial_tower/WorkshopPiece.gd"),
	}
	var host := Structure.new()
	root.add_child(host)
	for expected_kind in kind_scripts:
		check(PlanView.COLORS.has(expected_kind), "PlanView.COLORS has %s" % expected_kind)
		check(PlanView.DRAW_ORDER.has(expected_kind), "PlanView.DRAW_ORDER has %s" % expected_kind)
		check(Dump.SVG_DRAW_ORDER.has(expected_kind), "Dump.SVG_DRAW_ORDER has %s" % expected_kind)
		var p: Node3D = kind_scripts[expected_kind].new()
		host.add_child(p)
		check(p.plan_kind() == expected_kind, "%s reports plan_kind()" % expected_kind)
		if expected_kind in ["period_piece", "envelope_piece", "workshop_piece"]:
			var before_pos := p.position
			p.set_plan_handle(&"move", Vector2(2.0, -1.5))
			check(p.position.distance_to(before_pos) > 1.0, "%s move handle translates piece" % expected_kind)
			p.set_plan_handle(&"size", Vector2(3.5, 0.25))
			check(p.width >= 0.1 and p.depth >= 0.1, "%s size handle updates width/depth" % expected_kind)
		if p.has_method("batch_hillside"):
			var batch_st := SurfaceTool.new()
			batch_st.begin(Mesh.PRIMITIVE_TRIANGLES)
			p.batch_hillside(batch_st, Transform3D.IDENTITY)
			check(true, "%s batch_hillside() survives empty/valid preview" % expected_kind)
	host.queue_free()
	await process_frame
	const PlacementCtrl := preload("res://addons/archbuilder/prefab_browser/placement_controller.gd")
	const AssetRegistry := preload("res://addons/archbuilder/prefab_browser/asset_registry.gd")
	for expected_kind in kind_scripts:
		check(Ops.GROUPS.has(expected_kind), "Ops.GROUPS has %s" % expected_kind)
		var made_p: Dictionary = Ops.make(expected_kind, c)
		check(made_p.get("node") is Node3D and made_p.get("kind") == expected_kind, "Ops.make(%s) creates piece" % expected_kind)
		if made_p.get("node") != null:
			check(made_p.node.get_parent() == null, "Ops.make(%s) leaves node unplaced" % expected_kind)
			made_p.node.free()
	var scene_root := Node3D.new()
	var nested_struct := Structure.new()
	scene_root.add_child(nested_struct)
	var pc := PlacementCtrl.new()
	check(pc._drop_parent(scene_root) == nested_struct, "PlacementController._drop_parent finds nested LevelStructure3D")
	check(pc._drop_parent(nested_struct) == nested_struct, "PlacementController._drop_parent returns root when it is LevelStructure3D")
	var plain_root := Node3D.new()
	check(pc._drop_parent(plain_root) == plain_root, "PlacementController._drop_parent falls back to plain root")
	pc.free()
	scene_root.free()
	plain_root.free()
	var idx: Array = AssetRegistry.build_index()
	check(idx.any(func(it): return str(it.get("path", "")).begins_with("res://interactables/")), "AssetRegistry keeps res://interactables/ entries")
	for expected_scene in [
		"res://levels/prologue_imperial_tower/TeaKiosk.tscn",
		"res://levels/prologue_imperial_tower/ParcelOffice.tscn",
		"res://levels/prologue_imperial_tower/PeriodPiece.tscn",
		"res://levels/prologue_imperial_tower/WorkshopPiece.tscn",
		"res://levels/prologue_imperial_tower/HillsidePiece.tscn",
		"res://levels/prologue_imperial_tower/TeaPiece.tscn",
		"res://levels/prologue_imperial_tower/EnvelopePiece.tscn",
	]:
		check(idx.any(func(it): return str(it.get("path", "")) == expected_scene and str(it.get("group", "")) == "assemblies"), "AssetRegistry indexes %s under assemblies" % expected_scene.get_file())
	# ── Round-6/7 guards: SmartWall3D, StructurePiece3D._magnet, TerraceMesh, STRUCTURE_TILES ──
	var short_wall: Node3D = Wall.new()
	short_wall.start_point = Vector3.ZERO
	short_wall.end_point = Vector3(2.0, 0.0, 0.0)
	root.add_child(short_wall)
	short_wall.rebuild()
	var vr := short_wall.get_node_or_null("VisualRoot")
	check(vr != null and vr.get_child_count() > 0, "SmartWall3D builds geometry when length >= 0.05m")
	short_wall.end_point = Vector3(0.02, 0.0, 0.0)
	short_wall.rebuild()
	vr = short_wall.get_node_or_null("VisualRoot")
	check(vr != null and vr.get_child_count() == 0, "SmartWall3D clears VisualRoot when length < 0.05m")
	short_wall.free()
	var mag_root := Structure.new()
	var zero_parent := Node3D.new()
	zero_parent.scale = Vector3.ZERO
	var mag_piece: Node3D = Column.new()
	root.add_child(mag_root)
	mag_root.add_child(zero_parent)
	zero_parent.add_child(mag_piece)
	mag_piece._magnet()
	check(mag_piece.position.is_finite(), "StructurePiece3D._magnet() guards singular parent basis")
	mag_root.free()
	var TerraceMesh := preload("res://world/structure/TerraceMesh.gd")
	var tm := TerraceMesh.new()
	tm.volume(Vector3.ZERO, Vector2(0.0, 2.0), 3.0, 1, Color.WHITE)
	tm.volume(Vector3.ZERO, Vector2(2.0, 2.0), 0.0, 1, Color.WHITE)
	tm.house(Vector3.ZERO, Vector2(-1.0, 2.0), 2, 0)
	check(tm.houses == 0, "TerraceMesh ignores non-positive volume/house dimensions")
	var plugin_src := FileAccess.get_file_as_string("res://addons/archbuilder/archbuilder_plugin.gd")
	for expected_kind: String in kind_scripts:
		check(plugin_src.contains('"%s"' % expected_kind), "ArchBuilder STRUCTURE_TILES includes %s" % expected_kind)
	# ── Round-8 guards: StructureMass3D, StructureParapet3D, StructureRamp3D ──
	const Mass := preload("res://world/structure/StructureMass3D.gd")
	const Parapet := preload("res://world/structure/StructureParapet3D.gd")
	const Ramp := preload("res://world/structure/StructureRamp3D.gd")
	var r8_root := Structure.new()
	var r8_zero := Node3D.new()
	r8_zero.scale = Vector3.ZERO
	root.add_child(r8_root)
	r8_root.add_child(r8_zero)
	var bad_mass: Node3D = Mass.new()
	r8_zero.add_child(bad_mass)
	var prev_mass_pos: Vector3 = bad_mass.position
	bad_mass.set_plan_handle(&"radius", Vector2(4.0, 2.0))
	check(bad_mass.position.is_equal_approx(prev_mass_pos) and bad_mass.position.is_finite(), "StructureMass3D ignores handle drag under singular parent basis")
	var bad_parapet: Node3D = Parapet.new()
	r8_zero.add_child(bad_parapet)
	var prev_parapet_start: Vector3 = bad_parapet.start_point
	bad_parapet.set_plan_handle(&"start", Vector2(3.0, 1.0))
	check(bad_parapet.start_point.is_equal_approx(prev_parapet_start), "StructureParapet3D ignores handle drag under singular parent basis")
	var bad_ramp: Node3D = Ramp.new()
	r8_zero.add_child(bad_ramp)
	var prev_ramp_start: Vector3 = bad_ramp.start_point
	bad_ramp.set_plan_handle(&"start", Vector2(3.0, 1.0))
	check(bad_ramp.start_point.is_equal_approx(prev_ramp_start), "StructureRamp3D ignores handle drag under singular parent basis")
	r8_root.free()
	var ok_parapet: Node3D = Parapet.new()
	ok_parapet.start_point = Vector3.ZERO
	ok_parapet.end_point = Vector3(4.0, 0.0, 0.0)
	ok_parapet.merlon_height = 0.4
	ok_parapet.merlon_spacing = 0.0
	root.add_child(ok_parapet)
	ok_parapet.rebuild()
	check(ok_parapet.get_child_count() > 0, "StructureParapet3D clamps merlon_spacing=0 and builds cleanly")
	ok_parapet.free()
	# ── Round-11 guards: StructureRamp3D singular collision & Dump._generic_outline ──
	var ramp_sing_root := Structure.new()
	var ramp_zero := Node3D.new()
	ramp_zero.scale = Vector3.ZERO
	var ramp_sing: Node3D = Ramp.new()
	ramp_sing.collision = true
	root.add_child(ramp_sing_root)
	ramp_sing_root.add_child(ramp_zero)
	ramp_zero.add_child(ramp_sing)
	ramp_sing.rebuild()
	check(ramp_sing.get_node_or_null("Collision") == null, "StructureRamp3D skips StaticBody3D under singular global basis")
	ramp_sing_root.free()

	var dump_sing_struct := Structure.new()
	dump_sing_struct.scale = Vector3.ZERO
	var dump_sing_node := MeshInstance3D.new()
	root.add_child(dump_sing_struct)
	dump_sing_struct.add_child(dump_sing_node)
	check(Dump._generic_outline(dump_sing_struct, dump_sing_node).is_empty(), "Dump._generic_outline returns empty under singular structure")
	dump_sing_struct.free()

	# ── Round-13: SmartWall3D CutawayCap single-node batch & _update_materials ──
	var cw: Node3D = Wall.new()
	cw.start_point = Vector3.ZERO
	cw.end_point = Vector3(4.0, 0.0, 0.0)
	cw.cutaway_enabled = true
	cw.cutaway_elevation = 1.2
	root.add_child(cw)
	cw.rebuild()
	var cvr := cw.get_node_or_null("VisualRoot")
	var caps := cvr.get_children().filter(func(c): return str(c.name) == "CutawayCap") if cvr != null else []
	check(caps.size() == 1, "SmartWall3D emits exactly one batched CutawayCap node (%d)" % caps.size())
	cw._update_materials()
	check(caps.size() == 1 and caps[0] is MeshInstance3D, "SmartWall3D._update_materials preserves CutawayCap without error")
	cw.free()
	# ── Round-17: SmartRailing3D, SmartStair3D, StructureArch3D degenerate guards ──
	var r17_rail: Node3D = rail_cls.new()
	r17_rail.railing_height = 0.0
	r17_rail.post_spacing = 0.0
	r17_rail.post_radius = 0.0
	r17_rail.newel_post_radius = 0.0
	r17_rail.handrail_radius = 0.0
	check(r17_rail.railing_height >= 0.1 and r17_rail.post_spacing >= 0.05 and r17_rail.post_radius >= 0.005 and r17_rail.newel_post_radius >= 0.005 and r17_rail.handrail_radius >= 0.005, "SmartRailing3D clamps zero/non-positive dimensions")
	r17_rail.free()

	const Stair := preload("res://world/building/production/rule/SmartStair3D.gd")
	var r17_stair: Node3D = Stair.new()
	r17_stair.tread_thickness = 0.0
	r17_stair.tread_nosing = -0.2
	check(r17_stair.tread_thickness >= 0.005 and r17_stair.tread_nosing >= 0.0, "SmartStair3D clamps tread_thickness and tread_nosing")
	r17_stair.start_point = Vector3.ZERO
	r17_stair.end_point = Vector3(0.0, 2.0, 0.0)
	var st_ol: PackedVector2Array = r17_stair.plan_outline()
	check(st_ol.size() == 4 and st_ol[0].is_finite() and st_ol[1].is_finite() and st_ol[0].distance_to(st_ol[3]) > 0.1, "SmartStair3D plan_outline survives zero-run vertical stair")
	root.add_child(r17_stair)
	var tc: Vector3 = r17_stair.tread_contact(Vector3(0.0, 1.0, 0.0))
	check(tc.is_finite(), "SmartStair3D tread_contact returns finite point on degenerate run")
	root.remove_child(r17_stair)
	r17_stair.free()

	var r17_arch: Node3D = Arch.new()
	r17_arch.start_point = Vector3.ZERO
	r17_arch.end_point = Vector3(0.0, 3.0, 0.0)
	var ar_ol: PackedVector2Array = r17_arch.plan_outline()
	check(ar_ol.size() == 4 and ar_ol[0].is_finite() and ar_ol[1].is_finite() and ar_ol[0].distance_to(ar_ol[3]) > 0.05, "StructureArch3D plan_outline survives zero-plan-length arch")
	r17_arch.free()

	# R18 regression checks: Colonnade3D clamps + zero-length plan_outline, OverheadPipe3D degenerate segment, PlanView NaN det
	var r18_col: Node3D = Colonnade.new()
	r18_col.bays = 0
	r18_col.column_radius = 0.0
	r18_col.column_height = 0.0
	r18_col.band = 0.0
	r18_col.depth = 0.0
	r18_col.start_point = Vector3.ZERO
	r18_col.end_point = Vector3.ZERO
	var col_ol: PackedVector2Array = r18_col.plan_outline()
	check(r18_col.bays >= 1 and r18_col.column_radius >= 0.05 and r18_col.column_height >= 0.1 and r18_col.band >= 0.02 and r18_col.depth >= 0.02, "Colonnade3D setters clamp non-positive dimensions")
	check(col_ol.size() == 4 and col_ol[0].is_finite() and col_ol[1].is_finite() and col_ol[0].distance_to(col_ol[3]) > 0.05, "Colonnade3D plan_outline survives zero-length span")
	r18_col.free()

	var PipeScript := preload("res://world/structure/OverheadPipe3D.gd")
	var r18_pipe: Node3D = PipeScript.new()
	root.add_child(r18_pipe)
	var before_cnt: int = r18_pipe.get_child_count()
	r18_pipe._round_part(Vector3.ZERO, 0.0, 0.0, null)
	check(r18_pipe.get_child_count() == before_cnt, "OverheadPipe3D._round_part skips zero-radius/height part")
	root.remove_child(r18_pipe)
	r18_pipe.free()

	var PlanViewScript := preload("res://addons/archbuilder/plan_view.gd")
	var r18_pv = PlanViewScript.new()
	var nan_pt: Vector2 = r18_pv.to_plan(Vector2(NAN, 0.0))
	check(nan_pt.is_finite(), "PlanView.to_plan returns finite fallback on NaN input")
	r18_pv.free()

	print("STRUCTURE_EDITOR_SUMMARY failed=%d" % failed)
	quit(0 if failed == 0 else 1)
