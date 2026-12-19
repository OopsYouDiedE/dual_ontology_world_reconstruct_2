@tool
class_name StructureRamp3D
extends "res://world/structure/StructurePiece3D.gd"
## Parametric sloped ramp, bridge slab, or diagonal structural beam between two 3D points.
## Supports draggable start/end handles in 2D plan and 3D viewport, plus automatic collision.

const MassPiece := preload("res://world/structure/StructureMass3D.gd")

@export var start_point: Vector3 = Vector3.ZERO:
	set(v): start_point = v; shape_changed()
@export var end_point: Vector3 = Vector3(6.0, 2.0, 0.0):
	set(v): end_point = v; shape_changed()
@export_range(0.1, 40.0, 0.05) var width: float = 4.0:
	set(v): width = maxf(0.1, v); shape_changed()
@export_range(0.05, 20.0, 0.05) var thickness: float = 0.6:
	set(v): thickness = maxf(0.05, v); mesh_changed()
## When true, start_point and end_point sit along the top walkable surface (shifted down by 0.5 * thickness).
@export var top_aligned: bool = true:
	set(v): top_aligned = v; mesh_changed()
@export var material_key: String = "stairs":
	set(v): material_key = v; mesh_changed()
@export var material: Material:
	set(v): material = v; mesh_changed()
@export var collision: bool = true:
	set(v): collision = v; mesh_changed()


func plan_kind() -> String:
	return "stair"


func shape_key() -> Array:
	return [start_point, end_point, width]


func neighbor_margin() -> float:
	return width * 0.5 + 0.05


func plan_outline() -> PackedVector2Array:
	var a := to_plan(start_point)
	var b := to_plan(end_point)
	var dir := b - a
	if dir.length() < 0.01:
		dir = Vector2.RIGHT
	var side := dir.orthogonal().normalized() * width * 0.5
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

	var delta := end_point - start_point
	var length := delta.length()
	if length < 0.05:
		return

	var x_axis := delta / length
	var up_ref := Vector3.UP if absf(x_axis.dot(Vector3.UP)) < 0.99 else Vector3.BACK
	var z_axis := x_axis.cross(up_ref).normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	var basis := Basis(x_axis, y_axis, z_axis)
	if absf(basis.determinant()) < 1e-6:
		return

	var mid := 0.5 * (start_point + end_point)
	if top_aligned:
		mid -= y_axis * (0.5 * thickness)
	var xform := Transform3D(basis, mid)
	var box_size := Vector3(length, thickness, width)

	var mi := MeshInstance3D.new()
	mi.name = "RampMesh"
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.material_override = material if material != null else MassPiece.whitebox_material(material_key)
	mi.transform = xform
	mi.set_meta(GENERATED_META, true)
	add_child(mi)

	if collision and (not is_inside_tree() or absf(global_transform.basis.determinant()) >= 1e-6):
		var body := StaticBody3D.new()
		body.name = "Collision"
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = box_size
		cs.shape = bs
		cs.transform = xform
		body.add_child(cs)
		body.set_meta(GENERATED_META, true)
		add_child(body)
