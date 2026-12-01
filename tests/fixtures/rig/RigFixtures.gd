extends RefCounted
## Shared fixtures for the character precision-rig tests.

## A tiny MeshInstance3D whose ArrayMesh carries the given blend shapes (one triangle).
static func blend_mesh(mesh_name: String, shapes: Array) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for s in shapes:
		mesh.add_blend_shape(StringName(s))
	var verts := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.1, 0, 0), Vector3(0, 0.1, 0)])
	var normals := PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var blends := []
	for i in shapes.size():
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		var moved := PackedVector3Array()
		for v in verts:
			moved.append(v + Vector3(0, 0, 0.01 * (i + 1)))
		b[Mesh.ARRAY_VERTEX] = moved
		b[Mesh.ARRAY_NORMAL] = normals
		blends.append(b)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, blends)
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	return mi

static func load_json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

## Hips-attached coat hem chains outside and behind each thigh: hem_<side>_01..04
## (0.11 m segments hanging straight down). Returns the chain root names.
static func add_hem_chains(skel: Skeleton3D, hips: int) -> Array:
	var roots := []
	var hips_rest := skel.get_bone_global_rest(hips)
	for spec in [["hem_side_l", Vector3(0.27, -0.06, 0.02)], ["hem_side_r", Vector3(-0.27, -0.06, 0.02)], ["hem_back_l", Vector3(0.11, -0.04, -0.17)], ["hem_back_r", Vector3(-0.11, -0.04, -0.17)]]:
		var parent := hips
		for i in 4:
			var bone_name := "%s_%02d" % [spec[0], i + 1]
			var idx := skel.add_bone(bone_name)
			skel.set_bone_parent(idx, parent)
			if i == 0:
				# Root sits at a skeleton-space point with identity global orientation.
				var b_inv := hips_rest.basis.orthonormalized().inverse()
				skel.set_bone_rest(idx, Transform3D(b_inv, hips_rest.affine_inverse() * (hips_rest.origin + spec[1])))
				roots.append(bone_name)
			else:
				skel.set_bone_rest(idx, Transform3D(Basis(), Vector3(0, -0.11, 0)))
			skel.reset_bone_pose(idx)
			parent = idx
	return roots
