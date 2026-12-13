@tool
extends Resource
## Per-instance modifiers applied after the size preset. Keep mass and push feedback in sync.
@export_range(0.4, 2.0, 0.05) var mass_scale := 1.0
@export_range(0.4, 2.0, 0.05) var grip := 1.0
@export_range(0.4, 2.0, 0.05) var damping := 1.0
@export_range(0.0, 2.0, 0.05) var rebound := 1.0

func apply(body: RigidBody3D, surface: PhysicsMaterial) -> void:
	body.mass *= mass_scale
	body.angular_damp *= damping
	body.linear_damp *= damping
	surface.friction = clampf(surface.friction * grip, 0.0, 1.0)
	surface.bounce = clampf(surface.bounce * rebound, 0.0, 1.0)
