extends SceneTree
## Headless packer for one or more FxxStructure3D.gd scripts.
## Usage:
##   godot472 --headless --path . -s res://levels/liminal_64/pack_structure.gd -- \
##     res://levels/liminal_64/batch_01/f01/F01Structure3D.gd res://levels/liminal_64/batch_01/f01/f01_var_a_canonical.tscn

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args.size() % 2 != 0:
		push_error("Expected pairs of <script_res_path> <scene_res_path> after --")
		quit(1)
		return
	var failed: int = 0
	for i in range(0, args.size(), 2):
		var script_path: String = args[i]
		var scene_path: String = args[i + 1]
		var script_res = load(script_path)
		if script_res == null:
			push_error("Failed to load script: %s" % script_path)
			failed += 1
			continue
		var inst: Node3D = script_res.new()
		if inst == null:
			push_error("Failed to instantiate: %s" % script_path)
			failed += 1
			continue
		if inst.has_method("build_structure"):
			inst.build_structure()
		_own_recursive(inst, inst)
		var shadow_cnt: int = int(inst.call("shadow_light_count")) if inst.has_method("shadow_light_count") else 0
		var ports_cnt: int = (inst.call("liminal_ports") as Array).size() if inst.has_method("liminal_ports") else 0
		var lot: Dictionary = inst.call("derive_lot") if inst.has_method("derive_lot") else {}
		if shadow_cnt > 2:
			push_error("%s violates Forward+ shadow light budget: %d > 2" % [script_path, shadow_cnt])
			failed += 1
		if ports_cnt < 2:
			push_error("%s has fewer than 2 splice ports: %d" % [script_path, ports_cnt])
			failed += 1
		var packed := PackedScene.new()
		var err: int = packed.pack(inst)
		if err != OK:
			push_error("Failed to pack %s: err=%d" % [scene_path, err])
			failed += 1
			inst.free()
			continue
		err = ResourceSaver.save(packed, scene_path)
		if err != OK:
			push_error("Failed to save %s: err=%d" % [scene_path, err])
			failed += 1
		else:
			var floors_n: int = (inst.call("floors") as Array).size()
			var walls_n: int = (inst.call("walls") as Array).size()
			var walkable_n: int = (lot.get("floors", []) as Array).size()
			print("OK %s -> %s (floors=%d walls=%d ports=%d shadows=%d walkable=%d)" % [
				script_path.get_file(), scene_path.get_file(),
				floors_n, walls_n, ports_cnt, shadow_cnt, walkable_n
			])
		inst.free()
	quit(1 if failed > 0 else 0)

func _own_recursive(node: Node, owner_root: Node) -> void:
	for c in node.get_children():
		c.owner = owner_root
		_own_recursive(c, owner_root)
