extends SceneTree
## structure_dump.gd: the level plan exported as data (pieces, routes, SVG) for scripts and AI.
## Run: <godot> --headless --path . --script res://tests/addons/structure_dump_test.gd

const Dump := preload("res://addons/archbuilder/structure_dump.gd")
const SCENES := [
	"res://levels/sandbox/test_controller_showcase/test_controller_showcase.tscn",
	"res://levels/prologue_imperial_tower/HillsideLibrary.tscn",
	"res://levels/prologue_imperial_tower/JoineryLibrary.tscn",
	"res://levels/prologue_imperial_tower/MemberLibrary.tscn",
	"res://levels/prologue_imperial_tower/ShapeStudies.tscn",
	"res://levels/prologue_imperial_tower/WorkshopLibrary.tscn",
]

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for path: String in SCENES:
		var scene := (load(path) as PackedScene).instantiate()
		root.add_child(scene)
		await Dump.settle(self)
		var data := Dump.dump(scene, path)
		var name := path.get_file()
		check(not data.is_empty(), "%s: has a structure" % name)
		var pieces: Array = data.get("pieces", [])
		check(not pieces.is_empty(), "%s: pieces not empty (%d)" % [name, pieces.size()])
		var short := pieces.filter(func(p): return p.outline.size() < 3 and p.kind != "anchor" and not p.open)
		check(short.is_empty(), "%s: every outline has >= 3 points (open paths and anchors aside) %s" % [name, str(short.map(func(p): return p.path))])
		check(pieces.all(func(p): return p.path != "" and p.kind != ""), "%s: pieces carry path and kind" % name)

		var text := JSON.stringify(data)
		var back = JSON.parse_string(text)
		check(back is Dictionary and back.keys().size() == data.keys().size() and back.pieces.size() == pieces.size()
			and back.routes.size() == data.routes.size() and back.pieces[0].path == pieces[0].path, "%s: JSON round trip keeps the fields" % name)

		var svg := Dump.to_svg(data)
		check(svg.begins_with("<svg") and svg.count('class="piece ') == pieces.size(), "%s: SVG has one shape per piece (%d)" % [name, svg.count('class="piece ')])

		if path.ends_with("rule_env_testbed.tscn"):
			var beats := 0
			var placed := true
			for r in data.routes:
				beats += r.beats.size()
				for b in r.beats:
					placed = placed and b.plan is Array and b.plan.size() == 2 and b.position is Array and b.position.size() == 3
			check(data.routes.size() > 0 and beats > 0, "%s: routes %d with %d beats" % [name, data.routes.size(), beats])
			check(placed, "%s: every beat has a position" % name)
			check(svg.count('class="beat-no"') == beats, "%s: SVG numbers every beat" % name)
			check(data.environment.size() > 0 and data.environment.any(func(e): return e.group == "field") and data.environment.any(func(e): return e.group == "instrument"),
				"%s: environment fields and instruments (%d)" % [name, data.environment.size()])
			check(data.anchors.size() > 0 and data.triggers.size() >= 0, "%s: anchors %d, triggers %d, interactables %d" % [name, data.anchors.size(), data.triggers.size(), data.interactables.size()])
		scene.queue_free()
		await process_frame
	# ── standalone modular assemblies wrapped under LevelStructure3D ──────────
	var Structure := preload("res://world/structure/LevelStructure3D.gd")
	var Adopt := preload("res://addons/archbuilder/structure_adopt.gd")
	for sub_path: String in [
		"res://levels/prologue_imperial_tower/TeaKiosk.tscn",
		"res://levels/prologue_imperial_tower/ParcelOffice.tscn",
	]:
		var wrap := Structure.new()
		var inst := (load(sub_path) as PackedScene).instantiate()
		root.add_child(wrap)
		wrap.add_child(inst)
		inst.owner = wrap
		wrap.set_editable_instance(inst, true)
		await Dump.settle(self)
		var adopted := Adopt.sweep(wrap)
		var d := Dump.dump(wrap, sub_path)
		var sub_pieces: Array = d.get("pieces", [])
		var sub_svg := Dump.to_svg(d)
		var fname := sub_path.get_file()
		check(not sub_pieces.is_empty(), "%s (wrapped): pieces not empty (%d)" % [fname, sub_pieces.size()])
		check(adopted == sub_pieces.size(), "%s (wrapped): Adopt.sweep adopted all preview meshes (%d/%d)" % [fname, adopted, sub_pieces.size()])
		check(sub_svg.count('class="piece ') == sub_pieces.size(), "%s (wrapped): SVG has one shape per piece (%d)" % [fname, sub_svg.count('class="piece ')])
		wrap.queue_free()
		await process_frame
	# ── R12 edge cases: empty/malformed data, empty structure, singular transform ──
	check(Dump.to_svg({}) == "", "R12: to_svg({}) returns empty string")
	check(Dump.to_svg({"structure": {}}) == "", "R12: to_svg missing bounds returns empty string")
	var empty_s := Structure.new()
	root.add_child(empty_s)
	await Dump.settle(self)
	var empty_d := Dump.dump(empty_s, "res://empty_r12.tscn")
	check(empty_d.get("pieces", []).is_empty() and Dump.to_svg(empty_d).begins_with("<svg"), "R12: empty LevelStructure3D dumps cleanly to SVG")
	var pv := preload("res://addons/archbuilder/plan_view.gd").new()
	pv.xform = Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2(1, 2))
	var pt := pv.to_plan(Vector2(4, 5))
	check(is_finite(pt.x) and is_finite(pt.y), "R12: PlanView.to_plan finite under singular transform")
	pv.free()
	empty_s.queue_free()
	await process_frame
	# ── R17: malformed-dict & NaN/partial-bounds guards in Dump.to_svg() ──
	check(Dump.to_svg({"scene": "partial"}) == "", "R17: to_svg returns empty when structure missing")
	check(Dump.to_svg({"structure": "not_a_dict"}) == "", "R17: to_svg returns empty when structure is non-dict")
	check(Dump.to_svg({"structure": {"bounds": {"min": [0.0]}}}) == "", "R17: to_svg returns empty on short bounds.min")
	check(Dump.to_svg({"structure": {"bounds": {"min": [NAN, 0.0], "size": [1.0, 1.0]}}}) == "", "R17: to_svg rejects NaN bounds")
	var minimal_svg := Dump.to_svg({"structure": {"bounds": {"min": [0.0, 0.0], "size": [2.0, 2.0]}}})
	check(minimal_svg.begins_with("<svg"), "R17: to_svg accepts partial dict without pieces/routes/scene")

	print("STRUCTURE_DUMP_SUMMARY failed=%d" % failed)
	quit(1 if failed > 0 else 0)
