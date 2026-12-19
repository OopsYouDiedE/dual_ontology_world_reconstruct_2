extends RefCounted
## Optional return current in the diving pool. Local +Z points upstage to the board.
signal stroke(at: Vector3, direction: Vector3)
signal lift(at: Vector3)
signal delivered
signal skim(at: Vector3, skips: int)
const Tuning := preload("res://gameplay/player/GameFeel.tres")
const Trajectory := preload("ThrowTrajectory.gd")
const INLET := Vector3(1.60, 0.0, -1.49)
const CRADLE := Vector3(1.59, 3.0, 4.09)
const LANDING := Vector3(-0.20, 3.0, 3.94)
const RADIUS := 0.78
const RIDE_TIME := 1.13
const COOLDOWN := 0.68
var volume: Area3D
var _surge := 0.0
var _ride := 0.0
var _traveller: CharacterBody3D
var _returning: RigidBody3D
var _swimmer: CharacterBody3D
var _elapsed := 0.0
var _tray := PhysicsShapeQueryParameters3D.new()
var _bounces := {}
var _last_skip := 0
var _skip_time := 0.0
var _full := false
var _priming := {}
var _last_intake_tick := 0
var _check_in := 0.0


func _init(water: Area3D) -> void:
	volume = water
	var box := BoxShape3D.new()
	box.size = Vector3(1.07,0.82,1.10)
	_tray.shape = box
	_tray.collision_mask = 6


func tick(dt: float) -> void:
	_surge = maxf(0.0, _surge - dt)
	_skip_time = maxf(0.0, _skip_time - dt)
	for key in _bounces.keys():
		var entry: Dictionary = _bounces[key]
		entry.age += dt
		if entry.age >= 0.70:
			_bounces.erase(key)
	if _last_intake_tick != Engine.get_physics_frames()-1:
		_priming.clear()
	_check_in -= dt
	if _check_in <= 0:
		_full = _occupied()
		_check_in = 0.16
	if not is_instance_valid(_returning):
		_swimmer = null
		return
	_elapsed += dt
	if _elapsed >= 0.32 or _returning.freeze:
		restore_contacts()
	if _returning.freeze or _elapsed > 2.1:
		_returning = null
		return
	var center := volume.to_local(_returning.to_global(_returning.center_of_mass))
	if _elapsed > 0.9 and (center-CRADLE).slide(Vector3.UP).length() < 0.48 and center.y <= CRADLE.y + 0.38:
		# A padded tray absorbs the bounce, but the whole arc is free flight.
		_returning.linear_velocity *= 0.13
		_returning.angular_velocity *= 0.10
		_returning = null
		_full = true
		delivered.emit()


func restore_contacts() -> void:
	if is_instance_valid(_swimmer) and is_instance_valid(_returning):
		_returning.remove_collision_exception_with(_swimmer)
	_swimmer = null


func _occupied() -> bool:
	if not is_instance_valid(volume) or not volume.is_inside_tree() or volume.get_world_3d() == null:
		return false
	_tray.transform = volume.global_transform * Transform3D(Basis.IDENTITY, CRADLE + Vector3.UP * 0.46)
	return not volume.get_world_3d().direct_space_state.intersect_shape(_tray, 1).is_empty()


func near_inlet(point: Vector3) -> bool:
	return (volume.to_local(point)-INLET).slide(Vector3.UP).length() <= RADIUS


func ride(player: CharacterBody3D) -> bool:
	if not near_inlet(player.global_position) or _ride > 0:
		return false
	_traveller = player
	_ride = RIDE_TIME
	var offset := volume.to_global(LANDING) - player.global_position
	player.velocity = offset / RIDE_TIME
	player.velocity.y += 0.5 * player.gravity * RIDE_TIME
	player.kick_fov(5.0)
	player.add_camera_trauma(0.16)
	lift.emit(player.global_position)
	return true


func leave(player: CharacterBody3D) -> void:
	if player == _traveller:
		_ride = 0.0
		_traveller = null
	_surge = 0.0


func move_player(player: CharacterBody3D, wish: Vector3, dt: float) -> void:
	if _ride > 0.0 and player == _traveller:
		_ride -= dt
		if _ride < 0.11 or player.is_on_floor() or player.is_on_ceiling() or player.is_mounted_on_prop():
			leave(player)
			return
		# Keep the initial current below the rider. Vertical speed remains ballistic.
		var target := (volume.to_global(LANDING) - player.global_position).slide(Vector3.UP)
		var steering := wish * smoothstep(0.68,1.05,RIDE_TIME-_ride)
		var horizontal := (target / _ride).limit_length(6.4) + steering
		player.velocity.x = horizontal.x
		player.velocity.z = horizontal.z
		return
	if not volume._immersed or not volume.can_jump(player) or player._has_active_modal():
		return
	var inlet_distance := (volume.to_local(player.global_position)-INLET).slide(Vector3.UP).length()
	if inlet_distance < 1.04:
		# A sprint should be able to stop in the circle with a single key release.
		var speed := 1.72 if not wish.is_zero_approx() else 0.56
		var brake := player.velocity.slide(Vector3.UP).limit_length(speed)
		player.velocity.x = brake.x
		player.velocity.z = brake.z
		return
	if wish.is_zero_approx():
		return
	if player.sprinting and _surge <= 0.0 and not volume.ready_to_release(player):
		_surge = COOLDOWN
		var dir := wish.normalized()
		pulse(player.global_position, 1.0, dir)
		player.velocity.x = dir.x*4.7
		player.velocity.z = dir.z*4.7
		player.kick_fov(2.5)
		stroke.emit(player.global_position, dir)
	elif _surge < 0.42 and volume.margin(player.global_position) > 0.5:
		var plane := player.velocity.slide(Vector3.UP).limit_length(2.45)
		player.velocity.x = plane.x
		player.velocity.z = plane.z


func pulse(origin: Vector3, strength: float, dir := Vector3.ZERO) -> void:
	for body in volume.get_overlapping_bodies():
		if not body is RigidBody3D or body.freeze or body == _returning or not body.is_in_group(&"pushable"):
			continue
		var center: Vector3 = body.to_global(body.center_of_mass)
		if volume.margin(center) < 0 or absf(center.y-volume.global_position.y) > 0.40:
			continue
		var away := (center-origin).slide(Vector3.UP)
		var distance := away.length()
		if distance <= 0.01 or distance > 2.55:
			continue
		var outward := away/distance
		var power := 4.6
		if not dir.is_zero_approx():
			if outward.dot(dir) < 0.28:
				continue
			outward = dir.lerp(outward, 0.20).normalized()
			power = 6.6
		var weight := clampf(sqrt(4.0/body.mass), 0.32, 1.0)
		var speed := weight * strength * power * (1.0 - smoothstep(1.1,2.55,distance))
		body.sleeping = false
		body.linear_velocity = (body.linear_velocity + outward*speed + Vector3.UP*speed*0.17).limit_length(8.0)


func skim_ball(prop: RigidBody3D, center: Vector3) -> bool:
	var id := prop.get_instance_id()
	var velocity := prop.linear_velocity
	var flat := velocity.slide(Vector3.UP)
	var last: Dictionary = _bounces.get(id, {})
	if last and (last.age < 0.11 or velocity.y > 0.0):
		return true
	if velocity.y > -0.78 or flat.length() < 3.7 or -velocity.y > flat.length()*1.16:
		return false
	var count := int(last.get("count", 0)) + 1
	if count > 3:
		return false
	_bounces[id] = {"age":0.0, "count":count}
	_last_skip = count
	_skip_time = 1.55
	prop.linear_velocity = flat * 0.73 + Vector3.UP*clampf(-velocity.y*0.58,1.02,2.15)
	prop.angular_velocity += Vector3.UP.cross(flat) * 0.46
	skim.emit(center, count)
	return true


func advect(prop: RigidBody3D, center: Vector3, velocity: Vector3, dt: float) -> Vector3:
	if prop == _returning or not volume.eligible(prop) or is_instance_valid(_returning):
		return velocity
	var diff := (volume.to_global(INLET) - center).slide(Vector3.UP)
	var gap := diff.length()
	if gap > 1.28:
		return velocity
	var id := prop.get_instance_id()
	var rider: CharacterBody3D = volume._diver
	var covered := is_instance_valid(rider) and (rider.global_position-center).slide(Vector3.UP).length() < 0.71
	if gap < RADIUS and not covered and not _full and _ride <= 0.0:
		_last_intake_tick = Engine.get_physics_frames()
		_priming[id] = _priming.get(id, 0.0) + dt
	else:
		_priming.erase(id)
	# A short intake settles simultaneous arrivals, including the first frame
	# after a drop when the physics broad phase still has the old transform.
	if _priming.get(id,0.0) >= 0.14 and not _occupied():
		_priming.clear()
		_returning = prop
		_elapsed = 0.0
		# The swimmer follows the ball into the upflow. As with a normal throw,
		# ignore the source capsule until the ball is clear of the water.
		if is_instance_valid(rider) and volume._immersed and not prop.get_collision_exceptions().has(rider):
			_swimmer = rider
			prop.add_collision_exception_with(rider)
		var plan := {"origin":center}
		var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
		var drag := float(ProjectSettings.get_setting("physics/3d/default_linear_damp", 0.1))
		Trajectory.configure(plan, prop, gravity, drag)
		var height: float = prop.get_radius() if prop.has_method("get_radius") else prop.get_half_height()
		var destination := volume.to_global(CRADLE + Vector3.UP*(height+0.052))
		var ticks := roundi(1.46 * Engine.physics_ticks_per_second)
		prop.angular_velocity *= 0.06
		prop.sleeping = false
		lift.emit(center)
		return Trajectory.velocity_to(plan, destination, ticks)
	var pull := diff.normalized()
	var swirl := Vector3.UP.cross(pull) * minf(1.0,gap*2.2)
	var stream := (pull*2.1 + swirl*1.24) * (1.0 - smoothstep(0.70,1.28,gap))
	var flat := velocity.slide(Vector3.UP)
	var response := 11.0 if gap < RADIUS else 5.2
	return velocity + (stream-flat) * (1.0-exp(-dt*response))


func guide(player: CharacterBody3D) -> String:
	if player == _traveller and _ride > 0:
		return "回流上升 · 飞向跳台"
	if _skip_time > 0 and not player.is_carrying_two_handed():
		return "水漂  × %d" % _last_skip
	if not volume._immersed:
		return ""
	if near_inlet(player.global_position):
		return "空格  借回流跃上跳台" + ("     接物盘已满" if _full else "     浮物入圈自动送回")
	if volume.floating_with_cargo(player):
		return "长按%s  贴水投掷     %s  轻放     Shift  冲游" % [Tuning.throw_label, Tuning.place_label]
	return "Shift  冲游推浪     将浮物推入回流圈     圈内空格回跳台"
