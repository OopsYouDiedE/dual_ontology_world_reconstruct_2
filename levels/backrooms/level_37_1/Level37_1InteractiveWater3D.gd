@tool
class_name Level37_1InteractiveWater3D
extends Node3D
## Real-time O(1) GPU ring-buffer wake tracker & floating debris controller
## for Backrooms Level 37.1 ("The Sanguine Reservoir" / 猩红蓄水池).
## Automatically binds all reservoir water MeshInstance3D surfaces in the level
## (including ProceduralSanguineWing rooms) to `sanguine_interactive_water.gdshader`,
## tracks Visitor/player and all nodes in group `"water_interactors"`, and pushes
## 32-slot directional Kelvin V-wake impulse points in < 50 microseconds per frame.

const WATER_SHADER_PATH := "res://levels/backrooms/level_37_1/parts/sanguine_interactive_water.gdshader"
const WATER_INTERACTORS_GROUP: StringName = &"water_interactors"
const MAX_WAKES := 32
const MIN_EMIT_DISTANCE := 0.20

@export var enabled := true
@export var min_emit_distance := MIN_EMIT_DISTANCE
@export var spawn_floating_interactors := true
@export var seed_editor_preview_wakes := true

var _shared_sanguine_mat: ShaderMaterial
var _transition_mat: ShaderMaterial
var _bound_meshes: Array[MeshInstance3D] = []

var _wake_points: Array[Vector4] = []
var _wake_dirs: Array[Vector4] = []
var _ring_head := 0
var _sim_time := 0.0

# Per-interactor tracking state: instance_id -> {last_pos: Vector3, last_emit_pos: Vector3, radius: float, strength: float}
var _tracker_state: Dictionary = {}
var _cached_visitor: Node3D
var _floaters: Array[Dictionary] = []

# Lightweight CPU performance telemetry (microseconds)
var _perf_sample_count := 0
var _perf_total_usec := 0
var _perf_max_usec := 0
var _total_emitted_wakes := 0


func _ready() -> void:
	_init_ring_buffers()
	_ensure_materials()
	if spawn_floating_interactors:
		_ensure_floating_interactors()
	# Bind immediately and once deferred so ProceduralSanguineWing rooms are also bound
	bind_all_water_surfaces()
	call_deferred(&"bind_all_water_surfaces")
	if seed_editor_preview_wakes:
		seed_preview_wakes()
	_push_uniforms_to_materials()


func _init_ring_buffers() -> void:
	_wake_points.resize(MAX_WAKES)
	_wake_dirs.resize(MAX_WAKES)
	for i in MAX_WAKES:
		_wake_points[i] = Vector4(0.0, 0.0, -100.0, 0.0)
		_wake_dirs[i] = Vector4(0.0, -1.0, 0.0, 0.35)
	_ring_head = 0


func _ensure_materials() -> void:
	var shader := load(WATER_SHADER_PATH) as Shader
	if shader == null:
		push_error("Level37_1InteractiveWater3D: failed to load shader %s" % WATER_SHADER_PATH)
		return
	if _shared_sanguine_mat == null:
		_shared_sanguine_mat = ShaderMaterial.new()
		_shared_sanguine_mat.resource_name = "L37_1_SanguineInteractiveWaterMat"
		_shared_sanguine_mat.shader = shader
		_shared_sanguine_mat.set_shader_parameter(&"transition_mode", 0.0)
		_shared_sanguine_mat.set_shader_parameter(&"deep_color", Color(0.0627, 0.0078, 0.0157, 1.0))
		_shared_sanguine_mat.set_shader_parameter(&"shallow_vein_color", Color(0.30, 0.022, 0.030, 1.0))
		_shared_sanguine_mat.set_shader_parameter(&"fresnel_crimson", Color(0.46, 0.048, 0.060, 1.0))
		_shared_sanguine_mat.set_shader_parameter(&"water_alpha", 0.94)
		_shared_sanguine_mat.set_shader_parameter(&"ambient_wave_amp", 0.010)
		_shared_sanguine_mat.set_shader_parameter(&"wake_wave_amp", 0.058)
		_shared_sanguine_mat.set_shader_parameter(&"vertex_disp_scale", 0.036)
		_shared_sanguine_mat.set_shader_parameter(&"normal_strength", 2.95)
		_shared_sanguine_mat.set_shader_parameter(&"roughness_base", 0.048)
		_shared_sanguine_mat.set_shader_parameter(&"specular_base", 0.98)

	if _transition_mat == null:
		_transition_mat = _shared_sanguine_mat.duplicate() as ShaderMaterial
		_transition_mat.resource_name = "L37_1_TransitionInteractiveWaterMat"
		_transition_mat.set_shader_parameter(&"transition_mode", 1.0)
		_transition_mat.set_shader_parameter(&"transition_z_south", 6.85)
		_transition_mat.set_shader_parameter(&"transition_z_north", -6.85)
		_transition_mat.set_shader_parameter(&"water_alpha", 0.90)


func bind_all_water_surfaces() -> int:
	_ensure_materials()
	if _shared_sanguine_mat == null:
		return 0
	var search_root: Node = get_parent() if get_parent() != null else self
	_bound_meshes.clear()
	_collect_and_bind_water_meshes(search_root)
	_push_uniforms_to_materials()
	return _bound_meshes.size()


func _collect_and_bind_water_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var low := mi.name.to_lower()
		var is_water_plane := (
			low.contains("shallowwatertransition")
			or low.contains("sanguinewaterplane")
			or low.contains("crimsonreservoirsurface")
			or low.contains("fallbacksanguinewater")
		)
		if is_water_plane:
			# Ensure adequate vertex subdivision for subtle physical vertex undulation
			if mi.mesh is PlaneMesh:
				var pm := mi.mesh as PlaneMesh
				if pm.subdivide_width < 28 or pm.subdivide_depth < 28:
					var dup_pm := pm.duplicate() as PlaneMesh
					dup_pm.subdivide_width = maxi(pm.subdivide_width, 32)
					dup_pm.subdivide_depth = maxi(pm.subdivide_depth, 32)
					mi.mesh = dup_pm
			var use_transition := low.contains("shallowwatertransition")
			mi.material_override = _transition_mat if use_transition else _shared_sanguine_mat
			_bound_meshes.append(mi)
	for child in node.get_children():
		_collect_and_bind_water_meshes(child)


func _ensure_floating_interactors() -> void:
	var holder := get_node_or_null("FloatingInteractors") as Node3D
	if holder != null:
		# Rebuild cached floater records if already present
		if _floaters.is_empty():
			for c in holder.get_children():
				if c is Node3D and c.has_meta(&"_orbit_center"):
					_floaters.append({
						"node": c,
						"center": c.get_meta(&"_orbit_center"),
						"rx": float(c.get_meta(&"_orbit_rx")),
						"rz": float(c.get_meta(&"_orbit_rz")),
						"omega": float(c.get_meta(&"_orbit_omega")),
						"phase": float(c.get_meta(&"_orbit_phase")),
						"base_y": float(c.get_meta(&"_base_y")),
					})
		return

	holder = Node3D.new()
	holder.name = "FloatingInteractors"
	add_child(holder)

	# Three slow-drifting dark ceramic fragments / rusted reservoir buoys across
	# Sanguine Channels (z = -14) and Chanting Atrium (z = -29)
	var specs: Array[Dictionary] = [
		{
			"name": "ChannelBuoy_WestLoop",
			"center": Vector3(-2.6, 0.34, -14.0),
			"rx": 1.35,
			"rz": 2.45,
			"omega": 0.58,
			"phase": 0.4,
			"size": Vector3(0.42, 0.14, 0.56),
			"radius": 0.42,
			"strength": 1.05,
			"is_buoy": true,
		},
		{
			"name": "ChannelCeramicShard_East",
			"center": Vector3(2.8, 0.34, -14.2),
			"rx": 1.15,
			"rz": 2.20,
			"omega": -0.52,
			"phase": 2.1,
			"size": Vector3(0.48, 0.10, 0.36),
			"radius": 0.38,
			"strength": 0.95,
			"is_buoy": false,
		},
		{
			"name": "AtriumReservoirBuoy_Core",
			"center": Vector3(0.0, -0.18, -29.0),
			"rx": 3.10,
			"rz": 2.85,
			"omega": 0.44,
			"phase": 1.15,
			"size": Vector3(0.52, 0.16, 0.62),
			"radius": 0.48,
			"strength": 1.15,
			"is_buoy": true,
		},
	]

	var dark_shard_mat := StandardMaterial3D.new()
	dark_shard_mat.albedo_color = Color(0.20, 0.18, 0.20, 1.0)
	dark_shard_mat.roughness = 0.22
	dark_shard_mat.metallic = 0.25
	dark_shard_mat.clearcoat_enabled = true
	dark_shard_mat.clearcoat = 0.85

	var buoy_rust_mat := StandardMaterial3D.new()
	buoy_rust_mat.albedo_color = Color(0.26, 0.14, 0.14, 1.0)
	buoy_rust_mat.roughness = 0.34
	buoy_rust_mat.metallic = 0.68

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(0.75, 0.08, 0.10, 1.0)
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(0.85, 0.07, 0.10, 1.0)
	beacon_mat.emission_energy_multiplier = 2.2

	for spec in specs:
		var root := Node3D.new()
		root.name = String(spec["name"])
		var center: Vector3 = spec["center"]
		var rx: float = spec["rx"]
		var rz: float = spec["rz"]
		var phase: float = spec["phase"]
		var omega: float = spec["omega"]
		var init_pos := Vector3(
			center.x + cos(phase) * rx,
			center.y,
			center.z + sin(phase) * rz
		)
		root.position = init_pos
		root.set_meta(&"_orbit_center", center)
		root.set_meta(&"_orbit_rx", rx)
		root.set_meta(&"_orbit_rz", rz)
		root.set_meta(&"_orbit_omega", omega)
		root.set_meta(&"_orbit_phase", phase)
		root.set_meta(&"_base_y", center.y)
		root.set_meta(&"wake_radius", float(spec["radius"]))
		root.set_meta(&"wake_strength", float(spec["strength"]))
		root.add_to_group(WATER_INTERACTORS_GROUP)

		var hull := MeshInstance3D.new()
		hull.name = "HullMesh"
		var sz: Vector3 = spec["size"]
		if bool(spec["is_buoy"]):
			var cyl := CylinderMesh.new()
			cyl.top_radius = sz.x * 0.44
			cyl.bottom_radius = sz.x * 0.56
			cyl.height = sz.y * 1.45
			cyl.radial_segments = 14
			hull.mesh = cyl
			hull.material_override = buoy_rust_mat
			root.add_child(hull)

			var cap := MeshInstance3D.new()
			cap.name = "BeaconCap"
			var cap_mesh := SphereMesh.new()
			cap_mesh.radius = 0.055
			cap_mesh.height = 0.09
			cap_mesh.radial_segments = 10
			cap_mesh.rings = 6
			cap.mesh = cap_mesh
			cap.position = Vector3(0.0, sz.y * 0.85, 0.0)
			cap.material_override = beacon_mat
			root.add_child(cap)
		else:
			var box := BoxMesh.new()
			box.size = sz
			hull.mesh = box
			hull.material_override = dark_shard_mat
			hull.rotation_degrees = Vector3(4.0, 22.0, -3.5)
			root.add_child(hull)

		holder.add_child(root)
		_floaters.append({
			"node": root,
			"center": center,
			"rx": rx,
			"rz": rz,
			"omega": omega,
			"phase": phase,
			"base_y": center.y,
		})


func seed_preview_wakes() -> void:
	# Seed realistic trailing Kelvin V-wake points along each floater's backward path
	# so editor viewports and initial frames immediately exhibit directional wakes.
	_sim_time = maxf(_sim_time, 4.0)
	for f in _floaters:
		var center: Vector3 = f["center"]
		var rx: float = f["rx"]
		var rz: float = f["rz"]
		var omega: float = f["omega"]
		var phase: float = f["phase"]
		var radius := float((f["node"] as Node3D).get_meta(&"wake_radius", 0.40))
		var strength := float((f["node"] as Node3D).get_meta(&"wake_strength", 1.0))

		for step in range(5, -1, -1):
			var back_t := float(step) * 0.36
			var theta := phase - omega * back_t
			var px := center.x + cos(theta) * rx
			var pz := center.z + sin(theta) * rz
			var vx := -sin(theta) * rx * omega
			var vz := cos(theta) * rz * omega
			var v2 := Vector2(vx, vz)
			var spd := v2.length()
			var dir := v2 / maxf(spd, 0.001)
			emit_wake(Vector2(px, pz), dir, spd, radius, strength, _sim_time - back_t)


func emit_wake(
	world_xz: Vector2,
	dir_xz: Vector2,
	speed: float,
	radius: float = 0.40,
	strength: float = 1.0,
	birth_time: float = -1.0
) -> void:
	var t := _sim_time if birth_time < 0.0 else birth_time
	var d := dir_xz.normalized() if dir_xz.length_squared() > 0.0001 else Vector2(0.0, -1.0)
	_wake_points[_ring_head] = Vector4(world_xz.x, world_xz.y, t, strength)
	_wake_dirs[_ring_head] = Vector4(d.x, d.y, speed, radius)
	_ring_head = (_ring_head + 1) % MAX_WAKES
	_total_emitted_wakes += 1


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	var t0_usec := Time.get_ticks_usec()
	_sim_time += delta

	# 1. Advance floating interactors along smooth drifting orbits (only at runtime)
	if not Engine.is_editor_hint():
		_update_floaters(delta)

	# 2. O(1) displacement check & ring-buffer emission for Visitor + "water_interactors"
	_track_visitor(delta)
	_track_group_interactors(delta)

	# 3. Push ring-buffer uniforms once to shared ShaderMaterials
	_push_uniforms_to_materials()

	var elapsed_usec := Time.get_ticks_usec() - t0_usec
	_perf_sample_count += 1
	_perf_total_usec += elapsed_usec
	if elapsed_usec > _perf_max_usec:
		_perf_max_usec = elapsed_usec


func _update_floaters(delta: float) -> void:
	for f in _floaters:
		var n: Node3D = f["node"]
		if not is_instance_valid(n):
			continue
		var phase: float = float(f["phase"]) + float(f["omega"]) * delta
		f["phase"] = phase
		var center: Vector3 = f["center"]
		var rx: float = f["rx"]
		var rz: float = f["rz"]
		var base_y: float = f["base_y"]

		var nx := center.x + cos(phase) * rx
		var nz := center.z + sin(phase) * rz
		var bob := sin(_sim_time * 1.85 + phase * 2.0) * 0.022
		n.position = Vector3(nx, base_y + bob, nz)

		# Align yaw softly along drift tangent
		var vx := -sin(phase) * rx * float(f["omega"])
		var vz := cos(phase) * rz * float(f["omega"])
		if vx * vx + vz * vz > 0.0001:
			n.rotation.y = atan2(vx, vz)


func _track_visitor(delta: float) -> void:
	if not is_instance_valid(_cached_visitor):
		var parent := get_parent()
		if parent != null:
			_cached_visitor = parent.get_node_or_null("Visitor") as Node3D
	if is_instance_valid(_cached_visitor):
		_sample_interactor(_cached_visitor, delta, 0.44, 1.35)


func _track_group_interactors(delta: float) -> void:
	if not is_inside_tree():
		return
	var nodes := get_tree().get_nodes_in_group(WATER_INTERACTORS_GROUP)
	for node in nodes:
		if node is Node3D and is_instance_valid(node) and node != _cached_visitor:
			var n3 := node as Node3D
			var radius := float(n3.get_meta(&"wake_radius", 0.38))
			var strength := float(n3.get_meta(&"wake_strength", 1.0))
			_sample_interactor(n3, delta, radius, strength)


func _sample_interactor(node: Node3D, delta: float, radius: float, strength: float) -> void:
	var id := node.get_instance_id()
	var pos := node.global_position
	var cur_xz := Vector2(pos.x, pos.z)

	if not _tracker_state.has(id):
		_tracker_state[id] = {
			"last_pos": cur_xz,
			"last_emit_pos": cur_xz,
		}
		return

	var st: Dictionary = _tracker_state[id]
	var prev_xz: Vector2 = st["last_pos"]
	var last_emit_xz: Vector2 = st["last_emit_pos"]
	var step_vec := cur_xz - prev_xz
	var step_dist := step_vec.length()
	var emit_vec := cur_xz - last_emit_xz
	var emit_dist := emit_vec.length()

	if emit_dist >= min_emit_distance:
		var spd := step_dist / maxf(delta, 0.001)
		if spd < 0.15:
			spd = emit_dist / maxf(delta * 4.0, 0.05)
		var dir := step_vec.normalized() if step_dist > 0.001 else emit_vec.normalized()
		emit_wake(cur_xz, dir, spd, radius, strength)
		st["last_emit_pos"] = cur_xz

	st["last_pos"] = cur_xz


func _push_uniforms_to_materials() -> void:
	if _shared_sanguine_mat != null:
		_shared_sanguine_mat.set_shader_parameter(&"wake_points", _wake_points)
		_shared_sanguine_mat.set_shader_parameter(&"wake_dirs", _wake_dirs)
		_shared_sanguine_mat.set_shader_parameter(&"current_time", _sim_time)
	if _transition_mat != null:
		_transition_mat.set_shader_parameter(&"wake_points", _wake_points)
		_transition_mat.set_shader_parameter(&"wake_dirs", _wake_dirs)
		_transition_mat.set_shader_parameter(&"current_time", _sim_time)


func reset_perf_stats() -> void:
	_perf_sample_count = 0
	_perf_total_usec = 0
	_perf_max_usec = 0
	_total_emitted_wakes = 0


func get_perf_stats() -> Dictionary:
	var avg_usec := float(_perf_total_usec) / float(maxi(_perf_sample_count, 1))
	return {
		"sample_count": _perf_sample_count,
		"avg_usec": avg_usec,
		"max_usec": _perf_max_usec,
		"total_emitted_wakes": _total_emitted_wakes,
		"bound_water_meshes": _bound_meshes.size(),
		"tracked_interactors": _tracker_state.size(),
	}
