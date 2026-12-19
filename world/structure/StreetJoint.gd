@tool
extends RefCounted
## Variants of indexed static kits: a socket can omit complete triangles and
## a relief profile adjusts matching vertices in local metres. Operate on the
## instance only: never rewrite a cached GLB, skeleton or physics mesh.
static func fit(source: ArrayMesh, profiles: Dictionary, socket := AABB()) -> ArrayMesh:
	var result := ArrayMesh.new()
	if source == null:
		return result
	for i in source.get_surface_count():
		if source.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays := source.surface_get_arrays(i)
		var material := source.surface_get_material(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var raw_idx: Variant = arrays[Mesh.ARRAY_INDEX]
		var indices: PackedInt32Array = raw_idx if raw_idx is PackedInt32Array else PackedInt32Array()
		if socket.has_volume() and not indices.is_empty():
			var kept := PackedInt32Array()
			for t in range(0, indices.size(), 3):
				var a := indices[t]
				var b := indices[t+1]
				var c := indices[t+2]
				if socket.has_point(verts[a]) and socket.has_point(verts[b]) and socket.has_point(verts[c]):
					continue
				kept.append(a)
				kept.append(b)
				kept.append(c)
			if kept.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = kept
		if material and profiles.has(material.resource_name):
			var profile: Callable = profiles[material.resource_name]
			for j in verts.size():
				verts[j] = profile.call(verts[j])
			arrays[Mesh.ARRAY_VERTEX] = verts
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(result.get_surface_count() - 1, material)
	return result
