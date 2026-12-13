extends Node3D
## The same paper becomes a load-bearing, hookable walking surface.
const SIZE := Vector3(1.78,0.09,3.86)
var _probe := PhysicsShapeQueryParameters3D.new()
var print_face := MeshInstance3D.new()


func _init(paper: Material) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(SIZE.x,1.82,SIZE.z)
	_probe.shape = shape
	_probe.collision_mask = 7
	var slab := BoxMesh.new()
	slab.size = SIZE
	var _mesh := MeshInstance3D.new()
	_mesh.mesh = slab
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color("333333")
	_mesh.material_override = edge
	_mesh.set_meta(&"whitebox_preserve",true)
	add_child(_mesh)
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE.x-0.09,SIZE.z-0.11)
	print_face.mesh = plane
	print_face.position.y = SIZE.y*0.5+0.003
	print_face.rotation.y = PI
	print_face.material_override = paper
	print_face.set_meta(&"whitebox_preserve",true)
	add_child(print_face)


func aim(player: ShoulderPlayer3D) -> bool:
	var basis_yaw := Basis(Vector3.UP,player.yaw)
	global_transform = Transform3D(basis_yaw,player.global_position+basis_yaw*Vector3(0,0.052,-SIZE.z*0.5-0.08))
	_probe.transform = global_transform.translated(Vector3.UP*0.87)
	_probe.exclude = [player.get_rid()]
	return player.is_on_floor() and get_world_3d().direct_space_state.intersect_shape(_probe,1).is_empty()


func build(host: Node) -> void:
	print_face.material_override = print_face.material_override.duplicate()
	reparent(host,true)
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = SIZE
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	add_to_group(&"photo_bridges")
	show()
