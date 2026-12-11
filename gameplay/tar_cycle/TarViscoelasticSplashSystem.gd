class_name TarViscoelasticSplashSystem
extends Node3D

## Complete Non-Newtonian Viscoelastic Polymer VFX System for Black Tar:
## 1. Footstep Stringy Liquid Bridges (elasto-capillary stretching + BOAS beads + snap-back recoil)
## 2. Footstep Impact Stringy Splash Arcs (parabolic stretched polymer filaments + glossy droplets)
## 3. Mid-Phase Ground-Rebounding Polymer Splashes (Worthington Jets + Kaye-effect leaping arcs)
## 4. Pre-Flood Suspended Floating Motes & Viscous Black Tar Rain

const FILAMENT_SHADER := preload("res://gameplay/tar_cycle/shaders/tar_viscoelastic_filament.gdshader")
const JET_SHADER := preload("res://gameplay/tar_cycle/shaders/tar_worthington_jet.gdshader")

const MAX_FILAMENTS := 112
const MAX_JETS := 64

var ripple_sim: Node = null
var rng := RandomNumberGenerator.new()

var _filament_mmi: MultiMeshInstance3D
var _filament_mm: MultiMesh
var _filament_mat: ShaderMaterial
var _filaments: Array[Dictionary] = []

var _jet_mmi: MultiMeshInstance3D
var _jet_mm: MultiMesh
var _jet_mat: ShaderMaterial
var _jets: Array[Dictionary] = []

var _suspended_particles: GPUParticles3D
var _rain_particles: GPUParticles3D
var _droplet_burst_particles: GPUParticles3D

var _foot_anchors: Dictionary = {} # foot_id -> Array[int] (indices into _filaments)
var _foot_was_down: Dictionary = {} # foot_id -> bool


func _ready() -> void:
	rng.seed = 20261211
	_build_filament_pool()
	_build_jet_pool()
	_build_particle_systems()


func _create_unit_cylinder_mesh(radial_seg: int, height_seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iy in range(height_seg):
		var u0 := float(iy) / float(height_seg)
		var u1 := float(iy + 1) / float(height_seg)
		for ir in range(radial_seg):
			var a0 := (float(ir) / float(radial_seg)) * TAU
			var a1 := (float(ir + 1) / float(radial_seg)) * TAU
			var c0 := cos(a0); var s0 := sin(a0)
			var c1 := cos(a1); var s1 := sin(a1)

			var v00 := Vector3(c0, u0, s0)
			var v10 := Vector3(c1, u0, s1)
			var v01 := Vector3(c0, u1, s0)
			var v11 := Vector3(c1, u1, s1)

			# Outward-facing CCW winding around +Y cylinder
			st.set_normal(Vector3(c0, 0.0, s0)); st.add_vertex(v00)
			st.set_normal(Vector3(c1, 0.0, s1)); st.add_vertex(v11)
			st.set_normal(Vector3(c1, 0.0, s1)); st.add_vertex(v10)

			st.set_normal(Vector3(c0, 0.0, s0)); st.add_vertex(v00)
			st.set_normal(Vector3(c0, 0.0, s0)); st.add_vertex(v01)
			st.set_normal(Vector3(c1, 0.0, s1)); st.add_vertex(v11)
	return st.commit()


func _build_filament_pool() -> void:
	_filament_mat = ShaderMaterial.new()
	_filament_mat.shader = FILAMENT_SHADER
	_filament_mat.set_shader_parameter(&"iridescence_strength", 0.09)
	_filament_mat.set_shader_parameter(&"flicker_intensity", 1.0)

	_filament_mm = MultiMesh.new()
	_filament_mm.transform_format = MultiMesh.TRANSFORM_3D
	_filament_mm.use_colors = true
	_filament_mm.use_custom_data = true
	_filament_mm.mesh = _create_unit_cylinder_mesh(10, 22)
	_filament_mm.instance_count = MAX_FILAMENTS

	_filament_mmi = MultiMeshInstance3D.new()
	_filament_mmi.name = "ViscoelasticFilamentPool"
	_filament_mmi.multimesh = _filament_mm
	_filament_mmi.material_override = _filament_mat
	_filament_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_filament_mmi.custom_aabb = AABB(Vector3(-25.0, -4.0, -30.0), Vector3(50.0, 14.0, 45.0))
	add_child(_filament_mmi)

	_filaments.clear()
	for i in range(MAX_FILAMENTS):
		_filaments.append({
			"active": false,
			"mode": 0, # 0 = foot bridge, 1 = ballistic arc (foot splash or Kaye leap)
			"p0": Vector3.ZERO,
			"p1": Vector3.ZERO,
			"p1_vel": Vector3.ZERO,
			"foot_offset": Vector3.ZERO,
			"mid_y_offset": -0.06,
			"age": 0.0,
			"max_age": 0.85,
			"break_age": -1.0,
			"break_dur": 0.22,
			"max_len": 0.65,
			"base_r": 0.018,
			"seed": rng.randf(),
			"tar_y": 0.0,
		})
		_filament_mm.set_instance_transform(i, Transform3D.IDENTITY)
		_filament_mm.set_instance_color(i, Color(0, 0, 0, 0))
		_filament_mm.set_instance_custom_data(i, Color(0, 0, 0, 0))


func _build_jet_pool() -> void:
	_jet_mat = ShaderMaterial.new()
	_jet_mat.shader = JET_SHADER
	_jet_mat.set_shader_parameter(&"iridescence_strength", 0.095)
	_jet_mat.set_shader_parameter(&"flicker_intensity", 1.0)

	_jet_mm = MultiMesh.new()
	_jet_mm.transform_format = MultiMesh.TRANSFORM_3D
	_jet_mm.use_colors = true
	_jet_mm.use_custom_data = true
	_jet_mm.mesh = _create_unit_cylinder_mesh(12, 24)
	_jet_mm.instance_count = MAX_JETS

	_jet_mmi = MultiMeshInstance3D.new()
	_jet_mmi.name = "WorthingtonJetPool"
	_jet_mmi.multimesh = _jet_mm
	_jet_mmi.material_override = _jet_mat
	_jet_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_jet_mmi.custom_aabb = AABB(Vector3(-25.0, -4.0, -30.0), Vector3(50.0, 14.0, 45.0))
	add_child(_jet_mmi)

	_jets.clear()
	for i in range(MAX_JETS):
		_jets.append({
			"active": false,
			"pos": Vector3.ZERO,
			"age": 0.0,
			"duration": 0.72,
			"peak_h": 0.42,
			"base_r": 0.032,
			"lean": Vector2.ZERO,
			"whip": 0.025,
			"seed": rng.randf(),
			"collapse_rippled": false,
		})
		_jet_mm.set_instance_transform(i, Transform3D.IDENTITY)
		_jet_mm.set_instance_color(i, Color(0, 0, 0, 0))
		_jet_mm.set_instance_custom_data(i, Color(0, 0, 0, 0))


func _build_particle_systems() -> void:
	# 1. Pre-Flood Suspended Floating Black Tar Motes (Phase 1+)
	_suspended_particles = GPUParticles3D.new()
	_suspended_particles.name = "TarSuspendedParticles"
	_suspended_particles.position = Vector3(0.0, 1.85, -8.5)
	_suspended_particles.amount = 140
	_suspended_particles.lifetime = 5.5
	_suspended_particles.preprocess = 1.5
	_suspended_particles.emitting = false
	_suspended_particles.visibility_aabb = AABB(Vector3(-12, -3, -14), Vector3(24, 8, 28))

	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(6.8, 1.4, 8.5)
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 85.0
	spm.gravity = Vector3(0.0, 0.045, 0.0) # gentle anti-gravity drift
	spm.initial_velocity_min = 0.06
	spm.initial_velocity_max = 0.22
	spm.damping_min = 0.06
	spm.damping_max = 0.14
	spm.scale_min = 0.65
	spm.scale_max = 1.65
	_suspended_particles.process_material = spm

	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.0055
	mote_mesh.height = 0.011
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 3
	var mote_mat := StandardMaterial3D.new()
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.albedo_color = Color(0.010, 0.011, 0.014, 0.55)
	mote_mat.roughness = 0.08
	mote_mat.metallic = 0.02
	mote_mat.clearcoat_enabled = true
	mote_mat.clearcoat = 0.85
	mote_mat.clearcoat_roughness = 0.06
	mote_mesh.material = mote_mat
	_suspended_particles.draw_pass_1 = mote_mesh
	add_child(_suspended_particles)

	# 2. Viscous Black Tar Rain (Phase 2+)
	_rain_particles = GPUParticles3D.new()
	_rain_particles.name = "TarViscousRain"
	_rain_particles.position = Vector3(0.0, 4.1, -8.5)
	_rain_particles.amount = 260
	_rain_particles.lifetime = 0.82
	_rain_particles.emitting = false
	_rain_particles.visibility_aabb = AABB(Vector3(-12, -6, -14), Vector3(24, 9, 28))

	var rpm := ParticleProcessMaterial.new()
	rpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rpm.emission_box_extents = Vector3(6.8, 0.15, 8.8)
	rpm.direction = Vector3(0.0, -1.0, 0.0)
	rpm.spread = 2.0
	rpm.gravity = Vector3(0.0, -14.5, 0.0)
	rpm.initial_velocity_min = 2.6
	rpm.initial_velocity_max = 4.5
	rpm.scale_min = 0.65
	rpm.scale_max = 1.20
	_rain_particles.process_material = rpm

	var rain_mesh := CapsuleMesh.new()
	rain_mesh.radius = 0.0028
	rain_mesh.height = 0.14
	rain_mesh.radial_segments = 5
	rain_mesh.rings = 2
	var rain_mat := StandardMaterial3D.new()
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.albedo_color = Color(0.008, 0.009, 0.012, 0.68)
	rain_mat.roughness = 0.06
	rain_mat.metallic = 0.02
	rain_mat.clearcoat_enabled = true
	rain_mat.clearcoat = 0.92
	rain_mat.clearcoat_roughness = 0.04
	rain_mesh.material = rain_mat
	_rain_particles.draw_pass_1 = rain_mesh
	add_child(_rain_particles)


func set_flicker_intensity(val: float) -> void:
	if _filament_mat != null:
		_filament_mat.set_shader_parameter(&"flicker_intensity", val)
	if _jet_mat != null:
		_jet_mat.set_shader_parameter(&"flicker_intensity", val)


func set_suspended_particles(active: bool, ratio: float = 1.0) -> void:
	if _suspended_particles == null:
		return
	_suspended_particles.emitting = active and ratio > 0.01
	_suspended_particles.amount_ratio = clampf(ratio, 0.0, 1.0)


func set_rain(active: bool, ratio: float = 1.0) -> void:
	if _rain_particles == null:
		return
	_rain_particles.emitting = active and ratio > 0.01
	_rain_particles.amount_ratio = clampf(ratio, 0.0, 1.0)


func _alloc_filament_slot() -> int:
	for i in range(MAX_FILAMENTS):
		if not _filaments[i]["active"]:
			return i
	return rng.randi_range(0, MAX_FILAMENTS - 1)


func _alloc_jet_slot() -> int:
	for i in range(MAX_JETS):
		if not _jets[i]["active"]:
			return i
	return rng.randi_range(0, MAX_JETS - 1)


## Call every frame for each stepping foot (or moving body) interacting with the black tar
func update_foot_interaction(foot_id: StringName, foot_pos: Vector3, tar_surface_y: float, foot_vel: Vector3) -> void:
	var is_down := foot_pos.y <= tar_surface_y + 0.08
	var was_down: bool = _foot_was_down.get(foot_id, false)
	_foot_was_down[foot_id] = is_down

	if not _foot_anchors.has(foot_id):
		_foot_anchors[foot_id] = []
	var anchor_list: Array = _foot_anchors[foot_id]

	# 1. Foot just stepped down into the black tar -> heavy viscous splash + stringy arcs!
	if is_down and not was_down:
		if ripple_sim != null:
			ripple_sim.inject_impulse(Vector3(foot_pos.x, tar_surface_y, foot_pos.z), 0.42, -0.85)
		spawn_foot_impact_stringy_splash(Vector3(foot_pos.x, tar_surface_y, foot_pos.z), foot_vel)

		# Attach 10 viscoelastic liquid bridges between tar surface and the foot sole
		anchor_list.clear()
		for k in range(10):
			var slot := _alloc_filament_slot()
			var ang := (float(k) / 10.0) * TAU + rng.randf_range(-0.22, 0.22)
			var rad := rng.randf_range(0.03, 0.13)
			var offset := Vector3(cos(ang) * rad, rng.randf_range(0.01, 0.05), sin(ang) * rad)
			var p0 := Vector3(foot_pos.x + offset.x * 1.25, tar_surface_y, foot_pos.z + offset.z * 1.25)
			_filaments[slot] = {
				"active": true,
				"mode": 0,
				"p0": p0,
				"p1": foot_pos + offset,
				"p1_vel": Vector3.ZERO,
				"foot_offset": offset,
				"mid_y_offset": rng.randf_range(-0.14, -0.04),
				"age": 0.0,
				"max_age": rng.randf_range(0.95, 1.45),
				"break_age": -1.0,
				"break_dur": 0.24,
				"max_len": rng.randf_range(0.55, 0.96),
				"base_r": rng.randf_range(0.018, 0.030),
				"seed": rng.randf(),
				"tar_y": tar_surface_y,
			}
			anchor_list.append(slot)

	# 2. Foot lifting or moving -> stretch attached liquid bridges until elasto-capillary snap-off!
	var still_attached: Array = []
	for slot in anchor_list:
		var f: Dictionary = _filaments[slot]
		if not f["active"] or int(f["mode"]) != 0:
			continue
		if float(f["break_age"]) < 0.0:
			var target_p1: Vector3 = foot_pos + (f["foot_offset"] as Vector3)
			f["p1"] = target_p1
			f["tar_y"] = tar_surface_y
			var p0: Vector3 = f["p0"]
			p0.y = tar_surface_y
			f["p0"] = p0
			var dist := p0.distance_to(target_p1)
			f["mid_y_offset"] = -clampf(dist * 0.28, 0.03, 0.22)
			if dist > float(f["max_len"]) or float(f["age"]) > float(f["max_age"]) * 0.72:
				f["break_age"] = float(f["age"])
				if ripple_sim != null:
					ripple_sim.inject_impulse(p0, 0.22, 0.45)
			else:
				still_attached.append(slot)
	_foot_anchors[foot_id] = still_attached


## Radial highly-stringy viscoelastic polymer splash arcs ejected on footstep impact
func spawn_foot_impact_stringy_splash(impact_pos: Vector3, foot_vel: Vector3) -> void:
	var count := 8
	for i in range(count):
		var slot := _alloc_filament_slot()
		var ang := (float(i) / float(count)) * TAU + rng.randf_range(-0.32, 0.32)
		var out_dir := Vector3(cos(ang), 0.0, sin(ang))
		var p0 := impact_pos + out_dir * rng.randf_range(0.05, 0.14)
		var launch_vel := out_dir * rng.randf_range(0.95, 1.85) + Vector3(0.0, rng.randf_range(1.65, 2.75), 0.0)
		launch_vel += Vector3(foot_vel.x, 0.0, foot_vel.z) * 0.25
		_filaments[slot] = {
			"active": true,
			"mode": 1,
			"p0": p0,
			"p1": p0 + Vector3(0.0, 0.03, 0.0),
			"p1_vel": launch_vel,
			"foot_offset": Vector3.ZERO,
			"mid_y_offset": rng.randf_range(0.06, 0.16),
			"age": 0.0,
			"max_age": rng.randf_range(0.55, 0.88),
			"break_age": -1.0,
			"break_dur": 0.22,
			"max_len": rng.randf_range(0.45, 0.82),
			"base_r": rng.randf_range(0.015, 0.026),
			"seed": rng.randf(),
			"tar_y": impact_pos.y,
		}


## Mid-phase sudden ground-rebounding viscoelastic polymer splash (Worthington Jet + Kaye leaping arc)
func spawn_polymer_rebound(world_pos: Vector3, intensity: float = 1.0) -> void:
	var j_slot := _alloc_jet_slot()
	var peak_h := rng.randf_range(0.26, 0.62) * clampf(intensity, 0.55, 1.55)
	var base_r := rng.randf_range(0.022, 0.044) * clampf(intensity, 0.65, 1.35)
	_jets[j_slot] = {
		"active": true,
		"pos": world_pos,
		"age": 0.0,
		"duration": rng.randf_range(0.58, 0.92),
		"peak_h": peak_h,
		"base_r": base_r,
		"lean": Vector2(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.22, 0.22)),
		"whip": rng.randf_range(0.018, 0.045),
		"seed": rng.randf(),
		"collapse_rippled": false,
	}

	if ripple_sim != null:
		ripple_sim.inject_impulse(world_pos, 0.30, -0.70 * clampf(intensity, 0.5, 1.3))

	# 50% chance to also launch 1-2 oblique Kaye-effect leaping polymer filaments!
	if rng.randf() < 0.52:
		var arc_count := 2 if rng.randf() < 0.45 else 1
		for _a in range(arc_count):
			var slot := _alloc_filament_slot()
			var ang := rng.randf_range(0.0, TAU)
			var out_dir := Vector3(cos(ang), 0.0, sin(ang))
			var p0 := world_pos + out_dir * 0.03
			var launch_vel := out_dir * rng.randf_range(0.85, 1.75) + Vector3(0.0, rng.randf_range(1.95, 3.10) * intensity, 0.0)
			_filaments[slot] = {
				"active": true,
				"mode": 1,
				"p0": p0,
				"p1": p0 + Vector3(0.0, 0.02, 0.0),
				"p1_vel": launch_vel,
				"foot_offset": Vector3.ZERO,
				"mid_y_offset": rng.randf_range(0.08, 0.22),
				"age": 0.0,
				"max_age": rng.randf_range(0.50, 0.78),
				"break_age": -1.0,
				"break_dur": 0.20,
				"max_len": rng.randf_range(0.45, 0.78),
				"base_r": rng.randf_range(0.013, 0.022),
				"seed": rng.randf(),
				"tar_y": world_pos.y,
			}


func _process(delta: float) -> void:
	_step_filaments(delta)
	_step_jets(delta)


func _step_filaments(delta: float) -> void:
	for i in range(MAX_FILAMENTS):
		var f: Dictionary = _filaments[i]
		if not f["active"]:
			continue
		var age: float = float(f["age"]) + delta
		var max_age: float = float(f["max_age"])
		f["age"] = age

		var break_age: float = float(f["break_age"])
		var break_dur: float = float(f["break_dur"])

		if int(f["mode"]) == 1 and break_age < 0.0:
			# Ballistic polymer arc stretching upward then arcing back down under gravity + viscous drag
			var vel: Vector3 = f["p1_vel"]
			vel.y -= 7.8 * delta
			vel *= exp(-1.35 * delta)
			var p1: Vector3 = (f["p1"] as Vector3) + vel * delta
			var tar_y: float = float(f["tar_y"])
			if p1.y < tar_y + 0.01:
				p1.y = tar_y + 0.01
				f["break_age"] = age
				break_age = age
				if ripple_sim != null:
					ripple_sim.inject_impulse(p1, 0.22, 0.50)
			f["p1_vel"] = vel
			f["p1"] = p1
			var p0: Vector3 = f["p0"]
			if p0.distance_to(p1) > float(f["max_len"]):
				f["break_age"] = age
				break_age = age

		var break_t := 0.0
		if break_age >= 0.0:
			break_t = clampf((age - break_age) / maxf(break_dur, 0.05), 0.0, 1.0)
			if break_t >= 1.0:
				f["active"] = false
				_filament_mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
				continue

		var life_t := clampf(age / maxf(max_age, 0.1), 0.0, 1.0)
		if life_t >= 1.0:
			f["active"] = false
			_filament_mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
			continue

		var p0_w: Vector3 = f["p0"]
		var delta_v: Vector3 = (f["p1"] as Vector3) - p0_w
		_filament_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p0_w))
		_filament_mm.set_instance_color(i, Color(delta_v.x, delta_v.y, delta_v.z, float(f["mid_y_offset"])))
		_filament_mm.set_instance_custom_data(i, Color(life_t, break_t, float(f["base_r"]), float(f["seed"])))


func _step_jets(delta: float) -> void:
	for i in range(MAX_JETS):
		var j: Dictionary = _jets[i]
		if not j["active"]:
			continue
		var age: float = float(j["age"]) + delta
		var dur: float = float(j["duration"])
		j["age"] = age
		var life_t := age / maxf(dur, 0.1)

		if life_t >= 0.78 and not bool(j["collapse_rippled"]):
			j["collapse_rippled"] = true
			if ripple_sim != null:
				ripple_sim.inject_impulse(j["pos"] as Vector3, 0.36, 0.65)

		if life_t >= 1.0:
			j["active"] = false
			_jet_mm.set_instance_color(i, Color(0, 0, 0, 0))
			_jet_mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
			continue

		var lean: Vector2 = j["lean"]
		_jet_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, j["pos"] as Vector3))
		_jet_mm.set_instance_color(i, Color(lean.x, lean.y, float(j["whip"]), 1.0))
		_jet_mm.set_instance_custom_data(i, Color(life_t, float(j["peak_h"]), float(j["base_r"]), float(j["seed"])))
