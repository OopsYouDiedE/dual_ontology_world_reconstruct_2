extends SceneTree
## Campaign rooms are fully authored scenes: each room structure carries its stage socket,
## room lights and catalog furniture; each crossing fixture is its own editable scene.
## Run: Godot --headless --path . -s res://tests/gameplay/room_scene_test.gd

const Rooms := preload("res://gameplay/crossing/Rooms.gd")
const ROOMS := ["clinic", "dining", "lecture", "service_stair", "valve_gallery"]

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	check(StageSocket3D.stage_ids().size() == Rooms.FIXTURES.size(), "one fixture scene per stage (%d)" % StageSocket3D.stage_ids().size())
	for stage: String in Rooms.FIXTURES:
		var fixture: Node3D = (load(StageSocket3D.stage_path(stage)) as PackedScene).instantiate()
		root.add_child(fixture)
		var ok: bool = fixture.stage == stage and fixture.get_node_or_null("Model") != null \
			and fixture.get_node("Targets").get_child_count() == 3 and fixture.get_node_or_null("Lamp") is SpotLight3D \
			and fixture.get_node_or_null("Folio") is Label3D and fixture.get_node_or_null("SignalPlate") is Label3D
		check(ok, "%s fixture scene has model, plates, lamp and three approach points" % stage)
		fixture.install(Transform3D.IDENTITY.translated(Vector3(3, 0, 4)), "", true)
		check(fixture.targets.size() == 3 and fixture.targets[1].position.is_equal_approx(Vector3(3, 0, 4.92)), "%s install places the approach points" % stage)
		var finished := fixture.get_node("Model").find_children("*", "MeshInstance3D", true, false).any(
			func(m): return m.get_surface_override_material(0) is ShaderMaterial)
		check(finished, "%s model carries the hall finish" % stage)
		fixture.queue_free()
	for room in ROOMS:
		var s: Node3D = (load("res://levels/_shared/structures/%s.tscn" % room) as PackedScene).instantiate()
		root.add_child(s)
		await process_frame
		var lot: Dictionary = s.derive_lot()
		check(lot.has("stage_socket"), "%s has a stage socket" % room)
		var kinds: Array = s.room_lights().map(func(l): return l.kind)
		check("lamp" in kinds and "fill" in kinds, "%s lights are authored nodes (%s)" % [room, kinds])
		var furnished: Array = s.anchors().filter(func(a): return a.model != "")
		var drawn: Array = furnished.filter(func(a): return a.get_node_or_null("Model") != null and a.get_node("Model").get_child_count() > 0)
		check(not furnished.is_empty() and drawn.size() == furnished.size(), "%s furniture is drawn by its anchors (%d/%d)" % [room, drawn.size(), furnished.size()])
		check(furnished.all(func(a): return a.model != "silhouette"), "%s furniture all comes from the unified catalog (no silhouettes)" % room)
		check(lot.objects.filter(func(o): return o.get("model", "") != "").size() == furnished.size(), "%s lot marks furnished objects so no stand-in is added" % room)
		s.queue_free()
	print("ROOM_SCENE_SUMMARY failed=%d" % failed)
	quit(1 if failed > 0 else 0)
