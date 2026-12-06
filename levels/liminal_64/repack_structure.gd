extends SceneTree
## Rebuild the packed variant scenes of one structure from its FxxStructure3D.gd script, keeping each
## scene's root name and variant_mode. Use after editing the structure's scripts.
##   Godot --headless --path . -s res://levels/liminal_64/repack_structure.gd -- f02 [f05 ...]
## Each fNN is looked up under levels/liminal_64/batch_*/fNN/; every fNN_var_*.tscn there is rebuilt in place.

const ROOT_DIR := "res://levels/liminal_64"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var failed := 0
	for id in OS.get_cmdline_user_args():
		var dir := _find_dir(id)
		if dir == "":
			push_error("structure %s not found" % id)
			failed += 1
			continue
		var script_path := "%s/%sStructure3D.gd" % [dir, id.to_upper()]
		for f in DirAccess.get_files_at(dir):
			if f.begins_with(id + "_var_") and f.ends_with(".tscn"):
				failed += _repack(script_path, dir.path_join(f))
	quit(1 if failed > 0 else 0)

func _find_dir(id: String) -> String:
	for b in DirAccess.get_directories_at(ROOT_DIR):
		if b.begins_with("batch_") and DirAccess.dir_exists_absolute("%s/%s/%s" % [ROOT_DIR, b, id]):
			return "%s/%s/%s" % [ROOT_DIR, b, id]
	return ""

func _repack(script_path: String, scene_path: String) -> int:
	var old: Node = (load(scene_path) as PackedScene).instantiate()
	var root_name := old.name
	var variant = old.get("variant_mode")
	old.free()
	var inst: Node3D = (load(script_path) as GDScript).new()
	inst.name = root_name
	if variant != null:
		inst.set("variant_mode", variant)
	inst.build_structure()
	_own(inst, inst)
	var shadows: int = inst.shadow_light_count()
	var ports: int = inst.liminal_ports().size()
	var packed := PackedScene.new()
	var err := packed.pack(inst)
	if err == OK:
		err = ResourceSaver.save(packed, scene_path)
	print("%s %s variant=%s shadows=%d ports=%d" % ["OK" if err == OK else "FAIL", scene_path.get_file(), str(variant), shadows, ports])
	inst.free()
	return 0 if err == OK and shadows <= 2 and ports >= 2 else 1

func _own(node: Node, owner_root: Node) -> void:
	for c in node.get_children():
		c.owner = owner_root
		_own(c, owner_root)
