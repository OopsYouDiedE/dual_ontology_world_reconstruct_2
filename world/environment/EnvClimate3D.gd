@tool
class_name EnvClimate3D
extends "res://world/environment/EnvFieldPiece3D.gd"
## One per level: the clock, day/night and danger phase the whole field runs on.
## P1: one game minute = `seconds_per_minute` real seconds (opening 03:38 → first chime 04:00
## ≈ 3 min 40 s). Axiom VIII: night is cold and damp (floor mist, clear shadows and
## reflections); day warms the floor layer into dry invisible pockets and makes the outside
## bright (looking out is riskier). Axiom IX: prologue faints and resets; main is lethal.

enum DangerPhase { PROLOGUE, MAIN }

## Clock at level start, minutes after midnight (218 = 03:38).
@export_range(0.0, 1439.0, 1.0) var start_minutes := 218.0
@export_range(1.0, 120.0, 0.5) var seconds_per_minute := 10.0
## Pin the daylight (0 night … 1 day); −1 = follow the clock.
@export_range(-1.0, 1.0, 0.01) var day_override := -1.0:
	set(v): day_override = v; _field_changed()
@export var danger_phase: DangerPhase = DangerPhase.PROLOGUE
@export_range(0.0, 1.0, 0.01) var night_humidity := 0.7
@export_range(0.0, 1.0, 0.01) var day_humidity := 0.45
@export_range(-20.0, 40.0, 0.5) var night_temperature := 9.0
@export_range(-20.0, 40.0, 0.5) var day_temperature := 18.0
## Humidity above which the floor layer condenses into visible white mist.
@export_range(0.0, 1.0, 0.01) var mist_dew_humidity := 0.75
## Draught through an open outside door (m/s).
@export_range(0.0, 4.0, 0.01) var exterior_draught := 0.8
## Field share kept per doorway hop (room-graph diffusion).
@export_range(0.05, 1.0, 0.01) var hop_decay := 0.45
## Glass lag added per unit of field potential (condensation on the glass, axiom IV).
@export_range(0.0, 2.0, 0.01) var glass_phi_coupling := 0.4
## Length of the hourly chime (the rearrangement window of axiom VII).
@export_range(2.0, 30.0, 0.5) var chime_seconds := 8.0

func env_kind() -> String:
	return "climate"

func env_color() -> Color:
	return Color(0.95, 0.85, 0.5)

func plan_label() -> String:
	return "气候 %02d:%02d · %s" % [int(start_minutes) / 60, int(start_minutes) % 60, ["序章", "正篇"][danger_phase]]

func plan_outline() -> PackedVector2Array:
	return circle_outline(0.45, Vector3.ZERO, 12)

func rebuild() -> void:
	clear_generated()
	if not show_markers():
		return
	add_sphere_marker(0.3, Vector3(0, 0.5, 0), 0.5)
	add_tag(plan_label(), 1.0)
