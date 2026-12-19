extends SceneTree
const City := preload("res://tools/qa/VisibleCity.gd")
const Placement := preload("res://tools/qa/StreetPlacement.gd")
const Route := preload("res://tools/qa/WhiteboxRoute.gd")
const Manifest := preload("res://levels/prologue_imperial_tower/PrologueChongqingManifest.gd")
const Level := preload("res://levels/prologue_imperial_tower/PrologueImperialTower.tscn")

func _check_faces() -> bool:
	return "--faces" in OS.get_cmdline_user_args()


func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var level := Level.instantiate() as Node3D
	root.add_child(level)
	level.get_airship_flight_controller().set_physics_process(false)
	await physics_frame
	await physics_frame
	var route := Route.new(level.get_world_3d().direct_space_state)
	var gates: PackedVector3Array = level.get_queer_spine_waypoints()
	var path := PackedVector3Array()
	if gates.size() < 2:
		level.free()
		quit(1)
		return
	var blocked := []
	var legs := []
	for i in range(1, gates.size()):
		var leg := route.solve(gates[i-1], gates[i])
		if leg.is_empty():
			blocked.append([str(gates[i-1]), str(gates[i])])
		legs.append({"start": str(gates[i-1]), "end": str(gates[i]), "offset": path.size(), "count": leg.size()})
		path.append_array(leg)
	print(route.stats, " path=", path.size(), " blocked=", blocked)
	var city := City.new()
	city.collect(level)
	if not city.build():
		level.free()
		quit(1)
		return
	var issues := Placement.inspect(city, path)
	var kits := Manifest.get_primary_kits() + Manifest.get_context_buildings()
	issues.append_array(Placement.mounts(level.get_node("Architecture"), kits))
	if city.props.size() != 106 or not level.get_assembly_report().skipped.is_empty():
		issues.append(["incomplete assembly", city.props.size()])
	var report := {"legs": legs, "issues": issues, "blocked": blocked, "stats": route.stats, "route": [], "views": {}}
	for p in path:
		report.route.append([p.x, p.y, p.z])
	for item in city.props:
		city.add_mesh(item.id, item.mesh, item.xf)
	if not city.build():
		level.free()
		quit(1)
		return
	issues.append_array(Placement.passage(city, legs, path))
	var district := level.get_node_or_null("Architecture/BasinDistrict")
	report["district_houses"] = district.get_meta(&"houses") if district else 0
	for index in range(1, 8):
		var cam: Camera3D = level.get_audit_camera(index)
		var view := city.frame(cam)
		if view.visible.is_empty():
			issues.append([cam.name, "no visible architecture"])
		report.views[cam.name] = view
	var strict := "--strict-faces" in OS.get_cmdline_user_args()
	if strict or _check_faces():
		report.faces = preload("res://tools/qa/FaceOverlap.gd").new().scan(city)
		print("face pairs=", report.faces.overlaps, " contacts=", report.faces.contacts, " sampled=", report.faces.sampled_pairs, " mixed=", report.faces.sampled_mixed)
		if report.faces.sampled_mixed:
			issues.append(["sampled mixed-material overlaps", report.faces.sampled_mixed])
		if strict and report.faces.overlaps:
			issues.append(["coplanar pairs", report.faces.overlaps])
	for issue in issues:
		print(issue)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts/ink"))
	var target := "space_faces.json" if report.has("faces") else "space.json"
	var file := FileAccess.open("res://artifacts/ink/" + target, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write city audit")
		level.free()
		quit(1)
		return
	file.store_string(JSON.stringify(report, "", true, false))
	file.close()
	print("triangles=", city.vertices.size() / 3, " issues=", issues.size())
	level.free()
	quit(int(not blocked.is_empty() or not issues.is_empty()))
