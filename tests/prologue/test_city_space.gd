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


func _run() -> void:
	_geometry()
	_materials()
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
