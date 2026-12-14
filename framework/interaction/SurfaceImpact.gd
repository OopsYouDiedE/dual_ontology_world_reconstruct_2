@tool
extends RefCounted
## Only changes along a contact normal count. Steering, braking and a fast
## slide parallel to a wall do not produce an impact.
const Tuning := preload("res://gameplay/player/GameFeel.tres")
const CARRIER := &"placement_carrier"
var _last_velocity := Vector3.ZERO


static func strong(velocity: Vector3, mass: float) -> bool:
	var speed := velocity.length()
	return is_finite(speed) and is_finite(mass) and speed >= Tuning.carry.spill_speed and speed * mass >= Tuning.carry.spill_momentum


func observe(body: RigidBody3D, state: PhysicsDirectBodyState3D) -> void:
	var before := _last_velocity
	_last_velocity = state.linear_velocity
	if not strong(before, body.mass):
		return
	for i in state.get_contact_count():
		var n := state.get_contact_local_normal(i)
		var speed := minf(-before.dot(n), (state.linear_velocity - before).dot(n))
		if speed <= 0 or not strong(n * speed, body.mass):
			continue
		var other := state.get_contact_collider_object(i) as Node
		var point := state.get_contact_collider_position(i)
		var impact := -n * speed
		if body.has_method("scatter_load"):
			body.call_deferred("scatter_load", impact, point)
		while is_instance_valid(other):
			if other.has_meta(CARRIER):
				other = instance_from_id(other.get_meta(CARRIER)) as Node
				if not is_instance_valid(other):
					break
			if other.has_method("scatter_load"):
				other.call_deferred("scatter_load", impact, point)
				break
			other = other.get_parent()


static func release(body: RigidBody3D, velocity: Vector3, point: Vector3, tier: int, side := Vector3.ZERO) -> void:
	var away := (body.global_position - point).slide(Vector3.UP).normalized()
	var kick := (velocity.slide(Vector3.UP) * 0.38 + away * 1.6).limit_length(5.0)
	kick.y = (0.85 if side.is_zero_approx() else Tuning.carry.cart_spill_lift) + 0.22 * tier
	if not side.is_zero_approx():
		kick = kick.slide(side) + side * Tuning.carry.cart_spill_side
	body.sleeping = false
	body.linear_velocity += kick
	body.angular_velocity += Vector3.UP.cross(kick) * 1.8
