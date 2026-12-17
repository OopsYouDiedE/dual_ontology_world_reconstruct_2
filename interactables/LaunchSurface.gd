@tool
extends InteractablePropBase
## Sample arrivals before the collision solver removes the downward speed.
## Supports per-body cooldowns, optional pre-launch anticipation, forgiving
## jump-boost windows (early buffer + late forgiveness), and unified GameFeelFeedback.
const TOP := 0.31

@export_group("Launch Feel")
## Optional pre-launch compression delay (0.0 preserves immediate launch for existing props).
@export_range(0.0, 0.10, 0.005, "suffix:s") var anticipation_time := 0.0
## Per-body re-trigger cooldown so one body never starves other simultaneous arrivals.
@export_range(0.05, 0.60, 0.01, "suffix:s") var body_cooldown_time := 0.22
## Enables active jump-boost when the player buffers or taps jump near touchdown.
@export var jump_boost_enabled := true
## Extra vertical launch speed granted on a timed jump-boost press.
@export_range(0.0, 4.0, 0.05, "suffix:m/s") var jump_boost_bonus := 1.35
## Post-launch late forgiveness window during which tapping jump adds retro-boost.
@export_range(0.0, 0.25, 0.01, "suffix:s") var late_boost_window := 0.09
## Default procedural cue emitted on launch.
@export var launch_cue: StringName = &"spring_boing"

var sensor := Area3D.new()
var arrivals := {}
var pulse := 0.0
var contacts := {}
var _timer := 0.0
var surface_body: StaticBody3D

var _body_cooldowns: Dictionary = {}
var _pending_launches: Array[Dictionary] = []
var _late_boost_body: ShoulderPlayer3D = null
var _late_boost_remaining: float = 0.0
var _late_boost_delta: float = 0.0
var last_launch_was_boosted: bool = false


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


func _is_body_on_cooldown(body: PhysicsBody3D) -> bool:
	if body == null:
		return true
	var bid := body.get_instance_id()
	return float(_body_cooldowns.get(bid, 0.0)) > 0.0


func _mark_body_cooldown(body: PhysicsBody3D, duration: float = -1.0) -> void:
	if body == null:
		return
	var dur := body_cooldown_time if duration < 0.0 else maxf(0.0, duration)
	_body_cooldowns[body.get_instance_id()] = dur
	_timer = maxf(_timer, dur)


func _tick_cooldowns(dt: float) -> void:
	_timer = maxf(0.0, _timer - dt)
	if _body_cooldowns.is_empty():
		return
	var expired: Array = []
	for bid in _body_cooldowns.keys():
		var rem: float = float(_body_cooldowns[bid]) - dt
		if rem <= 0.0:
			expired.append(bid)
		else:
			_body_cooldowns[bid] = rem
	for bid in expired:
		_body_cooldowns.erase(bid)


func _tick_pending_launches(dt: float) -> void:
	if _pending_launches.is_empty():
		return
	var remaining: Array[Dictionary] = []
	for entry in _pending_launches:
		var body: PhysicsBody3D = entry.get("body", null) as PhysicsBody3D
		if not is_instance_valid(body):
			continue
		var t_left: float = float(entry.get("time_left", 0.0)) - dt
		if body is ShoulderPlayer3D and jump_boost_enabled and not bool(entry.get("boosted", false)):
			if _consume_player_jump_buffer(body as ShoulderPlayer3D):
				entry["boosted"] = true
		if t_left <= 0.0:
			_execute_launch(
				body,
				float(entry.get("speed", 0.0)),
				bool(entry.get("boosted", false)),
				entry.get("horizontal", Vector3.ZERO) as Vector3
			)
		else:
			entry["time_left"] = t_left
			remaining.append(entry)
	_pending_launches = remaining


func _tick_late_boost(dt: float) -> void:
	if _late_boost_remaining <= 0.0 or not is_instance_valid(_late_boost_body):
		_late_boost_remaining = 0.0
		_late_boost_body = null
		return
	_late_boost_remaining = maxf(0.0, _late_boost_remaining - dt)
	if _consume_player_jump_buffer(_late_boost_body):
		var frac := clampf(_late_boost_remaining / maxf(late_boost_window, 0.01), 0.0, 1.0)
		var retro := _late_boost_delta * lerpf(0.65, 1.0, frac)
		_late_boost_body.velocity.y += retro
		last_launch_was_boosted = true
		FeelFeedback.emit_camera_feedback(_late_boost_body, 0.08, 2.2, Vector3.UP * 0.025, 0.0)
		_late_boost_remaining = 0.0
		_late_boost_body = null


func _consume_player_jump_buffer(player: ShoulderPlayer3D) -> bool:
	if player == null or player._input_buf == null:
		return false
	return player._input_buf.consume_action(&"jump")


func _physics_process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	_tick_cooldowns(dt)
	_tick_pending_launches(dt)
	_tick_late_boost(dt)
	pulse = move_toward(pulse, 0.0, dt * 2.7)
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
			var half: float = body.get_crate_dimension() * 0.5
			var b := body.global_basis
			p.y += half * (b.y.y - absf(b.x.y) - absf(b.y.y) - absf(b.z.y))
		var vy: float = body.velocity.y if body is ShoulderPlayer3D else body.linear_velocity.y
		incoming[body] = maxf(arrivals.get(body, 0.0), -vy)
		if vy > 0.6 or p.y < TOP - 0.10 or p.y > TOP + maxf(0.07, -vy * dt):
			continue
		contacts[body] = p
	arrivals = incoming
	for body in contacts:
		if not previous.has(body) and not _is_body_on_cooldown(body) and impact(body, contacts[body], arrivals[body]):
			# Predictive launches can reverse velocity just before the solver touches the deck.
			if body.has_method("finish_throw_on_surface"):
				body.finish_throw_on_surface(surface_body)
			_mark_body_cooldown(body)
			pulse = 1.0
			arrivals.erase(body)
			break


func impact(_body: PhysicsBody3D, _at: Vector3, _speed: float) -> bool:
	return false


func animate(_dt: float) -> void:
	pass


## Schedules a launch with optional anticipation_time (0.0 launches immediately).
func launch(body: PhysicsBody3D, speed: float, horizontal: Vector3 = Vector3.ZERO) -> void:
	if body == null:
		return
	var boosted := false
	if body is ShoulderPlayer3D and jump_boost_enabled:
		boosted = _consume_player_jump_buffer(body as ShoulderPlayer3D)
	if anticipation_time > 0.001:
		_pending_launches.append({
			"body": body,
			"speed": speed,
			"boosted": boosted,
			"horizontal": horizontal,
			"time_left": anticipation_time,
		})
		on_launch_anticipation(body, speed)
	else:
		_execute_launch(body, speed, boosted, horizontal)


## Override in subclasses for pre-launch squash/compression cues.
func on_launch_anticipation(_body: PhysicsBody3D, _speed: float) -> void:
	pass


func _execute_launch(body: PhysicsBody3D, speed: float, boosted: bool, horizontal: Vector3 = Vector3.ZERO) -> void:
	var final_speed := speed
	last_launch_was_boosted = false
	if body is ShoulderPlayer3D:
		var player := body as ShoulderPlayer3D
		if boosted and jump_boost_enabled and jump_boost_bonus > 0.0:
			final_speed += jump_boost_bonus
			last_launch_was_boosted = true
			_late_boost_body = null
			_late_boost_remaining = 0.0
		elif jump_boost_enabled and jump_boost_bonus > 0.0 and late_boost_window > 0.0:
			_late_boost_body = player
			_late_boost_remaining = late_boost_window
			_late_boost_delta = jump_boost_bonus
		player.velocity.y = final_speed
		if not horizontal.is_zero_approx():
			player.velocity.x += horizontal.x
			player.velocity.z += horizontal.z
		player.floor_snap_length = 0.0
		player._jump_buffer_timer = 0.0
		player._coyote_timer = 0.0
		FeelFeedback.launch(self, player, Vector3(horizontal.x, final_speed, horizontal.z), launch_cue, {
			"boost_mult": 1.25 if last_launch_was_boosted else 1.0,
		})
	elif body is RigidBody3D:
		var rb := body as RigidBody3D
		rb.sleeping = false
		var carry_h: Vector3 = horizontal if not horizontal.is_zero_approx() else rb.linear_velocity.slide(Vector3.UP).limit_length(1.5)
		rb.linear_velocity = Vector3.UP * final_speed + carry_h
		FeelFeedback.launch(self, rb, rb.linear_velocity, launch_cue, {
			"mass_kg": rb.mass,
		})
