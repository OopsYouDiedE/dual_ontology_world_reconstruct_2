class_name ProceduralLimbLocomotion
extends RefCounted
## Verlet/spring spine and procedural alternating-gait foot-target solver.
## Follows Rain World's one-way cosmetic separation and grounded-limb weight
## illusion while guaranteeing finite Transform3D outputs (zero NaNs).

var segment_count: int = 5
var segment_length: float = 0.45
var damping: float = 0.88
var gravity: float = 9.8
var constraint_iterations: int = 4

var step_distance: float = 0.65
var step_height: float = 0.22
var step_speed: float = 6.0

var positions: PackedVector3Array = PackedVector3Array()
var prev_positions: PackedVector3Array = PackedVector3Array()
var limbs: Array[Dictionary] = []

var _last_forward: Vector3 = Vector3.FORWARD


func setup_spine(
	count: int,
	seg_len: float,
	head_pos: Vector3 = Vector3.ZERO,
	forward: Vector3 = Vector3.FORWARD
) -> void:
	segment_count = maxi(count, 2)
	segment_length = maxf(seg_len, 0.05) if is_finite(seg_len) else 0.45
	var origin := head_pos if head_pos.is_finite() else Vector3.ZERO
	var fwd := _safe_dir(forward, Vector3.FORWARD)
	_last_forward = fwd

	positions.resize(segment_count)
	prev_positions.resize(segment_count)
	for i in segment_count:
		var p := origin - fwd * (float(i) * segment_length)
		positions[i] = p
		prev_positions[i] = p


func setup_quadruped(half_width: float = 0.42, stride_forward: float = 0.25) -> void:
	var w := maxf(half_width, 0.1) if is_finite(half_width) else 0.42
	var f := stride_forward if is_finite(stride_forward) else 0.25
	var rear_idx := maxi(segment_count - 2, 1)
	setup_limbs([
		{"id": &"FL", "segment_idx": 1, "side_offset": -w, "forward_offset": f, "pair_group": 0},
		{"id": &"FR", "segment_idx": 1, "side_offset": w, "forward_offset": f, "pair_group": 1},
		{"id": &"RL", "segment_idx": rear_idx, "side_offset": -w, "forward_offset": -f * 0.5, "pair_group": 1},
		{"id": &"RR", "segment_idx": rear_idx, "side_offset": w, "forward_offset": -f * 0.5, "pair_group": 0},
	])


func setup_limbs(limb_specs: Array[Dictionary]) -> void:
	if positions.size() < 2:
		setup_spine(segment_count, segment_length)
	limbs.clear()
	for spec in limb_specs:
		var idx := clampi(int(spec.get("segment_idx", 1)), 0, positions.size() - 1)
		var base := positions[idx]
		var right := _safe_right(_last_forward)
		var side := float(spec.get("side_offset", 0.0))
		var fwd_off := float(spec.get("forward_offset", 0.0))
		var init_pos := base + right * side + _last_forward * fwd_off
		limbs.append({
			"id": StringName(str(spec.get("id", "limb_%d" % limbs.size()))),
			"segment_idx": idx,
			"side_offset": side,
			"forward_offset": fwd_off,
			"pair_group": int(spec.get("pair_group", limbs.size() % 2)),
			"current_pos": init_pos,
			"start_pos": init_pos,
			"target_pos": init_pos,
			"step_t": 1.0,
			"is_stepping": false,
			"grounded": true,
		})


func step(
	delta: float,
	head_target: Vector3,
	head_forward: Vector3 = Vector3.FORWARD,
	floor_sampler: Callable = Callable()
) -> Dictionary:
	if positions.size() < 2:
		setup_spine(segment_count, segment_length, head_target, head_forward)

	var dt := clampf(delta, 0.0, 0.05) if is_finite(delta) else 0.0
	var safe_head := head_target if head_target.is_finite() else positions[0]
	var safe_fwd := _safe_dir(head_forward, _last_forward)
	_last_forward = safe_fwd

	# Count grounded limbs to fake physical weight (Rain World grounded-limb gravity scaling).
	var grounded_count := 0
	for lm in limbs:
		if bool(lm.get("grounded", true)):
			grounded_count += 1
	var limb_support := 1.0 if limbs.is_empty() else float(grounded_count) / float(limbs.size())
	var effective_gravity := gravity * (1.0 - limb_support * 0.85)

	# 1. Verlet integration for trailing spine segments (index 0 anchored to head_target).
	prev_positions[0] = positions[0]
	positions[0] = safe_head
	var dt_sq := dt * dt
	var damp := clampf(damping, 0.0, 0.999)
	for i in range(1, positions.size()):
		var cur := positions[i]
		var prev := prev_positions[i]
		if not cur.is_finite():
			cur = safe_head - safe_fwd * (float(i) * segment_length)
		if not prev.is_finite():
			prev = cur
		var vel := (cur - prev) * damp
		var next_pos := cur + vel + Vector3.DOWN * effective_gravity * dt_sq
		if floor_sampler.is_valid():
			var floor_pt: Variant = floor_sampler.call(next_pos)
			if floor_pt is Vector3 and floor_pt.is_finite():
				if next_pos.y < floor_pt.y:
					next_pos.y = floor_pt.y
		else:
			# Keep spine on or above head floor plane when no floor sampler is given.
			if next_pos.y < safe_head.y:
				next_pos.y = safe_head.y
		prev_positions[i] = cur
		positions[i] = next_pos

	# 2. Iterative distance constraint projection (safe against coincident points).
	var iters := maxi(constraint_iterations, 1)
	for _iter in iters:
		positions[0] = safe_head
		for i in range(1, positions.size()):
			var a := positions[i - 1]
			var b := positions[i]
			var diff := b - a
			var dist := diff.length()
			var dir: Vector3
			if dist > 1e-5:
				dir = diff / dist
			else:
				dir = -safe_fwd
			positions[i] = a + dir * segment_length

	# 3. Procedural alternating gait foot-target solver.
	var stepping_groups: Dictionary = {}
	for lm in limbs:
		if bool(lm.get("is_stepping", false)):
			stepping_groups[int(lm.get("pair_group", 0))] = true

	var foot_positions := PackedVector3Array()
	foot_positions.resize(limbs.size())
	grounded_count = 0

	for idx in limbs.size():
		var lm: Dictionary = limbs[idx]
		var seg_i := clampi(int(lm.get("segment_idx", 1)), 0, positions.size() - 1)
		var seg_pos := positions[seg_i]
		var seg_fwd := _segment_forward(seg_i)
		var seg_right := _safe_right(seg_fwd)

		var ideal := seg_pos + seg_right * float(lm.get("side_offset", 0.0)) + seg_fwd * float(lm.get("forward_offset", 0.0))
		if floor_sampler.is_valid():
			var sampled: Variant = floor_sampler.call(ideal)
			if sampled is Vector3 and sampled.is_finite():
				ideal = sampled

		var cur_foot: Vector3 = lm.get("current_pos", ideal)
		if not cur_foot.is_finite():
			cur_foot = ideal

		var is_stepping := bool(lm.get("is_stepping", false))
		var grp := int(lm.get("pair_group", 0))
		var other_grp := 1 - (grp % 2)

		if not is_stepping:
			var dist_to_ideal := cur_foot.distance_to(ideal)
			if dist_to_ideal > step_distance and not stepping_groups.has(other_grp):
				lm["is_stepping"] = true
				lm["grounded"] = false
				lm["start_pos"] = cur_foot
				lm["target_pos"] = ideal
				lm["step_t"] = 0.0
				stepping_groups[grp] = true
				is_stepping = true

		if is_stepping:
			var t := clampf(float(lm.get("step_t", 0.0)) + dt * maxf(step_speed, 0.5), 0.0, 1.0)
			lm["step_t"] = t
			var start_p: Vector3 = lm.get("start_pos", cur_foot)
			var end_p: Vector3 = lm.get("target_pos", ideal)
			var arc := sin(t * PI) * step_height
			cur_foot = start_p.lerp(end_p, t) + Vector3.UP * arc
			if t >= 1.0:
				lm["is_stepping"] = false
				lm["grounded"] = true
				cur_foot = end_p
		else:
			lm["grounded"] = true

		if bool(lm.get("grounded", true)):
			grounded_count += 1
		lm["current_pos"] = cur_foot
		limbs[idx] = lm
		foot_positions[idx] = cur_foot

	# 4. Build guaranteed-finite Transform3D per spine segment.
	var transforms: Array[Transform3D] = []
	transforms.resize(positions.size())
	var all_finite := true
	for i in positions.size():
		var seg_fwd := _segment_forward(i)
		var xf := _build_safe_transform(positions[i], seg_fwd)
		if not is_transform_finite(xf):
			all_finite = false
		transforms[i] = xf

	return {
		"spine_positions": positions,
		"segment_transforms": transforms,
		"foot_positions": foot_positions,
		"grounded_count": grounded_count,
		"all_finite": all_finite,
	}


static func is_transform_finite(xf: Transform3D) -> bool:
	return (
		xf.origin.is_finite()
		and xf.basis.x.is_finite()
		and xf.basis.y.is_finite()
		and xf.basis.z.is_finite()
		and xf.basis.determinant() > 0.001
	)


func _segment_forward(idx: int) -> Vector3:
	if idx == 0 and positions.size() > 1:
		return _safe_dir(positions[0] - positions[1], _last_forward)
	if idx > 0:
		return _safe_dir(positions[idx - 1] - positions[idx], _last_forward)
	return _last_forward


static func _safe_dir(v: Vector3, fallback: Vector3) -> Vector3:
	if v.is_finite() and v.length_squared() > 1e-6:
		return v.normalized()
	if fallback.is_finite() and fallback.length_squared() > 1e-6:
		return fallback.normalized()
	return Vector3.FORWARD


static func _safe_right(fwd: Vector3) -> Vector3:
	var up := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	var r := fwd.cross(up)
	if r.length_squared() <= 1e-6:
		return Vector3.RIGHT
	return r.normalized()


static func _build_safe_transform(origin: Vector3, forward: Vector3) -> Transform3D:
	var safe_origin := origin if origin.is_finite() else Vector3.ZERO
	var z_axis := -_safe_dir(forward, Vector3.FORWARD)
	var up_ref := Vector3.UP if absf(z_axis.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	var x_axis := up_ref.cross(z_axis).normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	return Transform3D(Basis(x_axis, y_axis, z_axis), safe_origin)
