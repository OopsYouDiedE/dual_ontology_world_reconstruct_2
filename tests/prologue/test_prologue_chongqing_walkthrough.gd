extends SceneTree
## Headless 3-Raycast Chongqing 10-Segment Autonomous Walkthrough & Clearance Gate (Godot 4.8).
##
## Validates res://levels/prologue_imperial_tower/PrologueImperialTower.tscn:
##  1. Loads the Prologue scene headless and steps physics frames for -colonly StaticBody3D registration.
##  2. Samples every 0.5m along the full 10-segment Chongqing centerline polyline (~383m):
##       S1 (0, 0, -2) -> S2..S9 -> S10 (204, 21.2, -36)
##     At each sample, casts 3 Layer-1 physics rays:
##       - foot_ray (downward): solid walkable ground hit, step delta <= 0.35m per 0.5m
##       - knee_step_ray (forward @ +0.55m): unobstructed step clearance
##       - headroom_ray (upward >= 2.2m & forward @ +1.85m): unobstructed overhead/headroom clearance
##  3. Verifies key Chongqing structural & sightline locks:
##       - S1 -> Airship P0 LOS raycast: (0, 1.65, -2.5) -> (-2.5, 21.5, -42.0), zero occlusion
##       - S3 over S1 clearance: upward ray from (0, 0.75, -8.0), soffit clearance >= 5.33m
##       - S6 over S5 clearance: upward rays from (+36, 12.0, -28.0) & (+54, 12.0, -28.0), underside >= 16.0m
##       - ArchwayGate pass-through: forward rays (+82, 18.8, -46) -> (+82, 18.8, -42), zero snag
##  4. Prints structured PASS/FAIL per segment + overall summary and exits 0 (pass) or 1 (fail).

const SCENE_PATH := "res://levels/prologue_imperial_tower/PrologueImperialTower.tscn"
const FALLBACK_SCRIPT_PATH := "res://levels/prologue_imperial_tower/PrologueImperialTower.gd"

const WORLD_LAYER_MASK := 1
const SAMPLE_STEP_M := 0.5
const MAX_STEP_DELTA_M := 0.35
const MIN_HEADROOM_M := 2.20
const KNEE_RAY_HEIGHT_M := 0.55
const HEAD_RAY_HEIGHT_M := 1.85
const FORWARD_RAY_LEN_M := 0.45
const FOOT_RAY_UP_M := 1.50
const FOOT_RAY_DOWN_M := 2.50
const PHYSICS_WARMUP_FRAMES := 4

# Key Chongqing structural & sightline lock constants
const AIRSHIP_EYE_POS := Vector3(0.0, 1.65, -2.5)
const AIRSHIP_P0_POS := Vector3(-2.5, 21.5, -42.0)
const S3_OVER_S1_BASE := Vector3(0.0, 0.75, -8.0)
const S3_MIN_CLEARANCE_M := 5.33
const S6_OVER_S5_PROBES: Array[Vector3] = [
	Vector3(36.0, 12.0, -28.0),
	Vector3(54.0, 12.0, -28.0),
]
const S6_MIN_UNDERSIDE_Y := 16.0
const ARCHWAY_FROM_Z := -46.0
const ARCHWAY_TO_Z := -42.0
const ARCHWAY_CENTER_X := 82.0
const ARCHWAY_TEST_Y := 18.8

# Exact 10-segment Chongqing centerline polyline (S1 -> S10, ~383m total)
const SEGMENTS: Array[Dictionary] = [
	{
		"id": "S1",
		"name": "SteppedAlley",
		"legs": [
			{"start": Vector3(0.0, 0.0, -2.0), "end": Vector3(0.0, 3.0, -26.0)},
		],
	},
	{
		"id": "S2",
		"name": "SwitchbackStairs",
		"legs": [
			{"start": Vector3(0.0, 3.0, -26.0), "end": Vector3(-14.0, 3.6, -26.0)},
			{"start": Vector3(-14.0, 3.6, -26.0), "end": Vector3(-14.0, 6.6, -8.0)},
		],
	},
	{
		"id": "S3",
		"name": "OverpassBridge",
		"legs": [
			{"start": Vector3(-14.0, 6.6, -8.0), "end": Vector3(16.0, 7.2, -8.0)},
		],
	},
	{
		"id": "S4",
		"name": "CliffBoardwalk",
		"legs": [
			{"start": Vector3(16.0, 7.2, -8.0), "end": Vector3(16.0, 12.0, -44.0)},
		],
	},
	{
		"id": "S5",
		"name": "KuixingPlaza",
		"legs": [
			{"start": Vector3(16.0, 12.0, -44.0), "end": Vector3(36.0, 12.0, -44.0)},
			{"start": Vector3(36.0, 12.0, -44.0), "end": Vector3(36.0, 12.0, -22.0)},
		],
	},
	{
		"id": "S6",
		"name": "BaixiangSkybridge",
		"legs": [
			{"start": Vector3(36.0, 12.0, -22.0), "end": Vector3(54.0, 16.8, -22.0)},
			{"start": Vector3(54.0, 16.8, -22.0), "end": Vector3(54.0, 16.8, -56.0)},
		],
	},
	{
		"id": "S7",
		"name": "CornerTeaPlaza",
		"legs": [
			{"start": Vector3(54.0, 16.8, -56.0), "end": Vector3(82.0, 17.4, -56.0)},
			{"start": Vector3(82.0, 17.4, -56.0), "end": Vector3(82.0, 18.0, -36.0)},
		],
	},
	{
		"id": "S8",
		"name": "ImperialAvenue",
		"legs": [
			{"start": Vector3(82.0, 18.0, -36.0), "end": Vector3(120.0, 18.0, -36.0)},
		],
	},
	{
		"id": "S9",
		"name": "CeremonialBridge",
		"legs": [
			{"start": Vector3(120.0, 18.0, -36.0), "end": Vector3(172.0, 20.0, -36.0)},
		],
	},
	{
		"id": "S10",
		"name": "ImperialTowerForecourt",
		"legs": [
			{"start": Vector3(172.0, 20.0, -36.0), "end": Vector3(204.0, 21.2, -36.0)},
		],
	},
]

var _failures: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	call_deferred("_run_suite")


func _pass(msg: String) -> void:
	print("[PASS] " + msg)


func _fail(msg: String) -> void:
	_failures.append(msg)
	push_error("[FAIL] " + msg)
	print("[FAIL] " + msg)


func _collider_label(hit: Dictionary) -> String:
	if hit.is_empty():
		return "none"
	var collider: Object = hit.get("collider", null)
	if collider is Node:
		return String((collider as Node).get_path())
	return str(collider)


func _cast_ray(space_state: PhysicsDirectSpaceState3D, from_pt: Vector3, to_pt: Vector3, mask: int = WORLD_LAYER_MASK) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from_pt, to_pt, mask)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.hit_from_inside = false
	return space_state.intersect_ray(query)


func _instantiate_level() -> Node3D:
	if ResourceLoader.exists(SCENE_PATH):
		var packed := load(SCENE_PATH) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			if inst != null:
				return inst
	if ResourceLoader.exists(FALLBACK_SCRIPT_PATH):
		var script_res := load(FALLBACK_SCRIPT_PATH) as GDScript
		if script_res != null:
			var inst := script_res.new() as Node3D
			if inst != null:
				return inst
	return null


func _run_suite() -> void:
	print("=== CHONGQING 10-SEGMENT 3-RAYCAST WALKTHROUGH & CLEARANCE GATE ===")

	var level := _instantiate_level()
	if level == null:
		_fail("Failed to load Prologue scene from %s (or fallback %s)" % [SCENE_PATH, FALLBACK_SCRIPT_PATH])
		_finish(null)
		return

	root.add_child(level)
	for _i in range(PHYSICS_WARMUP_FRAMES):
		await physics_frame

	var world_3d := level.get_world_3d()
	if world_3d == null or world_3d.direct_space_state == null:
		_fail("World3D direct_space_state is unavailable")
		_finish(level)
		return

	var space_state := world_3d.direct_space_state

	_run_full_route_walkability(space_state)
	_check_airship_p0_los(space_state)
	_check_s3_over_s1_clearance(space_state)
	_check_s6_over_s5_clearance(space_state)
	_check_archway_pass_through(space_state)

	_finish(level)


func _run_full_route_walkability(space_state: PhysicsDirectSpaceState3D) -> void:
	var total_samples := 0
	var total_distance := 0.0
	var prev_ground_y := NAN
	var prev_sample_pos := Vector3.ZERO

	for seg in SEGMENTS:
		var seg_id := String(seg["id"])
		var seg_name := String(seg["name"])
		var legs: Array = seg["legs"]

		var seg_samples := 0
		var seg_dist := 0.0
		var seg_holes := 0
		var seg_step_errs := 0
		var seg_knee_snags := 0
		var seg_head_errs := 0
		var seg_max_step := 0.0
		var seg_min_headroom := 999.0
		var seg_first_errors: PackedStringArray = PackedStringArray()

		for leg_idx in range(legs.size()):
			var leg: Dictionary = legs[leg_idx]
			var p_start: Vector3 = leg["start"]
			var p_end: Vector3 = leg["end"]
			var delta := p_end - p_start
			var leg_len := delta.length()
			seg_dist += leg_len
			total_distance += leg_len

			var fwd_horiz := Vector3(delta.x, 0.0, delta.z)
			if fwd_horiz.length_squared() > 1e-6:
				fwd_horiz = fwd_horiz.normalized()
			else:
				fwd_horiz = Vector3.FORWARD

			var n_steps := maxi(1, int(ceil(leg_len / SAMPLE_STEP_M)))
			# Avoid double-sampling shared junction points between legs
			var start_i := 0 if (total_samples == 0 and leg_idx == 0) else 1
			for i in range(start_i, n_steps + 1):
				var t := float(i) / float(n_steps)
				var sample := p_start.lerp(p_end, t)
				var dist_remaining := (1.0 - t) * leg_len
				seg_samples += 1
				total_samples += 1

				# Ray 1: foot_ray (downward walkable floor hit)
				var foot_from := Vector3(sample.x, sample.y + FOOT_RAY_UP_M, sample.z)
				var foot_to := Vector3(sample.x, sample.y - FOOT_RAY_DOWN_M, sample.z)
				var foot_hit := _cast_ray(space_state, foot_from, foot_to)
				if foot_hit.is_empty():
					seg_holes += 1
					if seg_first_errors.size() < 3:
						seg_first_errors.append("HOLE at (%.2f, %.2f, %.2f)" % [sample.x, sample.y, sample.z])
					prev_ground_y = NAN
					continue

				var ground_pos: Vector3 = foot_hit["position"]
				var ground_y := ground_pos.y

				# Adjacent 0.5m step continuity check
				if not is_nan(prev_ground_y):
					var step_delta := absf(ground_y - prev_ground_y)
					seg_max_step = maxf(seg_max_step, step_delta)
					if step_delta > MAX_STEP_DELTA_M:
						seg_step_errs += 1
						if seg_first_errors.size() < 3:
							seg_first_errors.append(
								"STEP %.3fm > %.2fm from (%.2f,%.2f,%.2f) to (%.2f,%.2f,%.2f)" % [
									step_delta, MAX_STEP_DELTA_M,
									prev_sample_pos.x, prev_ground_y, prev_sample_pos.z,
									sample.x, ground_y, sample.z,
								]
							)

				prev_ground_y = ground_y
				prev_sample_pos = sample

				# Ray 2: knee_step_ray (forward obstacle check at +0.55m above ground)
				var fwd_len := minf(FORWARD_RAY_LEN_M, dist_remaining)
				if fwd_len > 0.08:
					var knee_from := Vector3(sample.x, ground_y + KNEE_RAY_HEIGHT_M, sample.z)
					var knee_to := knee_from + fwd_horiz * fwd_len
					var knee_hit := _cast_ray(space_state, knee_from, knee_to)
					if not knee_hit.is_empty():
						seg_knee_snags += 1
						if seg_first_errors.size() < 3:
							seg_first_errors.append(
								"KNEE_SNAG at (%.2f, %.2f, %.2f) hit %s" % [
									sample.x, ground_y, sample.z, _collider_label(knee_hit)
								]
							)

				# Ray 3: headroom_ray (upward ceiling clearance >= 2.20m + forward check at +1.85m)
				var up_from := Vector3(sample.x, ground_y + 0.35, sample.z)
				var up_to := Vector3(sample.x, ground_y + MIN_HEADROOM_M + 0.50, sample.z)
				var up_hit := _cast_ray(space_state, up_from, up_to)
				var headroom := MIN_HEADROOM_M + 0.50
				if not up_hit.is_empty():
					headroom = (up_hit["position"] as Vector3).y - ground_y
				seg_min_headroom = minf(seg_min_headroom, headroom)
				if headroom < MIN_HEADROOM_M:
					seg_head_errs += 1
					if seg_first_errors.size() < 3:
						seg_first_errors.append(
							"LOW_HEADROOM %.2fm < %.2fm at (%.2f, %.2f, %.2f) hit %s" % [
								headroom, MIN_HEADROOM_M, sample.x, ground_y, sample.z, _collider_label(up_hit)
							]
						)
				elif fwd_len > 0.08:
					var head_from := Vector3(sample.x, ground_y + HEAD_RAY_HEIGHT_M, sample.z)
					var head_to := head_from + fwd_horiz * fwd_len
					var head_hit := _cast_ray(space_state, head_from, head_to)
					if not head_hit.is_empty():
						seg_head_errs += 1
						if seg_first_errors.size() < 3:
							seg_first_errors.append(
								"HEAD_SNAG(+1.85m) at (%.2f, %.2f, %.2f) hit %s" % [
									sample.x, ground_y, sample.z, _collider_label(head_hit)
								]
							)

		var seg_err_total := seg_holes + seg_step_errs + seg_knee_snags + seg_head_errs
		var summary := "%s (%s): %.1fm, %d samples | holes=%d, step_errs=%d (max=%.3fm), knee_snags=%d, head_errs=%d (min_hr=%.2fm)" % [
			seg_id, seg_name, seg_dist, seg_samples,
			seg_holes, seg_step_errs, seg_max_step, seg_knee_snags, seg_head_errs,
			seg_min_headroom if seg_min_headroom < 900.0 else 0.0,
		]
		if seg_err_total == 0:
			_pass(summary)
		else:
			var detail := " | samples: " + "; ".join(seg_first_errors) if not seg_first_errors.is_empty() else ""
			_fail(summary + detail)

	print("[INFO] Full-route sweep complete: %.1fm across %d segments (%d samples @ %.2fm)" % [
		total_distance, SEGMENTS.size(), total_samples, SAMPLE_STEP_M
	])


func _check_airship_p0_los(space_state: PhysicsDirectSpaceState3D) -> void:
	var hit := _cast_ray(space_state, AIRSHIP_EYE_POS, AIRSHIP_P0_POS, WORLD_LAYER_MASK)
	if hit.is_empty():
		_pass("S1 -> Airship P0 LOS clear: %s -> %s (0 occlusions)" % [str(AIRSHIP_EYE_POS), str(AIRSHIP_P0_POS)])
	else:
		var pos: Vector3 = hit["position"]
		_fail("S1 -> Airship P0 LOS OCCLUDED at (%.2f, %.2f, %.2f) by %s" % [
			pos.x, pos.y, pos.z, _collider_label(hit)
		])


func _check_s3_over_s1_clearance(space_state: PhysicsDirectSpaceState3D) -> void:
	var from_pt := S3_OVER_S1_BASE + Vector3(0.0, 0.15, 0.0)
	var to_pt := S3_OVER_S1_BASE + Vector3(0.0, 12.0, 0.0)
	var hit := _cast_ray(space_state, from_pt, to_pt, WORLD_LAYER_MASK)
	if hit.is_empty():
		_fail("S3 over S1 clearance ray missed S3 soffit above %s" % str(S3_OVER_S1_BASE))
		return
	var soffit_y := (hit["position"] as Vector3).y
	var clearance := soffit_y - S3_OVER_S1_BASE.y
	if clearance >= S3_MIN_CLEARANCE_M:
		_pass("S3 over S1 clearance: %.3fm >= %.2fm (soffit Y=%.3fm, collider=%s)" % [
			clearance, S3_MIN_CLEARANCE_M, soffit_y, _collider_label(hit)
		])
	else:
		_fail("S3 over S1 clearance TOO LOW: %.3fm < %.2fm (soffit Y=%.3fm, collider=%s)" % [
			clearance, S3_MIN_CLEARANCE_M, soffit_y, _collider_label(hit)
		])


func _check_s6_over_s5_clearance(space_state: PhysicsDirectSpaceState3D) -> void:
	for probe in S6_OVER_S5_PROBES:
		var from_pt := probe + Vector3(0.0, 0.15, 0.0)
		var to_pt := probe + Vector3(0.0, 12.0, 0.0)
		var hit := _cast_ray(space_state, from_pt, to_pt, WORLD_LAYER_MASK)
		if hit.is_empty():
			# Open sky above (+36, 12, -28) is strictly clear of [12.001, 16.0];
			# at (+54, 12, -28) S6 skybridge spans overhead so check whether underside is expected.
			if is_equal_approx(probe.x, 54.0):
				_fail("S6 over S5 clearance ray missed S6 underside above %s" % str(probe))
			else:
				_pass("S6 over S5 clearance at %s: open sky (0 obstructions below Y=%.2fm)" % [
					str(probe), S6_MIN_UNDERSIDE_Y
				])
		else:
			var underside_y := (hit["position"] as Vector3).y
			if underside_y >= S6_MIN_UNDERSIDE_Y:
				_pass("S6 over S5 clearance at %s: underside Y=%.3fm >= %.2fm (collider=%s)" % [
					str(probe), underside_y, S6_MIN_UNDERSIDE_Y, _collider_label(hit)
				])
			else:
				_fail("S6 over S5 clearance VIOLATION at %s: hit Y=%.3fm < %.2fm (collider=%s)" % [
					str(probe), underside_y, S6_MIN_UNDERSIDE_Y, _collider_label(hit)
				])


func _check_archway_pass_through(space_state: PhysicsDirectSpaceState3D) -> void:
	var offsets_x: Array[float] = [-0.8, 0.0, 0.8]
	var heights_y: Array[float] = [ARCHWAY_TEST_Y, ARCHWAY_TEST_Y + 1.05]
	var snags: PackedStringArray = PackedStringArray()

	for ox in offsets_x:
		for hy in heights_y:
			var from_pt := Vector3(ARCHWAY_CENTER_X + ox, hy, ARCHWAY_FROM_Z)
			var to_pt := Vector3(ARCHWAY_CENTER_X + ox, hy, ARCHWAY_TO_Z)
			var hit := _cast_ray(space_state, from_pt, to_pt, WORLD_LAYER_MASK)
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				snags.append("(%.1f,%.2f,%.2f)->%s" % [hp.x, hp.y, hp.z, _collider_label(hit)])

	if snags.is_empty():
		_pass("ArchwayGate pass-through clear: (+82, 18.8, -46) -> (+82, 18.8, -42) (%d rays, 0 snags)" % [
			offsets_x.size() * heights_y.size()
		])
	else:
		_fail("ArchwayGate pass-through SNAGGED (%d hits): %s" % [snags.size(), ", ".join(snags)])


func _finish(level: Node3D) -> void:
	if level != null and is_instance_valid(level):
		level.queue_free()
	if _failures.is_empty():
		print("=== CHONGQING WALKTHROUGH GATE: ALL CHECKS PASSED ===")
		quit(0)
	else:
		print("=== CHONGQING WALKTHROUGH GATE: FAILED (%d errors) ===" % _failures.size())
		quit(1)
