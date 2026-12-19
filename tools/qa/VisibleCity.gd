extends RefCounted
## World-space snapshot of rendered triangles. Unlike layer-1 physics this sees
## overhangs, leaves, shop signs and the individual instances of static batches.
var vertices := PackedVector3Array()
var labels := PackedStringArray()
var surfaces := PackedStringArray()
var surface_ends := PackedInt32Array()
var ends := PackedInt32Array()
var tree := TriangleMesh.new()
var props: Array[Dictionary] = []
var first_hits := {} # face index -> world points seen by any audit camera

func add_mesh(label: String, mesh: Mesh, xf: Transform3D) -> void:
	var offset := vertices.size() / 3
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i)
		surfaces.append(mat.resource_name if mat else label)
		var arrays := mesh.surface_get_arrays(i)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		offset += (indices.size() if not indices.is_empty() else arrays[Mesh.ARRAY_VERTEX].size()) / 3
		surface_ends.append(offset)
	vertices.append_array(xf * mesh.get_faces())
	labels.append(label)
	ends.append(vertices.size() / 3)


func collect(level: Node3D) -> void:
	for district in ["Architecture", "MemoryFadeBoundary"]:
		for node: MeshInstance3D in level.get_node(district).find_children("*", "MeshInstance3D", true, false):
			if node.mesh and node.is_visible_in_tree() and not node.is_queued_for_deletion():
				add_mesh(str(level.get_path_to(node)), node.mesh, node.global_transform)
	for node: MultiMeshInstance3D in level.get_node("UrbanBotanicalProps").find_children("*", "MultiMeshInstance3D", false, false):
		var mm := node.multimesh
		var has_placements := mm.has_meta(&"placements")
		var transforms: Array = mm.get_meta(&"placements") if has_placements else []
		for i in mm.instance_count:
			var local: Transform3D = transforms[i] if (DisplayServer.get_name() == "headless" and i < transforms.size()) else mm.get_instance_transform(i)
			var xf := node.global_transform * local
			props.append({"id": "%s[%d]" % [node.name, i], "xf": xf, "mesh": mm.mesh})


func build() -> bool:
	return tree.create_from_faces(vertices)


func finish_of(index: int) -> String:
	return surfaces[surface_ends.bsearch(index + 1)]


func owner_of(index: int) -> String:
	return labels[ends.bsearch(index + 1)]


func cast(a: Vector3, b: Vector3) -> Dictionary:
	var hit := tree.intersect_segment(a, b)
	if not hit.is_empty():
		hit["id"] = owner_of(hit.face_index)
	return hit


func frame(camera: Camera3D, width := 64, height := 36) -> Dictionary:
	var samples := []
	var counts := {}
	var span := tan(deg_to_rad(camera.fov * 0.5))
	for y in height:
		for x in width:
			var uv := (Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(width, height)
			var plane := (uv * 2.0 - Vector2.ONE) * span * Vector2(float(width) / height, -1)
			var ray := (camera.global_basis * Vector3(plane.x, plane.y, -1)).normalized()
			var eye := camera.global_position
			var hit := cast(eye + ray * camera.near, eye + ray * camera.far)
			var key: String = hit.get("id", "sky")
			counts[key] = counts.get(key, 0) + 1
			if not hit.is_empty():
				var p: Vector3 = hit.position
				if not first_hits.has(hit.face_index):
					first_hits[hit.face_index] = []
				first_hits[hit.face_index].append(p)
				samples.append([x, y, key, p.x, p.y, p.z, eye.distance_to(p), hit.face_index])
	return {"grid": [width, height], "counts": counts, "visible": samples}
