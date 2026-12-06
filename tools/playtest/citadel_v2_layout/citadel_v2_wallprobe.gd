extends SceneTree
## Wall probe: for each zone-local endpoint, ray-cast 16 horizontal directions at chest height and report
## the nearest hits so a door can be placed on the real wall. Output: .runtime/citadel_v2_eval/wallprobe.txt
## godot --headless -s res://tools/playtest/citadel_v2_layout/citadel_v2_wallprobe.gd

const LevelScript := preload("res://levels/opening_15m_citadel_v2/CitadelV2Level.gd")
const POINTS := {
	"zone_exterior": {"to_cliff": [-34.0, 5.5, 14.4], "to_rot": [0.0, 0.08, 14.0], "culvert": [-16.0, 0.0, 22.0], "promenade": [-34.0, 15.06, 4.0]},
	"zone_cliff_interior": {"lobby": [0.0, 0.0, 5.2], "f2": [8.8, 5.82, 0.0], "r302": [-6.8, 3.07, -3.6], "roof": [0.0, 10.78, -8.4]},
	"zone_rotunda_interior": {"front": [0.0, 0.0, 12.8], "mezz": [-11.2, 2.0, 0.0], "lift": [10.8, 0.0, -4.0], "pit": [0.0, 0.06, -2.4], "dome": [0.0, 13.5, -10.0]},
	"zone_underworks": {"west": [-15.6, -7.04, 0.0], "east": [10.8, -7.04, 0.0], "tee": [0.0, -7.04, 1.6], "sump": [0.0, -12.54, -11.2]},
	"zone_temporal_fold": {"cliff_end": [0.0, 0.0, 14.0], "under_end": [3.6, 0.0, -12.0], "clock": [0.0, 0.12, -16.4]},
}

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var lv = LevelScript.new()
	lv.run_seed = 1900
	root.add_child(lv)
	for i in range(4):
		await physics_frame
	lv.player.process_mode = Node.PROCESS_MODE_DISABLED
	lv.player.collision_layer = 0
	var out: PackedStringArray = []
	for zid in POINTS.keys():
		lv.activate_audit_zone(zid)
		await physics_frame
		await physics_frame
		var ss: PhysicsDirectSpaceState3D = lv.get_world_3d().direct_space_state
		for name in POINTS[zid].keys():
			var v: Array = POINTS[zid][name]
			var p := Vector3(v[0], v[1], v[2])
			var parts: PackedStringArray = []
			for k in range(16):
				var a := TAU * float(k) / 16.0
				var dir := Vector3(sin(a), 0.0, cos(a))
				var from := p + Vector3(0, 1.0, 0)
				var q := PhysicsRayQueryParameters3D.create(from, from + dir * 30.0, 1)
				var h := ss.intersect_ray(q)
				var d := "inf" if h.is_empty() else "%.1f" % from.distance_to(h["position"])
				parts.append("%d°:%s" % [int(round(rad_to_deg(a))), d])
			# vertical clearance
			var up := ss.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.1, 0), p + Vector3(0, 20, 0), 1))
			var dn := ss.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p + Vector3(0, -20, 0), 1))
			out.append("%s.%s %s ceil=%s floor=%s | %s" % [zid, name, str(p), "inf" if up.is_empty() else "%.1f" % (up["position"].y - p.y), "none" if dn.is_empty() else "%.2f" % dn["position"].y, " ".join(parts)])
	var f := FileAccess.open("res://.runtime/citadel_v2_eval/wallprobe.txt", FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	print("WALLPROBE_DONE")
	quit()
