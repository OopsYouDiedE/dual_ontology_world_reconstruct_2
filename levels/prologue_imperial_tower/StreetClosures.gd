extends RefCounted
## Short closures between independently authored street kits. All spans use
## deck-top endpoints in level metres. The collision follows the same slope.
const Kit := preload("res://levels/prologue_imperial_tower/PrologueChongqingManifest.gd")
var root := MeshInstance3D.new()
var surface := SurfaceTool.new()
var cube := BoxMesh.new().get_mesh_arrays()
var body := StaticBody3D.new()
var iron := Kit._make_granite_mat("#364257", 0.38)
var stone := Kit._make_granite_mat("#B1A597")
var brass := Kit._make_granite_mat("#C68B43", 0.32)

func _box(center: Vector3, size: Vector3, material: StandardMaterial3D, basis := Basis.IDENTITY) -> void:
	# One draw for all rails and landings. Store alloy/roughness in UV2.
	for index: int in cube[Mesh.ARRAY_INDEX]:
		surface.set_normal(basis * cube[Mesh.ARRAY_NORMAL][index])
		surface.set_color(material.albedo_color.srgb_to_linear())
		surface.set_uv2(Vector2(material.metallic, material.roughness))
		surface.add_vertex(center + basis * (size * cube[Mesh.ARRAY_VERTEX][index]))


func _solid(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := Kit._add_col_box(body, "Guard", size, center)
	shape.basis = basis


func _deck(x0: float, x1: float, y: float, z0: float, z1: float) -> void:
	var size := Vector3(x1 - x0, 0.32, z1 - z0)
	var p := Vector3((x0+x1)*0.5, y-0.16, (z0+z1)*0.5)
	_box(p, size, stone)
	_solid(p, size)


func _rail(a: Vector3, b: Vector3, existing_guard := false) -> void:
	var length := a.distance_to(b)
	var axis := a.direction_to(b)
	var side := axis.cross(Vector3.UP).normalized()
	var frame := Basis(axis, side.cross(axis), side)
	var mid := (a + b) * 0.5
	if not existing_guard:
		_solid(mid + Vector3.UP * 0.63, Vector3(length, 1.30, 0.18), frame)
	for y in [0.18, 0.91, 1.10]:
		_box(mid + Vector3.UP * y, Vector3(length, 0.065, 0.08), iron, frame)
	var spans := ceili(length / 1.9)
	for i in spans + 1:
		var p := a.lerp(b, (i * (length - 0.14) / spans + 0.07) / length)
		_box(p + Vector3.UP * 0.59, Vector3(0.12, 1.19, 0.12), iron)
		_box(p + Vector3.UP * 0.085, Vector3(0.21, 0.19, 0.21), stone)
		_box(p + Vector3.UP * 1.2, Vector3(0.15, 0.065, 0.15), brass)
		if i == spans:
			break
		var pitch := (length - 0.14) / spans
		var bars := ceili(pitch / 0.145)
		for k in range(1, bars):
			_box(p + axis * (pitch * k / bars) + Vector3.UP * 0.54, Vector3(0.022, 0.74, 0.022), iron)


func _open_plaza(architecture: Node3D) -> void:
	# The original south parapet continued through the stairs. Preserve the
	# other three walls and end the eastern one at the north stair cheek.
	var plaza := architecture.get_node("KuixingPlaza")
	for shape: CollisionShape3D in plaza.find_children("*", "CollisionShape3D", true, false):
		if not String(shape.get_parent().name).begins_with("Col_Parapets"):
			continue
		shape.disabled = true
		_solid(Vector3(38, 12.575, -47.08), Vector3(12, 1.15, 0.44))
		_solid(Vector3(43.78, 12.575, -35.6), Vector3(0.44, 1.15, 23.4))
		_solid(Vector3(32.22, 12.575, -31.35), Vector3(0.44, 1.15, 18.7))
		_solid(Vector3(32.5, 12.575, -22.22), Vector3(1, 1.15, 0.44))
		break
	_rail(Vector3(43.78,12,-26.12),Vector3(43.78,12,-23.91),true)
	_deck(33,36,12,-22,-19.95)
	_rail(Vector3(33.12,12,-22),Vector3(33.12,12,-20.15))
	_rail(Vector3(33.18,12,-20.08),Vector3(36,12,-20.08))


func _gate_wings(architecture: Node3D) -> void:
	# Move only the NW shop wall in the imported compound collider. Preserve
	# the other shops and newsstand and never mutate the shared GLB resource.
	for node: CollisionShape3D in architecture.get_node("ImperialAvenueKit").find_children("*", "CollisionShape3D", true, false):
		if not String(node.get_parent().name).begins_with("Col_FlankingFacades"):
			continue
		var source := node.shape as ConcavePolygonShape3D
		var faces := source.get_faces()
		for i in faces.size():
			if is_equal_approx(faces[i].x, 3.2) and faces[i].z < -7.0:
				faces[i].x = 7.9
		node.shape = source.duplicate()
		node.shape.set_faces(faces)
		break
	_solid(Vector3(87.55,18.02,-45.8),Vector3(4.7,0.32,5.2))
	_rail(Vector3(86.32,18.18,-48.29),Vector3(89.89,18.18,-48.29))
	_rail(Vector3(85.92,17.54,-50.98),Vector3(85.92,18.14,-49.0))
	_rail(Vector3(85.96,18.08,-49.0),Vector3(86.32,18.18,-48.29))
	_deck(74.48,77.6,18,-48.98,-36)
	_rail(Vector3(74.62,18,-48.83),Vector3(77.96,18,-48.83))
	_rail(Vector3(74.62,18,-48.79),Vector3(74.62,18,-36.14))
	_rail(Vector3(74.7,18,-36.14),Vector3(77.75,18,-36.14))


func build(architecture: Node3D) -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	root.name = "StreetClosures"
	body.name = "WalkAndGuard"
	root.add_child(body)
	architecture.add_child(root)
	iron.metallic = 0.72
	brass.metallic = 0.8
	stone.resource_name = "StonePaving"
	# The spawn alley ends at -2; connect it back to the baokan gate.
	_deck(-2.24,2.24,0,-2,1.32)
	for side: float in [-1,1]:
		_rail(Vector3(side*2.13,0,-2),Vector3(side*2.13,0,1.22))
	# S1/S2: carry the right half of the alley up to the gallery end post.
	_deck(0.0,2.16,3.0,-27.8,-26.0)
	_rail(Vector3(-0.17,3,-27.65),Vector3(2.09,3,-27.65))
	_rail(Vector3(2.06,3,-27.55),Vector3(2.06,3,-26.0))
	# S3/S4: new end of the opened first bay, then the exposed east return.
	_rail(Vector3(-12,6.64,-9.65),Vector3(-11.09,6.66,-9.65),true)
	_deck(16,17.82,7.2,-8,-6.22)
	_rail(Vector3(16,7.2,-6.35),Vector3(17.69,7.2,-6.35))
	_rail(Vector3(17.71,7.2,-6.45),Vector3(17.71,7.2,-8))
	_deck(14.4,16,12,-46.71,-44)
	_rail(Vector3(14.5,12,-46.55),Vector3(14.5,12,-44.04))
	_rail(Vector3(14.58,12,-46.59),Vector3(16,12,-46.59))
	_open_plaza(architecture)
	# S6: sill over the 5 cm gap at the vestibule and a closed turning bay.
	_deck(52.30,55.70,16.802,-24.07,-23.89)
	_deck(52.30,54,16.8,-58.6,-56)
	_rail(Vector3(52.4,16.8,-56),Vector3(52.4,16.8,-58.34))
	_rail(Vector3(52.45,16.8,-58.42),Vector3(54.12,16.8,-58.42))
	# S7: follow the 0.6/28 grade, leave the skybridge portal open.
	_rail(Vector3(55.98,16.952,-53.60),Vector3(77.97,17.424,-53.60))
	_rail(Vector3(78.12,17.37,-53.54),Vector3(78.12,17.4,-51.02))
	_rail(Vector3(78.12,17.54,-50.98),Vector3(78.12,18.14,-49))
	_gate_wings(architecture)
	# S8: complete the missing southwest quadrant of the tram terminus.
	_deck(77.6,82,18,-36,-28.8)
	_rail(Vector3(77.75,18,-36),Vector3(77.75,18,-28.96))
	_rail(Vector3(77.82,18,-28.94),Vector3(82,18,-28.94))
	for sign_z in [-1,1]:
		var z: float = -36.0 + 0.7175 * sign_z
		_box(Vector3(80.26,18.016,z),Vector3(3.48,0.027,0.044),iron)
		_box(Vector3(78.61,18.36,z),Vector3(0.31,0.72,0.20),iron)
	_box(Vector3(78.69,18.69,-36),Vector3(0.23,0.25,2.08),brass)
	_solid(Vector3(78.64,18.4,-36),Vector3(0.36,0.82,2.08))
	_rail(Vector3(95.2,18.18,-48.35),Vector3(106.8,18.18,-48.35))
	# Width changes at both bridgeheads and the forecourt wings.
	for side in [-1,1]:
		_rail(Vector3(119.86,18.17,-36+side*5.18),Vector3(119.86,18.17,-36+side*7.15))
		_rail(Vector3(172.15,20,-36+side*5.18),Vector3(172.15,20,-36+side*10.18))
		_solid(Vector3(204,21.87,-36+side*12.15),Vector3(0.60,1.34,3.30))
	surface.index()
	root.mesh = surface.commit()
	var finish := StandardMaterial3D.new()
	finish.resource_name = "StreetAlloys"
	finish.vertex_color_use_as_albedo = true
	root.mesh.surface_set_material(0,finish)
