@tool
class_name Seesaw
extends "res://interactables/LaunchSurface.gd"
## Lever catapult with second-order damped tilt response, fulcrum deadzone
## anti-jitter, weight-drop impulse scaling, ground-stop recoil, and wood audio/camera cues.

const Dynamics := preload("res://framework/math/SecondOrderDynamics.gd")

@export_range(1.0, 6.0, 0.1, "suffix:m/s") var min_impact := 1.65
@export_range(7.0, 14.0, 0.25, "suffix:m/s") var launch_limit := 10.6
@export_range(1.0, 8.0, 0.2, "suffix:°") var static_max_tilt_deg := 4.2
@export_range(6.0, 16.0, 0.5, "suffix:°") var whip_max_tilt_deg := 11.5
@export_range(0.15, 0.60, 0.02, "suffix:m") var fulcrum_deadzone := 0.34
@export_range(1.0, 8.0, 0.1, "suffix:Hz") var tilt_freq_hz := 2.6
@export_range(0.20, 1.20, 0.02) var tilt_damping := 0.68
@export_range(0.0, 0.30, 0.01) var catapult_inward_ratio := 0.14

var _board := Node3D.new()
var _side := 1.0
var last_launch_speed := 0.0

var _tilt_spring := Dynamics.new(2.6, 0.68, 0.65, 0.0)
var _target_rings: Array[MeshInstance3D] = []
var _stop_hit_cooldown := 0.0
var _creak_cadence := {"dist": 0.0}


func _init() -> void:
	launch_cue = &"impact_wood"
	anticipation_time = 0.0


func _build_visuals() -> void:
	add_child(_board)
	var brass := Finish.hardware()
	var dark := _make_mat(Finish.iron)
	var deck := _add_box(self, "Landing", Vector3(5.4, TOP, 1.88), Vector3.UP * TOP * 0.5, dark, true)
	surface_body = deck.get_parent()
	deck.hide()
	_add_box(self, "Fulcrum", Vector3(0.45, 0.24, 1.72), Vector3.UP * 0.12, dark)
	_add_cyl(self, "Axle", 0.118, 0.118, 1.96, Vector3.UP * 0.15, brass, 24, Vector3(90, 0, 0))
	_add_box(_board, "Beam", Vector3(5.4, 0.14, 1.88), Vector3.UP * 0.235, Finish.wood(Finish.board))
	_target_rings.clear()
	for side in [-1, 1]:
		var paint := _make_mat(Finish.focus if side < 0 else Finish.valid, 0.16)
		_target_rings.append(_add_torus(_board, "Target", 0.59, 0.67, Vector3(1.54 * side, TOP, 0), paint))
		_add_box(_board, "Stripe", Vector3(0.1, 0.02, 1.85), Vector3(2.5 * side, TOP, 0), paint)
	sense(Vector3(5.2, 1.1, 1.74))


func impact(body: PhysicsBody3D, at: Vector3, speed: float) -> bool:
	if absf(at.x) < 0.4 or speed < min_impact:
		return false
	_side = signf(at.x)
	var body_mass := _mass(body)
	var impact_world := to_global(Vector3(clampf(at.x, -2.4, 2.4), TOP, 0.0))
	# The opposite loads share a single impulse. No energy is added on return.
	var inertia := 0.0
	for other in contacts:
		if contacts[other].x * _side < -0.36:
			inertia += _mass(other) * pow(absf(contacts[other].x), 2)
	last_launch_speed = 0.0
	if inertia <= 0.0:
		# Even with no counterweight, give a weighty board slam and wood thud.
		var empty_kick := clampf(speed * 0.32 * sqrt(body_mass / 25.0), 0.45, 2.2)
		_tilt_spring.impulse(-_side * empty_kick)
		FeelFeedback.impact(self, impact_world, speed, null, {
			"material_id": &"wood",
			"cue": &"impact_wood",
			"mass_kg": body_mass,
			"trauma_mult": 0.45,
			"fov_kick_deg": 0.0,
		})
		return false

	var leverage := clampf(absf(at.x) / 1.54, 0.0, 1.0)
	var omega := speed * sqrt(0.78 * body_mass / inertia) * leverage
	for other in contacts:
		if contacts[other].x * _side >= -0.36:
			continue
		var outgoing := minf(launch_limit, omega * absf(contacts[other].x))
		if outgoing >= 1.2:
			var horiz := Vector3.ZERO
			if other is ShoulderPlayer3D and outgoing >= 3.0 and catapult_inward_ratio > 0.0:
				var inward_world := (-signf(contacts[other].x) * global_basis.x).normalized()
				horiz = inward_world * (outgoing * catapult_inward_ratio)
			launch(other, outgoing, horiz)
			last_launch_speed = maxf(last_launch_speed, outgoing)
	if last_launch_speed <= 0.0:
		return false
	if body is RigidBody3D:
		body.linear_velocity.y = 0.0

	# Weight-drop angular whip impulse scaled by lever angular velocity and drop mass.
	var mass_weight := clampf(sqrt(body_mass / 20.0), 0.65, 1.75)
	var whip_vel := clampf(omega * 0.92 * mass_weight, 1.6, 5.2)
	_tilt_spring.impulse(-_side * whip_vel)
	FeelFeedback.impact(self, impact_world, maxf(speed, last_launch_speed * 0.75), null, {
		"material_id": &"wood",
		"cue": &"impact_wood",
		"mass_kg": body_mass,
		"trauma_mult": 0.70,
		"fov_kick_deg": clampf(last_launch_speed * 0.22, 0.0, 2.2),
		"ignore_cooldown": true,
	})
	return true


func _mass(body: PhysicsBody3D) -> float:
	return 65.0 if body is ShoulderPlayer3D else body.mass


func animate(dt: float) -> void:
	_stop_hit_cooldown = maxf(0.0, _stop_hit_cooldown - dt)

	# 1. Static load torque with smooth fulcrum deadzone to eliminate center micro-jitter.
	var net_torque := 0.0
	var has_neg := false
	var has_pos := false
	for body in contacts:
		if not is_instance_valid(body):
			continue
		var lx: float = float(contacts[body].x)
		var arm_weight := smoothstep(fulcrum_deadzone * 0.65, fulcrum_deadzone * 1.35, absf(lx))
		net_torque += _mass(body) * lx * arm_weight
		if lx < -0.36:
			has_neg = true
		elif lx > 0.36:
			has_pos = true

	var static_limit := deg_to_rad(static_max_tilt_deg)
	var whip_limit := deg_to_rad(whip_max_tilt_deg)
	var target_rad := clampf(-net_torque / 420.0, -static_limit, static_limit)

	# 2. Second-order damped angular response with crisp ground-stop bounce.
	_tilt_spring.configure(tilt_freq_hz, tilt_damping, 0.65)
	var angle := _tilt_spring.step(dt, target_rad)
	if absf(angle) > whip_limit:
		_tilt_spring.y = signf(angle) * whip_limit
		if absf(_tilt_spring.yd) > 0.55 and _stop_hit_cooldown <= 0.0:
			_tilt_spring.yd = -_tilt_spring.yd * 0.28
			_stop_hit_cooldown = 0.16
			FeelFeedback.latch(self, to_global(Vector3(-signf(angle) * 2.4, 0.08, 0.0)), &"impact_wood", 0.35, Vector3.DOWN)
		else:
			_tilt_spring.yd = 0.0
		angle = _tilt_spring.y
	elif _tilt_spring.is_settled(target_rad, 0.0004, 0.002):
		_tilt_spring.reset(target_rad, 0.0)
		angle = target_rad

	_board.rotation.z = angle

	# 3. Subtle wood creak cadence when rotating smoothly under load.
	var ang_speed := absf(_tilt_spring.yd)
	if ang_speed > 0.32 and ang_speed < 2.4:
		FeelFeedback.roll_or_slide_tick(self, global_position + Vector3.UP * 0.18, ang_speed * 1.4, null, _creak_cadence, dt, {
			"cue": &"wood_creak",
			"step_distance": 0.42,
			"min_speed": 0.35,
			"silent_ecology": true,
		})

	# 4. Target-ring anticipation cue: gently pulse the opposite end when loaded.
	if _target_rings.size() == 2:
		var breath := 0.28 + 0.24 * sin(Time.get_ticks_msec() * 0.007)
		_set_mat_color(_target_rings[0].material_override, Finish.focus, breath if (has_pos and not has_neg) else 0.16)
		_set_mat_color(_target_rings[1].material_override, Finish.valid, breath if (has_neg and not has_pos) else 0.16)
