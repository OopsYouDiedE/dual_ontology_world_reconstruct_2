extends SceneTree
## Walks the real player into every swap booth (both directions) and checks the swap lands in the twin booth.
## godot --headless --fixed-fps 60 --path . -s res://tools/playtest/citadel_v2_layout/citadel_v2_swap_check.gd
const LevelScript := preload("res://levels/opening_15m_citadel_v2/CitadelV2Level.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var lv = LevelScript.new()
	lv.run_seed = 1900
	root.add_child(lv)
	for i in range(30):
		await physics_frame
	var w: StreamingWorld = lv.streaming
	var bad := 0
	for s in w.swaps:
		for side in ["a", "b"]:
			var src: StreamingBooth = s[side]
			var other := "b" if side == "a" else "a"
			var dst: StreamingBooth = s[other]
			var zid: String = s[side + "_zone"]
			w.current_zone = zid
			w._want = {}
			w._refresh_active(true)
			for k in range(4):
				await physics_frame
			var start := src.global_transform * Vector3(0.0, 0.1, 1.7)
			var face := src.global_transform.basis * Vector3(0, 0, -1)
			lv.player.spawn_at(start, atan2(-face.x, -face.z), 0.0)
			var n0 := w.swap_count
			# walk in: 12 frames of motion along -z of the booth frame (door opens by proximity)
			for k in range(150):
				var want := src.global_transform * Vector3(0.0, 0.0, -1.0)
				var d: Vector3 = want - lv.player.global_position
				d.y = 0.0
				Input.action_press("move_up", 1.0)
				await physics_frame
				if w.swap_count > n0:
					break
			Input.action_release("move_up")
			var ok := w.swap_count == n0 + 1
			var local := dst.to_local_point(lv.player.global_position) if ok else Vector3.ZERO
			print("SWAP %s %s: swapped=%s zone=%s dst_local=(%.2f,%.2f,%.2f) pos=%s" % [s["id"], side, ok, w.current_zone, local.x, local.y, local.z, str(lv.player.global_position)])
			if not ok or absf(local.x) > 1.3 or absf(local.z) > 1.4:
				bad += 1
			for k in range(60):
				await physics_frame
	print("SWAP_CHECK bad=%d count=%d" % [bad, w.swap_count])
	quit()
