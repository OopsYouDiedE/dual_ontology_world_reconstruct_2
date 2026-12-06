extends SceneTree
## Dump the collision geometry (world-space triangles of every static collider, the same source the soak
## navmesh is baked from) of one liminal_64 structure scene for the 3D view in the soak report (tools only).
##   Godot --headless --path . -s res://tools/playtest/liminal_mesh.gd -- --scene=res://levels/liminal_64/batch_01/f01/f01_var_a_canonical.tscn --out=.runtime/x.bin
## Binary layout (little endian): int32 vertex_float_count, float32[...] xyz, int32 index_count, int32[...] triangle indices.
## Prints  MESH <scene_id> verts=<n> tris=<n>  (or MESH_FAIL ...).

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene := ""
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = a.get_slice("=", 1)
		elif a.begins_with("--out="):
			out = a.get_slice("=", 1)
	var id := scene.get_file().get_basename()
	var ps := load(scene) as PackedScene if scene != "" and ResourceLoader.exists(scene) else null
	var inst: Node3D = ps.instantiate() as Node3D if ps != null else null
	if inst == null or out == "":
		print("MESH_FAIL ", id, " cannot load or no --out")
		quit(1)
		return
	root.add_child(inst)
	for i in 3:
		await physics_frame
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationMeshGenerator.parse_source_geometry_data(nm, src, inst)
	var verts: PackedFloat32Array = _floats(src.get_vertices())
	var idx: PackedInt32Array = src.get_indices()
	var dir := ProjectSettings.globalize_path(out) if out.begins_with("res://") else out
	DirAccess.make_dir_recursive_absolute(dir.get_base_dir())
	var f := FileAccess.open(dir, FileAccess.WRITE)
	if f == null:
		print("MESH_FAIL ", id, " cannot write ", dir)
		quit(1)
		return
	f.store_32(verts.size())
	f.store_buffer(verts.to_byte_array())
	f.store_32(idx.size())
	f.store_buffer(idx.to_byte_array())
	f.close()
	print("MESH ", id, " verts=", verts.size() / 3, " tris=", idx.size() / 3)
	quit()

func _floats(v) -> PackedFloat32Array:
	if v is PackedFloat32Array:
		return v
	var out := PackedFloat32Array()
	for p in v:
		out.append(p.x)
		out.append(p.y)
		out.append(p.z)
	return out
