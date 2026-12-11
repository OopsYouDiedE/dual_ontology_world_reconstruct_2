class_name TarDynamicTopologyTestLevel
extends Node3D

## 复杂多高低差地形 + 动态拓扑拼图关卡黑焦油专项渲染测试场景（Godot 4.8 Forward+ v3 重建版，总长 36.0s）
## - 256×256 高分辨率脏矩形动态场贴图（~7cm/texel + 3×3 高斯平滑滤波）
## - 四态严格物理分离：干燥哑光白模 / 小雨潮湿零波纹 / 三朝向差异化流体（水平池/斜坡下坡细流/垂直垂流挂丝） / 厚积水与倾泻全部使用 3D 流体网格建模
## - Part 1 [0.0s - 9.5s] : 256×256 场贴图 + 小雨潮湿（零假波纹）+ 左侧斜坡下坡细流 + 主池 3D 流体波纹
## - Part 2 [9.5s - 18.5s]: 倾斜拼图平台 —— 顶面真实 3D 流体池随倾斜滑向底边并汇入 3D 弧形带厚度瀑布，露出顺坡粘稠细流与薄湿油膜
## - Part 3 [18.5s - 27.5s]: 机关非洪水期入水与升起 —— 100% 全黑出水 + 根部 3D 半月板裙边 + 纯净从上到下梯度滴落（零中段白带）+ 底缘拉丝回弹
## - Part 4 [27.5s - 36.0s]: 可移动可破堤凹陷水池 —— 惯性 3D 晃荡 -> 3D 弧形厚瀑布破堤泄洪 -> 内壁与池底保留鲜明深炭黑历史最高水位挂泥线

const WHITEBOX_SHADER := preload("res://gameplay/tar_cycle/shaders/whitebox_tar_surface.gdshader")
const LIQUID_SHADER := preload("res://gameplay/tar_cycle/shaders/tar_liquid_plane.gdshader")
const RIPPLE_SIM_SCRIPT := preload("res://gameplay/tar_cycle/TarFluidRippleSim.gd")
const SPLASH_SYS_SCRIPT := preload("res://gameplay/tar_cycle/TarViscoelasticSplashSystem.gd")
const FIELD_MAP_SCRIPT := preload("res://gameplay/tar_cycle/TarDynamicFieldMap.gd")
const DYNAMIC_PLATFORM_SCRIPT := preload("res://gameplay/tar_cycle/TarDynamicPlatformController.gd")
const DYNAMIC_BASIN_SCRIPT := preload("res://gameplay/tar_cycle/TarDynamicBasinSloshController.gd")

const TOTAL_TEST_SEC := 36.0
const HALL_BOUNDS_MIN := Vector2(-9.0, -18.0)
const HALL_BOUNDS_MAX := Vector2(9.0, 4.0)
const BASE_POOL_HEIGHT := 0.36
const FIELD_MAP_RES := 256

var sim_time: float = 0.0
var auto_advance: bool = true

var world_env: WorldEnvironment
var env_res: Environment
var camera: Camera3D
var hud_label: Label

var static_whitebox_mat: ShaderMaterial
var liquid_mat: ShaderMaterial
var hall_root: Node3D
var liquid_plane: MeshInstance3D
var ripple_sim: Node
var splash_sys: Node3D
var dynamic_field_map: RefCounted

var light_nodes: Array[OmniLight3D] = []
var light_base_energies: Array[float] = []
var light_bar_mats: Array[StandardMaterial3D] = []

var tilt_platform_node: Node3D
var tilt_controller: Node3D

var elev_mechanism_node: Node3D
var elev_controller: Node3D

var basin_room: Node3D

var _rebound_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20261212
	_init_globals()
	_init_materials()
	_build_environment_and_camera()
	_build_complex_whitebox_terrain()
	_bake_static_flow_map()
	_build_fluid_sim_and_pool()
	_build_dynamic_topology_actors()
	_build_hud()
	_update_test(0.0)


func _init_globals() -> void:
	RenderingServer.global_shader_parameter_set(&"tar_progress", 0.45)
	RenderingServer.global_shader_parameter_set(&"tar_seep_strength", 0.55)
	RenderingServer.global_shader_parameter_set(&"tar_height", BASE_POOL_HEIGHT)
	RenderingServer.global_shader_parameter_set(&"tar_false_calm", 0.0)
	RenderingServer.global_shader_parameter_set(&"tar_exclusion_min", Vector3(-9999, -9999, -9999))
	RenderingServer.global_shader_parameter_set(&"tar_exclusion_max", Vector3(-9998, -9998, -9998))


func _init_materials() -> void:
	static_whitebox_mat = ShaderMaterial.new()
	static_whitebox_mat.shader = WHITEBOX_SHADER
	static_whitebox_mat.set_shader_parameter(&"whitebox_albedo", Color(0.80, 0.81, 0.83))
	static_whitebox_mat.set_shader_parameter(&"whitebox_roughness", 0.86)
	static_whitebox_mat.set_shader_parameter(&"exclusion_min", Vector3(-9999, -9999, -9999))
	static_whitebox_mat.set_shader_parameter(&"exclusion_max", Vector3(-9998, -9998, -9998))
	static_whitebox_mat.set_shader_parameter(&"cycle_progress", 0.25)
	static_whitebox_mat.set_shader_parameter(&"dry_progress", 0.0)
	static_whitebox_mat.set_shader_parameter(&"early_rain_ripple_strength", 0.0)

	liquid_mat = ShaderMaterial.new()
	liquid_mat.shader = LIQUID_SHADER
	liquid_mat.set_shader_parameter(&"use_global_exclusion", false)
	liquid_mat.set_shader_parameter(&"exclusion_min", Vector3(-9999, -9999, -9999))
	liquid_mat.set_shader_parameter(&"exclusion_max", Vector3(-9998, -9998, -9998))
	liquid_mat.set_shader_parameter(&"wave_amplitude", 0.014)
	liquid_mat.set_shader_parameter(&"ocean_swell_strength", 0.16)
	liquid_mat.set_shader_parameter(&"iridescence_strength", 0.085)
	liquid_mat.set_shader_parameter(&"rim_emission_strength", 0.032)
	liquid_mat.set_shader_parameter(&"use_depth_meniscus", true)
	liquid_mat.set_shader_parameter(&"depth_fade_distance", 0.15)
	liquid_mat.set_shader_parameter(&"emergence_blend", 1.0)
	liquid_mat.set_shader_parameter(&"plane_opacity", 1.0)
	liquid_mat.set_shader_parameter(&"rain_ripple_strength", 0.34)


func _build_environment_and_camera() -> void:
	env_res = Environment.new()
	env_res.background_mode = Environment.BG_COLOR
	env_res.background_color = Color(0.11, 0.12, 0.14)
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_color = Color(0.45, 0.47, 0.51)
	env_res.ambient_light_energy = 0.62
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.ssr_enabled = true
	env_res.ssr_max_steps = 48
	env_res.ssr_fade_in = 0.12
	env_res.ssr_fade_out = 1.6
	env_res.ssao_enabled = true
	env_res.fog_enabled = true
	env_res.fog_light_color = Color(0.09, 0.10, 0.12)
	env_res.fog_density = 0.010

	world_env = WorldEnvironment.new()
	world_env.environment = env_res
	add_child(world_env)

	var probe := ReflectionProbe.new()
	probe.name = "TopologyHallReflectionProbe"
	probe.position = Vector3(0.0, 2.5, -7.0)
	probe.size = Vector3(22.0, 9.0, 26.0)
	probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
	probe.intensity = 0.40
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	add_child(probe)

	camera = Camera3D.new()
	camera.name = "TopologyCamera"
	camera.fov = 56.0
	camera.near = 0.05
	camera.far = 90.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 3.2, 2.2), Vector3(0.0, 0.8, -7.5))


func _add_static_box(box_name: String, pos: Vector3, size: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = static_whitebox_mat
	hall_root.add_child(mi)
	return mi


func _build_complex_whitebox_terrain() -> void:
	hall_root = Node3D.new()
	hall_root.name = "ComplexTerrainGeometry"
	add_child(hall_root)

	_add_static_box("Floor_Main", Vector3(0.0, -0.15, -7.0), Vector3(18.0, 0.3, 22.0))
	var ceil_mi := _add_static_box("Ceiling_Main", Vector3(0.0, 5.45, -7.0), Vector3(18.0, 0.3, 22.0))
	var ceil_mat := StandardMaterial3D.new()
	ceil_mat.albedo_color = Color(0.56, 0.58, 0.62)
	ceil_mat.roughness = 0.92
	ceil_mi.material_override = ceil_mat

	_add_static_box("Wall_L", Vector3(-9.0, 2.65, -7.0), Vector3(0.3, 5.6, 22.0))
	_add_static_box("Wall_R", Vector3(9.0, 2.65, -7.0), Vector3(0.3, 5.6, 22.0))
	_add_static_box("Wall_Back", Vector3(0.0, 2.65, -18.0), Vector3(18.0, 5.6, 0.3))
	_add_static_box("Wall_Front", Vector3(0.0, 2.65, 4.0), Vector3(18.0, 5.6, 0.3))

	# Left 14-degree sloped ramp + mezzanine terrace (showcases anisotropic downhill rivulets!)
	_add_static_box("LeftRamp_Slope", Vector3(-6.2, 0.62, -5.5), Vector3(3.0, 0.25, 5.2), Vector3(-14.0, 0.0, 0.0))
	_add_static_box("LeftMezzanine_High", Vector3(-6.2, 0.64, -10.4), Vector3(3.6, 1.28, 4.8))

	# Right multi-tier stepped terrace (showcases crisp dampness without fake ripples!)
	_add_static_box("RightStep_1", Vector3(6.2, 0.20, -4.0), Vector3(3.4, 0.40, 2.4))
	_add_static_box("RightStep_2", Vector3(6.2, 0.46, -6.6), Vector3(3.4, 0.92, 2.4))
	_add_static_box("RightStep_3", Vector3(6.2, 0.78, -9.6), Vector3(3.4, 1.56, 3.2))

	# Back elevated ledge supporting the movable/breachable recessed tar basin room
	_add_static_box("BackBasinLedge", Vector3(0.0, 0.72, -13.4), Vector3(9.6, 1.44, 4.6))

	# Rhythmic columns & overhead lights
	for i: int in range(4):
		var z: float = -2.5 - float(i) * 4.0
		_add_static_box("Pillar_L_%d" % i, Vector3(-4.2, 2.65, z), Vector3(0.55, 5.3, 0.55))
		_add_static_box("Pillar_R_%d" % i, Vector3(4.2, 2.65, z), Vector3(0.55, 5.3, 0.55))

		var light := OmniLight3D.new()
		light.name = "HallLight_%d" % i
		light.position = Vector3(0.0, 4.85, z)
		light.light_color = Color(0.95, 0.97, 1.0)
		light.light_energy = 3.2
		light.omni_range = 14.5
		light.shadow_enabled = (i <= 2)
		add_child(light)
		light_nodes.append(light)
		light_base_energies.append(3.2)

		var bar := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(2.4, 0.10, 0.28)
		bar.mesh = bmesh
		bar.position = Vector3(0.0, 5.20, z)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.98, 0.99, 1.0)
		bmat.emission_enabled = true
		bmat.emission = Color(0.94, 0.97, 1.0)
		bmat.emission_energy_multiplier = 3.4
		bar.material_override = bmat
		add_child(bar)
		light_bar_mats.append(bmat)


func _bake_static_flow_map() -> void:
	# Initialize high-res 256x256 dynamic dirty-rect Thickness + Flow + SurfaceHeight field map!
	dynamic_field_map = FIELD_MAP_SCRIPT.new()
	var field_tex: ImageTexture = dynamic_field_map.initialize(HALL_BOUNDS_MIN, HALL_BOUNDS_MAX, FIELD_MAP_RES, 4.8, -0.5)
	dynamic_field_map.register_static_meshes(hall_root)

	static_whitebox_mat.set_shader_parameter(&"use_flow_map", true)
	static_whitebox_mat.set_shader_parameter(&"flow_wetness_map", field_tex)
	static_whitebox_mat.set_shader_parameter(&"flow_map_bounds", dynamic_field_map.get_bounds_vec4())
	print("DYNAMIC_FIELD_MAP_INIT res=%d init_ms=%.2f cells=%d" % [
		FIELD_MAP_RES, float(dynamic_field_map.last_update_ms), int(dynamic_field_map.last_dirty_cells)
	])


func _build_fluid_sim_and_pool() -> void:
	ripple_sim = RIPPLE_SIM_SCRIPT.new()
	ripple_sim.name = "TarFluidRippleSim"
	ripple_sim.sim_resolution = 384
	ripple_sim.world_size_m = 18.0
	ripple_sim.world_center_xz = Vector2(0.0, -7.0)
	ripple_sim.height_scale_m = 0.16
	add_child(ripple_sim)
	ripple_sim.bind_liquid_material(liquid_mat)
	ripple_sim.bind_liquid_material(static_whitebox_mat)

	liquid_plane = MeshInstance3D.new()
	liquid_plane.name = "MainTarPoolPlane"
	var pm := PlaneMesh.new()
	pm.size = Vector2(18.0, 22.0)
	pm.subdivide_width = 140
	pm.subdivide_depth = 160
	liquid_plane.mesh = pm
	liquid_plane.position = Vector3(0.0, BASE_POOL_HEIGHT, -7.0)
	liquid_plane.material_override = liquid_mat
	liquid_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(liquid_plane)

	splash_sys = SPLASH_SYS_SCRIPT.new()
	splash_sys.name = "TarViscoelasticSplashSystem"
	splash_sys.ripple_sim = ripple_sim
	add_child(splash_sys)


func _build_dynamic_topology_actors() -> void:
	# 1. Tilting / Rotating Puzzle Platform (Center-Left, topped with a TRUE 3D Fluid Pool Mesh!)
	tilt_platform_node = Node3D.new()
	tilt_platform_node.name = "TiltingPuzzlePlatform"
	tilt_platform_node.position = Vector3(-1.75, 1.65, -6.2)
	add_child(tilt_platform_node)

	var tilt_mesh := MeshInstance3D.new()
	tilt_mesh.name = "TiltingSlabMesh"
	tilt_mesh.mesh = DYNAMIC_PLATFORM_SCRIPT.build_vertex_colored_box(Vector3(2.4, 0.30, 2.2), 0.28)
	var tilt_mat := ShaderMaterial.new()
	tilt_mat.shader = WHITEBOX_SHADER
	tilt_mat.set_shader_parameter(&"whitebox_albedo", Color(0.84, 0.85, 0.87))
	tilt_mat.set_shader_parameter(&"whitebox_roughness", 0.84)
	tilt_mat.set_shader_parameter(&"seep_strength", 0.25)
	tilt_mat.set_shader_parameter(&"exclusion_min", Vector3(-9999, -9999, -9999))
	tilt_mat.set_shader_parameter(&"exclusion_max", Vector3(-9998, -9998, -9998))
	tilt_mesh.material_override = tilt_mat
	tilt_platform_node.add_child(tilt_mesh)

	tilt_controller = DYNAMIC_PLATFORM_SCRIPT.new()
	tilt_controller.name = "TiltPlatformTarController"
	tilt_controller.target_platform = tilt_platform_node
	tilt_controller.platform_mesh_instance = tilt_mesh
	tilt_controller.ripple_sim = ripple_sim
	tilt_controller.splash_system = splash_sys
	tilt_controller.retain_top_puddle = true
	tilt_controller.current_puddle = 1.0
	tilt_controller.drain_rate = 0.44
	tilt_controller.residual_dry_rate = 0.16
	tilt_controller.global_tar_height = BASE_POOL_HEIGHT
	tilt_controller.floor_fallback_y = BASE_POOL_HEIGHT
	add_child(tilt_controller)

	# 2. Elevating / Sinking Puzzle Mechanism (Center-Right, starts SAFELY SUBMERGED 14.5cm below tar surface!)
	elev_mechanism_node = Node3D.new()
	elev_mechanism_node.name = "ElevatingPuzzleMechanism"
	elev_mechanism_node.position = Vector3(1.85, -0.46, -6.4)
	add_child(elev_mechanism_node)

	var elev_mesh := MeshInstance3D.new()
	elev_mesh.name = "ElevatingBlockMesh"
	elev_mesh.mesh = DYNAMIC_PLATFORM_SCRIPT.build_vertex_colored_box(Vector3(1.7, 1.35, 1.7), 0.24)
	var elev_mat := ShaderMaterial.new()
	elev_mat.shader = WHITEBOX_SHADER
	elev_mat.set_shader_parameter(&"whitebox_albedo", Color(0.85, 0.86, 0.88))
	elev_mat.set_shader_parameter(&"whitebox_roughness", 0.84)
	elev_mat.set_shader_parameter(&"seep_strength", 0.0)
	elev_mat.set_shader_parameter(&"exclusion_min", Vector3(-9999, -9999, -9999))
	elev_mat.set_shader_parameter(&"exclusion_max", Vector3(-9998, -9998, -9998))
	elev_mesh.material_override = elev_mat
	elev_mechanism_node.add_child(elev_mesh)

	elev_controller = DYNAMIC_PLATFORM_SCRIPT.new()
	elev_controller.name = "ElevMechanismTarController"
	elev_controller.target_platform = elev_mechanism_node
	elev_controller.platform_mesh_instance = elev_mesh
	elev_controller.ripple_sim = ripple_sim
	elev_controller.splash_system = splash_sys
	elev_controller.current_puddle = 0.0
	elev_controller.retain_top_puddle = false
	elev_controller.dry_rate = 0.25
	elev_controller.filament_snap_height = 1.28
	elev_controller.filament_base_radius = 0.095
	elev_controller.global_tar_height = BASE_POOL_HEIGHT
	elev_controller.floor_fallback_y = BASE_POOL_HEIGHT
	add_child(elev_controller)
	elev_controller.force_submerged_wet_state()

	# 3. Movable & Breachable Recessed Tar Basin Room (Back elevated ledge at y = 1.44m)
	basin_room = DYNAMIC_BASIN_SCRIPT.new()
	basin_room.name = "MovableBreachableBasinRoom"
	basin_room.position = Vector3(-1.4, 1.44, -12.2)
	basin_room.basin_size = Vector3(3.4, 1.05, 3.0)
	basin_room.local_water_level = 0.78
	basin_room.min_water_level = 0.16
	basin_room.breach_drain_rate = 0.28
	basin_room.ripple_sim = ripple_sim
	basin_room.splash_system = splash_sys
	add_child(basin_room)
	basin_room.set_floor_landing_y(BASE_POOL_HEIGHT)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_label = Label.new()
	hud_label.position = Vector2(18, 14)
	hud_label.add_theme_font_size_override("font_size", 18)
	hud_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	hud_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	hud_label.add_theme_constant_override("shadow_offset_x", 1)
	hud_label.add_theme_constant_override("shadow_offset_y", 1)
	layer.add_child(hud_label)


func _process(delta: float) -> void:
	if auto_advance:
		sim_time = minf(sim_time + delta, TOTAL_TEST_SEC)
	_update_test(delta)


func _update_test(delta: float) -> void:
	var t: float = sim_time

	var avg_flicker: float = 1.0
	for i: int in range(light_nodes.size()):
		var fw: float = sin(t * (11.2 + float(i) * 2.5)) * cos(t * (4.7 + float(i) * 1.1))
		var fm: float = clampf(0.84 + 0.16 * fw, 0.55, 1.08)
		light_nodes[i].light_energy = light_base_energies[i] * fm
		light_bar_mats[i].emission_energy_multiplier = 3.4 * fm
		if i == 1:
			avg_flicker = fm

	# Part 1: Light-rain dampness (0..5.5s: ZERO ripples on damp whitebox, distinct ramp rivulets!) -> heavier accumulation (5.5..9.5s)
	static_whitebox_mat.set_shader_parameter(&"tar_height", BASE_POOL_HEIGHT)
	static_whitebox_mat.set_shader_parameter(&"tar_max_height", BASE_POOL_HEIGHT + 0.14)
	static_whitebox_mat.set_shader_parameter(&"cycle_progress", clampf(lerpf(0.28, 0.78, smoothstep(0.0, 9.5, t)), 0.0, 1.0))
	static_whitebox_mat.set_shader_parameter(&"seep_strength", lerpf(0.26, 0.72, smoothstep(0.0, 9.5, t)))
	static_whitebox_mat.set_shader_parameter(&"early_rain_ripple_strength", smoothstep(6.0, 9.5, t) * 0.35)
	static_whitebox_mat.set_shader_parameter(&"flicker_intensity", avg_flicker)

	liquid_plane.position.y = BASE_POOL_HEIGHT
	liquid_mat.set_shader_parameter(&"flicker_intensity", avg_flicker)

	splash_sys.set_flicker_intensity(avg_flicker)
	splash_sys.set_suspended_particles(true, 0.45)
	splash_sys.set_rain(t >= 1.5, smoothstep(1.5, 7.0, t) * 0.45)

	if delta > 0.0 and t >= 2.2:
		_rebound_timer += delta * 2.6
		while _rebound_timer >= 1.0:
			_rebound_timer -= 1.0
			var rx: float = _rng.randf_range(-4.5, 4.5)
			var rz: float = _rng.randf_range(-10.5, -3.0)
			splash_sys.spawn_polymer_rebound(Vector3(rx, BASE_POOL_HEIGHT, rz), _rng.randf_range(0.55, 0.95))

	# Dynamic Actor 1: Tilting Puzzle Platform (Part 2: t = 9.5s..18.5s)
	var tilt_deg: float = 0.0
	var roll_deg: float = 0.0
	if t >= 9.5 and t < 18.5:
		var u: float = smoothstep(9.5, 16.0, t)
		tilt_deg = lerpf(0.0, 74.0, u)
		roll_deg = lerpf(0.0, 24.0, smoothstep(10.5, 15.5, t))
	elif t >= 18.5:
		tilt_deg = 74.0
		roll_deg = 24.0
	tilt_platform_node.rotation_degrees = Vector3(tilt_deg, 0.0, roll_deg)
	tilt_controller.set_flicker_intensity(avg_flicker)
	tilt_controller.step_controller(delta)

	# Dynamic Actor 2: Elevating / Sinking Mechanism (Part 3: starts safely submerged -> rises pitch-black -> organic top-down drying!)
	var elev_y: float = -0.46
	if t < 18.8:
		elev_y = -0.46
	elif t < 25.2:
		elev_y = lerpf(-0.46, 2.30, smoothstep(18.8, 25.2, t))
	else:
		elev_y = 2.30
	elev_mechanism_node.position.y = elev_y
	elev_controller.set_flicker_intensity(avg_flicker)
	elev_controller.step_controller(delta)

	# Dynamic Actor 3: Movable & Breachable Recessed Basin Room (Part 4: t = 27.5s..36.0s)
	var basin_x: float = -1.4
	var breach: float = 0.0
	if t >= 27.5 and t < 31.2:
		var u: float = smoothstep(27.5, 31.2, t)
		basin_x = lerpf(-1.4, 1.4, u)
	elif t >= 31.2:
		basin_x = 1.4
		breach = smoothstep(31.2, 33.2, t)
	basin_room.position.x = basin_x
	basin_room.set_breach_ratio(breach)
	basin_room.set_flicker_intensity(avg_flicker)
	basin_room.step_basin(delta)

	if dynamic_field_map != null:
		dynamic_field_map.register_or_update_dynamic_box(
			&"elev_mechanism",
			AABB(elev_mechanism_node.global_position - Vector3(0.85, 0.675, 0.85), Vector3(1.7, 1.35, 1.7)),
			true
		)
		dynamic_field_map.register_or_update_dynamic_box(
			&"basin_room",
			AABB(basin_room.global_position - Vector3(1.7, 0.0, 1.5), Vector3(3.4, 1.05, 3.0)),
			true
		)
		dynamic_field_map.flush_dirty_rects()

	_update_camera(t)

	var part_title := "PART 1: 256x256 DIRTY-RECT FIELD MAP (Damp = Zero Ripples | Slope Rivulets | 3D Pool)"
	if t >= 27.5:
		part_title = "PART 4: MOVABLE TAR BASIN (3D Slosh -> 3D Thick Breach Cascade -> Dark Tidemark Stain)"
	elif t >= 18.5:
		part_title = "PART 3: ELEVATING MECHANISM (Pitch-Black Emergence + Meniscus + Clean Top-Down Drying)"
	elif t >= 9.5:
		part_title = "PART 2: TILTING PLATFORM (3D Top Fluid Mesh -> 3D Thick Cascade -> Downhill Rivulets)"
	var d_cells: int = int(dynamic_field_map.last_dirty_cells) if dynamic_field_map != null else 0
	var d_ms: float = float(dynamic_field_map.last_update_ms) if dynamic_field_map != null else 0.0
	hud_label.text = "%s\nT = %.1fs / %.0fs  |  256x256 DIRTY = %d cells (%.2fms)  |  3D PUDDLE = %d%%  |  BREACH = %d%%" % [
		part_title, t, TOTAL_TEST_SEC, d_cells, d_ms, int(float(tilt_controller.get("current_puddle")) * 100.0), int(breach * 100.0)
	]


func _update_camera(t: float) -> void:
	var cam_pos: Vector3
	var cam_target: Vector3

	if t < 9.5:
		var u: float = smoothstep(0.0, 9.5, t)
		cam_pos = Vector3(lerpf(-1.2, 2.4, u), lerpf(3.2, 2.7, u), lerpf(1.4, -0.2, u))
		cam_target = Vector3(lerpf(-3.2, 2.6, u), 0.85, -7.2)
	elif t < 18.5:
		var u: float = smoothstep(9.5, 18.5, t)
		cam_pos = Vector3(lerpf(0.8, 0.4, u), lerpf(2.35, 1.75, u), lerpf(-2.0, -2.6, u))
		cam_target = Vector3(-1.75, lerpf(1.35, 1.05, u), -6.2)
	elif t < 27.5:
		var u: float = smoothstep(18.5, 27.5, t)
		cam_pos = Vector3(lerpf(-0.6, -0.2, u), lerpf(1.35, 2.15, u), lerpf(-2.4, -2.8, u))
		cam_target = Vector3(1.85, lerpf(0.65, 1.55, u), -6.4)
	else:
		var u: float = smoothstep(27.5, 36.0, t)
		cam_pos = Vector3(lerpf(-1.6, 0.4, u), lerpf(3.45, 2.75, u), lerpf(-7.5, -8.0, u))
		cam_target = Vector3(lerpf(-0.6, 1.2, u), lerpf(1.75, 1.15, u), -11.9)

	camera.look_at_from_position(cam_pos, cam_target)
