@tool
class_name LanternSlug
extends "res://gameplay/creatures/EcologyCreatureBase.gd"
## Heavy amphibious grazer (mass_kg = 14.0, buoyancy_factor = 1.05).
## Floats/swims in water, approaches calm players out of curiosity,
## and curls into an armored shell on impact so the player can use it as a living counterweight.

signal shell_curled_changed(curled: bool)

@export_group("LanternSlug Behavior")
@export_range(0.5, 6.0, 0.1, "suffix:m/s") var swim_speed: float = 2.2
@export_range(0.5, 5.0, 0.1, "suffix:m/s") var calm_player_max_speed: float = 2.4
@export_range(1.0, 40.0, 0.5, "suffix:N·s") var curl_impact_threshold: float = 10.0
@export_range(1.0, 20.0, 0.5, "suffix:s") var curl_duration: float = 8.0
@export_range(0.3, 1.5, 0.05) var curl_sound_threshold: float = 0.75

var is_curled: bool = false
var in_water: bool = false
var water_surface_y: float = -INF
var _curl_timer: float = 0.0
var _mantle_mesh: MeshInstance3D = null
var _shell_mesh: MeshInstance3D = null
var _calm_player_node: Node3D = null
var _calm_player_speed: float = 0.0


func _init() -> void:
	species_id = &"lantern_slug"
	mass_kg = 14.0
	buoyancy_factor = 1.05
	sense_radius = 12.0
	move_speed = 1.4
	gravity_scale = 1.0


func _on_creature_ready() -> void:
	add_to_group(&"ecology_grazer")
	add_to_group(&"living_counterweight")
	set_creature_state(&"graze")


func _build_visuals(root: Node3D) -> void:
	var mantle_mat := _make_matte_material(Color(0.52, 0.62, 0.54), 0.72, Color(0.86, 0.68, 0.34), 0.35)
	var shell_mat := _make_matte_material(Color(0.36, 0.38, 0.35), 0.85)

	_mantle_mesh = MeshInstance3D.new()
	_mantle_mesh.name = "Mantle"
	var mantle_cap := CapsuleMesh.new()
	mantle_cap.radius = 0.24
	mantle_cap.height = 0.86
	_mantle_mesh.mesh = mantle_cap
	_mantle_mesh.rotation_degrees.x = 90.0
	_mantle_mesh.position = Vector3(0.0, 0.24, 0.0)
	_mantle_mesh.material_override = mantle_mat
	root.add_child(_mantle_mesh)

	_shell_mesh = MeshInstance3D.new()
	_shell_mesh.name = "ArmoredShell"
	var shell_sphere := SphereMesh.new()
	shell_sphere.radius = 0.34
	shell_sphere.height = 0.56
	_shell_mesh.mesh = shell_sphere
	_shell_mesh.position = Vector3(0.0, 0.30, 0.0)
	_shell_mesh.material_override = shell_mat
	root.add_child(_shell_mesh)


## Returns the active mass (14.0 kg) for counterweight / pressure-plate / PulleyBasket puzzles.
func get_effective_counterweight_mass_kg() -> float:
	return mass_kg


func set_water_context(submerged: bool, surface_y: float = 0.0) -> void:
	in_water = submerged
	water_surface_y = surface_y if submerged else -INF


func set_observed_player(player_node: Node3D, speed: float = 0.0) -> void:
	_calm_player_node = player_node
	_calm_player_speed = maxf(0.0, speed)


func compute_buoyant_acceleration() -> float:
	if not in_water:
		return 0.0
	var depth := clampf(water_surface_y - global_position.y, 0.0, 1.5)
	if depth <= 0.0:
		return 0.0
	# Net upward acceleration when buoyancy_factor > 1.0 (1.05 floats gently toward surface).
	return (buoyancy_factor * 9.8 * clampf(depth + 0.6, 0.0, 1.35))


func curl_into_shell(duration := -1.0) -> void:
	var was_curled := is_curled
	is_curled = true
	_curl_timer = curl_duration if duration <= 0.0 else duration
	velocity.x *= 0.25
	velocity.z *= 0.25
	set_creature_state(&"curled_shell")
	if not was_curled:
		shell_curled_changed.emit(true)


func _on_physical_impact(impulse_ns: float, _contact_point: Vector3, _source: Node) -> void:
	if impulse_ns >= curl_impact_threshold:
		curl_into_shell()


func _find_calm_player() -> Dictionary:
	if is_instance_valid(_calm_player_node):
		var d := global_position.distance_to(_calm_player_node.global_position)
		if d <= sense_radius and _calm_player_speed <= calm_player_max_speed:
			return {"pos": _calm_player_node.global_position, "dist": d}
	if auto_discover_scene_nodes and is_inside_tree():
		for p in get_tree().get_nodes_in_group(&"player"):
			if p is Node3D and is_instance_valid(p):
				var speed := 0.0
				if p is CharacterBody3D:
					speed = Vector2(p.velocity.x, p.velocity.z).length()
				var d := global_position.distance_to(p.global_position)
				if d <= sense_radius and speed <= calm_player_max_speed:
					return {"pos": p.global_position, "dist": d}
	return {}


func _evaluate_behavior(delta: float, stimuli: Dictionary) -> void:
	# 1. Very loud impact sound also triggers defensive armored shell curl.
	for s in stimuli.get("sounds", []):
		if float(s.get("intensity", 0.0)) >= curl_sound_threshold:
			curl_into_shell()
			break

	# 2. Curled armored shell state (acts as stable 14.0 kg living counterweight).
	if is_curled:
		_curl_timer = maxf(0.0, _curl_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		if _curl_timer <= 0.0:
			is_curled = false
			shell_curled_changed.emit(false)
			set_creature_state(&"graze")
		return

	# 3. Amphibious water buoyancy & swimming.
	if in_water and global_position.y <= water_surface_y + 0.15:
		set_creature_state(&"swim")
		var swim_goal := global_position + Vector3(cos(_sim_time * 0.5), 0.0, sin(_sim_time * 0.5)) * 2.5
		target_position = swim_goal
		has_target = true
		_steer_toward_xz(swim_goal, swim_speed, 6.0, delta)
		return

	# 4. Curious approach toward calm players.
	var calm_player := _find_calm_player()
	if not calm_player.is_empty():
		var ppos: Vector3 = calm_player["pos"]
		var dist: float = float(calm_player["dist"])
		target_position = ppos
		has_target = true
		set_creature_state(&"approach_calm_player")
		if dist > 1.35:
			_steer_toward_xz(ppos, move_speed, 5.0, delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
			_face_direction_xz(ppos - global_position, delta * 5.0)
		return

	# 5. Slow grazing wander.
	set_creature_state(&"graze")
	has_target = false
	var graze_goal := global_position + Vector3(sin(_sim_time * 0.35), 0.0, cos(_sim_time * 0.35)) * 1.5
	_steer_toward_xz(graze_goal, move_speed * 0.5, 4.0, delta)


func _apply_locomotion(delta: float) -> void:
	if in_water:
		var buoy_accel := compute_buoyant_acceleration()
		velocity.y += (buoy_accel - 9.8 * gravity_scale) * delta
		velocity.y *= maxf(0.0, 1.0 - 2.2 * delta)
	elif gravity_scale > 0.0 and not is_on_floor():
		velocity.y -= 9.8 * gravity_scale * delta

	if is_inside_tree():
		move_and_slide()
	else:
		global_position += velocity * delta
	_sanitize_kinematics()


func _update_visuals(delta: float) -> void:
	if _mantle_mesh == null or _shell_mesh == null:
		return
	var target_mantle_scale := Vector3(0.55, 0.55, 0.55) if is_curled else Vector3.ONE
	var target_shell_scale := Vector3(1.12, 1.05, 1.12) if is_curled else Vector3(0.95, 0.72, 1.05)
	_mantle_mesh.scale = _mantle_mesh.scale.lerp(target_mantle_scale, clampf(delta * 10.0, 0.0, 1.0))
	_shell_mesh.scale = _shell_mesh.scale.lerp(target_shell_scale, clampf(delta * 10.0, 0.0, 1.0))
