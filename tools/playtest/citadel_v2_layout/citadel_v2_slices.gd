extends SceneTree
## Orthographic slice renders of one zone for layout work.
## godot --path . -s res://tools/playtest/citadel_v2_layout/citadel_v2_slices.gd -- --zone=zone_cliff_interior --cx=0 --cz=0 --size=40 --slices=-1:3,3:7 --out=cliff
## Writes .runtime/citadel_v2_eval/slices/<out>_<k>.png (1600x1600, top-down, only y in the slice).

const LevelScript := preload("res://levels/opening_15m_citadel_v2/CitadelV2Level.gd")

func _init() -> void:
	_run.call_deferred()

func _arg(name: String, dflt: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return dflt

func _run() -> void:
	var zone_id := _arg("zone", "zone_exterior")
	var cx := float(_arg("cx", "0"))
	var cz := float(_arg("cz", "0"))
	var size := float(_arg("size", "60"))
	var out := _arg("out", zone_id)
	var slices: PackedStringArray = _arg("slices", "-1:3").split(",")
	var lv = LevelScript.new()
	lv.run_seed = 1900
	root.add_child(lv)
	for i in range(4):
		await physics_frame
	lv.player.visible = false
	var zones: Dictionary = lv.build_result["zones"]
	for zid in zones.keys():
		(zones[zid] as Node3D).visible = (zid == zone_id)
	var zone_node: Node3D = zones[zone_id]
	var world_off := zone_node.global_transform.origin
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-90, 0, 0)
	sun.light_energy = 1.6
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	root.add_child(cam)
	cam.current = true
	get_root().size = Vector2i(1600, 1600)
	var dir := ProjectSettings.globalize_path("res://.runtime/citadel_v2_eval/slices")
	DirAccess.make_dir_recursive_absolute(dir)
	var k := 0
	for sl in slices:
		var parts := sl.split(":")
		var y0 := float(parts[0])
		var y1 := float(parts[1])
		cam.global_position = Vector3(cx, y1 + 0.5, cz)
		cam.rotation_degrees = Vector3(-90, 0, 0)
		cam.near = 0.5
		cam.far = (y1 - y0) + 0.5
		for i in range(4):
			await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s_%d.png" % [dir, out, k])
		print("SLICE ", out, k, " y ", y0, "..", y1)
		k += 1
	quit()
