@tool
extends Node3D
class_name SwitchLamp3D
## A lamp that can be switched, as the observation-hold mechanic sees it: within `hold_range` its
## light holds whatever it reaches; out to `glow_range` it only lets a watcher see (a watched
## thing keeps still, an unwatched one drifts). The rendered light is the authored child at
## `light_path`; `glow_path` is whatever should only show while it burns (the bright bulb).
## A lamp with `hold_range` 0 is a pure glow source (a window, a ceiling work light).

signal lit_changed(lit: bool)

const Optics := preload("ObservationOptics.gd")

@export var lamp_id := ""
@export var lit := true:
	set(v):
		if lit == v:
			return
		lit = v
		_apply()
		lit_changed.emit(lit)
## False for light nobody can switch (the window).
@export var switchable := true
@export_range(0.0, 30.0, 0.1) var hold_range := 3.5
@export_range(0.0, 40.0, 0.1) var glow_range := 7.0
## Half angle of the beam around local -Z; 180 = a bare bulb.
@export_range(5.0, 180.0, 1.0) var beam_half_angle := 180.0
@export var light_path := NodePath("Light")
@export var glow_path := NodePath("Glow")
## The AcademyInteractable that switches it (its verb follows the lamp's state).
@export var switch_path := NodePath("Switch")

func observation_kind() -> String:
	return "lamp"

func resolved_id() -> String:
	return lamp_id if lamp_id != "" else str(name)

func _ready() -> void:
	_apply()

func _apply() -> void:
	if not is_inside_tree():
		return
	var light := get_node_or_null(light_path) as Node3D
	if light != null and light.visible != lit:
		light.visible = lit
	var glow := get_node_or_null(glow_path) as Node3D
	if glow != null and glow.visible != lit:
		glow.visible = lit
	var sw := get_node_or_null(switch_path)
	if sw != null and switchable:
		var zh := "关灯" if lit else "开灯"
		var en := "Turn it off" if lit else "Turn it on"
		if str(sw.get("verb_zh")) != zh:
			sw.set("verb_zh", zh)
		if str(sw.get("verb_en")) != en:
			sw.set("verb_en", en)

func toggle() -> bool:
	if switchable:
		lit = not lit
	return lit

func origin() -> Vector3:
	var light := get_node_or_null(light_path) as Node3D
	return light.global_position if light != null else global_position

## Light grade (ObservationOptics.GRADE_*) of a path that leaves toward `first_leg_to` and is
## `path_length` long in all (a straight ray, or one folded over a mirror).
func grade(first_leg_to: Vector3, path_length: float) -> int:
	if not lit:
		return Optics.GRADE_NONE
	if beam_half_angle < 179.5 and not Optics.in_cone(origin(), -global_basis.z, first_leg_to, beam_half_angle):
		return Optics.GRADE_NONE
	if path_length <= hold_range:
		return Optics.GRADE_HOLD
	if path_length <= glow_range:
		return Optics.GRADE_GLOW
	return Optics.GRADE_NONE
