@tool
extends Node3D
class_name WhiteboxZoneLoader3D
## Reusable multi-zone GLB whitebox loader & spec registry for 10-zone Elden Ring
## whitebox worlds (Leyndell, Stormveil). Reads master spec JSON, mounts zone GLBs,
## generates trimesh colliders on solid architectural surfaces while keeping fog gates
## and Grace light beacons passable, and exposes Grace / Portal / Shortcut anchors.

@export_dir var zones_dir: String = ""
@export_file("*.json") var spec_path: String = ""
@export var zone_count: int = 10

var spec: Dictionary = {}
var graces: Array[Dictionary] = []
var portals: Array[Dictionary] = []
var zones_root: Node3D
var loaded_mesh_count: int = 0
var loaded_collider_count: int = 0
var fog_passable_count: int = 0


static func er_to_gd(v: Array) -> Vector3:
	if v.size() < 3:
		return Vector3.ZERO
	return Vector3(float(v[0]), float(v[1]), -float(v[2]))


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if zones_root == null and not zones_dir.is_empty():
		load_world()


func load_world() -> int:
	_load_spec()
	if is_instance_valid(zones_root):
		zones_root.queue_free()
	zones_root = Node3D.new()
	zones_root.name = "WhiteboxZones"
	add_child(zones_root)
	loaded_mesh_count = 0
	loaded_collider_count = 0
	fog_passable_count = 0

	for i in range(1, zone_count + 1):
		var zid := "zone_%02d" % i
		var path := zones_dir.path_join("%s.glb" % zid)
		var scene_node := _instantiate_glb(path)
		if scene_node == null:
			push_warning("WhiteboxZoneLoader3D: missing or unreadable GLB '%s'" % path)
			continue
		scene_node.name = zid
		zones_root.add_child(scene_node)
		_attach_solid_colliders(scene_node, zid)
	return loaded_mesh_count


func _load_spec() -> void:
	spec.clear()
	graces.clear()
	portals.clear()
	if spec_path.is_empty() or not FileAccess.file_exists(spec_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(spec_path))
	if not (parsed is Dictionary):
		return
	spec = parsed as Dictionary
	var g_dict: Dictionary = spec.get("graces", {})
	var idx := 0
	for gid in g_dict:
		var entry: Dictionary = g_dict[gid]
		var label := str(entry.get("name", entry.get("name_en", gid)))
		if entry.has("name_zh") and entry.has("name_en"):
			label = "%s (%s)" % [str(entry["name_en"]), str(entry["name_zh"])]
		graces.append({
			"id": str(gid),
			"index": idx,
			"label": label,
			"pos": er_to_gd(entry.get("pos", [0, 0, 0])),
			"zone": str(entry.get("zone", "")),
		})
		idx += 1

	var p_dict: Dictionary = spec.get("shared_portals", {})
	for pid in p_dict:
		var p_entry: Dictionary = p_dict[pid]
		portals.append({
			"id": str(pid),
			"pos": er_to_gd(p_entry.get("pos", [0, 0, 0])),
			"w": float(p_entry.get("w", 4.0)),
			"h": float(p_entry.get("h", 4.5)),
			"between": p_entry.get("between", []),
		})


func _instantiate_glb(res_path: String) -> Node:
	if ResourceLoader.exists(res_path):
		var packed := ResourceLoader.load(res_path) as PackedScene
		if packed != null:
			return packed.instantiate()
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	if gltf.append_from_file(abs_path, state) == OK:
		return gltf.generate_scene(state)
	return null


func _is_non_solid_whitebox_mesh(mi: MeshInstance3D) -> bool:
	if mi.name.begins_with("Grace_"):
		return true
	if mi.mesh != null and mi.mesh.get_surface_count() > 0:
		var mat := mi.mesh.surface_get_material(0)
		if mat != null and mat.resource_name == "WB_fog":
			return true
	return false


func _attach_solid_colliders(node: Node, zid: String) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			loaded_mesh_count += 1
			mi.set_meta(&"zone_id", zid)
			if _is_non_solid_whitebox_mesh(mi):
				fog_passable_count += 1
			else:
				mi.create_trimesh_collision()
				loaded_collider_count += 1
				for ch in mi.get_children():
					if ch is StaticBody3D:
						ch.set_meta(&"mesh_name", mi.name)
						ch.set_meta(&"zone_id", zid)
	for child in node.get_children():
		_attach_solid_colliders(child, zid)
