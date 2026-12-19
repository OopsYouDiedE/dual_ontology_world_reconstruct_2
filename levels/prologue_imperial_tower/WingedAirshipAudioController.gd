class_name WingedAirshipAudioController
extends Node3D
## 3D spatial audio controller mounted on the Hero Winged Steam Airship.
##
## Creates 4 AudioStreamPlayer3D children (SfxWhistle, SfxBoilerChug, SfxPropeller,
## SfxRiggingWind) on bus &"Sfx" using ATTENUATION_INVERSE_SQUARE_DISTANCE and
## DOPPLER_TRACKING_PHYSICS_STEP. Fires airship_whistle_trigger.wav strictly on
## PrologueAirshipFlightController.airship_first_gaze_triggered, and smoothly
## modulates boiler/propeller/wind pitch_scale and volume_db by state and speed.

const FlightController := preload("res://levels/prologue_imperial_tower/PrologueAirshipFlightController.gd")

const WHISTLE_PATH := "res://assets/audio/prologue/airship_whistle_trigger.wav"
const BOILER_CHUG_PATH := "res://assets/audio/prologue/airship_boiler_chug_loop.wav"
const PROPELLER_PATH := "res://assets/audio/prologue/airship_propeller_thump_loop.wav"
const RIGGING_WIND_PATH := "res://assets/audio/prologue/airship_rigging_wind_loop.wav"

const PREFERRED_BUS := &"Sfx"
const MAX_REF_SPEED_MPS := 10.5
const MOD_SMOOTH_TAU_SEC := 0.35
const MOD_DIRTY_EPS := 0.0005

## Spatial emitter tuning specs (unit_size, max_distance, max_db, attenuation_filter_cutoff_hz).
const EMITTER_SPECS: Dictionary = {
	"SfxWhistle": {
		"path": WHISTLE_PATH,
		"loop": false,
		"unit_size": 28.0,
		"max_distance": 320.0,
		"max_db": 0.0,
		"cutoff_hz": 6500.0,
		"filter_db": -12.0,
		"initial_db": -2.0,
	},
	"SfxBoilerChug": {
		"path": BOILER_CHUG_PATH,
		"loop": true,
		"unit_size": 18.0,
		"max_distance": 200.0,
		"max_db": 0.0,
		"cutoff_hz": 3200.0,
		"filter_db": -18.0,
		"initial_db": -14.0,
	},
	"SfxPropeller": {
		"path": PROPELLER_PATH,
		"loop": true,
		"unit_size": 20.0,
		"max_distance": 220.0,
		"max_db": 0.0,
		"cutoff_hz": 4200.0,
		"filter_db": -16.0,
		"initial_db": -16.0,
	},
	"SfxRiggingWind": {
		"path": RIGGING_WIND_PATH,
		"loop": true,
		"unit_size": 14.0,
		"max_distance": 160.0,
		"max_db": -4.0,
		"cutoff_hz": 5000.0,
		"filter_db": -15.0,
		"initial_db": -26.0,
	},
}

@export var flight_controller_path: NodePath

var _flight_controller: FlightController = null
var _sfx_whistle: AudioStreamPlayer3D = null
var _sfx_boiler_chug: AudioStreamPlayer3D = null
var _sfx_propeller: AudioStreamPlayer3D = null
var _sfx_rigging_wind: AudioStreamPlayer3D = null

var _audio_active: bool = false
var _whistle_trigger_count: int = 0
var _current_state: FlightController.FlightState = FlightController.FlightState.IDLE_HOVER
var _current_speed_mps: float = 0.0

var _boiler_pitch: float = 0.82
var _boiler_db: float = -14.0
var _prop_pitch: float = 0.72
var _prop_db: float = -16.0
var _wind_pitch: float = 0.85
var _wind_db: float = -26.0
var _last_applied_boiler_pitch: float = -1.0
var _last_applied_boiler_db: float = -999.0
var _last_applied_prop_pitch: float = -1.0
var _last_applied_prop_db: float = -999.0
var _last_applied_wind_pitch: float = -1.0
var _last_applied_wind_db: float = -999.0


static func _resolve_bus(preferred: StringName) -> StringName:
	if AudioServer.get_bus_index(preferred) != -1:
		return preferred
	return &"Master"


static func _is_audio_disabled() -> bool:
	return Engine.is_editor_hint() or DisplayServer.get_name() == "headless"


func _ready() -> void:
	_setup_emitters()
	_resolve_flight_controller()


func _physics_process(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	if is_instance_valid(_flight_controller):
		_current_state = _flight_controller.get_flight_state()
		_current_speed_mps = _flight_controller.get_current_speed_mps()

	_update_continuous_modulation(delta)


## Explicitly binds to a PrologueAirshipFlightController (called by PrologueImperialTower wiring).
func bind_flight_controller(controller: FlightController) -> void:
	if _flight_controller == controller:
		return
	if is_instance_valid(_flight_controller):
		if _flight_controller.airship_first_gaze_triggered.is_connected(_on_airship_first_gaze_triggered):
			_flight_controller.airship_first_gaze_triggered.disconnect(_on_airship_first_gaze_triggered)
		if _flight_controller.airship_state_changed.is_connected(_on_airship_state_changed):
			_flight_controller.airship_state_changed.disconnect(_on_airship_state_changed)

	_flight_controller = controller
	if is_instance_valid(_flight_controller):
		if not _flight_controller.airship_first_gaze_triggered.is_connected(_on_airship_first_gaze_triggered):
			_flight_controller.airship_first_gaze_triggered.connect(_on_airship_first_gaze_triggered)
		if not _flight_controller.airship_state_changed.is_connected(_on_airship_state_changed):
			_flight_controller.airship_state_changed.connect(_on_airship_state_changed)
		_current_state = _flight_controller.get_flight_state()
		_current_speed_mps = _flight_controller.get_current_speed_mps()


func qa_get_audio_telemetry() -> Dictionary:
	return {
		"audio_active": _audio_active,
		"bus": String(_resolve_bus(PREFERRED_BUS)),
		"whistle_trigger_count": _whistle_trigger_count,
		"state": int(_current_state),
		"speed_mps": _current_speed_mps,
		"boiler": {"pitch_scale": _boiler_pitch, "volume_db": _boiler_db},
		"propeller": {"pitch_scale": _prop_pitch, "volume_db": _prop_db},
		"rigging_wind": {"pitch_scale": _wind_pitch, "volume_db": _wind_db},
	}


func _setup_emitters() -> void:
	_audio_active = not _is_audio_disabled()
	var bus_name := _resolve_bus(PREFERRED_BUS)

	_sfx_whistle = _ensure_emitter("SfxWhistle", bus_name)
	_sfx_boiler_chug = _ensure_emitter("SfxBoilerChug", bus_name)
	_sfx_propeller = _ensure_emitter("SfxPropeller", bus_name)
	_sfx_rigging_wind = _ensure_emitter("SfxRiggingWind", bus_name)

	if not _audio_active:
		return

	# Start the 3 continuous loops; SfxWhistle is strictly triggered by airship_first_gaze_triggered.
	for loop_player in [_sfx_boiler_chug, _sfx_propeller, _sfx_rigging_wind]:
		if is_instance_valid(loop_player) and loop_player.stream != null and not loop_player.playing:
			loop_player.play()


func _ensure_emitter(emitter_name: String, bus_name: StringName) -> AudioStreamPlayer3D:
	var existing := get_node_or_null(emitter_name)
	var player: AudioStreamPlayer3D = existing as AudioStreamPlayer3D if existing is AudioStreamPlayer3D else AudioStreamPlayer3D.new()
	player.name = emitter_name

	var spec: Dictionary = EMITTER_SPECS[emitter_name]
	player.bus = bus_name
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	player.unit_size = float(spec["unit_size"])
	player.max_distance = float(spec["max_distance"])
	player.max_db = float(spec["max_db"])
	player.attenuation_filter_cutoff_hz = float(spec["cutoff_hz"])
	player.attenuation_filter_db = float(spec["filter_db"])
	player.volume_db = float(spec["initial_db"])

	if _audio_active:
		var path := String(spec["path"])
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				if bool(spec["loop"]):
					stream = _ensure_wav_looping(stream)
				player.stream = stream
		else:
			push_warning("[WingedAirshipAudioController] Pending SFX not found: %s" % path)

	if player.get_parent() == null:
		add_child(player)
	return player


func _exit_tree() -> void:
	if is_instance_valid(_flight_controller):
		if _flight_controller.airship_first_gaze_triggered.is_connected(_on_airship_first_gaze_triggered):
			_flight_controller.airship_first_gaze_triggered.disconnect(_on_airship_first_gaze_triggered)
		if _flight_controller.airship_state_changed.is_connected(_on_airship_state_changed):
			_flight_controller.airship_state_changed.disconnect(_on_airship_state_changed)
	_flight_controller = null
	for player in [_sfx_whistle, _sfx_boiler_chug, _sfx_propeller, _sfx_rigging_wind]:
		if is_instance_valid(player):
			player.stop()
	_sfx_whistle = null
	_sfx_boiler_chug = null
	_sfx_propeller = null
	_sfx_rigging_wind = null
	_audio_active = false


func _ensure_wav_looping(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav = wav.duplicate() as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = -1
			return wav
	return stream


func _resolve_flight_controller() -> void:
	if not flight_controller_path.is_empty():
		var node := get_node_or_null(flight_controller_path)
		if node is FlightController:
			bind_flight_controller(node as FlightController)
			return
	var root := get_parent()
	while root != null:
		for child in root.get_children():
			if child is FlightController:
				bind_flight_controller(child as FlightController)
				return
		root = root.get_parent()


func _on_airship_first_gaze_triggered() -> void:
	_whistle_trigger_count += 1
	if not _audio_active or not is_instance_valid(_sfx_whistle):
		return
	if _sfx_whistle.stream != null:
		_sfx_whistle.pitch_scale = 1.0
		_sfx_whistle.volume_db = float(EMITTER_SPECS["SfxWhistle"]["initial_db"])
		_sfx_whistle.play(0.0)


func _on_airship_state_changed(_old_state: FlightController.FlightState, new_state: FlightController.FlightState) -> void:
	_current_state = new_state


func _update_continuous_modulation(delta: float) -> void:
	var speed_01 := clampf(_current_speed_mps / MAX_REF_SPEED_MPS, 0.0, 1.0)
	var target_boiler_pitch := lerpf(0.82, 1.16, speed_01)
	var target_boiler_db := lerpf(-14.0, -5.0, speed_01)
	var target_prop_pitch := lerpf(0.72, 1.32, speed_01)
	var target_prop_db := lerpf(-16.0, -4.5, speed_01)
	var target_wind_pitch := lerpf(0.85, 1.28, speed_01)
	var target_wind_db := -26.0 if _current_state == FlightController.FlightState.IDLE_HOVER else lerpf(-26.0, -7.5, pow(speed_01, 1.25))

	match _current_state:
		FlightController.FlightState.IDLE_HOVER:
			target_boiler_pitch = 0.82
			target_boiler_db = -14.0
			target_prop_pitch = 0.72
			target_prop_db = -16.0
			target_wind_pitch = 0.85
			target_wind_db = -26.0
		FlightController.FlightState.LAUNCH_ACCEL:
			# Extra boiler steam surge during 3.0s launch acceleration.
			target_boiler_pitch = lerpf(0.92, 1.22, speed_01)
			target_boiler_db = lerpf(-9.5, -3.5, speed_01)
		FlightController.FlightState.TOWER_ORBIT:
			# Steady majestic patrol cadence around Imperial Tower.
			target_boiler_db -= 1.0
			target_wind_db -= 1.5

	var alpha := 1.0 - exp(-delta / MOD_SMOOTH_TAU_SEC)
	_boiler_pitch = lerpf(_boiler_pitch, target_boiler_pitch, alpha)
	_boiler_db = lerpf(_boiler_db, target_boiler_db, alpha)
	_prop_pitch = lerpf(_prop_pitch, target_prop_pitch, alpha)
	_prop_db = lerpf(_prop_db, target_prop_db, alpha)
	_wind_pitch = lerpf(_wind_pitch, target_wind_pitch, alpha)
	_wind_db = lerpf(_wind_db, target_wind_db, alpha)

	if is_instance_valid(_sfx_boiler_chug):
		var bp := clampf(_boiler_pitch, 0.4, 2.0)
		if absf(bp - _last_applied_boiler_pitch) > MOD_DIRTY_EPS:
			_sfx_boiler_chug.pitch_scale = bp
			_last_applied_boiler_pitch = bp
		if absf(_boiler_db - _last_applied_boiler_db) > MOD_DIRTY_EPS:
			_sfx_boiler_chug.volume_db = _boiler_db
			_last_applied_boiler_db = _boiler_db
	if is_instance_valid(_sfx_propeller):
		var pp := clampf(_prop_pitch, 0.4, 2.0)
		if absf(pp - _last_applied_prop_pitch) > MOD_DIRTY_EPS:
			_sfx_propeller.pitch_scale = pp
			_last_applied_prop_pitch = pp
		if absf(_prop_db - _last_applied_prop_db) > MOD_DIRTY_EPS:
			_sfx_propeller.volume_db = _prop_db
			_last_applied_prop_db = _prop_db
	if is_instance_valid(_sfx_rigging_wind):
		var wp := clampf(_wind_pitch, 0.4, 2.0)
		if absf(wp - _last_applied_wind_pitch) > MOD_DIRTY_EPS:
			_sfx_rigging_wind.pitch_scale = wp
			_last_applied_wind_pitch = wp
		if absf(_wind_db - _last_applied_wind_db) > MOD_DIRTY_EPS:
			_sfx_rigging_wind.volume_db = _wind_db
			_last_applied_wind_db = _wind_db
