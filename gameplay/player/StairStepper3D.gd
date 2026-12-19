class_name StairStepper3D
extends RefCounted
## Hybrid 3D stair-stepping helper for CharacterBody3D:
## - Andicraft/stairs-character: 4-step PhysicsServer3D.body_test_motion with ceiling-safe
##   step_up_distance clamping, was_grounded tracking, and apply_floor_snap().
## - mrezai/GodotStairs: oblique wall-slide (.slide(wall_normal)) retry branch when climbing
##   stairs against a wall or balustrade so the capsule never snags.
## - OpenKCC: thin vertical raycast edge-normal refinement on step-down plus max_snap_down_speed
##   clamping to prevent stair-nosing false slopes and cliff-drop teleporting.

const Tuning := preload("GameFeel.tres")
const MIN_STEP_GAIN := 0.005
const STEP_DOWN_OVERPROBE := 0.05
const MAX_VISUAL_OFFSET := 0.55

var max_step_height: float = Tuning.movement.stair_max_height
var min_step_depth: float = Tuning.movement.stair_min_depth
var max_snap_down: float = Tuning.movement.stair_max_snap_down
var max_snap_down_speed: float = Tuning.movement.stair_max_snap_speed
var visual_y_offset: float = 0.0

var _was_grounded: bool = false
var _test_params: PhysicsTestMotionParameters3D = PhysicsTestMotionParameters3D.new()
var _test_result: PhysicsTestMotionResult3D = PhysicsTestMotionResult3D.new()
var _ray_params: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _ray_exclude: Array[RID] = [RID()]


func configure(
	p_max_step_height: float = Tuning.movement.stair_max_height,
	p_min_step_depth: float = Tuning.movement.stair_min_depth,
	p_max_snap_down: float = Tuning.movement.stair_max_snap_down,
	p_max_snap_down_speed: float = Tuning.movement.stair_max_snap_speed
) -> void:
	max_step_height = maxf(0.01, p_max_step_height)
	min_step_depth = maxf(0.01, p_min_step_depth)
	max_snap_down = maxf(0.01, p_max_snap_down)
	max_snap_down_speed = maxf(0.1, p_max_snap_down_speed)


func reset(grounded: bool = false) -> void:
	visual_y_offset = 0.0
	_was_grounded = grounded


func decay_visual_offset(dt: float, smooth_rate: float = Tuning.movement.stair_decay) -> float:
	if dt <= 0.0 or is_zero_approx(visual_y_offset):
		return visual_y_offset
	visual_y_offset *= exp(-maxf(smooth_rate, 0.0) * dt)
	if absf(visual_y_offset) < 0.0005:
		visual_y_offset = 0.0
	return visual_y_offset


func move_with_stairs(body: CharacterBody3D, delta: float, desired_planar_vel: Vector3) -> Dictionary:
	var result := {
		"stepped_up": false,
		"stepped_down": false,
		"step_delta_y": 0.0,
		"was_grounded": _was_grounded,
	}
	if not is_instance_valid(body) or not body.is_inside_tree() or delta <= 0.0:
		return result

	var up_dir := body.up_direction.normalized() if body.up_direction.length_squared() > 0.001 else Vector3.UP
	var min_floor_y := cos(body.floor_max_angle)
	var pre_pos := body.global_position
	var pre_rising := body.velocity.y > 0.05
	var pre_grounded := (not pre_rising) and (body.is_on_floor() or _was_grounded)
	var planar_vel := Vector3(desired_planar_vel.x, 0.0, desired_planar_vel.z)
	var planar_speed := planar_vel.length()

	body.move_and_slide()

	var slide_pos := body.global_position
	var stepped_up := false
	var stepped_down := false
	var step_delta_y := 0.0
	var rising_now := pre_rising or body.velocity.y > 0.05

	# ── 1. Step-up attempt (Andicraft 4-step + GodotStairs wall-slide retry) ──
	if not rising_now and pre_grounded and planar_speed > 0.01 and body.velocity.y <= 0.15:
		if _hit_step_candidate(body, pre_pos, slide_pos, planar_vel, delta, min_floor_y):
			var up_attempt := _try_step_up(body, pre_pos, planar_vel, delta, up_dir, min_floor_y)
			if bool(up_attempt["success"]):
				var new_pos: Vector3 = up_attempt["position"]
				var slide_horiz := Vector2(slide_pos.x - pre_pos.x, slide_pos.z - pre_pos.z).length()
				var step_horiz := Vector2(new_pos.x - pre_pos.x, new_pos.z - pre_pos.z).length()
				if step_horiz >= slide_horiz - 0.002:
					body.global_position = new_pos
					var out_vel: Vector3 = up_attempt["velocity"]
					body.velocity = Vector3(out_vel.x, 0.0, out_vel.z)
					body.apply_floor_snap()
					stepped_up = true
					step_delta_y = body.global_position.y - pre_pos.y

	# ── 2. Step-down snap (OpenKCC thin vertical raycast normal + speed clamp) ──
	if not rising_now and not stepped_up and pre_grounded and not body.is_on_floor() and body.velocity.y <= 0.05:
		var down_attempt := _try_step_down(body, delta, up_dir, min_floor_y)
		if bool(down_attempt["success"]):
			var drop: float = down_attempt["drop"]
			body.global_position -= up_dir * drop
			body.velocity.y = 0.0
			body.apply_floor_snap()
			stepped_down = true
			step_delta_y = -drop

	var now_grounded := body.is_on_floor() or stepped_up or stepped_down
	if (stepped_up or stepped_down) and absf(step_delta_y) > 0.0005:
		visual_y_offset = clampf(visual_y_offset - step_delta_y, -MAX_VISUAL_OFFSET, MAX_VISUAL_OFFSET)

	result["stepped_up"] = stepped_up
	result["stepped_down"] = stepped_down
	result["step_delta_y"] = step_delta_y
	result["was_grounded"] = pre_grounded
	_was_grounded = now_grounded
	return result


func _hit_step_candidate(
	body: CharacterBody3D,
	pre_pos: Vector3,
	slide_pos: Vector3,
	planar_vel: Vector3,
	delta: float,
	min_floor_y: float
) -> bool:
	var has_wall_hit := false
	for i in body.get_slide_collision_count():
		var col := body.get_slide_collision(i)
		if col == null:
			continue
		var collider := col.get_collider()
		if collider is RigidBody3D or (collider is Node and (collider as Node).is_in_group(&"pushable")):
			continue
		if col.get_normal().y < min_floor_y:
			has_wall_hit = true
			break
	if not has_wall_hit:
		return false
	var desired_dist := planar_vel.length() * delta
	var moved_dist := Vector2(slide_pos.x - pre_pos.x, slide_pos.z - pre_pos.z).length()
	return moved_dist < desired_dist * 0.96


func _try_step_up(
	body: CharacterBody3D,
	pre_pos: Vector3,
	planar_vel: Vector3,
	delta: float,
	up_dir: Vector3,
	min_floor_y: float
) -> Dictionary:
	var fail := {"success": false, "position": pre_pos, "velocity": planar_vel}
	var body_rid := body.get_rid()
	var base_xform := body.global_transform
	base_xform.origin = pre_pos

	# Step 1: Test upward by max_step_height with ceiling-safety truncation.
	var step_up_distance := max_step_height
	if _run_body_test(body_rid, base_xform, up_dir * max_step_height, body.safe_margin):
		step_up_distance = maxf(0.0, _test_result.get_travel().dot(up_dir))
	if step_up_distance <= MIN_STEP_GAIN:
		return fail

	var elevated_xform := base_xform
	elevated_xform.origin = pre_pos + up_dir * step_up_distance

	# Step 2: Test forward at elevated height, enforcing min_step_depth probe.
	var planar_dir := planar_vel.normalized()
	var frame_motion := planar_vel * delta
	var probe_dist := maxf(frame_motion.length(), min_step_depth)
	var probe_motion := planar_dir * probe_dist
	var fwd_travel := probe_motion
	var used_vel := planar_vel

	if _run_body_test(body_rid, elevated_xform, probe_motion, body.safe_margin):
		fwd_travel = _test_result.get_travel()
		var remainder := _test_result.get_remainder()
		var hit_normal := _first_wall_normal(_test_result, min_floor_y)
		# mrezai/GodotStairs wall-slide retry branch for oblique wall-hugging stairs.
		if hit_normal.length_squared() > 0.001 and remainder.length() > 0.001:
			var flat_wall := Vector3(hit_normal.x, 0.0, hit_normal.z)
			if flat_wall.length_squared() > 0.001:
				flat_wall = flat_wall.normalized()
				var slid_rem := remainder.slide(flat_wall)
				slid_rem.y = 0.0
				if slid_rem.length() > 0.001:
					var retry_xform := elevated_xform
					retry_xform.origin += fwd_travel
					if _run_body_test(body_rid, retry_xform, slid_rem, body.safe_margin):
						fwd_travel += _test_result.get_travel()
					else:
						fwd_travel += slid_rem
					used_vel = planar_vel.slide(flat_wall)
					used_vel.y = 0.0

	var horiz_advance := Vector2(fwd_travel.x, fwd_travel.z).length()
	if horiz_advance < minf(min_step_depth * 0.5, frame_motion.length() * 0.5):
		return fail

	# Clamp final forward displacement to actual frame travel when we over-probed for min_step_depth,
	# but keep a minimum forward placement so the capsule bottom clears the sharp 90-deg stair nosing.
	var applied_horiz := fwd_travel
	var slow_min := minf(frame_motion.length() * 1.15, min_step_depth * 0.65)
	var step_clear := slow_min if planar_vel.length() < 2.2 else min_step_depth * 0.65
	var min_apply := minf(horiz_advance, maxf(frame_motion.length(), step_clear))
	if horiz_advance > min_apply and min_apply > 0.0005:
		applied_horiz = fwd_travel * (min_apply / horiz_advance)

	# Step 3: Sweep down onto the stair tread using the full over-probed forward offset so sharp
	# first-step nosings do not reject slow walking starts.
	var down_xform := elevated_xform
	down_xform.origin += fwd_travel
	var down_motion := -up_dir * (step_up_distance + STEP_DOWN_OVERPROBE)
	if not _run_body_test(body_rid, down_xform, down_motion, body.safe_margin):
		return fail

	# Step 4: Validate walkable tread normal and height gain.
	var tread_normal := _best_floor_normal(_test_result)
	var tread_point := _best_floor_point(_test_result)
	if tread_normal.dot(up_dir) < min_floor_y:
		var ray_n := _refine_surface_normal(body, tread_point + planar_dir * 0.04, up_dir)
		if ray_n.dot(up_dir) < min_floor_y:
			ray_n = _refine_surface_normal(body, tread_point + planar_dir * 0.08, up_dir)
			if ray_n.dot(up_dir) < min_floor_y:
				return fail

	var landed_y := (down_xform.origin + _test_result.get_travel()).dot(up_dir)
	var landed_pos := pre_pos + applied_horiz
	landed_pos += up_dir * (landed_y - pre_pos.dot(up_dir))
	var gain_y := (landed_pos - pre_pos).dot(up_dir)
	if gain_y <= MIN_STEP_GAIN or gain_y > max_step_height + 0.015:
		return fail

	return {
		"success": true,
		"position": landed_pos,
		"velocity": used_vel,
	}


func _try_step_down(
	body: CharacterBody3D,
	delta: float,
	up_dir: Vector3,
	min_floor_y: float
) -> Dictionary:
	var fail := {"success": false, "drop": 0.0}
	var xform := body.global_transform
	var down_motion := -up_dir * max_snap_down
	if not _run_body_test(body.get_rid(), xform, down_motion, body.safe_margin):
		return fail

	var drop_dist := -_test_result.get_travel().dot(up_dir)
	if drop_dist <= 0.001 or drop_dist > max_snap_down + 0.01:
		return fail

	# OpenKCC thin vertical raycast normal refinement for sharp stair nosings.
	var floor_normal := _best_floor_normal(_test_result)
	var hit_point := _best_floor_point(_test_result)
	if floor_normal.dot(up_dir) < min_floor_y:
		var refined_normal := _refine_surface_normal(body, hit_point, up_dir)
		if refined_normal.dot(up_dir) < min_floor_y:
			return fail

	var max_frame_drop := max_snap_down_speed * delta
	var clamped_drop := minf(drop_dist, max_frame_drop)
	if clamped_drop <= 0.0005:
		return fail

	return {
		"success": true,
		"drop": clamped_drop,
	}


func _run_body_test(body_rid: RID, from: Transform3D, motion: Vector3, safe_margin: float) -> bool:
	_test_params.from = from
	_test_params.motion = motion
	_test_params.margin = maxf(safe_margin, 0.001)
	_test_params.max_collisions = 4
	_test_params.recovery_as_collision = false
	return PhysicsServer3D.body_test_motion(body_rid, _test_params, _test_result)


func _refine_surface_normal(body: CharacterBody3D, contact_point: Vector3, up_dir: Vector3) -> Vector3:
	var world := body.get_world_3d()
	if world == null:
		return Vector3.ZERO
	var space := world.direct_space_state
	if space == null:
		return Vector3.ZERO
	_ray_params.from = contact_point + up_dir * 0.08
	_ray_params.to = contact_point - up_dir * 0.14
	_ray_params.collision_mask = body.collision_mask
	_ray_exclude[0] = body.get_rid()
	_ray_params.exclude = _ray_exclude
	_ray_params.hit_back_faces = false
	if not space.intersect_ray_into(_ray_params, _ray_result):
		return Vector3.ZERO
	return _ray_result.normal.normalized() if _ray_result.normal.length_squared() > 1e-8 else Vector3.ZERO


func _best_floor_normal(res: PhysicsTestMotionResult3D) -> Vector3:
	var best := Vector3.ZERO
	var best_y := -2.0
	for i in res.get_collision_count():
		var n := res.get_collision_normal(i)
		if n.y > best_y:
			best_y = n.y
			best = n
	return best


func _best_floor_point(res: PhysicsTestMotionResult3D) -> Vector3:
	var best_p := Vector3.ZERO
	var best_y := -2.0
	for i in res.get_collision_count():
		var n := res.get_collision_normal(i)
		if n.y > best_y:
			best_y = n.y
			best_p = res.get_collision_point(i)
	return best_p


func _first_wall_normal(res: PhysicsTestMotionResult3D, min_floor_y: float) -> Vector3:
	for i in res.get_collision_count():
		var n := res.get_collision_normal(i)
		if n.y < min_floor_y:
			return n
	return Vector3.ZERO
