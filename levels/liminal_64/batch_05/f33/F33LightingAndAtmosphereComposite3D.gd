@tool
class_name F33LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F33 · 玛丽金街被埋地下旧街 (S07-02, X:[0..20], Y:[-12..+4], Z:[0..36]) — 第 07/10 模块：光影色温与旧巷沉雾复合体。
## 严守 Forward+ 预算：投影主光严格 == 2 盏（斜巷石墙 2300K 主煤气壁灯 16m + 封顶石拱透气井栅 6500K 冷天光 20m），
## 无阴影店窗暖灯 5 盏（2300K, omni_range=4.5, 间距 ~8.5m），旧巷沉雾 Box FogVolume (9×7×28m, #8c8f94, density=0.20)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_GAS_2300K := Color(1.0, 0.72, 0.42)
const COLOR_GRATE_6500K := Color(0.78, 0.89, 1.0)
const COLOR_FOG_CLOSE := Color("#8c8f94")
const COLOR_COLD_SHADOW := Color("#222c3c")

const CLOSE_CENTER_XZ := Vector2(10.0, 18.0)

@export_enum("A_CanonicalBuriedClose", "B_PneumaticCellarOpenP2", "C_FloodedShopBridgeW3") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "assembly"

func rebuild() -> void:
	_clear_children()
	_build_key_spot_lights()
	_build_shop_window_lamps()
	_build_close_settling_fog_volume()
	_build_reflection_probes()
	_build_local_world_environment()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var sconce_energy: float = 2.4
	var grate_energy: float = 1.3
	var grate_color: Color = COLOR_GRATE_6500K

	match variant_mode:
		1: # B_PneumaticCellarOpenP2: 气动地窖开启，巷道略亮通透
			sconce_energy = 2.7
			grate_energy = 1.5
			grate_color = Color(0.82, 0.91, 1.0)
		2: # C_FloodedShopBridgeW3: 积水商铺桥，水面微反、主光略沉
			sconce_energy = 2.2
			grate_energy = 1.1
			grate_color = Color(0.72, 0.85, 0.96)

	# 投影主光 1/2：斜巷石墙主煤气壁灯 SpotLight3D (2300K 暖琥珀, 位于 (8.5, -2.5, 16.0), range=16m, energy=2.4, shadow=true)
	var sconce_key := SpotLight3D.new()
	sconce_key.name = "CloseWallGasSconceKey"
	sconce_key.position = Vector3(8.5, -2.5, 16.0)
	sconce_key.rotation_degrees = Vector3(-42.0, -18.0, 0.0)
	sconce_key.light_color = COLOR_GAS_2300K
	sconce_key.light_energy = sconce_energy
	sconce_key.spot_range = 16.0
	sconce_key.spot_angle = 54.0
	sconce_key.spot_attenuation = 0.92
	sconce_key.shadow_enabled = true
	sconce_key.shadow_bias = 0.06
	sconce_key.shadow_blur = 1.15
	key_group.add_child(sconce_key)

	# 投影主光 2/2：封顶石拱透气井栅冷天光 SpotLight3D (6500K 冷青, 位于 (10.0, 2.6, 22.0), range=20m, energy=1.3, shadow=true)
	var grate_key := SpotLight3D.new()
	grate_key.name = "VaultGrateSkylightKey"
	grate_key.position = Vector3(10.0, 2.6, 22.0)
	grate_key.rotation_degrees = Vector3(-86.0, 12.0, 0.0)
	grate_key.light_color = grate_color
	grate_key.light_energy = grate_energy
	grate_key.spot_range = 20.0
	grate_key.spot_angle = 42.0
	grate_key.spot_attenuation = 0.88
	grate_key.shadow_enabled = true
	grate_key.shadow_bias = 0.06
	grate_key.shadow_blur = 1.25
	key_group.add_child(grate_key)

func _build_shop_window_lamps() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "ShopWindowFillLights"
	add_child(fill_group)

	var lamp_energy: float = 1.45
	match variant_mode:
		1:
			lamp_energy = 1.6
		2:
			lamp_energy = 1.3

	# 5 盏无阴影店窗暖灯 OmniLight3D (2300K, omni_range=4.5, shadow_enabled=false, 沿暗街两侧间距 ~8.5m)
	var specs: Array[Dictionary] = [
		{"name": "ShopWindow_W_01", "pos": Vector3(6.8, -1.2, 5.0)},
		{"name": "ShopWindow_E_02", "pos": Vector3(13.2, -3.2, 13.5)},
		{"name": "ShopWindow_W_03", "pos": Vector3(6.8, -5.2, 22.0)},
		{"name": "ShopWindow_E_04", "pos": Vector3(13.2, -7.2, 30.5)},
		{"name": "ShopWindow_Cellar_05", "pos": Vector3(10.0, -9.4, 26.0)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_GAS_2300K
		omni.light_energy = lamp_energy
		omni.omni_range = 4.5
		omni.omni_attenuation = 1.15
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_close_settling_fog_volume() -> void:
	var fog_density: float = 0.20
	var fog_emission := Color(0.050, 0.054, 0.060)

	match variant_mode:
		1: # B_PneumaticCellarOpenP2
			fog_density = 0.16
			fog_emission = Color(0.042, 0.046, 0.052)
		2: # C_FloodedShopBridgeW3
			fog_density = 0.26
			fog_emission = Color(0.062, 0.070, 0.078)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_CLOSE
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_BuriedCloseMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(9.0, 7.0, 28.0)
	fog_vol.position = Vector3(CLOSE_CENTER_XZ.x, -5.5, CLOSE_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var upper_intensity: float = 0.90
	var lower_intensity: float = 0.86
	match variant_mode:
		1:
			upper_intensity = 0.95
			lower_intensity = 0.92
		2:
			upper_intensity = 0.85
			lower_intensity = 0.96

	# ReflectionProbe 1/2：上段被埋旧街与透气拱顶 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var upper_probe := ReflectionProbe.new()
	upper_probe.name = "ReflectionProbe_UpperBuriedClose"
	upper_probe.position = Vector3(CLOSE_CENTER_XZ.x, -1.0, CLOSE_CENTER_XZ.y)
	upper_probe.size = Vector3(20.0, 10.0, 36.0)
	upper_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	upper_probe.interior = true
	upper_probe.box_projection = true
	upper_probe.intensity = upper_intensity
	upper_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	upper_probe.ambient_color = COLOR_COLD_SHADOW
	upper_probe.ambient_color_energy = 0.44
	probe_group.add_child(upper_probe)

	# ReflectionProbe 2/2：下段地窖暗巷与商铺底廊 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var lower_probe := ReflectionProbe.new()
	lower_probe.name = "ReflectionProbe_LowerCellarLane"
	lower_probe.position = Vector3(CLOSE_CENTER_XZ.x, -8.5, CLOSE_CENTER_XZ.y)
	lower_probe.size = Vector3(20.0, 7.5, 36.0)
	lower_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lower_probe.interior = true
	lower_probe.box_projection = true
	lower_probe.intensity = lower_intensity
	lower_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	lower_probe.ambient_color = COLOR_COLD_SHADOW
	lower_probe.ambient_color_energy = 0.40
	probe_group.add_child(lower_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#10151e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_density = 0.025
	env.fog_height = -2.0
	env.fog_height_density = 0.18
	env.fog_light_color = COLOR_FOG_CLOSE
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.020 if variant_mode != 2 else 0.028
	env.volumetric_fog_albedo = COLOR_FOG_CLOSE

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F33"
	we.environment = env
	add_child(we)

func shadow_light_count() -> int:
	var count := 0
	var stack: Array = get_children()
	while not stack.is_empty():
		var n: Node = stack.pop_front()
		if n is Light3D and (n as Light3D).shadow_enabled:
			count += 1
		stack.append_array(n.get_children())
	return count

func reflection_probe_count() -> int:
	var count := 0
	var stack: Array = get_children()
	while not stack.is_empty():
		var n: Node = stack.pop_front()
		if n is ReflectionProbe:
			count += 1
		stack.append_array(n.get_children())
	return count
