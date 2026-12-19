extends SceneTree
## Headless Godot 4.8 SceneTree test verifying PrologueQueerBeats.gd:
##   1. 19 spine waypoints, total length >= 385.0m, monotonic elevation (zero Y jumps).
##   2. AIRSHIP_P0_TARGET contract & S5->S6 centerline continuity.
##   3. All 10 segment beats (S1..S10) + B0_AIRSHIP_LOOKUP metadata & pacing fields.
##   4. Vertical overlap discrimination (S1 vs S3, S5 vs S6) and smooth arc-length sampling.

const QueerBeats := preload("res://levels/prologue_imperial_tower/PrologueQueerBeats.gd")

var _passed := 0
var _failed := 0
var _warnings := 0


func _init() -> void:
	print("=== [Prologue Que'er Beats & Spine Headless Test Suite] ===")
	_test_spine_and_monotonicity()
	_test_airship_and_s5_s6_continuity()
	_test_story_beats_and_metadata()
	_test_vertical_overlap_and_sampling()
	print("-----------------------------------------------------")
	print("Summary: %d passed, %d failed, %d warnings" % [_passed, _failed, _warnings])
	if _failed == 0:
		print("ALL PROLOGUE QUE'ER BEATS TESTS PASSED.")
		quit(0)
	else:
		print("PROLOGUE QUE'ER BEATS TESTS FAILED.")
		quit(1)


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		if detail.is_empty():
			print("  [PASS] %s" % label)
		else:
			print("  [PASS] %s — %s" % [label, detail])
	else:
		_failed += 1
		if detail.is_empty():
			print("  [FAIL] %s" % label)
		else:
			print("  [FAIL] %s — %s" % [label, detail])


func _test_spine_and_monotonicity() -> void:
	print("\n[1] Spine Waypoints & Monotonic Elevation")
	var waypoints: PackedVector3Array = QueerBeats.get_spine_waypoints()
	_check(waypoints.size() == 19, "Exactly 19 spine waypoints", "count=%d" % waypoints.size())

	var total_len: float = QueerBeats.get_total_route_length()
	_check(total_len >= 385.0, "Total route length >= 385.0m", "len=%.2fm" % total_len)

	var audit: Dictionary = QueerBeats.verify_monotonic_spine()
	_check(int(audit.get("waypoint_count", -1)) == 19, "verify_monotonic_spine waypoint_count == 19")
	_check(int(audit.get("edge_count", -1)) == 18, "verify_monotonic_spine edge_count == 18")
	_check(bool(audit.get("monotonic_y", false)), "Elevation Y is monotonically non-decreasing across all 18 edges", "max_slope=%.2f deg" % float(audit.get("max_slope_deg", 0.0)))

	var max_dy_jump := 0.0
	var negative_edges := 0
	for i in range(waypoints.size() - 1):
		var dy: float = waypoints[i + 1].y - waypoints[i].y
		if dy < -0.0001:
			negative_edges += 1
		max_dy_jump = maxf(max_dy_jump, absf(dy))
	_check(negative_edges == 0, "Zero negative elevation edges", "neg=%d" % negative_edges)
	_check(max_dy_jump <= 5.0, "No sudden vertical jump on any edge (<= 5.0m)", "max_dy=%.2fm" % max_dy_jump)

	var cum_lengths: PackedFloat32Array = QueerBeats.get_cumulative_arc_lengths()
	_check(cum_lengths.size() == 19, "Cumulative arc-length array has 19 entries", "size=%d" % cum_lengths.size())
	_check(is_equal_approx(cum_lengths[0], 0.0), "Cumulative arc-length starts at 0.0m")
	_check(is_equal_approx(cum_lengths[cum_lengths.size() - 1], total_len), "Cumulative arc-length ends at total_len", "end=%.2fm" % cum_lengths[cum_lengths.size() - 1])


func _test_airship_and_s5_s6_continuity() -> void:
	print("\n[2] Airship P0 Target & S5->S6 Centerline Continuity")
	var expected_p0 := Vector3(-2.5, 21.5, -42.0)
	_check(QueerBeats.AIRSHIP_P0_TARGET.is_equal_approx(expected_p0), "AIRSHIP_P0_TARGET matches (-2.5, 21.5, -42.0)", "got=%s" % str(QueerBeats.AIRSHIP_P0_TARGET))

	var waypoints: PackedVector3Array = QueerBeats.get_spine_waypoints()
	# S5 ends at index 9 (36, 12, -22) arriving from index 8 (36, 12, -44) straight through (36, 12, -32)
	var mid_s5 := Vector3(36.0, 12.0, -32.0)
	var d_mid_s5: float = QueerBeats.get_route_distance_for_pos(mid_s5)
	var p_mid_s5: Vector3 = QueerBeats.sample_spine_at_distance(d_mid_s5)
	_check(p_mid_s5.distance_to(mid_s5) < 0.01, "Spine passes directly through (36.0, 12.0, -32.0)", "proj=%s" % str(p_mid_s5))

	_check(waypoints[9].is_equal_approx(Vector3(36.0, 12.0, -22.0)), "Waypoint[9] is S5->S6 hinge (36.0, 12.0, -22.0)", "got=%s" % str(waypoints[9]))
	_check(waypoints[10].is_equal_approx(Vector3(54.0, 16.8, -22.0)), "Waypoint[10] is S6 top landing (54.0, 16.8, -22.0)", "got=%s" % str(waypoints[10]))

	var d_s5_end: float = QueerBeats.get_route_distance_for_pos(Vector3(36.0, 12.0, -22.0))
	var d_s6_top: float = QueerBeats.get_route_distance_for_pos(Vector3(54.0, 16.8, -22.0))
	_check(d_mid_s5 < d_s5_end and d_s5_end < d_s6_top, "S5->S6 arc-length strictly increases", "d=%.2f < %.2f < %.2f" % [d_mid_s5, d_s5_end, d_s6_top])


func _test_story_beats_and_metadata() -> void:
	print("\n[3] Story Beats (S1..S10) & B0_AIRSHIP_LOOKUP Metadata")
	var lookup: Dictionary = QueerBeats.get_airship_lookup_beat()
	_check(String(lookup.get("id", "")) == "airship_first_lookup", "Lookup beat id == airship_first_lookup")
	_check(String(lookup.get("beat_code", "")) == "B0_AIRSHIP_LOOKUP", "Lookup beat_code == B0_AIRSHIP_LOOKUP")
	_check(not String(lookup.get("text", "")).strip_edges().is_empty(), "Lookup beat text is non-empty")
	_check(float(lookup.get("lead_ahead_m", 0.0)) > 0.0, "Lookup beat lead_ahead_m > 0", "lead=%.2f" % float(lookup.get("lead_ahead_m", 0.0)))
	_check(float(lookup.get("pause_sec", 0.0)) > 0.0, "Lookup beat pause_sec > 0", "pause=%.2f" % float(lookup.get("pause_sec", 0.0)))
	_check(lookup.has("vista_turn") and typeof(lookup["vista_turn"]) == TYPE_BOOL, "Lookup beat has bool vista_turn")
	_check((lookup.get("look_target", Vector3.ZERO) as Vector3).is_equal_approx(QueerBeats.AIRSHIP_P0_TARGET), "Lookup beat targets AIRSHIP_P0_TARGET")

	var beats: Array[Dictionary] = QueerBeats.get_story_beats()
	_check(beats.size() == 10, "Exactly 10 segment story beats (S1..S10)", "count=%d" % beats.size())

	var seen_ids := {}
	for i in range(beats.size()):
		var b: Dictionary = beats[i]
		var expected_code := "S%d" % (i + 1)
		var bid := String(b.get("id", ""))
		var text := String(b.get("text", "")).strip_edges()
		var ok_fields := (
			String(b.get("beat_code", "")) == expected_code
			and String(b.get("segment", "")) == expected_code
			and not bid.is_empty()
			and not seen_ids.has(bid)
			and not text.is_empty()
			and float(b.get("lead_ahead_m", 0.0)) > 0.0
			and float(b.get("pause_sec", 0.0)) > 0.0
			and b.has("vista_turn")
			and typeof(b["vista_turn"]) == TYPE_BOOL
		)
		seen_ids[bid] = true
		_check(ok_fields, "Beat %s valid metadata & pacing" % expected_code, "id=%s, lead=%.1fm, pause=%.1fs, vista=%s" % [bid, float(b.get("lead_ahead_m", 0.0)), float(b.get("pause_sec", 0.0)), str(b.get("vista_turn", false))])


func _test_vertical_overlap_and_sampling() -> void:
	print("\n[4] Vertical Overlap Discrimination & Smooth Sampling")
	var pos_s1 := Vector3(0.0, 0.75, -8.0)
	var pos_s3 := Vector3(0.0, 7.20, -8.0)
	var seg_s1: int = QueerBeats.get_segment_index_for_pos(pos_s1)
	var seg_s3: int = QueerBeats.get_segment_index_for_pos(pos_s3)
	var dist_s1: float = QueerBeats.get_route_distance_for_pos(pos_s1)
	var dist_s3: float = QueerBeats.get_route_distance_for_pos(pos_s3)
	_check(seg_s1 == 0, "S1 @ (0, 0.75, -8) resolves to segment 0", "seg=%d" % seg_s1)
	_check(seg_s3 == 2, "S3 @ (0, 7.20, -8) resolves to segment 2", "seg=%d" % seg_s3)
	_check(dist_s3 > dist_s1 + 30.0, "get_route_distance_for_pos separates S3 above S1", "s1=%.2fm, s3=%.2fm" % [dist_s1, dist_s3])

	var pos_s5 := Vector3(36.0, 12.0, -28.0)
	var pos_s6 := Vector3(54.0, 16.8, -28.0)
	var seg_s5: int = QueerBeats.get_segment_index_for_pos(pos_s5)
	var seg_s6: int = QueerBeats.get_segment_index_for_pos(pos_s6)
	var dist_s5: float = QueerBeats.get_route_distance_for_pos(pos_s5)
	var dist_s6: float = QueerBeats.get_route_distance_for_pos(pos_s6)
	_check(seg_s5 == 4, "S5 @ (36, 12.0, -28) resolves to segment 4", "seg=%d" % seg_s5)
	_check(seg_s6 == 5, "S6 @ (54, 16.8, -28) resolves to segment 5", "seg=%d" % seg_s6)
	_check(dist_s6 > dist_s5 + 20.0, "get_route_distance_for_pos separates S6 above S5", "s5=%.2fm, s6=%.2fm" % [dist_s5, dist_s6])

	# Smooth dense sampling check along [0..1]
	var prev_p: Vector3 = QueerBeats.sample_spine_at_progress(0.0)
	var max_step_y := 0.0
	var neg_sample_y := 0
	var steps := 200
	for k in range(1, steps + 1):
		var cur_p: Vector3 = QueerBeats.sample_spine_at_progress(float(k) / float(steps))
		var dy: float = cur_p.y - prev_p.y
		if dy < -0.0001:
			neg_sample_y += 1
		max_step_y = maxf(max_step_y, absf(dy))
		prev_p = cur_p
	_check(neg_sample_y == 0, "200-step progress sampling has zero backward Y drops", "neg=%d" % neg_sample_y)
	_check(max_step_y < 0.75, "200-step progress sampling has no sudden Y jumps", "max_step_dy=%.3fm" % max_step_y)

	# Regression: S3 overpass beat trigger must not bleed down to S1 player head height (y=1.8m)
	var s3_beat: Dictionary = QueerBeats.get_story_beats()[2]
	var s3_center: Vector3 = s3_beat["trigger_pos"]
	var s3_radius: float = float(s3_beat["radius"])
	var s1_head_pos := Vector3(0.0, 1.8, -8.0)
	var s1_to_s3_dist := s1_head_pos.distance_to(s3_center)
	_check(s1_to_s3_dist > s3_radius + 1.0, "S3 overpass beat does not bleed into S1 (0,1.8,-8)", "dist=%.2fm, radius=%.2fm" % [s1_to_s3_dist, s3_radius])
