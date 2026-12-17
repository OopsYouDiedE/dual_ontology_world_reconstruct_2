@tool
class_name PipeCrawler
extends "res://gameplay/creatures/EcologyCreatureBase.gd"
## Multi-segment procedural quadruped predator.
## Hunts PaperMoth prey, investigates thrown-object sound impulses,
## and retreats to shelter when exposed to strong direct light or large threats.

@export_group("PipeCrawler Behavior")
@export_range(1.0, 12.0, 0.1, "suffix:m/s") var hunt_speed: float = 5.4
@export_range(1.0, 12.0, 0.1, "suffix:m/s") var retreat_speed: float = 6.2
@export_range(0.1, 1.0, 0.05) var sound_investigate_threshold: float = 0.25
@export_range(0.5, 5.0, 0.1) var light_flee_threshold: float = 1.5
@export_range(0.2, 2.0, 0.05) var threat_flee_threshold: float = 0.7
@export_range(1.0, 8.0, 0.1, "suffix:s") var retreat_duration: float = 3.5

const SEGMENT_COUNT: int = 4
const SEGMENT_SPACING: float = 0.34

var _segments: Array[Node3D] = []
var _segment_world_positions: Array[Vector3] = []
var _legs: Array[Node3D] = []
var _investigate_pos: Vector3 = Vector3.ZERO
var _investigate_timer: float = 0.0
var _retreat_timer: float = 0.0
var _retreat_target: Vector3 = Vector3.ZERO
var _gait_phase: float = 0.0


func _init() -> void:
	species_id = &"pipe_crawler"
	mass_kg = 22.0
	buoyancy_factor = 0.65
	sense_radius = 18.0
	move_speed = 3.6
	gravity_scale = 1.0


func _on_creature_ready() -> void:
	add_to_group(&"ecology_predator")
	_init_spine_positions()
	set_creature_state(&"prowl")


func _init_spine_positions() -> void:
	_segment_world_positions.clear()
	for i in SEGMENT_COUNT:
		_segment_world_positions.append(global_position + Vector3(0.0, 0.28, (i + 1) * SEGMENT_SPACING))


func _build_visuals(root: Node3D) -> void:
	var carapace_mat := _make_matte_material(Color(0.24, 0.20, 0.18), 0.78)
	var brass_mat := _make_matte_material(Color(0.58, 0.45, 0.24), 0.55)

	var head := MeshInstance3D.new()
	head.name = "Head"
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.36, 0.24, 0.42)
	head.mesh = head_mesh
	head.position = Vector3(0.0, 0.30, 0.0)
	head.material_override = carapace_mat
	root.add_child(head)

	_segments.clear()
	for i in SEGMENT_COUNT:
		var seg := MeshInstance3D.new()
		seg.name = "SpineSeg%d" % i
		var seg_mesh := BoxMesh.new()
		var taper := 1.0 - float(i) * 0.14
		seg_mesh.size = Vector3(0.32 * taper, 0.22 * taper, 0.30)
		seg.mesh = seg_mesh
		seg.position = Vector3(0.0, 0.28, (i + 1) * SEGMENT_SPACING)
		seg.material_override = brass_mat if i % 2 == 1 else carapace_mat
		root.add_child(seg)
		_segments.append(seg)

	_legs.clear()
	var leg_offsets: Array[Vector3] = [
		Vector3(-0.24, 0.16, -0.05),
		Vector3(0.24, 0.16, -0.05),
		Vector3(-0.24, 0.16, 0.42),
		Vector3(0.24, 0.16, 0.42),
	]
	var leg_mesh := BoxMesh.new()
	leg_mesh.size = Vector3(0.07, 0.32, 0.07)
	for idx in leg_offsets.size():
		var leg := MeshInstance3D.new()
		leg.name = "Leg%d" % idx
		leg.mesh = leg_mesh
		leg.position = leg_offsets[idx]
		leg.material_override = carapace_mat
		root.add_child(leg)
		_legs.append(leg)


func get_segment_world_positions() -> Array[Vector3]:
	return _segment_world_positions.duplicate()


func _on_physical_impact(impulse_ns: float, contact_point: Vector3, _source: Node) -> void:
	if impulse_ns >= 12.0:
		_trigger_retreat(contact_point, [])


func _trigger_retreat(danger_pos: Vector3, shelters: Array) -> void:
	_retreat_timer = retreat_duration
	var best_shelter := _find_nearest_shelter(shelters)
	if best_shelter.has("pos"):
		_retreat_target = best_shelter["pos"]
	else:
		var away := global_position - danger_pos
		away.y = 0.0
		if away.length_squared() < 0.001:
			away = Vector3(0.0, 0.0, 1.0)
		_retreat_target = global_position + away.normalized() * 10.0
	target_position = _retreat_target
	has_target = true
	set_creature_state(&"retreat_shelter")


func _find_nearest_shelter(shelters: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_dist := INF
	for s in shelters:
		var spos := _stimulus_pos(s)
		var d := global_position.distance_to(spos)
		if d < best_dist:
			best_dist = d
			best = {"pos": spos, "data": s}
	return best


func _find_nearest_prey() -> Node3D:
	if not is_inside_tree():
		return null
	var best: Node3D = null
	var best_dist := sense_radius
	for node in get_tree().get_nodes_in_group(&"ecology_prey"):
		if node is Node3D and node != self and is_instance_valid(node):
			var d := global_position.distance_to(node.global_position)
			if d <= best_dist:
				best_dist = d
				best = node
	return best


func _evaluate_behavior(delta: float, stimuli: Dictionary) -> void:
	var shelters: Array = stimuli.get("shelters", [])

	# 1. Weak-protagonist counterplay: strong direct light or large threat forces retreat to shelter.
	for l in stimuli.get("lights", []):
		var energy := float(l.get("energy", 0.0))
		var radius := float(l.get("radius", 6.0))
		var lpos := _stimulus_pos(l)
		if energy >= light_flee_threshold and global_position.distance_to(lpos) <= radius:
			_trigger_retreat(lpos, shelters)
			break

	if _retreat_timer <= 0.0:
		for t in stimuli.get("threats", []):
			var severity := float(t.get("severity", 0.0))
			var radius := float(t.get("radius", 6.0))
			var tpos := _stimulus_pos(t)
			if severity >= threat_flee_threshold and global_position.distance_to(tpos) <= radius + 2.0:
				_trigger_retreat(tpos, shelters)
				break

	if _retreat_timer > 0.0:
		_retreat_timer = maxf(0.0, _retreat_timer - delta)
		if not shelters.is_empty():
			var nearest := _find_nearest_shelter(shelters)
			if nearest.has("pos"):
				_retreat_target = nearest["pos"]
		target_position = _retreat_target
		has_target = true
		set_creature_state(&"retreat_shelter")
		_steer_toward_xz(_retreat_target, retreat_speed, 16.0, delta)
		return

	# 2. Hunt PaperMoth prey if visible within sense_radius.
	var prey := _find_nearest_prey()
	if prey != null:
		target_position = prey.global_position
		has_target = true
		set_creature_state(&"hunt_prey")
		_steer_toward_xz(prey.global_position, hunt_speed, 14.0, delta)
		return

	# 3. Investigate thrown-object sound impulses.
	var best_sound_pos := Vector3.ZERO
	var best_sound_intensity := sound_investigate_threshold
	var found_sound := false
	for s in stimuli.get("sounds", []):
		var intensity := float(s.get("intensity", 0.0))
		if intensity >= best_sound_intensity:
			best_sound_intensity = intensity
			best_sound_pos = _stimulus_pos(s)
			found_sound = true

	if found_sound:
		_investigate_pos = best_sound_pos
		_investigate_timer = 4.0

	if _investigate_timer > 0.0:
		_investigate_timer = maxf(0.0, _investigate_timer - delta)
		target_position = _investigate_pos
		has_target = true
		set_creature_state(&"investigate_sound")
		_steer_toward_xz(_investigate_pos, move_speed, 12.0, delta)
		if global_position.distance_to(_investigate_pos) < 0.75:
			_investigate_timer = minf(_investigate_timer, 0.5)
		return

	# 4. Prowl gently when no active stimuli.
	set_creature_state(&"prowl")
	has_target = false
	var patrol_goal := global_position + Vector3(cos(_sim_time * 0.6), 0.0, sin(_sim_time * 0.6)) * 2.0
	_steer_toward_xz(patrol_goal, move_speed * 0.45, 6.0, delta)


func _update_visuals(delta: float) -> void:
	if _segment_world_positions.size() != SEGMENT_COUNT:
		_init_spine_positions()

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	_gait_phase += delta * (3.0 + horiz_speed * 2.8)

	# Verlet-like follow chain for multi-segment spine.
	var anchor := global_position + Vector3(0.0, 0.28, 0.0)
	for i in SEGMENT_COUNT:
		var prev := anchor if i == 0 else _segment_world_positions[i - 1]
		var cur := _segment_world_positions[i]
		var diff := cur - prev
		if diff.length_squared() < 0.0001:
			diff = Vector3(0.0, 0.0, SEGMENT_SPACING)
		var constrained := prev + diff.normalized() * SEGMENT_SPACING
		constrained.y = lerpf(constrained.y, anchor.y, clampf(delta * 10.0, 0.0, 1.0))
		if constrained.is_finite():
			_segment_world_positions[i] = constrained
		if i < _segments.size() and is_instance_valid(_segments[i]):
			_segments[i].position = to_local(_segment_world_positions[i])

	# Procedural quadruped diagonal trot leg swing.
	var swing_amp := clampf(horiz_speed * 0.14, 0.0, 0.55)
	for idx in _legs.size():
		if is_instance_valid(_legs[idx]):
			var phase_offset := 0.0 if (idx == 0 or idx == 3) else PI
			_legs[idx].rotation.x = sin(_gait_phase + phase_offset) * swing_amp
