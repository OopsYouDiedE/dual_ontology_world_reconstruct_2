@tool
class_name EnvMetricZone3D
extends "res://world/environment/EnvZonePiece3D.gd"
## Metric and optical distortion of a region (axiom IV), independent of the field potential:
## effective gravity (magnitude + horizontal curvature), the local time rate against the main
## clock, and the optical lag of glass. Co-located instruments always agree with each other,
## so a pendulum timed by a watch beside it reveals only g_eff (8.1 s on a 12.24 m pendulum ⇒
## g ≈ 7.37 m/s²), while time_rate shows only against a distant clock (rule 08).

const G_STANDARD := 9.80665
const HALL_PENDULUM_LENGTH := 12.24

@export_range(0.5, 20.0, 0.001) var g_magnitude := G_STANDARD:
	set(v): g_magnitude = v; mesh_changed(); _field_changed()
## Horizontal component of g_eff (m/s²): the off-centre pull on a swing.
@export var curvature := Vector2.ZERO:
	set(v): curvature = v; _field_changed()
@export_range(0.0, 4.0, 0.001) var time_rate := 1.0:
	set(v): time_rate = v; mesh_changed(); _field_changed()
## Optical lag of glass and mirrors here (s): a reflection half a beat behind (rule 06).
@export_range(0.0, 3.0, 0.01) var glass_lag := 0.0:
	set(v): glass_lag = v; mesh_changed(); _field_changed()
## Optional rim colour shift on fast edges (visual only, never a rule input).
@export_range(0.0, 1.0, 0.01) var metric_doppler := 0.0
## Later zones (higher priority) blend over earlier ones.
@export var priority := 0
## Named for scripts that switch a known distortion (e.g. "hall" for the opening anchor drift).
@export var anchor_tag := ""
## Inspector helper: set g from the period a 12.24 m pendulum should show.
@export_range(1.0, 20.0, 0.01) var hall_pendulum_period := 7.02:
	get: return TAU * sqrt(HALL_PENDULUM_LENGTH / g_magnitude)
	set(v): g_magnitude = 4.0 * PI * PI * HALL_PENDULUM_LENGTH / (v * v)

func env_kind() -> String:
	return "metric"

func env_color() -> Color:
	return Color(0.7, 0.55, 1.0)

func plan_label() -> String:
	var parts := PackedStringArray()
	if absf(g_magnitude - G_STANDARD) > 0.01 or curvature != Vector2.ZERO:
		parts.append("g %.2f（摆 %.1f s）" % [g_magnitude, hall_pendulum_period])
	if absf(time_rate - 1.0) > 0.001:
		parts.append("时速 ×%.2f" % time_rate)
	if glass_lag > 0.0:
		parts.append("玻璃迟滞 %.2f s" % glass_lag)
	return "度量区 " + (" · ".join(parts) if not parts.is_empty() else "（无畸变）")

func env_metric_weight(p: Vector3) -> float:
	return weight_world(p)

## The period helper is an Inspector view of g_magnitude: shown, never saved.
func _validate_property(property: Dictionary) -> void:
	if property.name == "hall_pendulum_period":
		property.usage = PROPERTY_USAGE_EDITOR
