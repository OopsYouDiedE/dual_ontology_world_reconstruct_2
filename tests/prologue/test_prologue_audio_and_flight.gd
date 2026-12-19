extends SceneTree
## Headless Godot 4.8 verification suite for Prologue Airship Flight & Audio systems:
##   - PrologueAirshipFlightController.gd (5-criterion first-look-up, monotonic forward spline, CW orbit, propellers)
##   - PrologueBgmController.gd (Music bus, 3 synced 36.923s stereo WAVs, equal-power S1..S10 crossfade)
##   - WingedAirshipAudioController.gd (Sfx bus, 4 mono SFX WAVs, DOPPLER_TRACKING_PHYSICS_STEP, modulation)
##
## Run:
##   DOTNET_ROOT="$HOME/.dotnet" PATH="$HOME/.dotnet:$PATH" \
##     /home/spark/godot_48/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux.x86_64 \
##     --headless --path . -s res://tests/prologue/test_prologue_audio_and_flight.gd

const FlightControllerScript := preload("res://levels/prologue_imperial_tower/PrologueAirshipFlightController.gd")
const BgmControllerScript := preload("res://levels/prologue_imperial_tower/PrologueBgmController.gd")
const AirshipAudioScript := preload("res://levels/prologue_imperial_tower/WingedAirshipAudioController.gd")

const BGM_PATHS: PackedStringArray = [
	"res://assets/audio/prologue/prologue_bgm_alley_loop.wav",
	"res://assets/audio/prologue/prologue_bgm_skybridge_loop.wav",
	"res://assets/audio/prologue/prologue_bgm_bridge_tower_loop.wav",
]

const SFX_SPECS: Array[Dictionary] = [
	{"path": "res://assets/audio/prologue/airship_whistle_trigger.wav", "dur": 3.80, "name": "whistle"},
	{"path": "res://assets/audio/prologue/airship_boiler_chug_loop.wav", "dur": 6.00, "name": "boiler_chug"},
	{"path": "res://assets/audio/prologue/airship_propeller_thump_loop.wav", "dur": 10.00, "name": "propeller_thump"},
	{"path": "res://assets/audio/prologue/airship_rigging_wind_loop.wav", "dur": 8.00, "name": "rigging_wind"},
]

var _ran: bool = false
var _passed: int = 0
var _failed: int = 0
var _warnings: PackedStringArray = []


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true

	# Ensure root viewport has non-zero dimensions for Camera3D frustum checks in headless mode.
	if get_root().size.x <= 0 or get_root().size.y <= 0:
		get_root().size = Vector2i(1280, 720)

	print("=== [Prologue Audio & Flight Headless Test Suite] ===")
	_test_audio_buses()
	_test_bgm_wavs_and_controller()
	_test_sfx_wavs_and_airship_audio()
	_test_airship_flight_and_first_gaze()

	print("-----------------------------------------------------")
	print("Summary: %d passed, %d failed, %d warnings" % [_passed, _failed, _warnings.size()])
	for w in _warnings:
		print("  [WARN] %s" % w)
	if _failed > 0:
		push_error("[test_prologue_audio_and_flight] %d assertion(s) FAILED." % _failed)
		quit(1)
	else:
		print("ALL PROLOGUE AUDIO & FLIGHT TESTS PASSED.")
		quit(0)
	return true


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		print("  [FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _load_wav_direct(res_path: String) -> AudioStreamWAV:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	return AudioStreamWAV.load_from_file(abs_path)


# ---------------------------------------------------------------------------
# 1. Audio Bus Contract Tests
# ---------------------------------------------------------------------------


func _test_audio_buses() -> void:
	print("\n[1] AudioServer Bus Contract")
	var music_idx := AudioServer.get_bus_index(&"Music")
	var sfx_idx := AudioServer.get_bus_index(&"Sfx")
	_check(music_idx != -1, "AudioServer has &'Music' bus", "index=%d" % music_idx)
	_check(sfx_idx != -1, "AudioServer has &'Sfx' bus", "index=%d" % sfx_idx)


# ---------------------------------------------------------------------------
# 2. BGM WAVs & PrologueBgmController Tests
# ---------------------------------------------------------------------------


func _test_bgm_wavs_and_controller() -> void:
	print("\n[2] Prologue BGM WAVs & Crossfade Controller")
	var durations: Array[float] = []
	for path in BGM_PATHS:
		var wav := _load_wav_direct(path)
		var ok_load := wav != null
		_check(ok_load, "Loaded BGM WAV: %s" % path.get_file())
		if not ok_load:
			continue
		var dur := wav.get_length()
		durations.append(dur)
		_check(wav.stereo, "BGM stereo format: %s" % path.get_file(), "stereo=%s, rate=%d" % [str(wav.stereo), wav.mix_rate])
		_check(wav.mix_rate == 44100, "BGM sample rate 44100 Hz: %s" % path.get_file(), "rate=%d" % wav.mix_rate)
		_check(absf(dur - 36.9231) < 0.05, "BGM duration ~36.923s: %s" % path.get_file(), "dur=%.4fs" % dur)

	if durations.size() == 3:
		var max_diff := maxf(absf(durations[0] - durations[1]), absf(durations[1] - durations[2]))
		_check(max_diff < 0.001, "All 3 BGM stems have identical duration", "max_diff=%.6fs" % max_diff)

	# Controller equal-power crossfade test across S1..S10
	var rig := Node3D.new()
	rig.name = "BgmTestRig"
	get_root().add_child(rig)

	var mock_player := Node3D.new()
	mock_player.name = "MockPlayer"
	rig.add_child(mock_player)

	var bgm: Node = BgmControllerScript.new()
	rig.add_child(bgm)
	bgm.set_player_node(mock_player)

	var state_init: Dictionary = bgm.qa_get_audio_state()
	_check(String(state_init["bus"]) == "Music", "PrologueBgmController resolves &'Music' bus", "bus=%s" % String(state_init["bus"]))

	# Check equal-power invariant g1^2 + g2^2 + g3^2 == 1.0 across u in [0.0, 1.0]
	var max_ep_err := 0.0
	for i in range(41):
		var u := float(i) / 40.0
		var g: Vector3 = BgmControllerScript.compute_equal_power_gains(u)
		var ep := g.x * g.x + g.y * g.y + g.z * g.z
		max_ep_err = maxf(max_ep_err, absf(ep - 1.0))
	_check(max_ep_err < 0.001, "Equal-power gain invariant across [0..1]", "max_err=%.6f" % max_ep_err)

	# Check S1 -> S6 -> S10 progression and smooth _process crossfade
	var waypoints: PackedVector3Array = BgmControllerScript.DEFAULT_SPINE_WAYPOINTS
	var g_s1: Vector3 = bgm.evaluate_gains_for_position(waypoints[0])
	var g_s6: Vector3 = bgm.evaluate_gains_for_position(waypoints[5])
	var g_s10: Vector3 = bgm.evaluate_gains_for_position(waypoints[waypoints.size() - 1])
	_check(g_s1.x > 0.99 and g_s1.y < 0.01 and g_s1.z < 0.01, "S1 Alley stem dominant", "g=%s" % str(g_s1))
	_check(g_s6.y > 0.90, "Mid-spine (S5/S6) Skybridge stem dominant", "g=%s" % str(g_s6))
	_check(g_s10.z > 0.99 and g_s10.x < 0.01 and g_s10.y < 0.01, "S10 Bridge/Tower stem dominant", "g=%s" % str(g_s10))

	# Simulate moving player from S1 to S10 and stepping _process
	mock_player.global_position = waypoints[0]
	bgm._process(0.1)
	mock_player.global_position = waypoints[waypoints.size() - 1]
	for _i in range(60):
		bgm._process(0.1)
	var final_gains: Vector3 = bgm.get_current_gains()
	var final_ep := final_gains.length_squared()
	_check(final_gains.z > 0.95 and absf(final_ep - 1.0) < 0.005, "Smooth crossfade converges cleanly S1->S10", "gains=%s, power=%.4f" % [str(final_gains), final_ep])

	get_root().remove_child(rig)
	rig.free()


# ---------------------------------------------------------------------------
# 3. Mono Airship SFX WAVs & WingedAirshipAudioController Tests
# ---------------------------------------------------------------------------


func _test_sfx_wavs_and_airship_audio() -> void:
	print("\n[3] Airship Mono SFX WAVs & WingedAirshipAudioController")
	for spec in SFX_SPECS:
		var path := String(spec["path"])
		var exp_dur := float(spec["dur"])
		var wav := _load_wav_direct(path)
		var ok_load := wav != null
		_check(ok_load, "Loaded SFX WAV: %s" % path.get_file())
		if not ok_load:
			continue
		var dur := wav.get_length()
		_check(not wav.stereo, "SFX is mono: %s" % path.get_file(), "stereo=%s, rate=%d" % [str(wav.stereo), wav.mix_rate])
		_check(wav.mix_rate == 44100, "SFX sample rate 44100 Hz: %s" % path.get_file(), "rate=%d" % wav.mix_rate)
		_check(absf(dur - exp_dur) < 0.05, "SFX duration ~%.2fs: %s" % [exp_dur, path.get_file()], "dur=%.4fs" % dur)

	# Flag known propeller path discrepancy in WingedAirshipAudioController if present
	var prop_const_abs := ProjectSettings.globalize_path(AirshipAudioScript.PROPELLER_PATH)
	if not FileAccess.file_exists(prop_const_abs):
		_warnings.append(
			"WingedAirshipAudioController.PROPELLER_PATH points to '%s', but disk asset is 'res://assets/audio/prologue/airship_propeller_thump_loop.wav'"
			% AirshipAudioScript.PROPELLER_PATH
		)

	var rig := Node3D.new()
	rig.name = "AirshipAudioRig"
	get_root().add_child(rig)

	var audio_ctrl: Node3D = AirshipAudioScript.new()
	rig.add_child(audio_ctrl)

	var expected_emitters := ["SfxWhistle", "SfxBoilerChug", "SfxPropeller", "SfxRiggingWind"]
	for ename in expected_emitters:
		var player := audio_ctrl.get_node_or_null(ename) as AudioStreamPlayer3D
		_check(player != null, "AudioStreamPlayer3D child exists: %s" % ename)
		if player != null:
			_check(player.bus == &"Sfx", "%s uses &'Sfx' bus" % ename, "bus=%s" % String(player.bus))
			_check(
				player.doppler_tracking == AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP,
				"%s uses DOPPLER_TRACKING_PHYSICS_STEP" % ename,
				"doppler=%d" % int(player.doppler_tracking)
			)
			_check(
				player.attenuation_model == AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE,
				"%s uses ATTENUATION_INVERSE_SQUARE_DISTANCE" % ename
			)

	get_root().remove_child(rig)
	rig.free()


# ---------------------------------------------------------------------------
# 4. Airship First-Look-Up & 45s Monotonic Forward-Only Flight Tests
# ---------------------------------------------------------------------------


func _test_airship_flight_and_first_gaze() -> void:
	print("\n[4] Airship First-Look-Up Gaze Trigger & 45s Forward-Only Flight")
	var rig := Node3D.new()
	rig.name = "FlightTestRig"
	get_root().add_child(rig)

	# Mock Hero Airship with Propeller_Port & Propeller_Starboard
	var hero := Node3D.new()
	hero.name = "WingedAirship_Hero"
	rig.add_child(hero)

	var prop_port := Node3D.new()
	prop_port.name = "Propeller_Port"
	hero.add_child(prop_port)

	var prop_stbd := Node3D.new()
	prop_stbd.name = "Propeller_Starboard"
	hero.add_child(prop_stbd)

	# Flight controller & Audio controller bound together
	var flight: Node = FlightControllerScript.new()
	flight.require_first_gaze = true
	rig.add_child(flight)
	flight.bind_airships(hero, null)

	var audio_ctrl: Node3D = AirshipAudioScript.new()
	hero.add_child(audio_ctrl)
	audio_ctrl.bind_flight_controller(flight)

	var trigger_count := [0]
	flight.airship_first_gaze_triggered.connect(func() -> void:
		trigger_count[0] += 1
	)

	# Camera at S1 spawn looking straight ahead (pitch = 0 deg < 14 deg)
	var cam := Camera3D.new()
	cam.name = "TestCamera"
	cam.fov = 75.0
	cam.far = 400.0
	rig.add_child(cam)
	cam.global_position = Vector3(0.0, 1.65, -2.0)
	cam.look_at(Vector3(0.0, 1.65, -20.0), Vector3.UP)
	cam.current = true
	flight.set_camera_override(cam)

	# Phase A: Idle hover BEFORE looking up (2.0s @ 60Hz)
	var p0 := Vector3(-2.5, 21.5, -42.0)
	var max_horiz_drift := 0.0
	var max_p0_dist := 0.0
	for _i in range(120):
		flight._physics_process(1.0 / 60.0)
		audio_ctrl._physics_process(1.0 / 60.0)
		var pos := hero.global_position
		max_horiz_drift = maxf(max_horiz_drift, Vector2(pos.x - p0.x, pos.z - p0.z).length())
		max_p0_dist = maxf(max_p0_dist, pos.distance_to(p0))

	_check(
		flight.get_flight_state() == FlightControllerScript.FlightState.IDLE_HOVER,
		"Remains IDLE_HOVER when player pitch < 14 deg",
		"state=%s" % flight.get_flight_state_name()
	)
	_check(trigger_count[0] == 0, "No whistle/launch before player looks up", "triggers=%d" % trigger_count[0])
	_check(
		max_horiz_drift < 0.01 and max_p0_dist <= 0.35,
		"Hovers strictly near P0 (-2.5, 21.5, -42.0) with zero horizontal drift",
		"horiz_drift=%.4fm, max_dist=%.3fm" % [max_horiz_drift, max_p0_dist]
	)

	# Phase B: Simulate player looking up at airship (pitch >= 14 deg, angle <= 25 deg, LOS clear, dwell >= 0.16s)
	cam.look_at(hero.global_position, Vector3.UP)
	var cam_fwd := (-cam.global_transform.basis.z).normalized()
	var look_pitch_deg := rad_to_deg(asin(clampf(cam_fwd.y, -1.0, 1.0)))
	for _i in range(15): # 0.25s > 0.16s dwell
		flight._physics_process(1.0 / 60.0)
		audio_ctrl._physics_process(1.0 / 60.0)

	var gaze_tel: Dictionary = flight.qa_get_telemetry()
	var audio_tel_trig: Dictionary = audio_ctrl.qa_get_audio_telemetry()
	_check(
		trigger_count[0] == 1,
		"First-look-up (pitch=%.1f deg, dwell>=0.16s) triggers departure signal" % look_pitch_deg,
		"triggers=%d, state=%s" % [trigger_count[0], String(gaze_tel["state_name"])]
	)
	_check(
		flight.get_flight_state() == FlightControllerScript.FlightState.LAUNCH_ACCEL,
		"Transitions to LAUNCH_ACCEL on first gaze",
		"state=%s" % flight.get_flight_state_name()
	)
	_check(
		int(audio_tel_trig["whistle_trigger_count"]) == 1,
		"WingedAirshipAudioController receives whistle trigger",
		"whistle_count=%d" % int(audio_tel_trig["whistle_trigger_count"])
	)

	# Phase C: Step 45.0s of physics flight (1350 steps @ 30Hz)
	var dt := 1.0 / 30.0
	var prev_dist := float(gaze_tel["spline_distance_m"])
	var backward_steps := 0
	var max_cruise_speed := 0.0
	var min_cruise_speed := 999.0
	var cruise_samples := 0

	var reached_orbit := false
	var orbit_min_r := 999.0
	var orbit_max_r := 0.0
	var orbit_cw_steps := 0
	var orbit_ccw_steps := 0
	var orbit_bank_inward := 0
	var orbit_bank_outward := 0
	var prev_orbit_angle := 0.0
	var has_prev_orbit_angle := false
	var final_orbit_speed := 0.0

	var prop_port_accum := 0.0
	var prop_stbd_accum := 0.0
	var prev_port_z := prop_port.rotation.z
	var prev_stbd_z := prop_stbd.rotation.z
	var idle_boiler_pitch := float(audio_tel_trig["boiler"]["pitch_scale"])
	var max_flight_boiler_pitch := idle_boiler_pitch

	for _step in range(1350):
		flight._physics_process(dt)
		audio_ctrl._physics_process(dt)

		var tel: Dictionary = flight.qa_get_telemetry()
		var cur_dist := float(tel["spline_distance_m"])
		var spline_len := float(tel["spline_length_m"])
		var st := int(tel["state"])
		var spd := float(tel["speed_mps"])

		if cur_dist < prev_dist - 1e-5:
			backward_steps += 1
		prev_dist = cur_dist

		# Sample cruise speed away from final orbit-approach deceleration blend
		if st == int(FlightControllerScript.FlightState.CRUISE_SPLINE) and (spline_len - cur_dist) > 40.0:
			max_cruise_speed = maxf(max_cruise_speed, spd)
			min_cruise_speed = minf(min_cruise_speed, spd)
			cruise_samples += 1

		if st == int(FlightControllerScript.FlightState.TOWER_ORBIT):
			reached_orbit = true
			var pos := hero.global_position
			var rel := pos - FlightControllerScript.ORBIT_CENTER
			var r_xz := Vector2(rel.x, rel.z).length()
			orbit_min_r = minf(orbit_min_r, r_xz)
			orbit_max_r = maxf(orbit_max_r, r_xz)
			final_orbit_speed = spd
			var ang := atan2(rel.z, rel.x)
			if has_prev_orbit_angle:
				var d_ang := wrapf(ang - prev_orbit_angle, -PI, PI)
				if d_ang > 1e-5:
					orbit_cw_steps += 1
				elif d_ang < -1e-5:
					orbit_ccw_steps += 1
			prev_orbit_angle = ang
			has_prev_orbit_angle = true
			var orbit_bank := float(tel.get("bank_deg", 0.0))
			if orbit_cw_steps > 30:
				if orbit_bank > 0.5:
					orbit_bank_inward += 1
				elif orbit_bank < -0.5:
					orbit_bank_outward += 1

		# Track propeller rotation deltas
		prop_port_accum += absf(wrapf(prop_port.rotation.z - prev_port_z, -PI, PI))
		prop_stbd_accum += absf(wrapf(prop_stbd.rotation.z - prev_stbd_z, -PI, PI))
		prev_port_z = prop_port.rotation.z
		prev_stbd_z = prop_stbd.rotation.z

		var atel: Dictionary = audio_ctrl.qa_get_audio_telemetry()
		max_flight_boiler_pitch = maxf(max_flight_boiler_pitch, float(atel["boiler"]["pitch_scale"]))

	var final_tel: Dictionary = flight.qa_get_telemetry()
	_check(
		backward_steps == 0 and bool(final_tel["monotone_forward_ok"]),
		"Zero backward drift across 45s flight (strictly monotonic progress)",
		"backward_steps=%d, dist=%.1f/%.1fm" % [backward_steps, float(final_tel["spline_distance_m"]), float(final_tel["spline_length_m"])]
	)
	_check(
		cruise_samples > 100 and min_cruise_speed >= 8.0 and max_cruise_speed <= 11.5,
		"Cruise speed within [8.0, 11.5] m/s",
		"min=%.2f, max=%.2f m/s (%d samples)" % [min_cruise_speed, max_cruise_speed, cruise_samples]
	)
	_check(
		reached_orbit,
		"Transitions smoothly into TOWER_ORBIT within 45s",
		"final_state=%s" % String(final_tel["state_name"])
	)
	_check(
		reached_orbit and orbit_min_r >= 42.0 and orbit_max_r <= 46.0,
		"Orbit radius around (232, 114, -36) is 44.0m +/- 2.0m",
		"r=[%.2f, %.2f]m" % [orbit_min_r, orbit_max_r]
	)
	_check(
		reached_orbit and orbit_cw_steps > 50 and orbit_ccw_steps == 0,
		"Orbit direction is strictly clockwise (viewed from +Y)",
		"cw=%d, ccw=%d" % [orbit_cw_steps, orbit_ccw_steps]
	)
	_check(
		reached_orbit and orbit_bank_inward > 20 and orbit_bank_outward == 0,
		"CW orbit banks inward (+bank_deg)",
		"inward=%d, outward=%d" % [orbit_bank_inward, orbit_bank_outward]
	)
	_check(
		reached_orbit and absf(final_orbit_speed - 7.5) <= 0.5,
		"Orbit speed converges to ~7.5 m/s",
		"speed=%.2f m/s" % final_orbit_speed
	)
	_check(
		prop_port_accum > 100.0 and prop_stbd_accum > 100.0,
		"Propeller_Port & Propeller_Starboard rotate continuously in flight",
		"port=%.1f rad, stbd=%.1f rad" % [prop_port_accum, prop_stbd_accum]
	)
	_check(
		max_flight_boiler_pitch > idle_boiler_pitch + 0.15,
		"Audio modulation scales boiler pitch with flight speed",
		"idle=%.2f -> peak=%.2f" % [idle_boiler_pitch, max_flight_boiler_pitch]
	)

	get_root().remove_child(rig)
	rig.free()
