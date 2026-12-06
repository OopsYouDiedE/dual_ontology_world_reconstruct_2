extends Node3D
## Ambient motion for the opening level. Everything it moves is authored in
## opening_15m_structure.tscn; the builder fills the NodePaths with get_path_to. Nothing is
## spawned here, there is no DisplayServer use (it runs headless) and each frame touches a few
## transforms plus at most MAX_LAMPS light energies.
##   * Foucault pendulum: Pivot swings about x, its parent (Precession) yaws slowly.
##   * Clock-hall dial: hands follow scene time (one dial hour per 60 s).
##   * Lamps: kind == "lamp" RoomLight3D under `lamps_root` breathe +-flicker_amount around the
##     energy they had when first seen. Only light_energy is written (VisionMarker drives the
##     colour of the hung gas lamps' Glow_* lights); "window" / "fill" lights are left alone.
##   * Glow materials (chandelier / sconce / tunnel globes) breathe their emission the same way.

const MAX_LAMPS := 60

@export_group("Pendulum")
@export var pendulum_pivot: NodePath
@export var pendulum_precession: NodePath
@export var pendulum_amplitude := 0.28
@export var pendulum_period := 5.1
## Precession speed of the swing plane (rad/s).
@export var precession_rate := 0.012

@export_group("Clock")
@export var clock_minute_hand: NodePath
@export var clock_hour_hand: NodePath
## Dial time at scene start, in minutes past 00:00 (717 = 11:57).
@export var clock_start_minutes := 717.0
## Dial minutes per scene second (1.0 = the minute hand turns once a minute).
@export var clock_rate := 1.0

@export_group("Lamps")
@export var lamps_root: NodePath
@export_range(0.0, 0.2, 0.005) var flicker_amount := 0.05
@export var glow_materials: Array[Material] = []

var _t := 0.0
var _pivot: Node3D
var _precession: Node3D
var _hand_min: Node3D
var _hand_hour: Node3D
var _lamps: Array[Light3D] = []
var _lamp_base: PackedFloat32Array = PackedFloat32Array()
var _lamp_last: PackedFloat32Array = PackedFloat32Array()
var _lamp_phase: PackedFloat32Array = PackedFloat32Array()
var _glow: Array[BaseMaterial3D] = []
var _glow_base: PackedFloat32Array = PackedFloat32Array()
var _collected := false

func _ready() -> void:
	_pivot = get_node_or_null(pendulum_pivot) as Node3D
	_precession = get_node_or_null(pendulum_precession) as Node3D
	_hand_min = get_node_or_null(clock_minute_hand) as Node3D
	_hand_hour = get_node_or_null(clock_hour_hand) as Node3D
	for m in glow_materials:
		var bm := m as BaseMaterial3D
		if bm != null and bm.emission_enabled:
			_glow.append(bm)
			_glow_base.append(bm.emission_energy_multiplier)

## Lamps are read on the first frame so every RoomLight3D has run its own _ready first.
func _collect_lamps() -> void:
	_collected = true
	var host := get_node_or_null(lamps_root)
	if host == null:
		return
	for n in host.find_children("*", "Light3D", true, false):
		if _lamps.size() >= MAX_LAMPS:
			break
		if str(n.get("kind")) != "lamp":
			continue
		var l := n as Light3D
		_lamps.append(l)
		_lamp_base.append(l.light_energy)
		_lamp_last.append(l.light_energy)
		_lamp_phase.append(float(_lamps.size()) * 2.399)  # golden-angle spread

func _process(delta: float) -> void:
	if not _collected:
		_collect_lamps()
	_t += delta
	if _pivot != null:
		_pivot.rotation.x = pendulum_amplitude * sin(TAU * _t / maxf(0.1, pendulum_period))
	if _precession != null:
		_precession.rotation.y = wrapf(_t * precession_rate, -PI, PI)
	if _hand_min != null or _hand_hour != null:
		var minutes := clock_start_minutes + _t * clock_rate
		# the dial faces -z (the viewer looks along +z), so +angle turns the hands clockwise
		if _hand_min != null:
			_hand_min.rotation.z = TAU * fposmod(minutes, 60.0) / 60.0
		if _hand_hour != null:
			_hand_hour.rotation.z = TAU * fposmod(minutes / 60.0, 12.0) / 12.0
	if flicker_amount <= 0.0:
		return
	for i in _lamps.size():
		var l := _lamps[i]
		if not is_instance_valid(l):
			continue
		# someone else re-set this lamp's energy (a rule effect): adopt it as the new base
		if absf(l.light_energy - _lamp_last[i]) > 0.0005:
			_lamp_base[i] = l.light_energy
		var e := _lamp_base[i] * (1.0 + flicker_amount * _wave(_lamp_phase[i]))
		l.light_energy = e
		_lamp_last[i] = e
	for i in _glow.size():
		_glow[i].emission_energy_multiplier = _glow_base[i] * (1.0 + flicker_amount * _wave(1.3 + float(i) * 0.7))

## Low-frequency wobble in [-1, 1].
func _wave(phase: float) -> float:
	return 0.6 * sin(_t * 1.3 + phase) + 0.4 * sin(_t * 2.9 + phase * 1.7)
