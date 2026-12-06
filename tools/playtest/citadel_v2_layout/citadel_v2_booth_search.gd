extends SceneTree
## Finds free floor spots for sealed swap booths with real physics queries.
## godot --headless --path . -s res://tools/playtest/citadel_v2_layout/citadel_v2_booth_search.gd -- --zone=zone_cliff_interior --x=-6.8 --y=3.1 --z=-3.6 --r=5
## Coordinates are WORLD coordinates. Prints the closest spots (booth floor centre + door yaw) where the
## booth shell and the clear space in front of its door are empty and the floor is flat.

const LevelScript := preload("res://levels/opening_15m_citadel_v2/CitadelV2Level.gd")
const OUT_W: float = 2.7
const OUT_H: float = 2.8
const OUT_L: float = 2.9
const FRONT_L: float = 1.8


func _init() -> void:
	_run.call_deferred()


func _arg(name: String, dflt: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return dflt


func _run() -> void:
	var zone_id := _arg("zone", "zone_cliff_interior")
	var c := Vector3(float(_arg("x", "0")), float(_arg("y", "0")), float(_arg("z", "0")))
	var r := float(_arg("r", "5"))
	var fy := float(_arg("fy", "1.0"))   # how far above/below c.y the floor may sit
	var lv = LevelScript.new()
	lv.run_seed = 1900
	root.add_child(lv)
	for i in range(4):
		await physics_frame
	lv.streaming.focus_only(zone_id)
	for i in range(3):
		await physics_frame
	var space: PhysicsDirectSpaceState3D = lv.get_world_3d().direct_space_state
	var found: Array[Dictionary] = []
	var step := 0.4
	var x := -r
	while x <= r:
		var z := -r
		while z <= r:
			var fx := c.x + x
			var fz := c.z + z
			var ray := PhysicsRayQueryParameters3D.create(Vector3(fx, c.y + fy + 0.01, fz), Vector3(fx, c.y - fy, fz), 1)
			var hit := space.intersect_ray(ray)
			if not hit.is_empty() and StreamingZone.zone_of(hit["collider"] as Node) == zone_id:
				var gy: float = hit["position"].y
				for yaw_deg in [0, 90, 180, 270]:
					if _fits(space, Vector3(fx, gy, fz), deg_to_rad(float(yaw_deg))):
						found.append({"pos": Vector3(fx, gy, fz), "yaw": yaw_deg, "d": Vector2(x, z).length()})
			z += step
		x += step
	found.sort_custom(func(a, b): return a["d"] < b["d"])
	print("BOOTH_SEARCH zone=%s candidates=%d" % [zone_id, found.size()])
	for i in range(mini(12, found.size())):
		var f: Dictionary = found[i]
		print("  pos=(%.2f, %.2f, %.2f) door_yaw=%d d=%.2f" % [f["pos"].x, f["pos"].y, f["pos"].z, f["yaw"], f["d"]])
	quit()


## Booth frame: door on +Z. yaw turns the booth around Y (door direction = basis * +Z).
func _fits(space: PhysicsDirectSpaceState3D, floor_pos: Vector3, yaw: float) -> bool:
	var b := Basis(Vector3.UP, yaw)
	# flat floor under the footprint
	for o in [Vector3(-1.2, 0, -1.3), Vector3(1.2, 0, -1.3), Vector3(-1.2, 0, 1.3), Vector3(1.2, 0, 1.3), Vector3(0, 0, 2.2)]:
		var p: Vector3 = floor_pos + b * o
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.4, 0), p + Vector3(0, -0.4, 0), 1)
		var h := space.intersect_ray(q)
		if h.is_empty() or absf(h["position"].y - floor_pos.y) > 0.04:
			return false
	if _hits(space, floor_pos + b * Vector3(0, OUT_H * 0.5 + 0.06, 0), b, Vector3(OUT_W, OUT_H - 0.12, OUT_L)):
		return false
	var front := floor_pos + b * Vector3(0, 1.3, OUT_L * 0.5 + FRONT_L * 0.5)
	return not _hits(space, front, b, Vector3(2.0, 2.2, FRONT_L))


func _hits(space: PhysicsDirectSpaceState3D, centre: Vector3, b: Basis, size: Vector3) -> bool:
	var sh := BoxShape3D.new()
	sh.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(b, centre)
	q.collision_mask = 1
	return not space.intersect_shape(q, 1).is_empty()
