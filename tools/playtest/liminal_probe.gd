extends SceneTree
## Physics probe for one liminal_64 structure scene (tools only): what is at a point, how the real
## player moves from a point.
##   hits: Godot --headless --path . -s res://tools/playtest/liminal_probe.gd -- --scene=res://… --mode=hits --at=10.65,3.3,3.6 --radius=1.2
##     lists every collider (node path, shape, size / bounds, position) touching a sphere.
##   walk: … --mode=walk --from=10.65,0.1,9.3 --dir=0,-1 [--seconds=10] [--sprint] [--jump]
##     drops the real RoguePlayer at --from and holds a heading (world x,z); prints position every 0.5 s.
##   up:   … --mode=up --at=x,y,z   prints the headroom: the distance from the point up to the first collider.

const Walker := preload("res://tools/playtest/LiminalWalker.gd")

func _initialize() -> void:
	run.call_deferred()

func _vec(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]) if p.size() > 2 else 0.0, float(p[p.size() - 1]))

func run() -> void:
	var o := {"mode": "hits", "radius": "1.0", "seconds": "10"}
	var flags := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			o[a.get_slice("=", 0).substr(2)] = a.get_slice("=", 1)
		else:
			flags[a] = true
	var inst: Node3D = (load(o.scene) as PackedScene).instantiate()
	root.add_child(inst)
	for i in 3:
		await physics_frame
	match o.mode:
		"hits":
			_hits(inst, o)
		"up":
			var at := _vec(o.at)
			var hit := inst.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.UP * 30.0, 1))
			print("UP ", "no collider within 30 m" if hit.is_empty() else "headroom %.2f m below %s" % [at.distance_to(hit.position), str(hit.collider.get_path()).get_slice("/", 4)])
		"walk":
			await _walk(inst, o, flags)
	quit()

func _hits(inst: Node3D, o: Dictionary) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new()
	sp.radius = float(o.radius)
	q.shape = sp
	q.transform = Transform3D(Basis.IDENTITY, _vec(o.at))
	q.collision_mask = 1
	var seen := {}
	for h in inst.get_world_3d().direct_space_state.intersect_shape(q, 128):
		var col: Object = h.collider
		if seen.has(col):
			continue
		seen[col] = true
		for ch in col.get_children():
			if ch is CollisionShape3D and ch.shape != null:
				var sh: Shape3D = ch.shape
				var info := sh.get_class()
				if sh is BoxShape3D:
					info += " size=" + str(sh.size)
				elif sh is ConcavePolygonShape3D:
					var f: PackedVector3Array = sh.get_faces()
					var bb := AABB(ch.global_transform * f[0], Vector3.ZERO)
					for v in f:
						bb = bb.expand(ch.global_transform * v)
					info += " faces=%d bounds=%s" % [f.size() / 3, str(bb)]
				print("HIT ", "/".join(str(ch.get_path()).split("/").slice(3)), " | ", info, " | at ", ch.global_position)

func _walk(inst: Node3D, o: Dictionary, flags: Dictionary) -> void:
	var w := Walker.new()
	w.setup(inst, "tourist", 1, 1e9, "probe")
	root.add_child(w)
	w.player = Walker.PlayerScene.instantiate()
	w.player.first_person = true
	inst.get_parent().add_child(w.player)
	w.player.spawn_at(_vec(o["from"]), 0.0)
	var d: PackedStringArray = o["dir"].split(",")
	var dir := Vector3(float(d[0]), 0.0, float(d[1]))
	var frames := int(float(o.seconds) * 60.0)
	for i in frames:
		await physics_frame
		w._walk_dir(dir, flags.has("--sprint"))
		if flags.has("--jump") and i % 45 == 0:
			w.player.request_jump()
		if i % 30 == 0:
			var p: Vector3 = w.player.global_position
			print("WALK t=%.1f pos=(%.2f, %.2f, %.2f) floor=%s" % [float(i) / 60.0, p.x, p.y, p.z, str(w.player.is_on_floor())])
	w._release()
