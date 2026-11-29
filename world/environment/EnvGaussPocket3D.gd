@tool
class_name EnvGaussPocket3D
extends "res://world/environment/EnvFieldPiece3D.gd"
## A still, invisible pocket of the heavy field hanging in a dry room (axiom III, rule 04): a 3D
## Gaussian packet, not tied to the floor and not necessarily rising. Only a lantern shows it:
## the flame pales where phi passes the threshold and leans along −∇phi. Turning a wick up
## inside it (`disturb`) swells it for a while.

@export_range(0.0, 4.0, 0.01) var peak := 1.0:
	set(v): peak = v; _field_changed()
## Standard deviation (m); the plan circle is drawn at 2σ.
@export_range(0.1, 6.0, 0.01) var sigma := 0.8:
	set(v): sigma = v; shape_changed(); _field_changed()
## Centre height above the node (m).
@export_range(0.0, 4.0, 0.01) var centre_height := 0.9:
	set(v): centre_height = v; mesh_changed(); _field_changed()
## Slow sway of the centre (amplitude, m) and its period (s); zero = still.
@export var drift := Vector3.ZERO
@export_range(1.0, 120.0, 0.5) var drift_period := 20.0
## Share of the peak that seeps into neighbouring rooms through open doorways.
@export_range(0.0, 1.0, 0.01) var seep := 0.15

var _boost := 0.0

func env_kind() -> String:
	return "phi"

func env_color() -> Color:
	return Color(1.0, 0.6, 0.28)

func plan_label() -> String:
	return "气囊 φ%.2f" % peak

func centre_at(t: float) -> Vector3:
	var off := drift * sin(TAU * t / drift_period) if drift != Vector3.ZERO else Vector3.ZERO
	return global_position + Vector3(0, centre_height, 0) + global_transform.basis * off

func env_phi_local(p: Vector3, t: float) -> float:
	var d2 := p.distance_squared_to(centre_at(t))
	return (peak + _boost) * exp(-d2 / (2.0 * sigma * sigma))

func env_emission(_t: float) -> float:
	return (peak + _boost) * seep

## A wick turned up inside the pocket stirs it (rule 04 consequence).
func disturb(amount := 0.6) -> void:
	_boost = minf(_boost + amount, peak * 2.0)

## Settle a stirred pocket at once (new episode).
func calm() -> void:
	_boost = 0.0

func boost() -> float:
	return _boost

func env_tick(_sys, dt: float) -> void:
	if _boost > 0.0:
		_boost = maxf(0.0, _boost - dt * 0.08)

func plan_outline() -> PackedVector2Array:
	return circle_outline(sigma * 2.0)

func plan_handles() -> Array:
	return [{"id": &"radius", "position": to_plan(Vector3(sigma * 2.0, 0, 0))}]

func set_plan_handle(_id: StringName, plan_position: Vector2) -> void:
	var local := from_plan(plan_position)
	sigma = clampf(Vector2(local.x, local.z).length() * 0.5, 0.1, 6.0)

func handle_height(_id: StringName) -> float:
	return centre_height

func shape_key() -> Array:
	return [sigma]

func rebuild() -> void:
	clear_generated()
	if not show_markers():
		return
	add_sphere_marker(sigma * 2.0, Vector3(0, centre_height, 0), 0.08)
	add_sphere_marker(sigma, Vector3(0, centre_height, 0), 0.16)
	add_tag(plan_label(), centre_height + sigma * 2.0 + 0.15)
