@tool
class_name EnvLeakSource3D
extends "res://world/environment/EnvFieldPiece3D.gd"
## A softened, damped point source (axiom II): a seeping door crack, or a drift object washed in
## from outside. It spreads through open doorways along the room graph; dropping a gate or
## shutting the door (conductance 0) contains it. `salt` marks the damp, salty seep that
## precedes the boundary (axiom V); `drift_item` marks an outside object (H5).

@export_range(0.0, 6.0, 0.01) var strength := 1.2:
	set(v): strength = v; _field_changed()
## Softening radius (m): no singularity at the source.
@export_range(0.05, 3.0, 0.01) var softening := 0.4:
	set(v): softening = v; _field_changed()
## Exponential damping length (m); the plan circle is drawn at this radius.
@export_range(0.2, 20.0, 0.05) var decay := 2.5:
	set(v): decay = v; shape_changed(); _field_changed()
@export_range(0.0, 3.0, 0.01) var source_height := 0.1
## Share of the strength carried into neighbouring rooms.
@export_range(0.0, 1.0, 0.01) var seep := 0.8
@export var salt := false:
	set(v): salt = v; mesh_changed()
@export var drift_item := false

func env_kind() -> String:
	return "phi"

func env_color() -> Color:
	return Color(0.95, 0.75, 0.35) if not salt else Color(0.75, 0.9, 0.95)

func plan_label() -> String:
	return ("渗漏" if not drift_item else "漂流物") + (" · 海盐" if salt else "")

func env_phi_local(p: Vector3, _t: float) -> float:
	var d := p.distance_to(global_position + Vector3(0, source_height, 0))
	return strength / (1.0 + (d / softening) * (d / softening)) * exp(-d / decay)

func env_emission(_t: float) -> float:
	return strength * seep

func plan_outline() -> PackedVector2Array:
	return circle_outline(decay)

func plan_handles() -> Array:
	return [{"id": &"radius", "position": to_plan(Vector3(decay, 0, 0))}]

func set_plan_handle(_id: StringName, plan_position: Vector2) -> void:
	var local := from_plan(plan_position)
	decay = clampf(Vector2(local.x, local.z).length(), 0.2, 20.0)

func shape_key() -> Array:
	return [decay]

func rebuild() -> void:
	clear_generated()
	if not show_markers():
		return
	add_sphere_marker(softening, Vector3(0, source_height, 0), 0.3)
	add_sphere_marker(decay, Vector3(0, source_height, 0), 0.05)
	add_tag(plan_label(), source_height + 0.6)
