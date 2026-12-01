@tool
class_name EnvBoundaryEmitter3D
extends "res://world/environment/EnvFieldPiece3D.gd"
## The outer boundary pushing through (axiom V): a ship's horn or surf that reaches inside
## before anything else. Pulses give a 1.5–2.0 s wind-up (the window frame trembles) before the
## sound; tidal swells rise and fall; a constant drone never stops and has to be shut out with
## the shutter. Looking out of the linked window while the pressure is up (H2) or carrying a
## drift item inside (H5) is what pulls the two sides together; the sound itself is harmless.

enum Rhythm { PULSE, TIDAL, CONSTANT }

@export var rhythm: Rhythm = Rhythm.PULSE:
	set(v): rhythm = v; mesh_changed()
@export_enum("horn", "surf") var sound := "horn":
	set(v): sound = v; mesh_changed()
@export_range(1.0, 40.0, 0.1) var radius := 9.0:
	set(v): radius = v; shape_changed(); _field_changed()
@export_range(0.0, 1.0, 0.01) var strength := 1.0
@export_range(4.0, 600.0, 0.5) var period := 45.0
@export_range(1.0, 60.0, 0.5) var pulse_length := 6.0
@export_range(1.5, 2.0, 0.05) var telegraph_seconds := 1.8
@export_range(0.0, 600.0, 0.5) var phase_offset := 6.0
## The window this pressure is felt at (trembles during the wind-up) and the shutter that
## blocks the view of it (a LevelMover3D: open pose = shutter drawn).
@export var window_path: NodePath
@export var shutter_path: NodePath

const EnvAudio := preload("res://framework/environment/EnvAudioSynth.gd")

## Consequence override (H2 / H5): the pressure stays at its peak while true.
var forced := false

var _shake_base := Transform3D()
var _shaking := false
var _audio: AudioStreamPlayer3D
var _was_sounding := false

func env_kind() -> String:
	return "boundary"

func env_color() -> Color:
	return Color(0.45, 0.7, 1.0)

func plan_label() -> String:
	var what: String = ("汽笛" if sound == "horn" else "涛声") + ["脉冲", "潮汐", "常驻"][rhythm]
	return "%s · 半径 %.0f m" % [what, radius]

## {pressure 0..1, sound, telegraph}
func env_boundary(p: Vector3, t: float) -> Dictionary:
	var fall := clampf(1.0 - p.distance_to(global_position) / radius, 0.0, 1.0)
	if fall <= 0.0:
		return {}
	var env := envelope(t)
	return {"pressure": env.pressure * strength * fall, "sound": sound if env.pressure > 0.25 else "",
		"telegraph": env.telegraph and fall > 0.0}

func envelope(t: float) -> Dictionary:
	if forced:
		return {"pressure": 1.0, "telegraph": false}
	match rhythm:
		Rhythm.TIDAL:
			return {"pressure": 0.5 + 0.5 * sin(TAU * (t + phase_offset) / period), "telegraph": false}
		Rhythm.CONSTANT:
			return {"pressure": 1.0, "telegraph": false}
	var local := fposmod(t + phase_offset, period)
	if local < telegraph_seconds:
		return {"pressure": 0.2 * local / telegraph_seconds, "telegraph": true}
	if local < telegraph_seconds + pulse_length:
		return {"pressure": 1.0, "telegraph": false}
	return {"pressure": 0.0, "telegraph": false}

## True when the shutter of the linked window is drawn (the view is physically blocked).
func view_blocked() -> bool:
	var sh := get_node_or_null(shutter_path)
	return sh != null and bool(sh.get("is_open"))

func linked_window() -> Node3D:
	return get_node_or_null(window_path) as Node3D

func _ensure_audio() -> void:
	if _audio != null or Engine.is_editor_hint() or not is_inside_tree():
		return
	_audio = AudioStreamPlayer3D.new()
	_audio.name = "BoundaryAudio"
	_audio.unit_size = maxf(4.0, radius * 0.6)
	_audio.max_distance = radius * 1.6
	_audio.volume_db = -8.0
	add_child(_audio)

func env_tick(sys, _dt: float) -> void:
	if Engine.is_editor_hint():
		return
	var env := envelope(sys.elapsed)
	_ensure_audio()
	if _audio != null:
		var sounding := float(env.pressure) > 0.25
		if sounding and not _was_sounding:
			_audio.stream = EnvAudio.foghorn() if sound == "horn" else EnvAudio.surf()
			_audio.play()
		elif not sounding and _was_sounding and sound == "surf":
			_audio.stop()
		_was_sounding = sounding
	var win := linked_window()
	if win == null:
		return
	var shake: bool = env.telegraph or (rhythm == Rhythm.CONSTANT and not view_blocked())
	if shake and not _shaking:
		_shake_base = win.transform
	_shaking = shake
	if shake:
		var j := 0.004 * strength
		win.transform = _shake_base.translated_local(Vector3(randf_range(-j, j), randf_range(-j, j), 0))
	elif _shake_base != Transform3D():
		win.transform = _shake_base
		_shake_base = Transform3D()

func plan_outline() -> PackedVector2Array:
	return circle_outline(radius, Vector3.ZERO, 28)

func plan_handles() -> Array:
	return [{"id": &"radius", "position": to_plan(Vector3(radius, 0, 0))}]

func set_plan_handle(_id: StringName, plan_position: Vector2) -> void:
	var local := from_plan(plan_position)
	radius = clampf(Vector2(local.x, local.z).length(), 1.0, 40.0)

func shape_key() -> Array:
	return [radius]

func rebuild() -> void:
	clear_generated()
	if not show_markers():
		return
	add_sphere_marker(0.25, Vector3(0, 1.5, 0), 0.5)
	add_tag(plan_label(), 2.0)
