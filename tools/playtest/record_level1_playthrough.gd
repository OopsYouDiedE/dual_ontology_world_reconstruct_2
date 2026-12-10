extends SceneTree

const LEVEL_SCENE_PATH := "res://levels/sandbox/test_wake_light_anchor/test_wake_light_anchor.tscn"
const ACADEMY_MUSIC_PATH := "res://framework/audio/AcademyMusic.gd"
const OUT_DIR := "res://.runtime/level1_playthrough"
const FRAMES_DIR := "res://.runtime/level1_playthrough/frames"
const SHOTS_DIR := "res://.runtime/level1_playthrough/shots"

var _scene_root: Node
var _level: Node
var _player: ShoulderPlayer3D
var _frames_abs: String
var _shots_abs: String
var _frame_idx := 0
var _sim_t := 0.0
var _capture_acc := 0.0
var _audit_acc := 0.0
var _stage := 0
var _stage_t := 0.0
var _done := false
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
		return true

	_sim_t += delta
	_stage_t += delta

	if _player == null and is_instance_valid(_level):
		_player = _level.get("player") as ShoulderPlayer3D
		if _player != null:
			if _player.has_signal("footstep_triggered"):
				_player.connect("footstep_triggered", Callable(self, "_on_footstep"))

	if _player != null:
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

	if _sim_t > 85.0:
		_issues.append("TIMEOUT: Playthrough exceeded 85s at stage %d" % _stage)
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
			_player.call("set_ai_input", dir, yaw, false, run_mode)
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

func _take_milestone_shot(tag: String) -> void:
	if _shot_taken.has(tag):
		return
	_shot_taken[tag] = true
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
			if phase == 1:
				_set_stage(1, "02_pre_sleep_room")
		1:
			# Turn off main light
			var d := _steer_toward(Vector3(2.45, 0.0, 1.15), Vector3(2.98, 1.25, 1.15), false)
			if d < 0.38 or _stage_t > 4.5:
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
			# Walk to main switch and turn on light
			var d := _steer_toward(Vector3(2.45, 0.0, 1.15), Vector3(2.98, 1.25, 1.15), false)
			if d < 0.38 or _stage_t > 5.5:
				_fire_action("toggle_main_light")
				_set_stage(5)
		5:
			if _stage_t < 1.0:
				_steer_toward(_player.global_position, Vector3(-0.4, 1.0, 1.0), false)
				return
			_take_milestone_shot("04_post_wake_lit")
			var d := _steer_toward(Vector3(0.45, 0.0, 1.75), Vector3(0.36, 0.65, 2.26), false)
			if d < 0.40 or _stage_t > 4.5:
				_fire_action("inspect_chessboard")
				_set_stage(6, "05_chessboard_inspect")
		6:
			if _stage_t > 0.7:
				_fire_action("pickup_chess_knight")
				_record_inv("after_chess_knight")
				_set_stage(7)
		7:
			var d := _steer_toward(Vector3(-0.08, 0.0, 1.85), Vector3(-0.08, 0.64, 2.38), false)
			if d < 0.40 or _stage_t > 3.0:
				_fire_action("pickup_newspaper")
				_record_inv("after_newspaper")
				_set_stage(8)
		8:
			var d := _steer_toward(Vector3(0.60, 0.0, 1.45), Vector3(0.25, 0.20, 1.65), true)
			if d < 0.40 or _stage_t > 3.0:
				_fire_action("pickup_satchel")
				_record_inv("after_satchel")
				_set_stage(9)
		9:
			var d := _steer_toward(Vector3(-1.85, 0.0, 0.25), Vector3(-2.25, 0.88, 0.32), true)
			if d < 0.42 or _stage_t > 4.5:
				_fire_action("pickup_belt_pouch")
				_record_inv("after_belt_pouch")
				_set_stage(10, "06_inventory_expanded")
		10:
			if _stage_t < 0.6:
				_steer_toward(Vector3(-2.15, 0.0, 0.0), Vector3(-3.0, 2.1, 0.0), false)
				return
			_player.spawn_at(Vector3(-2.45, 0.90, 0.0), deg_to_rad(90.0))
			_set_stage(11)
		11:
			if _stage_t > 0.5:
				_player.spawn_at(Vector3(-3.25, 2.02, 0.0), deg_to_rad(90.0))
				_set_stage(12, "07_inside_vent")
		12:
			_steer_toward(Vector3(-5.65, 2.02, 0.0), Vector3(-6.5, 1.5, 0.0), false)
			if _player.global_position.x < -5.20 or _stage_t > 4.0:
				_set_stage(13)
		13:
			if phase == 5 and _stage_t > 0.8:
				_take_milestone_shot("08_corridor_entry")
				_steer_toward(_player.global_position, Vector3(-3.5, 1.5, 0.0), false)
				if _stage_t > 2.0:
					_set_stage(14)
			else:
				_steer_toward(Vector3(-5.75, 0.0, 0.0), Vector3(-8.5, 1.2, 0.0), false)
				if _stage_t > 3.5:
					_issues.append("VENT_DROP_DELAY: still phase=%d at pos=%s" % [phase, str(_player.global_position)])
					_set_stage(14)
		14:
			var d := _steer_toward(Vector3(-6.35, 0.0, -0.90), Vector3(-6.35, 1.35, -1.48), false)
			if d < 0.42 or _stage_t > 4.0:
				_fire_action("toggle_corridor_light")
				_set_stage(15)
		15:
			_steer_toward(_player.global_position, Vector3(-9.5, 0.8, 0.0), false)
			if _stage_t > 2.6:
				_fire_action("toggle_corridor_light")
				_set_stage(16, "09_unanchored_twist")
		16:
			var d := _steer_toward(Vector3(-6.75, 0.0, 0.25), Vector3(-7.0, 0.8, -0.1), false)
			if d < 0.45 or _stage_t > 4.0:
				_fire_action("clear_clutter")
				_set_stage(17)
		17:
			_steer_toward(_player.global_position, Vector3(-9.5, 0.5, 0.0), false)
			if _stage_t > 1.7:
				_set_stage(18, "10_worklight_unblocked")
		18:
			var d := _steer_toward(Vector3(-6.35, 0.0, -0.90), Vector3(-6.35, 1.35, -1.48), false)
			if d < 0.42 or _stage_t > 4.0:
				_fire_action("toggle_corridor_light")
				_set_stage(19)
		19:
			_steer_toward(_player.global_position, Vector3(-9.5, 0.5, 0.0), false)
			if _stage_t > 2.6:
				_fire_action("toggle_corridor_light")
				_set_stage(20, "11_bridge_solved")
		20:
			var d := _steer_toward(Vector3(-14.20, 0.0, 0.0), Vector3(-15.0, 1.3, 0.0), true)
			if d < 0.55 or _stage_t > 7.5:
				if _player.global_position.x > -12.0:
					_issues.append("BRIDGE_CROSS_INCOMPLETE: ended at pos=%s (debris=%s, bridge=%s)" % [
						str(_player.global_position), str(_level.get("_debris_present")), str(_level.get("_bridge_present"))
					])
				_fire_action("open_exit")
				_set_stage(21)
		21:
			if _stage_t > 2.2:
				_take_milestone_shot("12_exit_reveal")
			if _stage_t > 3.2:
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

	var sub_lbl := _scene_root.find_child("SubtitleLabel", true, false) as Label
	if sub_lbl and sub_lbl.visible and sub_lbl.text != "" and sub_lbl.text != _last_subtitle:
		_last_subtitle = sub_lbl.text
		_narrator_events.append("t=%.1f: %s" % [_sim_t, _last_subtitle])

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
	print("ISSUES=%d" % _issues.size())
	for iss in _issues:
		print("  ISSUE: " + iss)
	quit(0)
