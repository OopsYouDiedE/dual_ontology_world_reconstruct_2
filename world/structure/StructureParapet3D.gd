@tool
class_name StructureParapet3D
extends "res://world/structure/StructurePiece3D.gd"
## Parametric crenellated castle battlement parapet between two points.
## Generates a continuous base wall plus evenly spaced merlons and collision.

const MassPiece := preload("res://world/structure/StructureMass3D.gd")

@export var start_point: Vector3 = Vector3.ZERO:
	set(v): start_point = v; shape_changed()
@export var end_point: Vector3 = Vector3(6.0, 0.0, 0.0):
	set(v): end_point = v; shape_changed()
@export_range(0.1, 10.0, 0.05) var wall_height: float = 1.2:
	set(v): wall_height = maxf(0.1, v); mesh_changed()
@export_range(0.0, 5.0, 0.05) var merlon_height: float = 0.9:
	set(v): merlon_height = maxf(0.0, v); mesh_changed()
@export_range(0.1, 4.0, 0.05) var thickness: float = 0.7:
	set(v): thickness = maxf(0.1, v); shape_changed()
@export_range(1.0, 8.0, 0.1) var merlon_spacing: float = 3.0:
	set(v): merlon_spacing = maxf(1.0, v); mesh_changed()
@export_range(0.2, 4.0, 0.05) var merlon_width: float = 1.4:
	set(v): merlon_width = maxf(0.2, v); mesh_changed()
@export var material_key: String = "wall":
	set(v): material_key = v; mesh_changed()
@export var material: Material:
	set(v): material = v; mesh_changed()
@export var collision: bool = true:
	set(v): collision = v; mesh_changed()


func plan_kind() -> String:
	return "wall"


func shape_key() -> Array:
	return [start_point, end_point, thickness]


func neighbor_margin() -> float:
	return thickness * 0.5 + 0.05


func plan_outline() -> PackedVector2Array:
	var a := to_plan(start_point)
	var b := to_plan(end_point)
	var dir := b - a
	if dir.length() < 0.01:
		dir = Vector2.RIGHT
	var side := dir.orthogonal().normalized() * thickness * 0.5
	return PackedVector2Array([a + side, b + side, b - side, a - side])


func plan_handles() -> Array:
	return [
		{"id": &"start", "position": to_plan(start_point)},
		{"id": &"end", "position": to_plan(end_point)},
	]


func set_plan_handle(id: StringName, plan_position: Vector2) -> void:
	if absf(to_scope().basis.determinant()) < 1e-6:
		return
	match id:
		&"start":
			start_point = from_plan(plan_position, start_point.y)
		&"end":
			end_point = from_plan(plan_position, end_point.y)


func handle_height(id: StringName) -> float:
	return (start_point if id == &"start" else end_point).y


func snap_targets() -> PackedVector2Array:
	return PackedVector2Array([to_plan(start_point), to_plan(end_point)])


func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var horiz := Vector3(end_point.x - start_point.x, 0.0, end_point.z - start_point.z)
	var length := horiz.length()
	if length < 0.05:
		return

	var ux := horiz / length
	var z_axis := Vector3(-ux.z, 0.0, ux.x)
	var basis := Basis(ux, Vector3.UP, z_axis)
	var mat := material if material != null else MassPiece.whitebox_material(material_key)

	var body: StaticBody3D = null
	if collision and (not is_inside_tree() or absf(global_transform.basis.determinant()) >= 1e-6):
		body = StaticBody3D.new()
		body.name = "Collision"
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta(GENERATED_META, true)
		add_child(body)

	var base_y := 0.5 * (start_point.y + end_point.y)
	var base_mid := 0.5 * (start_point + end_point) + Vector3(0.0, 0.5 * wall_height, 0.0)
	_add_box_part("ParapetBase", Vector3(length, wall_height, thickness), Transform3D(basis, base_mid), mat, body)

	if length >= 2.0 and merlon_height > 0.05:
		var count := maxi(1, int(floor(length / maxf(1.0, merlon_spacing))))
		var step := length / float(count)
		var mw := minf(merlon_width, maxf(0.2, step * 0.9))
		for i in count:
			var dist := (float(i) + 0.5) * step
			var m_pos := Vector3(start_point.x, base_y, start_point.z) + ux * dist + Vector3(0.0, wall_height + 0.5 * merlon_height, 0.0)
			_add_box_part("Merlon%d" % i, Vector3(mw, merlon_height, thickness), Transform3D(basis, m_pos), mat, body)


func _add_box_part(part_name: String, box_size: Vector3, xform: Transform3D, mat: Material, body: StaticBody3D) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.material_override = mat
	mi.transform = xform
	mi.set_meta(GENERATED_META, true)
	add_child(mi)
	if body != null:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = box_size
		cs.shape = bs
		cs.transform = xform
		body.add_child(cs)
