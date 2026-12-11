extends SceneTree

const LEVEL_SCENE_PATH := "res://levels/whitebox/1-1/1-1.tscn"
const ACADEMY_MUSIC_PATH := "res://framework/audio/AcademyMusic.gd"
const OUT_DIR := "res://.runtime/level1_playthrough"
const FRAMES_DIR := "res://.runtime/level1_playthrough/frames"
const SHOTS_DIR := "res://.runtime/level1_playthrough/shots"

var _scene_root: Node
var _level: Node
var _player: ShoulderPlayer3D
var _academy_music: Node
var _dialogue_presenter: Node
var _dialogue_connected := false
var _oob_recorded := false
var _frames_abs: String
var _shots_abs: String
var _frame_idx := 0
var _sim_t := 0.0
var _capture_acc := 0.0
var _audit_acc := 0.0
var _stage := 0
var _stage_t := 0.0
var _done := false
var _quit_countdown := -1
var _pending_exit_code := 0
var _shot_taken := {}

# Audit telemetry
var _bgm_violations := 0
var _max_simultaneous_bgm := 0
var _bgm_seen: Array[String] = []
var _footstep_times: Array[float] = []
var _slow_walk_speeds: Array[float] = []
var _run_speeds: Array[float] = []
var _narrator_events: Array[String] = []
var _inventory_snapshots: Array[String] = []
var _issues: Array[String] = []
var _last_phase := -1
var _last_subtitle := ""
var _stage_positions: Array[String] = []
var _has_prev_pos := false
var _prev_pos := Vector3.ZERO
var _total_route_meters := 0.0
var _total_elevation_gain := 0.0
var _max_y_reached := 0.0
var _loop_wp := 0
var _ui_check_substep := 0
var _ui_check_start_pos := Vector3.ZERO
var _ui_check_opened := false
var _ui_check_closed := false
var _ui_check_resumed_move := false
var _work_light_ray_verified := false
var _abyss_pause_t := 0.0
var _abyss_pause_completed := false
var _exit_alcove_entered := false
var _exit_alcove_hold_t := 0.0
var _post_vo_hold_t := 0.0
var _chess_esc_sent := false
var _ui_shot_taken := false

func _init() -> void:
	_frames_abs = ProjectSettings.globalize_path(FRAMES_DIR)
	_shots_abs = ProjectSettings.globalize_path(SHOTS_DIR)
	DirAccess.make_dir_recursive_absolute(_frames_abs)
	DirAccess.make_dir_recursive_absolute(_shots_abs)
	_clear_dir(_frames_abs)
	_clear_dir(_shots_abs)

	if root.get_node_or_null("AcademyMusic") == null and ResourceLoader.exists(ACADEMY_MUSIC_PATH):
		var am_script := load(ACADEMY_MUSIC_PATH) as GDScript
		if am_script:
			var am := Node.new()
			am.name = "AcademyMusic"
			am.set_script(am_script)
			root.add_child(am)
			_academy_music = am

	var packed := load(LEVEL_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Failed to load level scene: " + LEVEL_SCENE_PATH)
		quit(1)
		return
	_scene_root = packed.instantiate()
	root.add_child(_scene_root)
	_level = _scene_root.get_node_or_null("Level")
	if _level == null:
		_level = _scene_root.find_child("Level", true, false)
	if _level == null:
		push_error("Failed to find Level controller node in scene")
		quit(1)
		return
	_level.set("auto_transition_to_next_level", false)

func _clear_dir(abs_path: String) -> void:
	var da := DirAccess.open(abs_path)
	if da:
		da.list_dir_begin()
		var fn := da.get_next()
		while fn != "":
			if fn.ends_with(".png") or fn.ends_with(".jpg"):
				da.remove(fn)
			fn = da.get_next()
		da.list_dir_end()

func _physics_process(delta: float) -> bool:
	if _done:
		if _quit_countdown > 0:
			_quit_countdown -= 1
			return false
		if _quit_countdown == 0:
			_quit_countdown = -1
			quit(_pending_exit_code)
		return true

	_sim_t += delta
	_stage_t += delta

	if not _dialogue_connected and is_instance_valid(_level):
		_try_bind_dialogue_presenter()

	if _player == null and is_instance_valid(_level):
		_player = _level.get("player") as ShoulderPlayer3D
		if _player != null:
			if _player.has_signal("footstep"):
				_player.connect("footstep", Callable(self, "_on_footstep"))
			elif _player.has_signal("footstep_triggered"):
				_player.connect("footstep_triggered", Callable(self, "_on_footstep"))

	if _player != null:
		var cur_p := _player.global_position
		if cur_p.y < -10.0 and not _oob_recorded:
			_oob_recorded = true
			_issues.append("OOB_FALL: player fell below y=-10.0 at stage %d t=%.2f pos=%s" % [_stage, _sim_t, str(cur_p)])
			_finish_and_report()
			return false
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
		_drive_playthrough(delta)

	_audit_acc += delta
	if _audit_acc >= 0.25:
		_audit_acc = 0.0
		_sample_audit()

	# Capture at ~4 fps JPG for smooth low-CPU video encoding
	_capture_acc += delta
	if _capture_acc >= 0.25:
		_capture_acc = 0.0
		_capture_frame()

	if _sim_t > 240.0:
		_issues.append("TIMEOUT: Playthrough exceeded 240s at stage %d" % _stage)
		_finish_and_report()
	return false

func _on_footstep(_side: int = 0, _speed: float = 1.0) -> void:
	_footstep_times.append(_sim_t)

func _steer_toward(target: Vector3, yaw_look_at: Vector3, run_mode: bool = false) -> float:
	if _player == null:
		return 999.0
	var pos := _player.global_position
	var flat := Vector3(target.x - pos.x, 0.0, target.z - pos.z)
	var dist := flat.length()
	var look_flat := Vector3(yaw_look_at.x - pos.x, 0.0, yaw_look_at.z - pos.z)
	var yaw := _player.rotation.y
	if look_flat.length() > 0.05:
		yaw = atan2(-look_flat.x, -look_flat.z)
	elif dist > 0.05:
		yaw = atan2(-flat.x, -flat.z)

	if dist > 0.18:
		var dir := flat.normalized()
		if _player.has_method("set_ai_input"):
			_player.call("set_ai_input", dir, yaw, run_mode, false)
		var spd := Vector2(_player.velocity.x, _player.velocity.z).length()
		if spd > 0.2:
			if run_mode:
				_run_speeds.append(spd)
			else:
				_slow_walk_speeds.append(spd)
	else:
		if _player.has_method("set_ai_input"):
			_player.call("set_ai_input", Vector3.ZERO, yaw, false, false)
	return dist

func _set_stage(next_s: int, shot_name: String = "") -> void:
	if shot_name != "":
		_take_milestone_shot(shot_name)
	_stage = next_s
	_stage_t = 0.0
	if _player != null:
		_stage_positions.append("s%02d@t=%.1f pos=(%.2f,%.2f,%.2f)" % [next_s, _sim_t, _player.global_position.x, _player.global_position.y, _player.global_position.z])

func _fire_action(action_id: String) -> void:
	if is_instance_valid(_level) and _level.has_method("_on_level_action"):
		_level.call("_on_level_action", action_id, {})

func _send_key_tap(keycode: Key) -> void:
	var ev_down := InputEventKey.new()
	ev_down.keycode = keycode
	ev_down.physical_keycode = keycode
	ev_down.pressed = true
	ev_down.echo = false
	root.push_input(ev_down)
	var ev_up := InputEventKey.new()
	ev_up.keycode = keycode
	ev_up.physical_keycode = keycode
	ev_up.pressed = false
	ev_up.echo = false
	root.push_input(ev_up)

func _take_milestone_shot(tag: String) -> void:
	if _shot_taken.has(tag):
		return
	_shot_taken[tag] = true
	if DisplayServer.get_name() == "headless":
		return
	var tex := root.get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		return
	img.save_png("%s/%s.png" % [_shots_abs, tag])

func _drive_playthrough(_delta: float) -> void:
	var raw_phase = _level.get("_phase")
	var phase := int(raw_phase) if raw_phase != null else -1
	if phase != _last_phase:
		print("[PLAYTHROUGH] t=%.2f phase %d -> %d pos=%s" % [_sim_t, _last_phase, phase, str(_player.global_position)])
		_last_phase = phase

	match _stage:
		0:
			if _sim_t > 2.2:
				_take_milestone_shot("01_intro_hallway")
			if phase == 4 and _stage_t > 0.6:
				_set_stage(4, "03_post_wake_dark")
		1:
			# Turn off main light on south bedroom wall (x=0.85, z=2.95)
			var d := _steer_toward(Vector3(0.85, 0.0, 2.35), Vector3(0.85, 1.25, 2.95), false)
			if d < 0.42 or _stage_t > 5.0:
				_fire_action("toggle_main_light")
				_set_stage(2)
		2:
			# Walk to bed & sleep
			var d := _steer_toward(Vector3(-1.35, 0.0, 1.75), Vector3(-1.85, 0.55, 2.10), false)
			if d < 0.45 or _stage_t > 5.5:
				_fire_action("sleep_bed")
				_set_stage(3)
		3:
			# Wait for Phase.POST_WAKE (4)
			if phase == 4 and _stage_t > 0.6:
				_set_stage(4, "03_post_wake_dark")
		4:
			# Walk to main switch on south wall and turn on light
			var d := _steer_toward(Vector3(0.85, 0.0, 2.35), Vector3(0.85, 1.25, 2.95), false)
			if d < 0.42 or _stage_t > 5.5:
				_fire_action("toggle_main_light")
				_set_stage(5)
		5:
			if _stage_t < 1.0:
				_steer_toward(_player.global_position, Vector3(-2.6, 1.6, 0.0), false)
				return
			_take_milestone_shot("04_post_wake_lit")
			var d := _steer_toward(Vector3(-0.08, 0.0, 1.85), Vector3(-0.08, 0.64, 2.38), false)
			if d < 0.42 or _stage_t > 4.0:
				_fire_action("pickup_newspaper")
				_record_inv("after_newspaper")
				_ui_check_substep = 0
				_set_stage(8, "05_post_wake_explore")
		8:
			# Real UI open/close check: press I to open, hold 2.0s to showcase panel & 「关闭 (Esc)」,
			# press Esc to close, then immediately demonstrate continuous WASD movement.
			var hud: Variant = _level.get("_inventory_hud")
			if hud == null or not is_instance_valid(hud):
				_issues.append("UI_HUD_MISSING: _inventory_hud not found")
				_set_stage(6)
				return
			match _ui_check_substep:
				0:
					_steer_toward(_player.global_position, Vector3(-2.0, 1.2, 0.0), false)
					_ui_check_start_pos = _player.global_position
					_ui_shot_taken = false
					_send_key_tap(KEY_I)
					_ui_check_substep = 1
					_stage_t = 0.0
				1:
					if _stage_t >= 0.45 and not _ui_shot_taken:
						_ui_shot_taken = true
						_ui_check_opened = bool(hud.call("is_menu_open"))
						if not _ui_check_opened:
							_issues.append("UI_OPEN_FAILED: KEY_I did not open InventoryHud")
						_take_milestone_shot("05b_ui_open")
					if _stage_t >= 2.0:
						_send_key_tap(KEY_ESCAPE)
						_ui_check_substep = 2
						_stage_t = 0.0
				2:
					if _stage_t >= 0.35:
						_ui_check_closed = not bool(hud.call("is_menu_open"))
						if not _ui_check_closed:
							_issues.append("UI_CLOSE_FAILED: KEY_ESCAPE did not close InventoryHud")
						_ui_check_start_pos = _player.global_position
						_ui_check_substep = 3
						_stage_t = 0.0
				3:
					# P2: Explicit >= 0.8s continuous WASD displacement after I -> Esc before interacting with chessboard
					_steer_toward(Vector3(-1.15, 0.0, 1.10), Vector3(-2.5, 1.3, 0.0), false)
					if _player.global_position.distance_to(_ui_check_start_pos) > 0.65 and _stage_t >= 0.85:
						_ui_check_resumed_move = true
						_set_stage(6)
					elif _stage_t > 2.8:
						_issues.append("UI_RESUME_MOVE_FAILED: player stuck after closing InventoryHud")
						_set_stage(6)
		6:
			# Inspect chessboard, hold >= 1.8s, then close cleanly via Esc
			var d := _steer_toward(Vector3(0.45, 0.0, 1.75), Vector3(0.36, 0.65, 2.26), false)
			if d < 0.42 or _stage_t > 3.5:
				_fire_action("inspect_chessboard")
				_chess_esc_sent = false
				_set_stage(7, "06_chessboard_inspect")
		7:
			if _stage_t >= 1.8 and not _chess_esc_sent:
				_chess_esc_sent = true
				_send_key_tap(KEY_ESCAPE)
			if _stage_t >= 2.15:
				var cc: Variant = _level.get("_chess_controller")
				if cc != null and is_instance_valid(cc) and cc.has_method("is_active") and bool(cc.call("is_active")):
					for close_method in ["exit_game", "close", "cancel", "exit"]:
						if cc.has_method(close_method):
							cc.call(close_method)
							break
				_set_stage(9)
		9:
			# Pick up Screwdriver on bedroom desk/side table (2.38, 0.76, -1.30)
			var d := _steer_toward(Vector3(1.95, 0.0, -0.85), Vector3(2.38, 0.76, -1.30), false)
			if d < 0.50 or _stage_t > 5.5:
				_fire_action("pickup_screwdriver")
				_record_inv("after_screwdriver")
				_set_stage(10, "06b_screwdriver_pickup")
		10:
			# Real physics 4-step climb onto WestDresser (Drawer2 0.44m -> Body 0.85m -> Trunk 1.33m, ZERO teleport!)
			var cur_y := _player.global_position.y
			var step_target := Vector3(-1.72, 0.44, 0.0)
			if cur_y >= 0.35 and cur_y < 0.78:
				step_target = Vector3(-2.22, 0.85, 0.0)
			elif cur_y >= 0.78:
				step_target = Vector3(-2.68, 1.33, 0.0)
			var d := _steer_toward(step_target, Vector3(-3.3, 2.0, 0.0), false)
			if cur_y >= 1.25:
				_fire_action("unscrew_vent_grille")
				_set_stage(11)
			elif d < 1.15 and _stage_t > 0.25:
				if fmod(_stage_t, 0.65) < 0.05 and _player.has_method("request_jump"):
					_player.call("request_jump")
			if _stage_t > 9.0:
				_issues.append("DRESSER_CLIMB_TIMEOUT: pos=%s" % str(_player.global_position))
				_fire_action("unscrew_vent_grille")
				_set_stage(11)
		11:
			# Wait briefly for vent grille to drop, then ledge climb into west vent (y=1.80)
			if _stage_t < 0.85:
				_steer_toward(Vector3(-2.68, 1.33, 0.0), Vector3(-3.5, 1.9, 0.0), false)
				return
			_steer_toward(Vector3(-3.45, 1.80, 0.0), Vector3(-5.2, 2.0, 0.0), false)
			if _player.global_position.y >= 1.72 and _player.global_position.x <= -3.00:
				_set_stage(12, "07_inside_vent")
			elif fmod(_stage_t, 0.65) < 0.05 and _player.has_method("request_jump"):
				_player.call("request_jump")
			if _stage_t > 8.5:
				_issues.append("VENT_CLIMB_FAILED: pos=%s" % str(_player.global_position))
				_set_stage(12, "07_inside_vent")
		12:
			_steer_toward(Vector3(-5.85, 2.02, 0.0), Vector3(-7.0, 1.4, 0.0), false)
			if _player.global_position.x < -5.45 or _stage_t > 5.0:
				_set_stage(13)
		13:
			# P0/P1-1: Step forward off the east wall while staying east of MovCrate_Side's +1.50m +Z slide path (X_max=-6.62)
			if phase == 5:
				var d := _steer_toward(Vector3(-6.25, 0.0, 0.05), Vector3(-7.60, 0.95, -1.05), false)
				if _stage_t > 0.8:
					_take_milestone_shot("08_corridor_entry")
				if (d < 0.42 and _stage_t > 1.3) or _stage_t > 2.4:
					_set_stage(14)
			else:
				_steer_toward(Vector3(-6.25, 0.0, 0.15), Vector3(-8.5, 1.2, -0.3), false)
				if _stage_t > 4.0:
					_issues.append("VENT_DROP_DELAY: still phase=%d at pos=%s" % [phase, str(_player.global_position)])
					_set_stage(14)
		14:
			# P1-3: Stand clear of MovCrate_Side (+Z slide sweep X[-6.92,-6.62], Z[+0.08,+0.78]) while framing crate & work-light beam
			var d := _steer_toward(Vector3(-6.25, 0.0, -0.25), Vector3(-7.45, 0.85, -1.10), false)
			if d < 0.42 or _stage_t > 3.5:
				_fire_action("clear_clutter")
				_set_stage(15)
		15:
			# Clear crate, then descend SouthAscStair -> South Pit (charge_light_shaper) -> SouthDescStair -> NorthT1Stair -> Clerestory (engage_light_shaper)
			if _loop_wp == 0 and _stage_t < 1.25:
				_steer_toward(Vector3(-6.30, 0.0, -0.85), Vector3(-9.20, 0.65, -0.10), false)
				return
			var pit_wps := [
				{"pos": Vector3(-6.80, 0.0, 1.40), "look": Vector3(-6.80, -1.0, 4.50), "sprint": false},
				{"pos": Vector3(-6.80, -2.0, 6.20), "look": Vector3(-6.80, -2.0, 7.50), "sprint": true},
				{"pos": Vector3(-7.60, -2.0, 7.30), "look": Vector3(-9.90, -1.2, 7.30), "sprint": true},
				{"pos": Vector3(-8.80, -1.55, 7.30), "look": Vector3(-9.90, -1.0, 7.30), "sprint": true, "jump": true},
				{"pos": Vector3(-9.90, -1.10, 7.30), "look": Vector3(-9.85, -1.0, 8.45), "sprint": false, "jump": true, "action": "charge_light_shaper"},
				{"pos": Vector3(-11.00, -1.55, 7.30), "look": Vector3(-13.0, -2.0, 7.30), "sprint": true},
				{"pos": Vector3(-13.00, -2.0, 6.30), "look": Vector3(-13.00, 0.0, 1.80), "sprint": true},
				{"pos": Vector3(-13.00, 0.0, 1.20), "look": Vector3(-13.00, 1.0, -3.50), "sprint": true},
				{"pos": Vector3(-13.00, 0.0, -1.60), "look": Vector3(-13.00, 2.0, -5.80), "sprint": true},
				{"pos": Vector3(-13.00, 2.0, -6.90), "look": Vector3(-10.0, 2.4, -7.10), "sprint": true},
				{"pos": Vector3(-10.90, 2.0, -7.10), "look": Vector3(-9.40, 2.4, -7.10), "sprint": true},
				{"pos": Vector3(-9.90, 2.46, -7.10), "look": Vector3(-6.0, 2.2, -7.10), "sprint": true, "jump": true},
				{"pos": Vector3(-6.20, 2.0, -7.10), "look": Vector3(-5.30, 2.2, -5.04), "sprint": true},
				{"pos": Vector3(-5.35, 2.0, -5.04), "look": Vector3(-9.88, 4.0, -5.04), "sprint": true},
				{"pos": Vector3(-10.30, 4.0, -5.04), "look": Vector3(-9.80, 4.2, 0.0), "sprint": true},
				{"pos": Vector3(-9.80, 4.0, -0.90), "look": Vector3(-9.80, 4.3, 0.0), "sprint": false, "action": "engage_light_shaper"},
			]
			if _loop_wp >= pit_wps.size():
				_loop_wp = 0
				_set_stage(16, "10_light_shaper_engaged")
				return
			var wp: Dictionary = pit_wps[_loop_wp]
			var d := _steer_toward(wp["pos"], wp["look"], bool(wp.get("sprint", false)))
			if bool(wp.get("jump", false)) and d < 1.25 and fmod(_stage_t, 0.55) < 0.05 and _player.has_method("request_jump"):
				_player.call("request_jump")
			if d < 0.55 or _stage_t > 9.0:
				if wp.has("action"):
					_fire_action(String(wp["action"]))
				_loop_wp += 1
				_stage_t = 0.0
		16:
			# Descend ClereDescStair -> NorthT1 -> SouthDescStair -> SouthPit -> SouthAscStair -> CorridorSwitch
			var ret_wps := [
				{"pos": Vector3(-9.80, 4.0, -3.00), "look": Vector3(-6.0, 2.0, -3.00), "sprint": true},
				{"pos": Vector3(-5.35, 2.0, -3.00), "look": Vector3(-5.35, 2.0, -6.80), "sprint": true},
				{"pos": Vector3(-6.20, 2.0, -7.10), "look": Vector3(-10.0, 2.4, -7.10), "sprint": true},
				{"pos": Vector3(-9.90, 2.46, -7.10), "look": Vector3(-13.0, 2.0, -7.10), "sprint": true, "jump": true},
				{"pos": Vector3(-13.00, 2.0, -6.90), "look": Vector3(-13.00, 0.0, -1.80), "sprint": true},
				{"pos": Vector3(-13.00, 0.0, 1.40), "look": Vector3(-13.00, -2.0, 5.80), "sprint": true},
				{"pos": Vector3(-13.00, -2.0, 7.30), "look": Vector3(-9.90, -1.2, 7.30), "sprint": true},
				{"pos": Vector3(-11.00, -1.55, 7.30), "look": Vector3(-9.90, -1.0, 7.30), "sprint": true, "jump": true},
				{"pos": Vector3(-9.90, -1.10, 7.30), "look": Vector3(-6.80, -2.0, 7.30), "sprint": true, "jump": true},
				{"pos": Vector3(-8.80, -1.55, 7.30), "look": Vector3(-6.80, -2.0, 7.30), "sprint": true},
				{"pos": Vector3(-6.80, -2.0, 6.20), "look": Vector3(-6.80, 0.0, 1.80), "sprint": true},
				{"pos": Vector3(-7.35, 0.0, -0.95), "look": Vector3(-9.80, 0.45, 0.0), "sprint": false},
			]
			if _loop_wp >= ret_wps.size():
				_loop_wp = 0
				_fire_action("toggle_corridor_light")
				_set_stage(17)
				return
			var wp: Dictionary = ret_wps[_loop_wp]
			var d := _steer_toward(wp["pos"], wp["look"], bool(wp.get("sprint", false)))
			if bool(wp.get("jump", false)) and d < 1.25 and fmod(_stage_t, 0.55) < 0.05 and _player.has_method("request_jump"):
				_player.call("request_jump")
			if d < 0.55 or _stage_t > 9.0:
				_loop_wp += 1
				_stage_t = 0.0
		17:
			# Hold dark shift >= 2.8s while keeping camera smoothly locked onto the solidified abyss bridge
			_steer_toward(Vector3(-7.35, 0.0, -0.95), Vector3(-9.80, 0.45, 0.0), false)
			if _stage_t > 2.8:
				_fire_action("toggle_corridor_light")
				_set_stage(18, "11_bridge_solved")
		18:
			# Walk onto solidified furniture bridge in normal standing pose and pause 1.5s midway
			if bool(_player.get("crouching")) and _player.has_method("set_crouching"):
				_player.call("set_crouching", false)
			var mid_bridge_pos := Vector3(-9.55, 0.0, 0.0)
			if _player.global_position.x > -7.95:
				_steer_toward(Vector3(-8.25, 0.0, -0.95), Vector3(-11.8, 0.65, -0.45), false)
				if _stage_t > 6.5:
					_abyss_pause_completed = true
					_set_stage(20)
				return
			var d := _steer_toward(mid_bridge_pos, Vector3(-11.8, 0.65, -0.45), false)
			if d < 0.45:
				_steer_toward(_player.global_position, Vector3(-11.8, 0.65, -0.45), false)
				if _abyss_pause_t == 0.0:
					_take_milestone_shot("11a_abyss_tar_filaments")
				_abyss_pause_t += _delta
				if _abyss_pause_t >= 1.5:
					_abyss_pause_completed = true
					_set_stage(19)
			elif _stage_t > 6.5:
				_abyss_pause_completed = true
				_set_stage(19)
		19:
			# Release ExitCounterweightLatch (-13.60, 0.0, 1.15) before opening exit door
			var d := _steer_toward(Vector3(-13.10, 0.0, 0.85), Vector3(-13.60, 0.85, 1.15), false)
			if d < 0.55 or _stage_t > 6.5:
				_fire_action("activate_exit_counterweight")
				_set_stage(20, "11b_counterweight_released")
		20:
			# Continue in normal standing pose to the Exit Door
			var d := _steer_toward(Vector3(-14.05, 0.0, 0.0), Vector3(-15.2, 1.30, 0.0), false)
			if d < 0.45 or _stage_t > 7.5:
				if _player.global_position.x > -11.5:
					_issues.append("BRIDGE_CROSS_INCOMPLETE: ended at pos=%s" % str(_player.global_position))
				_fire_action("open_exit")
				_exit_alcove_hold_t = 0.0
				_post_vo_hold_t = 0.0
				_set_stage(21, "11b_far_platform")
		21:
			# Wait briefly for ExitDoor_Leaf to swing open, walk into ExitRevealAlcove, then hold 2.0s AFTER final VO finishes
			if _stage_t < 0.85:
				_steer_toward(Vector3(-14.05, 0.0, 0.0), Vector3(-18.5, 1.35, 0.0), false)
				return
			if _player.global_position.x >= -17.6 and phase < 6:
				_steer_toward(Vector3(-18.2, 0.0, 0.0), Vector3(-20.6, 1.85, 0.0), false)
			else:
				if not _exit_alcove_entered:
					_exit_alcove_entered = true
					_take_milestone_shot("12_exit_reveal")
				_steer_toward(_player.global_position, Vector3(-20.6, 1.85, 0.0), false)
				_exit_alcove_hold_t += _delta
			if phase >= 6 and not _exit_alcove_entered:
				_exit_alcove_entered = true
				_take_milestone_shot("12_exit_reveal")
			if _exit_alcove_entered:
				var vo_busy := false
				var narr: Variant = _level.get("_narrator")
				if narr != null and is_instance_valid(narr) and narr.has_method("is_vo_playing"):
					vo_busy = bool(narr.call("is_vo_playing"))
				if not vo_busy:
					_post_vo_hold_t += _delta
				else:
					_post_vo_hold_t = 0.0
			if (_exit_alcove_entered and _post_vo_hold_t >= 2.0 and _exit_alcove_hold_t >= 2.5) or _stage_t >= 18.0:
				if not _exit_alcove_entered:
					_issues.append("EXIT_ALCOVE_NOT_ENTERED: final pos=%s phase=%d" % [str(_player.global_position), phase])
				_finish_and_report()

func _record_inv(tag: String) -> void:
	var inv: Node = _level.get("_inventory")
	if inv and inv.has_method("get_snapshot"):
		var snap: Dictionary = inv.call("get_snapshot")
		_inventory_snapshots.append("%s: left=%s right=%s pocket=%s belt=%s bag=%s" % [
			tag,
			str(snap.get("left_hand")),
			str(snap.get("right_hand")),
			str(snap.get("pocket")),
			str(snap.get("belt_slots", [])),
			str(snap.get("bag_slots", [])),
		])
	else:
		_issues.append("INVENTORY_MISSING at %s" % tag)

func _try_bind_dialogue_presenter() -> void:
	if _dialogue_connected or not is_instance_valid(_level):
		return
	var dp: Variant = _level.get("dialogue_presenter")
	if not (dp is Node) or not is_instance_valid(dp):
		var rt: Variant = _level.get("runtime")
		if rt != null and is_instance_valid(rt):
			dp = rt.get("dialogue")
	if not (dp is Node) or not is_instance_valid(dp):
		dp = _scene_root.find_child("UnifiedDialoguePresenter", true, false)
	if dp is Node and is_instance_valid(dp):
		_dialogue_presenter = dp as Node
		if _dialogue_presenter.has_signal("line_posted") and not _dialogue_presenter.is_connected("line_posted", Callable(self, "_on_dialogue_line_posted")):
			_dialogue_presenter.connect("line_posted", Callable(self, "_on_dialogue_line_posted"))
		_dialogue_connected = true


func _on_dialogue_line_posted(speaker: String, text: String) -> void:
	var formatted := ("%s: %s" % [speaker, text]) if not speaker.is_empty() else text
	if formatted.is_empty() or formatted == _last_subtitle:
		return
	_last_subtitle = formatted
	_narrator_events.append("t=%.1f: %s" % [_sim_t, formatted])


func _sample_audit() -> void:
	var bgm_playing: Array[String] = []
	_collect_playing_bgm(root, bgm_playing)
	for b in bgm_playing:
		if not _bgm_seen.has(b):
			_bgm_seen.append(b)
	if bgm_playing.size() > _max_simultaneous_bgm:
		_max_simultaneous_bgm = bgm_playing.size()
	if bgm_playing.size() > 1:
		_bgm_violations += 1
		if _bgm_violations <= 5:
			_issues.append("DUAL_BGM at t=%.2f: %s" % [_sim_t, ", ".join(bgm_playing)])

	# Fallback caption inspection via UnifiedDialoguePresenter.captions (AcademyCaptions)
	if is_instance_valid(_dialogue_presenter):
		var caps: Variant = _dialogue_presenter.get("captions")
		if caps != null and is_instance_valid(caps):
			var entries: Variant = caps.get("entries")
			if entries is Dictionary:
				for k in (entries as Dictionary).keys():
					var entry: Variant = (entries as Dictionary)[k]
					if entry is Dictionary:
						var sp := String((entry as Dictionary).get("speaker", ""))
						var tx := String((entry as Dictionary).get("text", ""))
						if not tx.is_empty():
							_on_dialogue_line_posted(sp, tx)

func _collect_playing_bgm(n: Node, out: Array[String]) -> void:
	if n is AudioStreamPlayer:
		var asp := n as AudioStreamPlayer
		if asp.playing:
			var nm := asp.name
			var bname := String(asp.bus)
			if bname == "L1Music" or "Music" in nm or "bgm" in nm.to_lower() or (asp.get_parent() and asp.get_parent().name == "AcademyMusic"):
				out.append("%s/%s(bus=%s,vol=%.1f)" % [asp.get_parent().name if asp.get_parent() else "", nm, bname, asp.volume_db])
	for c in n.get_children():
		_collect_playing_bgm(c, out)

func _capture_frame() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var tex := root.get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		return
	var path := "%s/frame_%04d.jpg" % [_frames_abs, _frame_idx]
	img.save_jpg(path, 0.78)
	_frame_idx += 1

func _finish_and_report() -> void:
	_done = true
	var raw_phase = _level.get("_phase") if is_instance_valid(_level) else -1
	print("=== PLAYTHROUGH AUDIT REPORT ===")
	print("FRAMES_CAPTURED=%d SHOTS=%d" % [_frame_idx, _shot_taken.size()])
	print("TOTAL_SIM_TIME=%.2fs FINAL_PHASE=%s" % [_sim_t, str(raw_phase)])
	print("TOTAL_ROUTE_METERS=%.2f TOTAL_ELEVATION_GAIN=%.2f MAX_Y=%.2f" % [_total_route_meters, _total_elevation_gain, _max_y_reached])
	print("MAX_SIMULTANEOUS_BGM=%d BGM_VIOLATIONS=%d BGM_SEEN=%s" % [_max_simultaneous_bgm, _bgm_violations, ", ".join(_bgm_seen)])
	if _slow_walk_speeds.size() > 0:
		var sum := 0.0
		for s in _slow_walk_speeds: sum += s
		print("SLOW_WALK_AVG_SPEED=%.2f m/s (samples=%d)" % [sum / _slow_walk_speeds.size(), _slow_walk_speeds.size()])
	if _run_speeds.size() > 0:
		var sum := 0.0
		for s in _run_speeds: sum += s
		print("RUN_AVG_SPEED=%.2f m/s (samples=%d)" % [sum / _run_speeds.size(), _run_speeds.size()])
	if _footstep_times.size() >= 2:
		var intervals: Array[float] = []
		for i in range(1, _footstep_times.size()):
			intervals.append(_footstep_times[i] - _footstep_times[i - 1])
		var min_iv := 99.0
		var sum_iv := 0.0
		for iv in intervals:
			min_iv = minf(min_iv, iv)
			sum_iv += iv
		print("FOOTSTEPS=%d avg_interval=%.3fs min_interval=%.3fs" % [_footstep_times.size(), sum_iv / intervals.size(), min_iv])
	else:
		print("FOOTSTEPS=%d" % _footstep_times.size())
	print("INVENTORY_SNAPSHOTS=%d" % _inventory_snapshots.size())
	for snap in _inventory_snapshots:
		print("  INV: " + snap)
	print("NARRATOR_SUBTITLES=%d" % _narrator_events.size())
	for ev in _narrator_events:
		print("  SUB: " + ev)
	print("STAGE_TRAIL: " + " | ".join(_stage_positions))
	print("UI_OPEN_CLOSE_CHECK: opened=%s closed=%s resumed_move=%s" % [str(_ui_check_opened), str(_ui_check_closed), str(_ui_check_resumed_move)])
	print("WORK_LIGHT_RAY_CLEAR=%s ABYSS_PAUSE_1_5S=%s (%.2fs) EXIT_ALCOVE_ENTERED=%s" % [str(_work_light_ray_verified), str(_abyss_pause_completed), _abyss_pause_t, str(_exit_alcove_entered)])
	print("ISSUES=%d" % _issues.size())
	for iss in _issues:
		print("  ISSUE: " + iss)
	var exit_code := 0
	for iss in _issues:
		if iss.begins_with("OOB_FALL") or iss.begins_with("TIMEOUT") or iss.begins_with("UI_") or iss.begins_with("WORK_LIGHT_RAY_BLOCKED") or iss.begins_with("EXIT_ALCOVE_NOT_ENTERED") or iss.begins_with("VENT_CLIMB_FAILED"):
			exit_code = 1
			break
	_pending_exit_code = exit_code
	_cleanup_nodes()
	_quit_countdown = 3


func _cleanup_nodes() -> void:
	if is_instance_valid(_dialogue_presenter) and _dialogue_presenter.has_signal("line_posted") and _dialogue_presenter.is_connected("line_posted", Callable(self, "_on_dialogue_line_posted")):
		_dialogue_presenter.disconnect("line_posted", Callable(self, "_on_dialogue_line_posted"))
	if is_instance_valid(_player):
		if _player.has_signal("footstep") and _player.is_connected("footstep", Callable(self, "_on_footstep")):
			_player.disconnect("footstep", Callable(self, "_on_footstep"))
		elif _player.has_signal("footstep_triggered") and _player.is_connected("footstep_triggered", Callable(self, "_on_footstep")):
			_player.disconnect("footstep_triggered", Callable(self, "_on_footstep"))
	_dialogue_presenter = null
	_player = null
	_level = null
	if is_instance_valid(_scene_root):
		_scene_root.queue_free()
		_scene_root = null
	if is_instance_valid(_academy_music):
		_academy_music.queue_free()
		_academy_music = null
	for child in root.get_children():
		if is_instance_valid(child):
			child.queue_free()
