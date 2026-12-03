class_name ImpulseSource3D
extends Node3D
## Cinemachine 3.x CinemachineImpulseSource equivalent for Godot 4.7.
## Emits spatially attenuated impulse events into CameraImpulseBus.

## Default directional impulse velocity (meters).
@export var default_velocity: Vector3 = Vector3(0.0, -0.5, 0.0)
## Full-strength radius around this source (meters).
@export_range(0.0, 500.0, 0.1) var impact_radius: float = 1.0
## Distance beyond impact_radius over which the impulse fades to zero (meters).
@export_range(0.0, 1000.0, 0.5) var dissipation_distance: float = 25.0
## Envelope attack duration (seconds).
@export_range(0.0, 5.0, 0.005) var attack_time: float = 0.02
## Envelope sustain duration (seconds).
@export_range(0.0, 5.0, 0.01) var sustain_time: float = 0.05
## Envelope decay duration (seconds).
@export_range(0.0, 10.0, 0.01) var decay_time: float = 0.35
## Trauma amount contributed to listeners for Trauma^2 aftershock [0.0, 1.0].
@export_range(0.0, 1.0, 0.01) var trauma_amount: float = 0.6
## Bitmask controlling which ImpulseListener3D channels receive this impulse.
@export var channel_mask: int = 1


func generate_impulse(velocity_override: Variant = null, scale: float = 1.0) -> CameraImpulseBus.ImpulseEvent:
	var base_vel: Vector3 = default_velocity
	if velocity_override is Vector3:
		base_vel = velocity_override as Vector3

	var origin: Vector3 = global_position if is_inside_tree() else position
	var scaled_vel: Vector3 = base_vel * scale
	var scaled_trauma: float = clampf(trauma_amount * absf(scale), 0.0, 1.0)

	return CameraImpulseBus.emit_impulse(
		origin,
		scaled_vel,
		impact_radius,
		dissipation_distance,
		attack_time,
		sustain_time,
		decay_time,
		scaled_trauma,
		channel_mask
	)
