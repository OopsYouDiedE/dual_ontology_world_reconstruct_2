extends SceneTree

var failed := false
var seen := {}
var stats := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func inspect(path: String, library: bool) -> void:
	var page := (load(path) as PackedScene).instantiate()
	root.add_child(page)
	for piece in page.get_children():
		var key := str(piece.get_meta("source_id"))
		check(not seen.has(key), key)
		seen[key] = true
		var mesh: ArrayMesh = piece._preview.mesh
		var arrays := mesh.surface_get_arrays(0)
		var size := mesh.get_aabb().size
		check(size.is_finite() and mesh.get_aabb().has_volume(),key+" bounds")
		check(size.is_equal_approx(Vector3(piece.width, piece.height, piece.depth)), key+" envelope")
		check(is_zero_approx(mesh.get_aabb().position.y), key+" ground")
		var count: int = arrays[Mesh.ARRAY_INDEX].size()/3
		check(mesh.get_meta("finish_indices", 0)>0,key+" missing finish")
		check(count>40 and mesh.surface_get_array_len(0)>24,key+" triangles")
		var lods: Dictionary = mesh.get_meta("lod_counts",{})
		check(lods.size()==2,key+" LOD "+str(lods.size()))
		for lod in lods.values():
			check(lod%3==0 and lod<count*3,key+" indices")
		check(piece.plan_handles().size()==2 and piece.plan_outline().size()==4,key+" handles")
		stats[piece.pattern] = stats.get(piece.pattern,0)+1
		if library:
			for limits in [Vector2i(1,1), Vector2i(10,8)]:
				piece.bays = limits.x
				piece.rows = limits.y
				var variant_mesh: ArrayMesh = piece.generator().build(piece)
				check(variant_mesh.get_meta("lod_counts",{}).size()==2,key+" variant LOD")
				check(variant_mesh.get_meta("finish_indices",0)>0,key+" variant finish")
				check(variant_mesh.get_aabb().size.is_equal_approx(size), key+" variant")
			print(piece.pattern," ",count," triangles ",size," LOD ",lods.values())
			for v in arrays[Mesh.ARRAY_VERTEX]: check(v.is_finite(),key+" point")
			for n in arrays[Mesh.ARRAY_NORMAL]: check(n.is_normalized(),key+" normal")
	if library:
		var sample = page.get_child(0)
		sample.set_plan_handle(&"size",Vector2(sample.position.x+1,2))
		sample.solid = true
		sample.rebuild()
		check(sample._body.get_child_count()==1,"collision")
		var packed := PackedScene.new()
		check(packed.pack(page)==OK,"pack")
		var copy := packed.instantiate()
		root.add_child(copy)
		var part = copy.get_child(0)
		check(part.width==2 and part.depth==4 and part.solid and part.profile==sample.profile,"round trip")
		copy.free()
	page.free()

func run() -> void:
	inspect("res://levels/prologue_imperial_tower/WorkshopLibrary.tscn",true)
	check(stats.size()==41 and seen.size()==41,"library")
	inspect("res://levels/prologue_imperial_tower/MemberLibrary.tscn",true)
	check(stats.size()==129 and seen.size()==129,"combined library")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--workshop="):
			seen.clear()
			stats.clear()
			var folder := arg.trim_prefix("--workshop=")
			for file in DirAccess.get_files_at(folder):
				if file.ends_with(".tscn"):
					inspect(folder.path_join(file),false)
					print(file," ",seen.size())
			check(seen.size()==28936 and stats.size()==41,"production")
	print("Workshop ",seen.size()," records ",stats.size()," patterns")
	quit(1 if failed else 0)
