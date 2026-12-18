@tool
extends StructurePiece3D
## Shared ArchBuilder footprint and translation handle. Imported kits may have
## world-baked vertices, so the handle belongs at their visual centre, not (0,0).
var _bounds := AABB()
var _preview: MeshInstance3D

func rebuild() -> void:
	var first := true
	for visual: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if not visual.mesh:
			continue
		var box := (global_transform.affine_inverse() * visual.global_transform) * visual.get_aabb()
		_bounds = box if first else _bounds.merge(box)
		first = false
	if first:
		_bounds = AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 0.6, 0.6))

func show_mesh(value: Mesh) -> void:
	if not is_instance_valid(_preview):
		_preview = MeshInstance3D.new()
		_preview.name = "Preview"
		add_child(_preview)
	_preview.mesh = value

func plan_label() -> String:
	return str(name)

func plan_outline() -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in [0, 4, 5, 1]:
		points.append(to_plan(_bounds.get_endpoint(i)))
	return points

func plan_handles() -> Array:
	return [{"id": &"move", "position": to_plan(_bounds.get_center())}]

func handle_height(_id: StringName) -> float:
	return _bounds.get_center().y

func set_plan_handle(_id: StringName, point: Vector2) -> void:
	var delta := point - to_plan(_bounds.get_center())
	var parent_basis := to_scope().basis * basis.inverse()
	position += parent_basis.inverse() * Vector3(delta.x, 0, delta.y)
