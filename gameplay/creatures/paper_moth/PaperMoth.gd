@tool
class_name PaperMoth
extends "res://gameplay/creatures/EcologyCreatureBase.gd"
## Phototactic flying scavenger drawn to active light sources and paper bundles;
## scatters away rapidly when a loud impact sound (intensity > 0.6) occurs nearby.

@export_group("PaperMoth Behavior")
@export_range(0.2, 1.5, 0.05) var scatter_sound_threshold: float = 0.6
@export_range(0.5, 10.0, 0.1, "suffix:s") var scatter_duration: float = 3.0
@export_range(2.0, 14.0, 0.2, "suffix:m/s") var scatter_speed: float = 7.2
@export_range(0.4, 5.0, 0.1, "suffix:m") var hover_height: float = 1.6
@export_range(0.2, 3.0, 0.05, "suffix:m") var orbit_radius: float = 0.85

var _scatter_timer: float = 0.0
var _scatter_dir: Vector3 = Vector3.ZERO
var _left_wing: MeshInstance3D = null
var _right_wing: MeshInstance3D = null


func _init() -> void:
	species_id = &"paper_moth"
	mass_kg = 0.35
	buoyancy_factor = 0.2
	sense_radius = 16.0
	move_speed = 3.8
	gravity_scale = 0.0


func _on_creature_ready() -> void:
	add_to_group(&"ecology_prey")
	set_creature_state(&"idle_flutter")


func _build_visuals(root: Node3D) -> void:
	var body_mat := _make_matte_material(Color(0.30, 0.28, 0.25), 0.9)
	var wing_mat := _make_matte_material(Color(0.84, 0.80, 0.72), 0.88)

	var thorax := MeshInstance3D.new()
	thorax.name = "Thorax"
	var cap := CapsuleMesh.new()
	cap.radius = 0.06
	cap.height = 0.24
	thorax.mesh = cap
	thorax.rotation_degrees.x = 90.0
	thorax.material_override = body_mat
	root.add_child(thorax)

	var wing_box := BoxMesh.new()
	wing_box.size = Vector3(0.32, 0.014, 0.22)

	_left_wing = MeshInstance3D.new()
	_left_wing.name = "LeftWing"
	_left_wing.mesh = wing_box
	_left_wing.position = Vector3(-0.17, 0.01, 0.0)
	_left_wing.material_override = wing_mat
	root.add_child(_left_wing)

	_right_wing = MeshInstance3D.new()
	_right_wing.name = "RightWing"
	_right_wing.mesh = wing_box
	_right_wing.position = Vector3(0.17, 0.01, 0.0)
	_right_wing.material_override = wing_mat
	root.add_child(_right_wing)


func _on_physical_impact(impulse_ns: float, contact_point: Vector3, _source: Node) -> void:
	if impulse_ns > 0.5:
		_trigger_scatter(contact_point)


func _trigger_scatter(danger_pos: Vector3) -> void:
	var away := global_position - danger_pos
	away.y = 0.35
	if away.length_squared() < 0.001:
		away = Vector3(1.0, 0.35, 0.4)
	_scatter_dir = away.normalized()
	_scatter_timer = scatter_duration
	target_position = global_position + _scatter_dir * 8.0
	has_target = true
	set_creature_state(&"scatter")


func _evaluate_behavior(delta: float, stimuli: Dictionary) -> void:
	# 1. Loud impact sound (intensity > 0.6) immediately scatters the moth.
	var loudest_sound: Dictionary = {}
	var loudest_intensity: float = scatter_sound_threshold
	for s in stimuli.get("sounds", []):
		var intensity := float(s.get("intensity", 0.0))
		if intensity > loudest_intensity:
			loudest_intensity = intensity
			loudest_sound = s
	if not loudest_sound.is_empty():
		_trigger_scatter(_stimulus_pos(loudest_sound))

	# 2. Active scatter state takes priority until timer expires.
	if _scatter_timer > 0.0:
		_scatter_timer = maxf(0.0, _scatter_timer - delta)
		var desired_vel := _scatter_dir * scatter_speed
		desired_vel.y = clampf((hover_height + 1.2) - global_position.y, -2.0, 2.5)
		velocity = velocity.move_toward(desired_vel, 22.0 * delta)
		_face_direction_xz(_scatter_dir, delta * 12.0)
		return

	# 3. Phototaxis: drawn to strongest active light in range.
	var best_light_pos := Vector3.ZERO
	var best_light_score := 0.0
	for l in stimuli.get("lights", []):
		var energy := float(l.get("energy", 0.0))
		if energy <= 0.05:
			continue
		var lpos := _stimulus_pos(l)
		var dist := maxf(0.5, global_position.distance_to(lpos))
		var score := energy / (1.0 + dist * 0.25)
		if score > best_light_score:
			best_light_score = score
			best_light_pos = lpos

	if best_light_score > 0.0:
		set_creature_state(&"seek_light")
		var orbit_angle := _sim_time * 2.2
		var goal := best_light_pos + Vector3(cos(orbit_angle) * orbit_radius, 0.35, sin(orbit_angle) * orbit_radius)
		target_position = goal
		has_target = true
		_fly_toward(goal, move_speed, 12.0, delta)
		return

	# 4. Paper bundle / food foraging.
	var best_food_pos := Vector3.ZERO
	var best_food_score := 0.0
	for f in stimuli.get("foods", []):
		var nutrition := float(f.get("nutrition", 1.0))
		var fpos := _stimulus_pos(f)
		var dist := maxf(0.5, global_position.distance_to(fpos))
		var score := nutrition / (1.0 + dist * 0.3)
		if score > best_food_score:
			best_food_score = score
			best_food_pos = fpos

	if best_food_score > 0.0:
		set_creature_state(&"forage_paper")
		var goal := best_food_pos + Vector3(0.0, 0.55, 0.0)
		target_position = goal
		has_target = true
		_fly_toward(goal, move_speed * 0.85, 10.0, delta)
		return

	# 5. Gentle idle flutter.
	set_creature_state(&"idle_flutter")
	has_target = false
	var drift := Vector3(cos(_sim_time * 1.1) * 0.9, (hover_height - global_position.y) * 1.5 + sin(_sim_time * 3.0) * 0.25, sin(_sim_time * 0.8) * 0.9)
	velocity = velocity.move_toward(drift, 6.0 * delta)
	_face_direction_xz(drift, delta * 5.0)


func _fly_toward(goal: Vector3, speed: float, accel: float, delta: float) -> void:
	var to_goal := goal - global_position
	var dist := to_goal.length()
	var desired := (to_goal / dist) * minf(speed, dist * 3.0) if dist > 0.05 else Vector3.ZERO
	velocity = velocity.move_toward(desired, accel * delta)
	_face_direction_xz(desired, delta * 9.0)


func _update_visuals(_delta: float) -> void:
	if _left_wing == null or _right_wing == null:
		return
	var flap_hz := 22.0 if current_state == &"scatter" else 13.0
	var angle := sin(_sim_time * flap_hz) * 0.65
	_left_wing.rotation.z = angle
	_right_wing.rotation.z = -angle
