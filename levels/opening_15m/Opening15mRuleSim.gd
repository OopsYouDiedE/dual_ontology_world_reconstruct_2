extends RefCounted
class_name Opening15mRuleSim
## Deterministic 1900 World-OS rule simulation for the multi-storey 15-minute opening level.
## Compiles and queries AcademyRuleBook.engine() (<= 3 concurrent rules per room, see Opening15mRooms).
##
## Fast routes (high-level rules):
##   S-06 winding stair in room 302  -> skip the 156 m north corridor            (+1 causal deficit)
##   Russell paradox (lecture leaf)  -> unseals both relays and the telegraph    (+2 causal deficit)
##   S-05 freight lift + service tunnel -> skip the concourse (tally waived)      (+1 deficit, -12 HP, -1 coin)
##   catwalk over the concourse      -> skip the strangers, tally at the mezzanine (sways at the hourly shift)
## B-01: the scale in the clock hall repays 2 deficit for a bandage; 4 deficit = liquidation.

const RuleBook := preload("res://gameplay/rulebook/AcademyRuleBook.gd")
const Rooms := preload("res://levels/opening_15m/Opening15mRooms.gd")
const Layout := preload("res://levels/opening_15m/Opening15mLayout.gd")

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
var has_lecture := false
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
var used_spiral_shortcut := false
var russell_done := false
var watch_calibrated := false
var symmetry_broken := false
var ledger_signed := false
var checkout_done := false

# Spatial & clock trackers
var current_room := "room_302"
var corridor_steps := 0.0
var _last_pos := Vector3(0.0, 0.05, -166.0)
var _lift_linger := 0.0
var _cyan_exposure := 0.0
var _r304_time := 0.0
var _wind := 0.0
var _wind_prev := NAN

## Level reads this after each step and teleports the player (winding stair exit).
var pending_teleport := Vector3.INF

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

# Ongoing physical action lock
var busy_action := ""
var busy_timer := 0.0
var busy_target_id := ""

# Loss & telemetry counters
var loss_reasons: Array[String] = []
var events_count := {
	"p04_handled": 0, "s01_resets": 0, "t01_waits": 0, "t02_waits": 0,
	"i04_sidesteps": 0, "u02_fixed": 0, "c03_cart": 0, "i02_telegraph": 0,
	"s05_lift": 0, "route_replans": 0, "wrong_warps": 0, "s06_spiral": 0, "russell": 0, "catwalk_sway": 0,
}

## [x, z, floor y, radius] of every brass-edged warm tile.
const WARM_TILES := [
	[0.0, -166.0, 0.0, 3.6], [-9.5, -119.0, 0.0, 2.9], [9.5, -75.0, 0.0, 2.9], [-9.5, -31.0, 0.0, 2.9],
	[0.0, 8.0, 0.0, 3.2], [-92.0, 22.0, 0.0, 3.4], [-110.0, 12.0, Layout.Y_DN, 2.8], [36.0, 22.0, 0.0, 3.2],
	[-52.0, 58.0, 0.0, 3.2], [-12.0, 102.0, 0.0, 3.2],
]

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

func tally_ready() -> bool:
	return tally_waiting or used_lift_shortcut

func exit_ready() -> bool:
	return watch_calibrated and seal_1_dining and seal_2_archive and telegraph_sent and tally_ready() and symmetry_broken and checkout_done and ledger_signed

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

## Cheap precondition filter so a repeated press never burns the player's time.
func can_start(action_id: String) -> bool:
	match action_id:
		"read_lecture": return not has_lecture
		"russell_unseal": return has_lecture and not russell_done and current_room in ["clocktower_desk", "clock_mezzanine"]
		"ride_lift": return not used_lift_shortcut
		"collect_tally": return not tally_waiting
		"read_notice": return not read_notice
		"read_304_page": return not has_304_page
		"stop_hale": return not hale_persuaded and not room304_cleared
		"pickup_boot": return not carrying_boot and not boot_returned
		"return_boot": return carrying_boot
		"collect_seal_1": return boot_returned and not seal_1_dining
		"collect_seal_2": return antimeme_opened and not seal_2_archive
		"transcribe_code": return not code_transcribed
		"reanchor_wall": return code_transcribed and not antimeme_opened
		"copy_telegraph": return not telegraph_sent
		"break_symmetry": return not symmetry_broken
		"ring_checkout": return not checkout_done
		"sign_ledger": return not ledger_signed
		"calibrate_watch": return not watch_calibrated
		"balance_scale": return causal_deficit > 0
	return true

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
		match current_room:
			"north_corridor": drain = 0.34 * cold_severity
			"dining_salon": drain = 0.24 * cold_severity
			"waiting_concourse": drain = 0.20 * cold_severity
			"service_tunnel", "dining_cellar": drain = 0.30 * cold_severity
			"catwalk", "atrium_gallery": drain = 0.12 * cold_severity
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
			if d < 6.2 and absf(player_pos.y + 1.4 - lpos.y) < 4.0 and not holding_pipe and busy_action != "damp_and_pipe":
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

	# 7. C-03 Literal Marble Sign in Dining Salon (x in -86..-56)
	if current_room == "dining_salon" and player_pos.x < -56.0 and player_pos.x > -86.0:
		if not riding_cart:
			hp -= 7.8 * delta
			add_loss("c03_literal_penalty")
			if hp <= 0.0:
				_fail("c03_literal_penalty")
				return

	# 8. U-02 Displaced Boot corruption in Dining Salon / Cellar
	if current_room in ["dining_salon", "dining_cellar"] and not boot_returned:
		sanity -= 0.45 * delta
		if sanity <= 0.0:
			_fail("u02_corruption")
			return

	# 9. I-04 Strangers & D-03 Voice in Waiting Concourse (ground floor only: the catwalk is above them)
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

	# 10. S-03 Hourly Shift: atrium pin disc, and the catwalk sways (hold the rail = walk slowly)
	if current_room == "pendulum_atrium" and is_hourly_shift_active():
		var pin_dist := Vector2(player_pos.x, player_pos.z - 16.0).length()
		if pin_dist > 3.6:
			hp -= 12.0 * delta
			add_loss("hp_damage")
			if hp <= 0.0:
				_fail("s03_wall_crush")
				return
	if current_room == "catwalk" and is_hourly_shift_active() and player_speed > 1.6:
		hp -= 10.0 * delta
		events_count["catwalk_sway"] += 1
		add_loss("hp_damage")
		if hp <= 0.0:
			_fail("s03_catwalk_fall")
			return

	# 11. S-05 lift pit / service tunnel linger check
	if current_room in ["freight_lift", "service_tunnel"] and used_lift_shortcut:
		_lift_linger += delta
		if _lift_linger > 42.0:
			hp -= 7.0 * delta
			add_loss("s05_lift_displacement")
			if hp <= 0.0:
				_fail("s05_displacement_fatal")
				return
	else:
		_lift_linger = 0.0

	# 12. S-06 winding stair in room 302: one and a half turns lift you out on the atrium gallery
	_track_winding(player_pos)

	# 13. B-01 Hubris Liquidation
	if causal_deficit >= 4:
		_fail("b01_hubris_liquidation")
		return

	# 14. Platform Exit Victory Check
	if current_room == "platform_exit" and player_pos.z >= 145.0:
		if exit_ready():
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

func _track_winding(pos: Vector3) -> void:
	if current_room != "room_302" or pos.y < 0.3:
		_wind = 0.0
		_wind_prev = NAN
		return
	var c := Layout.SPIRAL_CENTER
	var ang := atan2(pos.z - c.y, pos.x - c.x)
	if not is_nan(_wind_prev):
		_wind = maxf(0.0, _wind + angle_difference(_wind_prev, ang))
	_wind_prev = ang
	if pos.y >= Layout.Y_UP - 0.35 and _wind >= PI * 2.3 and pending_teleport == Vector3.INF:
		pending_teleport = Layout.SPIRAL_EXIT
		_wind = 0.0
		_wind_prev = NAN
		used_spiral_shortcut = true
		events_count["s06_spiral"] += 1
		causal_deficit += 1
		warmth = maxf(8.0, warmth - 12.0)
		add_loss("b01_causal_deficit")
		add_loss("s06_winding_loop")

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

	if prev_r == "dining_salon" and not (next_r in ["dining_salon", "dining_cellar", "corridor_edge"]):
		riding_cart = false

func _complete_action(action_id: String, _target_id: String) -> void:
	match action_id:
		"read_notice":
			read_notice = true
		"read_304_page":
			has_304_page = true
			has_watch = true
		"read_lecture":
			has_lecture = true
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
		"ride_lift":
			# the Level moved the player down the shaft; the rule books the S-05 toll
			used_lift_shortcut = true
			events_count["s05_lift"] += 1
			causal_deficit += 1
			hp -= 12.0
			copper_coins = maxi(0, copper_coins - 1)
			add_loss("s05_lift_displacement")
			add_loss("b01_causal_deficit")
			if hp <= 0.0:
				_fail("s05_displacement_fatal")
		"russell_unseal":
			# C-05: the catalogue that lists itself unseals everything it lists
			russell_done = true
			seal_1_dining = true
			seal_2_archive = true
			telegraph_sent = true
			events_count["russell"] += 1
			causal_deficit += 2
			add_loss("b01_causal_deficit")
			add_loss("c05_russell_paradox")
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
	for t in WARM_TILES:
		if absf(pos.y - float(t[2])) < 1.2 and Vector2(pos.x - float(t[0]), pos.z - float(t[1])).length() < float(t[3]):
			return true
	return false

## Compact English objective list for the HUD.
func objective_text() -> String:
	var lines := PackedStringArray()
	lines.append("HP %d   Warmth %d   Sanity %d   Deficit %d/4   Coins %d   Bandages %d" % [int(hp), int(warmth), int(sanity), causal_deficit, copper_coins, bandages])
	var seals_ok := seal_1_dining and seal_2_archive and telegraph_sent
	var items := [
		["Calibrate watch at the pendulum", watch_calibrated],
		["Seals I, II and the telegraph" + (" (Russell)" if russell_done else ""), seals_ok],
		["Tally ticket / freight lift", tally_ready()],
		["Knock the candlestick askew", symmetry_broken],
		["Ring the checkout bell", checkout_done],
		["Sign the passenger ledger", ledger_signed],
	]
	for it in items:
		lines.append(("[x] " if it[1] else "[ ] ") + str(it[0]))
	if exit_ready():
		lines.append("Go to the platform gate and pass it on the single tick")
	elif has_lecture and not russell_done:
		lines.append("Lecture leaf in hand: the master catalogue can unseal the relays (+2 deficit)")
	return "\n".join(lines)

func _sync_vision_markers(vision_nodes: Dictionary) -> void:
	_set_vm(vision_nodes, "notice_302", "read" if read_notice else "unread")
	_set_vm(vision_nodes, "anchor_desk_302", "anchored" if anchored_302 else "unanchored")
	_set_vm(vision_nodes, "page_304", "read" if has_304_page else "unread")
	_set_vm(vision_nodes, "lecture_304", "read" if has_lecture else "unread")
	_set_vm(vision_nodes, "lamp_304", "cyan" if is_lamp_cyan("lamp_304") else "normal")
	_set_vm(vision_nodes, "hale_actor", "persuaded" if hale_persuaded else ("telegraph_valve" if hale_telegraph_active else "waiting"))
	_set_vm(vision_nodes, "lamp_nc_1", "cyan" if is_lamp_cyan("lamp_nc_1") else "normal")
	_set_vm(vision_nodes, "lamp_nc_2", "cyan" if is_lamp_cyan("lamp_nc_2") else "normal")
	_set_vm(vision_nodes, "wallpaper_nc", "jittering" if corridor_steps >= 100.0 else "steady")
	_set_vm(vision_nodes, "spiral_302_top", "wound" if used_spiral_shortcut else "sealed")
	_set_vm(vision_nodes, "pendulum_bob", "double_tick" if is_double_tick(0.0) else "safe")
	var shift := "shift_active" if (is_hourly_shift_warning() or is_hourly_shift_active()) else "idle"
	_set_vm(vision_nodes, "fixed_point_s03", shift)
	_set_vm(vision_nodes, "catwalk_rail", shift)
	_set_vm(vision_nodes, "gate_west_sign", "double_tick" if is_double_tick(gate_west_offset) else ("open" if is_gate_phase_open("west") else "phase_locked"))
	_set_vm(vision_nodes, "gate_east_sign", "double_tick" if is_double_tick(gate_east_offset) else ("open" if is_gate_phase_open("east") else "phase_locked"))
	_set_vm(vision_nodes, "chime_indicator", "imminent" if is_chime_imminent() else "quiet")
	_set_vm(vision_nodes, "chime_desk", "imminent" if is_chime_imminent() else "quiet")
	_set_vm(vision_nodes, "lift_panel", "used" if used_lift_shortcut else "active")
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
	_set_vm(vision_nodes, "tally_upper", "collected" if tally_waiting else "available")
	_set_vm(vision_nodes, "east_candlestick", "broken" if symmetry_broken else "symmetric")
	_set_vm(vision_nodes, "passenger_ledger", "signed" if ledger_signed else "unsigned")
	_set_vm(vision_nodes, "checkout_bell", "done" if checkout_done else "pending")
	_set_vm(vision_nodes, "causal_scale", "high_deficit" if causal_deficit >= 2 else "balanced")
	_set_vm(vision_nodes, "catalog_ledger", "unsealed" if russell_done else ("ready" if has_lecture else "open"))
	var exit_state := "locked"
	if exit_ready():
		exit_state = "double_tick" if is_double_tick(gate_exit_offset) else ("open" if is_gate_phase_open("exit") else "phase_locked")
	_set_vm(vision_nodes, "gate_exit_sign", exit_state)

static func _set_vm(vision_nodes: Dictionary, id: String, state: String) -> void:
	if not vision_nodes.has(id):
		return
	var n = vision_nodes[id]
	if n.has_method("set_vision_state"):
		n.set_vision_state(state)
	else:
		n.set_meta("vision_state", state)
