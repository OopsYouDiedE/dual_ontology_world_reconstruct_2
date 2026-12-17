@tool
class_name Umbrella
extends "res://interactables/FieldTool.gd"
## The moving rim returns an incoming object. Fully open silk absorbs its speed.
signal intercepted(body: RigidBody3D, returned: bool)
const Rig := preload("ParasolRig.gd")
const Cues := preload("res://framework/audio/InteractionCues.gd")
const Feel := preload("res://framework/player/GameFeelFeedback.gd")
const SpringMath := preload("res://framework/math/SecondOrderDynamics.gd")
const OPEN_TIME := 0.24
const CLOSE_TIME := 0.16
const PANELS := 4
const STITCH_TIME := 1.65
const ARREST_RATE := 11.5
const UPDRAFT_RATE := 6.8
@export_range(0.75, 5.0, 0.05, "suffix:m/s") var descent_speed := 1.9
@export_range(3.0, 11.0, 0.1, "suffix:m/s") var glide_speed := 7.8
var opened := false
var condition := PANELS
var _rig := Rig.new()
var _sound := Cues.new()
var _bank_spring := SpringMath.new(3.8, 0.72, 0.85, 0.0)
var _pitch_spring := SpringMath.new(3.6, 0.78, 0.75, 0.0)
var _flourish := 0.0
var _spread := 0.0
var _brace := 0.0
var _return_ready := false
var _flash := 0.0
var _returned := false
var _stitch := 0.0
var _wind_load := 0.0
var _wind_phase := 0.0
var _in_updraft := false
var _query := PhysicsShapeQueryParameters3D.new()
var _cooldowns := {}


func _build_visuals() -> void:
	wrist_mounted = true
	grip_height = 0.38
	_rig.build(self)
	_sound.setup(self)
	var sphere := SphereShape3D.new()
	sphere.radius = 2.65
	_query.shape = sphere
	_query.collision_mask = 0xffffffff


func primary() -> void:
	if opened:
		secondary()
		return
	if condition == 0:
		return
	opened = true
	_return_ready = _spread < 0.05
	_flourish = 1.0 if _return_ready else 0.0
	_stitch = 0.0
	_sound.play(Cues.Cue.UNFURL, hand_target())
	var airborne := not actor.is_on_floor() and not _in_water()
	var fall_strength := clampf(-actor.velocity.y / 10.0, 0.0, 1.0) if airborne else 0.0
	var fov_kick := 1.15 + (0.65 + 0.95 * fall_strength if airborne else 0.0)
	var trauma := (0.045 + 0.04 * fall_strength) if airborne else 0.025
	var punch := Vector3.UP * (0.018 + 0.014 * fall_strength) if airborne else Vector3.ZERO
	Feel.emit_camera_feedback(actor, trauma, fov_kick, punch, 0.0)
	Feel.latch(self, hand_target(), &"impact_fabric", 0.36 if airborne else 0.22, Vector3.UP)


func secondary() -> void:
	if opened:
		_sound.play(Cues.Cue.FOLD, hand_target())
		if not actor.is_on_floor() and not _in_water():
			Feel.emit_camera_feedback(actor, 0.02, -0.75, Vector3.ZERO, 0.0)
	opened = false
	_return_ready = false
	_in_updraft = false


func cancel() -> void:
	opened = false
	_return_ready = false
	_spread = 0.0
	_flash = 0.0
	_flourish = 0.0
	_stitch = 0.0
	_wind_load = 0.0
	_wind_phase = 0.0
	_in_updraft = false
	_bank_spring.reset(0.0, 0.0)
	_pitch_spring.reset(0.0, 0.0)
	_cooldowns.clear()
	_rig.pose(0.0, 0.0, PANELS - condition, 0.0, false)


func on_fast_travel() -> void:
	cancel()


func update_tool(dt: float) -> void:
	_aim.hide()
	var grip := _grip()
	model.global_basis = _orientation()
	model.global_position = grip - model.global_basis.y*grip_height
	if is_gliding():
		_wind_phase += dt * (10.5 + _wind_load * 14.0)
	_rig.pose(_aperture(), _brace, PANELS - condition, _flash, _returned, _wind_load, _wind_phase)


func unfurl_pose() -> float:
	return sin(_flourish*TAU) * smoothstep(0,0.32,_flourish)


func get_glide_lean() -> Vector2:
	return Vector2(_pitch_spring.y, _bank_spring.y)


func _aperture() -> float:
	return 1.0 - (1.0 - _spread) * (1.0 - _spread)


func _grip() -> Vector3:
	var wrist := Vector3(-0.29, 1.14 - actor._crouch_t*0.33, -0.39)
	var stop := Vector3(-0.26, 1.69, -0.30).lerp(Vector3(-0.17, 1.19 - actor._crouch_t*0.33, -0.48), _brace)
	var facing := Basis(Vector3.UP, actor.body_yaw)
	var t := 1.0 - _flourish
	var arc := sin(PI*t)
	var sweep := Vector3(-0.19*arc, 0.18*arc, -0.12*sin(TAU*t))
	return actor.global_position + facing * (wrist.lerp(stop, _aperture()) + sweep)


func _orientation() -> Basis:
	var facing := Basis(Vector3.UP, actor.body_yaw)
	var glide_w := (1.0 - _brace) * _spread
	var sway := clampf(-actor.velocity.dot(facing.x)*0.022, -0.2, 0.2) * (1.0-_brace)
	var bank := _bank_spring.y * glide_w
	var glide_pitch := _pitch_spring.y * glide_w
	var tilt := -PI/2 + clampf(0.13 + actor.pitch*0.56, -0.38, 0.83)
	# Get the hub out in front immediately. The hem then sweeps outwards.
	var thrust := smoothstep(0.0, 0.3, _spread)
	var carry := 0.72 * (1.0 - thrust)
	return facing * Basis(Vector3.RIGHT, tilt*_brace*thrust - 0.36*(1.0-thrust) + glide_pitch) * Basis(Vector3.BACK, carry + sway*_spread + bank) * Basis(Vector3.UP, -TAU*smoothstep(0,1,_flourish))


func is_gliding() -> bool:
	return opened and held and model.visible and not actor.is_on_floor() and not _in_water()


func _in_water() -> bool:
	return is_instance_valid(actor.water_volume) and actor.water_volume.swimming(actor)


func _sample_updraft_lift() -> float:
	if not is_inside_tree() or not is_instance_valid(actor):
		return 0.0
	var direct_vol: Variant = actor.get("updraft_volume")
	if is_instance_valid(direct_vol):
		if direct_vol.has_method("get_lift_speed"):
			return maxf(0.0, float(direct_vol.call("get_lift_speed", actor.global_position)))
		var v_lift: Variant = direct_vol.get("lift_speed")
		if v_lift is float or v_lift is int:
			return maxf(0.0, float(v_lift))
	var tree := get_tree()
	if tree == null:
		return 0.0
	var best_lift := 0.0
	for node in tree.get_nodes_in_group(&"updraft_volume"):
		if not is_instance_valid(node) or not (node is Node3D) or not (node as Node3D).is_visible_in_tree():
			continue
		if node.has_method("get_lift_speed"):
			best_lift = maxf(best_lift, float(node.call("get_lift_speed", actor.global_position)))
		elif node is Area3D and (node as Area3D).overlaps_body(actor):
			var lift_val: Variant = node.get("lift_speed")
			best_lift = maxf(best_lift, float(lift_val) if (lift_val is float or lift_val is int) else 6.2)
	return best_lift


func assist_motion(wish: Vector3, dt: float) -> void:
	var swimming := _in_water()
	var grounded := actor.is_on_floor()
	_flourish = maxf(0.0, _flourish - dt*2.45)
	_brace = move_toward(_brace, float(grounded), dt * 6.0)
	_spread = move_toward(_spread, float(opened), dt / (OPEN_TIME if opened else CLOSE_TIME))
	_flash = move_toward(_flash, 0.0, dt * 3.5)
	for id in _cooldowns.keys():
		_cooldowns[id] -= dt
		if _cooldowns[id] <= 0:
			_cooldowns.erase(id)
	if opened:
		_intercept(dt)
	elif _spread == 0.0 and condition < PANELS and grounded:
		_stitch += dt
		if _stitch >= STITCH_TIME:
			condition += 1
			_stitch = 0.0
			_sound.play(Cues.Cue.TICK, hand_target(), 1.25)
	var gliding_now := not grounded and not swimming and opened
	if gliding_now:
		var facing := Basis(Vector3.UP, actor.body_yaw)
		var planar := actor.velocity.slide(Vector3.UP)
		var speed_ratio := clampf(planar.length() / maxf(glide_speed, 1.0), 0.0, 1.4)
		var target_bank := clampf(-wish.dot(facing.x) * 0.24 * (0.45 + 0.55 * speed_ratio), -0.26, 0.26)
		var target_pitch := clampf(-(-wish.dot(facing.z)) * 0.14 * speed_ratio, -0.16, 0.16)
		_bank_spring.step(dt, target_bank)
		_pitch_spring.step(dt, target_pitch)
	else:
		_bank_spring.step(dt, 0.0)
		_pitch_spring.step(dt, 0.0)
		_wind_load = move_toward(_wind_load, 0.0, dt * 4.5)
		_in_updraft = false
	if not gliding_now:
		return
	var brake := _aperture()
	var updraft_lift := _sample_updraft_lift()
	if updraft_lift > 0.0:
		var target_up := clampf(updraft_lift, 1.5, 9.0)
		var up_k := 1.0 - exp(-UPDRAFT_RATE * brake * dt)
		actor.velocity.y = lerpf(actor.velocity.y, target_up, up_k)
		if not _in_updraft:
			_in_updraft = true
			Feel.emit_camera_feedback(actor, 0.065, 2.2, Vector3.UP * 0.022, 0.0)
	else:
		_in_updraft = false
		if actor.velocity.y >= 0.0:
			_wind_load = lerpf(_wind_load, clampf(actor.velocity.length() / maxf(glide_speed, 1.0), 0.0, 1.2) * brake, 1.0 - exp(-8.0 * dt))
			return
		# Smooth gravity-compensated exponential arrest so descent settles cleanly at `terminal`
		# without a jarring snap or adding upward altitude on rapid open/close.
		var terminal := -clampf(descent_speed, 0.75, 5.0)
		var excess := terminal - actor.velocity.y
		if excess > 0.0:
			var fall_mult: float = actor.movement.jump_fall_gravity_mult if actor.movement != null else 1.45
			var grav_comp := actor.gravity * fall_mult * brake * dt
			var damp := 1.0 - exp(-ARREST_RATE * brake * dt)
			actor.velocity.y = minf(terminal, actor.velocity.y + excess * damp + minf(excess, grav_comp))
	var height := actor.jump_takeoff_y - actor.global_position.y
	var glide := glide_speed if height > 0.40 or actor.global_position.y > actor.jump_takeoff_y + 1.1 else minf(4.2, glide_speed)
	var horiz := actor.velocity.slide(Vector3.UP)
	var flat: Vector3
	if wish.length_squared() > 0.01:
		# Preserve overspeed (e.g. from grapple detach) via gentle air drag rather than hard clamping.
		var target_spd := maxf(glide, horiz.length() * exp(-2.2 * dt))
		flat = horiz.move_toward(wish.normalized() * target_spd, dt * 21.0 * brake)
	else:
		flat = horiz * exp(-3.2 * brake * dt)
	actor.velocity.x = flat.x
	actor.velocity.z = flat.z
	var air_target := clampf(flat.length() / maxf(glide_speed, 1.0) + (0.45 if _in_updraft else 0.0), 0.15, 1.35) * brake
	_wind_load = lerpf(_wind_load, air_target, 1.0 - exp(-7.5 * dt))


func _intercept(dt: float) -> void:
	var normal := _orientation().y
	var hub := _grip() + normal * (Rig.CROWN - grip_height - 0.125)
	_query.transform = Transform3D(Basis.IDENTITY, hub + normal*0.52)
	var space := get_world_3d().direct_space_state
	for hit in space.intersect_shape(_query, 48):
		var body := hit.collider as RigidBody3D
		if not body or body.freeze or body.sleeping or _cooldowns.has(body.get_instance_id()):
			continue
		var incoming := body.linear_velocity
		var closing := -normal.dot(incoming)
		if closing < 1.9:
			continue
		var center := body.to_global(body.center_of_mass)
		var offset := center - hub
		var depth := offset.dot(normal)
		var radius := _radius(body)
		# Sweep the next step against the moving disk. Exclude anything coming
		# from behind, already past the grip, or separated by a solid wall.
		if depth < -0.26 or depth > radius + closing*dt:
			continue
		var contact := offset + incoming * clampf((depth-radius)/closing, 0.0, dt)
		if contact.slide(normal).length() > Rig.RADIUS*_aperture() + radius:
			continue
		if ray(actor.global_position + Vector3.UP*1.12, center, 1).get("collider", body) != body:
			continue
		_resolve(body, normal, incoming)
		if not opened:
			return


func _radius(body: RigidBody3D) -> float:
	if body.has_method("get_radius"):
		return body.get_radius()
	if body.has_method("get_half_height"):
		return body.get_half_height()
	for child in body.get_children():
		if child is CollisionShape3D and child.shape is SphereShape3D:
			return child.shape.radius
	return 0.12


func _resolve(body: RigidBody3D, normal: Vector3, incoming: Vector3) -> void:
	_cooldowns[body.get_instance_id()] = 0.32
	_flash = 1.0
	_returned = _return_ready and _spread < 1.0
	if _returned:
		var outgoing := incoming.bounce(normal)
		if _brace > 0.7:
			# The rim flicks the ball up into an arc. Turn to choose its return line.
			var speed := clampf(incoming.length()*1.26, 10.0, 26.0)
			outgoing = outgoing.slide(Vector3.UP).normalized() * speed + Vector3.UP * clampf(3.7 + actor.pitch * 3.4, 1.55, 7.8)
		body.linear_velocity = outgoing
		_sound.play(Cues.Cue.RETURN, _grip())
		Feel.emit_camera_feedback(actor, 0.16, -2.1, normal * 0.035, 0.028)
	else:
		condition = maxi(0, condition - (2 if body.mass >= 18.0 else 1))
		body.linear_velocity = normal*1.15 + incoming.slide(normal)*0.17
		body.angular_velocity *= 0.35
		_sound.play(Cues.Cue.BREAK if condition == 0 else Cues.Cue.BLOCK, _grip())
		Feel.emit_camera_feedback(actor, 0.23, -0.7, -normal * 0.036, 0.0)
		if condition == 0:
			opened = false
			_return_ready = false
	intercepted.emit(body, _returned)


func hint() -> String:
	var state := "伞面 %d/%d" % [condition, PANELS]
	if not opened:
		if condition < PANELS:
			return state + " · 落地收伞修补  %.1f 秒" % (STITCH_TIME - _stitch) + ("     左键  开伞" if condition else "")
		return "左键  开伞弹回     撑开格挡 · 空中滑翔"
	if _flash > 0.0:
		state = ("弹回  " if _returned else "格挡  ") + state
	if _spread < 1.0 and _return_ready:
		return state + "     开伞反弹"
	return state + ("     WASD  滑翔" if is_gliding() else "     正面格挡") + "     左键 / 右键  收伞"
