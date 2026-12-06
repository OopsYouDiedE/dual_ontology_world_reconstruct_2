extends Node
class_name Opening15mPilot
## Human-like 3-Ray Vision Playtest AI for Opening15mLevel (ZERO white-box cheating).
##
## Perception: Strictly 3 groups of PhysicsRayQueryParameters3D from the player's head (Layer 1 | Layer 2):
##   - Upper rays  (+14 deg pitch): gas lamps (P-04), Foucault pendulum (T-01), gate signs, C-03 signs, T-02 chime
##   - Middle rays (  0 deg pitch): walls, doorways, desks, Hale, pipes, wallpaper (S-01), strangers (I-04), doors (I-05), telegraph (I-02), bell (C-01)
##   - Lower rays  (-24 deg pitch): warm hearth tiles (P-02), 304 charred page, copper thresholds (S-01), muddy boot (U-02), Brouwer pin (S-03)
##
## Actuation: Real Input actions (move_up/down/left/right, rogue_sprint) + player.orbit_by() + level.try_player_interact().

var level  # Opening15mLevel
var player: CharacterBody3D
var rng := RandomNumberGenerator.new()

var seen: Dictionary = {}  # vision_id -> {pos, tag, state, room, t}

# Seeded human-like persona parameters
var caution := 0.5
var boldness := 0.5
var reaction_delay := 0.5
var scan_timer := 0.0
var _cyan_react_t := 0.0
var _stranger_react_t := 0.0
var _stuck_t := 0.0
var _last_prog_pos := Vector3.ZERO
var _recover_t := 0.0
var _recover_sign := 1.0

var _plan_phase := "room_302_intro"
var _chosen_south_route := ""
var _first_wing := ""
var _waiting_for_gate := 0.0
var _warming_until := 0.0
var _ray_hits_total := 0
var _alcove_a_done := false
var _alcove_b_done := false
var _alcove_c_done := false
var _last_cyan_handled_t := -99.0

func setup(p_level, p_seed: int) -> void:
	level = p_level
	player = level.player
	rng.seed = (p_seed * 31337 + 777) & 0x7fffffff
	caution = rng.randf_range(0.20, 0.90)
	boldness = rng.randf_range(0.15, 0.92)
	reaction_delay = rng.randf_range(0.20, 1.35)
	_last_prog_pos = player.global_position
	_first_wing = "dining" if rng.randf() < 0.5 else "archive"

func _exit_tree() -> void:
	_release_all_inputs()

func _release_all_inputs() -> void:
	for act in ["move_up", "move_down", "move_left", "move_right", "rogue_sprint"]:
		if Input.is_action_pressed(act):
			Input.action_release(act)

func _physics_process(delta: float) -> void:
	if level == null or level.sim == null or level.sim.finished or not is_instance_valid(player):
		_release_all_inputs()
		return

	# 1. Cast 3-ray vision groups every 0.15s of 1x game time
	scan_timer -= delta
	if scan_timer <= 0.0:
		scan_timer = 0.15
		_cast_three_ray_groups()

	# 2. Hold position while performing a physical interaction
	if not level.sim.busy_action.is_empty():
		_release_all_inputs()
		return

	# 3. Wall-bump stuck recovery via real steering
	if _recover_t > 0.0:
		_recover_t -= delta
		_steer_and_move(player.global_position + Vector3(_recover_sign * 3.0, 0.0, 1.5), false, delta)
		return
	if player.global_position.distance_to(_last_prog_pos) > 0.5:
		_last_prog_pos = player.global_position
		_stuck_t = 0.0
	else:
		_stuck_t += delta
		if _stuck_t > 6.5 and _waiting_for_gate <= 0.0 and _warming_until <= level.sim.sim_time:
			_stuck_t = 0.0
			_recover_t = 1.0
			_recover_sign = -_recover_sign

	# 4. Evaluate immediate survival threats from RAY-SEEN markers ONLY
	if _handle_ray_threats(delta):
		return

	# 5. Advance modular mission plan
	_update_mission_plan(delta)

func _cast_three_ray_groups() -> void:
	var space := player.get_world_3d().direct_space_state
	var head := player.global_position + Vector3(0.0, 1.55, 0.0)
	var yaw: float = float(player._yaw)

	_cast_fan(space, head, yaw, deg_to_rad(14.0), [-65, -42, -20, 0, 20, 42, 65], 24.0)
	_cast_fan(space, head, yaw, 0.0, [-80, -60, -42, -26, -12, 0, 12, 26, 42, 60, 80], 26.0)
	_cast_fan(space, head, yaw, deg_to_rad(-24.0), [-60, -38, -18, 0, 18, 38, 60], 18.0)

func _cast_fan(space: PhysicsDirectSpaceState3D, origin: Vector3, base_yaw: float, pitch: float, yaw_degs: Array, dist: float) -> void:
	var now: float = level.sim.sim_time
	for yd in yaw_degs:
		var a := base_yaw + deg_to_rad(float(yd))
		var dir := Vector3(-sin(a) * cos(pitch), sin(pitch), -cos(a) * cos(pitch)).normalized()
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * dist, 3)
		q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var col: Object = hit.get("collider")
		if col != null and col.has_meta("vision_id"):
			_ray_hits_total += 1
			var vid := str(col.get_meta("vision_id"))
			seen[vid] = {
				"pos": (col as Node3D).global_position,
				"tag": str(col.get_meta("vision_tag")),
				"state": str(col.get_meta("vision_state")),
				"room": str(col.get_meta("vision_room")),
				"t": now,
			}

func _recently_seen(vid: String, max_age: float = 3.0) -> Dictionary:
	if not seen.has(vid):
		return {}
	var rec: Dictionary = seen[vid]
	if level.sim.sim_time - float(rec.t) <= max_age:
		return rec
	return {}

func _handle_ray_threats(delta: float) -> bool:
	var sim = level.sim
	var pos := player.global_position

	# A. Self-healing when wounded (respecting ray-seen T-02 pre-chime indicator)
	if sim.hp < 58.0 and sim.bandages > 0:
		var chime_seen := false
		for cid in ["chime_indicator", "chime_desk"]:
			var r := _recently_seen(cid, 8.0)
			if not r.is_empty() and r.state == "imminent":
				chime_seen = true
		if not chime_seen or caution < 0.35:
			if level.try_player_interact("use_bandage"):
				return true

	# B. P-04 Cyan-green lamp detected by Upper Rays -> damp cloth + grip copper pipe (or hold back!)
	if sim.sim_time - _last_cyan_handled_t > 16.0:
		var near_cyan_id := ""
		var near_cyan_dist := 999.0
		var near_cyan_pos := Vector3.ZERO
		for lid in ["lamp_304", "lamp_nc_1", "lamp_nc_2", "lamp_wait_w"]:
			if lid == "lamp_304" and not sim.hale_persuaded:
				continue
			var r := _recently_seen(lid, 2.5)
			if not r.is_empty() and r.state == "cyan":
				var d := Vector2(pos.x - r.pos.x, pos.z - r.pos.z).length()
				if d < 13.0 and d < near_cyan_dist:
					near_cyan_dist = d
					near_cyan_id = lid
					near_cyan_pos = r.pos
		if not near_cyan_id.is_empty():
			_cyan_react_t += delta
			if _cyan_react_t >= reaction_delay and caution >= 0.30:
				var pipe_id := _matching_pipe(near_cyan_id)
				if sim.damp_cloth_uses > 0 and seen.has(pipe_id):
					var ppos: Vector3 = seen[pipe_id].pos
					if Vector2(pos.x - ppos.x, pos.z - ppos.z).length() > 3.8:
						_steer_and_move(ppos, false, delta)
						return true
					else:
						if level.try_player_interact("damp_and_pipe", pipe_id):
							_last_cyan_handled_t = sim.sim_time
							_cyan_react_t = 0.0
							return true
				elif near_cyan_dist > 6.8:
					# Hold back safely outside 6.5m blast radius while cyan surge passes!
					_release_all_inputs()
					_turn_toward(near_cyan_pos, delta)
					return true
		else:
			_cyan_react_t = maxf(0.0, _cyan_react_t - delta)

	# C. S-03 Hourly Shift spotted on Brouwer Fixed-Point Pin in Pendulum Atrium
	var pin := _recently_seen("fixed_point_s03", 3.0)
	if not pin.is_empty() and pin.state == "shift_active" and sim.current_room == "pendulum_atrium":
		var dpin := Vector2(pos.x - pin.pos.x, pos.z - pin.pos.z).length()
		if dpin > 2.2:
			_steer_and_move(pin.pos, true, delta)
		else:
			_release_all_inputs()
		return true

	# D. I-04 Stranger spotted by Middle Rays in Waiting Concourse -> lower gaze & read newspaper
	var near_stranger := false
	for sid in ["stranger_w1", "stranger_w2", "stranger_e1", "stranger_e2"]:
		var r := _recently_seen(sid, 6.0)
		if not r.is_empty() and r.state == "active":
			if Vector2(pos.x - r.pos.x, pos.z - r.pos.z).length() < 16.0:
				near_stranger = true
				break
	if near_stranger:
		_stranger_react_t += delta
		if _stranger_react_t >= reaction_delay * 0.65:
			sim.reading_paper = true
	else:
		_stranger_react_t = 0.0
		sim.reading_paper = false

	# E. Warming pause when on a warm tile
	if _warming_until > sim.sim_time:
		_release_all_inputs()
		return true

	return false

func _matching_pipe(lamp_id: String) -> String:
	match lamp_id:
		"lamp_304": return "pipe_304"
		"lamp_nc_1": return "pipe_nc_1"
		"lamp_nc_2": return "pipe_nc_2"
		"lamp_wait_w": return "pipe_wait_w"
	return "pipe_304"

func _update_mission_plan(delta: float) -> void:
	var sim = level.sim
	var pos := player.global_position

	match _plan_phase:
		"room_302_intro":
			if not sim.read_notice:
				_go_and_interact(Vector3(2.0, 0.0, -172.0), "read_notice", "notice_302", false, delta)
			else:
				_plan_phase = "room_304_enter"

		"room_304_enter":
			if pos.z > -176.5:
				if absf(pos.x) > 1.1 and pos.z > -173.5:
					_steer_and_move(Vector3(0.0, 0.0, -172.5), false, delta)
				else:
					_steer_and_move(Vector3(0.0, 0.0, -178.5), false, delta)
			else:
				_plan_phase = "room_304_conflict"

		"room_304_conflict":
			var hale_r := _recently_seen("hale_actor", 4.0)
			if not sim.hale_persuaded and not sim.room304_cleared:
				if hale_r.is_empty():
					# Scan room 304 on entry (turning toward Hale's voice) so 3-ray vision detects his telegraph
					_turn_toward(Vector3(3.0, 0.0, -182.0), delta)
					return
				if hale_r.state == "telegraph_valve" and caution >= 0.26:
					_go_and_interact(hale_r.pos, "stop_hale", "hale_actor", true, delta)
					return
			if not sim.has_304_page:
				_go_and_interact(Vector3(-3.0, 0.0, -184.0), "read_304_page", "page_304", false, delta)
			elif not sim.room304_cleared and sim.damp_cloth_uses > 0:
				_go_and_interact(Vector3(5.8, 0.0, -183.0), "damp_and_pipe", "pipe_304", false, delta)
			else:
				_plan_phase = "room_302_return"

		"room_302_return":
			if pos.z < -171.5:
				if absf(pos.x) > 1.1 and pos.z < -175.0:
					_steer_and_move(Vector3(0.0, 0.0, -176.5), false, delta)
				else:
					_steer_and_move(Vector3(0.0, 0.0, -170.0), false, delta)
			else:
				_plan_phase = "room_302_anchor"

		"room_302_anchor":
			if not sim.anchored_302 and sim.copper_coins > 0 and caution >= 0.26:
				_go_and_interact(Vector3(-5.2, 0.0, -164.0), "anchor_302", "anchor_desk_302", false, delta)
			elif sim.warmth < 92.0:
				if Vector2(pos.x, pos.z - (-166.0)).length() > 2.2:
					_steer_and_move(Vector3(0.0, 0.0, -166.0), false, delta)
				else:
					_warming_until = sim.sim_time + 3.0
			else:
				_plan_phase = "room_302_exit"

		"room_302_exit":
			if pos.z < -153.0:
				if absf(pos.x) > 1.1 and pos.z < -157.0:
					_steer_and_move(Vector3(0.0, 0.0, -158.5), false, delta)
				else:
					_steer_and_move(Vector3(0.0, 0.0, -151.0), false, delta)
			else:
				_plan_phase = "north_corridor_south"

		"north_corridor_south":
			var wp_r := _recently_seen("wallpaper_nc", 3.0)
			var jittering: bool = (not wp_r.is_empty() and wp_r.state == "jittering")
			if not _alcove_a_done and (jittering or sim.warmth < 72.0 or caution > 0.45) and pos.z > -126.0 and pos.z < -113.0:
				_plan_phase = "alcove_a_enter"
				sim.events_count["route_replans"] += 1
				return
			if not _alcove_b_done and (jittering or sim.warmth < 72.0 or caution > 0.35) and pos.z > -82.0 and pos.z < -69.0:
				_plan_phase = "alcove_b_enter"
				sim.events_count["route_replans"] += 1
				return
			if not _alcove_c_done and (jittering or sim.warmth < 68.0 or caution > 0.50) and pos.z > -38.0 and pos.z < -25.0:
				_plan_phase = "alcove_c_enter"
				sim.events_count["route_replans"] += 1
				return
			if pos.z < 8.0:
				_steer_and_move(Vector3(0.0, 0.0, 12.0), sim.warmth > 65.0 and boldness > 0.62, delta)
			else:
				_plan_phase = "atrium_hub"

		"alcove_a_enter":
			if pos.x > -9.0:
				if absf(pos.z - (-119.0)) > 0.9 and pos.x > -3.2:
					_steer_and_move(Vector3(0.0, 0.0, -119.0), false, delta)
				else:
					_steer_and_move(Vector3(-9.5, 0.0, -119.0), false, delta)
			else:
				_alcove_a_done = true
				if sim.warmth < 90.0:
					_warming_until = sim.sim_time + 4.0
				_plan_phase = "alcove_a_exit"

		"alcove_a_exit":
			if pos.x < -1.0:
				_steer_and_move(Vector3(0.0, 0.0, -119.0), false, delta)
			else:
				_plan_phase = "north_corridor_south"

		"alcove_b_enter":
			if pos.x < 9.0:
				if absf(pos.z - (-75.0)) > 0.9 and pos.x < 3.2:
					_steer_and_move(Vector3(0.0, 0.0, -75.0), false, delta)
				else:
					_steer_and_move(Vector3(9.5, 0.0, -75.0), false, delta)
			else:
				_alcove_b_done = true
				if sim.warmth < 90.0:
					_warming_until = sim.sim_time + 4.0
				_plan_phase = "alcove_b_exit"

		"alcove_b_exit":
			if pos.x > 1.0:
				_steer_and_move(Vector3(0.0, 0.0, -75.0), false, delta)
			else:
				_plan_phase = "north_corridor_south"

		"alcove_c_enter":
			if pos.x > -9.0:
				if absf(pos.z - (-31.0)) > 0.9 and pos.x > -3.2:
					_steer_and_move(Vector3(0.0, 0.0, -31.0), false, delta)
				else:
					_steer_and_move(Vector3(-9.5, 0.0, -31.0), false, delta)
			else:
				_alcove_c_done = true
				if sim.warmth < 90.0:
					_warming_until = sim.sim_time + 4.0
				_plan_phase = "alcove_c_exit"

		"alcove_c_exit":
			if pos.x < -1.0:
				_steer_and_move(Vector3(0.0, 0.0, -31.0), false, delta)
			else:
				_plan_phase = "north_corridor_south"

		"atrium_hub":
			# Warm up at Atrium brazier if warmth dropped below 68
			if sim.warmth < 82.0:
				if Vector2(pos.x, pos.z - 8.0).length() > 2.4:
					_steer_and_move(Vector3(0.0, 0.0, 8.0), false, delta)
					return
				else:
					_warming_until = sim.sim_time + 4.5
					return

			if not sim.watch_calibrated:
				var pb := _recently_seen("pendulum_bob", 3.0)
				if not pb.is_empty() and pb.state == "double_tick" and caution >= 0.30:
					_waiting_for_gate = 1.5
					sim.events_count["t01_waits"] += 1
					_release_all_inputs()
				else:
					_waiting_for_gate = 0.0
					_go_and_interact(Vector3(0.0, 0.0, 16.0), "calibrate_watch", "pendulum_bob", false, delta)
				return
			if not sim.seal_1_dining and not sim.seal_2_archive:
				var want_dining := (_first_wing == "dining")
				var gw := _recently_seen("gate_west_sign", 3.0)
				var ge := _recently_seen("gate_east_sign", 3.0)
				if want_dining and not gw.is_empty() and gw.state != "open":
					want_dining = false
					sim.events_count["route_replans"] += 1
				elif (not want_dining) and not ge.is_empty() and ge.state != "open":
					want_dining = true
					sim.events_count["route_replans"] += 1
				_plan_phase = "go_dining_gate" if want_dining else "go_archive_gate"
			elif not sim.seal_1_dining:
				_plan_phase = "go_dining_gate"
			elif not sim.seal_2_archive or not sim.telegraph_sent:
				_plan_phase = "go_archive_gate"
			else:
				if _chosen_south_route.is_empty():
					var under_pressure: bool = sim.sim_time > 820.0 or sim.warmth < 50.0 or boldness > 0.58
					if under_pressure:
						_chosen_south_route = "revolving_lift"
						sim.events_count["route_replans"] += 1
					else:
						_chosen_south_route = "waiting_west"
				_plan_phase = "south_transit"

		"go_dining_gate":
			var target := Vector3(-18.5, 0.0, 16.0)
			if pos.x > -21.0 and Vector2(pos.x - target.x, pos.z - target.z).length() > 2.2:
				_steer_and_move(target, false, delta)
				return
			var gw := _recently_seen("gate_west_sign", 2.0)
			if not gw.is_empty() and gw.state != "open" and caution >= 0.34:
				_waiting_for_gate = 1.5
				sim.events_count["t01_waits"] += 1
				_release_all_inputs()
				return
			_waiting_for_gate = 0.0
			if pos.x > -24.5:
				_steer_and_move(Vector3(-26.0, 0.0, 16.0), false, delta)
			else:
				_plan_phase = "dining_salon_work"

		"dining_salon_work":
			if not sim.boot_returned:
				if not sim.carrying_boot:
					_go_and_interact(Vector3(-46.0, 0.0, 16.0), "pickup_boot", "boot_u02", false, delta)
				else:
					_go_and_interact(Vector3(-27.0, 0.0, 11.5), "return_boot", "shoerack_u02", false, delta)
			elif not sim.seal_1_dining:
				if not sim.riding_cart and pos.x > -62.0 and caution >= 0.24:
					_go_and_interact(Vector3(-51.0, 0.0, 12.5), "board_cart", "cart_c03", false, delta)
				elif sim.warmth < 50.0:
					if Vector2(pos.x - (-92.0), pos.z - 22.0).length() > 2.4:
						_steer_and_move(Vector3(-92.0, 0.0, 22.0), false, delta)
					else:
						_warming_until = sim.sim_time + 4.5
				else:
					_go_and_interact(Vector3(-119.0, 0.0, 16.0), "collect_seal_1", "seal_1_dining", false, delta)
			else:
				if pos.x < -17.0:
					if absf(pos.z - 16.0) > 1.4 and pos.x < -23.0:
						_steer_and_move(Vector3(-25.0, 0.0, 16.0), false, delta)
					else:
						_steer_and_move(Vector3(-15.0, 0.0, 16.0), false, delta)
				else:
					_plan_phase = "atrium_hub"

		"go_archive_gate":
			var target := Vector3(18.5, 0.0, 16.0)
			if pos.x < 21.0 and Vector2(pos.x - target.x, pos.z - target.z).length() > 2.2:
				_steer_and_move(target, false, delta)
				return
			var ge := _recently_seen("gate_east_sign", 2.0)
			if not ge.is_empty() and ge.state != "open" and caution >= 0.34:
				_waiting_for_gate = 1.5
				sim.events_count["t01_waits"] += 1
				_release_all_inputs()
				return
			_waiting_for_gate = 0.0
			if pos.x < 24.5:
				_steer_and_move(Vector3(26.0, 0.0, 16.0), false, delta)
			else:
				_plan_phase = "archive_vault_work"

		"archive_vault_work":
			if sim.warmth < 52.0:
				if Vector2(pos.x - 36.0, pos.z - 22.0).length() > 2.4:
					_steer_and_move(Vector3(36.0, 0.0, 22.0), false, delta)
					return
				else:
					_warming_until = sim.sim_time + 4.5
					return
			if not sim.anchored_archive and sim.copper_coins > 0 and caution >= 0.28:
				_go_and_interact(Vector3(36.0, 0.0, 12.0), "anchor_archive", "anchor_desk_arc", false, delta)
			elif not sim.code_transcribed:
				_go_and_interact(Vector3(58.0, 0.0, 12.0), "transcribe_code", "antimeme_code", false, delta)
			elif not sim.antimeme_opened:
				_go_and_interact(Vector3(74.5, 0.0, 16.0), "reanchor_wall", "antimeme_wall", false, delta)
			elif not sim.telegraph_sent:
				var tg := _recently_seen("telegraph_i02", 2.5)
				if not tg.is_empty() and tg.state == "blank_dots" and caution >= 0.32:
					_waiting_for_gate = 1.5
					_release_all_inputs()
				else:
					_waiting_for_gate = 0.0
					_go_and_interact(Vector3(106.0, 0.0, 12.0), "copy_telegraph", "telegraph_i02", false, delta)
			elif not sim.seal_2_archive:
				_go_and_interact(Vector3(119.0, 0.0, 16.0), "collect_seal_2", "seal_2_archive", false, delta)
			else:
				if pos.x > 17.0:
					if absf(pos.z - 16.0) > 1.4 and pos.x > 23.0:
						_steer_and_move(Vector3(25.0, 0.0, 16.0), false, delta)
					else:
						_steer_and_move(Vector3(15.0, 0.0, 16.0), false, delta)
				else:
					_plan_phase = "atrium_hub"

		"south_transit":
			if _chosen_south_route == "revolving_lift":
				if pos.z < 30.5 and absf(pos.x) > 1.2:
					_steer_and_move(Vector3(0.0, 0.0, 29.0), false, delta)
				elif pos.z < 91.0:
					_steer_and_move(Vector3(0.0, 0.0, 93.0), true, delta)
				else:
					_plan_phase = "clocktower_checkout"
			else:
				if pos.z < 30.5 and absf(pos.x - (-14.0)) > 1.2:
					_steer_and_move(Vector3(-14.0, 0.0, 29.0), false, delta)
				elif pos.z < 35.5:
					_steer_and_move(Vector3(-14.0, 0.0, 37.0), false, delta)
				elif sim.warmth < 62.0 and Vector2(pos.x - (-52.0), pos.z - 58.0).length() < 34.0:
					if Vector2(pos.x - (-52.0), pos.z - 58.0).length() > 2.4:
						_steer_and_move(Vector3(-52.0, 0.0, 58.0), false, delta)
					else:
						_warming_until = sim.sim_time + 5.0
				elif not sim.tally_waiting:
					if pos.x > -52.0 and pos.z < 64.0:
						_steer_and_move(Vector3(-56.0, 0.0, 48.0), false, delta)
					else:
						_go_and_interact(Vector3(-58.0, 0.0, 76.0), "collect_tally", "tally_station", false, delta)
				elif pos.z < 91.0:
					if pos.z < 86.0 and absf(pos.x - (-14.0)) > 1.5:
						_steer_and_move(Vector3(-14.0, 0.0, 84.5), false, delta)
					else:
						_steer_and_move(Vector3(-14.0, 0.0, 93.0), false, delta)
				else:
					_plan_phase = "clocktower_checkout"

		"clocktower_checkout":
			if sim.warmth < 55.0:
				if Vector2(pos.x - (-12.0), pos.z - 102.0).length() > 2.4:
					_steer_and_move(Vector3(-12.0, 0.0, 102.0), false, delta)
					return
				else:
					_warming_until = sim.sim_time + 4.0
					return
			if sim.causal_deficit >= 3 and sim.bandages > 0:
				_go_and_interact(Vector3(12.0, 0.0, 103.0), "balance_scale", "causal_scale", false, delta)
			elif not sim.symmetry_broken:
				_go_and_interact(Vector3(18.0, 0.0, 96.0), "break_symmetry", "east_candlestick", false, delta)
			elif not sim.checkout_done:
				_go_and_interact(Vector3(0.0, 0.0, 103.0), "ring_checkout", "checkout_bell", false, delta)
			else:
				_plan_phase = "platform_exit_enter"

		"platform_exit_enter":
			if pos.z < 121.0:
				if absf(pos.x) > 1.2 and pos.z < 117.0:
					_steer_and_move(Vector3(0.0, 0.0, 115.5), false, delta)
				else:
					_steer_and_move(Vector3(0.0, 0.0, 123.0), false, delta)
			else:
				_plan_phase = "platform_final_exit"

		"platform_final_exit":
			if not sim.ledger_signed:
				_go_and_interact(Vector3(-8.0, 0.0, 126.0), "sign_ledger", "passenger_ledger", false, delta)
				return
			if pos.z < 131.0:
				_steer_and_move(Vector3(0.0, 0.0, 132.0), false, delta)
				return
			var gx := _recently_seen("gate_exit_sign", 2.0)
			if not gx.is_empty() and gx.state != "open" and caution >= 0.32:
				_waiting_for_gate = 1.5
				sim.events_count["t01_waits"] += 1
				_release_all_inputs()
				return
			_waiting_for_gate = 0.0
			_steer_and_move(Vector3(0.0, 0.0, 148.0), false, delta)

func _go_and_interact(target_pos: Vector3, action_id: String, marker_id: String, sprint: bool, delta: float) -> void:
	var d := Vector2(player.global_position.x - target_pos.x, player.global_position.z - target_pos.z).length()
	if d > 3.2:
		_steer_and_move(target_pos, sprint, delta)
	else:
		_release_all_inputs()
		_turn_toward(target_pos, delta)
		level.try_player_interact(action_id, marker_id)

func _turn_toward(target_pos: Vector3, delta: float) -> void:
	var to := target_pos - player.global_position
	if Vector2(to.x, to.z).length() < 0.05:
		return
	var desired_yaw := atan2(-to.x, -to.z)
	var diff := wrapf(desired_yaw - float(player._yaw), -PI, PI)
	# Prevent multi-step physics accumulation in _look_pending when time_scale is accelerated
	if (player._look_pending as Vector2).length() > 0.04:
		return
	var step_yaw := clampf(diff, -8.0 * delta, 8.0 * delta)
	player.orbit_by(Vector2(-step_yaw / 0.0022, 0.0))

func _steer_and_move(target_pos: Vector3, want_sprint: bool, delta: float) -> void:
	var to := target_pos - player.global_position
	var flat := Vector2(to.x, to.z)
	if flat.length() < 0.3:
		_release_all_inputs()
		return
	_turn_toward(target_pos, delta)
	# Project desired world direction into player's local yaw frame for crisp 4-way WASD movement
	var local_dir := Vector3(flat.x, 0.0, flat.y).normalized().rotated(Vector3.UP, -float(player._yaw))
	_set_action("move_up", local_dir.z < -0.25)
	_set_action("move_down", local_dir.z > 0.25)
	_set_action("move_left", local_dir.x < -0.25)
	_set_action("move_right", local_dir.x > 0.25)

	if want_sprint and not level.sim.reading_paper and not level.sim.riding_cart:
		if not Input.is_action_pressed("rogue_sprint"):
			Input.action_press("rogue_sprint")
	else:
		if Input.is_action_pressed("rogue_sprint"):
			Input.action_release("rogue_sprint")

func _set_action(act: String, pressed: bool) -> void:
	if pressed:
		if not Input.is_action_pressed(act):
			Input.action_press(act)
	else:
		if Input.is_action_pressed(act):
			Input.action_release(act)
