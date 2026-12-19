@tool
class_name EcologyCreatureBase
extends CharacterBody3D
## Base class for East of Babel whitebox ecological creature prototypes.
## Integrates cleanly with an injected duck-typed `ecology_world` (EcologyWorldState)
## or falls back to a lightweight local TTL stimulus queue when running standalone.

signal state_changed(old_state: StringName, new_state: StringName)
signal impact_received(impulse_ns: float, source: Node)

@export_group("Identity & Physical Properties")
@export var species_id: StringName = &"creature"
@export_range(0.05, 300.0, 0.05, "suffix:kg") var mass_kg: float = 8.0
@export_range(0.0, 2.5, 0.05) var buoyancy_factor: float = 0.85
@export var ecology_world_path: NodePath = NodePath("")

@export_group("Sensing & Movement")
@export_range(1.0, 40.0, 0.5, "suffix:m") var sense_radius: float = 14.0
@export_range(0.2, 16.0, 0.1, "suffix:m/s") var move_speed: float = 3.0
@export_range(0.0, 3.0, 0.05) var gravity_scale: float = 1.0
@export var auto_discover_scene_nodes: bool = true

var ecology_world: Node = null
var current_state: StringName = &"idle"
var state_time: float = 0.0
var target_position: Vector3 = Vector3.ZERO
var has_target: bool = false
var _sim_time: float = 0.0
var _visual_root: Node3D = null
var _visuals_built: bool = false
var _discover_cooldown: float = -1.0
var _cached_scene_lights: Array[Dictionary] = []
var _cached_scene_foods: Array[Dictionary] = []

# Lightweight local fallback stimulus queues (used when ecology_world is null or supplemented directly)
var _local_sounds: Array[Dictionary] = []
var _local_lights: Array[Dictionary] = []
var _local_foods: Array[Dictionary] = []
var _local_shelters: Array[Dictionary] = []
var _local_threats: Array[Dictionary] = []


func _ready() -> void:
	collision_layer = 4 # Layer 3 (Props) compatible with existing PulleyBasket / World masks
	collision_mask = 5  # Layer 1 (World) | Layer 3 (Props)
	add_to_group(&"ecology_creature")
	if not species_id.is_empty():
		add_to_group(species_id)
	if ecology_world == null and not ecology_world_path.is_empty():
		ecology_world = get_node_or_null(ecology_world_path)
	_ensure_visuals()
	_on_creature_ready()


func _on_creature_ready() -> void:
	pass


func _ensure_visuals() -> void:
	if _visuals_built:
		return
	_visuals_built = true
	_visual_root = get_node_or_null("VisualRoot") as Node3D
	if _visual_root == null:
		_visual_root = Node3D.new()
		_visual_root.name = "VisualRoot"
		add_child(_visual_root)
	_build_visuals(_visual_root)


func _build_visuals(_root: Node3D) -> void:
	pass


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	step_ecology(delta)


## Deterministic single-step update callable directly by tests or _physics_process.
func step_ecology(delta: float) -> void:
	if delta <= 0.0 or not is_finite(delta):
		return
	_sim_time += delta
	state_time += delta
	_decay_local_stimuli(delta)
	var stimuli := gather_stimuli()
	_evaluate_behavior(delta, stimuli)
	_apply_locomotion(delta)
	_update_visuals(delta)


func _evaluate_behavior(_delta: float, _stimuli: Dictionary) -> void:
	pass


func _apply_locomotion(delta: float) -> void:
	if gravity_scale > 0.0 and not is_on_floor():
		velocity.y -= 9.8 * gravity_scale * delta
	if is_inside_tree():
		move_and_slide()
	else:
		global_position += velocity * delta
	_sanitize_kinematics()


func _update_visuals(_delta: float) -> void:
	pass


func set_ecology_world(world_node: Node) -> void:
	ecology_world = world_node


func get_mass_kg() -> float:
	return mass_kg


func set_creature_state(new_state: StringName) -> void:
	if new_state == current_state:
		return
	var old_state := current_state
	current_state = new_state
	state_time = 0.0
	_on_state_entered(new_state, old_state)
	state_changed.emit(old_state, new_state)


func _on_state_entered(_new_state: StringName, _old_state: StringName) -> void:
	pass


## Unified physical impact entrypoint (N·s = kg·m/s).
func apply_physical_impact(impulse_ns: float, contact_point: Vector3 = Vector3.ZERO, source: Node = null) -> void:
	var safe_impulse := maxf(0.0, impulse_ns) if is_finite(impulse_ns) else 0.0
	impact_received.emit(safe_impulse, source)
	_on_physical_impact(safe_impulse, contact_point, source)


func apply_impact(impulse_ns: float, contact_point: Vector3 = Vector3.ZERO, source: Node = null) -> void:
	apply_physical_impact(impulse_ns, contact_point, source)


func _on_physical_impact(_impulse_ns: float, _contact_point: Vector3, _source: Node) -> void:
	pass


# ── Local Fallback Stimulus API (mirrors EcologyWorldState contract) ─────────

func notify_sound(pos: Vector3, radius: float, intensity: float, source: Node = null, ttl: float = 2.5) -> void:
	_local_sounds.append({
		"pos": pos,
		"position": pos,
		"radius": maxf(0.5, radius),
		"intensity": clampf(intensity, 0.0, 2.0),
		"source": source,
		"ttl": maxf(0.1, ttl),
	})


func notify_light(pos: Vector3, radius: float, energy: float, source: Node = null, ttl: float = 5.0) -> void:
	_local_lights.append({
		"pos": pos,
		"position": pos,
		"radius": maxf(0.5, radius),
		"energy": maxf(0.0, energy),
		"source": source,
		"ttl": maxf(0.1, ttl),
	})


func notify_food(node: Node, nutrition: float, pos: Vector3, ttl: float = 10.0) -> void:
	_local_foods.append({
		"node": node,
		"nutrition": maxf(0.0, nutrition),
		"pos": pos,
		"position": pos,
		"ttl": maxf(0.1, ttl),
	})


func notify_shelter(pos: Vector3, radius: float, id: String = "", ttl: float = 60.0) -> void:
	_local_shelters.append({
		"pos": pos,
		"position": pos,
		"radius": maxf(0.5, radius),
		"id": id,
		"ttl": maxf(0.1, ttl),
	})


func notify_threat(pos: Vector3, radius: float, severity: float, source: Node = null, ttl: float = 3.0) -> void:
	_local_threats.append({
		"pos": pos,
		"position": pos,
		"radius": maxf(0.5, radius),
		"severity": clampf(severity, 0.0, 2.0),
		"source": source,
		"ttl": maxf(0.1, ttl),
	})


func clear_local_stimuli() -> void:
	_local_sounds.clear()
	_local_lights.clear()
	_local_foods.clear()
	_local_shelters.clear()
	_local_threats.clear()


func _decay_local_stimuli(delta: float) -> void:
	_decay_list(_local_sounds, delta)
	_decay_list(_local_lights, delta)
	_decay_list(_local_foods, delta)
	_decay_list(_local_shelters, delta)
	_decay_list(_local_threats, delta)


func _decay_list(items: Array[Dictionary], delta: float) -> void:
	for i in range(items.size() - 1, -1, -1):
		var ttl: float = float(items[i].get("ttl", 0.0)) - delta
		if ttl <= 0.0:
			items.remove_at(i)
		else:
			items[i]["ttl"] = ttl


## Merges duck-typed EcologyWorldState.query_stimuli() with local fallback entries & optional scene nodes.
func gather_stimuli() -> Dictionary:
	var result := {
		"sounds": [],
		"lights": [],
		"foods": [],
		"shelters": [],
		"threats": [],
	}
	if is_instance_valid(ecology_world) and ecology_world.has_method("query_stimuli"):
		var world_data: Variant = ecology_world.call("query_stimuli", global_position, sense_radius)
		if world_data is Dictionary:
			for key in ["sounds", "lights", "foods", "shelters", "threats"]:
				var arr: Variant = world_data.get(key, [])
				if arr is Array:
					result[key].append_array(arr)

	_append_in_range(_local_sounds, result["sounds"], true)
	_append_in_range(_local_lights, result["lights"], true)
	_append_in_range(_local_foods, result["foods"], false)
	_append_in_range(_local_shelters, result["shelters"], false)
	_append_in_range(_local_threats, result["threats"], true)

	if auto_discover_scene_nodes and is_inside_tree():
		if _discover_cooldown < 0.0 or _sim_time >= _discover_cooldown:
			_discover_cooldown = _sim_time + 0.25
			_cached_scene_lights.clear()
			for light_node in get_tree().get_nodes_in_group(&"room_light"):
				if is_instance_valid(light_node) and light_node is Light3D and light_node.visible and light_node.light_energy > 0.05:
					var lpos: Vector3 = light_node.global_position
					var lrad: float = light_node.omni_range if light_node is OmniLight3D else 8.0
					if global_position.distance_to(lpos) <= sense_radius + lrad:
						_cached_scene_lights.append({
							"pos": lpos,
							"position": lpos,
							"radius": lrad,
							"energy": light_node.light_energy,
							"source": light_node,
						})
			_cached_scene_foods.clear()
			for bundle in get_tree().get_nodes_in_group(&"paper_bundle"):
				if is_instance_valid(bundle) and bundle is Node3D and bundle.is_visible_in_tree():
					var bpos: Vector3 = bundle.global_position
					if global_position.distance_to(bpos) <= sense_radius:
						_cached_scene_foods.append({
							"node": bundle,
							"nutrition": 1.0,
							"pos": bpos,
							"position": bpos,
						})
		result["lights"].append_array(_cached_scene_lights)
		result["foods"].append_array(_cached_scene_foods)
	return result


func _append_in_range(src: Array[Dictionary], dst: Array, use_item_radius: bool) -> void:
	for item in src:
		var pos := _stimulus_pos(item)
		var extra_r := float(item.get("radius", 0.0)) if use_item_radius else 0.0
		if global_position.distance_to(pos) <= sense_radius + extra_r:
			dst.append(item)


static func _stimulus_pos(item: Dictionary) -> Vector3:
	if item.has("pos") and item["pos"] is Vector3:
		return item["pos"]
	if item.has("position") and item["position"] is Vector3:
		return item["position"]
	var node: Variant = item.get("node", item.get("source", null))
	if node is Node3D and is_instance_valid(node):
		return node.global_position
	return Vector3.ZERO


func _steer_toward_xz(goal: Vector3, speed: float, accel: float, delta: float) -> void:
	var to_goal := goal - global_position
	to_goal.y = 0.0
	var dist := to_goal.length()
	if dist <= 0.05:
		velocity.x = move_toward(velocity.x, 0.0, accel * delta)
		velocity.z = move_toward(velocity.z, 0.0, accel * delta)
		return
	var dir := to_goal / dist
	velocity.x = move_toward(velocity.x, dir.x * speed, accel * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, accel * delta)
	_face_direction_xz(dir, delta * 8.0)


func _face_direction_xz(dir: Vector3, weight: float) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0001:
		return
	var desired_yaw := atan2(-flat.x, -flat.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(weight, 0.0, 1.0))


func _make_matte_material(albedo: Color, roughness := 0.85, emission := Color.BLACK, emission_energy := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = roughness
	mat.metallic = 0.05
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat


func _sanitize_kinematics() -> void:
	if not velocity.is_finite():
		velocity = Vector3.ZERO
	if not global_position.is_finite():
		global_position = Vector3.ZERO
