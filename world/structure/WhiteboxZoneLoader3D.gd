@tool
extends Node3D
class_name WhiteboxZoneLoader3D
## Reusable multi-zone ArchBuilder LevelStructure3D loader & spec registry for 10-zone
## Elden Ring whitebox worlds (Leyndell & Stormveil). Reads master spec JSON, instances
## editable LevelStructure3D zone .tscn scenes (each composed of SmartFloorZone3D,
## SmartWall3D, SmartStair3D, StructureParapet3D, StructureRamp3D, StructureColumn3D,
## StructureArch3D, StructureMass3D, and LevelAnchor3D), tags zone metadata on physics
## bodies, and exposes Grace / Portal anchors.

const PieceScript := preload("res://world/structure/StructurePiece3D.gd")
const LevelStructureScript := preload("res://world/structure/LevelStructure3D.gd")

@export_dir var structures_dir: String = ""
@export_file("*.json") var spec_path: String = ""
@export var zone_count: int = 10

var spec: Dictionary = {}
var graces: Array[Dictionary] = []
var portals: Array[Dictionary] = []
var zones_root: Node3D
var loaded_piece_count: int = 0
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
	if zones_root == null and not structures_dir.is_empty():
		load_world()


func load_world() -> int:
	_load_spec()
	if is_instance_valid(zones_root):
		zones_root.queue_free()
	zones_root = Node3D.new()
	zones_root.name = "WhiteboxZones"
	add_child(zones_root)
	loaded_piece_count = 0
	loaded_mesh_count = 0
	loaded_collider_count = 0
	fog_passable_count = 0

	for i in range(1, zone_count + 1):
		var zid := "zone_%02d" % i
		var path := structures_dir.path_join("%s.tscn" % zid)
		var scene_node := _instantiate_scene(path)
		if scene_node == null:
			push_warning("WhiteboxZoneLoader3D: missing or unreadable structure scene '%s'" % path)
			continue
		scene_node.name = zid
		zones_root.add_child(scene_node)
		_index_zone_tree(scene_node, zid)
	return loaded_piece_count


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


func _instantiate_scene(res_path: String) -> Node:
	if not ResourceLoader.exists(res_path):
		return null
	var packed := ResourceLoader.load(res_path) as PackedScene
	if packed == null:
		return null
	return packed.instantiate()


func _index_zone_tree(node: Node, zid: String) -> void:
	if node is PieceScript:
		loaded_piece_count += 1
		node.set_meta(&"zone_id", zid)
		var col_prop: Variant = node.get("collision")
		if col_prop is bool and not bool(col_prop):
			fog_passable_count += 1
	elif node is StaticBody3D:
		loaded_collider_count += 1
		node.set_meta(&"zone_id", zid)
	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			loaded_mesh_count += 1
			mi.set_meta(&"zone_id", zid)
	for child in node.get_children():
		_index_zone_tree(child, zid)
