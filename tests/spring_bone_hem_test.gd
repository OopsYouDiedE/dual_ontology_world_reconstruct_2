extends SceneTree
## Spring bones (SpringBoneSimulator3D) for hem_* / braid_* chains: auto-detection and
## extra_bones.json, CENTER_FROM_BONE Hips, leg collision capsules; running + a sharp turn give
## the hem inertia without flinging it, and no hem joint ends up inside a leg capsule.
## <godot> --headless --path . -s res://tests/spring_bone_hem_test.gd

const Cast := preload("res://gameplay/crossing/ProductionCast.gd")
const Fx := preload("res://tests/fixtures/rig/RigFixtures.gd")
const FIXTURE_SOURCE := "res://tests/fixtures/rig/fixture_hero" + ".glb"  # virtual model_source; only the sidecar JSON exists

var failed := 0
var passed := 0
var holder: Node3D
var skel: Skeleton3D
var animator: CharacterAnimator
var hem_joints: Array[int] = []
var hem_chains := {}   # root name -> [root idx, tip idx]
var rest_dir := {}     # root name -> hips-space direction root->tip at rest
var stats := {}
var last_dir := {}     # root name -> latest hips-space direction root->tip

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("PASS  ", what)
	else:
		failed += 1
		print("FAIL  ", what)

func _initialize() -> void:
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func spawn(features: Dictionary, source := "", with_hem := true) -> void:
	if holder != null:
		holder.queue_free()
		await process_frame
	holder = Node3D.new()
	root.add_child(holder)
	Cast.attach_hero(holder, "detective", features)
	if source != "":
		holder.set_meta("model_source", source)
	skel = holder.get_meta("skeleton")
	animator = holder.get_meta("character_animator")
	hem_joints.clear()
	hem_chains.clear()
	if with_hem:
		var roots := Fx.add_hem_chains(skel, skel.find_bone("mixamorig_Hips"))
		for r in roots:
			var base: String = (r as String).trim_suffix("_01")
			hem_chains[base] = [skel.find_bone(r), skel.find_bone(base + "_04")]
			for i in [2, 3, 4]:
				hem_joints.append(skel.find_bone("%s_%02d" % [base, i]))
		animator.rebuild_rig()
	skel.skeleton_updated.connect(_on_updated)
	reset_stats()

func reset_stats() -> void:
	stats = {"min_clear": INF, "max_dev": 0.0, "lag_back": 0.0, "lag_side": 0.0, "lag_h": 0.0, "n": 0, "dev_now": 0.0, "pinned": 0}

func hips_space(p: Vector3) -> Vector3:
	return skel.get_bone_global_pose(skel.find_bone("mixamorig_Hips")).affine_inverse() * p

## Capsule core segment + radius in skeleton space, from the collider node itself.
func capsule_segments() -> Array:
	var out := []
	var springs: SpringBoneSimulator3D = animator.rig().springs
	if springs == null:
		return out
	for cap in animator.rig().spring_colliders:
		var bone_xf := skel.get_bone_global_pose(cap.bone)
		var xf := bone_xf * Transform3D(Basis(cap.rotation_offset), cap.position_offset)
		var half := maxf(0.0, cap.height * 0.5 - cap.radius)
		var axis := xf.basis.orthonormalized() * Vector3.UP
		out.append([xf.origin - axis * half, xf.origin + axis * half, cap.radius])
	return out

func _on_updated() -> void:
	if animator == null or animator.rig() == null or animator.rig().springs == null:
		return
	var segs := capsule_segments()
	for base in hem_chains:
		# The chain root is pinned to the hips (not simulated). When the swinging thigh itself
		# sweeps over that pinned root no solver can keep the chain out, so those frames are
		# counted separately instead of as hem penetration.
		var root_p := skel.get_bone_global_pose(hem_chains[base][0]).origin
		var pinned_inside := false
		for s in segs:
			var rc := Geometry3D.get_closest_point_to_segment(root_p, s[0], s[1])
			if root_p.distance_to(rc) < float(s[2]):
				pinned_inside = true
		if pinned_inside:
			stats.pinned += 1
			continue
		for i in [2, 3, 4]:
			var p := skel.get_bone_global_pose(skel.find_bone("%s_%02d" % [base, i])).origin
			for s in segs:
				var c := Geometry3D.get_closest_point_to_segment(p, s[0], s[1])
				stats.min_clear = minf(stats.min_clear, p.distance_to(c) - float(s[2]))
	var dev_max := 0.0
	for base in hem_chains:
		var ids: Array = hem_chains[base]
		var d := (hips_space(skel.get_bone_global_pose(ids[1]).origin) - hips_space(skel.get_bone_global_pose(ids[0]).origin))
		last_dir[base] = d.normalized()
		if not rest_dir.has(base):
			continue
		var r: Vector3 = rest_dir[base]
		dev_max = maxf(dev_max, rad_to_deg(d.normalized().angle_to(r)))
		stats.lag_back = minf(stats.lag_back, d.z - r.z * d.length())
		stats.lag_side = maxf(stats.lag_side, absf(d.x - r.x * d.length()))
		var off := d - r * d.length()
		stats.lag_h = maxf(stats.lag_h, Vector2(off.x, off.z).length())
	stats.max_dev = maxf(stats.max_dev, dev_max)
	stats.dev_now = dev_max
	stats.n += 1

## Reference hang = the settled standing pose (idle hips tilt + gravity), measured in hips space.
func capture_rest() -> void:
	rest_dir.clear()
	last_dir.clear()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 700:
		await process_frame
	rest_dir = last_dir.duplicate()

## Accelerate forward, run, a sharp 90 deg turn, then stop. `animated` drives the run clip
## through CharacterAnimator; otherwise the body glides with the idle clip so only whole-body
## motion acts on the hem. Returns per-phase stats.
func run_course(animated: bool) -> Dictionary:
	var out := {}
	var plan := [["accelerate", 0.35, 2.45, Vector3.BACK, 0.0], ["run", 1.0, 2.45, Vector3.BACK, 0.0],
		["sharp_turn", 0.5, 2.45, Vector3.RIGHT, PI * 0.5], ["stop", 1.6, 0.0, Vector3.RIGHT, PI * 0.5]]
	for step in plan:
		reset_stats()
		holder.rotation.y = step[4]
		var t0 := Time.get_ticks_msec()
		var last := t0
		while Time.get_ticks_msec() - t0 < int(float(step[1]) * 1000.0):
			await process_frame
			var now := Time.get_ticks_msec()
			var dt := (now - last) / 1000.0
			last = now
			holder.position += (step[3] as Vector3) * float(step[2]) * dt
			if animated:
				animator.drive_locomotion(step[2], maxf(dt, 0.001))
		out[step[0]] = stats.duplicate()
	return out

func worst_clearance(course: Dictionary) -> float:
	var c := INF
	for k in course:
		c = minf(c, course[k].min_clear)
	return c

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)

	await spawn({"foot_ik": false}, "", false)
	check(animator.rig().springs == null, "Hero without hem_* / braid_* bones: no SpringBoneSimulator3D, no error")

	# Auto-detected chains (bone-name prefixes) + default leg capsules.
	await spawn({"foot_ik": false})
	var rig = animator.rig()
	var sim: SpringBoneSimulator3D = rig.springs
	check(sim != null and sim.get_setting_count() == 4, "hem_* prefix detection builds 4 spring chains (%d)" % (sim.get_setting_count() if sim else 0))
	var centered := sim != null
	for i in (sim.get_setting_count() if sim else 0):
		centered = centered and sim.get_center_from(i) == SpringBoneSimulator3D.CENTER_FROM_BONE and sim.get_center_bone_name(i) == "mixamorig_Hips"
	check(centered, "Every chain simulates in CENTER_FROM_BONE = Hips space")
	check(rig.spring_colliders.size() == 4 and rig.spring_guard != null and rig.spring_guard.chains.size() == 4,
		"SpringBoneCollisionCapsule3D on both thighs and shins (%d), enforced for all 4 chains" % rig.spring_colliders.size())

	# 1. Whole-body motion only (idle clip, body glides): inertia without flinging.
	var player: AnimationPlayer = holder.get_meta("animation_player")
	player.play(&"idle")
	await capture_rest()
	reset_stats()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 600:
		await process_frame
	var sag: float = stats.max_dev  # standing sway around the reference hang
	var glide: Dictionary = await run_course(false)
	print("      glide: accelerate lag %.3f m dev %.1f | run dev %.1f | turn swing %.3f m dev %.1f | stop dev %.1f -> %.1f deg" % [glide.accelerate.lag_back, glide.accelerate.max_dev, glide.run.max_dev, glide.sharp_turn.lag_h, glide.sharp_turn.max_dev, glide.stop.max_dev, glide.stop.dev_now])
	check(glide.accelerate.lag_back < -0.02, "Hem trails when the body accelerates (%.0f mm)" % (glide.accelerate.lag_back * 1000.0))
	check(glide.sharp_turn.lag_h > 0.02, "Hem swings out in the sharp 90 deg turn (%.0f mm horizontal)" % (glide.sharp_turn.lag_h * 1000.0))
	var glide_dev: float = 0.0
	for k in glide:
		glide_dev = maxf(glide_dev, glide[k].max_dev)
	check(glide_dev - sag < 30.0, "Whole-body motion does not fling the hem (max %.0f deg beyond the %.0f deg standing sag)" % [glide_dev - sag, sag])
	check(glide.stop.dev_now < sag + 4.0, "Hem settles after stopping (%.1f deg, standing %.1f deg)" % [glide.stop.dev_now, sag])

	# 2. Running clip + turn: the legs hit the hem; capsules keep it out.
	await spawn({"foot_ik": false})
	await capture_rest()
	var course: Dictionary = await run_course(true)
	var clear := worst_clearance(course)
	print("      run: accelerate dev %.1f | run dev %.1f | turn dev %.1f | stop dev %.1f | min clearance %.1f mm" % [course.accelerate.max_dev, course.run.max_dev, course.sharp_turn.max_dev, course.stop.max_dev, clear * 1000.0])
	check(clear > -0.005, "No hem joint inside a leg capsule while running / turning (min clearance %.1f mm)" % (clear * 1000.0))

	# Control: same course with collisions off shows the capsule test is meaningful.
	var no_col: Dictionary = (Fx.load_json("res://tests/fixtures/rig/fixture_hero.extra_bones.json") as Dictionary).duplicate(true)
	for c in no_col.chains:
		c["collide"] = false
	await spawn({"foot_ik": false, "extra_bones_data": no_col})
	await capture_rest()
	var ctl_clear := worst_clearance(await run_course(true))
	check(ctl_clear < -0.01, "Control without collisions: hem joints enter the legs (%.1f mm)" % (ctl_clear * 1000.0))

	# extra_bones.json sidecar: chain parameters come from data.
	await spawn({"foot_ik": false}, FIXTURE_SOURCE)
	sim = animator.rig().springs
	check(sim != null and sim.get_setting_count() == 4 and is_equal_approx(sim.get_stiffness(0), 1.3) and is_equal_approx(sim.get_end_bone_length(0), 0.08),
		"fixture_hero.extra_bones.json drives chains (stiffness %.2f, end length %.2f)" % [sim.get_stiffness(0) if sim else -1.0, sim.get_end_bone_length(0) if sim else -1.0])
	animator.set_feature_enabled(&"spring_bones", false)
	check(not sim.active and not animator.is_feature_enabled(&"spring_bones"), "spring_bones switch off deactivates the simulator")
	await spawn({"foot_ik": false, "spring_bones": false})
	check(animator.rig().springs == null, "spring_bones=false at attach builds nothing")

	print("SPRING_BONE_SUMMARY passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
