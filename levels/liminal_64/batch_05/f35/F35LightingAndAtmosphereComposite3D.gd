@tool
class_name F35LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F35 · 海崖嵌壁锡矿与海底矿道 (S08-09, X:[0..20], Y:[-16..+12], Z:[0..40]) — 第 07/10 模块：海崖寒月光与海浪盐雾复合体。
## 严守 Forward+ 预算：投影主光严格 == 2 盏（7300K 海崖寒月光 DirectionalLight3D 0.95 + 斜井入口 2350K SpotLight3D 18m），
## 无阴影矿壁电石灯 5 盏（2350K, omni_range=5.2, 间距 ~10m），海浪盐雾与巷道潮雾 Box FogVolume (26×9×34m, #8097ab, density=0.25)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true, SubViewport = 0) + 局部 WorldEnvironment。

const COLOR_MOON_7300K := Color(0.75, 0.85, 1.0)
const COLOR_CARBIDE_2350K := Color(1.0, 0.74, 0.46)
const COLOR_FOG_SEASPRAY := Color("#8097ab")
const COLOR_COLD_SHADOW := Color("#182a3e")

const MINE_CENTER_XZ := Vector2(10.0, 20.0)

@export_enum("A_CanonicalCliffTinMine", "B_FullPumpDrainP3W0", "C_PumpFailSeaFloodP0W3") var variant_mode: int = 0:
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
	_build_key_lights()
	_build_mine_wall_carbide_lamps()
	_build_seaspray_fog_volume()
	_build_reflection_probes()
	_build_local_world_environment()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var moon_energy: float = 0.95
	var portal_energy: float = 2.6
	var moon_color: Color = COLOR_MOON_7300K

	match variant_mode:
		1: # B_FullPumpDrainP3W0: 全力抽干，崖壁与井口清朗
			moon_energy = 1.05
			portal_energy = 2.9
			moon_color = Color(0.79, 0.88, 1.0)
		2: # C_PumpFailSeaFloodP0W3: 停泵海水倒灌，浓盐雾压暗主光
			moon_energy = 0.85
			portal_energy = 2.2
			moon_color = Color(0.70, 0.81, 0.96)

	# 投影主光 1/2：海崖寒月光 DirectionalLight3D (7300K, energy=0.95, 冷影偏角 27°, shadow_enabled=true)
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "SeaCliffMoonKeyLight"
	moon_key.position = Vector3(MINE_CENTER_XZ.x, 12.0, MINE_CENTER_XZ.y)
	moon_key.rotation_degrees = Vector3(-44.0, 27.0, 0.0)
	moon_key.light_color = moon_color
	moon_key.light_energy = moon_energy
	moon_key.shadow_enabled = true
	moon_key.shadow_bias = 0.05
	moon_key.shadow_blur = 1.25
	key_group.add_child(moon_key)

	# 投影主光 2/2：斜井入口 SpotLight3D (2350K, 位于 (10, 2.5, 22) 照向斜井口, range=18m, energy=2.6, shadow=true)
	var portal_key := SpotLight3D.new()
	portal_key.name = "InclinePortalKeyLight"
	portal_key.position = Vector3(10.0, 2.5, 22.0)
	portal_key.rotation_degrees = Vector3(-48.0, 180.0, 0.0)
	portal_key.light_color = COLOR_CARBIDE_2350K
	portal_key.light_energy = portal_energy
	portal_key.spot_range = 18.0
	portal_key.spot_angle = 52.0
	portal_key.spot_attenuation = 0.9
	portal_key.shadow_enabled = true
	portal_key.shadow_bias = 0.06
	portal_key.shadow_blur = 1.15
	key_group.add_child(portal_key)

func _build_mine_wall_carbide_lamps() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "MineWallCarbideLamps"
	add_child(fill_group)

	var lamp_energy: float = 1.5
	match variant_mode:
		1:
			lamp_energy = 1.65
		2:
			lamp_energy = 1.25

	# 5 盏无阴影矿壁电石灯 OmniLight3D (2350K, omni_range=5.2, shadow_enabled=false, 间距 ~10m)
	var specs: Array[Dictionary] = [
		{"name": "Carbide_CliffHouse_Upper", "pos": Vector3(6.5, 6.2, 6.0)},
		{"name": "Carbide_InclineTop", "pos": Vector3(13.5, 0.5, 15.0)},
		{"name": "Carbide_AditMid", "pos": Vector3(6.5, -5.5, 24.0)},
		{"name": "Carbide_SubseaGallery", "pos": Vector3(13.5, -10.5, 33.0)},
		{"name": "Carbide_PumpSumpDeep", "pos": Vector3(10.0, -13.2, 18.0)},
	]

	for s in specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_CARBIDE_2350K
		omni.light_energy = lamp_energy
		omni.omni_range = 5.2
		omni.omni_attenuation = 1.12
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_seaspray_fog_volume() -> void:
	var fog_density: float = 0.25
	var fog_emission := Color(0.050, 0.068, 0.084)

	match variant_mode:
		1: # B_FullPumpDrainP3W0
			fog_density = 0.18
			fog_emission = Color(0.042, 0.056, 0.070)
		2: # C_PumpFailSeaFloodP0W3
			fog_density = 0.34
			fog_emission = Color(0.075, 0.098, 0.118)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_SEASPRAY
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_SeaSprayAndAditMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(26.0, 9.0, 34.0)
	fog_vol.position = Vector3(MINE_CENTER_XZ.x, -3.5, MINE_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var cliff_intensity: float = 0.94
	var adit_intensity: float = 0.88
	match variant_mode:
		1:
			cliff_intensity = 1.0
			adit_intensity = 0.92
		2:
			cliff_intensity = 0.86
			adit_intensity = 0.98

	# ReflectionProbe 1/2：海崖机房与露天崖壁 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var cliff_probe := ReflectionProbe.new()
	cliff_probe.name = "ReflectionProbe_SeaCliffEngineHouse"
	cliff_probe.position = Vector3(MINE_CENTER_XZ.x, 4.5, MINE_CENTER_XZ.y)
	cliff_probe.size = Vector3(20.0, 14.0, 40.0)
	cliff_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	cliff_probe.interior = false
	cliff_probe.box_projection = true
	cliff_probe.intensity = cliff_intensity
	cliff_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	cliff_probe.ambient_color = COLOR_COLD_SHADOW
	cliff_probe.ambient_color_energy = 0.45
	probe_group.add_child(cliff_probe)

	# ReflectionProbe 2/2：海底斜井与深部矿道 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var adit_probe := ReflectionProbe.new()
	adit_probe.name = "ReflectionProbe_SubseaMineAdit"
	adit_probe.position = Vector3(MINE_CENTER_XZ.x, -9.0, MINE_CENTER_XZ.y)
	adit_probe.size = Vector3(20.0, 14.0, 40.0)
	adit_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	adit_probe.interior = true
	adit_probe.box_projection = true
	adit_probe.intensity = adit_intensity
	adit_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	adit_probe.ambient_color = COLOR_COLD_SHADOW
	adit_probe.ambient_color_energy = 0.40
	probe_group.add_child(adit_probe)

func _build_local_world_environment() -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_COLD_SHADOW
	env.ambient_light_energy = 0.44
	env.fog_enabled = true
	env.fog_density = 0.020
	env.fog_height = -3.0
	env.fog_height_density = 0.24
	env.fog_light_color = COLOR_FOG_SEASPRAY
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.020 if variant_mode != 2 else 0.030
	env.volumetric_fog_albedo = COLOR_FOG_SEASPRAY

	var we := WorldEnvironment.new()
	we.name = "LocalWorldEnvironment_F35"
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
