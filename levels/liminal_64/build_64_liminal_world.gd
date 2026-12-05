extends SceneTree
## Universal Godot 4.7.2 ArchBuilder generator for all 64 Liminal World structures (F01-F64)
## and progressive stitched mega-world (Stages 1-8).
## Run: Godot --headless --path . -s res://levels/liminal_64/build_64_liminal_world.gd

const DATA_PATH := "res://levels/liminal_64/liminal_64_blueprints.json"
const OUT_DIR := "res://levels/liminal_64/generated/"
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const Wall := preload("res://world/building/recipes/Walls/SmartWall3D.gd")
const FloorZone := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")
const Stair := preload("res://world/building/recipes/Stairs/SmartStair3D.gd")
const Mover := preload("res://world/structure/LevelMover3D.gd")
const RoomLight := preload("res://world/structure/RoomLight3D.gd")
const Socket := preload("res://world/structure/StageSocket3D.gd")

func _initialize() -> void:
	build_all.call_deferred()

func build_all() -> void:
	var txt := FileAccess.get_file_as_string(DATA_PATH)
	var data: Dictionary = JSON.parse_string(txt)
	if data.is_empty():
		push_error("Failed to parse liminal_64_blueprints.json")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var scenes: Array = data.get("scenes", [])
	var placements: Dictionary = data.get("placements", {})
	var world_root := Node3D.new()
	world_root.name = "LiminalWorld64"
	for sc in scenes:
		var sid: String = sc["id"]
		var node := _build_single_structure(sc)
		var p: Array = placements[sid]["world_pos"]
		node.position = Vector3(p[0], p[1], p[2])
		world_root.add_child(node)
		_own_recursive(node, world_root)
		var single_pack := PackedScene.new()
		var copy_root := _build_single_structure(sc)
		_own_recursive(copy_root, copy_root)
		single_pack.pack(copy_root)
		ResourceSaver.save(single_pack, OUT_DIR + sid + ".tscn")
	var mega_pack := PackedScene.new()
	mega_pack.pack(world_root)
	ResourceSaver.save(mega_pack, OUT_DIR + "liminal_64_stitched_world.tscn")
	print("Generated 64 scenes + stitched mega-world successfully.")
	quit(0)

func _build_single_structure(sc: Dictionary) -> Node3D:
	var root := Structure.new()
	root.name = sc["id"]
	var idx := 0
	for fl in sc.get("floors", []):
		var f := FloorZone.new()
		f.name = "Floor_%02d" % idx
		f.position = Vector3(fl[0], fl[1], fl[2])
		root.add_child(f)
		idx += 1
	idx = 0
	for wl in sc.get("walls", []):
		var w := Wall.new()
		w.name = "Wall_%02d" % idx
		w.position = Vector3(wl[0], wl[1], wl[2])
		root.add_child(w)
		idx += 1
	idx = 0
	for sl in sc.get("slopes", []):
		var st := Stair.new()
		st.name = "Slope_%02d" % idx
		st.position = Vector3(sl[0], sl[1], sl[2])
		root.add_child(st)
		idx += 1
	idx = 0
	for mv in sc.get("movers", []):
		var m := Mover.new()
		m.name = mv.get("name", "Mover_%02d" % idx)
		var mp: Array = mv.get("pos", [0, 0, 0])
		m.position = Vector3(mp[0], mp[1], mp[2])
		root.add_child(m)
		idx += 1
	idx = 0
	for pt in sc.get("ports", []):
		var sk := Socket.new()
		sk.name = "Port_%s_%02d" % [pt.get("face", "N"), idx]
		var pp: Array = pt.get("pos", [0, 0, 0])
		sk.position = Vector3(pp[0], pp[1], pp[2])
		root.add_child(sk)
		idx += 1
	idx = 0
	for lt in sc.get("lights", []):
		var rl := RoomLight.new()
		rl.name = "Light_%02d" % idx
		var lp: Array = lt.get("pos", [0, 4, 0])
		rl.position = Vector3(lp[0], lp[1], lp[2])
		root.add_child(rl)
		idx += 1
	return root

func _own_recursive(node: Node, owner_root: Node) -> void:
	for c in node.get_children():
		c.owner = owner_root
		_own_recursive(c, owner_root)
