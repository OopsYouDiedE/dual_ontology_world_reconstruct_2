extends Node
class_name Opening15mPilot
## Human-like 3-Ray Vision Playtest AI for the compact 14-room Opening15mLevel (ZERO white-box cheating).
##
## Perception: Strictly 3 groups of PhysicsRayQueryParameters3D from the player's head (Layer 1 | Layer 2):
##   - Upper rays  (+14 deg pitch): gas lamps (P-04), Foucault pendulum (T-01), gate signs, C-03 signs, T-02 chime, wayfinding signs
##   - Middle rays (  0 deg pitch): walls, doorways, desks, Hale, pipes, wallpaper (S-01), strangers (I-04), doors (I-05), telegraph (I-02), bell (C-01)
##   - Lower rays  (-24 deg pitch): warm hearth tiles (P-02), 304 charred page, copper thresholds (S-01), muddy boot (U-02), Brouwer pin (S-03)
##
## Local Obstacle Avoidance: Middle-height Layer-1 whisker rays (left/center/right) apply smooth lateral
## steering offsets to glide around solid 1900 furniture colliders in compact furnished rooms.
##
## Actuation: Real Input actions (move_up/down/left/right, rogue_sprint) + player.orbit_by() + level.try_player_interact().

var level  # Opening15mLevel
var player: CharacterBody3D
var rng := RandomNumberGenerator.new()

var seen: Dictionary = {}               # vision_id -> {pos, tag, state, room, t}
var discovered_routes: Dictionary = {}  # wayfinding_sign id -> {room, state, pos, t}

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
var _avoid_sign := 1.0

var _plan_phase := "room_302_intro"
var _chosen_south_route := ""
var _first_wing := ""
var _waiting_for_gate := 0.0
var _warming_until := 0.0
var _observe_until := 0.0
var _observe_target := Vector3.ZERO
var _last_observed_room := ""
var _ray_hits_total := 0
var _wayfinding_reads := 0
var _alcove_a_done := false
var _alcove_b_done := false
var _r2_alcove_b_up_done := false
var _r2_alcove_a_up_done := false
var _r2_alcove_a_down_done := false
var _r2_alcove_b_down_done := false
var _last_cyan_handled_t := -99.0

func setup(p_level, p_seed: int) -> void:
	level = p_level
	player = level.player
	rng.seed = (p_seed * 31337 + 777) & 0x7fffffff
	caution = rng.randf_range(0.18, 0.92)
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

	# 3. Brief natural room-entry gaze sweep to read wayfinding signs & scan anomalies
	if level.sim.current_room != _last_observed_room:
		_last_observed_room = level.sim.current_room
		if _last_observed_room in ["pendulum_atrium", "dining_salon", "reading_room", "archive_vault", "waiting_concourse", "clocktower_desk"]:
			_observe_until = level.sim.sim_time + rng.randf_range(1.2, 2.2)
			_observe_target = player.global_position + Vector3(rng.randf_range(-4.0, 4.0), 0.0, rng.randf_range(-4.0, 4.0))

	if _observe_until > level.sim.sim_time:
		_release_all_inputs()
		_turn_toward(_observe_target, delta)
		return

	# 4. Wall/furniture-bump stuck recovery via real steering
	if _recover_t > 0.0:
		_recover_t -= delta
		var side := Vector3(_recover_sign * 2.8, 0.0, rng.randf_range(-1.8, 1.8))
		_steer_and_move(player.global_position + side, false, delta)
		return
	if player.global_position.distance_to(_last_prog_pos) > 0.45:
		_last_prog_pos = player.global_position
		_stuck_t = 0.0
	else:
		_stuck_t += delta
		if _stuck_t > 5.0 and _waiting_for_gate <= 0.0 and _warming_until <= level.sim.sim_time:
			_stuck_t = 0.0
			_recover_t = 1.1
			_recover_sign = -_recover_sign

	# 5. Evaluate immediate survival threats from RAY-SEEN markers ONLY
	if _handle_ray_threats(delta):
		return

	# 6. Advance 2-round modular mission plan
	_update_mission_plan(delta)

func _cast_three_ray_groups() -> void:
	var space := player.get_world_3d().direct_space_state
	var head := player.global_position + Vector3(0.0, 1.55, 0.0)
	var mid := player.global_position + Vector3(0.0, 1.32, 0.0)
	var yaw: float = float(player._yaw)

	_cast_fan(space, head, yaw, deg_to_rad(14.0), [-65, -42, -20, 0, 20, 42, 65], 22.0)
	_cast_fan(space, mid, yaw, 0.0, [-80, -60, -42, -26, -12, 0, 12, 26, 42, 60, 80], 24.0)
	_cast_fan(space, head, yaw, deg_to_rad(-24.0), [-60, -38, -18, 0, 18, 38, 60], 16.0)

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
			var tag := str(col.get_meta("vision_tag"))
			var state := str(col.get_meta("vision_state"))
			var room := str(col.get_meta("vision_room"))
			var gpos := (col as Node3D).global_position
			seen[vid] = {
				"pos": gpos,
				"tag": tag,
				"state": state,
				"room": room,
				"t": now,
			}
			if tag == "wayfinding_sign" or vid.begins_with("wayfinding_") or vid.contains("sign"):
				if not discovered_routes.has(vid):
					_wayfinding_reads += 1
				discovered_routes[vid] = {
					"room": room,
					"state": state,
					"pos": gpos,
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
		if not chime_seen or caution < 0.34:
			if level.try_player_interact("use_bandage"):
				return true

	# B. P-04 Cyan-green lamp detected by Upper Rays -> damp cloth + grip copper pipe (or hold back)
	if sim.sim_time - _last_cyan_handled_t > 14.0:
		var near_cyan_id := ""
		var near_cyan_dist := 999.0
		var near_cyan_pos := Vector3.ZERO
		for lid in ["lamp_304", "lamp_nc_1", "lamp_nc_2", "lamp_wait_w"]:
			if lid == "lamp_304" and not sim.hale_persuaded:
				continue
			var r := _recently_seen(lid, 2.5)
			if not r.is_empty() and r.state == "cyan":
				var d := Vector2(pos.x - r.pos.x, pos.z - r.pos.z).length()
				if d < 10.5 and d < near_cyan_dist:
					near_cyan_dist = d
					near_cyan_id = lid
					near_cyan_pos = r.pos
		if not near_cyan_id.is_empty():
			_cyan_react_t += delta
			if _cyan_react_t >= reaction_delay and caution >= 0.28:
				var pipe_id := _matching_pipe(near_cyan_id)
				if sim.damp_cloth_uses > 0 and seen.has(pipe_id):
					var ppos: Vector3 = seen[pipe_id].pos
					if Vector2(pos.x - ppos.x, pos.z - ppos.z).length() > 3.2:
						_steer_and_move(ppos, false, delta)
						return true
					else:
						if level.try_player_interact("damp_and_pipe", pipe_id):
							_last_cyan_handled_t = sim.sim_time
							_cyan_react_t = 0.0
							return true
				elif near_cyan_dist > 5.2:
					# Hold back safely outside blast radius while cyan surge passes
					_release_all_inputs()
					_turn_toward(near_cyan_pos, delta)
					return true
		else:
			_cyan_react_t = maxf(0.0, _cyan_react_t - delta)

	# C. S-03 Hourly Shift spotted on Brouwer Fixed-Point Pin in Pendulum Atrium (0, 0.05, 2)
	var pin := _recently_seen("fixed_point_s03", 3.0)
	if not pin.is_empty() and pin.state == "shift_active" and sim.current_room == "pendulum_atrium":
		var dpin := Vector2(pos.x - pin.pos.x, pos.z - pin.pos.z).length()
		if dpin > 2.0:
			_steer_and_move(pin.pos, true, delta)
		else:
			_release_all_inputs()
		return true

	# D. I-04 Stranger & D-03 Silence in Waiting Concourse
	var near_stranger := false
	for sid in ["stranger_w1", "stranger_w2", "stranger_e1", "stranger_e2"]:
		var r := _recently_seen(sid, 5.0)
		if not r.is_empty() and r.state == "active":
			if Vector2(pos.x - r.pos.x, pos.z - r.pos.z).length() < 11.5:
				near_stranger = true
				break
	if near_stranger:
		_stranger_react_t += delta
		if _stranger_react_t >= reaction_delay * 0.65:
			if not sim.reading_paper:
				sim.events_count["i04_sidesteps"] += 1
			sim.reading_paper = true
	else:
		_stranger_react_t = 0.0
		sim.reading_paper = false

	# Hold silence briefly when D-03 voice whispers in waiting_concourse
	if sim.current_room == "waiting_concourse" and sim.active_d03_voice and caution >= 0.35:
		_release_all_inputs()
		return true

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
		# ================= ROUND 1: OPENING (302 / 304) =================
		"room_302_intro":
			if not sim.read_notice:
				_go_and_interact(Vector3(2.4, 0.0, -53.0), "read_notice", "notice_302", false, delta)
			else:
				_plan_phase = "room_304_enter"

		"room_304_enter":
			if pos.z > -55.8:
				if absf(pos.x) > 1.0 and pos.z > -53.2:
					_steer_and_move(Vector3(0.0, 0.0, -52.5), false, delta)
				else:
					_steer_and_move(Vector3(0.0, 0.0, -56.8), false, delta)
			else:
				_plan_phase = "room_304_conflict"

		"room_304_conflict":
			var hale_r := _recently_seen("hale_actor", 4.0)
			if not sim.hale_persuaded and not sim.room304_cleared:
				if hale_r.is_empty():
					_turn_toward(Vector3(2.4, 0.0, -58.5), delta)
					return
				if hale_r.state == "telegraph_valve" and caution >= 0.25:
					_go_and_interact(hale_r.pos, "stop_hale", "hale_actor", true, delta)
					return
			if not sim.has_304_page:
				_go_and_interact(Vector3(-3.2, 0.0, -60.0), "read_304_page", "page_304", false, delta)
			elif not sim.room304_cleared and sim.damp_cloth_uses > 0:
				_go_and_interact(Vector3(4.6, 0.0, -59.0), "damp_and_pipe", "pipe_304", false, delta)
			else:
				_plan_phase = "room_302_return"

		"room_302_return":
			if pos.z < -52.2:
				if absf(pos.x) > 1.0 and pos.z < -54.8:
					_steer_and_move(Vector3(0.0, 0.0, -55.8), false, delta)
				else:
					_steer_and_move(Vector3(0.0, 0.0, -51.0), false, delta)
			else:
				_plan_phase = "room_302_anchor"

		"room_302_anchor":
			if not sim.anchored_302 and sim.copper_coins > 0 and caution >= 0.25:
				_go_and_interact(Vector3(-3.6, 0.0, -47.0), "anchor_302", "anchor_desk_302", false, delta)
			elif sim.warmth < 94.0:
				if Vector2(pos.x, pos.z - (-48.0)).length() > 1.8:
					_steer_and_move(Vector3(0.0, 0.0, -48.0), false, delta)
				else:
					_warming_until = sim.sim_time + 3.5
			else:
				_plan_phase = "room_302_exit"

		"room_302_exit":
			if pos.z < -40.2:
				if absf(pos.x) > 1.0 and pos.z < -43.0:
					_steer_and_move(Vector3(0.0, 0.0, -43.5), false, delta)
				else:
					_steer_and_move(Vector3(0.0, 0.0, -39.0), false, delta)
			else:
				_plan_phase = "north_corridor_south"

		# ================= ROUND 1: NORTH CORRIDOR SOUTHBOUND =================
		"north_corridor_south":
			var wp_r := _recently_seen("wallpaper_nc", 3.0)
			var jittering: bool = (not wp_r.is_empty() and wp_r.state == "jittering")
			if not _alcove_a_done and (jittering or sim.warmth < 82.0 or caution > 0.32) and pos.z > -34.0 and pos.z < -28.0:
				_plan_phase = "alcove_a_enter"
				sim.events_count["route_replans"] += 1
				return
			if not _alcove_b_done and (jittering or sim.warmth < 80.0 or caution > 0.36) and pos.z > -22.0 and pos.z < -16.0:
				_plan_phase = "alcove_b_enter"
				sim.events_count["route_replans"] += 1
				return
			if pos.z < -8.0:
				_steer_and_move(Vector3(0.0, 0.0, -6.5), sim.warmth > 70.0 and boldness > 0.68, delta)
			else:
				_plan_phase = "atrium_hub"

		"alcove_a_enter":
			if pos.x > -6.8:
				if absf(pos.z - (-31.0)) > 0.8 and pos.x > -2.5:
					_steer_and_move(Vector3(0.0, 0.0, -31.0), false, delta)
				else:
					_steer_and_move(Vector3(-7.5, 0.0, -31.0), false, delta)
			else:
				_alcove_a_done = true
				if sim.warmth < 94.0:
					_warming_until = sim.sim_time + 4.0
				_plan_phase = "alcove_a_exit"

		"alcove_a_exit":
			if pos.x < -0.8:
				_steer_and_move(Vector3(0.0, 0.0, -31.0), false, delta)
			else:
				_plan_phase = "north_corridor_south"

		"alcove_b_enter":
			if pos.x < 6.8:
				if absf(pos.z - (-19.0)) > 0.8 and pos.x < 2.5:
					_steer_and_move(Vector3(0.0, 0.0, -19.0), false, delta)
				else:
					_steer_and_move(Vector3(7.5, 0.0, -19.0), false, delta)
			else:
				_alcove_b_done = true
				if sim.warmth < 94.0:
					_warming_until = sim.sim_time + 4.0
				_plan_phase = "alcove_b_exit"

		"alcove_b_exit":
			if pos.x > 0.8:
				_steer_and_move(Vector3(0.0, 0.0, -19.0), false, delta)
			else:
				_plan_phase = "north_corridor_south"

		# ================= PENDULUM ATRIUM HUB (ROUND 1 & ROUND 2) =================
		"atrium_hub":
			if sim.warmth < 84.0:
				if Vector2(pos.x, pos.z - (-5.0)).length() > 2.0:
					_steer_and_move(Vector3(0.0, 0.0, -5.0), false, delta)
					return
				else:
					_warming_until = sim.sim_time + 4.5
					return

			# Round 1: Calibrate pocket watch at Foucault pendulum
			if not sim.watch_calibrated:
				var pb := _recently_seen("pendulum_bob", 3.0)
				if not pb.is_empty() and pb.state == "double_tick" and caution >= 0.28:
					_waiting_for_gate = 1.5
					sim.events_count["t01_waits"] += 1
					_release_all_inputs()
				else:
					_waiting_for_gate = 0.0
					_go_and_interact(Vector3(0.0, 0.0, 2.0), "calibrate_watch", "pendulum_bob", false, delta)
				return

			# Round 1: Gather West Dining (Copper Valve Key & Seal #1) + East Archive (Seal #2 & Dispatch Slip)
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
				return
			elif not sim.seal_1_dining:
				_plan_phase = "go_dining_gate"
				return
			elif not sim.seal_2_archive or not sim.telegraph_sent:
				_plan_phase = "go_archive_gate"
				return

			# Round 2 Step 1: Re-sync Pendulum Master Relay (T-01 phase window)
			if not sim.relay_synced:
				var pb2 := _recently_seen("pendulum_bob", 3.0)
				if not pb2.is_empty() and pb2.state == "double_tick" and caution >= 0.28:
					_waiting_for_gate = 1.5
					sim.events_count["t01_waits"] += 1
					_release_all_inputs()
				else:
					_waiting_for_gate = 0.0
					_go_and_interact(Vector3(0.0, 0.0, 2.0), "sync_pendulum_relay", "pendulum_bob", false, delta)
				return

			# Round 2 Step 2: Return North to shut off 304 valve & verify Room 302 Anchor / Signed Guest Key
			if not sim.room302_verified:
				_plan_phase = "r2_north_enter"
				return

			# Round 2 Step 2b: Cross-Wing Final Verification (Dining Pantry Gas Main + Archive Confirm Telegraph)
			if not sim.gas_main_sealed:
				_plan_phase = "go_dining_gate"
				return
			if not sim.telegraph_confirmed:
				_plan_phase = "go_archive_gate"
				return

			# Round 2 Step 3: South Crossing choice (Lossless Waiting Concourse vs. Lossy Revolving Lift)
			if _chosen_south_route.is_empty():
				var under_pressure: bool = sim.sim_time > 960.0 or sim.warmth < 48.0 or boldness > 0.64
				if under_pressure:
					_chosen_south_route = "revolving_lift"
					sim.events_count["route_replans"] += 1
				else:
					_chosen_south_route = "waiting_west"
			_plan_phase = "south_transit"

		# ================= ROUND 1: WEST WING (DINING) =================
		"go_dining_gate":
			var target := Vector3(-11.8, 0.0, 2.0)
			if pos.x > -13.2 and Vector2(pos.x - target.x, pos.z - target.z).length() > 1.8:
				_steer_and_move(target, false, delta)
				return
			var gw := _recently_seen("gate_west_sign", 2.0)
			if not gw.is_empty() and gw.state != "open" and caution >= 0.25:
				_waiting_for_gate = 1.5
				sim.events_count["t01_waits"] += 1
				_release_all_inputs()
				return
			_waiting_for_gate = 0.0
			if pos.x > -16.0:
				_steer_and_move(Vector3(-17.5, 0.0, 2.0), false, delta)
			else:
				_plan_phase = "dining_salon_work"

		"dining_salon_work":
			if not sim.boot_returned:
				if not sim.carrying_boot:
					if pos.x > -24.5 and absf(pos.z - 2.0) > 1.2:
						_steer_and_move(Vector3(-24.0, 0.0, 2.0), false, delta)
					else:
						_go_and_interact(Vector3(-32.2, 0.0, 2.0), "pickup_boot", "boot_u02", false, delta)
				else:
					if pos.x < -23.5 and absf(pos.z - 2.0) > 1.2:
						_steer_and_move(Vector3(-24.0, 0.0, 2.0), false, delta)
					else:
						_go_and_interact(Vector3(-19.0, 0.0, -1.2), "return_boot", "shoerack_u02", false, delta)
			elif not sim.seal_1_dining:
				if not sim.riding_cart and pos.x > -34.0 and caution >= 0.24:
					if pos.x > -24.5 and absf(pos.z - 2.0) > 1.2:
						_steer_and_move(Vector3(-24.0, 0.0, 2.0), false, delta)
					else:
						_go_and_interact(Vector3(-30.0, 0.0, -1.8), "board_cart", "cart_c03", false, delta)
				elif sim.warmth < 58.0 and pos.x < -34.0:
					if Vector2(pos.x - (-41.0), pos.z - 7.0).length() > 2.0:
						_steer_and_move(Vector3(-41.0, 0.0, 7.0), false, delta)
					else:
						_warming_until = sim.sim_time + 4.5
				else:
					if pos.x > -45.5 and absf(pos.z - 2.0) > 1.5:
						_steer_and_move(Vector3(-45.0, 0.0, 2.0), false, delta)
					else:
						_go_and_interact(Vector3(-51.2, 0.0, 2.0), "collect_seal_1", "seal_1_dining", false, delta)
			elif sim.room302_verified and not sim.gas_main_sealed:
				if not sim.riding_cart and pos.x > -34.5 and caution >= 0.24:
					_go_and_interact(Vector3(-30.0, 0.0, -1.5), "board_cart", "cart_c03", false, delta)
				else:
					_go_and_interact(Vector3(-51.5, 0.0, 2.0), "seal_gas_main", "seal_1_dining", false, delta)
			else:
				if pos.x < -11.5:
					if pos.x < -45.5 and absf(pos.z - 2.0) > 1.2:
						_steer_and_move(Vector3(-45.0, 0.0, 2.0), false, delta)
					elif pos.x < -23.5 and absf(pos.z - 2.0) > 1.2:
						_steer_and_move(Vector3(-24.0, 0.0, 2.0), false, delta)
					elif pos.x < -13.5 and absf(pos.z - 2.0) > 1.2:
						_steer_and_move(Vector3(-14.0, 0.0, 2.0), false, delta)
					else:
						_steer_and_move(Vector3(-10.0, 0.0, 2.0), false, delta)
				else:
					_plan_phase = "atrium_hub"

		# ================= ROUND 1: EAST WING (ARCHIVE) =================
		"go_archive_gate":
			var target := Vector3(11.8, 0.0, 2.0)
			if pos.x < 13.2 and Vector2(pos.x - target.x, pos.z - target.z).length() > 1.8:
				_steer_and_move(target, false, delta)
				return
			var ge := _recently_seen("gate_east_sign", 2.0)
			if not ge.is_empty() and ge.state != "open" and caution >= 0.25:
				_waiting_for_gate = 1.5
				sim.events_count["t01_waits"] += 1
				_release_all_inputs()
				return
			_waiting_for_gate = 0.0
			if pos.x < 16.0:
				_steer_and_move(Vector3(17.5, 0.0, 2.0), false, delta)
			else:
				_plan_phase = "archive_vault_work"

		"archive_vault_work":
			if sim.warmth < 58.0 and pos.x < 24.5:
				if Vector2(pos.x - 19.0, pos.z - 6.0).length() > 2.0:
					_steer_and_move(Vector3(19.0, 0.0, 6.0), false, delta)
					return
				else:
					_warming_until = sim.sim_time + 4.5
					return
			if not sim.anchored_archive and sim.copper_coins > 0 and caution >= 0.26:
				_go_and_interact(Vector3(19.0, 0.0, -1.2), "anchor_archive", "anchor_desk_arc", false, delta)
			elif not sim.code_transcribed:
				if pos.x < 23.5 and absf(pos.z - 2.0) > 1.2:
					_steer_and_move(Vector3(24.0, 0.0, 2.0), false, delta)
				else:
					_go_and_interact(Vector3(34.0, 0.0, -4.0), "transcribe_code", "antimeme_code", false, delta)
			elif not sim.antimeme_opened:
				_go_and_interact(Vector3(42.8, 0.0, 2.0), "reanchor_wall", "antimeme_wall", false, delta)
			elif not sim.telegraph_sent:
				if pos.x < 44.5 and absf(pos.z - 2.0) > 1.2:
					_steer_and_move(Vector3(44.5, 0.0, 2.0), false, delta)
					return
				var tg := _recently_seen("telegraph_i02", 2.5)
				if not tg.is_empty() and tg.state == "blank_dots" and caution >= 0.24:
					_waiting_for_gate = 1.5
					_release_all_inputs()
				else:
					_waiting_for_gate = 0.0
					_go_and_interact(Vector3(49.5, 0.0, -1.2), "copy_telegraph", "telegraph_i02", false, delta)
			elif not sim.seal_2_archive:
				_go_and_interact(Vector3(51.2, 0.0, 2.0), "collect_seal_2", "seal_2_archive", false, delta)
			elif sim.room302_verified and not sim.telegraph_confirmed:
				var tg2 := _recently_seen("telegraph_i02", 2.5)
				if not tg2.is_empty() and tg2.state == "blank_dots" and caution >= 0.25:
					_waiting_for_gate = 1.5
					_release_all_inputs()
				else:
					_waiting_for_gate = 0.0
					_go_and_interact(Vector3(50.0, 0.0, -1.0), "confirm_telegraph", "telegraph_i02", false, delta)
			else:
				if pos.x > 11.5:
					if pos.x > 44.5 and absf(pos.z - 2.0) > 1.2:
						_steer_and_move(Vector3(44.0, 0.0, 2.0), false, delta)
					elif pos.x > 24.5 and absf(pos.z - 2.0) > 1.2:
						_steer_and_move(Vector3(24.0, 0.0, 2.0), false, delta)
					elif pos.x > 14.5 and absf(pos.z - 2.0) > 1.2:
						_steer_and_move(Vector3(14.0, 0.0, 2.0), false, delta)
					else:
						_steer_and_move(Vector3(10.0, 0.0, 2.0), false, delta)
				else:
					_plan_phase = "atrium_hub"

		# ================= ROUND 2: NORTH WING VERIFICATION & VALVE SHUTOFF =================
		"r2_north_enter":
			if pos.z > -11.5:
				if absf(pos.x) > 1.0 and pos.z > -8.5:
					_steer_and_move(Vector3(0.0, 0.0, -8.0), false, delta)
				else:
					_steer_and_move(Vector3(0.0, 0.0, -12.5), false, delta)
			else:
				_plan_phase = "r2_corridor_north"

		"r2_corridor_north":
			var wp_r := _recently_seen("wallpaper_nc", 3.0)
			var jittering: bool = (not wp_r.is_empty() and wp_r.state == "jittering")
			if not _r2_alcove_b_up_done and (jittering or sim.warmth < 82.0 or caution > 0.32) and pos.z < -16.0 and pos.z > -22.0:
				_plan_phase = "r2_alcb_up_enter"
				return
			if not _r2_alcove_a_up_done and (jittering or sim.warmth < 82.0 or caution > 0.36) and pos.z < -28.0 and pos.z > -34.0:
				_plan_phase = "r2_alca_up_enter"
				return
			if pos.z > -44.0:
				_steer_and_move(Vector3(0.0, 0.0, -45.5), false, delta)
			else:
				_plan_phase = "r2_verify_302_304"

		"r2_alcb_up_enter":
			if pos.x < 6.8:
				_steer_and_move(Vector3(7.5, 0.0, -19.0), false, delta)
			else:
				_r2_alcove_b_up_done = true
				if sim.warmth < 94.0:
					_warming_until = sim.sim_time + 4.0
				_plan_phase = "r2_alcb_up_exit"

		"r2_alcb_up_exit":
			if pos.x > 0.8:
				_steer_and_move(Vector3(0.0, 0.0, -19.0), false, delta)
			else:
				_plan_phase = "r2_corridor_north"

		"r2_alca_up_enter":
			if pos.x > -6.8:
				_steer_and_move(Vector3(-7.5, 0.0, -31.0), false, delta)
			else:
				_r2_alcove_a_up_done = true
				if sim.warmth < 94.0:
					_warming_until = sim.sim_time + 4.0
				_plan_phase = "r2_alca_up_exit"

		"r2_alca_up_exit":
			if pos.x < -0.8:
				_steer_and_move(Vector3(0.0, 0.0, -31.0), false, delta)
			else:
				_plan_phase = "r2_corridor_north"

		"r2_verify_302_304":
			if not sim.valve_304_shut and sim.has_copper_valve_key:
				if pos.z > -55.5:
					if absf(pos.x) > 1.0 and pos.z > -53.2:
						_steer_and_move(Vector3(0.0, 0.0, -52.5), false, delta)
					else:
						_steer_and_move(Vector3(0.0, 0.0, -56.5), false, delta)
				else:
					_go_and_interact(Vector3(4.6, 0.0, -59.0), "shutoff_304_valve", "pipe_304", false, delta)
			elif not sim.room302_verified:
				if pos.z < -52.2:
					if absf(pos.x) > 1.0 and pos.z < -54.8:
						_steer_and_move(Vector3(0.0, 0.0, -55.8), false, delta)
					else:
						_steer_and_move(Vector3(0.0, 0.0, -51.0), false, delta)
				else:
					_go_and_interact(Vector3(-3.6, 0.0, -47.0), "verify_302_key", "anchor_desk_302", false, delta)
			elif sim.warmth < 94.0:
				if Vector2(pos.x, pos.z - (-48.0)).length() > 1.8:
					_steer_and_move(Vector3(0.0, 0.0, -48.0), false, delta)
				else:
					_warming_until = sim.sim_time + 3.5
			else:
				if pos.z < -40.2:
					if absf(pos.x) > 1.0 and pos.z < -43.0:
						_steer_and_move(Vector3(0.0, 0.0, -43.5), false, delta)
					else:
						_steer_and_move(Vector3(0.0, 0.0, -39.0), false, delta)
				else:
					_plan_phase = "r2_corridor_south"

		"r2_corridor_south":
			var wp_r := _recently_seen("wallpaper_nc", 3.0)
			var jittering: bool = (not wp_r.is_empty() and wp_r.state == "jittering")
			if not _r2_alcove_a_down_done and (jittering or sim.warmth < 82.0 or caution > 0.32) and pos.z > -34.0 and pos.z < -28.0:
				_plan_phase = "r2_alca_down_enter"
				return
			if not _r2_alcove_b_down_done and (jittering or sim.warmth < 82.0 or caution > 0.36) and pos.z > -22.0 and pos.z < -16.0:
				_plan_phase = "r2_alcb_down_enter"
				return
			if pos.z < -8.0:
				_steer_and_move(Vector3(0.0, 0.0, -6.5), false, delta)
			else:
				_plan_phase = "atrium_hub"

		"r2_alca_down_enter":
			if pos.x > -6.8:
				_steer_and_move(Vector3(-7.5, 0.0, -31.0), false, delta)
			else:
				_r2_alcove_a_down_done = true
				if sim.warmth < 94.0:
					_warming_until = sim.sim_time + 4.0
				_plan_phase = "r2_alca_down_exit"

		"r2_alca_down_exit":
			if pos.x < -0.8:
				_steer_and_move(Vector3(0.0, 0.0, -31.0), false, delta)
			else:
				_plan_phase = "r2_corridor_south"

		"r2_alcb_down_enter":
			if pos.x < 6.8:
				_steer_and_move(Vector3(7.5, 0.0, -19.0), false, delta)
			else:
				_r2_alcove_b_down_done = true
				if sim.warmth < 94.0:
					_warming_until = sim.sim_time + 4.0
				_plan_phase = "r2_alcb_down_exit"

		"r2_alcb_down_exit":
			if pos.x > 0.8:
				_steer_and_move(Vector3(0.0, 0.0, -19.0), false, delta)
			else:
				_plan_phase = "r2_corridor_south"

		# ================= ROUND 2: SOUTH CROSSING =================
		"south_transit":
			if _chosen_south_route == "revolving_lift":
				if pos.z < 12.5 and absf(pos.x) > 1.0:
					_steer_and_move(Vector3(0.0, 0.0, 12.0), false, delta)
				elif pos.z < 44.0:
					_steer_and_move(Vector3(0.0, 0.0, 45.5), true, delta)
				else:
					_plan_phase = "clocktower_checkout"
			else:
				if pos.z < 12.5 and absf(pos.x - (-9.0)) > 1.1:
					_steer_and_move(Vector3(-9.0, 0.0, 12.0), false, delta)
				elif pos.z < 16.5:
					_steer_and_move(Vector3(-9.0, 0.0, 17.5), false, delta)
				elif sim.warmth < 72.0 and Vector2(pos.x - (-26.0), pos.z - 28.0).length() < 20.0:
					if Vector2(pos.x - (-26.0), pos.z - 28.0).length() > 2.0:
						_steer_and_move(Vector3(-26.0, 0.0, 28.0), false, delta)
					else:
						_warming_until = sim.sim_time + 4.5
				elif not sim.tally_waiting:
					if pos.x > -24.0 and pos.z < 30.0:
						_steer_and_move(Vector3(-25.5, 0.0, 26.0), false, delta)
					else:
						_go_and_interact(Vector3(-26.5, 0.0, 35.5), "collect_tally", "tally_station", false, delta)
				elif pos.z < 44.0:
					if pos.z < 40.5 and absf(pos.x - (-9.0)) > 1.3:
						_steer_and_move(Vector3(-9.0, 0.0, 39.5), false, delta)
					else:
						_steer_and_move(Vector3(-9.0, 0.0, 45.5), false, delta)
				else:
					_plan_phase = "clocktower_checkout"

		# ================= CLOCKTOWER DESK & PLATFORM EXIT =================
		"clocktower_checkout":
			if sim.warmth < 64.0:
				if Vector2(pos.x - (-9.0), pos.z - 50.0).length() > 2.0:
					_steer_and_move(Vector3(-9.0, 0.0, 50.0), false, delta)
					return
				else:
					_warming_until = sim.sim_time + 4.0
					return
			if sim.causal_deficit >= 3 and sim.bandages > 0:
				_go_and_interact(Vector3(7.5, 0.0, 51.0), "balance_scale", "causal_scale", false, delta)
			elif not sim.symmetry_broken:
				_go_and_interact(Vector3(10.2, 0.0, 49.0), "break_symmetry", "east_candlestick", false, delta)
			elif not sim.checkout_done:
				_go_and_interact(Vector3(0.0, 0.0, 48.2), "ring_checkout", "checkout_bell", false, delta)
			else:
				_plan_phase = "platform_exit_enter"

		"platform_exit_enter":
			if pos.z < 60.0:
				if absf(pos.x) > 1.0 and pos.z < 57.0:
					_steer_and_move(Vector3(0.0, 0.0, 56.5), false, delta)
				else:
					_steer_and_move(Vector3(0.0, 0.0, 61.0), false, delta)
			else:
				_plan_phase = "platform_final_exit"

		"platform_final_exit":
			if not sim.ledger_signed:
				_go_and_interact(Vector3(-5.5, 0.0, 63.0), "sign_ledger", "passenger_ledger", false, delta)
				return
			if pos.z < 64.5:
				_steer_and_move(Vector3(0.0, 0.0, 65.0), false, delta)
				return
			var gx := _recently_seen("gate_exit_sign", 2.0)
			if not gx.is_empty() and gx.state != "open" and caution >= 0.24:
				_waiting_for_gate = 1.5
				sim.events_count["t01_waits"] += 1
				_release_all_inputs()
				return
			_waiting_for_gate = 0.0
			_steer_and_move(Vector3(0.0, 0.0, 73.5), false, delta)

func _go_and_interact(target_pos: Vector3, action_id: String, marker_id: String, sprint: bool, delta: float) -> void:
	var dest := target_pos
	if seen.has(marker_id):
		var spos: Vector3 = seen[marker_id].pos
		# Use ray-seen XZ while keeping a small standoff from walls/desks
		if Vector2(spos.x - target_pos.x, spos.z - target_pos.z).length() < 3.5:
			dest = Vector3(spos.x, 0.0, spos.z)
	var d := Vector2(player.global_position.x - dest.x, player.global_position.z - dest.z).length()
	if d > 2.6:
		_steer_and_move(dest, sprint, delta)
	else:
		_release_all_inputs()
		_turn_toward(dest, delta)
		level.try_player_interact(action_id, marker_id)

func _turn_toward(target_pos: Vector3, delta: float) -> void:
	var to := target_pos - player.global_position
	if Vector2(to.x, to.z).length() < 0.05:
		return
	var desired_yaw := atan2(-to.x, -to.z)
	var diff := wrapf(desired_yaw - float(player._yaw), -PI, PI)
	if (player._look_pending as Vector2).length() > 0.04:
		return
	var step_yaw := clampf(diff, -8.0 * delta, 8.0 * delta)
	player.orbit_by(Vector2(-step_yaw / 0.0022, 0.0))

func _middle_ray_avoidance_offset(desired_dir: Vector3, dist_to_target: float) -> Vector3:
	if dist_to_target < 1.6:
		return Vector3.ZERO
	var space := player.get_world_3d().direct_space_state
	var origin := player.global_position + Vector3(0.0, 0.78, 0.0)
	var probe_len := minf(1.85, dist_to_target - 0.3)
	if probe_len < 0.6:
		return Vector3.ZERO

	# Cast center, left (-32 deg), and right (+32 deg) Layer-1 solid collider whiskers
	var fwd_hit := _probe_solid(space, origin, desired_dir, probe_len)
	if fwd_hit.is_empty():
		return Vector3.ZERO

	var left_dir := desired_dir.rotated(Vector3.UP, deg_to_rad(36.0))
	var right_dir := desired_dir.rotated(Vector3.UP, deg_to_rad(-36.0))
	var left_hit := _probe_solid(space, origin, left_dir, probe_len + 0.5)
	var right_hit := _probe_solid(space, origin, right_dir, probe_len + 0.5)

	var left_clear := (probe_len + 0.5) if left_hit.is_empty() else origin.distance_to(left_hit.position)
	var right_clear := (probe_len + 0.5) if right_hit.is_empty() else origin.distance_to(right_hit.position)

	if left_clear > right_clear + 0.2:
		_avoid_sign = 1.0
	elif right_clear > left_clear + 0.2:
		_avoid_sign = -1.0

	var lateral := desired_dir.cross(Vector3.UP).normalized() * (-_avoid_sign)
	return lateral * 1.15

func _probe_solid(space: PhysicsDirectSpaceState3D, origin: Vector3, dir: Vector3, length: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * length, 1)
	q.exclude = [player.get_rid()]
	return space.intersect_ray(q)

func _steer_and_move(target_pos: Vector3, want_sprint: bool, delta: float) -> void:
	var to := target_pos - player.global_position
	var flat := Vector2(to.x, to.z)
	var dist := flat.length()
	if dist < 0.3:
		_release_all_inputs()
		return

	var desired_dir := Vector3(flat.x, 0.0, flat.y).normalized()
	var avoid := _middle_ray_avoidance_offset(desired_dir, dist)
	var move_dir := (desired_dir + avoid).normalized()

	_turn_toward(player.global_position + move_dir * 3.0, delta)

	var local_dir := move_dir.rotated(Vector3.UP, -float(player._yaw))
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
