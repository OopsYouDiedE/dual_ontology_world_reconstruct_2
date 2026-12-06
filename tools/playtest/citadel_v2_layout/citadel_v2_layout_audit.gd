extends SceneTree
## Static layout audit of the streamed Citadel V2 world (zone solids that interpenetrate).
## godot --headless --path . -s res://tools/playtest/citadel_v2_layout/citadel_v2_layout_audit.gd [-- --depth=0.3]

const LevelScript := preload("res://levels/opening_15m_citadel_v2/CitadelV2Level.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var depth := 0.3
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--depth="):
			depth = float(a.substr(8))
	var t0 := Time.get_ticks_msec()
	var lv = LevelScript.new()
	lv.run_seed = 1900
	root.add_child(lv)
	for i in range(3):
		await physics_frame
	var build_ms := Time.get_ticks_msec() - t0
	var rep := StreamingLayoutAudit.audit_world(lv.streaming, depth, ["zone_temporal_fold|zone_exterior", "zone_temporal_fold|zone_cliff_interior", "zone_temporal_fold|zone_rotunda_interior", "zone_temporal_fold|zone_underworks"])
	print("LAYOUT_AUDIT build_ms=%d issues=%d" % [build_ms, rep.size()])
	for line in rep:
		print(line)
	for id in lv.streaming.zones.keys():
		var z: StreamingZone = lv.streaming.zones[id]
		print("ZONE %s aabb=%s" % [id, str(z.world_aabb())])
	quit()
