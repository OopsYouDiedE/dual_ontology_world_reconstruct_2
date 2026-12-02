extends Node
class_name AcademyLookBlender
## Runs a level's AcademyLook on the shared stage: blends between looks in 0.4 s (cubic in-out)
## and pushes the result into the stage Environment, the global shader uniforms, the HallInk
## outline and the LookGradeEffect. Mounted only by AcademyStage when a level declares
## `render_look`; levels reach it through `AcademyLookBlender.of(node)`.
##   blender.blend_to(load("res://framework/rendering/looks/desk_deco.tres"))           # anomaly / boundary overlap
##   blender.pulse(load("res://framework/rendering/looks/desk_riso_pulse.tres"), 0.8)   # 0.4–1.5 s cognitive pulse only

const GROUP := &"academy_look_blender"
const DURATION := 0.40
const PULSE_MIN := 0.4
const PULSE_MAX := 1.5

signal look_changed(look_name: String)

var environment: Environment
var ink: ShaderMaterial
var grade: LookGradeEffect
## The look the stage settles on (pulses return here).
var base: AcademyLook
## The look currently on screen (mid-blend values while blending).
var current: AcademyLook
var target_name := ""

var _from: AcademyLook
var _to: AcademyLook
var _t := 1.0
var _dur := DURATION
var _pulse_left := -1.0

static func of(node: Node) -> AcademyLookBlender:
	if node == null or not node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group(GROUP) as AcademyLookBlender

func _enter_tree() -> void:
	add_to_group(GROUP)

func setup(env: Environment, ink_material: ShaderMaterial, grade_effect: LookGradeEffect, look: AcademyLook) -> void:
	environment = env
	ink = ink_material
	grade = grade_effect
	base = look
	target_name = _name_of(look)
	_from = look.copy()
	_to = look
	_t = 1.0
	apply(look)

func is_blending() -> bool:
	return _t < 1.0

func blend_to(look: AcademyLook, duration := DURATION, as_base := true) -> void:
	if look == null:
		return
	if as_base:
		base = look
		_pulse_left = -1.0
	_from = current.copy() if current != null else look.copy()
	_to = look
	_dur = maxf(duration, 0.0)
	_t = 0.0 if _dur > 0.0 else 1.0
	target_name = _name_of(look)
	if _t >= 1.0:
		apply(look)
	look_changed.emit(target_name)

## A transient look (Riso cognitive pulse): blend in, hold, blend back to `base`.
## Total time is clamped to 0.4–1.5 s so it can never become a resident style.
func pulse(look: AcademyLook, seconds := 0.9) -> void:
	seconds = clampf(seconds, PULSE_MIN, PULSE_MAX)
	blend_to(look, minf(0.15, seconds * 0.3), false)
	_pulse_left = seconds

func _process(delta: float) -> void:
	if _pulse_left > 0.0:
		_pulse_left -= delta
		if _pulse_left <= 0.0:
			_pulse_left = -1.0
			blend_to(base, DURATION, true)
	if _t >= 1.0:
		return
	_t = minf(_t + delta / maxf(_dur, 1e-4), 1.0)
	apply(AcademyLook.mix_looks(_from, _to, AcademyLook.ease_cubic(_t)))

func apply(look: AcademyLook) -> void:
	current = look.copy()
	look.apply_environment(environment)
	look.push_globals()
	look.apply_ink(ink)
	if grade != null:
		grade.set_look(look)

static func _name_of(look: AcademyLook) -> String:
	return look.resource_path.get_file().get_basename() if look != null and look.resource_path != "" else "custom"
