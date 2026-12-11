extends SceneTree
## Level 3 (1-3 Commissary Blackout) Zero-Teleport Forward+ Automated Playthrough & Recorder.
## Run with:
##   Godot --rendering-method forward_plus --resolution 1280x720 --fixed-fps 30
##         --write-movie ".runtime/mp4_review/_tmp_1_3.avi" --path . -s res://tools/playtest/record_level3_playthrough.gd

const SCENE_PATH := "res://levels/whitebox/1-3/1-3.tscn"
const SHOTS_DIR := ".runtime/level3_playthrough/shots"

var _scene: Node
var _level: Node
var _player: CharacterBody3D
var _sim_t := 0.0
var _stage := 0
var _stage_t := 0.0
var _footsteps := 0
var _run_speeds: Array[float] = []
var _retreat_speeds: Array[float] = []
var _retreat_max_speed := 0.0
var _boost_retreat_max_speed := 0.0
var _saw_delay_boost := false
var _aux_breaker_pulled := false
var _issues: Array[String] = []
var _shots_abs := ""
var _shot_taken: Dictionary = {}
var _done := false
var _finishing := false
var _quit_frames := 0
var _exit_code := 0
var _has_prev_pos := false
var _prev_pos := Vector3.ZERO
var _total_route_meters := 0.0
var _total_elevation_gain := 0.0
var _max_y_reached := 0.0
var _stuck_t := 0.0
var _oob_reported := false
var _stuck_reported := false
var _footstep_cb: Callable
var _shelter_door: Node3D
var _seal_fired := false
var _door_y_max := -999.0
var _door_y_min := 999.0
var _door_mid_frames := 0
var _saw_sealing := false
var _saw_hold_breath := false
var _saw_settled := false
var _post_victory_t := 0.0
var _post_vo_linger_t := 0.0
var _scavenge_done_t := 0.0
var _stage_pause_t := 0.0
var _delay_pulled_in_stage := false
var _ration1_delivered := false
var _ration1_picked := false
var _ration2_delivered := false
var _ration2_picked := false
var _z3_light_toggled := false
var _ration3_delivered := false
var _ration3_picked := false
var _ration4_delivered := false
var _ration4_picked := false


func _initialize() -> void:
	_shots_abs = ProjectSettings.globalize_path("res://" + SHOTS_DIR)
	DirAccess.make_dir_recursive_absolute(_shots_abs)
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		printerr("[L3_PLAY] Failed to load ", SCENE_PATH)
		quit(1)
		return
	_scene = packed.instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_level = _scene.get_node_or_null("Level")
	_player = _scene.get_node_or_null("Player") as CharacterBody3D
	_shelter_door = _scene.get_node_or_null("DynamicState/ShelterDoorSealed") as Node3D
	if _player != null and _player.has_signal("footstep"):
		_footstep_cb = func(_s, _spd): _footsteps += 1
		_player.connect("footstep", _footstep_cb)
	var init_pos := _player.position if _player != null else Vector3.ZERO
	print("[L3_PLAY] Init ok: player=%s" % str(init_pos))


func _shot(tag: String) -> void:
	if _shot_taken.has(tag):
		return
	_shot_taken[tag] = true
	if DisplayServer.get_name() == "headless":
		return
	var tex := root.get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img != null and not img.is_empty():
		img.save_png("%s/%s.png" % [_shots_abs, tag])


func _fire(action_id: String) -> void:
	if is_instance_valid(_level) and _level.has_method("_on_level_action"):
		_level.call("_on_level_action", action_id, {})


func _steer(target: Vector3, look_at_pt: Vector3, sprint := true) -> float:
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
	if dist > 0.24:
		_player.call("set_ai_input", flat.normalized(), yaw, sprint, false)
		var spd := Vector2(_player.velocity.x, _player.velocity.z).length()
		if spd > 0.2:
			_run_speeds.append(spd)
	else:
		_player.call("set_ai_input", Vector3.ZERO, yaw, false, false)
	return dist


func _set_stage(s: int, shot_tag := "") -> void:
	if shot_tag != "":
		_shot(shot_tag)
	print("[L3_PLAY] t=%.2f stage %d -> %d pos=%s food=%d blackout=%s" % [
		_sim_t, _stage, s,
		str(_player.global_position if _player else Vector3.ZERO),
		int(_level.get("food_count")),
		str(bool(_level.get("blackout_active")))
	])
	_stage = s
	_stage_t = 0.0


func _physics_process(delta: float) -> bool:
	if _finishing:
		_quit_frames -= 1
		if _quit_frames <= 0:
			_done = true
			quit(_exit_code)
			return true
		return false
	if _done:
		return true
	_sim_t += delta
	_stage_t += delta
	if _player == null or _level == null:
		return false

	var cur_p := _player.global_position
	var step_d := 0.0
	if _has_prev_pos:
		step_d = cur_p.distance_to(_prev_pos)
		if step_d < 1.5:
			_total_route_meters += step_d
			if cur_p.y > _prev_pos.y:
				_total_elevation_gain += (cur_p.y - _prev_pos.y)
	else:
		_has_prev_pos = true
	_prev_pos = cur_p
	_max_y_reached = maxf(_max_y_reached, cur_p.y)

	# OOB assertion
	if not _oob_reported and (cur_p.y < -1.5 or cur_p.x < -6.5 or cur_p.x > 14.8 or cur_p.z < -11.2 or cur_p.z > 5.2):
		_oob_reported = true
		_issues.append("OOB_DETECTED: stage=%d pos=%s" % [_stage, str(cur_p)])

	# Stuck assertion during active movement stages
	if _stage >= 1 and _stage <= 13:
		if step_d < 0.004:
			_stuck_t += delta
			if _stuck_t > 2.8 and not _stuck_reported:
				_stuck_reported = true
				_issues.append("STUCK_DETECTED: stage=%d pos=%s" % [_stage, str(cur_p)])
		else:
			_stuck_t = 0.0
	else:
		_stuck_t = 0.0

	if bool(_level.get("blackout_active")) and _stage >= 8 and _stage <= 12 and cur_p.x > -2.0:
		var rspd := Vector2(_player.velocity.x, _player.velocity.z).length()
		var boost_rem := float(_level.get("delay_boost_t"))
		if boost_rem > 0.0:
			_saw_delay_boost = true
			if rspd > 0.2:
				_boost_retreat_max_speed = maxf(_boost_retreat_max_speed, rspd)
		else:
			if rspd > 0.2:
				_retreat_speeds.append(rspd)
				_retreat_max_speed = maxf(_retreat_max_speed, rspd)

	match _stage:
		0:
			# Brief arrival look at Z1 industrial beams & Shelter beacon
			_steer(_player.global_position, Vector3(-2.0, 1.5, 0.0), false)
			if _stage_t > 1.45:
				_shot("01_z1_arrival")
				_set_stage(1)
		1:
			# Walk east through Z1->Z2 archway, then north to AuxBreaker (7.10, 1.28, -4.40) to power all ration mechanisms
			if not _aux_breaker_pulled:
				var target_aux := Vector3(7.10, 0.0, -3.45) if cur_p.x > 6.35 else Vector3(6.95, 0.0, -0.40)
				var look_aux := Vector3(7.10, 1.28, -4.40)
				var d := _steer(target_aux, look_aux, false)
				if cur_p.x > 6.35 and (d < 0.55 or _stage_t > 7.5):
					_fire("activate_aux_breaker")
					_aux_breaker_pulled = true
					_stage_pause_t = 0.0
					_shot("02_z2_aux_breaker")
			else:
				_steer(_player.global_position, Vector3(4.85, 1.2, -2.60), false)
				_stage_pause_t += delta
				if _stage_pause_t >= 0.55:
					_set_stage(2)
		2:
			# Operate Z1_WinchConsole (4.85, 0, -2.60) to lower Ration #1, then pick it up at (2.40, 0.82, -2.60)
			if not _ration1_delivered:
				var target_w := Vector3(4.85, 0.0, -1.75) if cur_p.x < 6.0 else Vector3(5.80, 0.0, -1.20)
				var d := _steer(target_w, Vector3(4.85, 1.15, -2.60), false)
				if cur_p.x < 5.6 and (d < 0.55 or _stage_t > 6.0):
					_fire("deliver_ration_1")
					_ration1_delivered = true
					_stage_pause_t = 0.0
			elif not _ration1_picked:
				_stage_pause_t += delta
				if _stage_pause_t < 1.15:
					_steer(_player.global_position, Vector3(2.40, 1.5, -2.60), false)
					return false
				var d := _steer(Vector3(2.40, 0.0, -1.65), Vector3(2.40, 0.82, -2.60), false)
				if d < 0.55 or _stage_t > 9.0:
					_fire("pickup_ration_1")
					_ration1_picked = true
					_shot("03_ration1_z1")
					_set_stage(3)
		3:
			# Climb unified monolithic stair onto Z2 mezzanine (y=1.02), operate Z2_PipeReleaseValve (12.60, 1.02, 3.85), then descend to hopper
			if not _ration2_delivered:
				var tgt := Vector3(9.35, 0.0, 3.15)
				if cur_p.x > 9.0 and cur_p.z > 2.55 and cur_p.y < 0.85:
					tgt = Vector3(11.85, 1.02, 3.15)
				elif cur_p.y >= 0.85:
					tgt = Vector3(12.00, 1.02, 3.70)
				var d := _steer(tgt, Vector3(12.60, 2.00, 3.85), false)
				if cur_p.y >= 0.85 and (d < 0.70 or _stage_t > 12.0):
					_fire("deliver_ration_2")
					_ration2_delivered = true
					_stage_pause_t = 0.0
			elif not _ration2_picked:
				_stage_pause_t += delta
				if _stage_pause_t < 1.05:
					_steer(_player.global_position, Vector3(11.80, 1.2, 0.60), false)
					return false
				if cur_p.y > 0.25:
					_steer(Vector3(9.20, 0.0, 3.15), Vector3(9.20, 0.5, 3.15), false)
					return false
				var d := _steer(Vector3(11.10, 0.0, 0.60), Vector3(11.80, 0.80, 0.60), false)
				if d < 0.55 or _stage_t > 18.0:
					_fire("pickup_ration_2")
					_ration2_picked = true
					_shot("03b_ration2_hopper")
					_set_stage(4)
		4:
			# Clear Z2 blocking crate, then toggle Zone3Switch (8.30, 0, -7.20) to dissolve Z3 dark wall
			if not _z3_light_toggled:
				if cur_p.z > -3.5:
					var d := _steer(Vector3(10.15, 0.0, -2.75), Vector3(11.15, 0.6, -2.85), false)
					if d < 0.65 or _stage_t > 4.5:
						_fire("clear_z2_clutter")
				var d2 := _steer(Vector3(8.30, 0.0, -6.25), Vector3(8.30, 1.15, -7.20), false)
				if cur_p.z < -4.5 and (d2 < 0.65 or _stage_t > 8.5):
					_fire("toggle_z3_light")
					_z3_light_toggled = true
					_stage_pause_t = 0.0
			else:
				_steer(_player.global_position, Vector3(10.15, 1.2, -6.50), false)
				_stage_pause_t += delta
				if _stage_pause_t >= 0.45:
					_set_stage(5)
		5:
			# Engage Z3_LightShaperEmitter (10.15, 0, -6.50) to solidify rail & deliver Ration #3, then pick it up at (10.30, 0.82, -8.50)
			if not _ration3_delivered:
				var d := _steer(Vector3(9.45, 0.0, -6.45), Vector3(10.15, 1.15, -6.50), false)
				if d < 0.60 or _stage_t > 5.0:
					_fire("engage_z3_light_shaper")
					_ration3_delivered = true
					_stage_pause_t = 0.0
					_shot("04_z3_light_shaper")
			elif not _ration3_picked:
				_stage_pause_t += delta
				if _stage_pause_t < 1.15:
					_steer(_player.global_position, Vector3(10.30, 1.0, -8.50), false)
					return false
				var d := _steer(Vector3(9.65, 0.0, -8.35), Vector3(10.30, 0.82, -8.50), false)
				if d < 0.60 or _stage_t > 9.0:
					_fire("pickup_ration_3")
					_ration3_picked = true
					_set_stage(6)
		6:
			# Walk west through Z3->Z4 doorway (6.1, -7.3) toward Z4_CounterweightWinch (0.45, 0, -9.55)
			var d := _steer(Vector3(5.60, 0.0, -7.30), Vector3(0.45, 1.15, -9.55), true)
			if cur_p.x < 6.0 or _stage_t > 5.0:
				_set_stage(7)
		7:
			# Operate Z4_CounterweightWinch to lower Ration #4, then pick it up at (2.40, 0.08, -9.34) -> triggers BLACKOUT!
			if not _ration4_delivered:
				var d := _steer(Vector3(1.15, 0.0, -9.10), Vector3(0.45, 1.15, -9.55), true)
				if d < 0.65 or _stage_t > 6.0:
					_fire("deliver_ration_4")
					_ration4_delivered = true
					_stage_pause_t = 0.0
			elif not _ration4_picked:
				_stage_pause_t += delta
				if _stage_pause_t < 1.15:
					_steer(_player.global_position, Vector3(2.40, 1.0, -9.34), false)
					return false
				var d := _steer(Vector3(2.40, 0.0, -8.65), Vector3(2.40, 0.25, -9.34), false)
				if d < 0.65 or _stage_t > 9.0:
					_fire("pickup_ration_4")
					_ration4_picked = true
					_scavenge_done_t = _sim_t
					_set_stage(8, "05_blackout_triggered")
		8:
			# Oppressive retreat south from Z4 west floor into Z1 (no frantic full-sprint spam; tar drag caps speed <= 2.15 m/s)
			var clear_z4 := cur_p.z < -4.7
			var d := _steer(Vector3(0.55, 0.0, -4.10), Vector3(0.80, 1.0, 0.0), clear_z4)
			if d < 0.65 or _stage_t > 6.5:
				_set_stage(9)
		9:
			# Move south-east across Z1 around counter at moderate pace toward DelaySwitch
			var d := _steer(Vector3(4.15, 0.0, -1.10), Vector3(5.92, 1.28, 2.10), false)
			if d < 0.70 or _stage_t > 6.5:
				_set_stage(10)
		10:
			# Walk up to DelaySwitch emergency breaker (5.92, 1.28, 2.10), pull it (+5s), and pause 0.35s for feedback
			if not _delay_pulled_in_stage:
				var d := _steer(Vector3(5.15, 0.0, 2.05), Vector3(5.92, 1.28, 2.10), false)
				if d < 0.55 or _stage_t > 6.0:
					_fire("delay_blackout")
					_delay_pulled_in_stage = true
					_stage_pause_t = 0.0
					_shot("06_delay_switch_pulled")
			else:
				_steer(_player.global_position, Vector3(5.92, 1.28, 2.10), false)
				_stage_pause_t += delta
				if _stage_pause_t >= 0.35:
					_set_stage(11)
		11:
			# Floodlight boost temporarily suppresses tar drag — sprint west across Z1 toward Shelter doorway
			var d := _steer(Vector3(0.20, 0.0, 0.0), Vector3(-2.0, 1.4, 0.0), true)
			if d < 0.75 or _stage_t > 7.5:
				_set_stage(12)
		12:
			# Cross Shelter threshold (x < -2.35) at steady pace
			var d := _steer(Vector3(-2.65, 0.0, -0.10), Vector3(-3.35, 1.28, -1.92), false)
			if (_player.global_position.x < -2.45 and d < 0.55) or _stage_t > 5.5:
				_set_stage(13)
		13:
			# Walk inside West Shelter to ShelterLatch (-3.35, 1.28, -1.92) within 1.5m & x < -3.40
			var d := _steer(Vector3(-3.75, 0.0, -0.95), Vector3(-3.35, 1.28, -1.92), false)
			if (_player.global_position.x < -3.42 and d < 0.40) or _stage_t > 5.5:
				_shot("07_shelter_latch_trigger")
				_seal_fired = true
				_fire("seal_shelter")
				# Assert seal_shelter does NOT instantaneously trigger victory on the same frame
				if bool(_level.get("victory")):
					_issues.append("INSTANT_VICTORY_ON_SEAL")
				if is_instance_valid(_shelter_door):
					var dy0 := _shelter_door.position.y
					_door_y_max = maxf(_door_y_max, dy0)
					_door_y_min = minf(_door_y_min, dy0)
				_set_stage(14)
		14:
			# Record complete 3-stage climax: CLIMAX_SEALING -> CLIMAX_HOLD_BREATH -> CLIMAX_SETTLED
			var c_state := int(_level.get("climax_state"))
			if c_state == 1:
				_saw_sealing = true
				if is_instance_valid(_shelter_door):
					var dy := _shelter_door.position.y
					_door_y_max = maxf(_door_y_max, dy)
					_door_y_min = minf(_door_y_min, dy)
					if dy > 0.20 and dy < 2.35:
						_door_mid_frames += 1
			elif c_state == 2:
				_saw_hold_breath = true
				if is_instance_valid(_shelter_door):
					var dy := _shelter_door.position.y
					_door_y_min = minf(_door_y_min, dy)
			elif c_state == 3:
				_saw_settled = true

			var is_vic := bool(_level.get("victory"))
			if is_vic:
				_post_victory_t += delta
				# Keep AI steering clear so CommissaryBlackoutLevel's gentle cinematic camera pull-back runs uncontested
				_player.call("clear_ai_input")
			var narrator: Node = _level.get("narrator") as Node
			var closing_vo_done := true
			if is_instance_valid(narrator):
				var played_final := bool(narrator.call("has_played_beat", &"l3_06_latch_sealed"))
				var vo_playing := bool(narrator.call("is_vo_playing"))
				var pending := bool(narrator.call("has_pending_beats"))
				closing_vo_done = played_final and not vo_playing and not pending
			if is_vic and closing_vo_done:
				_post_vo_linger_t += delta
			if (is_vic and closing_vo_done and _post_vo_linger_t >= 2.5 and _post_victory_t >= 3.0) or _stage_t > 38.0:
				_shot("08_climax_settled_victory")
				_finish()
				return false

	if _sim_t > 140.0:
		_issues.append("TIMEOUT_140S")
		_finish()
		return false
	return false


func _finish() -> void:
	if _finishing:
		return
	_finishing = true
	var food := int(_level.get("food_count"))
	var aux_on := bool(_level.get("aux_breaker_on"))
	var blackout := bool(_level.get("blackout_active"))
	var delay_used := bool(_level.get("delay_used"))
	var delay_bonus := float(_level.get("delay_bonus"))
	var victory := bool(_level.get("victory"))
	var final_pos := _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	var avg_spd := 0.0
	for s in _run_speeds:
		avg_spd += s
	if _run_speeds.size() > 0:
		avg_spd /= float(_run_speeds.size())
	var retreat_avg := 0.0
	for rs in _retreat_speeds:
		retreat_avg += rs
	if _retreat_speeds.size() > 0:
		retreat_avg /= float(_retreat_speeds.size())
	if not aux_on:
		_issues.append("AUX_BREAKER_NOT_ENGAGED")
	if not victory:
		_issues.append("VICTORY_NOT_TRIGGERED: food=%d blackout=%s pos=%s" % [food, str(blackout), str(final_pos)])
	elif final_pos.x > -3.40:
		_issues.append("DOOR_TOO_CLOSE: pos=%s" % str(final_pos))
	if not delay_used or delay_bonus < 7.9:
		_issues.append("DELAY_SWITCH_NOT_USED_OR_LOW_BONUS: used=%s bonus=%.1f" % [str(delay_used), delay_bonus])
	if not _saw_delay_boost:
		_issues.append("DELAY_FLOODLIGHT_BOOST_NOT_SEEN")
	if not _seal_fired or not _saw_sealing or not _saw_hold_breath or not _saw_settled:
		_issues.append("CLIMAX_STAGES_INCOMPLETE: seal=%s s1=%s s2=%s s3=%s" % [str(_seal_fired), str(_saw_sealing), str(_saw_hold_breath), str(_saw_settled)])
	if _door_y_max < 2.0 or _door_y_min > 0.08 or _door_mid_frames < 20:
		_issues.append("DOOR_DID_NOT_DESCEND_SMOOTHLY: max=%.2f min=%.2f mid_frames=%d" % [_door_y_max, _door_y_min, _door_mid_frames])
	if _retreat_max_speed > 2.35:
		_issues.append("RETREAT_TAR_SPEED_TOO_FAST: max=%.2f m/s" % _retreat_max_speed)
	if _post_victory_t < 3.0:
		_issues.append("POST_VICTORY_HOLD_TOO_SHORT: %.2fs" % _post_victory_t)
	print("=== LEVEL 3 PLAYTHROUGH AUDIT ===")
	print("TOTAL_SIM_TIME=%.2fs FINAL_STAGE=%d SHOTS=%d" % [_sim_t, _stage, _shot_taken.size()])
	print("TOTAL_ROUTE_METERS=%.2f TOTAL_ELEVATION_GAIN=%.2f MAX_Y=%.2f" % [_total_route_meters, _total_elevation_gain, _max_y_reached])
	print("FOOD=%d AUX_BREAKER=%s BLACKOUT=%s DELAY_USED=%s DELAY_BONUS=%.1fs VICTORY=%s FOOTSTEPS=%d AVG_SPEED=%.2f m/s" % [food, str(aux_on), str(blackout), str(delay_used), delay_bonus, str(victory), _footsteps, avg_spd])
	print("RETREAT_TAR_AVG=%.2f m/s RETREAT_TAR_MAX=%.2f m/s BOOST_MAX=%.2f m/s" % [retreat_avg, _retreat_max_speed, _boost_retreat_max_speed])
	print("CLIMAX_DOOR_Y_MAX=%.2f CLIMAX_DOOR_Y_MIN=%.2f MID_FRAMES=%d POST_VICTORY_T=%.2fs POST_VO_LINGER_T=%.2fs SCAVENGE_T=%.2fs" % [_door_y_max, _door_y_min, _door_mid_frames, _post_victory_t, _post_vo_linger_t, _scavenge_done_t])
	var narrator_node: Node = _level.get("narrator") as Node
	if is_instance_valid(narrator_node):
		print("VO_PLAYED=%s VO_PENDING=%s" % [str(narrator_node.call("get_played_beats")), str(narrator_node.call("has_pending_beats"))])
	print("ISSUES=%d" % _issues.size())
	for iss in _issues:
		print("  ISSUE: " + iss)
	_exit_code = 0 if _issues.is_empty() else 1

	# Clean up scene before exit to minimize ObjectDB leaks
	if is_instance_valid(_player) and _footstep_cb.is_valid() and _player.has_signal("footstep") and _player.is_connected("footstep", _footstep_cb):
		_player.disconnect("footstep", _footstep_cb)
	_player = null
	_level = null
	if is_instance_valid(_scene):
		current_scene = null
		if _scene.get_parent() != null:
			_scene.get_parent().remove_child(_scene)
		_scene.queue_free()
		_scene = null
	_quit_frames = 3
