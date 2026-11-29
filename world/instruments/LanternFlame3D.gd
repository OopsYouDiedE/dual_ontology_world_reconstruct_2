@tool
class_name LanternFlame3D
extends "res://world/instruments/EnvSensor3D.gd"
## The kerosene lantern's flame as a field gauge (axiom II, rule 04). Normally warm yellow and
## upright; it pales where phi at the flame passes `pale_threshold` and leans along
## wind + k·(−∇phi). Colour and lean are judged separately, as the rule says "leans OR pales".
## "No draught" comes from the real air flow (|wind| below the breeze threshold), so a lean in
## still air means the field, a lean in a draught means nothing.

signal state_changed(pale: bool, leaning: bool)
signal disturbed

@export var lit := true:
	set(v): lit = v; _refresh_visual()
@export_range(0.05, 3.0, 0.01) var pale_threshold := 0.45
## Gain of −∇phi on the lean (draught counts 1:1).
@export_range(0.0, 3.0, 0.01) var gradient_gain := 0.9
@export_range(0.02, 1.0, 0.01) var lean_threshold := 0.22
## Sampling height above the node: the flame of a hand-held lantern sits ~0.8 m above the floor.
@export var flame_offset := Vector3(0, 0.0, 0)
## Draw the brass base, glass chimney and cap around the flame (off for a flame inside a model).
@export var draw_body := true

var pale := false
var leaning := false
var lean := Vector3.ZERO
## True while `struggle` plays (flare, then out).
var struggling := false
var _flare := 1.0
var _dim := 1.0
var _struggle_tween: Tween
var _flame: MeshInstance3D
var _light: OmniLight3D
var _mat: StandardMaterial3D

const WARM := Color(1.0, 0.72, 0.3)
const PALE := Color(0.82, 0.9, 1.0)

func _ready() -> void:
	super._ready()
	_build()

func env_sample_point() -> Vector3:
	return global_transform * flame_offset

func _build() -> void:
	for c in get_children():
		if c.has_meta(&"_structure_generated"):
			c.queue_free()
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = WARM
	_mat.emission_enabled = true
	_mat.emission = WARM
	_mat.emission_energy_multiplier = 2.4
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.028
	cone.height = 0.12
	cone.material = _mat
	_flame = generated(MeshInstance3D.new())
	_flame.name = "Flame"
	_flame.mesh = cone
	_flame.position = flame_offset + Vector3(0, 0.06, 0)
	if draw_body:
		_build_body()
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light = generated(OmniLight3D.new())
	_light.name = "FlameLight"
	_light.position = flame_offset + Vector3(0, 0.06, 0)
	_light.omni_range = 5.0
	_light.light_energy = 1.4
	_light.shadow_enabled = true
	_light.light_color = WARM
	_refresh_visual()

func _build_body() -> void:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.72, 0.55, 0.28)
	brass.metallic = 0.8
	brass.roughness = 0.35
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.85, 0.9, 0.95, 0.18)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	for spec in [[0.075, 0.075, 0.035, -0.0175, brass], [0.055, 0.055, 0.2, 0.1, glass], [0.03, 0.065, 0.04, 0.22, brass]]:
		var m := CylinderMesh.new()
		m.top_radius = spec[0]
		m.bottom_radius = spec[1]
		m.height = spec[2]
		m.material = spec[4]
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.position = flame_offset + Vector3(0, spec[3], 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		generated(mi)
	var bail := TorusMesh.new()
	bail.inner_radius = 0.045
	bail.outer_radius = 0.052
	bail.material = brass
	var b := MeshInstance3D.new()
	b.mesh = bail
	b.rotation.x = PI / 2
	b.position = flame_offset + Vector3(0, 0.27, 0)
	generated(b)

func _on_env(s: EnvSample) -> void:
	var was := [pale, leaning]
	lean = s.wind + gradient_gain * (-s.grad_phi)
	lean.y = 0.0
	pale = lit and s.phi >= pale_threshold
	leaning = lit and lean.length() >= lean_threshold
	_refresh_visual()
	if was != [pale, leaning]:
		state_changed.emit(pale, leaning)

## True when the reading means the field (rule 04): pale, or leaning in still air.
func warns(s: EnvSample = null) -> bool:
	var smp := s if s != null else last_sample
	return lit and (pale or (leaning and smp != null and smp.draught_free))

func _refresh_visual() -> void:
	if not is_instance_valid(_flame):
		return
	_flame.visible = lit
	_light.visible = lit
	var c := PALE if pale else WARM
	_mat.albedo_color = c
	_mat.emission = c
	_light.light_color = c
	_light.light_energy = (0.8 if pale else 1.4) * _dim
	var tilt := clampf(lean.length() * 0.9, 0.0, 1.1) if leaning else 0.0
	var axis := Vector3.UP.cross(lean.normalized()) if tilt > 0.0 else Vector3.ZERO
	if axis.length() > 0.1 and is_inside_tree():
		_flame.basis = Basis((global_basis.inverse() * axis).normalized(), tilt)
	else:
		_flame.basis = Basis()
	_flame.scale = _flame.scale * _flare

## Current light energy of the flame (0 when out).
func flame_energy() -> float:
	return _light.light_energy if is_instance_valid(_light) and lit else 0.0

## Violation consequence (rule 04): the flame thrashes, flares ever higher and gutters out.
func struggle(seconds: float) -> void:
	if not lit:
		return
	_stop_struggle()
	struggling = true
	_struggle_tween = create_tween()
	_struggle_tween.tween_method(_flicker, 0.0, 1.0, seconds * 0.7)
	_struggle_tween.tween_method(_gutter, 1.0, 0.0, seconds * 0.3)
	_struggle_tween.tween_callback(func():
		extinguish()
		_flare = 1.0
		_dim = 1.0
		struggling = false)

func _flicker(k: float) -> void:
	_flare = 1.0 + 1.6 * k * absf(sin(k * 31.0))
	_dim = 1.0 + 2.2 * k * absf(sin(k * 23.0 + 1.0))
	_refresh_visual()

func _gutter(k: float) -> void:
	_flare = maxf(0.05, k)
	_dim = k * 0.9
	_refresh_visual()

func _stop_struggle() -> void:
	if _struggle_tween != null:
		_struggle_tween.kill()
	struggling = false
	_flare = 1.0
	_dim = 1.0

## Douse the flame (rule 04: put it out at once).
func extinguish() -> void:
	lit = false
	pale = false
	leaning = false

func relight() -> void:
	_stop_struggle()
	lit = true

## Turning the wick up (the forbidden act of rule 04): the flame flares and stirs the pocket.
func turn_up_wick() -> void:
	disturbed.emit()
	var sys := EnvSystem.of(self)
	if sys == null:
		return
	for src in sys.sources("phi"):
		if src.has_method("disturb") and src.env_phi_local(env_sample_point(), sys.elapsed) > 0.05:
			src.disturb()
