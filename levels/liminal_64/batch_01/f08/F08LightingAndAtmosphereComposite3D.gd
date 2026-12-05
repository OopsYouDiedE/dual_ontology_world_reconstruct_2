@tool
class_name F08LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F08 · 十字玻璃拱廊街 (S02-02, 40×40×20m) — 第 07/10 模块：1900 光影色温、中庭穹顶光井雾效与反射组合体。
## 严守 Forward+ 预算：投影光源严格 == 2 盏（OculusSunKeyLight + QuadrantChandelierKeyLight），
## 6 盏无阴影橱窗与拱廊补光 OmniLight3D，中央穹顶光井 Box FogVolume (14×14×14m)，
## ReflectionProbe == 3 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const COLOR_SKY_6500K := Color(0.86, 0.91, 1.0)
const COLOR_GAS_2650K := Color(1.0, 0.80, 0.56)
const COLOR_PRISM_AMBER := Color(1.0, 0.72, 0.34)
const COLOR_SOUTH_COLD_MIST := Color(0.68, 0.78, 0.90)
const COLOR_FOG_ALBEDO := Color("#a8b7c9")
const COLOR_COLD_SHADOW := Color(0.16, 0.21, 0.28)

const ATRIUM_CENTER_XZ := Vector2(20.0, 20.0)

@export_enum("A_Canonical", "B_EastPrismAndSouthSluice", "C_AxiomSymmetryLock") var variant_mode: int = 0:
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
	_build_shopfront_fill_lights()
	_build_oculus_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var oculus_energy: float = 5.5
	var chandelier_energy: float = 3.2
	var oculus_color: Color = COLOR_SKY_6500K

	match variant_mode:
		1: # B_EastPrismAndSouthSluice: 东翼棱镜折射增强
			oculus_energy = 6.2
			chandelier_energy = 3.5
			oculus_color = Color(0.88, 0.93, 1.0)
		2: # C_AxiomSymmetryLock: 对称公理锁死，天光略冷暗
			oculus_energy = 4.2
			chandelier_energy = 2.8
			oculus_color = Color(0.78, 0.86, 0.98)

	# 投影主光 1/2：OculusSunKeyLight (6500K 冷天光垂直照向中央转盘, range=30m, angle=44deg, shadow=true)
	var oculus_sun := SpotLight3D.new()
	oculus_sun.name = "OculusSunKeyLight"
	oculus_sun.position = Vector3(ATRIUM_CENTER_XZ.x, 18.6, ATRIUM_CENTER_XZ.y)
	oculus_sun.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	oculus_sun.light_color = oculus_color
	oculus_sun.light_energy = oculus_energy
	oculus_sun.spot_range = 30.0
	oculus_sun.spot_angle = 44.0
	oculus_sun.spot_attenuation = 0.85
	oculus_sun.shadow_enabled = true
	oculus_sun.shadow_bias = 0.06
	oculus_sun.shadow_blur = 1.25
	key_group.add_child(oculus_sun)

	# 投影主光 2/2：QuadrantChandelierKeyLight (2650K 暖煤气光, energy=3.2, range=16m, angle=58deg, shadow=true)
	var chandelier := SpotLight3D.new()
	chandelier.name = "QuadrantChandelierKeyLight"
	chandelier.position = Vector3(ATRIUM_CENTER_XZ.x, 10.2, 24.0)
	chandelier.rotation_degrees = Vector3(-68.0, 0.0, 0.0)
	chandelier.light_color = COLOR_GAS_2650K
	chandelier.light_energy = chandelier_energy
	chandelier.spot_range = 16.0
	chandelier.spot_angle = 58.0
	chandelier.spot_attenuation = 0.9
	chandelier.shadow_enabled = true
	chandelier.shadow_bias = 0.06
	chandelier.shadow_blur = 1.15
	key_group.add_child(chandelier)

func _build_shopfront_fill_lights() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "ShopfrontArcadeFillLights"
	add_child(fill_group)

	# 6 盏错位无阴影橱窗补光 OmniLight3D (shadow_enabled=false, omni_range=7.5, 2650K)
	var specs: Array[Dictionary] = [
		{"name": "Fill_Arcade_North", "pos": Vector3(17.5, 4.2, 8.0), "wing": "N", "color": COLOR_GAS_2650K, "energy": 1.65},
		{"name": "Fill_Arcade_South", "pos": Vector3(22.5, 4.2, 32.0), "wing": "S", "color": COLOR_GAS_2650K, "energy": 1.65},
		{"name": "Fill_Arcade_East", "pos": Vector3(32.0, 4.2, 17.5), "wing": "E", "color": COLOR_GAS_2650K, "energy": 1.65},
		{"name": "Fill_Arcade_West", "pos": Vector3(8.0, 4.2, 22.5), "wing": "W", "color": COLOR_GAS_2650K, "energy": 1.65},
		{"name": "Fill_Atrium_NE_Upper", "pos": Vector3(25.5, 8.2, 14.5), "wing": "ATRIUM_E", "color": COLOR_GAS_2650K, "energy": 1.45},
		{"name": "Fill_Atrium_SW_Upper", "pos": Vector3(14.5, 8.2, 25.5), "wing": "ATRIUM_S", "color": COLOR_GAS_2650K, "energy": 1.45},
	]

	for s in specs:
		var wing: String = String(s["wing"])
		var col: Color = s["color"]
		var energy: float = float(s["energy"])

		if variant_mode == 1 and (wing == "E" or wing == "ATRIUM_E"):
			# 变体 B：东翼增强琥珀棱镜光
			col = COLOR_PRISM_AMBER
			energy = 2.45
		elif variant_mode == 2 and (wing == "S" or wing == "ATRIUM_S"):
			# 变体 C：南翼偏冷暗雾
			col = COLOR_SOUTH_COLD_MIST
			energy = 1.05

		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = col
		omni.light_energy = energy
		omni.omni_range = 7.5
		omni.omni_attenuation = 1.05
		omni.shadow_enabled = false
		fill_group.add_child(omni)

func _build_oculus_fog_volume() -> void:
	var fog_density: float = 0.06
	var fog_emission := Color(0.06, 0.075, 0.095)

	match variant_mode:
		1: # B_EastPrismAndSouthSluice
			fog_density = 0.045
			fog_emission = Color(0.05, 0.065, 0.08)
		2: # C_AxiomSymmetryLock
			fog_density = 0.11
			fog_emission = Color(0.09, 0.11, 0.14)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_ALBEDO
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_OculusLightwell"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(14.0, 14.0, 14.0)
	fog_vol.position = Vector3(ATRIUM_CENTER_XZ.x, 10.0, ATRIUM_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var base_intensity: float = 0.92
	match variant_mode:
		1:
			base_intensity = 0.98
		2:
			base_intensity = 0.84

	# ReflectionProbe 1/3：中央穹顶中庭 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var atrium_probe := ReflectionProbe.new()
	atrium_probe.name = "ReflectionProbe_CentralAtrium"
	atrium_probe.position = Vector3(ATRIUM_CENTER_XZ.x, 10.0, ATRIUM_CENTER_XZ.y)
	atrium_probe.size = Vector3(18.0, 20.0, 18.0)
	atrium_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	atrium_probe.interior = true
	atrium_probe.box_projection = true
	atrium_probe.intensity = base_intensity
	atrium_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	atrium_probe.ambient_color = COLOR_COLD_SHADOW
	atrium_probe.ambient_color_energy = 0.50
	probe_group.add_child(atrium_probe)

	# ReflectionProbe 2/3：东西轴玻璃拱廊 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var ew_probe := ReflectionProbe.new()
	ew_probe.name = "ReflectionProbe_EastWestArcade"
	ew_probe.position = Vector3(ATRIUM_CENTER_XZ.x, 7.0, ATRIUM_CENTER_XZ.y)
	ew_probe.size = Vector3(40.0, 14.0, 12.0)
	ew_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	ew_probe.interior = true
	ew_probe.box_projection = true
	ew_probe.intensity = base_intensity
	ew_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	ew_probe.ambient_color = COLOR_COLD_SHADOW
	ew_probe.ambient_color_energy = 0.45
	probe_group.add_child(ew_probe)

	# ReflectionProbe 3/3：南北轴玻璃拱廊 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var ns_probe := ReflectionProbe.new()
	ns_probe.name = "ReflectionProbe_NorthSouthArcade"
	ns_probe.position = Vector3(ATRIUM_CENTER_XZ.x, 7.0, ATRIUM_CENTER_XZ.y)
	ns_probe.size = Vector3(12.0, 14.0, 40.0)
	ns_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	ns_probe.interior = true
	ns_probe.box_projection = true
	ns_probe.intensity = base_intensity
	ns_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	ns_probe.ambient_color = COLOR_COLD_SHADOW
	ns_probe.ambient_color_energy = 0.45
	probe_group.add_child(ns_probe)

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
