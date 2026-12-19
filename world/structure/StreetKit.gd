@tool
extends RefCounted
## Static street dressing. Recipes use kit-local transforms; a parent may place the
## complete assembly anywhere. Keep CPU transforms for Godot's dummy renderer.

static func paired_row(stations: Array, half_width: float, yaw: float) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for center: Vector3 in stations:
		for side in [-1, 1]:
			var angle := deg_to_rad(yaw if side < 0 else yaw + 180.0)
			result.append(Transform3D(Basis(Vector3.UP, angle), center + Vector3.BACK * side * half_width))
	return result


static func collect(node: Node, meshes: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh != null:
		meshes[String(node.name)] = node.mesh
	for child in node.get_children():
		collect(child, meshes)


static func assemble(parent: Node3D, kit: PackedScene, recipe: Dictionary, shadows := GeometryInstance3D.SHADOW_CASTING_SETTING_ON, no_shadow_keys: Array = []) -> int:
	if not parent or not kit:
		return 0
	var source := kit.instantiate()
	if source == null:
		return 0
	var meshes := {}
	collect(source, meshes)
	source.free()
	var count := 0
	for key in recipe:
		var placements: Array = recipe[key]
		if not meshes.has(key):
			push_error("Missing street part: %s" % key)
			continue
		if placements.is_empty():
			continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = meshes[key]
		batch.instance_count = placements.size()
		for i in placements.size():
			batch.set_instance_transform(i, placements[i])
		batch.set_meta(&"placements", placements.duplicate())
		var node := MultiMeshInstance3D.new()
		node.name = "MMI_" + key
		node.multimesh = batch
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if no_shadow_keys.has(key) else shadows
		parent.add_child(node)
		count += placements.size()
	return count
