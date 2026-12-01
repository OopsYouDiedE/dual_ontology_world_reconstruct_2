@tool
class_name CorridorClock3D
extends "res://world/instruments/EnvSensor3D.gd"
## A corridor wall clock (rule 08): a precision instrument that follows the local time rate
## (axiom IV). Against the clock tower it shows what no co-located watch can: out of step where
## time_rate drifts, stopped where it is ~0. A stopped clock also stops ticking (the room's
## background tick drops out). Faces +Z; hangs on a wall at `hang_height`.

signal stopped_changed(is_stopped: bool)

@export_range(0.15, 0.6, 0.01) var face_radius := 0.24:
	set(v): face_radius = v; _build()
## Clock reading at level start, minutes after midnight; −1 = in step with the tower.
@export var start_reading := -1.0

## Displayed time (minutes after midnight).
var reading := -1.0
var stopped := false
var ticking := true
const EnvAudio := preload("res://framework/environment/EnvAudioSynth.gd")

## Violation consequence (rule 08): the hands whirl, then lock on one wrong reading.
var scrambling := false
var locked := false
var spun := 0.0
## A pocket-watch comparison is on the face: a red pair of hands at the watch's time.
var comparing := false
var _hour_hand: Node3D
var _minute_hand: Node3D
var _ref_hour: Node3D
var _ref_minute: Node3D
var _tick_audio: AudioStreamPlayer3D
var _compare_minutes := -1.0
var _compare_tween: Tween
var _scramble_tween: Tween
var _last_t := -1.0

func _ready() -> void:
	super._ready()
	_build()
	if not Engine.is_editor_hint():
		_tick_audio = AudioStreamPlayer3D.new()
		_tick_audio.name = "ClockTickAudio"
		_tick_audio.stream = EnvAudio.clock_tick()
		_tick_audio.unit_size = 3.0
		_tick_audio.max_distance = 11.0
		_tick_audio.volume_db = -14.0
		add_child(_tick_audio)
		_tick_audio.play()

func _build() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.has_meta(&"_structure_generated"):
			remove_child(c)
			c.queue_free()
	var brass := GothicHallPiece3D.mat("brass")
	var rim := MeshInstance3D.new()
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = face_radius + 0.03
	rim_mesh.bottom_radius = face_radius + 0.03
	rim_mesh.height = 0.06
	rim.mesh = rim_mesh
	rim.material_override = brass
	rim.rotation.x = PI * 0.5
	generated(rim)
	var face := MeshInstance3D.new()
	var face_mesh := CylinderMesh.new()
	face_mesh.top_radius = face_radius
	face_mesh.bottom_radius = face_radius
	face_mesh.height = 0.065
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.93, 0.9, 0.82)
	face.mesh = face_mesh
	face.material_override = paper
	face.rotation.x = PI * 0.5
	face.position.z = 0.002
	generated(face)
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.08, 0.07, 0.06)
	for i in 12:
		var tick := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.012, 0.035 if i % 3 == 0 else 0.02, 0.005)
		tick.mesh = tm
		tick.material_override = ink
		var a := TAU * i / 12.0
		tick.position = Vector3(sin(a), cos(a), 0) * (face_radius - 0.03) + Vector3(0, 0, 0.037)
		tick.rotation.z = -a
		generated(tick)
	_hour_hand = _hand(face_radius * 0.5, 0.018, ink)
	_minute_hand = _hand(face_radius * 0.82, 0.01, ink)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.78, 0.1, 0.08)
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ref_hour = _hand(face_radius * 0.45, 0.012, red)
	_ref_minute = _hand(face_radius * 0.9, 0.007, red)
	_ref_hour.position.z = 0.047
	_ref_minute.position.z = 0.049
	_show_reading()
	_show_reference()

func _hand(length: float, w: float, m: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position.z = 0.042
	generated(pivot)
	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, length, 0.004)
	bar.mesh = bm
	bar.material_override = m
	bar.position.y = length * 0.5
	pivot.add_child(bar)
	return pivot

func _on_env(s: EnvSample) -> void:
	if system == null or scrambling or locked:
		return
	var t: float = system.elapsed
	if reading < 0.0 or _last_t < 0.0 or t < _last_t:
		reading = system.clock_minutes() if start_reading < 0.0 else start_reading
	else:
		reading += (t - _last_t) / system.seconds_per_minute() * s.time_rate
	_last_t = t
	var was := stopped
	stopped = s.time_rate < 0.02
	ticking = not stopped
	if _tick_audio != null:
		if stopped and _tick_audio.playing:
			_tick_audio.stop()
		elif not stopped and not _tick_audio.playing:
			_tick_audio.play()
	if was != stopped:
		stopped_changed.emit(stopped)
	_show_reading()

## In step with the tower within half a minute.
func in_step() -> bool:
	return system != null and absf(reading - system.clock_minutes()) < 0.5

func reading_text() -> String:
	var m := int(floor(reading))
	return "%02d:%02d" % [(m / 60) % 24, m % 60]

## Reading the watch against this clock: its red hands show the pocket watch's (tower) time.
func compare(seconds := 3.0) -> void:
	if system == null:
		return
	_compare_minutes = system.clock_minutes()
	comparing = true
	_show_reference()
	if _compare_tween != null:
		_compare_tween.kill()
	_compare_tween = create_tween()
	_compare_tween.tween_interval(seconds)
	_compare_tween.tween_callback(end_compare)

func end_compare() -> void:
	if _compare_tween != null:
		_compare_tween.kill()
	comparing = false
	_show_reference()

## Minutes after midnight the red hands show (-1 when not comparing).
func reference_minutes() -> float:
	return _compare_minutes if comparing else -1.0

func _show_reference() -> void:
	if not is_instance_valid(_ref_minute):
		return
	_ref_hour.visible = comparing
	_ref_minute.visible = comparing
	if comparing:
		_ref_minute.rotation.z = -TAU * fposmod(_compare_minutes, 60.0) / 60.0
		_ref_hour.rotation.z = -TAU * fposmod(_compare_minutes, 720.0) / 720.0

## The hands whirl for `seconds`, winding down onto `lock_to` (minutes after midnight), and stay.
func scramble(seconds: float, lock_to: float) -> void:
	if reading < 0.0:
		reading = system.clock_minutes() if system != null else 0.0
	if _scramble_tween != null:
		_scramble_tween.kill()
	var from := reading
	var target := lock_to + 720.0 * ceilf((from + 600.0 - lock_to) / 720.0)
	spun = (target - from) / 60.0
	scrambling = true
	locked = false
	_scramble_tween = create_tween()
	_scramble_tween.tween_method(func(k: float):
		reading = lerpf(from, target, 1.0 - pow(1.0 - k, 2.0))
		_show_reading(), 0.0, 1.0, maxf(0.05, seconds))
	_scramble_tween.tween_callback(func():
		scrambling = false
		locked = true
		reading = fposmod(lock_to, 1440.0)
		_show_reading())

## New episode: the clock follows its field again.
func release_scramble() -> void:
	if _scramble_tween != null:
		_scramble_tween.kill()
	scrambling = false
	locked = false
	spun = 0.0
	reading = -1.0
	_last_t = -1.0

func _show_reading() -> void:
	if not is_instance_valid(_minute_hand) or reading < 0.0:
		return
	_minute_hand.rotation.z = -TAU * fposmod(reading, 60.0) / 60.0
	_hour_hand.rotation.z = -TAU * fposmod(reading, 720.0) / 720.0
