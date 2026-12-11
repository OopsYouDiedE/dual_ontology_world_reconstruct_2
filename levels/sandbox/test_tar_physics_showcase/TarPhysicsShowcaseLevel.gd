class_name TarPhysicsShowcaseLevel
extends Node3D

## 白模黑焦油物理与“一套流”无缝四阶段演化专项渲染场景（Godot 4.8 Forward+）
## 融合《死亡搁浅》边缘消融过渡 + 《雨世界》室内多高低差重力汇流/墙面挂泥架构（总长 40.0s）：
## - Phase 1 [0.0s - 8.0s]  : 预兆期 —— 离线烘焙 Flow/Wetness Map 驱动墙角/柱脚/台阶接缝率先渗湿 + 高处平台随机黑油斑 + 悬浮微粒 + 灯光闪烁 + 早期地面湿膜水纹
## - Phase 2 [8.0s - 17.5s] : 黑雨与流动黑泥薄膜 —— 粘滞黑焦油雨落下 + 早期地面蹦起的高流动高分子水花 (Worthington Jet + Kaye 跃起丝) + 薄膜沿重力流向蔓延覆盖地面与台阶
## - Phase 3 [17.5s - 27.0s]: 无缝 3D 液面涌出与踩踏拉丝 —— Reversed-Z 深度淡出边缘油膜在已染黑的低洼处无缝涌出、极缓抬升 + 白模步行者踩踏产生高度拉丝飞溅 (BOAS 液桥)
## - Phase 4 [27.0s - 40.0s]: 平滑加速成海与三平面挂泥 —— 液面 C2 平滑加速暴涨成无规律海洋状黑焦油（6 层无理数波长 Gerstner 涌浪 + 实时波纹 + 垂直墙柱三平面挂泥条纹）

const WHITEBOX_SHADER := preload("res://gameplay/tar_cycle/shaders/whitebox_tar_surface.gdshader")
const LIQUID_SHADER := preload("res://gameplay/tar_cycle/shaders/tar_liquid_plane.gdshader")
const SEEP_SHADER := preload("res://gameplay/tar_cycle/shaders/tar_seep_band.gdshader")
const RIPPLE_SIM_SCRIPT := preload("res://gameplay/tar_cycle/TarFluidRippleSim.gd")
const SPLASH_SYS_SCRIPT := preload("res://gameplay/tar_cycle/TarViscoelasticSplashSystem.gd")
const FLOW_BAKER_SCRIPT := preload("res://gameplay/tar_cycle/TarFlowWetnessBaker.gd")

const TOTAL_SHOWCASE_SEC := 40.0
const HALL_BOUNDS_MIN := Vector2(-8.0, -20.5)
const HALL_BOUNDS_MAX := Vector2(8.0, 3.5)

var sim_time: float = 0.0
var auto_advance: bool = true

var world_env: WorldEnvironment
var env_res: Environment
var camera: Camera3D
var hud_label: Label

var whitebox_mat: ShaderMaterial
var liquid_mat: ShaderMaterial
var seep_mat: ShaderMaterial
var hall_root: Node3D

var liquid_plane: MeshInstance3D
var ripple_sim: Node
var splash_sys: Node3D
var flow_wetness_tex: ImageTexture

var light_nodes: Array[OmniLight3D] = []
var light_base_energies: Array[float] = []
var light_bar_mats: Array[StandardMaterial3D] = []
var seep_patches: Array[MeshInstance3D] = []

# Whitebox Biped Walker for Footstep Stringy Splash Showcase
var walker_root: Node3D
var walker_left_foot: Node3D
var walker_right_foot: Node3D
var walker_left_leg: MeshInstance3D
var walker_right_leg: MeshInstance3D
var _prev_l_foot_pos: Vector3 = Vector3.ZERO
var _prev_r_foot_pos: Vector3 = Vector3.ZERO
var _walker_z: float = -4.2
var _walk_phase: float = 0.0

var _tar_height: float = -0.06
var _tar_max_height: float = -0.06
var _ocean_swell: float = 0.0
var _rebound_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20261211
	_init_global_shader_defaults()
	_init_materials()
	_build_environment_and_camera()
	_build_whitebox_hall()
	_bake_flow_wetness_map()
	_build_precursor_decals()
	_build_fluid_plane_and_sim()
	_build_whitebox_walker()
	_build_hud()
	_update_showcase(0.0)


func _init_global_shader_defaults() -> void:
	RenderingServer.global_shader_parameter_set(&"tar_progress", 0.0)
	RenderingServer.global_shader_parameter_set(&"tar_seep_strength", 0.0)
	RenderingServer.global_shader_parameter_set(&"tar_height", -0.06)
	RenderingServer.global_shader_parameter_set(&"tar_false_calm", 0.0)
	RenderingServer.global_shader_parameter_set(&"tar_exclusion_min", Vector3(-9999, -9999, -9999))
	RenderingServer.global_shader_parameter_set(&"tar_exclusion_max", Vector3(-9998, -9998, -9998))


func _init_materials() -> void:
	whitebox_mat = ShaderMaterial.new()
	whitebox_mat.shader = WHITEBOX_SHADER
	whitebox_mat.set_shader_parameter(&"whitebox_albedo", Color(0.80, 0.81, 0.83))
	whitebox_mat.set_shader_parameter(&"whitebox_roughness", 0.86)
	whitebox_mat.set_shader_parameter(&"exclusion_min", Vector3(-9999, -9999, -9999))
	whitebox_mat.set_shader_parameter(&"exclusion_max", Vector3(-9998, -9998, -9998))
	whitebox_mat.set_shader_parameter(&"cycle_progress", 0.0)
	whitebox_mat.set_shader_parameter(&"dry_progress", 0.0)
	whitebox_mat.set_shader_parameter(&"early_rain_ripple_strength", 0.0)

	liquid_mat = ShaderMaterial.new()
	liquid_mat.shader = LIQUID_SHADER
	liquid_mat.set_shader_parameter(&"use_global_exclusion", false)
	liquid_mat.set_shader_parameter(&"exclusion_min", Vector3(-9999, -9999, -9999))
	liquid_mat.set_shader_parameter(&"exclusion_max", Vector3(-9998, -9998, -9998))
	liquid_mat.set_shader_parameter(&"wave_amplitude", 0.012)
	liquid_mat.set_shader_parameter(&"ocean_swell_strength", 0.0)
	liquid_mat.set_shader_parameter(&"iridescence_strength", 0.085)
	liquid_mat.set_shader_parameter(&"rim_emission_strength", 0.032)
	liquid_mat.set_shader_parameter(&"use_depth_meniscus", true)
	liquid_mat.set_shader_parameter(&"depth_fade_distance", 0.14)
	liquid_mat.set_shader_parameter(&"emergence_blend", 0.0)
	liquid_mat.set_shader_parameter(&"plane_opacity", 0.0)
	liquid_mat.set_shader_parameter(&"rain_ripple_strength", 0.42)

	seep_mat = ShaderMaterial.new()
	seep_mat.shader = SEEP_SHADER
	seep_mat.set_shader_parameter(&"band_opacity", 0.0)
	seep_mat.set_shader_parameter(&"rim_strength", 0.025)
	seep_mat.set_shader_parameter(&"creep_speed", 0.05)
	seep_mat.set_shader_parameter(&"normal_strength", 0.42)
	seep_mat.set_shader_parameter(&"meniscus_strength", 0.55)


func _build_environment_and_camera() -> void:
	env_res = Environment.new()
	env_res.background_mode = Environment.BG_COLOR
	env_res.background_color = Color(0.10, 0.11, 0.13)
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_color = Color(0.42, 0.44, 0.48)
	env_res.ambient_light_energy = 0.72
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.ssr_enabled = true
	env_res.ssr_max_steps = 48
	env_res.ssr_fade_in = 0.12
	env_res.ssr_fade_out = 1.6
	env_res.ssao_enabled = true
	env_res.fog_enabled = true
	env_res.fog_light_color = Color(0.08, 0.09, 0.11)
	env_res.fog_density = 0.008

	world_env = WorldEnvironment.new()
	world_env.environment = env_res
	add_child(world_env)

	var probe := ReflectionProbe.new()
	probe.name = "WhiteboxHallReflectionProbe"
	probe.position = Vector3(0.0, 2.2, -8.5)
	probe.size = Vector3(20.0, 8.0, 26.0)
	probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
	probe.intensity = 0.36
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	add_child(probe)

	camera = Camera3D.new()
	camera.name = "ShowcaseCamera"
	camera.fov = 58.0
	camera.near = 0.05
	camera.far = 90.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.4, 1.85, 1.2), Vector3(0.0, 0.55, -8.5))


func _add_whitebox(box_name: String, pos: Vector3, size: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = whitebox_mat
	if parent != null:
		parent.add_child(mi)
	else:
		add_child(mi)
	return mi


func _build_whitebox_hall() -> void:
	hall_root = Node3D.new()
	hall_root.name = "WhiteboxHallGeometry"
	add_child(hall_root)

	# Main whitebox gallery (16m wide x 24m long x 4.6m tall)
	_add_whitebox("Hall_Floor", Vector3(0.0, -0.15, -8.5), Vector3(16.0, 0.3, 24.0), hall_root)
	var ceil_mi := _add_whitebox("Hall_Ceiling", Vector3(0.0, 4.65, -8.5), Vector3(16.0, 0.3, 24.0), hall_root)
	var ceil_mat := StandardMaterial3D.new()
	ceil_mat.albedo_color = Color(0.56, 0.58, 0.61)
	ceil_mat.roughness = 0.92
	ceil_mi.material_override = ceil_mat
	_add_whitebox("Hall_Wall_L", Vector3(-8.0, 2.25, -8.5), Vector3(0.3, 4.8, 24.0), hall_root)
	_add_whitebox("Hall_Wall_R", Vector3(8.0, 2.25, -8.5), Vector3(0.3, 4.8, 24.0), hall_root)
	_add_whitebox("Hall_Wall_Back", Vector3(0.0, 2.25, -20.5), Vector3(16.0, 4.8, 0.3), hall_root)
	_add_whitebox("Hall_Wall_Front", Vector3(0.0, 2.25, 3.5), Vector3(16.0, 4.8, 0.3), hall_root)

	# Multi-elevation stepped whitebox staircase & high landing on right side
	# Demonstrates: Stage 1 high-elevation organic oil spots + Stage 2 gravity flow down steps + Stage 3/4 progressive submergence
	_add_whitebox("DepthStep_022", Vector3(4.9, 0.11, -5.6), Vector3(2.8, 0.22, 1.8), hall_root)
	_add_whitebox("DepthStep_048", Vector3(4.9, 0.24, -7.4), Vector3(2.8, 0.48, 1.8), hall_root)
	_add_whitebox("DepthStep_078", Vector3(4.9, 0.39, -9.2), Vector3(2.8, 0.78, 1.8), hall_root)
	_add_whitebox("DepthStep_112", Vector3(4.9, 0.56, -11.4), Vector3(2.8, 1.12, 2.6), hall_root)

	# Low curb on left side to create additional crevice & drainage lines
	_add_whitebox("LeftCurb_018", Vector3(-5.2, 0.09, -8.2), Vector3(1.8, 0.18, 7.6), hall_root)

	# Rhythmic whitebox pillars + overhead fluorescent light tubes
	for i in range(5):
		var z := -2.5 - float(i) * 3.6
		_add_whitebox("Pillar_L_%d" % i, Vector3(-3.2, 2.25, z), Vector3(0.55, 4.5, 0.55), hall_root)
		_add_whitebox("Pillar_R_%d" % i, Vector3(3.2, 2.25, z), Vector3(0.55, 4.5, 0.55), hall_root)

		var light := OmniLight3D.new()
		light.name = "HallLight_%d" % i
		light.position = Vector3(0.0, 4.15, z)
		light.light_color = Color(0.95, 0.97, 1.0)
		light.light_energy = 2.85
		light.omni_range = 12.5
		light.shadow_enabled = (i <= 2)
		add_child(light)
		light_nodes.append(light)
		light_base_energies.append(2.85)

		var bar := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(2.2, 0.09, 0.26)
		bar.mesh = bmesh
		bar.position = Vector3(0.0, 4.44, z)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.98, 0.99, 1.0)
		bmat.emission_enabled = true
		bmat.emission = Color(0.94, 0.97, 1.0)
		bmat.emission_energy_multiplier = 3.4
		bar.material_override = bmat
		add_child(bar)
		light_bar_mats.append(bmat)


func _bake_flow_wetness_map() -> void:
	var baker = FLOW_BAKER_SCRIPT.new()
	baker.bounds_min_xz = HALL_BOUNDS_MIN
	baker.bounds_max_xz = HALL_BOUNDS_MAX
	baker.resolution = 128
	baker.ceiling_y = 4.2
	baker.floor_min_y = -0.5
	flow_wetness_tex = baker.bake_scene_meshes(hall_root)

	var center_xz := (HALL_BOUNDS_MIN + HALL_BOUNDS_MAX) * 0.5
	var size_xz := HALL_BOUNDS_MAX - HALL_BOUNDS_MIN
	whitebox_mat.set_shader_parameter(&"use_flow_map", true)
	whitebox_mat.set_shader_parameter(&"flow_wetness_map", flow_wetness_tex)
	whitebox_mat.set_shader_parameter(&"flow_map_bounds", Vector4(center_xz.x, center_xz.y, size_xz.x, size_xz.y))
	print("FLOW_WETNESS_MAP_BAKED res=128 time_ms=%.2f min_h=%.2f max_h=%.2f" % [
		float(baker.last_bake_time_ms), float(baker.last_min_height), float(baker.last_max_height)
	])


func _build_precursor_decals() -> void:
	# Subtle corner/pillar precursor decals that blend smoothly into the Flow-Map wet film
	var specs := [
		[Vector3(-2.7, 0.006, -2.7), Vector2(1.3, 1.0), 15.0],
		[Vector3(2.6, 0.006, -3.0), Vector2(1.4, 1.1), -22.0],
		[Vector3(-2.8, 0.006, -6.2), Vector2(1.5, 1.1), 28.0],
		[Vector3(2.8, 0.006, -6.4), Vector2(1.5, 1.2), -9.0],
		[Vector3(-2.8, 0.006, -9.9), Vector2(1.6, 1.2), -18.0],
		[Vector3(2.7, 0.006, -10.2), Vector2(1.6, 1.2), 24.0],
	]
	for idx in range(specs.size()):
		var s: Array = specs[idx]
		var mi := MeshInstance3D.new()
		mi.name = "PrecursorTarDecal_%02d" % idx
		var pm := PlaneMesh.new()
		pm.size = s[1] as Vector2
		pm.subdivide_width = 4
		pm.subdivide_depth = 4
		mi.mesh = pm
		mi.position = s[0] as Vector3
		mi.rotation_degrees.y = float(s[2])
		mi.material_override = seep_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		seep_patches.append(mi)


func _build_fluid_plane_and_sim() -> void:
	ripple_sim = RIPPLE_SIM_SCRIPT.new()
	ripple_sim.name = "TarFluidRippleSim"
	ripple_sim.sim_resolution = 384
	ripple_sim.world_size_m = 18.0
	ripple_sim.world_center_xz = Vector2(0.0, -8.5)
	ripple_sim.height_scale_m = 0.14
	add_child(ripple_sim)
	# Bind ripple simulation to BOTH the 3D liquid plane AND the whitebox ground film!
	# This enables live glossy interactive ripples during early rain/rebound BEFORE the 3D plane even rises!
	ripple_sim.bind_liquid_material(liquid_mat)
	ripple_sim.bind_liquid_material(whitebox_mat)

	liquid_plane = MeshInstance3D.new()
	liquid_plane.name = "OceanicTarFluidPlane"
	var pm := PlaneMesh.new()
	pm.size = Vector2(18.0, 26.0)
	pm.subdivide_width = 140
	pm.subdivide_depth = 180
	liquid_plane.mesh = pm
	liquid_plane.position = Vector3(0.0, -0.06, -8.5)
	liquid_plane.material_override = liquid_mat
	liquid_plane.visible = false
	liquid_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(liquid_plane)

	splash_sys = SPLASH_SYS_SCRIPT.new()
	splash_sys.name = "TarViscoelasticSplashSystem"
	splash_sys.ripple_sim = ripple_sim
	add_child(splash_sys)


func _build_whitebox_walker() -> void:
	walker_root = Node3D.new()
	walker_root.name = "WhiteboxWalker"
	walker_root.position = Vector3(-0.35, 0.0, _walker_z)
	add_child(walker_root)

	var actor_mat := StandardMaterial3D.new()
	actor_mat.albedo_color = Color(0.90, 0.91, 0.93)
	actor_mat.roughness = 0.72

	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.19
	tm.height = 0.85
	torso.mesh = tm
	torso.position = Vector3(0.0, 1.25, 0.0)
	torso.material_override = actor_mat
	walker_root.add_child(torso)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.14
	hm.height = 0.28
	head.mesh = hm
	head.position = Vector3(0.0, 1.82, 0.0)
	head.material_override = actor_mat
	walker_root.add_child(head)

	walker_left_foot = Node3D.new()
	walker_left_foot.name = "LeftFoot"
	walker_left_foot.position = Vector3(-0.18, 0.05, 0.0)
	walker_root.add_child(walker_left_foot)

	var lboot := MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(0.14, 0.10, 0.28)
	lboot.mesh = lbm
	lboot.material_override = actor_mat
	walker_left_foot.add_child(lboot)

	walker_left_leg = MeshInstance3D.new()
	var llm := CylinderMesh.new()
	llm.top_radius = 0.065
	llm.bottom_radius = 0.052
	llm.height = 0.82
	walker_left_leg.mesh = llm
	walker_left_leg.position = Vector3(-0.18, 0.46, 0.0)
	walker_left_leg.material_override = actor_mat
	walker_root.add_child(walker_left_leg)

	walker_right_foot = Node3D.new()
	walker_right_foot.name = "RightFoot"
	walker_right_foot.position = Vector3(0.18, 0.05, 0.0)
	walker_root.add_child(walker_right_foot)

	var rboot := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(0.14, 0.10, 0.28)
	rboot.mesh = rbm
	rboot.material_override = actor_mat
	walker_right_foot.add_child(rboot)

	walker_right_leg = MeshInstance3D.new()
	var rlm := CylinderMesh.new()
	rlm.top_radius = 0.065
	rlm.bottom_radius = 0.052
	rlm.height = 0.82
	walker_right_leg.mesh = rlm
	walker_right_leg.position = Vector3(0.18, 0.46, 0.0)
	walker_right_leg.material_override = actor_mat
	walker_root.add_child(walker_right_leg)

	_prev_l_foot_pos = walker_left_foot.global_position
	_prev_r_foot_pos = walker_right_foot.global_position


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_label = Label.new()
	hud_label.position = Vector2(18, 14)
	hud_label.add_theme_font_size_override("font_size", 18)
	hud_label.add_theme_color_override("font_color", Color(0.94, 0.96, 0.98))
	hud_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.88))
	hud_label.add_theme_constant_override("shadow_offset_x", 1)
	hud_label.add_theme_constant_override("shadow_offset_y", 1)
	layer.add_child(hud_label)


func _process(delta: float) -> void:
	if auto_advance:
		sim_time = minf(sim_time + delta, TOTAL_SHOWCASE_SEC)
	_update_showcase(delta)


func _update_showcase(delta: float) -> void:
	var t := sim_time
	var tau := clampf(t / TOTAL_SHOWCASE_SEC, 0.0, 1.0)

	# ── 1. Unified "One-Flow" Progress & Seamless Transition Curves ──
	# cycle_progress drives whitebox_tar_surface.gdshader from Stage 1 (crevices + high spots) -> Stage 2 (flowing tar film) -> Stage 3 (full floor prep)
	var cycle_prog := clampf(smoothstep(0.4, 21.5, t), 0.0, 1.0)
	var seep_strength := smoothstep(0.5, 16.0, t)
	var decal_alpha := smoothstep(0.4, 4.0, t) * (1.0 - smoothstep(8.0, 15.0, t))
	var suspended_ratio := smoothstep(0.8, 4.5, t)

	# Early ripples on the thin wet ground film start at t = 2.8s (well before the 3D fluid plane appears!)
	var early_ripple_str := smoothstep(2.8, 9.5, t)

	# Black tar rain & early ground-rebounding polymer splashes
	var rain_ratio := smoothstep(4.2, 10.5, t)
	var rebound_rate := 0.0
	if t >= 3.2 and t < 8.5:
		rebound_rate = lerpf(2.5, 6.5, smoothstep(3.2, 8.5, t))
	elif t >= 8.5 and t < 27.0:
		rebound_rate = lerpf(6.5, 12.5, smoothstep(8.5, 16.0, t))
	elif t >= 27.0:
		rebound_rate = 7.5

	# Seamless 3D Fluid Plane Takeover (Stage 2 -> Stage 3):
	# By t = 15.5s, the floor & crevices are already blackened by the flowing tar film.
	# Now the 3D fluid plane fades in gently with heightmap emergence + Reversed-Z depth-fade oil edges!
	var plane_op := smoothstep(15.2, 20.0, t)
	var emergence := smoothstep(15.5, 22.5, t)

	# Slower, weighty water-level rise -> smooth C2 acceleration into oceanic flood:
	#   15.2s..27.0s : very slow, steady rise (0.008m -> 0.15m) while walker steps & stretches BOAS filaments
	#   27.0s..40.0s : smooth C2 acceleration into ocean-like black tar flood (0.15m -> 1.10m)
	var tar_h := 0.008
	if t < 15.2:
		tar_h = 0.008
	elif t < 27.0:
		var slow_u := (t - 15.2) / 11.8
		tar_h = lerpf(0.008, 0.15, slow_u * slow_u * (3.0 - 2.0 * slow_u))
	else:
		var surge_u := clampf((t - 27.0) / 13.0, 0.0, 1.0)
		var surge_curve := pow(surge_u, 2.0)
		tar_h = lerpf(0.15, 1.10, surge_curve)

	_tar_height = tar_h
	var effective_wall_h := tar_h if plane_op > 0.35 else -0.05
	_tar_max_height = maxf(_tar_max_height, effective_wall_h)

	# 6-layer non-repeating ocean swell builds gently after fluid plane takes over, surging in Phase 4
	_ocean_swell = lerpf(0.0, 0.10, smoothstep(18.5, 27.0, t)) + lerpf(0.0, 1.05, pow(clampf((t - 27.0) / 11.5, 0.0, 1.0), 1.55))

	# ── 2. Ambient Dimming & Irregular Light Flicker ──
	var env_dim := lerpf(0.76, 0.22, smoothstep(1.8, 34.0, t))
	env_res.ambient_light_energy = env_dim
	env_res.fog_density = lerpf(0.006, 0.032, smoothstep(2.5, 38.0, t))

	var flicker_amt := smoothstep(2.0, 7.5, t) * 0.72
	var avg_flicker := 1.0
	for i in range(light_nodes.size()):
		var f_wave := sin(t * (13.5 + float(i) * 2.9)) * cos(t * (5.3 + float(i) * 1.4))
		var stutter := 1.0 if f_wave > -0.35 else 0.18
		var f_mul := lerpf(1.0, clampf(0.55 + 0.45 * f_wave, 0.15, 1.12) * stutter, flicker_amt)
		if t > 28.5 and i >= 3:
			f_mul *= lerpf(1.0, 0.32, smoothstep(28.5, 36.0, t))
		light_nodes[i].light_energy = light_base_energies[i] * f_mul
		light_bar_mats[i].emission_energy_multiplier = 3.4 * f_mul
		if i == 1:
			avg_flicker = f_mul

	# ── 3. Push Shader Uniforms & Particles ──
	RenderingServer.global_shader_parameter_set(&"tar_progress", tau)
	RenderingServer.global_shader_parameter_set(&"tar_seep_strength", seep_strength)
	RenderingServer.global_shader_parameter_set(&"tar_height", effective_wall_h)

	whitebox_mat.set_shader_parameter(&"cycle_progress", cycle_prog)
	whitebox_mat.set_shader_parameter(&"dry_progress", 0.0)
	whitebox_mat.set_shader_parameter(&"early_rain_ripple_strength", early_ripple_str)
	whitebox_mat.set_shader_parameter(&"flicker_intensity", avg_flicker)
	whitebox_mat.set_shader_parameter(&"tar_height", effective_wall_h)
	whitebox_mat.set_shader_parameter(&"tar_max_height", _tar_max_height)
	whitebox_mat.set_shader_parameter(&"seep_strength", seep_strength * 0.75)

	seep_mat.set_shader_parameter(&"band_opacity", decal_alpha * 0.50)

	liquid_plane.visible = plane_op > 0.005
	liquid_plane.position.y = _tar_height
	liquid_mat.set_shader_parameter(&"plane_opacity", plane_op)
	liquid_mat.set_shader_parameter(&"emergence_blend", emergence)
	liquid_mat.set_shader_parameter(&"depth_fade_distance", 0.14)
	liquid_mat.set_shader_parameter(&"rain_ripple_strength", lerpf(0.25, 0.65, rain_ratio))
	liquid_mat.set_shader_parameter(&"ocean_swell_strength", _ocean_swell)
	liquid_mat.set_shader_parameter(&"wave_amplitude", lerpf(0.008, 0.040, clampf(_ocean_swell, 0.0, 1.0)))
	liquid_mat.set_shader_parameter(&"flicker_intensity", avg_flicker)

	splash_sys.set_flicker_intensity(avg_flicker)
	splash_sys.set_suspended_particles(suspended_ratio > 0.02, suspended_ratio)
	splash_sys.set_rain(rain_ratio > 0.02, rain_ratio)

	# ── 4. Early & Mid-Phase Ground-Rebounding Polymer Splashes (Worthington Jets + Kaye Arcs) ──
	if rebound_rate > 0.0 and delta > 0.0:
		_rebound_timer += delta * rebound_rate
		while _rebound_timer >= 1.0:
			_rebound_timer -= 1.0
			var rx := _rng.randf_range(-4.5, 4.2)
			var rz := _rng.randf_range(-13.5, -2.5)
			var base_surface_y := maxf(0.01, _tar_height) if plane_op > 0.1 else 0.01
			var sy := RIPPLE_SIM_SCRIPT.sample_gerstner_height(Vector2(rx, rz), base_surface_y, _ocean_swell, t)
			var intensity := _rng.randf_range(0.70, 1.35)
			splash_sys.spawn_polymer_rebound(Vector3(rx, sy, rz), intensity)

	# ── 5. Whitebox Walker Stepping Through Tar (Phase 3 Close-Up Stringy Footsteps!) ──
	_update_walker_and_footsteps(delta, t)

	# ── 6. Choreographed Showcase Camera ──
	_update_showcase_camera(t)

	# ── 7. HUD Status ──
	var phase_name := "STAGE 1: FLOW-MAP PRECURSOR (Crevice Seepage + High-Step Droplets + Early Ground Ripples)"
	if t >= 27.0:
		phase_name = "STAGE 4: OCEANIC BLACK TAR FLOOD (6-Layer Non-Repeating Gerstner + Triplanar Wall Wetting)"
	elif t >= 17.5:
		phase_name = "STAGE 3: SEAMLESS 3D LIQUID EMERGENCE (Depth-Fade Oil Edge + Slow Rise + BOAS Footsteps)"
	elif t >= 8.0:
		phase_name = "STAGE 2: BLACK TAR RAIN + FLOWING FILM ADVECTION + REBOUNDING POLYMER JETS"
	hud_label.text = "%s\nT = %.1fs / %.0fs  |  FLOW PROG = %d%%  |  3D PLANE = %d%%  |  TAR HEIGHT = %.2fm  |  SWELL = %.2f" % [
		phase_name, t, TOTAL_SHOWCASE_SEC, int(cycle_prog * 100.0), int(plane_op * 100.0), maxf(0.0, _tar_height), _ocean_swell
	]


func _update_walker_and_footsteps(delta: float, t: float) -> void:
	var walking := t >= 17.8 and t <= 28.5
	if walking and delta > 0.0:
		var walk_speed := 0.80 if t < 26.5 else 0.45
		_walker_z -= walk_speed * delta
		_walk_phase += delta * 4.2
	walker_root.position = Vector3(-0.35, 0.0, _walker_z)

	var l_cycle := sin(_walk_phase)
	var r_cycle := sin(_walk_phase + PI)
	var l_lift := maxf(0.0, l_cycle) * 0.46 if walking else 0.0
	var r_lift := maxf(0.0, r_cycle) * 0.46 if walking else 0.0
	var l_stride := cos(_walk_phase) * 0.32 if walking else 0.0
	var r_stride := cos(_walk_phase + PI) * 0.32 if walking else 0.0

	walker_left_foot.position = Vector3(-0.18, 0.05 + l_lift, l_stride)
	walker_right_foot.position = Vector3(0.18, 0.05 + r_lift, r_stride)
	walker_left_leg.position = Vector3(-0.18, 0.46 + l_lift * 0.55, l_stride * 0.55)
	walker_right_leg.position = Vector3(0.18, 0.46 + r_lift * 0.55, r_stride * 0.55)

	if delta > 0.0001 and _tar_height > 0.005:
		var l_pos := walker_left_foot.global_position
		var r_pos := walker_right_foot.global_position
		var l_vel := (l_pos - _prev_l_foot_pos) / delta
		var r_vel := (r_pos - _prev_r_foot_pos) / delta
		var sy_l := RIPPLE_SIM_SCRIPT.sample_gerstner_height(Vector2(l_pos.x, l_pos.z), _tar_height, _ocean_swell, t)
		var sy_r := RIPPLE_SIM_SCRIPT.sample_gerstner_height(Vector2(r_pos.x, r_pos.z), _tar_height, _ocean_swell, t)
		splash_sys.update_foot_interaction(&"left_foot", l_pos, sy_l, l_vel)
		splash_sys.update_foot_interaction(&"right_foot", r_pos, sy_r, r_vel)
		_prev_l_foot_pos = l_pos
		_prev_r_foot_pos = r_pos


func _update_showcase_camera(t: float) -> void:
	var cam_pos: Vector3
	var cam_target: Vector3

	if t < 8.0:
		# Stage 1: Wide sweep showing wall/pillar crevices wetting first, high steps on right getting sparse oil spots, and early ground ripples
		var u := smoothstep(0.0, 8.0, t)
		cam_pos = Vector3(lerpf(-1.6, 1.3, u), lerpf(2.1, 1.55, u), lerpf(1.4, -0.8, u))
		cam_target = Vector3(lerpf(0.8, 1.6, u), lerpf(1.2, 0.55, u), -8.2)
	elif t < 17.5:
		# Stage 2: Low-angle medium shot showing flowing tar film down steps/floor, black tar rain, live ground-film ripples & rebounding jets
		var u := smoothstep(8.0, 17.5, t)
		cam_pos = Vector3(lerpf(1.3, 2.2, u), lerpf(1.25, 0.95, u), lerpf(-0.8, -3.2, u))
		cam_target = Vector3(lerpf(1.4, 0.2, u), 0.35, lerpf(-7.8, -8.8, u))
	elif t < 27.0:
		# Stage 3: Close-up low tracking shot on walker feet stepping through slowly rising seamless tar with stringy BOAS filaments
		var wz := _walker_z
		cam_pos = Vector3(1.55, 0.72, wz + 1.65)
		cam_target = Vector3(-0.35, 0.34, wz - 0.15)
	else:
		# Stage 4: Dramatic pull-back & rise showcasing non-repeating oceanic black tar swells & triplanar wall/step wetting
		var u := smoothstep(27.0, 40.0, t)
		cam_pos = Vector3(lerpf(1.8, -2.1, u), lerpf(1.25, 2.45, u), lerpf(_walker_z + 2.5, 0.8, u))
		cam_target = Vector3(0.8, lerpf(0.45, 1.05, u), -9.2)

	camera.look_at_from_position(cam_pos, cam_target)
