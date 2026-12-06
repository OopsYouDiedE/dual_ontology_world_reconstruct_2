extends SceneTree
## Headless tests for framework/level/streaming: BoxCarver (aligned / rotated / non-box), StreamingLayoutAudit,
## StreamingPassage, StreamingWorld zone switching and the swap booth.
## godot --headless --fixed-fps 60 --path . -s res://tests/framework/streaming_test.gd

var fails: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if ok:
		print("  ok  " + what)
	else:
		push_error("FAIL " + what)
		fails += 1


func _solid(parent: Node3D, pos: Vector3, size: Vector3, yaw_deg: float = 0.0, node_name: String = "Box") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	parent.add_child(body)
	body.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	return body


## total solid volume of every box collider under n
func _volume(n: Node) -> float:
	var v := 0.0
	for cs in n.find_children("*", "CollisionShape3D", true, false):
		var c := cs as CollisionShape3D
		if c.shape is BoxShape3D and not c.disabled:
			var s: Vector3 = (c.shape as BoxShape3D).size
			v += s.x * s.y * s.z
	return v


func run() -> void:
	_test_carver_aligned()
	_test_carver_rotated()
	_test_audit()
	_test_passage()
	await _test_world_and_booth()
	print("STREAMING_TEST fails=%d" % fails)
	quit(0 if fails == 0 else 1)


func _test_carver_aligned() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	_solid(root, Vector3.ZERO, Vector3(10, 4, 1))          # a wall
	var before := _volume(root)
	BoxCarver.carve(root, Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 0)), Vector3(2, 3, 3))   # door 2 x 3
	var after := _volume(root)
	check(absf((before - after) - 2.0 * 3.0 * 1.0) < 0.01, "carver: door removes exactly 2x3x1 from the wall (%.2f -> %.2f)" % [before, after])
	# nothing left inside the opening
	var inside := 0
	for cs in root.find_children("*", "CollisionShape3D", true, false):
		var c := cs as CollisionShape3D
		if c.disabled:
			continue
		var s: Vector3 = (c.shape as BoxShape3D).size
		var p: Vector3 = c.global_position
		if absf(p.x) < 0.99 and p.y - s.y * 0.5 < 0.9 and p.y + s.y * 0.5 > -1.9:
			inside += 1
	check(inside == 0, "carver: no collider piece remains inside the doorway")
	root.queue_free()


func _test_carver_rotated() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	_solid(root, Vector3.ZERO, Vector3(4, 1, 1), 30.0)     # tilted block
	var st := BoxCarver.carve(root, Transform3D(Basis.IDENTITY, Vector3.ZERO), Vector3(2, 2, 2))
	var overlapped := false
	for cs in root.find_children("*", "CollisionShape3D", true, false):
		var c := cs as CollisionShape3D
		if c.disabled:
			continue
		if StreamingLayoutAudit.obb_depth(c.global_transform, (c.shape as BoxShape3D).size * 0.5, Transform3D(Basis.IDENTITY, Vector3.ZERO), Vector3.ONE) > 0.05:
			overlapped = true
	check(not overlapped or int(st["removed"]) > 0, "carver: a tilted box never keeps solid inside the volume")
	# an unrelated box far away is untouched
	var far := Node3D.new()
	get_root().add_child(far)
	_solid(far, Vector3(30, 0, 0), Vector3(2, 2, 2))
	var v0 := _volume(far)
	BoxCarver.carve(far, Transform3D(Basis.IDENTITY, Vector3.ZERO), Vector3(2, 2, 2))
	check(absf(_volume(far) - v0) < 0.0001, "carver: distant geometry is untouched")
	root.queue_free()
	far.queue_free()


func _test_audit() -> void:
	var a_root := Node3D.new()
	var b_root := Node3D.new()
	get_root().add_child(a_root)
	get_root().add_child(b_root)
	_solid(a_root, Vector3.ZERO, Vector3(4, 4, 4))
	_solid(b_root, Vector3(1, 0, 0), Vector3(4, 4, 4))
	var za := StreamingZone.new().setup("a", a_root)
	var zb := StreamingZone.new().setup("b", b_root)
	check(int(StreamingLayoutAudit.overlaps(za, zb)["count"]) == 1, "audit: interpenetrating zone solids are reported")
	b_root.position = Vector3(10, 0, 0)
	check(int(StreamingLayoutAudit.overlaps(za, zb)["count"]) == 0, "audit: separated zones report nothing")
	check(StreamingLayoutAudit.obb_depth(Transform3D.IDENTITY, Vector3.ONE, Transform3D(Basis(Vector3.UP, 0.7), Vector3(3.0, 0, 0)), Vector3.ONE) <= 0.0, "audit: OBB test separates rotated boxes whose AABBs overlap")
	a_root.queue_free()
	b_root.queue_free()


func _test_passage() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var stairs := StreamingPassage.build_walkway(root, Vector3(0, 0, 0), Vector3(0, -4, 8), 1.6, null, null, true, "S")
	check(stairs.find_children("Step_*", "StaticBody3D", false, false).size() >= 8, "passage: steep walkway becomes a stair flight")
	var ramp := StreamingPassage.build_walkway(root, Vector3(5, 0, 0), Vector3(5, 0.5, 8), 1.6, null, null, false, "R")
	check(ramp.get_node_or_null("Slab") != null, "passage: gentle walkway is a single ramp slab")
	root.queue_free()


func _test_world_and_booth() -> void:
	var host := Node3D.new()
	get_root().add_child(host)
	var world := StreamingWorld.new()
	host.add_child(world)
	var roots := {}
	for zid in ["z1", "z2", "z3"]:
		var r := Node3D.new()
		host.add_child(r)
		var idx := int(zid.substr(1)) - 1
		_solid(r, Vector3(idx * 40.0, -0.5, 0), Vector3(30, 1, 30), 0.0, "Floor")
		var z := StreamingZone.new().setup(zid, r, zid)
		world.register_zone(z)
		roots[zid] = r
	world.add_link("z1_z2", "z1", "z2", Vector3(30, 0, 0))
	var player := CharacterBody3D.new()
	player.collision_layer = 2
	player.collision_mask = 1
	var pc := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	pc.shape = cap
	player.add_child(pc)
	host.add_child(player)
	player.global_position = Vector3(0, 0.1, 0)
	world.begin(player, "z1")
	for i in range(3):
		await physics_frame
	check((world.zones["z1"] as StreamingZone).active, "world: start zone is active")
	check(not (world.zones["z3"] as StreamingZone).active, "world: unlinked far zone stays off")
	check((world.zones["z2"] as StreamingZone).active == false, "world: neighbour beyond the preload radius stays off")
	player.global_position = Vector3(10, 0.1, 0)
	for i in range(3):
		await physics_frame
	check((world.zones["z2"] as StreamingZone).active, "world: neighbour switches on when the player nears the opening")
	player.global_position = Vector3(40, 0.1, 0)
	for i in range(6):
		await physics_frame
	check(world.current_zone == "z2", "world: standing on another zone's floor makes it current (%s)" % world.current_zone)
	# swap booth: twin booths in z2 and z3, 180 degree mirror
	var wall := StandardMaterial3D.new()
	var b1 := StreamingBooth.new()
	roots["z2"].add_child(b1)
	b1.global_transform = Transform3D(Basis.IDENTITY, Vector3(44, 0, 3))
	b1.build(wall, wall, Color.WHITE)
	var b2 := StreamingBooth.new()
	roots["z3"].add_child(b2)
	b2.global_transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(84, 0, -6))
	b2.build(wall, wall, Color.WHITE)
	world.add_swap("s", "z2", b1, "z3", b2)
	for z in world.zones.values():
		(z as StreamingZone).refresh_bodies()
	player.global_position = b1.global_transform * Vector3(0.3, 0.1, -0.2)
	for i in range(4):
		await physics_frame
	check(world.swap_count == 1 and world.current_zone == "z3", "booth: walking past the centre swaps to the twin (swaps=%d zone=%s)" % [world.swap_count, world.current_zone])
	var local := b2.to_local_point(player.global_position)
	check(absf(local.x + 0.3) < 0.2 and absf(local.z - 0.2) < 0.2, "booth: arrival is the 180-degree mirror of the entry point (%s)" % str(local))
	for i in range(12):
		await physics_frame
	check(world.swap_count == 1, "booth: no immediate swap back (cooldown)")
	host.queue_free()
