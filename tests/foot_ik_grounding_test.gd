extends SceneTree
## Foot IK grounding (TwoBoneIK3D + FootGrounding3D): ankle / toe ground error in mm on a 0.22 m
## step (down and up) and an 18 deg slope, in a held idle pose and in walk / run; IK-added foot
## slide while planted; lifted run feet fade out; per-character switch.
## <godot> --headless --path . -s res://tests/foot_ik_grounding_test.gd

const Cast := preload("res://gameplay/crossing/ProductionCast.gd")

const STEP := 0.22
const SLOPE_DEG := 18.0
const MAX_ERR_MM := 15.0

var failed := 0
var passed := 0
var world: Node3D
var holder: Node3D
var skel: Skeleton3D
var player: AnimationPlayer
var animator: CharacterAnimator
var feet := {}      # side -> {foot, toe, knee, hip}
var frame := {}     # latest final-pose sample (world space), written inside skeleton_updated

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("PASS  ", what)
	else:
		failed += 1
		print("FAIL  ", what)

func _initialize() -> void:
	_run.call_deferred()

func wait_seconds(t: float) -> void:
	var until := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame

func box(pos: Vector3, size: Vector3, rot := Basis()) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.add_child(shape)
	body.transform = Transform3D(rot, pos)
	world.add_child(body)

func clear_ground() -> void:
	for c in world.get_children():
		if c is StaticBody3D:
			c.free()

## Ground under (x, z) for the current layout: returns [height, normal].
var ground_fn: Callable

func flat_ground() -> void:
	clear_ground()
	box(Vector3(0, -0.5, 0), Vector3(20, 1, 20))
	ground_fn = func(_x: float, _z: float) -> Array: return [0.0, Vector3.UP]

## Upper floor at y=0 for x < edge, lower floor at y=-STEP beyond.
func step_down(edge: float) -> void:
	clear_ground()
	box(Vector3(edge - 5.0, -0.5, 0), Vector3(10, 1, 20))
	box(Vector3(edge + 5.0, -0.5 - STEP, 0), Vector3(10, 1, 20))
	ground_fn = func(x: float, _z: float) -> Array: return [0.0 if x < edge else -STEP, Vector3.UP]

## Lower floor y=0 for x < edge, step top at y=+STEP beyond.
func step_up(edge: float) -> void:
	clear_ground()
	box(Vector3(edge - 5.0, -0.5, 0), Vector3(10, 1, 20))
	box(Vector3(edge + 5.0, -0.5 + STEP, 0), Vector3(10, 1, 20))
	ground_fn = func(x: float, _z: float) -> Array: return [0.0 if x < edge else STEP, Vector3.UP]

## Plane through the origin rising along +X at SLOPE_DEG.
func slope() -> void:
	clear_ground()
	var a := deg_to_rad(SLOPE_DEG)
	var rot := Basis(Vector3.BACK, a)
	var n := rot * Vector3.UP
	box(rot * Vector3(0, -0.5, 0), Vector3(20, 1, 20), rot)
	ground_fn = func(x: float, _z: float) -> Array: return [x * tan(a), n]

## Distance of `p` above the ground plane under it, along the plane normal.
func clearance(p: Vector3) -> float:
	var g: Array = ground_fn.call(p.x, p.z)
	var n: Vector3 = g[1]
	return (p - Vector3(p.x, g[0], p.z)).dot(n)

func bone(short: String) -> int:
	return skel.find_bone("mixamorig_" + short)

func _on_skeleton_updated() -> void:
	var s := skel.global_transform
	for side in feet:
		var f: Dictionary = feet[side]
		frame[side] = {
			"ankle": s * skel.get_bone_global_pose(f.foot).origin,
			"toe": s * skel.get_bone_global_pose(f.toe).origin,
			"knee": s * skel.get_bone_global_pose(f.knee).origin,
			"hip": s * skel.get_bone_global_pose(f.hip).origin,
		}
	frame["hips"] = s * skel.get_bone_global_pose(bone("Hips")).origin

func spawn(features := {}) -> void:
	if holder != null:
		holder.queue_free()
		await process_frame
	holder = Node3D.new()
	world.add_child(holder)
	Cast.attach_hero(holder, "detective", features)
	skel = holder.get_meta("skeleton")
	player = holder.get_meta("animation_player")
	animator = holder.get_meta("character_animator")
	feet.clear()
	for side in ["Left", "Right"]:
		feet[side] = {"foot": bone(side + "Foot"), "toe": bone(side + "ToeBase"), "knee": bone(side + "Leg"), "hip": bone(side + "UpLeg")}
	skel.skeleton_updated.connect(_on_skeleton_updated)

func hold_idle() -> void:
	player.play(&"idle")
	player.seek(0.5, true)
	player.pause()

func _run() -> void:
	world = Node3D.new()
	root.add_child(world)

	# --- reference: held idle on flat ground ---------------------------------------------
	flat_ground()
	await spawn()
	check(animator.is_feature_enabled(&"foot_ik") and animator.rig().foot_ik is TwoBoneIK3D and animator.rig().foot_ik.get_setting_count() == 2,
		"Foot IK is a native TwoBoneIK3D with one setting per leg (UpLeg->Leg->Foot)")
	hold_idle()
	await wait_seconds(0.6)
	var ref := {}
	for side in feet:
		ref[side] = {"ankle": clearance(frame[side].ankle), "toe": clearance(frame[side].toe)}
	var flat_err := 0.0
	for side in feet:
		var plan_f: Dictionary = animator.rig().foot_plan.feet[0 if side == "Left" else 1]
		flat_err = maxf(flat_err, absf(clearance(frame[side].ankle) - plan_f.anim_h) * 1000.0)
	check(flat_err < 2.0 and absf(animator.rig().foot_plan.pelvis_offset) < 0.002,
		"Flat ground: IK is a no-op (ankle error %.2f mm, pelvis %.1f mm)" % [flat_err, animator.rig().foot_plan.pelvis_offset * 1000.0])

	# --- static scenarios ---------------------------------------------------------------
	var cases := [
		["0.22 m step down (left foot over the lower floor)", func(): step_down(0.03), 0.0],
		["0.22 m step up (left foot on the step)", func(): step_up(0.03), 0.0],
		["18 deg slope across the body (left foot uphill)", func(): slope(), 0.0],
		["18 deg slope facing uphill", func(): slope(), -PI * 0.5],
	]
	for c in cases:
		(c[1] as Callable).call()
		await spawn()
		holder.rotation.y = c[2]
		var g0: Array = ground_fn.call(0.0, 0.0)
		holder.position = Vector3(0, g0[0], 0)
		hold_idle()
		await wait_seconds(1.6)
		var worst := 0.0
		var detail := []
		for side in feet:
			var ea := absf(clearance(frame[side].ankle) - ref[side].ankle) * 1000.0
			var et := absf(clearance(frame[side].toe) - ref[side].toe) * 1000.0
			worst = maxf(worst, maxf(ea, et))
			detail.append("%s ankle %.1f toe %.1f" % [side[0], ea, et])
		check(worst <= MAX_ERR_MM, "%s: ground error %.1f mm <= %d mm (%s; pelvis %.0f mm)" % [c[0], worst, MAX_ERR_MM, ", ".join(detail), animator.rig().foot_plan.pelvis_offset * 1000.0])
		# Knees keep pointing forward (no pole flip).
		var fwd := holder.global_transform.basis.z
		var knees_ok := true
		var knee_info := []
		for side in feet:
			var f: Dictionary = frame[side]
			var mid: Vector3 = (f.hip + f.ankle) * 0.5
			var bend: Vector3 = f.knee - mid
			var side_axis := holder.global_transform.basis.x
			# Knee bends inside the forward half-plane (no pole flip / bow-legged twist).
			if bend.length() > 0.01 and bend.normalized().dot(fwd) < 0.3:
				knees_ok = false
			knee_info.append("%s fwd %.3f side %.3f" % [side[0], bend.dot(fwd), bend.dot(side_axis)])
		check(knees_ok, "%s: knees stay forward (%s)" % [c[0], ", ".join(knee_info)])
		# Stationary hold: planted feet do not creep.
		var before := {}
		for side in feet:
			before[side] = frame[side].ankle
		await wait_seconds(0.5)
		var creep := 0.0
		for side in feet:
			creep = maxf(creep, ((frame[side].ankle as Vector3) - (before[side] as Vector3)).length() * 1000.0)
		check(creep < 2.0, "%s: held feet do not creep (%.2f mm / 0.5 s)" % [c[0], creep])

	# --- walk / run on the slope ----------------------------------------------------------
	for gait in [["walk", 1.05], ["run", 2.45]]:
		slope()
		await spawn()
		holder.position = Vector3.ZERO
		var stance_err := 0.0
		var stance_n := 0
		var slide := 0.0
		var faded := 0
		var lifted := 0
		var until := Time.get_ticks_msec() + 2600
		var started := Time.get_ticks_msec() + 900
		while Time.get_ticks_msec() < until:
			animator.drive_locomotion(gait[1], 1.0 / 60.0)
			await process_frame
			if Time.get_ticks_msec() < started or not frame.has("Left"):
				continue
			var plan: Array = animator.rig().foot_plan.feet
			for i in 2:
				var side: String = ["Left", "Right"][i]
				var p: Dictionary = plan[i]
				var ankle: Vector3 = frame[side].ankle
				var lift: float = p.lift
				if lift > 0.08:
					lifted += 1
					if p.w < 0.35:
						faded += 1
				if p.w > 0.9:
					stance_n += 1
					stance_err = maxf(stance_err, absf(clearance(ankle) - p.anim_h) * 1000.0)
					# IK-added slide: horizontal offset from the animated foot.
					var d: Vector3 = ankle - (p.anim_pos as Vector3)
					d.y = 0.0
					slide = maxf(slide, d.length() * 1000.0)
		check(stance_n > (20 if gait[0] == "walk" else 3) and stance_err <= MAX_ERR_MM, "%s on 18 deg slope: planted ankle error %.1f mm <= %d mm (%d samples)" % [gait[0], stance_err, MAX_ERR_MM, stance_n])
		check(slide <= 5.0, "%s on 18 deg slope: no IK-added foot slide while planted (%.2f mm)" % [gait[0], slide])
		if gait[0] == "run":
			check(lifted > 5 and float(faded) / float(lifted) > 0.6, "run: lifted feet fade out of the ground lock (%d / %d lifted samples faded)" % [faded, lifted])

	# --- per-character switch -------------------------------------------------------------
	step_down(0.03)
	await spawn({"foot_ik": false})
	hold_idle()
	await wait_seconds(0.4)
	check(not animator.is_feature_enabled(&"foot_ik") and animator.rig().foot_ik == null and absf(frame.hips.y - holder.global_position.y - 0.0) > 0.5,
		"foot_ik=false at attach builds no IK (hips untouched)")
	var hips_free: float = frame.hips.y
	animator.set_feature_enabled(&"foot_ik", true)
	await wait_seconds(1.2)
	var dropped: float = (hips_free - frame.hips.y)
	check(animator.rig().foot_ik != null and dropped > 0.15, "Enabling foot_ik at runtime grounds the feet (hips lowered %.0f mm)" % (dropped * 1000.0))
	animator.set_feature_enabled(&"foot_ik", false)
	await wait_seconds(0.3)
	check(absf(frame.hips.y - hips_free) < 0.002, "Disabling foot_ik restores the animated pose")

	print("FOOT_IK_SUMMARY passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
