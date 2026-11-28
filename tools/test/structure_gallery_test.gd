extends SceneTree
## The demo gallery (tools/building_construction/gallery/) and the editor help it relies on:
## every exhibit has a numbered plaque with a visitor stop, every live demo reaches its target
## and actually changes it (each cycle value, the sweep range, the explode view), the trigger
## exhibit opens and closes its gate for a "player" body, notes and stations draw at runtime
## when asked, and the help texts cover every plan tool and piece kind.
##   Godot --headless --path . -s res://tools/test/structure_gallery_test.gd

const GALLERY := "res://tools/building_construction/gallery/StructureGallery.tscn"
const Help := preload("res://addons/archbuilder/piece_help.gd")
const Demo := preload("res://tools/building_construction/gallery/GalleryDemo3D.gd")
const Note := preload("res://scenes/components/structure/LevelNote3D.gd")
const Station := preload("res://scenes/components/structure/LevelStation3D.gd")
const PlanView := preload("res://addons/archbuilder/plan_view.gd")

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var g: Node3D = (load(GALLERY) as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	check(g is LevelStructure3D, "the gallery is an editable LevelStructure3D scene")

	# ── plaques ────────────────────────────────────────────────────────────────
	var plaques: Array = get_nodes_in_group(&"gallery_plaque")
	var numbers: Array = plaques.map(func(p): return str(p.number))
	numbers.sort()
	check(numbers == ["0", "1.1", "1.2", "1.3", "1.4", "1.5", "2.1", "2.2", "2.3", "2.4", "2.5"], "11 plaques: entrance + exhibits 1.1–1.5, 2.1–2.5 (%s)" % str(numbers))
	check(plaques.all(func(p): return p.has_meta(&"view_from") and p.has_meta(&"view_to") and p.body.length() > 40), "every plaque has text and a visitor stop")
	check(plaques.all(func(p): return p.find_child("Body", true, false) is Label3D or p.number == ""), "plaques draw their text when the game runs (show_in_game)")
	var near := plaques.filter(func(p): return p.number == "1.3")[0] as Node3D
	var face: MeshInstance3D = near.find_child("Face", true, false)
	var board: MeshInstance3D = near.find_child("Board", true, false)
	var normal := face.global_transform.basis.z
	check((face.global_position - board.global_position).dot(normal) > 0.015, "the paper sits in front of the board along its normal")

	# ── demos ──────────────────────────────────────────────────────────────────
	var demos: Array = g.find_children("*", "", true, false).filter(func(n): return n.get_script() == Demo)
	check(demos.size() == 12, "12 live demos (%d)" % demos.size())
	check(demos.all(func(d): return d.node() != null), "every demo reaches its target")
	var cycles := 0
	for d in demos.filter(func(d): return d.mode == Demo.Mode.CYCLE):
		var ok := true
		for i in d.values.size():
			d.index = i
			d._apply()
			var got = d.node().get(d.property)
			if str(got) != str(d.values[i]):
				ok = false
		check(ok, "%s steps through all %d values of %s" % [d.name, d.values.size(), d.property])
		cycles += 1
	check(cycles == 7, "7 demos cycle a parameter (%d)" % cycles)
	var sweep: Node = g.get_node("Demos/Demo_PortalHeight")
	sweep._clock = sweep.period
	sweep._apply()
	var portal: Node = g.get_node("Structure/Portal")
	check(is_equal_approx(portal.get_node("Left").height, sweep.sweep_to) and is_equal_approx(portal.get_node("Top").spring_height, sweep.sweep_to), "the sweep drives the assembly parameter, which drives its members")
	var explode: Node = g.get_node("Demos/Demo_ColumnExplode")
	var column: Node3D = explode.node()
	var parts: Array = column.get_children().filter(func(c): return c is MeshInstance3D)
	explode.paused = true
	explode._explode(0.0)  # it has been running: start from the assembled pose
	var before: Array = parts.map(func(p): return p.position)
	explode._explode(1.0)
	var moved := 0
	for i in parts.size():
		if not parts[i].position.is_equal_approx(before[i]):
			moved += 1
	check(moved >= 2, "explode view pulls the column's parts apart (%d moved)" % moved)
	explode._explode(0.0)
	check(parts.all(func(p): return p.position.is_equal_approx(before[parts.find(p)])), "and puts them back")
	var caption: Label3D = explode.find_child("Caption", true, false)
	check(caption != null and caption.text.begins_with(explode.caption), "demos show a caption")

	# ── trigger exhibit ────────────────────────────────────────────────────────
	var gate: Node = g.get_node("Movers/Gate")
	var enter: Node = g.get_node("Triggers/Trigger_Enter")
	var leave: Node = g.get_node("Triggers/Trigger_Leave")
	var player := Node3D.new()
	player.add_to_group(&"player")
	enter._on_body(player, true)
	await create_timer(1.6).timeout
	check(gate.is_open and is_equal_approx(g.get_node("Structure/GateLamp").light_energy, 4.0), "walking into the zone opens the gate and lights the lamp")
	leave._on_body(player, false)
	await create_timer(1.6).timeout
	check(not gate.is_open, "leaving the zone closes it again")
	enter._on_body(player, true)
	await create_timer(0.2).timeout
	check(gate.is_open, "the zone fires again (once = false)")
	check(enter.find_child("EditorZone", true, false) != null, "the enter zone is drawn at runtime (show_in_game)")
	check(g.get_node("Stations/Station_Desk").find_child("EditorBox", true, false) != null, "gallery stations are drawn at runtime (show_in_game)")

	# ── notes, stations, help ──────────────────────────────────────────────────
	var hidden: Node3D = Note.new()
	hidden.title = "仅编辑器"
	root.add_child(hidden)
	await process_frame
	check(hidden.get_child_count() == 0 and hidden.plan_kind() == "note" and hidden.plan_label() == "仅编辑器", "a plain note draws nothing in game but has a plan card")
	var st: Node3D = Station.new()
	root.add_child(st)
	await process_frame
	check(st.find_child("EditorBox", true, false) == null, "stations stay invisible in game by default")
	var missing: Array = []
	for t in PlanView.TOOLS:
		if not Help.TOOL_STEPS.has(t[0]):
			missing.append(t[0])
	check(missing.is_empty(), "every plan tool has help steps (%s)" % str(missing))
	var kinds := ["wall", "floor", "column", "arch", "colonnade", "stair", "trigger", "mover", "station", "anchor", "assembly", "note", "demo"]
	check(kinds.all(func(k): return Help.KINDS.has(k) and Help.of(k).handles.size() > 0 and Help.of(k).params.size() > 0), "every piece kind has a help card")
	check(Help.kind_of(g.get_node("Walls/Wall_Openings")) == "wall" and Help.kind_of(g.get_node("Anchors/Spawn")) == "anchor" and Help.kind_of(g.get_node("Environment")) == "generic", "pieces map to their help card")
	check(Help.text("column").contains("radius"), "dock tooltips carry the help text")

	print("STRUCTURE_GALLERY %s failed=%d" % ["OK" if failed == 0 else "FAIL", failed])
	quit(1 if failed else 0)
