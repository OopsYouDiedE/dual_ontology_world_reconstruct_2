@tool
class_name SpringMattress
extends "res://interactables/LaunchSurface.gd"
## High-feel bounce mattress with volume-conserving SquashSpring3D deformation,
## synchronized 48-coil compression, forgiving jump-boost window, crouch absorption,
## and velocity-scaled SPRING_BOING audio + FOV kick.

const Dynamics := preload("res://framework/math/SecondOrderDynamics.gd")

@export_range(5.0, 10.0, 0.25, "suffix:m/s") var first_bounce := 9.55
@export_range(9.0, 14.0, 0.25, "suffix:m/s") var peak_bounce := 10.8
@export_range(2.0, 8.0, 0.1, "suffix:Hz") var bounce_freq_hz := 4.8
@export_range(0.14, 0.80, 0.02) var bounce_damping := 0.28

var chain := 0
var _window := 0.0
var _rider: ShoulderPlayer3D
var _pad := Node3D.new()
var _coils_root := Node3D.new()
var _lights: Array[MeshInstance3D] = []
var _anticipation_ring: MeshInstance3D

var _pad_spring := Dynamics.new(4.8, 0.28, 1.5, 0.0)
var _squash := FeelFeedback.SquashSpring3D.new(Vector3.ONE, 5.2, 0.30, 1.45)
var _target_dip := 0.0
var _dip_hold_timer := 0.0


func _init() -> void:
	launch_cue = &"spring_boing"
	anticipation_time = 0.0
	jump_boost_enabled = true
	jump_boost_bonus = 1.35
	late_boost_window = 0.09


func _build_visuals() -> void:
	var steel := _make_mat(Finish.iron)
	var cream := _make_mat(Finish.porcelain)
	var pad := _add_box(self, "Bed", Vector3(2.8, TOP, 3.2), Vector3.UP * TOP * 0.5, steel, true)
	surface_body = pad.get_parent()
	pad.hide()
	_add_box(self, "Plinth", Vector3(2.78, 0.08, 3.18), Vector3.UP * 0.04, steel)

	# Parent all 48 spring coils under _coils_root pivoted at plinth top (y = 0.08)
	# so coils compress and stretch cleanly with the cushion without mutating collision.
	_coils_root.position = Vector3(0.0, 0.08, 0.0)
	add_child(_coils_root)
	for side in [-1, 1]:
		for i in 8:
			for j in 3:
				_add_torus(_coils_root, "Spring", 0.066, 0.085, Vector3(side * 1.26, 0.014 + 0.035 * j, i * 0.4 - 1.4), Finish.hardware())

	add_child(_pad)
	_add_box(_pad, "Cushion", Vector3(2.8, 0.14, 3.2), Vector3.UP * 0.24, cream)
	_lights.clear()
	for i in 3:
		_lights.append(_add_box(_pad, "Charge", Vector3(0.58, 0.012, 0.12), Vector3(0, 0.313, 0.36 - 0.36 * i), _make_mat(Finish.valid)))
	for side in [-1, 1]:
		_add_box(_pad, "Seam", Vector3(0.12, 0.15, 3.21), Vector3(side * 1.32, 0.24, 0), _make_mat(Finish.valid))

	# Dynamic landing anticipation ring (shown only while rider descends toward the mattress).
	_anticipation_ring = _add_torus(_pad, "AnticipationRing", 0.50, 0.56, Vector3(0, 0.316, 0), _make_mat(Finish.focus, 0.35))
	_anticipation_ring.visible = false

	sense(Vector3(2.62, 1.0, 3.03))


func on_launch_anticipation(body: PhysicsBody3D, speed: float) -> void:
	var norm := clampf((speed - 4.0) / 8.0, 0.2, 1.0)
	_target_dip = -lerpf(0.055, 0.095, norm)
	_dip_hold_timer = maxf(anticipation_time, 0.033)
	_pad_spring.impulse(-lerpf(1.8, 3.2, norm))
	_squash.impulse(-lerpf(0.14, 0.26, norm), -lerpf(0.8, 1.6, norm))
	if body is ShoulderPlayer3D:
		FeelFeedback.emit_camera_feedback(body, 0.03 * norm, -0.8 * norm, Vector3.DOWN * (0.015 * norm), 0.0)


func impact(body: PhysicsBody3D, _at: Vector3, speed: float) -> bool:
	if body is ShoulderPlayer3D and body.crouching:
		chain = 0
		_window = 0.0
		# Soft crouched absorption: cushion dips and emits a muted fabric thud without bouncing.
		var absorb := clampf(speed / 6.0, 0.25, 1.0)
		_pad_spring.impulse(-lerpf(0.8, 1.9, absorb))
		_squash.impulse(-lerpf(0.08, 0.18, absorb), -0.5)
		FeelFeedback.impact(self, global_position + Vector3.UP * TOP, maxf(speed, 2.2), null, {
			"material_id": &"fabric",
			"cue": &"impact_fabric",
			"mass_kg": 65.0,
			"trauma_mult": 0.35,
		})
		return false

	if body is RigidBody3D:
		if speed < 1.8:
			return false
		var rb_speed := minf(speed * 0.79, 9.4)
		launch(body, rb_speed)
		if anticipation_time <= 0.001:
			_trigger_compression_bounce(rb_speed, false)
		return true

	chain = mini(3, chain + 1) if _window > 0.0 and _rider == body else 1
	_rider = body as ShoulderPlayer3D
	_window = 1.9
	var out_speed := lerpf(first_bounce, peak_bounce, (chain - 1) * 0.5)
	launch(body, out_speed)
	if anticipation_time <= 0.001:
		_trigger_compression_bounce(out_speed, last_launch_was_boosted)
	return true


func _trigger_compression_bounce(speed: float, boosted: bool) -> void:
	# Instant visual compression-to-rebound punch: cushion squashes down then snaps up with oscillation.
	var norm := clampf((speed - 5.0) / 7.0, 0.15, 1.0)
	_target_dip = -lerpf(0.055, 0.095, norm)
	_dip_hold_timer = 0.038
	_pad_spring.impulse(-lerpf(1.6, 2.6, norm))
	_squash.impulse(-lerpf(0.14, 0.24, norm) - (0.05 if boosted else 0.0), lerpf(1.8, 3.0, norm))


func _trigger_rebound_visuals(speed: float, boosted: bool) -> void:
	var norm := clampf((speed - 5.0) / 7.0, 0.15, 1.0)
	_target_dip = 0.0
	_pad_spring.impulse(lerpf(3.0, 4.8, norm) + (1.2 if boosted else 0.0))
	_squash.impulse(lerpf(0.08, 0.16, norm) + (0.06 if boosted else 0.0), lerpf(1.4, 2.4, norm))


func animate(dt: float) -> void:
	_window = maxf(0.0, _window - dt)
	if _dip_hold_timer > 0.0:
		_dip_hold_timer = maxf(0.0, _dip_hold_timer - dt)
		if _dip_hold_timer <= 0.0:
			var release_speed := lerpf(first_bounce, peak_bounce, maxf(0, chain - 1) * 0.5)
			_trigger_rebound_visuals(release_speed, last_launch_was_boosted)

	if is_instance_valid(_rider):
		var at := to_local(_rider.global_position)
		if absf(at.x) > 1.85 or absf(at.z) > 2.05 or (_rider.is_on_floor() and not contacts.has(_rider)):
			_window = 0.0
		_update_anticipation_ring(at)
	elif is_instance_valid(_anticipation_ring):
		_anticipation_ring.visible = false
	if _window <= 0.0:
		chain = 0

	# Second-order pad oscillation + volume-conserving SquashSpring3D + synchronized 48 coils.
	_pad_spring.configure(bounce_freq_hz, bounce_damping, 1.5)
	var disp := clampf(_pad_spring.step(dt, _target_dip), -0.115, 0.11)
	if _pad_spring.is_settled(_target_dip, 0.0004, 0.002):
		_pad_spring.reset(_target_dip, 0.0)
		disp = _target_dip
	_pad.position.y = disp
	_squash.step(_pad, dt)
	_coils_root.scale.y = clampf((0.17 + disp) / 0.17, 0.38, 1.58)

	# Charge lights with decay warning blink when chain window < 0.55s.
	var blink := 1.0
	if _window > 0.0 and _window < 0.55:
		blink = 0.45 + 0.55 * sin(Time.get_ticks_msec() * 0.05)
	for i in _lights.size():
		var lit := i < chain
		var energy := (0.65 if last_launch_was_boosted else 0.45) * blink if lit else 0.0
		_set_mat_color(_lights[i].material_override, Finish.focus if lit else Finish.valid, energy)


func _update_anticipation_ring(local_pos: Vector3) -> void:
	if not is_instance_valid(_anticipation_ring):
		return
	var h := local_pos.y - TOP
	var falling := _rider.velocity.y < -0.5
	var in_bounds := absf(local_pos.x) < 1.35 and absf(local_pos.z) < 1.55
	if falling and in_bounds and h > 0.25 and h < 4.5:
		_anticipation_ring.visible = true
		var t := clampf(h / 4.2, 0.0, 1.0)
		var ring_scale := lerpf(0.62, 1.38, t)
		_anticipation_ring.position.x = clampf(local_pos.x, -0.95, 0.95)
		_anticipation_ring.position.z = clampf(local_pos.z, -1.15, 1.15)
		_anticipation_ring.scale = Vector3(ring_scale, 1.0, ring_scale)
		_set_mat_color(_anticipation_ring.material_override, Finish.focus, lerpf(0.85, 0.18, t))
	else:
		_anticipation_ring.visible = false
