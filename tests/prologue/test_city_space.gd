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
	var district := level.get_node("Architecture/BasinDistrict") as MeshInstance3D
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


func _run() -> void:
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
