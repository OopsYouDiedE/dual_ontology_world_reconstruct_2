@tool
extends "res://interactables/FieldTool.gd"
## The moving rim returns an incoming object. Fully open silk absorbs its speed.
signal intercepted(body: RigidBody3D, returned: bool)
const Rig := preload("ParasolRig.gd")
const Cues := preload("res://framework/audio/InteractionCues.gd")
const OPEN_TIME := 0.24
const CLOSE_TIME := 0.16
const PANELS := 4
const STITCH_TIME := 1.65
@export_range(0.75, 5.0, 0.05, "suffix:m/s") var descent_speed := 1.9
@export_range(3.0, 11.0, 0.1, "suffix:m/s") var glide_speed := 7.8
var opened := false
var condition := PANELS
var _rig := Rig.new()
var _sound := Cues.new()
var _flourish := 0.0
var _spread := 0.0
var _brace := 0.0
var _return_ready := false
var _flash := 0.0
var _returned := false
var _stitch := 0.0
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
	actor.kick_fov(1.15)


func secondary() -> void:
	if opened:
		_sound.play(Cues.Cue.FOLD, hand_target())
	opened = false
	_return_ready = false


func cancel() -> void:
	opened = false
	_return_ready = false
	_spread = 0.0
	_flash = 0.0
	_flourish = 0.0
	_stitch = 0.0
	_cooldowns.clear()
	_rig.pose(0.0, 0.0, PANELS - condition, 0.0, false)


func on_fast_travel() -> void:
	cancel()


func update_tool(_dt: float) -> void:
	_aim.hide()
	var grip := _grip()
	model.global_basis = _orientation()
	model.global_position = grip - model.global_basis.y*grip_height
	_rig.pose(_aperture(), _brace, PANELS - condition, _flash, _returned)


func unfurl_pose() -> float:
	return sin(_flourish*TAU) * smoothstep(0,0.32,_flourish)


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
	var sway := clampf(-actor.velocity.dot(facing.x)*0.022, -0.2, 0.2) * (1.0-_brace)
	var tilt := -PI/2 + clampf(0.13 + actor.pitch*0.56, -0.38, 0.83)
	# Get the hub out in front immediately. The hem then sweeps outwards.
	var thrust := smoothstep(0.0, 0.3, _spread)
	var carry := 0.72 * (1.0 - thrust)
	return facing * Basis(Vector3.RIGHT, tilt*_brace*thrust - 0.36*(1.0-thrust)) * Basis(Vector3.BACK, carry + sway*_spread) * Basis(Vector3.UP, -TAU*smoothstep(0,1,_flourish))


func is_gliding() -> bool:
	return opened and held and model.visible and not actor.is_on_floor() and not _in_water()


func _in_water() -> bool:
	return is_instance_valid(actor.water_volume) and actor.water_volume.swimming(actor)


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
	if grounded or swimming or not opened or actor.velocity.y >= 0.0:
		return
	# Air resistance removes speed only. A standing hop cannot start a flight.
	var brake := _aperture()
	var terminal := -clampf(descent_speed, 0.75, 5.0)
	if actor.velocity.y < terminal:
		actor.velocity.y = minf(terminal, actor.velocity.y + dt*brake*58.0)
	var height := actor.jump_takeoff_y - actor.global_position.y
	var glide := glide_speed if height > 0.40 or actor.global_position.y > actor.jump_takeoff_y + 1.1 else minf(4.2,glide_speed)
	var flat := actor.velocity.slide(Vector3.UP).move_toward(wish * glide, dt * 21.0 * brake)
	actor.velocity.x = flat.x
	actor.velocity.z = flat.z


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
		actor.kick_fov(-2.1)
		actor.add_camera_trauma(0.16)
	else:
		condition = maxi(0, condition - (2 if body.mass >= 18.0 else 1))
		body.linear_velocity = normal*1.15 + incoming.slide(normal)*0.17
		body.angular_velocity *= 0.35
		_sound.play(Cues.Cue.BREAK if condition == 0 else Cues.Cue.BLOCK, _grip())
		actor.add_camera_trauma(0.23)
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
