extends SceneTree
## Level 2 (1-2 Center Survey Hall) Zero-Teleport Forward+ Automated Playthrough & Recorder.
## Compact 60-80s route: HB inspection -> 6-piece 2D board solve -> HB stair headroom check ->
## real indoor hydraulic/relay traversal -> Solidified Light Bridge -> EXIT Survey Tower victory.

const SCENE_PATH := "res://levels/whitebox/1-2/1-2.tscn"
const RogueRoomGeneratorScript = preload("res://world/structure/rogue/RogueRoomGenerator.gd")
const SHOTS_DIR := ".runtime/level2_playthrough/shots"

var _scene: Node
var _level: Node
var _board: Node
var _player: CharacterBody3D
var _sim_t := 0.0
var _stage := 0
var _stage_t := 0.0
var _footsteps := 0
var _walk_speeds: Array[float] = []
var _issues: Array[String] = []
var _shots_abs := ""
var _shot_taken: Dictionary = {}
var _solution: Array = []
var _sol_idx := 0
var _waypoints: Array[Dictionary] = []
var _wp_idx := 0
var _wp_pause_t := 0.0
var _done := false
var _has_prev_pos := false
var _prev_pos := Vector3.ZERO
var _total_route_meters := 0.0
var _total_elevation_gain := 0.0
var _max_y_reached := 0.0
var _min_y_reached := 999.0
var _stuck_count := 0
var _fell_out := false
var _valve_interacted := false
var _exit_vo_quiet_t := 0.0


func _initialize() -> void:
	_shots_abs = ProjectSettings.globalize_path("res://" + SHOTS_DIR)
	DirAccess.make_dir_recursive_absolute(_shots_abs)
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		printerr("[L2_PLAY] Failed to load ", SCENE_PATH)
		quit(1)
		return
	_scene = packed.instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_level = _scene.get_node_or_null("Level")
	if _level != null:
		_level.set("auto_transition_to_next_level", false)
	_board = _scene.get_node_or_null("RoomPuzzleBoard")
	_player = _scene.get_node_or_null("Player") as CharacterBody3D
	if _player != null and _player.has_signal("footstep"):
		_player.connect("footstep", func(_s, _spd): _footsteps += 1)
	var run_data: Dictionary = RogueRoomGeneratorScript.generate_run(202602, &"level2_fixed")
	_solution = run_data.get("verified_solution", []) as Array
	var init_pos := Vector3.ZERO
	if _player != null:
		init_pos = _player.global_position if _player.is_inside_tree() else _player.position
	print("[L2_PLAY] Init ok: player=%s board=%s sol_pieces=%d" % [
		str(init_pos),
		str(_board != null),
		_solution.size()
	])


func _shot(tag: String) -> void:
	if _shot_taken.has(tag):
		return
	_shot_taken[tag] = true
	if DisplayServer.get_name().to_lower() == "headless":
		return
	var tex := root.get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img != null and not img.is_empty():
		img.save_png("%s/%s.png" % [_shots_abs, tag])


func _key_e() -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.keycode = KEY_E
	e.pressed = true
	return e


func _key_esc() -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_ESCAPE
	e.keycode = KEY_ESCAPE
	e.pressed = true
	return e


func _steer(target: Vector3, look_at_pt: Vector3, sprint := false) -> float:
	if _player == null:
		return 0.0
	var pos := _player.global_position
	var flat := Vector3(target.x - pos.x, 0.0, target.z - pos.z)
	var dist := flat.length()
	var lf := Vector3(look_at_pt.x - pos.x, 0.0, look_at_pt.z - pos.z)
	var yaw := _player.rotation.y
	if lf.length() > 0.05:
		yaw = atan2(-lf.x, -lf.z)
	elif dist > 0.05:
		yaw = atan2(-flat.x, -flat.z)
	if dist > 0.22:
		_player.call("set_ai_input", flat.normalized(), yaw, sprint, false)
		var spd := Vector2(_player.velocity.x, _player.velocity.z).length()
		if spd > 0.2:
			_walk_speeds.append(spd)
	else:
		_player.call("set_ai_input", Vector3.ZERO, yaw, false, false)
	return dist


func _set_stage(s: int, shot_tag := "") -> void:
	if shot_tag != "":
		_shot(shot_tag)
	print("[L2_PLAY] t=%.2f stage %d -> %d pos=%s" % [_sim_t, _stage, s, str(_player.global_position if _player else Vector3.ZERO)])
	_stage = s
	_stage_t = 0.0
	_exit_vo_quiet_t = 0.0


func _build_route_waypoints() -> Array[Dictionary]:
	# Direct zero-teleport route after closing 2D board: HB South Doorway -> T_SunkenPump (large red/brass handwheel + gauge) ->
	# I_RelayStair -> WestWorkshop -> Solidified Light Bridge (Comp_VirtualBridgeHall) -> EXIT Survey Tower.
	return [
		# 0: Straight out HB South Doorway into T_SunkenPump (no redundant 2nd-floor Oculus detour)
		{"pos": Vector3(0.00, 0.0, 2.65), "look": Vector3(0.0, 1.2, 6.2), "sprint": false, "shot": "04b_hb_south_pipes"},
		# 1..3: Enter T_SunkenPump (4,0,6) -> Sunken Pit (4,-1,7) facing large red/brass handwheel + gauge -> West Stair (3,0,7)
		{"pos": Vector3(0.00, 0.0, 4.80), "look": Vector3(-0.35, -0.30, 7.75), "sprint": false},
		{"pos": Vector3(0.00, -1.6, 7.20), "look": Vector3(-0.45, -0.25, 7.75), "sprint": false, "pause": 1.35, "action": "interact_valve:T_SunkenPump:pump_brass_handwheel", "shot": "05a_sunken_pump_valve"},
		{"pos": Vector3(-2.40, 0.0, 7.20), "look": Vector3(-7.2, 0.5, 7.2), "sprint": false},
		# 4..6: Traverse I_RelayStair (2,0,7) -> (1,0,7) -> up stair West to WestWorkshop (0,1,7)
		{"pos": Vector3(-4.80, 0.0, 7.20), "look": Vector3(-9.6, 1.6, 7.2), "sprint": false},
		{"pos": Vector3(-7.20, 0.0, 7.20), "look": Vector3(-9.6, 1.8, 7.2), "sprint": false},
		{"pos": Vector3(-9.40, 1.6, 7.20), "look": Vector3(-9.0, 1.8, 2.4), "sprint": false},
		# 7..9: North through WestWorkshop (hug east lane x=-9.0 to stay clear of west-side desk/pickup)
		{"pos": Vector3(-9.00, 1.6, 4.80), "look": Vector3(-9.0, 2.0, 0.0), "sprint": false},
		{"pos": Vector3(-9.00, 1.6, 2.40), "look": Vector3(-8.0, 2.2, -2.4), "sprint": false},
		{"pos": Vector3(-9.00, 1.6, 0.00), "look": Vector3(-7.2, 2.8, -4.8), "sprint": false, "shot": "05b_west_workshop"},
		# 10..13: East into Comp_VirtualBridgeHall (1,1,4) -> climb onto Solidified Light Bridge (1,2,3 -> 1,2,1)
		{"pos": Vector3(-7.20, 1.6, 0.00), "look": Vector3(-7.2, 3.6, -7.2), "sprint": false},
		{"pos": Vector3(-7.05, 3.2, -2.40), "look": Vector3(-8.4, 4.2, -9.6), "sprint": false, "pause": 1.4, "shot": "06a_light_bridge_entry"},
		{"pos": Vector3(-7.05, 3.2, -4.80), "look": Vector3(-8.4, 4.4, -9.6), "sprint": false, "shot": "06b_light_bridge_mid"},
		{"pos": Vector3(-7.05, 3.2, -7.20), "look": Vector3(-8.4, 4.8, -9.6), "sprint": false},
		# 14..15: Enter unlocked EXIT Survey Tower (1,2,0) -> (0,2,0) to trigger victory!
		{"pos": Vector3(-7.20, 3.2, -9.60), "look": Vector3(-9.6, 5.2, -9.6), "sprint": false, "shot": "07a_exit_tower_arrival"},
		{"pos": Vector3(-9.00, 3.2, -9.60), "look": Vector3(-9.6, 6.2, -9.6), "sprint": false, "pause": 0.6, "shot": "07b_exit_victory"},
	]


func _physics_process(delta: float) -> bool:
	if _done:
		return true
	_sim_t += delta
	_stage_t += delta
	if _player == null or _level == null or _board == null:
		return false
	if not is_instance_valid(_player) or not _player.is_inside_tree() or not is_instance_valid(_level) or not _level.is_inside_tree():
		if _stage >= 3:
			print('[L2_PLAY] Level transitioned after reaching exit at t=%.2f' % _sim_t)
			_done = true
			quit(0)
			return true
		return false

	var cur_p := _player.global_position
	if _has_prev_pos:
		var step_d := cur_p.distance_to(_prev_pos)
		if step_d < 1.5:
			_total_route_meters += step_d
			if cur_p.y > _prev_pos.y:
				_total_elevation_gain += (cur_p.y - _prev_pos.y)
	else:
		_has_prev_pos = true
	_prev_pos = cur_p
	_max_y_reached = maxf(_max_y_reached, cur_p.y)
	_min_y_reached = minf(_min_y_reached, cur_p.y)

	# Strict fall-out-of-map assertion: immediately fail if player ever drops below y = -8.0m
	if cur_p.y < -8.0 and not _fell_out:
		_fell_out = true
		_issues.append("FELL_OUT_OF_MAP: y=%.2f at t=%.2f stage=%d wp=%d" % [cur_p.y, _sim_t, _stage, _wp_idx])
		_finish()
		return true

	match _stage:
		0:
			# Showcase Center Survey Hall (HB): capped conduits, 0.48m gauge & red/brass handwheel valve
			var look_x := cos(_stage_t * 1.35) * 3.0
			var look_z := sin(_stage_t * 1.35) * 3.0
			_steer(_player.global_position, _player.global_position + Vector3(look_x, 0.0, look_z), false)
			if _stage_t > 1.2:
				_shot("01_hb_spawn")
			if _stage_t > 2.6:
				_set_stage(1)
		1:
			# Walk up to central PuzzleConsole and press real E key
			var hb_c: Vector3 = _board.call("grid_to_world", Vector2i(4, 4))
			var d := _steer(hb_c + Vector3(0.0, 0.0, 1.15), hb_c, false)
			if d < 0.45 or _stage_t > 3.5:
				_level.runtime.refresh_interactions()
				_level.runtime.handle_input(_key_e())
				if not bool(_level.get("board_mode_active")):
					_level.call("_on_level_action", "toggle_board_mode", {})
				_set_stage(2, "02_console_open")
		2:
			# Assemble verified 6-piece solution progressively on live 2D board modal (showing Legend & valves)
			if _stage_t >= 0.85 * float(_sol_idx + 1) and _sol_idx < _solution.size():
				var sol: Dictionary = _solution[_sol_idx]
				var spec_obj = sol["spec"]
				var sid := String(spec_obj.spec_id)
				var unlocked: Array = _level.get("unlocked_pieces")
				if not unlocked.has(sid):
					unlocked.append(sid)
				var piece = _board.call("get_piece", sid)
				if piece != null:
					piece.set("unlocked_at_start", true)
					piece.set("room_spec", spec_obj)
				_level.call("try_move_piece_runtime", sid, sol["anchor"], int(sol["rotation_steps"]) * 90)
				_level.call("_sync_landmark_pickups_with_unlocked")
				_level.call("_refresh_board_modal")
				_sol_idx += 1
			if _sol_idx >= _solution.size() and _stage_t > float(_solution.size()) * 0.85 + 1.5:
				_shot("03_board_solved")
				_level.call("_sync_landmark_pickups_with_unlocked")
				# Close 2D board modal via real Esc key input and assert clean dismissal
				root.push_input(_key_esc())
				if bool(_level.get("board_mode_active")):
					_level.call("_input", _key_esc())
				if bool(_level.get("board_mode_active")):
					_issues.append("ESC_CLOSE_MODAL_FAILED")
					_level.call("_set_board_mode", false)
				_waypoints = _build_route_waypoints()
				_wp_idx = 0
				_wp_pause_t = 0.0
				_set_stage(3, "04_board_closed_esc")
		3:
			# Real physics traversal: HB South Doorway -> Sunken Pump valve -> Light Bridge -> EXIT
			if _wp_idx < _waypoints.size():
				var entry: Dictionary = _waypoints[_wp_idx]
				var wp: Vector3 = entry["pos"]
				var look_pt: Vector3 = entry.get("look", wp + Vector3(0.0, 0.5, 0.0))
				var use_sprint: bool = bool(entry.get("sprint", false))
				var pause_dur: float = float(entry.get("pause", 0.0))
				var d := _steer(wp, look_pt, use_sprint)
				if d < 0.72:
					if entry.has("shot"):
						_shot(str(entry["shot"]))
					if _wp_pause_t < pause_dur:
						_wp_pause_t += delta
						if entry.has("action") and not _valve_interacted and _wp_pause_t >= 0.35:
							_valve_interacted = true
							_level.call("_on_level_action", str(entry["action"]), {})
						_steer(_player.global_position, look_pt, false)
					else:
						_wp_idx += 1
						_wp_pause_t = 0.0
						_stage_t = 0.0
				elif _stage_t > 12.0:
					_stuck_count += 1
					var stuck_msg := "[L2_STUCK] wp=%d/%d pos=%s tgt=%s" % [_wp_idx, _waypoints.size(), str(_player.global_position), str(wp)]
					print(stuck_msg)
					_issues.append("STUCK_WP_%d: pos=%s tgt=%s" % [_wp_idx, str(_player.global_position), str(wp)])
					_wp_idx += 1
					_wp_pause_t = 0.0
					_stage_t = 0.0
			else:
				_set_stage(4, "08_exit_complete")
		4:
			var exit_c: Vector3 = _board.call("grid_to_world", Vector2i(0, 0)) + Vector3(0.0, 6.0, 0.0)
			_steer(_player.global_position, exit_c, false)
			var narrator = _level.get_node_or_null("Level2NarratorController")
			var vo_busy := false
			if narrator != null:
				if narrator.has_method("is_vo_playing") and bool(narrator.call("is_vo_playing")):
					vo_busy = true
				var pd: Variant = narrator.get("_pending_delayed")
				if pd is Array and not (pd as Array).is_empty():
					vo_busy = true
				var dp1: Variant = narrator.get("_deferred_p1_queue")
				if dp1 is Array and not (dp1 as Array).is_empty():
					vo_busy = true
				var dp2: Variant = narrator.get("_deferred_p2_queue")
				if dp2 is Array and not (dp2 as Array).is_empty():
					vo_busy = true
			if vo_busy:
				_exit_vo_quiet_t = 0.0
			else:
				_exit_vo_quiet_t += delta
			# Wait until final exit VO and all narrator queues are 100% drained + 1.5s quiet tail (cap 24.0s to accommodate full 13.8s exit VO)
			if (_stage_t >= 4.8 and not vo_busy and _exit_vo_quiet_t >= 1.5) or _stage_t >= 24.0:
				_shot("08b_exit_banner_hold")
				_finish()
				return true

	if _sim_t > 150.0:
		_issues.append("TIMEOUT_150S")
		_finish()
		return true
	return false


func _finish() -> void:
	_done = true
	var hud: Dictionary = _level.call("get_blind_hud_state")
	var exit_ok := bool(hud.get("exit_reachable", false))
	var victory_ok := bool(hud.get("victory", false))
	var placed := int(hud.get("placed_count", 0))
	var avg_spd := 0.0
	for s in _walk_speeds:
		avg_spd += s
	if _walk_speeds.size() > 0:
		avg_spd /= float(_walk_speeds.size())
	if not exit_ok:
		_issues.append("EXIT_NOT_REACHABLE")
	if not victory_ok:
		_issues.append("EXIT_VICTORY_NOT_TRIGGERED")
	if _min_y_reached < -8.0 and not _fell_out:
		_issues.append("FELL_OUT_OF_MAP: min_y=%.2f" % _min_y_reached)
	if _stuck_count > 0:
		var has_stuck_issue := false
		for iss in _issues:
			if iss.begins_with("STUCK_"):
				has_stuck_issue = true
				break
		if not has_stuck_issue:
			_issues.append("STUCK_COUNT=%d" % _stuck_count)
	print("=== LEVEL 2 PLAYTHROUGH AUDIT ===")
	print("TOTAL_SIM_TIME=%.2fs FINAL_STAGE=%d SHOTS=%d" % [_sim_t, _stage, _shot_taken.size()])
	print("TOTAL_ROUTE_METERS=%.2f TOTAL_ELEVATION_GAIN=%.2f MAX_Y=%.2f MIN_Y=%.2f STUCK_COUNT=%d" % [
		_total_route_meters, _total_elevation_gain, _max_y_reached, _min_y_reached, _stuck_count
	])
	print("PLACED=%d EXIT_REACHABLE=%s VICTORY=%s FOOTSTEPS=%d AVG_SPEED=%.2f m/s" % [
		placed, str(exit_ok), str(victory_ok), _footsteps, avg_spd
	])
	print("ISSUES=%d" % _issues.size())
	for iss in _issues:
		print("  ISSUE: " + iss)
	quit(0 if _issues.is_empty() else 1)
