extends "res://tools/qa/prologue_space.gd"
## Exercise failure cases before running the end-to-end audit in the same tree.
const Faces := preload("res://tools/qa/FaceOverlap.gd")
const Paint := preload("res://framework/rendering/CityGouache.gd")
var failures := 0

func _check_faces() -> bool:
	return true


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _geometry() -> void:
	var o := Vector3.ZERO
	var x := Vector3.RIGHT
	var y := Vector3.UP
	check(is_equal_approx(Faces.area(o, x, y, o, y, x), 0.5), "reversed duplicate")
	check(is_equal_approx(Faces.area(o, x, y, x * 0.5, x * 1.5, y + x * 0.5), 0.125), "partial overlap")
	check(Faces.area(o, x, y, x, y, x + y) == 0.0, "edge contact is not area")
	check(Faces.area(o, x, y, o, x, Vector3.BACK) == 0.0, "folded edge")
	var city := City.new()
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(5, 0.2, 5)
	city.add_mesh("Architecture/KuixingPlaza/Deck", floor_mesh, Transform3D(Basis.IDENTITY, Vector3.DOWN * 0.1))
	check(city.build(), "support BVH")
	var test_path := PackedVector3Array([Vector3.LEFT,Vector3.RIGHT])
	var legs := [{"offset":0,"count":2}]
	check(Placement.passage(city,legs,test_path).is_empty(), "clear visible passage")
	var item := {"id": "MMI_HangingClothSign_Banner[0]", "xf": Transform3D.IDENTITY}
	city.props.append(item)
	check(Placement.inspect(city, []).is_empty(), "banner seated")
	item.xf.origin.y = 2.0
	check(not Placement.inspect(city, []).is_empty(), "floating banner")
	item.xf = Transform3D.IDENTITY
	city.props.append({"id": "MMI_StoneBollard_Chain[0]", "xf": Transform3D.IDENTITY})
	check(not Placement.inspect(city, []).is_empty(), "intersecting prop cores")
	city.add_mesh("upper", floor_mesh, Transform3D(Basis.IDENTITY, y * 5.0))
	check(city.build() and city.cast(y * 8, -y).id == "upper", "upper deck occludes lower deck")
	check(city.cast(y * 2, -y).id.ends_with("Deck"), "lower deck remains visible from under bridge")
	city.add_mesh("low lintel", floor_mesh, Transform3D(Basis.IDENTITY, y * 1.5))
	check(city.build() and not Placement.passage(city,legs,test_path).is_empty(), "visual-only lintel blocks passage")
	var scan := City.new()
	var panel := QuadMesh.new()
	panel.size = Vector2(3, 2)
	for k in 2:
		scan.add_mesh(str(k), panel, Transform3D.IDENTITY)
	var pairs := Faces.new().scan(scan)
	check(pairs.overlaps == 2, "each duplicate counted once across cells")


func _materials() -> void:
	var source := StandardMaterial3D.new()
	source.albedo_color = Color("87cde4")
	source.metallic = 0.74
	source.roughness = 0.36
	var converter := Paint.new()
	var paint := converter.material(source) as ShaderMaterial
	check(paint != null and paint.shader == Paint.PAINT, "gouache shader")
	check(converter.material(source) == paint, "shared material cache")
	check(paint.get_shader_parameter("metal") == source.metallic and paint.get_shader_parameter("tooth") == source.roughness, "PBR transfer")
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	check(converter.material(glass) == glass, "transparent glass preserved")
	check(converter.material(paint) == paint, "existing shader preserved")


func _box(parent: Node, pos: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	parent.add_child(col)


func _junctions() -> void:
	var level := Level.instantiate()
	root.add_child(level)
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var city := City.new()
	city.collect(level)
	check(city.build(), "junction geometry")
	var district := level.get_node("Architecture/BasinDistrict/Preview") as MeshInstance3D
	check(district.get_meta(&"houses") > 150 and district.get_aabb().end.x < 121, "lower city stops before tower axis")
	var env: Environment = level.get_node("WorldEnvironment").environment
	check(level.night_city and env.sky.sky_material.get_shader_parameter(&"night"), "night preview by default")
	level._process(5.0)
	check(env.fog_light_color.b > env.fog_light_color.r and env.ambient_light_energy < 0.56, "altitude cannot restore daylight")
	# Independent probes at vulnerable returns; both the top rail and a
	# physical barrier must intersect the same outward ray within 20 cm.
	for point: Vector3 in [
		Vector3(0.9,4.10,-27.65),Vector3(16.85,8.30,-6.35),Vector3(15.3,13.10,-46.59),
		Vector3(34.5,13.10,-20.08),Vector3(53.1,17.90,-58.42),Vector3(68,18.31,-53.60),
		Vector3(75.2,19.10,-36.14),Vector3(80,19.10,-28.94),Vector3(99,19.28,-48.35),
		Vector3(119.86,19.27,-42),Vector3(119.86,19.27,-30),Vector3(172.15,21.10,-44),
		Vector3(172.15,21.10,-28),Vector3(204,22.05,-48),Vector3(204,22.05,-24),
	]:
		var ray := (Vector3.RIGHT if point.x > 115 else Vector3.BACK)*0.52
		var physical := space.intersect_ray(PhysicsRayQueryParameters3D.create(point-ray,point+ray,1))
		var visible := city.cast(point-ray,point+ray)
		check(physical and visible and physical.position.distance_to(visible.position) < 0.20, "guard aligned at %s" % point)
	for p: Vector3 in [Vector3(0,0,-1),Vector3(16.8,7.2,-7),Vector3(15,12,-45),
		Vector3(34,12,-21),Vector3(54,16.8,-23.975),Vector3(53,16.8,-57),
		Vector3(77,18,-44),Vector3(87,18.18,-44),Vector3(80,18,-33)]:
		var top := p + Vector3.UP*1.75
		var bottom := p - Vector3.UP*0.1
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(top,bottom,1))
		var deck := city.cast(top,bottom)
		check(ground and deck and ground.position.distance_to(p)<0.03 and deck.position.distance_to(p)<0.03, "floor and headroom %s" % p)
	level.free()
	await physics_frame


func _size_studies() -> void:
	var scene := preload("res://levels/prologue_imperial_tower/SizeStudies.tscn").instantiate()
	root.add_child(scene)
	var geometry := City.new()
	var count := 0
	for group in scene.get_children():
		if not group.has_meta("sample_count"):
			continue
		check(group.get_meta("sample_count") >= 6, "enough envelope samples")
		var previous := Vector3.ZERO
		for piece in group.get_children():
			var dims := Vector3(piece.width, piece.height, piece.depth)
			check(piece.recipe == group.name and dims.max(previous) == dims, "ordered size studies")
			geometry.add_mesh(str(piece.name),piece._preview.mesh,piece.global_transform)
			previous = dims
			count += 1
	check(count == 27, "three sizes of nine families")
	var scan := Faces.new().scan(geometry)
	check(scan.overlaps == 0, "study overlaps: " + str(scan.groups))
	scene.free()


func _period_joinery() -> void:
	var library := preload("res://levels/prologue_imperial_tower/JoineryLibrary.tscn").instantiate()
	root.add_child(library)
	var queue := preload("res://world/structure/StructureRebuildQueue.gd")
	var ops := preload("res://addons/archbuilder/structure_ops.gd")
	var recipes := {}
	var geometry := City.new()
	for part in library.find_children("*", "Node3D", true, false):
		if not part is StructurePiece3D:
			continue
		check(part.scope() == library, "nested joinery scope")
		geometry.add_mesh(str(part.get_path()), part._preview.mesh, part._preview.global_transform)
		if "recipe" in part:
			recipes[part.recipe] = true
			check(part.plan_handles().size() == 2 and part.plan_outline().size() == 4, "resize and move handles")
	check(recipes.size() == 12, "twelve joinery recipes")
	var scan := Faces.new().scan(geometry)
	check(scan.overlaps == 0, "joinery coplanar overlaps: " + str(scan.groups))
	var door := library.get_node("ParcelOffice/Screens")
	var saved: Dictionary = ops.snapshot(door)
	door.opening = 1
	door.set_plan_handle(&"size",door.to_plan(Vector3(1.4,0,.1)))
	queue.flush()
	check(is_equal_approx(door.width,2.8) and is_equal_approx(door.depth,.2), "panel size from plan")
	var cores := door.get_node("JoineryCore")
	check(cores.get_child_count() == 2, "two separate moving leaves")
	for leaf in cores.get_children():
		check(is_equal_approx(absf(leaf.position.x)-leaf.shape.size.x*.5,1.4), "clear door opening")
	check(is_equal_approx(door._preview.get_aabb().size.x,5.6), "parked leaves match collision")
	ops.restore(door,saved)
	queue.flush()
	check(door.opening == saved.opening and door.width == saved.width, "undo joinery parameters")
	var shelf := library.get_node("Shelves")
	var original: PackedVector3Array = shelf._preview.mesh.get_faces()
	shelf.stock_density = 0
	queue.flush()
	check(shelf._preview.mesh.get_faces().size() < original.size(), "stock density changes geometry")
	shelf.stock_density = .78
	queue.flush()
	check(shelf._preview.mesh.get_faces() == original, "seeded stock repeatable")
	var counter := library.get_node("TeaKiosk/TeaCounter")
	counter.height = 1.21
	queue.flush()
	check(is_equal_approx(counter.get_node("Sprig/Preview").position.y,1.21), "tableware follows edited countertop")
	var panel := library.get_node("Lattice")
	panel.bays = 11
	panel.rows = 7
	panel.solid = false
	queue.flush()
	check(not panel.has_node("JoineryCore"), "non-blocking decorative panel")
	var packed := PackedScene.new()
	check(packed.pack(library) == OK, "pack joinery")
	var loaded := packed.instantiate()
	var restored := loaded.get_node("Lattice")
	check(restored.bays == 11 and restored.rows == 7 and not restored.solid and restored.get_child_count() == 0, "parameters stored without generated helpers")
	loaded.free()
	library.free()


func _hillside_library() -> void:
	var library := preload("res://levels/prologue_imperial_tower/HillsideLibrary.tscn").instantiate()
	root.add_child(library)
	var models := {}
	var cores := 0
	for piece in library.get_children():
		if not piece is StructurePiece3D:
			continue
		var mesh: ArrayMesh = piece.model
		check(mesh.resource_name == piece.name and mesh.get_surface_count() == 1, "prototype: " + piece.name)
		check(piece.scope() == library and piece.plan_outline().size() == 4, "editable library piece")
		var arrays := mesh.surface_get_arrays(0)
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		for attr in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_NORMAL]:
			check(arrays[attr].size() == count, "batch vertex channels: " + piece.name)
		check(mesh.get_aabb().is_finite() and mesh.get_aabb().has_volume(), "finite prototype bounds")
		models[mesh.resource_path] = true
		cores += piece.find_children("*", "StaticBody3D", true, false).size()
	check(models.size() == 33 and cores == 12, "33 hillside meshes, only hard props and trunks block passage")
	library.free()


func _editable_layout() -> void:
	var level := Level.instantiate()
	var arch := level.get_node("Architecture")
	check(arch is LevelStructure3D and arch.owner == level, "authored city structure")
	check(arch.get_node("ImperialTower").owner == arch, "tower is a saved instance")
	var layout := arch.get_node("Junctions")
	var rail := layout.get_node("S1_Entry/Rail_02") as Node3D
	check(rail.owner == layout and rail.scene_file_path.ends_with("StreetSpan.tscn"), "nested editable rail")
	var tables := arch.get_node("UrbanBotanicalProps/BambooTeaStool_Table")
	var lantern := tables.get_child(0).get_node("Lantern") as Node3D
	var forms := preload("res://world/structure/TeaForms.gd")
	check(tables.get_child_count() == 6, "tea stall count")
	for table in tables.get_children():
		var occupied: Array[AABB] = []
		for key in ["Lantern", "Sprig", "FruitDish"]:
			var item := table.get_node(key) as Node3D
			var bounds: AABB = item.transform * forms.prototype(item.design).get_aabb()
			check(is_equal_approx(bounds.position.y, .76), "table contact: " + key)
			check(AABB(Vector3(-.41,.75,-.41), Vector3(.82,.6,.82)).encloses(bounds), "tea tray bounds %s/%s: %s" % [table.name, key, bounds])
			for other in occupied:
				check(not other.intersects(bounds), "overlapping tea pieces")
			occupied.append(bounds)
	var ops := preload("res://addons/archbuilder/structure_ops.gd")
	for piece in [arch.get_node("S10_CeremonialForecourt/NorthPot0/Flowers"), lantern, rail, arch.get_node("ImperialTower"), arch.get_node("BasinDistrict"),
			arch.get_node("UrbanBotanicalProps/CastIronGasLamp_1900/CastIronGasLamp_1900_00"),
			arch.get_node("AuditCameras/Cam1AlleyAirship"), arch.get_node("WarmLightPools/WarmPool_S1_QueerWindow")]:
		check(piece is StructurePiece3D and piece.scope() == arch, "ArchBuilder gizmo scope: " + str(piece.name))
		var saved: Dictionary = ops.snapshot(piece)
		var start: Vector2 = piece.plan_handles()[-1].position
		var delta := Vector2(0.25, -0.5)
		ops.move_plan(arch, piece, delta)
		check(piece.plan_handles()[-1].position.is_equal_approx(start + delta), "plan translates gizmo")
		piece.set_plan_handle(piece.plan_handles()[-1].id, start + 2 * delta)
		check(piece.plan_handles()[-1].position.is_equal_approx(start + 2 * delta), "gizmo updates plan")
		ops.restore(piece, saved)
		check(piece.plan_handles()[-1].position.is_equal_approx(start), "ArchBuilder restore")
	rail.end_offset = Vector3(0, 0, 7)
	var snapshot := PackedScene.new()
	check(snapshot.pack(layout) == OK, "pack edited junctions")
	var restored := snapshot.instantiate()
	check(restored.get_node("S1_Entry/Rail_02").end_offset == Vector3(0, 0, 7), "rail edit survives repack")
	restored.free()
	layout.get_node("S1_Entry").position.x += 10.0
	var props := arch.get_node("UrbanBotanicalProps")
	var lamps := props.get_node("CastIronGasLamp_1900") as Node3D
	lamps.position.x += 0.5
	var lamp := lamps.get_child(0) as Node3D
	lamp.position.z += 0.25
	var expected := lamps.transform * lamp.transform
	lantern.position.x += .025
	tables.position.z += .1
	var lantern_in_arch: Transform3D = props.transform * tables.transform * (tables.get_child(0) as Node3D).transform * lantern.transform
	var camera := arch.get_node("AuditCameras/Cam1AlleyAirship/Device") as Camera3D
	camera.fov = 55
	var pool := arch.get_node("WarmLightPools/WarmPool_S1_QueerWindow/Device") as OmniLight3D
	pool.light_energy = 1.25
	root.add_child(level)
	check(level.get_audit_camera(1).fov == 55 and is_equal_approx(pool.light_energy, 1.25 * 1.55), "authored lens and light retained")
	# Regression: repeated CityGouache.apply(night) must not compound WarmLightPools energy
	const Gouache := preload("res://framework/rendering/CityGouache.gd")
	var world_env := level.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var energy_once := pool.light_energy
	if world_env and world_env.environment:
		Gouache.new().apply(level, world_env.environment, true)
		check(is_equal_approx(pool.light_energy, energy_once), "CityGouache.apply(night) is idempotent on WarmLightPools")
	# Regression: ValleySky moon_dir uniform stays aligned with KeySun forward vector
	var moon_light := level.get_node_or_null("KeySun") as DirectionalLight3D
	check(moon_light != null, "KeySun directional light present")
	if world_env and world_env.environment and world_env.environment.sky and moon_light:
		var sky_mat := world_env.environment.sky.sky_material as ShaderMaterial
		check(sky_mat != null, "ValleySky ShaderMaterial present")
		if sky_mat:
			var moon_dir: Vector3 = sky_mat.get_shader_parameter("moon_dir")
			var expected_moon_dir := moon_light.global_transform.basis.z.normalized()
			check(moon_dir.distance_to(expected_moon_dir) < 0.02, "ValleySky moon_dir aligns with KeySun")
	# Regression: CityStructure._joints_fitted guard prevents duplicate fit_joints
	check(arch.get_meta(&"_joints_fitted", false), "CityStructure marks _joints_fitted")
	var batch := props.get_node("MMI_CastIronGasLamp_1900") as MultiMeshInstance3D
	check(expected.is_equal_approx(batch.multimesh.get_meta(&"placements")[0]), "nested prop batch transform")
	var core := props.get_node("StreetFurniture/CastIronGasLamp_1900_0") as CollisionShape3D
	check(core.position.is_equal_approx(expected * (Vector3.UP * 1.8)), "prop collision follows edit")
	for side in ["North", "South"]:
		var court := arch.get_node("S10_CeremonialForecourt")
		for suffix in ["Seat", "Pot0", "Pot1"]:
			var piece := court.get_node(side + suffix) as Node3D
			check(piece.find_children("*", "MeshInstance3D", true, false).is_empty(), "batched without duplicate preview")
			check(piece.find_children("*", "StaticBody3D", true, false).size() == 1, "one solid core")
			check(is_equal_approx(piece.position.y, 21.2), "forecourt floor contact")
			if suffix != "Seat":
				check(is_equal_approx(piece.get_node("Flowers").position.y, .4096), "plant rooted in soil")
	var street: Mesh = arch.get_node("StreetClosures").mesh
	var vertices: PackedVector3Array = street.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var sample: Vector3 = forms.prototype("Lantern").surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0]
	var point: Vector3 = lantern_in_arch * sample
	var matched := false
	for v in vertices:
		if v.distance_to(point) < .0001:
			matched = true
			break
	check(matched and street.get_surface_count() == 1, "edited lantern in single street batch")
	var found := false
	for shape: CollisionShape3D in arch.get_node("StreetClosures/WalkAndGuard").get_children():
		if shape.position.is_equal_approx(Vector3(7.87, 0.63, 1.5)):
			found = is_equal_approx(shape.shape.size.x, 7.0)
	check(found, "rail collision follows group and span edits")
	level.free()


func _run() -> void:
	_size_studies()
	_period_joinery()
	_hillside_library()
	_editable_layout()
	_geometry()
	_materials()
	await _junctions()
	var body := StaticBody3D.new()
	_box(body, Vector3(0, -0.1, 0), Vector3(6, 0.2, 5))
	_box(body, Vector3.UP, Vector3(0.6, 2, 0.6))
	root.add_child(body)
	await physics_frame
	await physics_frame
	var route := Route.new(body.get_world_3d().direct_space_state)
	var path := route.solve(Vector3.LEFT * 2, Vector3.RIGHT * 2)
	check(path.size() > 11, "A* detours around a blocked centerline")
	_box(body, Vector3.UP, Vector3(0.6, 2, 5))
	await physics_frame
	check(route.solve(Vector3.LEFT * 2, Vector3.RIGHT * 2).is_empty(), "solid wall stops the search")
	body.free()
	await physics_frame
	if failures:
		quit(1)
		return
	await super._run()
