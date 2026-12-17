@tool
class_name GrappleRope
extends "res://interactables/FieldTool.gd"
## Cast a free-flying hook. Only actual contact starts the winch.
enum Phase { READY, CASTING, REELING, RETURNING }
const Rig := preload("GrappleRig.gd")
const Audio := preload("res://framework/audio/GrappleSounds.gd")
const Feel := preload("res://framework/player/GameFeelFeedback.gd")
const SpringMath := preload("res://framework/math/SecondOrderDynamics.gd")
const DROP := Vector3.DOWN * 18.0
const SEGMENTS := 16
const MAGNET_CONE_DEG := 11.5
const MAGNET_STICKY_DEG := 1.8
const MAGNET_FAN_OFFSETS := [
	Vector2(0.0, -3.5),
	Vector2(0.0, -6.0),
	Vector2(0.0, 3.2),
	Vector2(-3.5, 0.0),
	Vector2(3.5, 0.0),
	Vector2(0.0, -8.5),
]
@export_range(5, 30, 0.5, "suffix:m") var reach := 16.0
@export_range(1, 12, 0.1, "suffix:m/s") var reel_speed := 9.8
@export_range(12, 32, 0.5, "suffix:m/s") var cast_speed := 19.0
var phase := Phase.READY
var attached: bool:
	get: return phase == Phase.REELING
var anchor := Vector3.ZERO
var length_m := 0.0
var cargo: RigidBody3D
var _endpoint: Node3D
var _local_hit := Vector3.ZERO
var _origin := Vector3.ZERO
var _flight := Vector3.ZERO
var _direction := Vector3.FORWARD
var _time := 0.0
var _duration := 0.0
var _tension := 0.0
var _tension_vis := 0.0
var _kick := 0.0
var _rise := 0.0
var _wake := 0.0
var _near := false
var _last_lock_id := 0
var _reticle_spring := SpringMath.new(9.0, 0.55, 1.35, 1.0)
var _creak_cadence := {}
var _rig := Rig.new()
var _sound := Audio.new()


func _build_visuals() -> void:
	wrist_mounted = true
	grip_height = 0.134
	_aim.pixel_size = 0.0022
	_rig.build(self)
	if not Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		_sound.setup(self)


func _socket() -> Vector3:
	return model.to_global(Rig.GUIDE)


func _muzzle() -> Vector3:
	return model.to_global(Rig.STOW)


func _clear_start() -> Vector3:
	# A shoulder camera can see past the edge even when the left hand cannot.
	var hand := _muzzle()
	var blocked := ray(_chest(), hand)
	if blocked:
		return blocked.position + blocked.normal * 0.055
	return hand


func _find_magnetized_hit(eye: Vector3, dir: Vector3, start: Vector3) -> Dictionary:
	var best_pos := Vector3.ZERO
	var best_node: Node3D = null
	var best_score := -INF
	var tree := get_tree()
	if tree != null:
		for node in tree.get_nodes_in_group(&"grapple_anchor"):
			if not is_instance_valid(node) or not (node is Node3D) or not (node as Node3D).is_visible_in_tree():
				continue
			var p: Vector3 = (node as Node3D).global_position
			var dist := start.distance_to(p)
			if dist < 1.5 or dist > reach + 0.6 or (p - start).dot(dir) <= 0.08:
				continue
			var ang := rad_to_deg(dir.angle_to((p - eye).normalized()))
			var sticky := node.get_instance_id() == _last_lock_id
			var max_ang := MAGNET_CONE_DEG + (MAGNET_STICKY_DEG if sticky else 0.0)
			if ang > max_ang:
				continue
			var los := ray(eye, p)
			if not los.is_empty() and los.collider != node and los.position.distance_to(p) > 0.35:
				continue
			var ang_term := pow(1.0 - clampf(ang / max_ang, 0.0, 1.0), 2.0) * 0.65
			var dist_term := (1.0 - clampf(absf(dist - 9.5) / maxf(reach, 1.0), 0.0, 1.0)) * 0.18
			var score := ang_term + dist_term + 0.22 + (0.12 if sticky else 0.0)
			if score > best_score:
				best_score = score
				best_pos = p
				best_node = node as Node3D
	# Compact angular fan for narrow beams, pipes, and ledge lips barely missed by center ray.
	var cam_basis := actor.camera.global_basis
	for offset in MAGNET_FAN_OFFSETS:
		var probe_dir := dir.rotated(cam_basis.x, deg_to_rad(offset.y)).rotated(cam_basis.y, deg_to_rad(offset.x)).normalized()
		var hit := ray(eye, eye + probe_dir * (reach + 3.0))
		if hit.is_empty() or not _can_hook(hit.collider):
			continue
		var p: Vector3 = hit.position
		var dist := start.distance_to(p)
		if dist > reach or (p - start).dot(dir) <= 0.08:
			continue
		var ang := rad_to_deg(dir.angle_to((p - eye).normalized()))
		var sticky: bool = hit.collider.get_instance_id() == _last_lock_id
		var max_ang := MAGNET_CONE_DEG + (MAGNET_STICKY_DEG if sticky else 0.0)
		if ang > max_ang:
			continue
		var ang_term := pow(1.0 - clampf(ang / max_ang, 0.0, 1.0), 2.0) * 0.65
		var dist_term := (1.0 - clampf(absf(dist - 9.5) / maxf(reach, 1.0), 0.0, 1.0)) * 0.18
		var score := ang_term + dist_term + 0.10 + (0.10 if sticky else 0.0)
		if score > best_score:
			best_score = score
			best_pos = p
			best_node = hit.collider
	if best_node != null:
		return {"position": best_pos, "collider": best_node}
	return {}


func _path() -> Dictionary:
	var eye := actor.camera.global_position
	var dir := -actor.camera.global_basis.z
	var start := _clear_start()
	var point := start + dir * reach
	var hit := ray(eye, eye + dir * (reach + 4.0))
	if not hit.is_empty() and _can_hook(hit.collider) and (hit.position-start).dot(dir) > 0.08:
		# End just inside the aimed surface. A moving target can still dodge.
		point = start + (hit.position + dir * 0.09 - start).limit_length(reach)
	else:
		var mag := _find_magnetized_hit(eye, dir, start)
		if not mag.is_empty():
			var mag_pos: Vector3 = mag.position
			var aim_dir: Vector3 = (mag_pos - start).normalized()
			point = start + (mag_pos + aim_dir * 0.09 - start).limit_length(reach)
		elif not hit.is_empty() and (hit.position-start).dot(dir) > 0.08:
			point = start + (hit.position + dir * 0.09 - start).limit_length(reach)
	var distance := start.distance_to(point)
	var span := clampf(0.075 + distance / cast_speed, 0.13, 1.35)
	return {"start":start, "time":span, "velocity":(point-start)/span - DROP*span*0.5}


func _can_hook(node: Node3D) -> bool:
	if node is StaticBody3D:
		return true
	if node is RigidBody3D:
		return not node.freeze and (node.has_method("get_radius") or node.has_method("get_crate_dimension"))
	return false


func target() -> Dictionary:
	# The reticle traces the same parabola as the claw, including obstructions
	# above a clear line of sight. Aim-assist magnetism only shapes initial cast aim.
	var path := _path()
	var prev: Vector3 = path.start
	var drawn := 0
	var dots := _rig.path.multimesh
	var result := {}
	for i in SEGMENTS:
		var t: float = path.time * (i+1.0) / SEGMENTS
		var p: Vector3 = path.start + path.velocity*t + DROP*(0.5*t*t)
		var collision := ray(prev, p)
		if not collision.is_empty():
			if _can_hook(collision.collider):
				result = {"point":collision.position,"node":collision.collider}
			break
		if i > 0:
			var size := clampf(p.distance_to(actor.camera.global_position) * 0.16, 0.45, 1.6)
			dots.set_instance_transform(drawn, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), p))
			drawn += 1
		prev = p
	dots.visible_instance_count = drawn
	return result


func primary() -> void:
	if phase != Phase.READY:
		_recall()
		return
	var path := _path()
	_origin = path.start
	_flight = path.velocity
	_duration = path.time
	_time = 0.0
	anchor = _origin
	_direction = _flight.normalized()
	_kick = 1.0
	_wake = 1.0
	phase = Phase.CASTING
	_aim.hide()
	_rig.path.hide()
	Feel.emit_camera_feedback(actor, 0.10, 1.7, -_direction * 0.022, 0.0)
	_sound.play(Audio.Cue.CAST, _origin)


func secondary() -> void:
	_recall()


func handle_event(event: InputEvent) -> bool:
	if attached and event is InputEventKey and (event.physical_keycode == KEY_CTRL or event.keycode == KEY_CTRL):
		return true
	if attached and event.is_action_pressed("jump"):
		if not cargo:
			var horiz := Vector3(actor.velocity.x, 0.0, actor.velocity.z)
			if horiz.length() > 1.0:
				horiz = (horiz * 1.08).limit_length(13.5)
				actor.velocity.x = horiz.x
				actor.velocity.z = horiz.z
			actor.velocity.y = maxf(actor.velocity.y, 4.8)
			Feel.launch(self, actor, actor.velocity, &"rope_creak", {"boost_mult": 0.42, "silent_ecology": true})
		_recall()
		return true
	return super.handle_event(event)


func _catch(hit: Dictionary) -> void:
	anchor = hit.position
	if not _can_hook(hit.collider):
		_recall()
		return
	_endpoint = hit.collider
	cargo = _endpoint as RigidBody3D
	anchor += hit.normal * 0.027
	_local_hit = _endpoint.to_local(anchor)
	length_m = anchor.distance_to(_chest())
	phase = Phase.REELING
	_time = 0.0
	_tension = 0.0
	_tension_vis = 0.45
	_near = false
	_wake = 0.85
	_creak_cadence.clear()
	Feel.emit_camera_feedback(actor, 0.14, -1.3, _direction * 0.036, 0.0)
	Feel.latch(self, anchor, &"rope_creak", 0.52, _direction)
	_sound.play(Audio.Cue.CATCH, anchor)


func _recall() -> void:
	if phase == Phase.RETURNING or phase == Phase.READY:
		return
	var was_reeling := phase == Phase.REELING
	phase = Phase.RETURNING
	_endpoint = null
	cargo = null
	_time = 0.0
	_tension = 0.0
	_tension_vis = 0.0
	_near = false
	_wake = 0.5
	_creak_cadence.clear()
	if was_reeling:
		Feel.grant_coyote(actor, 0.18)
	_sound.reel(_socket(), false)
	_sound.play(Audio.Cue.RETURN, _socket())


func cancel() -> void:
	phase = Phase.READY
	_endpoint = null
	cargo = null
	length_m = 0.0
	_tension = 0.0
	_tension_vis = 0.0
	_near = false
	_kick = 0.0
	_wake = 0.0
	_last_lock_id = 0
	_reticle_spring.reset(1.0, 0.0)
	_creak_cadence.clear()
	_rig.dock()
	_sound.stop()


func _chest() -> Vector3:
	return actor.global_position + Vector3.UP * (1.13 - actor._crouch_t*0.33)


func assist_motion(wish: Vector3, dt: float) -> void:
	_time += dt
	match phase:
		Phase.CASTING:
			var t := minf(_time, _duration)
			var next := _origin + _flight*t + DROP*(0.5*t*t)
			var hit := ray(anchor, next)
			_direction = (_flight + DROP*t).normalized()
			if not hit.is_empty():
				_catch(hit)
			else:
				anchor = next
				if _time >= _duration or anchor.distance_to(_chest()) > reach+1.0:
					_recall()
		Phase.REELING:
			_pull(wish, dt)
		Phase.RETURNING:
			anchor = anchor.move_toward(_muzzle(), (15.0 + minf(_time*65.0, 20.0)) * dt)
			if anchor.distance_to(_muzzle()) < 0.035:
				cancel()
				_sound.play(Audio.Cue.DOCK, _socket())


func _pull(wish: Vector3, dt: float) -> void:
	if not is_instance_valid(_endpoint) or not _can_hook(_endpoint) or _endpoint.is_queued_for_deletion():
		_recall()
		return
	anchor = _endpoint.to_global(_local_hit)
	var chest := _chest()
	var diff := anchor - chest
	var distance := diff.length()
	var blocker := ray(chest, anchor, 1)
	# Swinging underneath a round pipe brings its opposite side between the
	# player and the hook. Only a separate obstruction should sever this line.
	if distance > reach+1.5 or (blocker and (blocker.collider != _endpoint or blocker.position.distance_to(anchor) > 0.65)):
		_recall()
		return
	var dir := diff.normalized()
	_direction = _socket().direction_to(anchor)
	var boosted := Input.is_key_pressed(KEY_SHIFT)
	var rate := reel_speed * (1.28 if boosted else 1.0)
	if cargo:
		var center := cargo.to_global(cargo.center_of_mass)
		var gap := chest.distance_to(center)
		var stop: float = 1.28 + (cargo.get_radius() if cargo.has_method("get_radius") else cargo.get_half_height())
		var was_near := _near
		_near = gap < stop + (0.24 if was_near else 0.0)
		if _near and not was_near:
			cargo.linear_velocity *= 0.14
			cargo.angular_velocity *= 0.3
		if not _near:
			cargo.sleeping = false
			var pull := center.direction_to(chest)
			var speed := minf(rate, maxf(1.6, (gap-stop)*3.2))
			var acceleration := clampf(300.0 / cargo.mass, 12.0, 38.0)
			cargo.linear_velocity = cargo.linear_velocity.move_toward(pull * speed, acceleration * dt)
			_tension_vis = lerpf(_tension_vis, clampf(speed / maxf(rate, 1.0), 0.25, 0.85), 1.0 - exp(-10.0 * dt))
		else:
			_tension_vis = lerpf(_tension_vis, 0.12, 1.0 - exp(-10.0 * dt))
		length_m = distance
		_sound.reel(_socket(), not _near)
		return
	var last := length_m
	var easing := Input.is_key_pressed(KEY_CTRL)
	if easing:
		length_m = minf(reach, length_m + rate * dt)
	else:
		# Crisp initial bite + smooth final approach ease. A blocked winch slips.
		rate *= lerpf(0.68, 1.0, smoothstep(0.0, 0.11, _time)) * lerpf(0.42, 1.0, smoothstep(1.55, 4.0, distance))
		length_m = maxf(distance-0.83, move_toward(length_m, minf(length_m, 1.55), rate * dt))
	var reel_delta := absf(last - length_m)
	_sound.reel(_socket(), reel_delta > 0.001)
	# The player already integrated gravity this tick. A slack cable cannot
	# push. A taut one adds a damped spring force only along its own axis.
	var stretch := distance - length_m
	var closing_speed := actor.velocity.dot(dir)
	var winding := (last-length_m) / dt
	_tension = clampf(stretch*105.0 + (winding-closing_speed)*11.5, 0.0, 65.0) if stretch > 0.0 else 0.0
	# A blocked first step must not store enough spring energy to slam the
	# player into the far side. Limit powered take-up, not the existing swing.
	_tension = minf(_tension, maxf(0.0, ((13.4 if boosted else 11.2) - closing_speed) / dt))
	_tension_vis = lerpf(_tension_vis, clampf(_tension / 55.0, 0.0, 1.0), 1.0 - exp(-14.0 * dt))
	if _tension > 14.0 and reel_delta > 0.001:
		Feel.roll_or_slide_tick(self, _socket(), reel_delta / maxf(dt, 0.001), null, _creak_cadence, dt, {
			"cue": &"rope_creak",
			"step_distance": 2.4,
			"min_speed": 1.8,
			"player_coupled": true,
			"silent_ecology": true,
		})
	# Steering forward under a high anchor should not drive the player into
	# the floor. Pump tangentially without pushing downward.
	var steering := wish.slide(dir)
	steering.y = maxf(steering.y, 0.0)
	# Taper upward work near the pivot. Crossing underneath should carry the
	# player forward instead of throwing them vertically at the ceiling.
	if dir.y > 0.10 and distance < 3.8:
		_tension = minf(_tension, maxf(0, (4.25-actor.velocity.y)/(dir.y*dt)))
	var prior := actor.velocity
	var limit := 14.2 if boosted else 11.5
	var powered := prior + dir * _tension * dt
	# Cap work added by the winch, never erase existing downward momentum.
	actor.velocity = powered.limit_length(maxf(limit,prior.length())) + steering * 12.5 * dt


func update_tool(dt: float) -> void:
	if level._has_active_modal():
		_rig.path.hide()
		_sound.reel(_socket(), false)
		return
	_kick = move_toward(_kick, 0.0, 5.0*dt)
	_wake *= exp(-7.2*dt)
	_rise = move_toward(_rise, 1.0 if phase != Phase.READY else 0.0, dt*7.0)
	var pitch := clampf(actor.pitch, -0.8, 0.92)
	if attached:
		pitch = clampf(asin(clampf(_direction.y, -1, 1)), -0.8, 1.17)
	var wrist := hand_target()
	var basis := model.global_basis
	wrist += basis * Vector3(0.035 * _rise, 0.10 * _rise + 0.19*sin(pitch), 0.083*_kick - 0.055*_rise)
	model.global_basis = basis * Basis(Vector3.RIGHT, pitch + 0.16*_kick)
	model.global_position = wrist - model.global_basis.y*grip_height
	model.global_position += _clear_start() - _muzzle()
	_rig.path.visible = phase == Phase.READY and _aim.visible
	if phase == Phase.READY:
		if _aim.visible:
			var aim := target()
			var lock_id: int = aim.node.get_instance_id() if not aim.is_empty() else 0
			if lock_id != 0 and lock_id != _last_lock_id:
				_reticle_spring.impulse(6.5)
			_last_lock_id = lock_id
			var r_scale := clampf(_reticle_spring.step(dt, 1.12 if lock_id != 0 else 0.92), 0.75, 1.6)
			_aim.pixel_size = 0.0022 * r_scale
			if not aim.is_empty():
				_aim.global_position = aim.point
			else:
				_aim.global_position = actor.camera.global_position - actor.camera.global_basis.z * 2.0
			_aim.modulate = Finish.valid if not aim.is_empty() else Finish.focus
		return
	_aim.hide()
	var bow := -minf(1.8, maxf(0.0, length_m-_socket().distance_to(anchor))*0.38)
	if phase == Phase.CASTING:
		bow = 0.125 * -DROP.y * _time * _time * 0.68
	elif phase == Phase.RETURNING:
		bow = -minf(0.26, _socket().distance_to(anchor)*0.06)
		_direction = _socket().direction_to(anchor)
	else:
		bow += _wake * 0.47
	_rig.deploy(anchor, _direction, _socket(), bow, _wake*0.14, dt, phase == Phase.RETURNING, _tension_vis)


func hint() -> String:
	match phase:
		Phase.CASTING:
			return "左键  中途收回"
		Phase.REELING:
			if cargo:
				return ("已拉到身边" if _near else "正在拉回物品") + "     左键  收钩"
			return "WASD  借力     Shift  加速     Ctrl  放绳     左键  收钩     空格  跳离"
		Phase.RETURNING:
			return "正在收钩"
	return "左键  抛钩     命中自动收绳，再点收钩"
