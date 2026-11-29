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

var _hour_hand: Node3D
var _minute_hand: Node3D
var _tick_audio: AudioStreamPlayer3D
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
	_show_reading()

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
	if system == null:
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

func _show_reading() -> void:
	if not is_instance_valid(_minute_hand) or reading < 0.0:
		return
	_minute_hand.rotation.z = -TAU * fposmod(reading, 60.0) / 60.0
	_hour_hand.rotation.z = -TAU * fposmod(reading, 720.0) / 720.0
