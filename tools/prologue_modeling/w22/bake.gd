extends SceneTree
## Input is transient Z-to-Y converted vertex data from build.py, not a runtime dependency.
const TARGET := "res://assets/architecture/hillside/"

func _initialize() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[-1]))
	if not data is Array or data.size() != 33:
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET))
	var meshes := {}
	for item in data:
		var key: String = item.key
		if not key.is_valid_ascii_identifier() or meshes.has(key):
			quit(1)
			return
		var mesh := _make(item)
		if mesh == null or not mesh.get_aabb().is_finite():
			push_error(key)
			quit(1)
			return
		meshes[key] = mesh
	for key in meshes:
		if ResourceSaver.save(meshes[key], TARGET + key + ".res", ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
	print("Hillside prototypes: ", meshes.size())
	quit()

func _make(item: Dictionary) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for v in item.vertices:
		points.append(Vector3(v[0],v[1],v[2]))
	normals.resize(points.size())
	var triangles := PackedInt32Array()
	var face_ids := PackedInt32Array()
	for i in item.faces.size():
		var face: Array = item.faces[i]
		# Source polygons are convex caps or strip cells. Reverse for Godot clockwise faces.
		for k in range(1, face.size()-1):
			var a := int(face[0])
			var b := int(face[k+1])
			var c := int(face[k])
			var n := (points[c]-points[a]).cross(points[b]-points[a])
			if n.length_squared() < 1e-20:
				continue
			if item.smooth[i]:
				for j in [a,b,c]:
					normals[j] += n
			triangles.append_array([a,b,c])
			face_ids.append(i)
	var material := StandardMaterial3D.new()
	material.resource_name = "HillsideFoliage"
	if item.key.begins_with("bench") or item.key.begins_with("cargo"):
		material.resource_name = "HillsideTimber"
	elif item.key.begins_with("planter"):
		material.resource_name = "Glaze"
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.31 if material.resource_name == "Glaze" else 0.76
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in face_ids.size():
		var i := face_ids[t]
		var a := points[triangles[3*t]]
		var b := points[triangles[3*t+1]]
		var c := points[triangles[3*t+2]]
		var flat := (c-a).cross(b-a).normalized()
		st.set_color(Color(item.colors[i]).srgb_to_linear())
		st.set_uv2(Vector2(.78, .32) if item.colors[i] in ["cb8a3b", "344157"] else Vector2(0, material.roughness))
		for k in 3:
			var j := triangles[3*t+k]
			var n := normals[j].normalized() if item.smooth[i] else flat
			st.set_normal(flat if n == Vector3.ZERO else n)
			st.add_vertex(points[j])
	st.index()
	st.set_material(material)
	var mesh := st.commit()
	mesh.resource_name = item.key
	return mesh
