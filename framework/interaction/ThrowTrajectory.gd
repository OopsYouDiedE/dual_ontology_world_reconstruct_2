extends RefCounted
## Sample a free rigid body at the same fixed ticks as the physics world.
## With drag q the velocity follows v[n+1] = q*v[n] + g*dt.
static func configure(plan: Dictionary, prop: Node3D, gravity: float, air_drag: float) -> void:
	var damping := 0.0
	if prop is RigidBody3D:
		gravity *= prop.gravity_scale
		damping = prop.linear_damp
		if prop.linear_damp_mode == RigidBody3D.DAMP_MODE_COMBINE:
			damping += air_drag
	var dt := 1.0 / Engine.physics_ticks_per_second
	plan.dt = dt
	plan.drag = clampf(1.0-damping*dt, 0.001, 1.0)
	plan.gravity = gravity


static func path_at(plan: Dictionary, ticks: int) -> Vector3:
	var t: float = plan.dt
	var q: float = plan.drag
	var fall: Vector3 = Vector3.DOWN * plan.gravity * t
	if q >= 0.999999:
		return plan.origin + (plan.velocity*ticks + fall*(ticks*(ticks+1)*0.5))*t
	var terminal := fall/(1.0-q)
	var series := q*(1.0-pow(q,ticks))/(1.0-q)
	return plan.origin + ((plan.velocity-terminal)*series + terminal*ticks)*t


static func velocity_to(plan: Dictionary, point: Vector3, ticks: int) -> Vector3:
	# Invert the same series. Used by the pool's return current.
	var q: float = plan.drag
	var series := float(ticks) if q >= 0.999999 else q*(1.0-pow(q,ticks))/(1.0-q)
	var free_fall := plan.duplicate()
	free_fall.velocity = Vector3.ZERO
	return (point - path_at(free_fall, ticks)) / maxf(series*plan.dt, 0.00001)
