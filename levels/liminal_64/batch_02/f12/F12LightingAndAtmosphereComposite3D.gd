@tool
class_name F12LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F12 · 尼斯天文台浮式旋转穹顶 (S10-06, 28×28×24m) — 第 07/10 模块：天窗星月光、浮槽煤气灯与环形冷雾组合体。
## 严守 Forward+ 预算：投影光源严格 == 2 盏（SlitStarlightKey + EquatorialInstrumentKey），
## 5 盏无阴影浮槽补光 OmniLight3D（4 盏 5.5m 2350K 暖浮槽灯 + 1 盏 7.5m 冷盐水反光），
## 环形浮槽冷雾 Box FogVolume (22×3.8×22m)，ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const COLOR_STARLIGHT_7300K := Color(0.75, 0.85, 1.0)
const COLOR_GAS_2350K := Color(1.0, 0.74, 0.46)
const COLOR_BRINE_BOUNCE := Color(0.58, 0.82, 0.94)
const COLOR_SALT_RIME_BOUNCE := Color(0.78, 0.84, 0.90)
const COLOR_FOG_ALBEDO := Color("#89a3bd")
const COLOR_COLD_SHADOW := Color(0.12, 0.18, 0.27)

const DOME_CENTER_XZ := Vector2(14.0, 14.0)

@export_enum("A_Canonical", "B_BrineFloatOpticAlign", "C_DrySumpSaltRime") var variant_mode: int = 0:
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
	_build_trough_fill_lights()
	_build_trough_cold_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var starlight_energy: float = 3.8
	var instrument_energy: float = 2.8
	var starlight_color: Color = COLOR_STARLIGHT_7300K

	match variant_mode:
		1: # B_BrineFloatOpticAlign: 盐水浮起光学对齐，观测缝星月光更通透
			starlight_energy = 4.5
			instrument_energy = 3.1
			starlight_color = Color(0.79, 0.88, 1.0)
		2: # C_DrySumpSaltRime: 干槽盐霜态，主光微收偏冷
			starlight_energy = 3.2
			instrument_energy = 2.4
			starlight_color = Color(0.70, 0.82, 0.98)

	# 投影主光 1/2：SlitStarlightKey (7300K 冷星月光沿 25° 倾角从观测缝射向中央望远镜, energy=3.8, range=36m, angle=44deg, shadow=true)
	var slit_key := SpotLight3D.new()
	slit_key.name = "SlitStarlightKey"
	slit_key.position = Vector3(DOME_CENTER_XZ.x, 21.5, 17.5)
	slit_key.rotation_degrees = Vector3(-65.0, 25.0, 0.0)
	slit_key.light_color = starlight_color
	slit_key.light_energy = starlight_energy
	slit_key.spot_range = 36.0
	slit_key.spot_angle = 44.0
	slit_key.spot_attenuation = 0.85
	slit_key.shadow_enabled = true
	slit_key.shadow_bias = 0.06
	slit_key.shadow_blur = 1.25
	key_group.add_child(slit_key)

	# 投影主光 2/2：EquatorialInstrumentKey (2350K 暖煤气光照亮黄铜赤道仪, energy=2.8, range=14m, angle=58deg, shadow=true)
	var inst_key := SpotLight3D.new()
	inst_key.name = "EquatorialInstrumentKey"
	inst_key.position = Vector3(DOME_CENTER_XZ.x, 11.8, DOME_CENTER_XZ.y)
	inst_key.rotation_degrees = Vector3(-86.0, -15.0, 0.0)
	inst_key.light_color = COLOR_GAS_2350K
	inst_key.light_energy = instrument_energy
	inst_key.spot_range = 14.0
	inst_key.spot_angle = 58.0
	inst_key.spot_attenuation = 0.9
	inst_key.shadow_enabled = true
	inst_key.shadow_bias = 0.06
	inst_key.shadow_blur = 1.15
	key_group.add_child(inst_key)

func _build_trough_fill_lights() -> void:
	var fill_group := Node3D.new()
	fill_group.name = "FloatTroughFillLights"
	add_child(fill_group)

	var gas_energy: float = 1.5
	var bounce_color: Color = COLOR_BRINE_BOUNCE
	var bounce_energy: float = 1.4
	match variant_mode:
		1: # B_BrineFloatOpticAlign
			gas_energy = 1.65
			bounce_energy = 1.9
		2: # C_DrySumpSaltRime
			gas_energy = 1.3
			bounce_color = COLOR_SALT_RIME_BOUNCE
			bounce_energy = 1.05

	# 4 盏 5.5m 2350K 暖浮槽灯 (shadow_enabled=false)
	var trough_specs: Array[Dictionary] = [
		{"name": "Fill_TroughGas_N", "pos": Vector3(14.0, 6.2, 3.5)},
		{"name": "Fill_TroughGas_S", "pos": Vector3(14.0, 6.2, 24.5)},
		{"name": "Fill_TroughGas_E", "pos": Vector3(24.5, 6.2, 14.0)},
		{"name": "Fill_TroughGas_W", "pos": Vector3(3.5, 6.2, 14.0)},
	]
	for s in trough_specs:
		var omni := OmniLight3D.new()
		omni.name = String(s["name"])
		omni.position = s["pos"]
		omni.light_color = COLOR_GAS_2350K
		omni.light_energy = gas_energy
		omni.omni_range = 5.5
		omni.omni_attenuation = 1.1
		omni.shadow_enabled = false
		fill_group.add_child(omni)

	# 第 5 盏：7.5m 冷盐水反光 (shadow_enabled=false)
	var brine_bounce := OmniLight3D.new()
	brine_bounce.name = "Fill_BrineTroughBounce"
	brine_bounce.position = Vector3(DOME_CENTER_XZ.x, 5.2, DOME_CENTER_XZ.y)
	brine_bounce.light_color = bounce_color
	brine_bounce.light_energy = bounce_energy
	brine_bounce.omni_range = 7.5
	brine_bounce.omni_attenuation = 1.05
	brine_bounce.shadow_enabled = false
	fill_group.add_child(brine_bounce)

func _build_trough_cold_fog_volume() -> void:
	var fog_density: float = 0.10
	var fog_emission := Color(0.055, 0.075, 0.10)

	match variant_mode:
		1: # B_BrineFloatOpticAlign
			fog_density = 0.07
			fog_emission = Color(0.045, 0.065, 0.09)
		2: # C_DrySumpSaltRime
			fog_density = 0.15
			fog_emission = Color(0.085, 0.11, 0.14)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_ALBEDO
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_BrineTroughMist"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(22.0, 3.8, 22.0)
	fog_vol.position = Vector3(DOME_CENTER_XZ.x, 5.8, DOME_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var dome_intensity: float = 0.94
	var trough_intensity: float = 0.90
	match variant_mode:
		1:
			dome_intensity = 1.0
			trough_intensity = 1.02
		2:
			dome_intensity = 0.84
			trough_intensity = 0.78

	# ReflectionProbe 1/2：主穹顶厅 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var dome_probe := ReflectionProbe.new()
	dome_probe.name = "ReflectionProbe_FloatingDomeHall"
	dome_probe.position = Vector3(DOME_CENTER_XZ.x, 12.0, DOME_CENTER_XZ.y)
	dome_probe.size = Vector3(26.0, 20.0, 26.0)
	dome_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	dome_probe.interior = true
	dome_probe.box_projection = true
	dome_probe.intensity = dome_intensity
	dome_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	dome_probe.ambient_color = COLOR_COLD_SHADOW
	dome_probe.ambient_color_energy = 0.48
	probe_group.add_child(dome_probe)

	# ReflectionProbe 2/2：盐水浮槽与基座 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var trough_probe := ReflectionProbe.new()
	trough_probe.name = "ReflectionProbe_BrineTroughBase"
	trough_probe.position = Vector3(DOME_CENTER_XZ.x, 2.0, DOME_CENTER_XZ.y)
	trough_probe.size = Vector3(26.0, 9.0, 26.0)
	trough_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	trough_probe.interior = true
	trough_probe.box_projection = true
	trough_probe.intensity = trough_intensity
	trough_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	trough_probe.ambient_color = Color(0.11, 0.17, 0.25)
	trough_probe.ambient_color_energy = 0.44
	probe_group.add_child(trough_probe)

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
