extends RefCounted
class_name Opening15mRuleSim
## Deterministic 1900 World-OS rule simulation for the 15-minute modular opening level.
## Compiles and queries AcademyRuleBook.engine() (38 rules, strictly <= 3 concurrent rules per room).

const RuleBook := preload("res://gameplay/rulebook/AcademyRuleBook.gd")
const Rooms := preload("res://levels/opening_15m/Opening15mRooms.gd")

const TIMEOUT_SEC := 1800.0  # 30 minutes 1x game time hard cap

var rule_engine
var rng := RandomNumberGenerator.new()
var run_seed := 1

# 1x game time & status
var sim_time := 0.0
var finished := false
var won := false
var fail_reason := ""

# Player vitals & inventory
var hp := 100.0
var warmth := 100.0
var sanity := 100.0
var causal_deficit := 0
var copper_coins := 3
var bandages := 2
var damp_cloth_uses := 4
var has_watch := false
var has_notebook := true
var has_304_page := false
var read_notice := false
var carrying_boot := false
var riding_cart := false
var reading_paper := false
var holding_pipe := false

# Progress milestones
var anchored_302 := false
var hale_persuaded := false
var hale_injured := false
var hale_telegraph_t := 0.0
var hale_telegraph_active := false
var room304_cleared := false
var boot_returned := false
var seal_1_dining := false
var anchored_archive := false
var code_transcribed := false
var antimeme_opened := false
var telegraph_sent := false
var seal_2_archive := false
var tally_waiting := false
var used_lift_shortcut := false
var watch_calibrated := false
var symmetry_broken := false
var ledger_signed := false
var checkout_done := false

# Spatial & clock trackers
var current_room := "room_302"
var corridor_steps := 0.0
var _last_pos := Vector3(0.0, 0.0, -166.0)
var _in_lift_time := 0.0
var _cyan_exposure := 0.0
var _r304_time := 0.0

# Seeded clock phases & anomaly schedules
var pendulum_phase := 0.0
var gate_west_offset := 0.0
var gate_east_offset := 0.0
var gate_exit_offset := 0.0
var chime_phase := 0.0
var shift_phase := 0.0
var cold_severity := 1.0
var nc_flare_1_period := 58.0
var nc_flare_2_period := 64.0
var wait_flare_period := 62.0
var active_strangers: Array[String] = []
var active_d03_voice := false
var _d03_timer := 0.0
var _i04_exposure := 0.0

# Ongoing physical action lock (realistic 1900 interaction duration)
var busy_action := ""
var busy_timer := 0.0
var busy_target_id := ""

# Loss & telemetry counters
var loss_reasons: Array[String] = []
var events_count := {
	"p04_handled": 0, "s01_resets": 0, "t01_waits": 0, "t02_waits": 0,
	"i04_sidesteps": 0, "u02_fixed": 0, "c03_cart": 0, "i02_telegraph": 0,
	"s05_lift": 0, "route_replans": 0, "wrong_warps": 0,
}

func setup(p_seed: int) -> void:
	run_seed = p_seed
	rng.seed = (p_seed * 104729 + 1900) & 0x7fffffff
	rule_engine = RuleBook.engine()

	pendulum_phase = rng.randf_range(0.0, 21.0)
	gate_west_offset = rng.randf_range(0.0, 21.0)
	gate_east_offset = fmod(gate_west_offset + rng.randf_range(7.0, 14.0), 21.0)
	gate_exit_offset = rng.randf_range(0.0, 21.0)
	chime_phase = rng.randf_range(20.0, 140.0)
	shift_phase = rng.randf_range(70.0, 210.0)
	cold_severity = rng.randf_range(0.75, 1.28)
	nc_flare_1_period = rng.randf_range(46.0, 72.0)
	nc_flare_2_period = rng.randf_range(50.0, 78.0)
	wait_flare_period = rng.randf_range(48.0, 74.0)

	active_strangers.clear()
	active_strangers.append("stranger_w1")
	active_strangers.append("stranger_e1")
	if rng.randf() < 0.65:
		active_strangers.append("stranger_w2")
	if rng.randf() < 0.55:
		active_strangers.append("stranger_e2")

func add_loss(reason: String) -> void:
	if not (reason in loss_reasons):
		loss_reasons.append(reason)

func has_loss() -> bool:
	return not loss_reasons.is_empty()

func t01_cycle_pos(offset: float = 0.0) -> float:
	return fmod(sim_time + pendulum_phase + offset, 21.0)

func is_double_tick(offset: float = 0.0) -> bool:
	return t01_cycle_pos(offset) >= 17.5

func is_gate_phase_open(gate_id: String) -> bool:
	var off := gate_west_offset
	if gate_id == "east":
		off = gate_east_offset
	elif gate_id == "exit":
		off = gate_exit_offset
	return t01_cycle_pos(off) < 10.5

func is_chime_imminent() -> bool:
	return fmod(sim_time + chime_phase, 180.0) >= 165.0

func is_hourly_shift_warning() -> bool:
	var s := fmod(sim_time + shift_phase, 240.0)
	return s >= 224.0 and s < 234.0

func is_hourly_shift_active() -> bool:
	return fmod(sim_time + shift_phase, 240.0) >= 234.0

func is_telegraph_blank_dots() -> bool:
	return fmod(sim_time + chime_phase * 0.7, 50.0) >= 40.0

func is_lamp_cyan(lamp_id: String) -> bool:
	if lamp_id == "lamp_304":
		return not room304_cleared
	if lamp_id == "lamp_nc_1":
		return fmod(sim_time + pendulum_phase * 1.7, nc_flare_1_period) < 12.0
	if lamp_id == "lamp_nc_2":
		return fmod(sim_time + pendulum_phase * 2.3, nc_flare_2_period) < 12.0
	if lamp_id == "lamp_wait_w":
		return fmod(sim_time + pendulum_phase * 1.3, wait_flare_period) < 12.0
	return false

func _fail(reason: String) -> void:
	if finished:
		return
	finished = true
	won = false
	fail_reason = reason

func _win() -> void:
	if finished:
		return
	finished = true
	won = true
	fail_reason = ""

func start_action(action_id: String, duration: float, target_id: String = "") -> bool:
	if finished or not busy_action.is_empty():
		return false
	busy_action = action_id
	busy_timer = duration
	busy_target_id = target_id
	return true

func step(delta: float, player_pos: Vector3, player_speed: float, vision_nodes: Dictionary) -> void:
	if finished:
		return
	sim_time += delta
	if sim_time >= TIMEOUT_SEC:
		_fail("timeout_30m")
		return

	var prev_room := current_room
	current_room = Rooms.room_at(player_pos)
	var moved := Vector2(player_pos.x - _last_pos.x, player_pos.z - _last_pos.z).length()
	_last_pos = player_pos

	# 1. Process ongoing physical interaction timer
	if not busy_action.is_empty():
		busy_timer -= delta
		if busy_timer <= 0.0:
			var done := busy_action
			var tid := busy_target_id
			busy_action = ""
			busy_target_id = ""
			_complete_action(done, tid)

	# 2. Room transition hooks
	if current_room != prev_room:
		_on_room_changed(prev_room, current_room, player_pos)

	# 3. Room 304 Hale P-04 telegraph (>= 4.0s window!)
	if current_room == "room_304":
		_r304_time += delta
	if current_room == "room_304" and not room304_cleared and not hale_persuaded:
		if not hale_telegraph_active:
			hale_telegraph_active = true
			hale_telegraph_t = 0.0
		if busy_action != "stop_hale":
			hale_telegraph_t += delta
		if hale_telegraph_t >= 11.5:
			hale_telegraph_active = false
			room304_cleared = true
			hale_injured = true
			add_loss("hale_injured")
			hp -= 42.0
			add_loss("hp_damage")
			if hp <= 0.0:
				_fail("p04_critical_blast")
				return

	# 4. P-02 Discrete Warm Tiles vs. Cold Drafts
	var on_warm := _is_on_warm_tile(player_pos)
	if on_warm:
		warmth = minf(100.0, warmth + 20.0 * delta)
	else:
		var drain := 0.17 * cold_severity
		if current_room == "north_corridor":
			drain = 0.34 * cold_severity
		elif current_room == "dining_salon":
			drain = 0.24 * cold_severity
		elif current_room == "waiting_concourse":
			drain = 0.20 * cold_severity
		warmth -= drain * delta
		if warmth <= 0.0:
			_fail("p02_hypothermia")
			return

	# 5. S-01 Corridor Coordinate Drift
	if current_room == "north_corridor":
		if absf(player_pos.x) > 4.0:
			corridor_steps = 0.0
		else:
			corridor_steps += moved * 1.25
		if corridor_steps >= 245.0:
			_fail("s01_coord_tear")
			return
	elif current_room in ["alcove_a", "alcove_b", "alcove_c"]:
		if corridor_steps > 10.0:
			events_count["s01_resets"] += 1
		corridor_steps = 0.0

	# 6. P-04 Cyan Gas Flame proximity hazard (with 2.5s visual warning grace)
	var exposed_cyan := false
	for lid in ["lamp_304", "lamp_nc_1", "lamp_nc_2", "lamp_wait_w"]:
		if is_lamp_cyan(lid) and vision_nodes.has(lid):
			if lid == "lamp_304" and (_r304_time < 42.0 or busy_action in ["stop_hale", "read_304_page", "damp_and_pipe"]):
				continue
			var lpos: Vector3 = vision_nodes[lid].global_position
			var d := Vector2(player_pos.x - lpos.x, player_pos.z - lpos.z).length()
			if d < 6.2 and not holding_pipe and busy_action != "damp_and_pipe":
				exposed_cyan = true
				_cyan_exposure += delta
				if _cyan_exposure > 2.6:
					var pen := (14.0 if player_speed > 2.6 else 6.0) * delta
					hp -= pen
					add_loss("hp_damage")
					if hp <= 0.0:
						_fail("p04_critical_blast")
						return
	if not exposed_cyan:
		_cyan_exposure = maxf(0.0, _cyan_exposure - delta * 2.0)

	# 7. C-03 Literal Marble Sign in Dining Salon (x in -74..-56)
	if current_room == "dining_salon" and player_pos.x < -56.0 and player_pos.x > -86.0:
		if not riding_cart:
			hp -= 7.8 * delta
			add_loss("c03_literal_penalty")
			if hp <= 0.0:
				_fail("c03_literal_penalty")
				return

	# 8. U-02 Displaced Boot corruption in Dining Salon
	if current_room == "dining_salon" and not boot_returned:
		sanity -= 0.45 * delta
		if sanity <= 0.0:
			_fail("u02_corruption")
			return

	# 9. I-04 Strangers & D-03 Voice in Waiting Concourse
	if current_room == "waiting_concourse":
		_d03_timer += delta
		active_d03_voice = fmod(_d03_timer, 34.0) > 26.0
		for sid in active_strangers:
			if vision_nodes.has(sid):
				var spos: Vector3 = vision_nodes[sid].global_position
				var d := Vector2(player_pos.x - spos.x, player_pos.z - spos.z).length()
				if d < 12.0:
					if not reading_paper or player_speed > 1.85:
						_i04_exposure += delta
						if _i04_exposure > 2.2:
							sanity -= (15.0 if player_speed > 2.4 else 8.5) * delta
							add_loss("sanity_damage")
							if sanity <= 0.0:
								_fail("i04_resonance_erosion")
								return
	else:
		active_d03_voice = false

	# 10. S-03 Hourly Shift in Pendulum Atrium
	if current_room == "pendulum_atrium" and is_hourly_shift_active():
		var pin_dist := Vector2(player_pos.x, player_pos.z - 16.0).length()
		if pin_dist > 3.6:
			hp -= 12.0 * delta
			add_loss("hp_damage")
			if hp <= 0.0:
				_fail("s03_wall_crush")
				return

	# 11. S-05 Revolving Lift transitional linger check
	if current_room == "revolving_lift":
		_in_lift_time += delta
		if _in_lift_time > 30.0:
			hp -= 7.0 * delta
			add_loss("s05_lift_displacement")
			if hp <= 0.0:
				_fail("s05_displacement_fatal")
				return
	else:
		_in_lift_time = 0.0

	# 12. B-01 Hubris Liquidation
	if causal_deficit >= 4:
		_fail("b01_hubris_liquidation")
		return

	# 13. Platform Exit Victory Check (z >= 145.0 in platform_exit)
	if current_room == "platform_exit" and player_pos.z >= 145.0:
		var has_clearance := watch_calibrated and seal_1_dining and seal_2_archive and telegraph_sent and (tally_waiting or used_lift_shortcut) and symmetry_broken and checkout_done and ledger_signed
		if has_clearance:
			if is_double_tick(gate_exit_offset):
				causal_deficit += 2
				add_loss("b01_causal_deficit")
				events_count["wrong_warps"] += 1
				if causal_deficit >= 4:
					_fail("t01_wrong_warp_collapse")
					return
			else:
				_win()
				return

	_sync_vision_markers(vision_nodes)

func _on_room_changed(prev_r: String, next_r: String, _pos: Vector3) -> void:
	if prev_r == "room_302" and next_r == "north_corridor" and not anchored_302:
		add_loss("s02_gc_purge")
		bandages = maxi(0, bandages - 1)
	if prev_r == "archive_vault" and next_r == "pendulum_atrium" and not anchored_archive:
		add_loss("s02_gc_purge")
		causal_deficit += 1
		add_loss("b01_causal_deficit")

	if prev_r == "pendulum_atrium" and next_r == "dining_salon":
		if is_double_tick(gate_west_offset):
			causal_deficit += 1
			add_loss("b01_causal_deficit")
			events_count["wrong_warps"] += 1
	elif prev_r == "pendulum_atrium" and next_r == "archive_vault":
		if is_double_tick(gate_east_offset):
			causal_deficit += 1
			add_loss("b01_causal_deficit")
			events_count["wrong_warps"] += 1

	if next_r == "revolving_lift" and not used_lift_shortcut:
		used_lift_shortcut = true
		events_count["s05_lift"] += 1
		causal_deficit += 1
		hp -= 12.0
		copper_coins = maxi(0, copper_coins - 1)
		add_loss("s05_lift_displacement")
		add_loss("b01_causal_deficit")

	if prev_r == "dining_salon" and next_r != "dining_salon":
		riding_cart = false

func _complete_action(action_id: String, _target_id: String) -> void:
	match action_id:
		"read_notice":
			read_notice = true
		"read_304_page":
			has_304_page = true
			has_watch = true
		"stop_hale":
			hale_persuaded = true
			hale_telegraph_active = false
		"damp_and_pipe":
			damp_cloth_uses = maxi(0, damp_cloth_uses - 1)
			events_count["p04_handled"] += 1
			if current_room == "room_304":
				room304_cleared = true
				hale_persuaded = true
				hale_telegraph_active = false
		"anchor_302":
			anchored_302 = true
			copper_coins = maxi(0, copper_coins - 1)
		"pickup_boot":
			carrying_boot = true
		"return_boot":
			carrying_boot = false
			boot_returned = true
			events_count["u02_fixed"] += 1
		"board_cart":
			riding_cart = true
			events_count["c03_cart"] += 1
		"collect_seal_1":
			if boot_returned:
				seal_1_dining = true
		"anchor_archive":
			anchored_archive = true
			copper_coins = maxi(0, copper_coins - 1)
		"transcribe_code":
			code_transcribed = true
		"reanchor_wall":
			if code_transcribed:
				antimeme_opened = true
		"copy_telegraph":
			if is_telegraph_blank_dots():
				# I-02 compromised exchange overload!
				hp -= 25.0
				add_loss("i02_grid_overload")
				if hp <= 0.0:
					_fail("i02_grid_overload")
			else:
				telegraph_sent = true
				events_count["i02_telegraph"] += 1
		"collect_seal_2":
			if antimeme_opened:
				seal_2_archive = true
		"collect_tally":
			tally_waiting = true
		"calibrate_watch":
			if is_double_tick(0.0):
				causal_deficit += 1
				add_loss("b01_causal_deficit")
			else:
				watch_calibrated = true
		"break_symmetry":
			symmetry_broken = true
		"sign_ledger":
			ledger_signed = true
		"ring_checkout":
			checkout_done = true
		"balance_scale":
			if causal_deficit > 0:
				causal_deficit = maxi(0, causal_deficit - 2)
				if bandages > 0:
					bandages -= 1
					add_loss("b01_supply_sacrifice")
		"use_bandage":
			if is_chime_imminent():
				bandages = maxi(0, bandages - 1)
				add_loss("t02_rollback_waste")
			elif bandages > 0:
				bandages -= 1
				hp = minf(100.0, hp + 35.0)

func _is_on_warm_tile(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	if p.distance_to(Vector2(0.0, -166.0)) < 3.6: return true
	if p.distance_to(Vector2(-9.5, -119.0)) < 2.9: return true
	if p.distance_to(Vector2(9.5, -75.0)) < 2.9: return true
	if p.distance_to(Vector2(-9.5, -31.0)) < 2.9: return true
	if p.distance_to(Vector2(0.0, 8.0)) < 3.2: return true
	if p.distance_to(Vector2(-92.0, 22.0)) < 3.4: return true
	if p.distance_to(Vector2(36.0, 22.0)) < 3.2: return true
	if p.distance_to(Vector2(-52.0, 58.0)) < 3.2: return true
	if p.distance_to(Vector2(-12.0, 102.0)) < 3.2: return true
	return false

func _sync_vision_markers(vision_nodes: Dictionary) -> void:
	_set_vm(vision_nodes, "notice_302", "read" if read_notice else "unread")
	_set_vm(vision_nodes, "anchor_desk_302", "anchored" if anchored_302 else "unanchored")
	_set_vm(vision_nodes, "page_304", "read" if has_304_page else "unread")
	_set_vm(vision_nodes, "lamp_304", "cyan" if is_lamp_cyan("lamp_304") else "normal")
	_set_vm(vision_nodes, "hale_actor", "persuaded" if hale_persuaded else ("telegraph_valve" if hale_telegraph_active else "waiting"))
	_set_vm(vision_nodes, "lamp_nc_1", "cyan" if is_lamp_cyan("lamp_nc_1") else "normal")
	_set_vm(vision_nodes, "lamp_nc_2", "cyan" if is_lamp_cyan("lamp_nc_2") else "normal")
	_set_vm(vision_nodes, "wallpaper_nc", "jittering" if corridor_steps >= 100.0 else "steady")
	_set_vm(vision_nodes, "pendulum_bob", "double_tick" if is_double_tick(0.0) else "safe")
	_set_vm(vision_nodes, "fixed_point_s03", "shift_active" if (is_hourly_shift_warning() or is_hourly_shift_active()) else "idle")
	_set_vm(vision_nodes, "gate_west_sign", "double_tick" if is_double_tick(gate_west_offset) else ("open" if is_gate_phase_open("west") else "phase_locked"))
	_set_vm(vision_nodes, "gate_east_sign", "double_tick" if is_double_tick(gate_east_offset) else ("open" if is_gate_phase_open("east") else "phase_locked"))
	_set_vm(vision_nodes, "chime_indicator", "imminent" if is_chime_imminent() else "quiet")
	_set_vm(vision_nodes, "chime_desk", "imminent" if is_chime_imminent() else "quiet")
	_set_vm(vision_nodes, "boot_u02", "returned" if boot_returned else ("carried" if carrying_boot else "on_table"))
	_set_vm(vision_nodes, "seal_1_dining", "collected" if seal_1_dining else ("available" if boot_returned else "locked_u02"))
	_set_vm(vision_nodes, "anchor_desk_arc", "anchored" if anchored_archive else "unanchored")
	_set_vm(vision_nodes, "antimeme_code", "transcribed" if code_transcribed else "visible")
	_set_vm(vision_nodes, "antimeme_wall", "anchored_open" if antimeme_opened else "erased")
	_set_vm(vision_nodes, "telegraph_i02", "done" if telegraph_sent else ("blank_dots" if is_telegraph_blank_dots() else "ready"))
	_set_vm(vision_nodes, "seal_2_archive", "collected" if seal_2_archive else ("available" if antimeme_opened else "locked_i05"))
	for sid in ["stranger_w1", "stranger_w2", "stranger_e1", "stranger_e2"]:
		_set_vm(vision_nodes, sid, "active" if (sid in active_strangers) else "inactive")
	_set_vm(vision_nodes, "lamp_wait_w", "cyan" if is_lamp_cyan("lamp_wait_w") else "normal")
	_set_vm(vision_nodes, "tally_station", "collected" if tally_waiting else "available")
	_set_vm(vision_nodes, "east_candlestick", "broken" if symmetry_broken else "symmetric")
	_set_vm(vision_nodes, "passenger_ledger", "signed" if ledger_signed else "unsigned")
	_set_vm(vision_nodes, "checkout_bell", "done" if checkout_done else "pending")
	_set_vm(vision_nodes, "causal_scale", "high_deficit" if causal_deficit >= 2 else "balanced")
	var exit_ready := watch_calibrated and seal_1_dining and seal_2_archive and telegraph_sent and (tally_waiting or used_lift_shortcut) and symmetry_broken and checkout_done and ledger_signed
	var exit_state := "locked"
	if exit_ready:
		exit_state = "double_tick" if is_double_tick(gate_exit_offset) else ("open" if is_gate_phase_open("exit") else "phase_locked")
	_set_vm(vision_nodes, "gate_exit_sign", exit_state)

static func _set_vm(vision_nodes: Dictionary, id: String, state: String) -> void:
	if vision_nodes.has(id):
		vision_nodes[id].set_meta("vision_state", state)
