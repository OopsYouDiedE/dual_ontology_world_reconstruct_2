@tool
extends RefCounted
## Unified registry aggregating procedural catalog.json components and .tscn architectural / room prefabs.

const Components := preload("res://world/building/recipes/Shared/ComponentFactory.gd")

const BAKER_VERSION := "v1"

const SCENE_SOURCES := [
	{"dir": "res://interactables", "group": "scene", "category": "交互物体", "grid": 0.25, "color": Color("c5a260")},
]

const EXPLICIT_SCENES := [
	{"path": "res://levels/prologue_imperial_tower/TeaKiosk.tscn", "group": "assemblies", "category": "序章建筑", "grid": 0.25, "color": Color("f59e0b")},
	{"path": "res://levels/prologue_imperial_tower/ParcelOffice.tscn", "group": "assemblies", "category": "序章建筑", "grid": 0.25, "color": Color("c2845a")},
	{"path": "res://levels/prologue_imperial_tower/PeriodPiece.tscn", "group": "assemblies", "category": "序章构件", "grid": 0.25, "color": Color("b87333")},
	{"path": "res://levels/prologue_imperial_tower/WorkshopPiece.tscn", "group": "assemblies", "category": "序章构件", "grid": 0.25, "color": Color("d97706")},
	{"path": "res://levels/prologue_imperial_tower/HillsidePiece.tscn", "group": "assemblies", "category": "序章构件", "grid": 0.25, "color": Color("4ade80")},
	{"path": "res://levels/prologue_imperial_tower/TeaPiece.tscn", "group": "assemblies", "category": "序章构件", "grid": 0.1, "color": Color("fbbf24")},
	{"path": "res://levels/prologue_imperial_tower/EnvelopePiece.tscn", "group": "assemblies", "category": "序章体量", "grid": 0.25, "color": Color("38bdf8")},
]

const CATEGORY_ZH := {
	"Walls": "墙", "Floors": "地面", "Stairs": "楼梯", "Railings": "栏杆", "Doors": "门",
	"Windows": "窗", "Tables": "桌台", "Lighting": "灯具", "Chairs": "座椅", "Cabinets": "柜架",
	"Beds": "床", "Props": "道具", "Outdoor": "室外", "Mechanisms": "机关",
}


static func build_index() -> Array[Dictionary]:
	var items: Array[Dictionary] = []

	# 1. Placeable scenes. Tests are excluded from the editor palette.
	for src in SCENE_SOURCES:
		var found := _scan_tscn_recursive(str(src["dir"]), 3)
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

	for spec in EXPLICIT_SCENES:
		var path := str(spec["path"])
		if not ResourceLoader.exists(path):
			continue
		var fname := path.get_file().get_basename()
		var pretty := fname.replace("_", " ").capitalize()
		var mtime := FileAccess.get_modified_time(path)
		var ckey := ("%s|%s|%d" % [BAKER_VERSION, path, mtime]).sha256_text().left(16)
		items.append({
			"id": fname,
			"title": pretty,
			"source_kind": "scene",
			"group": str(spec["group"]),
			"category": str(spec["category"]),
			"path": path,
			"entry": {},
			"cells": [Vector2i(0, 0)],
			"open_edges": [],
			"structure_type": "compound",
			"piece_color": spec["color"],
			"grid_hint": float(spec["grid"]),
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


static func _scan_tscn_recursive(dir_path: String, max_depth: int) -> Array[String]:
	var out: Array[String] = []
	if max_depth < 0 or not DirAccess.dir_exists_absolute(dir_path):
		return out
	var da := DirAccess.open(dir_path)
	if da == null:
		return out
	da.list_dir_begin()
	var name := da.get_next()
	while name != "":
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if da.current_is_dir():
				if name != "test" and name != "tests":
					var sub := _scan_tscn_recursive(full, max_depth - 1)
					for s in sub:
						out.append(s)
			elif name.ends_with(".tscn") and not name.begins_with("test_"):
				out.append(full)
		name = da.get_next()
	da.list_dir_end()
	out.sort()
	return out
