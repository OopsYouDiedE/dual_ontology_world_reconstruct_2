class_name TestGlobalTarCycleLevel
extends Node3D

## 纯白模「6大地形黑焦油循环专项测试关」
## 中央：不动点庇护所 (TarExclusionVolume)
## A区：24m长直退缩熄灯廊道 | B区：斜坡/楼梯/三档高台 | C区：-1.2m低洼下沉坑
## D区：门框阈值与镂空栈道 | E区：二层挑空叠楼 | F区：动态拼装与非欧测试框

var tar_system: GlobalTarCycleRule
var whitebox_mat: ShaderMaterial
var tar_mat: ShaderMaterial
var silver_mat: ShaderMaterial
var tar_wall_mat: ShaderMaterial
var camera: Camera3D
var player_dummy: Node3D
var tar_plane: MeshInstance3D
var tar_door_wall: MeshInstance3D
var light_meshes: Array[MeshInstance3D] = []
var light_nodes: Array[OmniLight3D] = []
var droplet_particles: GPUParticles3D
var hud_label: Label

func _ready() -> void:
	_init_materials()
	_build_environment()
	_build_center_shelter()
	_build_zone_a_corridor()
	_build_zone_b_stairs_and_platforms()
	_build_zone_c_sunken_pit()
	_build_zone_d_threshold_and_grate()
	_build_zone_e_two_story_atrium()
	_build_zone_f_dynamic_bay()
	_build_tar_plane_and_particles()
	_build_tar_system()
	_build_minimal_debug_hud()

func _init_materials() -> void:
	whitebox_mat = ShaderMaterial.new()
	whitebox_mat.shader = load("res://gameplay/tar_cycle/shaders/whitebox_tar_surface.gdshader")
	tar_mat = ShaderMaterial.new()
	tar_mat.shader = load("res://gameplay/tar_cycle/shaders/tar_liquid_plane.gdshader")
	silver_mat = ShaderMaterial.new()
	silver_mat.shader = load("res://gameplay/tar_cycle/shaders/silver_halide_reflection.gdshader")

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.055, 0.065)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.25, 0.27)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	camera = Camera3D.new()
	camera.name = "TestCamera"
	camera.fov = 68.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.85, 1.35), Vector3(0.0, 1.05, -14.0))

func _add_whitebox(box_name: String, pos: Vector3, size: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = whitebox_mat
	add_child(mi)
	return mi

func _build_center_shelter() -> void:
	# 中央不动点庇护所 (4.6m x 3.6m x 4.6m)，北侧 (-Z) 留 2.4m 门洞直视 A 区主廊
	_add_whitebox("Shelter_Floor", Vector3(0.0, -0.1, 0.0), Vector3(4.6, 0.2, 4.6))
	_add_whitebox("Shelter_Ceiling", Vector3(0.0, 3.6, 0.0), Vector3(4.6, 0.2, 4.6))
	_add_whitebox("Shelter_Wall_L", Vector3(-2.3, 1.8, 0.0), Vector3(0.2, 3.6, 4.6))
	_add_whitebox("Shelter_Wall_R", Vector3(2.3, 1.8, 0.0), Vector3(0.2, 3.6, 4.6))
	_add_whitebox("Shelter_Wall_Back", Vector3(0.0, 1.8, 2.3), Vector3(4.6, 3.6, 0.2))
	# 门框左右门柱与门楣
	_add_whitebox("Shelter_DoorFrame_L", Vector3(-1.75, 1.8, -2.3), Vector3(1.1, 3.6, 0.24))
	_add_whitebox("Shelter_DoorFrame_R", Vector3(1.75, 1.8, -2.3), Vector3(1.1, 3.6, 0.24))
	_add_whitebox("Shelter_DoorLintel", Vector3(0.0, 3.15, -2.3), Vector3(2.4, 0.9, 0.24))

	# 庇护所内部常亮白光（不加入 tar_lights）
	var shelter_light := OmniLight3D.new()
	shelter_light.name = "ShelterConstantLight"
	shelter_light.position = Vector3(0.0, 3.1, 0.0)
	shelter_light.light_color = Color(0.95, 0.96, 0.98)
	shelter_light.light_energy = 2.6
	shelter_light.omni_range = 7.5
	add_child(shelter_light)

	var exclusion := TarExclusionVolume.new()
	exclusion.name = "PrimaryShelterExclusion"
	exclusion.position = Vector3(0.0, 1.8, 0.0)
	exclusion.box_size = Vector3(4.6, 3.6, 4.6)
	add_child(exclusion)

func _build_zone_a_corridor() -> void:
	# A区：24m 主轴长廊 + 6盏等距白模顶灯条
	_add_whitebox("ZoneA_Floor", Vector3(0.0, -0.1, -14.3), Vector3(18.0, 0.2, 24.0))
	_add_whitebox("ZoneA_Ceiling", Vector3(0.0, 4.2, -14.3), Vector3(18.0, 0.2, 24.0))
	_add_whitebox("ZoneA_EndWall", Vector3(0.0, 2.1, -26.3), Vector3(18.0, 4.4, 0.3))
	# 走廊两侧对称立柱，强化纵深与墙根黑焦油爬升可读性
	for i in range(6):
		var z := -4.5 - float(i) * 3.8
		_add_whitebox("ZoneA_Pillar_L_%d" % i, Vector3(-2.6, 2.0, z), Vector3(0.45, 4.2, 0.45))
		_add_whitebox("ZoneA_Pillar_R_%d" % i, Vector3(2.6, 2.0, z), Vector3(0.45, 4.2, 0.45))

		var light := OmniLight3D.new()
		light.name = "ZoneA_Light_%02d" % (i + 1)
		light.position = Vector3(0.0, 3.65, z)
		light.light_color = Color(0.92, 0.94, 0.98)
		light.light_energy = 2.2
		light.omni_range = 9.0
		light.add_to_group("tar_lights")
		add_child(light)
		light_nodes.append(light)

		# 实体灯管白模，直观呈现闪烁与熄灭
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.5, 0.08, 0.22)
		bar.mesh = bm
		bar.position = Vector3(0.0, 4.02, z)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.96, 0.98)
		mat.emission_enabled = true
		mat.emission = Color(0.92, 0.94, 0.98)
		mat.emission_energy_multiplier = 2.5
		bar.material_override = mat
		add_child(bar)
		light_meshes.append(bar)

func _build_zone_b_stairs_and_platforms() -> void:
	# B区（右侧）：斜坡、三档高台 (0.5m / 1.2m / 2.2m) 与可踩白模箱子
	_add_whitebox("ZoneB_Ramp", Vector3(4.5, 0.25, -6.5), Vector3(2.2, 0.18, 3.0), Vector3(14.0, 0.0, 0.0))
	_add_whitebox("ZoneB_Plat05", Vector3(5.2, 0.25, -9.5), Vector3(2.8, 0.5, 2.8))
	_add_whitebox("ZoneB_Plat12", Vector3(5.2, 0.60, -13.0), Vector3(2.8, 1.2, 2.8))
	_add_whitebox("ZoneB_Plat22", Vector3(5.2, 1.10, -16.8), Vector3(2.8, 2.2, 2.8))
	_add_whitebox("ZoneB_Crate", Vector3(1.4, 0.45, -7.2), Vector3(0.9, 0.9, 0.9))

func _build_zone_c_sunken_pit() -> void:
	# C区（左侧）：下沉阶梯框示意低洼区域
	_add_whitebox("ZoneC_PitRim_A", Vector3(-5.2, 0.15, -8.5), Vector3(3.2, 0.3, 0.25))
	_add_whitebox("ZoneC_PitRim_B", Vector3(-5.2, 0.15, -13.5), Vector3(3.2, 0.3, 0.25))

func _build_zone_d_threshold_and_grate() -> void:
	# D区：庇护所门前 0.12m 阈值台阶与窄缝门框
	_add_whitebox("ZoneD_Threshold", Vector3(0.0, 0.04, -2.35), Vector3(2.4, 0.08, 0.35))

func _build_zone_e_two_story_atrium() -> void:
	# E区：中远景二层挑空叠楼横桥
	_add_whitebox("ZoneE_UpperBridge", Vector3(0.0, 2.75, -16.5), Vector3(12.0, 0.25, 2.6))
	_add_whitebox("ZoneE_Rail", Vector3(0.0, 3.35, -15.3), Vector3(12.0, 0.9, 0.12))

func _build_zone_f_dynamic_bay() -> void:
	# F区：远端非欧/骨牌测试门框
	_add_whitebox("ZoneF_PortalFrame_L", Vector3(-1.3, 1.5, -22.0), Vector3(0.3, 3.0, 0.4))
	_add_whitebox("ZoneF_PortalFrame_R", Vector3(1.3, 1.5, -22.0), Vector3(0.3, 3.0, 0.4))
	_add_whitebox("ZoneF_PortalTop", Vector3(0.0, 3.0, -22.0), Vector3(2.9, 0.3, 0.4))

func _build_tar_plane_and_particles() -> void:
	tar_plane = MeshInstance3D.new()
	tar_plane.name = "GlobalTarLiquidPlane"
	var quad := PlaneMesh.new()
	quad.size = Vector2(40.0, 40.0)
	quad.subdivide_width = 96
	quad.subdivide_depth = 96
	tar_plane.mesh = quad
	tar_plane.position = Vector3(0.0, -0.08, -12.0)
	tar_plane.material_override = tar_mat
	add_child(tar_plane)

	# 庇护所门框外的垂直黑焦油截面墙（当液面高于地面时，直观展示被豁免盒切平的翻涌焦油壁）
	tar_door_wall = MeshInstance3D.new()
	tar_door_wall.name = "ShelterDoorTarCutoffWall"
	var wquad := PlaneMesh.new()
	wquad.size = Vector2(2.42, 1.0)
	wquad.subdivide_width = 16
	wquad.subdivide_depth = 16
	tar_door_wall.mesh = wquad
	tar_door_wall.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	tar_door_wall.position = Vector3(0.0, 0.5, -2.32)
	tar_door_wall.material_override = tar_mat
	tar_door_wall.visible = false
	add_child(tar_door_wall)

	# 空气沉降黑焦油拉丝/液滴粒子
	droplet_particles = GPUParticles3D.new()
	droplet_particles.name = "AirTarDroplets"
	droplet_particles.position = Vector3(0.0, 3.9, -11.0)
	droplet_particles.amount = 180
	droplet_particles.lifetime = 1.6
	droplet_particles.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(6.5, 0.1, 8.5)
	pm.direction = Vector3(0.0, -1.0, 0.0)
	pm.gravity = Vector3(0.0, -4.5, 0.0)
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.0
	droplet_particles.process_material = pm
	var drop_mesh := CapsuleMesh.new()
	drop_mesh.radius = 0.018
	drop_mesh.height = 0.38
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.01, 0.01, 0.012)
	drop_mat.roughness = 0.05
	drop_mat.metallic = 0.1
	drop_mat.clearcoat_enabled = true
	drop_mesh.material = drop_mat
	droplet_particles.draw_pass_1 = drop_mesh
	add_child(droplet_particles)

func _build_tar_system() -> void:
	player_dummy = Node3D.new()
	player_dummy.name = "PlayerDummy"
	player_dummy.position = Vector3(0.0, 0.0, -6.2)
	add_child(player_dummy)

	tar_system = GlobalTarCycleRule.new()
	tar_system.name = "GlobalTarCycleRule"
	tar_system.standalone_process = true
	tar_system.whitebox_surface_material = whitebox_mat
	tar_system.tar_liquid_material = tar_mat
	tar_system.silver_halide_material = silver_mat
	tar_system.player_node = player_dummy
	tar_system.tar_plane_node = tar_plane
	tar_system.droplet_particles = droplet_particles
	add_child(tar_system)

func _build_minimal_debug_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_label = Label.new()
	hud_label.position = Vector2(18, 14)
	hud_label.add_theme_font_size_override("font_size", 18)
	hud_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.97))
	hud_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	hud_label.add_theme_constant_override("shadow_offset_x", 1)
	hud_label.add_theme_constant_override("shadow_offset_y", 1)
	layer.add_child(hud_label)

func sync_visuals() -> void:
	if tar_system == null:
		return
	for i in range(light_nodes.size()):
		var e := light_nodes[i].light_energy
		var mat := light_meshes[i].material_override as StandardMaterial3D
		if mat != null:
			mat.emission_energy_multiplier = e * 1.15
			mat.albedo_color = Color(0.95, 0.96, 0.98) if e > 0.05 else Color(0.16, 0.16, 0.17)

	# 同步门框黑焦油截断壁高度
	var h := tar_system.current_tar_height
	if h > 0.04:
		tar_door_wall.visible = true
		tar_door_wall.scale = Vector3(1.0, 1.0, h)
		tar_door_wall.position.y = h * 0.5
	else:
		tar_door_wall.visible = false

	if hud_label != null:
		var mins := int(tar_system.elapsed_sec) / 60
		var secs := int(tar_system.elapsed_sec) % 60
		var mode_str := "MODE_B (60s False Calm + 30s Surge)" if tar_system.active_mode == TarCycleConfig.TarMode.MODE_B_FALSE_CALM else "MODE_A (Continuous)"
		var p := tar_system.config.get_endgame_progress(tar_system.elapsed_sec) * 100.0
		hud_label.text = "TIME %02d:%02d / 20:00  |  ENDGAME %04.1f%%  |  TAR %.2fm  |  %s" % [mins, secs, p, maxf(0.0, h), mode_str]

func _process(_delta: float) -> void:
	sync_visuals()
