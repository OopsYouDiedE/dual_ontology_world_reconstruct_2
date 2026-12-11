extends SceneTree
## Regenerates the cropped close-up hand meshes from the weighted MPFB wardrobe base.
## godot --headless --script tools/character_pipeline/bake_note_grips.gd -- <MPFB-base.glb> <res://output-folder>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		push_error("Expected the weighted MPFB base GLB and output folder")
		quit(2)
		return
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(args[0], state) != OK:
		push_error("Could not read the MPFB wardrobe-base export")
		quit(1)
		return
	var body := doc.generate_scene(state) as Node3D
	quit(0 if _bake(body, args[1]) else 1)

static func _bake(body: Node3D, output_path: String) -> bool:
	var sk_list := body.find_children("*", "Skeleton3D", true, false)
	var src_mi: MeshInstance3D = null
	for cand in body.find_children("*", "MeshInstance3D", true, false):
		if cand.name.to_lower() == "detective_body":
			src_mi = cand as MeshInstance3D
			break
	if sk_list.is_empty() or src_mi == null:
		body.free()
		return false
	var sk := sk_list[0] as Skeleton3D
	var src_mesh := src_mi.mesh
	if src_mesh == null or src_mesh.get_surface_count() == 0:
		body.free()
		return false
	var arr := src_mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var bpv := bones.size() / verts.size()

	# Extract the Detective's hand and wrist by MPFB-exported skin influences. Both sides
	# share the same fitted wrist profile; mirroring requires a matching winding reversal.
	var r_hand_idx := sk.find_bone("mixamorig_RightHand")
	var r_arm_set := {}
	var r_thumb_set := {}
	for i in sk.get_bone_count():
		var bn := sk.get_bone_name(i)
		if bn.begins_with("mixamorig_RightHand") or bn == "mixamorig_RightForeArm":
			r_arm_set[i] = true
		if bn.begins_with("mixamorig_RightHandThumb"):
			r_thumb_set[i] = true
	if r_hand_idx < 0 or r_arm_set.is_empty():
		body.free()
		return false
	var hand_rest := sk.get_bone_global_rest(r_hand_idx)
	var wrist := hand_rest.origin
	var z_axis := -hand_rest.basis.y.normalized()
	var thumb_ref := Vector3(0.0, 0.0, 1.0)
	var x_axis := thumb_ref.cross(z_axis).normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	var inv_src := Basis(x_axis, y_axis, z_axis).inverse()

	var posed := _hand_skin_matrices(sk, inv_src.inverse())
	# All measurements are relative to the paper's side edge, independent of sheet width.
	# Match the wrist envelope in DeskNote3D for exact contact at the end of the reach.
	var paper_frame := Transform3D(Basis(Vector3.UP, deg_to_rad(24.0)).scaled_local(Vector3.ONE * 0.83),
		Vector3(0.028, -0.061, 0.089))
	var paper_to_wrist := paper_frame.affine_inverse()
	var result := {}
	for side_key: String in ["right", "left"]:
		var is_left: bool = (side_key == "left")
		var dst_basis := Basis(Vector3.BACK, deg_to_rad(-28.0))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in range(0, indices.size(), 3):
			var keep := true
			var local_v := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
			var local_n := [Vector3.UP, Vector3.UP, Vector3.UP]
			var tri_uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
			for k in 3:
				var v := indices[t + k]
				var wsum := 0.0
				var thumb := 0.0
				for j in bpv:
					var bind := bones[v * bpv + j]
					var weight := weights[v * bpv + j]
					if r_arm_set.has(bind):
						wsum += weight
					if r_thumb_set.has(bind):
						thumb += weight
				if wsum < 0.45:
					keep = false
					break
				var vs := inv_src * (verts[v] - wrist)
				if vs.z > 0.114:
					keep = false
					break
				var skinned_v := Vector3.ZERO
				var skinned_n := Vector3.ZERO
				for j in bpv:
					var weight := weights[v * bpv + j]
					if weight <= 0.0:
						continue
					var skin: Transform3D = posed[bones[v * bpv + j]]
					skinned_v += (skin * verts[v]) * weight
					var n_t := skin.basis.inverse().transposed() * norms[v]
					if n_t.length_squared() > 1e-12:
						n_t = n_t.normalized()
					skinned_n += n_t * weight
				vs = dst_basis * inv_src * (skinned_v - wrist)
				var ns := (dst_basis * inv_src * skinned_n).normalized()
				var pos := paper_frame * vs
				# Local contact corrective: flatten the pad by a few mm where it meets the paper.
				# Decay the correction outside the sheet so the web and knuckles retain volume.
				var near_edge := 1.0 - smoothstep(0.002, 0.016, pos.x)
				if thumb >= 0.50:
					pos.y = lerpf(pos.y, maxf(0.0027, pos.y + 0.005), near_edge)
				else:
					pos.y = lerpf(pos.y, minf(-0.0022, pos.y), near_edge)
				vs = paper_to_wrist * pos
				if is_left:
					vs.x = -vs.x
					ns.x = -ns.x
				local_v[k] = vs
				local_n[k] = ns
				if not uvs.is_empty():
					tri_uv[k] = uvs[v]
			if not keep:
				continue
			var order := [0, 2, 1] if is_left else [0, 1, 2]
			for idx_k in order:
				st.set_normal(local_n[idx_k])
				st.set_uv(tri_uv[idx_k])
				st.add_vertex(local_v[idx_k])
		st.index()
		result[side_key] = st.commit()
	body.free()
	for side: String in result:
		var status := ResourceSaver.save(result[side], output_path.path_join("note_grip_" + side + ".res"), ResourceSaver.FLAG_COMPRESS)
		if status != OK:
			push_error("Could not save posed note grip: %s" % error_string(status))
			return false
	return true

## Bake a paper-specific grip from the exported phalanges. The thumb presses the
## visible margin and the slightly staggered fingers curl behind the sheet.
static func _hand_skin_matrices(sk: Skeleton3D, frame: Basis) -> Array[Transform3D]:
	const CURLS := {
		"Thumb": Vector3(18, 10, 2), "Index": Vector3(15, 28, 19),
		"Middle": Vector3(21, 34, 22), "Ring": Vector3(28, 42, 24), "Pinky": Vector3(34, 46, 26),
	}
	sk.reset_bone_poses()
	for digit: String in CURLS:
		for phalanx in 3:
			var i := sk.find_bone("mixamorig_RightHand" + digit + str(phalanx + 1))
			if i < 0:
				continue
			var rest := sk.get_bone_global_rest(i).basis.orthonormalized()
			var toward := frame * (Vector3(-0.7, -0.85, 0.05) if digit != "Thumb" else Vector3(-1, -0.18, 0.0))
			var axis := rest.inverse() * rest.y.cross(toward).normalized()
			if not axis.is_zero_approx():
				sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(axis, deg_to_rad(CURLS[digit][phalanx])))
	var out: Array[Transform3D] = []
	for i in sk.get_bone_count():
		out.append(sk.get_bone_global_pose(i) * sk.get_bone_global_rest(i).affine_inverse())
	return out
