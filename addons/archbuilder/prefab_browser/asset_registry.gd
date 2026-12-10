@tool
extends RefCounted
## Unified registry aggregating procedural catalog.json components and .tscn architectural / room prefabs.

const Components := preload("res://world/building/recipes/Shared/ComponentFactory.gd")

const BAKER_VERSION := "v1"

const SCENE_SOURCES := [
	{"dir": "res://levels/_shared/structures", "category": "公共建筑", "group": "rooms", "grid": 2.4, "color": Color("60a5fa")},
	{"dir": "res://levels/_shared/stages", "category": "标准舞台", "group": "rooms", "grid": 2.4, "color": Color("38bdf8")},
	{"dir": "res://levels/liminal_64", "category": "Liminal64 房间", "group": "rooms", "grid": 2.4, "color": Color("a78bfa")},
	{"dir": "res://levels/backrooms", "category": "后室结构", "group": "rooms", "grid": 2.4, "color": Color("f59e0b")},
	{"dir": "res://world/assemblies", "category": "自定义组装件", "group": "assemblies", "grid": 1.0, "color": Color("34d399")},
]

const CATEGORY_ZH := {
	"Walls": "墙", "Floors": "地面", "Stairs": "楼梯", "Railings": "栏杆", "Doors": "门",
	"Windows": "窗", "Tables": "桌台", "Lighting": "灯具", "Chairs": "座椅", "Cabinets": "柜架",
	"Beds": "床", "Props": "道具", "Outdoor": "室外", "Mechanisms": "机关",
}


static func build_index() -> Array[Dictionary]:
	var items: Array[Dictionary] = []

	# 1. Room & Structure .tscn prefabs (prioritized at top for level & puzzle assembly)
	for src in SCENE_SOURCES:
		var found := _scan_tscn_recursive(str(src["dir"]), 3, 60)
		for path in found:
			var fname := path.get_file().get_basename()
			var pretty := fname.replace("_", " ").capitalize()
			var mtime := FileAccess.get_modified_time(path)
			var ckey := ("%s|%s|%d" % [BAKER_VERSION, path, mtime]).sha256_text().left(16)
			items.append({
				"id": fname,
				"title": pretty,
				"source_kind": "scene",
				"group": str(src["group"]),
				"category": str(src["category"]),
				"path": path,
				"entry": {},
				"cells": [Vector2i(0, 0)],
				"open_edges": [],
				"structure_type": "compound",
				"piece_color": src["color"],
				"grid_hint": float(src["grid"]),
				"cache_key": ckey,
			})

	# 2. Procedural catalog.json components
	var catalog := Components.load_catalog()
	var cat_items: Array = catalog.get("items", []) if catalog is Dictionary else []
	for raw in cat_items:
		if not (raw is Dictionary):
			continue
		var entry: Dictionary = raw
		var cid := str(entry.get("id", ""))
		if cid == "":
			continue
		var raw_cat := str(entry.get("category", "Props"))
		var zh_cat := str(CATEGORY_ZH.get(raw_cat, raw_cat))
		var title := str(entry.get("label", cid))
		var ckey := ("%s|cat|%s|%s" % [BAKER_VERSION, cid, str(entry.get("defaults", {}))]).sha256_text().left(16)
		items.append({
			"id": cid,
			"title": title,
			"source_kind": "catalog",
			"group": "catalog",
			"category": zh_cat,
			"path": "",
			"entry": entry,
			"cells": [Vector2i(0, 0)],
			"open_edges": [],
			"structure_type": "gallery",
			"piece_color": Color("38bdf8"),
			"grid_hint": 0.5,
			"cache_key": ckey,
		})

	return items


static func _scan_tscn_recursive(dir_path: String, max_depth: int, limit: int) -> Array[String]:
	var out: Array[String] = []
	if max_depth < 0 or not DirAccess.dir_exists_absolute(dir_path):
		return out
	var da := DirAccess.open(dir_path)
	if da == null:
		return out
	da.list_dir_begin()
	var name := da.get_next()
	while name != "" and out.size() < limit:
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if da.current_is_dir():
				if name != "test" and name != "tests":
					var sub := _scan_tscn_recursive(full, max_depth - 1, limit - out.size())
					for s in sub:
						out.append(s)
			elif name.ends_with(".tscn"):
				out.append(full)
		name = da.get_next()
	da.list_dir_end()
	out.sort()
	return out
