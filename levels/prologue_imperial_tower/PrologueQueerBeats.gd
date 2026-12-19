class_name PrologueQueerBeats
extends RefCounted
## Modular Chongqing 10-Segment (S1..S10) Companion Waypoint & Narrative Beat Schedule
## for Que'er (雀儿) in East of Babel (《东方梦华录》) — Opening Prologue.
##
## Coordinate Contract (Godot Y-up, +X right, -Z forward):
##   S1 (0, 0, -2)      -> (0, 3.0, -26)       Fog Valley Stepped Alley (十八梯石阶) & Que'er's Window Ledge
##   S2 (0, 3.0, -26)   -> (-14, 6.6, -8)     Teahouse Arcade Switchback Stairs (山城暗梯折返)
##   S3 (-14, 6.6, -8)  -> (+16, 7.2, -8)     Flying-Eave Cross-Alley Overpass Bridge (跨巷过街廊桥)
##   S4 (+16, 7.2, -8)  -> (+16, 12.0, -44)   Cliffside Diaojiaolou Stilt Boardwalk (吊脚楼崖壁步道)
##   S5 (+16, 12, -44)  -> (+36, 12.0, -22)   Kuixing Through-Hall & Double-Ground Plaza (魁星楼平层屋顶广场)
##   S6 (+36, 12, -22)  -> (+54, 16.8, -56)   Cliffside Stone Steps & Baixiang Steel Skybridge (白象居钢桁架连廊)
##   S7 (+54, 16.8, -56)-> (+82, 18.0, -36)   Corner Tea Plaza & Ceremonial Archway Gate (转角茶棚与口岸拱门)
##   S8 (+82, 18, -36)  -> (+120, 18.0, -36)  Upper Imperial Avenue & North Press Pavilion (上层帝国大道与报社亭)
##   S9 (+120, 18, -36) -> (+172, 20.0, -36)  Mist-Sea Ceremonial Stone Viaduct (雾海仪典石桥)
##  S10 (+172, 20, -36) -> (+204, 21.2, -36)  Imperial Tower Forecourt (100m Tower Core at 232, 21.2, -36)

const AIRSHIP_P0_TARGET := Vector3(-2.5, 21.5, -42.0)
const IMPERIAL_TOWER_CORE := Vector3(232.0, 21.2, -36.0)
const IMPERIAL_TOWER_CROWN := Vector3(232.0, 96.0, -36.0)
const Y_PROJECTION_WEIGHT := 1.5

## Ordered 19-waypoint Chongqing V2.1 spine centerline (S1..S10).
## Elevation Y is strictly monotonically non-decreasing (0.0m -> 21.2m, zero Y jumps).
## Note: Edge 8->9 runs (36.0, 12.0, -44.0) -> (36.0, 12.0, -22.0) directly through
## (36.0, 12.0, -32.0) into S6 climb (36.0, 12.0, -22.0) -> (54.0, 16.8, -22.0).
const _SPINE_WAYPOINTS: Array[Vector3] = [
	# S1: Stepped Alley start -> crest
	Vector3(0.0, 0.0, -2.0),
	Vector3(0.0, 3.0, -26.0),
	# S2: Teahouse switchback west corner -> south climb to T1
	Vector3(-14.0, 3.6, -26.0),
	Vector3(-14.0, 6.6, -8.0),
	# S3: Overpass Bridge open-sky center deck (above S1) -> east landing
	Vector3(1.0, 6.9, -8.0),
	Vector3(16.0, 7.2, -8.0),
	# S4: Cliffside Diaojiaolou Boardwalk Overlook Platform 1 -> top landing
	Vector3(16.0, 9.0, -18.8),
	Vector3(16.0, 12.0, -44.0),
	# S5: Kuixing Plaza through-hall exit / compass medallion -> south stair entry (via Z=-32)
	Vector3(36.0, 12.0, -44.0),
	Vector3(36.0, 12.0, -22.0),
	# S6: Cliffside steps top -> Baixiang Skybridge East Viewing Balcony (above S5) -> north end
	Vector3(54.0, 16.8, -22.0),
	Vector3(54.0, 16.8, -40.0),
	Vector3(54.0, 16.8, -56.0),
	# S7: Corner Tea Plaza Tiger Stove -> Archway Gate exit onto S8
	Vector3(82.0, 17.4, -56.0),
	Vector3(82.0, 18.0, -36.0),
	# S8: Upper Imperial Avenue Press Pavilion apron -> east viaduct entry
	Vector3(101.0, 18.0, -41.5),
	Vector3(120.0, 18.0, -36.0),
	# S9: Mist-Sea Ceremonial Viaduct east landing
	Vector3(172.0, 20.0, -36.0),
	# S10: Imperial Tower Forecourt arrival
	Vector3(204.0, 21.2, -36.0),
]

## Maps each consecutive waypoint edge [edge_idx -> edge_idx + 1] to its segment index (0..9 for S1..S10).
const _EDGE_TO_SEGMENT: PackedInt32Array = [
	0,       # 0->1   : S1
	1, 1,    # 1->3   : S2
	2, 2,    # 3->5   : S3
	3, 3,    # 5->7   : S4
	4, 4,    # 7->9   : S5
	5, 5, 5, # 9->12  : S6
	6, 6,    # 12->14 : S7
	7, 7,    # 14->16 : S8
	8,       # 16->17 : S9
	9,       # 17->18 : S10
]


static func get_spine_waypoints() -> PackedVector3Array:
	var pts := PackedVector3Array()
	pts.resize(_SPINE_WAYPOINTS.size())
	for i in range(_SPINE_WAYPOINTS.size()):
		pts[i] = _SPINE_WAYPOINTS[i]
	return pts


static func get_cumulative_arc_lengths() -> PackedFloat32Array:
	var lengths := PackedFloat32Array()
	lengths.resize(_SPINE_WAYPOINTS.size())
	if _SPINE_WAYPOINTS.is_empty():
		return lengths
	lengths[0] = 0.0
	var acc := 0.0
	for i in range(_SPINE_WAYPOINTS.size() - 1):
		acc += _SPINE_WAYPOINTS[i].distance_to(_SPINE_WAYPOINTS[i + 1])
		lengths[i + 1] = acc
	return lengths


static func get_total_route_length() -> float:
	var total := 0.0
	for i in range(_SPINE_WAYPOINTS.size() - 1):
		total += _SPINE_WAYPOINTS[i].distance_to(_SPINE_WAYPOINTS[i + 1])
	return total


static func sample_spine_at_distance(distance_m: float) -> Vector3:
	## Smooth monotonic arc-length & elevation interpolation along the 19-waypoint spine.
	if _SPINE_WAYPOINTS.is_empty():
		return Vector3.ZERO
	if not is_finite(distance_m) or distance_m <= 0.0:
		return _SPINE_WAYPOINTS[0]

	var traversed := 0.0
	for i in range(_SPINE_WAYPOINTS.size() - 1):
		var a: Vector3 = _SPINE_WAYPOINTS[i]
		var b: Vector3 = _SPINE_WAYPOINTS[i + 1]
		var edge_len := a.distance_to(b)
		if edge_len <= 0.0001:
			continue
		if traversed + edge_len >= distance_m:
			var t := clampf((distance_m - traversed) / edge_len, 0.0, 1.0)
			return a.lerp(b, t)
		traversed += edge_len
	return _SPINE_WAYPOINTS[_SPINE_WAYPOINTS.size() - 1]


static func sample_spine_at_progress(progress_01: float) -> Vector3:
	if not is_finite(progress_01):
		return _SPINE_WAYPOINTS[0] if not _SPINE_WAYPOINTS.is_empty() else Vector3.ZERO
	return sample_spine_at_distance(clampf(progress_01, 0.0, 1.0) * get_total_route_length())


static func get_route_distance_for_pos(pos: Vector3) -> float:
	## Projects world position onto the 19-waypoint spine using vertical-emphasized distance
	## so overlapping terraces (S1/S3 and S5/S6) never mis-project or jump in elevation.
	if not pos.is_finite() or _SPINE_WAYPOINTS.size() < 2:
		return 0.0
	var best_dist_sq := INF
	var best_arc := 0.0
	var traversed := 0.0
	var ps := Vector3(pos.x, pos.y * Y_PROJECTION_WEIGHT, pos.z)

	for i in range(_SPINE_WAYPOINTS.size() - 1):
		var a: Vector3 = _SPINE_WAYPOINTS[i]
		var b: Vector3 = _SPINE_WAYPOINTS[i + 1]
		var edge_len := a.distance_to(b)
		var as_v := Vector3(a.x, a.y * Y_PROJECTION_WEIGHT, a.z)
		var bs_v := Vector3(b.x, b.y * Y_PROJECTION_WEIGHT, b.z)
		var ab := bs_v - as_v
		var len_sq := maxf(ab.length_squared(), 0.0001)
		var t := clampf((ps - as_v).dot(ab) / len_sq, 0.0, 1.0)
		var proj := as_v + ab * t
		var d_sq := ps.distance_squared_to(proj)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best_arc = traversed + edge_len * t
		traversed += edge_len

	return best_arc


static func get_airship_lookup_beat() -> Dictionary:
	return {
		"id": "airship_first_lookup",
		"beat_code": "B0_AIRSHIP_LOOKUP",
		"segment": "S1",
		"trigger_pos": Vector3(0.0, 0.0, -4.0),
		"radius": 4.2,
		"speaker": "雀儿",
		"text": "快抬头瞧！帝国邮政飞艇拉响铜汽笛离泊了——双桨压得雾谷瓦片都在轻颤，咱们得赶在它绕塔停靠前爬上高塔。",
		"look_target": AIRSHIP_P0_TARGET,
		"lead_ahead_m": 2.4,
		"pause_sec": 3.8,
		"vista_turn": true,
	}


static func get_story_beats() -> Array[Dictionary]:
	var beats: Array[Dictionary] = [
		{
			"id": "beat_s1_window_ledge",
			"beat_code": "S1",
			"segment": "S1",
			"trigger_pos": Vector3(0.0, 2.43, -19.5),
			"radius": 4.2,
			"speaker": "雀儿",
			"text": "这封火漆信和黄铜钥匙今早搁在十八梯石阶旁的窗台上，落款只印着帝国高塔。雾还没封住青石板，先随我绕去茶楼后头。",
			"look_target": Vector3(-2.1, 3.0, -19.5),
			"lead_ahead_m": 2.4,
			"pause_sec": 3.2,
			"vista_turn": true,
		},
		{
			"id": "beat_s2_teahouse_switchback",
			"beat_code": "S2",
			"segment": "S2",
			"trigger_pos": Vector3(-14.0, 3.6, -24.5),
			"radius": 4.5,
			"speaker": "雀儿",
			"text": "山城的暗梯总爱顺着崖势折返，贴着茶楼二层木廊回身往上走，转过弯就能踏上横跨石巷的过街廊桥。",
			"look_target": Vector3(-14.0, 6.8, -8.0),
			"lead_ahead_m": 2.8,
			"pause_sec": 2.4,
			"vista_turn": false,
		},
		{
			"id": "beat_s3_overpass_center",
			"beat_code": "S3",
			"segment": "S3",
			"trigger_pos": Vector3(1.0, 6.9, -8.0),
			"radius": 3.8,
			"speaker": "雀儿",
			"text": "往栏杆下头瞧——咱们刚走过的十八梯石巷正压在脚底。这过街桥中段敞着天，飞艇的阴影正好贴着飞檐掠过去。",
			"look_target": Vector3(0.0, 1.2, -8.0),
			"lead_ahead_m": 2.6,
			"pause_sec": 3.6,
			"vista_turn": true,
		},
		{
			"id": "beat_s4_cliff_overlook",
			"beat_code": "S4",
			"segment": "S4",
			"trigger_pos": Vector3(14.8, 9.0, -18.8),
			"radius": 4.5,
			"speaker": "雀儿",
			"text": "脚下这排吊脚楼长柱直插进雾谷岩壁，青瓦屋脊一层叠着一层。再顺着崖壁栈道攀两段，便到魁星楼穿楼大厅了。",
			"look_target": Vector3(0.0, 4.5, -18.0),
			"lead_ahead_m": 2.8,
			"pause_sec": 3.4,
			"vista_turn": true,
		},
		{
			"id": "beat_s5_kuixing_compass",
			"beat_code": "S5",
			"segment": "S5",
			"trigger_pos": Vector3(36.0, 12.0, -44.0),
			"radius": 5.5,
			"speaker": "雀儿",
			"text": "外乡人头一回踏进魁星楼广场总要犯迷糊——明明是从红砖拱厅平步走出来，凭栏一望，脚下竟悬着十几层楼的屋顶。",
			"look_target": Vector3(26.0, 9.5, -34.0),
			"lead_ahead_m": 3.2,
			"pause_sec": 4.0,
			"vista_turn": true,
		},
		{
			"id": "beat_s6_baixiang_balcony",
			"beat_code": "S6",
			"segment": "S6",
			"trigger_pos": Vector3(56.5, 16.8, -40.0),
			"radius": 5.0,
			"speaker": "雀儿",
			"text": "站上白象居钢桁架连廊的东观景台，魁星广场又被甩在脚下了。往雾海深处看，百米高的帝国高塔已经露出铜顶全貌。",
			"look_target": IMPERIAL_TOWER_CROWN,
			"lead_ahead_m": 3.0,
			"pause_sec": 4.2,
			"vista_turn": true,
		},
		{
			"id": "beat_s7_tea_plaza_stove",
			"beat_code": "S7",
			"segment": "S7",
			"trigger_pos": Vector3(82.0, 17.4, -56.0),
			"radius": 5.2,
			"speaker": "雀儿",
			"text": "转角茶棚的老虎灶上铜壶还滚着白汽呢。穿过南边那座刻额条石拱门，便是铺着电车铁轨的上层帝国大道。",
			"look_target": Vector3(82.0, 21.8, -44.0),
			"lead_ahead_m": 3.0,
			"pause_sec": 2.8,
			"vista_turn": false,
		},
		{
			"id": "beat_s8_press_pavilion",
			"beat_code": "S8",
			"segment": "S8",
			"trigger_pos": Vector3(101.0, 18.18, -41.5),
			"radius": 6.0,
			"speaker": "雀儿",
			"text": "大道北侧的报社亭挂着机械翻页时刻牌，头版正写着今日邮政飞艇进港。顺着石槽铁轨往东直行，就能踏上雾海仪典石桥。",
			"look_target": Vector3(101.0, 20.5, -44.5),
			"lead_ahead_m": 3.4,
			"pause_sec": 3.2,
			"vista_turn": true,
		},
		{
			"id": "beat_s9_ceremonial_bridge",
			"beat_code": "S9",
			"segment": "S9",
			"trigger_pos": Vector3(146.0, 19.22, -36.0),
			"radius": 7.5,
			"speaker": "雀儿",
			"text": "仪典石桥三十多米高的桥墩直插云雾深处，江风也骤然清亮。你看百米高塔顶上的大钟——指针依旧停在四点半。",
			"look_target": IMPERIAL_TOWER_CROWN,
			"lead_ahead_m": 3.6,
			"pause_sec": 4.0,
			"vista_turn": true,
		},
		{
			"id": "beat_s10_tower_forecourt",
			"beat_code": "S10",
			"segment": "S10",
			"trigger_pos": Vector3(204.0, 21.2, -36.0),
			"radius": 8.0,
			"speaker": "雀儿",
			"text": "帝国高塔前庭到了。包铜巨门就在前方，飞艇也绕着塔顶系泊桅缓缓盘旋起来——把那把黄铜钥匙握稳吧。",
			"look_target": IMPERIAL_TOWER_CORE + Vector3(0.0, 14.0, 0.0),
			"lead_ahead_m": 2.2,
			"pause_sec": 4.5,
			"vista_turn": true,
		},
	]
	return beats


static func get_segment_index_for_pos(pos: Vector3) -> int:
	## Returns 0..9 (S1..S10) for BGM layer & narrative pacing.
	## Uses vertical-emphasized 3D point-to-segment distance so overlapping vertical
	## terraces (S1/S3 and S5/S6) never misclassify each other.
	if not pos.is_finite() or _SPINE_WAYPOINTS.size() < 2:
		return 0
	var best_seg := 0
	var best_dist_sq := INF
	var ps := Vector3(pos.x, pos.y * Y_PROJECTION_WEIGHT, pos.z)

	for i in range(_EDGE_TO_SEGMENT.size()):
		var a: Vector3 = _SPINE_WAYPOINTS[i]
		var b: Vector3 = _SPINE_WAYPOINTS[i + 1]
		var as_v := Vector3(a.x, a.y * Y_PROJECTION_WEIGHT, a.z)
		var bs_v := Vector3(b.x, b.y * Y_PROJECTION_WEIGHT, b.z)
		var ab := bs_v - as_v
		var len_sq := maxf(ab.length_squared(), 0.0001)
		var t := clampf((ps - as_v).dot(ab) / len_sq, 0.0, 1.0)
		var proj := as_v + ab * t
		var d_sq := ps.distance_squared_to(proj)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best_seg = _EDGE_TO_SEGMENT[i]

	return best_seg


static func verify_monotonic_spine() -> Dictionary:
	## Audits waypoint count, monotonic elevation progression, and maximum grade.
	var monotonic_y := true
	var max_slope_deg := 0.0
	for i in range(_SPINE_WAYPOINTS.size() - 1):
		var a: Vector3 = _SPINE_WAYPOINTS[i]
		var b: Vector3 = _SPINE_WAYPOINTS[i + 1]
		var dy := b.y - a.y
		if dy < -0.0001:
			monotonic_y = false
		var horiz := Vector2(b.x - a.x, b.z - a.z).length()
		var slope_deg := rad_to_deg(atan2(absf(dy), maxf(horiz, 0.0001)))
		max_slope_deg = maxf(max_slope_deg, slope_deg)
	return {
		"waypoint_count": _SPINE_WAYPOINTS.size(),
		"edge_count": _EDGE_TO_SEGMENT.size(),
		"total_length_m": get_total_route_length(),
		"monotonic_y": monotonic_y,
		"max_slope_deg": max_slope_deg,
		"airship_p0_target": AIRSHIP_P0_TARGET,
	}
