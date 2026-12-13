@tool
extends InteractablePropBase
## Sample arrivals before the collision solver removes the downward speed.
const TOP := 0.31
var sensor := Area3D.new()
var arrivals := {}
var pulse := 0.0
var contacts := {}
var _timer := 0.0
var surface_body: StaticBody3D

func sense(size: Vector3) -> void:
	add_child(sensor)
	sensor.collision_layer = 0
	sensor.collision_mask = 6
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = TOP + size.y * 0.5 - 0.03
	sensor.add_child(shape)

func _physics_process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	_timer = maxf(0.0, _timer - dt)
	pulse = move_toward(pulse, 0.0, dt*2.7)
	animate(dt)
	var previous := contacts
	contacts = {}
	var incoming := {}
	for body in sensor.get_overlapping_bodies():
		if body is ShoulderPlayer3D:
			if body.is_mounted_on_prop() or body.is_riding_ball():
				continue
		elif not body is RigidBody3D or body.freeze or not (body.has_method("get_radius") or body.has_method("get_crate_dimension")):
			continue
		var p := to_local(body.global_position)
		if body.has_method("get_radius"):
			p.y -= body.get_radius()
		elif body.has_method("get_crate_dimension"):
			# A spinning box lands on a corner before its origin reaches the deck.
			var half: float = body.get_crate_dimension()*0.5
			var b := body.global_basis
			p.y += half*(b.y.y - absf(b.x.y) - absf(b.y.y) - absf(b.z.y))
		var vy: float = body.velocity.y if body is ShoulderPlayer3D else body.linear_velocity.y
		incoming[body] = maxf(arrivals.get(body, 0.0), -vy)
		if vy > 0.6 or p.y < TOP - 0.10 or p.y > TOP + maxf(0.07, -vy*dt):
			continue
		contacts[body] = p
	arrivals = incoming
	for body in contacts:
		if not previous.has(body) and _timer <= 0.0 and impact(body, contacts[body], arrivals[body]):
			# Predictive launches can reverse velocity just before the solver touches the deck.
			if body.has_method("finish_throw_on_surface"):
				body.finish_throw_on_surface(surface_body)
			_timer = 0.22
			pulse = 1.0
			arrivals.clear()
			break

func impact(_body: PhysicsBody3D, _at: Vector3, _speed: float) -> bool:
	return false

func animate(_dt: float) -> void:
	pass

func launch(body: PhysicsBody3D, speed: float) -> void:
	if body is ShoulderPlayer3D:
		body.velocity.y = speed
		body.floor_snap_length = 0.0
		body._jump_buffer_timer = 0.0
		body._coyote_timer = 0.0
	else:
		body.sleeping = false
		body.linear_velocity = Vector3.UP * speed + body.linear_velocity.slide(Vector3.UP).limit_length(1.5)
