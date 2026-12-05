@tool
class_name F09LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F09 · 穹顶同心环阅览厅 (S03-02, 36×36×24m) — 第 07/10 模块：1900 光影色温、穹顶光井雾效与双反射探针组合体。
## 严守 Forward+ 预算：投影光源严格 == 2 盏（OculusSkylightKey + LibrarianDaisKey），
## 6 盏无阴影同心环台灯组 OmniLight3D（omni_range=6.5, 2450K），穹顶光井 Box FogVolume (18×18×18m)，
## ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const COLOR_SKY_6300K := Color(0.87, 0.92, 1.0)
const COLOR_DESK_2450K := Color(1.0, 0.78, 0.52)
const COLOR_AMBER_OPTIC := Color(1.0, 0.72, 0.36)
const COLOR_SHATTER_COLD := Color(0.76, 0.82, 0.90)
const COLOR_FOG_ALBEDO := Color("#b5c0cc")
const COLOR_COLD_SHADOW := Color(0.15, 0.20, 0.27)

const ROTUNDA_CENTER_XZ := Vector2(18.0, 18.0)
const DESK_RING_RADIUS := 10.5
const DESK_LAMP_COUNT := 6

@export_enum("A_Canonical", "B_OpticBridgeExtended", "C_WhisperingResonanceShatter") var variant_mode: int = 0:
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
	_build_reading_desk_lamps()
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

	var oculus_energy: float = 5.6
	var dais_energy: float = 3.0
	var oculus_color: Color = COLOR_SKY_6300K

	match variant_mode:
		1: # B_OpticBridgeExtended: 光学桥伸展，天光与台面略增暖亮
			oculus_energy = 6.2
			dais_energy = 3.4
			oculus_color = Color(0.90, 0.94, 1.0)
		2: # C_WhisperingResonanceShatter: 回音震碎态，主光压暗偏冷
			oculus_energy = 4.2
			dais_energy = 2.4
			oculus_color = Color(0.78, 0.86, 0.98)

	# 投影主光 1/2：OculusSkylightKey (6300K 冷天光垂直照向中央司书台, range=34m, angle=46deg, shadow=true)
	var oculus_key := SpotLight3D.new()
	oculus_key.name = "OculusSkylightKey"
	oculus_key.position = Vector3(ROTUNDA_CENTER_XZ.x, 22.0, ROTUNDA_CENTER_XZ.y)
	oculus_key.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	oculus_key.light_color = oculus_color
	oculus_key.light_energy = oculus_energy
	oculus_key.spot_range = 34.0
	oculus_key.spot_angle = 46.0
	oculus_key.spot_attenuation = 0.85
	oculus_key.shadow_enabled = true
	oculus_key.shadow_bias = 0.06
	oculus_key.shadow_blur = 1.25
	key_group.add_child(oculus_key)

	# 投影主光 2/2：LibrarianDaisKey (2450K 暖台灯光垂直照亮目录总台, energy=3.0, range=14m, angle=62deg, shadow=true)
	var dais_key := SpotLight3D.new()
	dais_key.name = "LibrarianDaisKey"
	dais_key.position = Vector3(ROTUNDA_CENTER_XZ.x, 7.2, ROTUNDA_CENTER_XZ.y)
	dais_key.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	dais_key.light_color = COLOR_DESK_2450K
	dais_key.light_energy = dais_energy
	dais_key.spot_range = 14.0
	dais_key.spot_angle = 62.0
	dais_key.spot_attenuation = 0.9
	dais_key.shadow_enabled = true
	dais_key.shadow_bias = 0.06
	dais_key.shadow_blur = 1.15
	key_group.add_child(dais_key)

func _build_reading_desk_lamps() -> void:
	var lamp_group := Node3D.new()
	lamp_group.name = "ReadingDeskFillLamps"
	add_child(lamp_group)

	var lamp_color: Color = COLOR_DESK_2450K
	var lamp_energy: float = 1.55
	match variant_mode:
		1: # B_OpticBridgeExtended: 增加琥珀光感
			lamp_color = COLOR_AMBER_OPTIC
			lamp_energy = 2.05
		2: # C_WhisperingResonanceShatter: 降暗偏冷
			lamp_color = COLOR_SHATTER_COLD
			lamp_energy = 1.05

	# 6 盏错位无阴影台灯组 OmniLight3D (shadow_enabled=false, omni_range=6.5, 2450K)
	for i in range(DESK_LAMP_COUNT):
		var angle := float(i) * (TAU / float(DESK_LAMP_COUNT)) + 0.35
		var lx := ROTUNDA_CENTER_XZ.x + cos(angle) * DESK_RING_RADIUS
		var lz := ROTUNDA_CENTER_XZ.y + sin(angle) * DESK_RING_RADIUS
		var ly := 2.4 if (i % 2 == 0) else 6.4

		var omni := OmniLight3D.new()
		omni.name = "DeskLamp_Ring_%02d" % (i + 1)
		omni.position = Vector3(lx, ly, lz)
		omni.light_color = lamp_color
		omni.light_energy = lamp_energy
		omni.omni_range = 6.5
		omni.omni_attenuation = 1.1
		omni.shadow_enabled = false
		lamp_group.add_child(omni)

func _build_oculus_fog_volume() -> void:
	var fog_density: float = 0.06
	var fog_emission := Color(0.06, 0.07, 0.085)

	match variant_mode:
		1: # B_OpticBridgeExtended
			fog_density = 0.045
			fog_emission = Color(0.05, 0.06, 0.075)
		2: # C_WhisperingResonanceShatter
			fog_density = 0.11
			fog_emission = Color(0.085, 0.10, 0.125)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_ALBEDO
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_DomeLightwell"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(18.0, 18.0, 18.0)
	fog_vol.position = Vector3(ROTUNDA_CENTER_XZ.x, 12.0, ROTUNDA_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var rotunda_intensity: float = 0.92
	var vault_intensity: float = 0.82
	match variant_mode:
		1:
			rotunda_intensity = 0.98
			vault_intensity = 0.85
		2:
			rotunda_intensity = 0.80
			vault_intensity = 0.74

	# ReflectionProbe 1/2：主穹顶阅览厅 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var rotunda_probe := ReflectionProbe.new()
	rotunda_probe.name = "ReflectionProbe_MainDomeRotunda"
	rotunda_probe.position = Vector3(ROTUNDA_CENTER_XZ.x, 11.0, ROTUNDA_CENTER_XZ.y)
	rotunda_probe.size = Vector3(34.0, 22.0, 34.0)
	rotunda_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	rotunda_probe.interior = true
	rotunda_probe.box_projection = true
	rotunda_probe.intensity = rotunda_intensity
	rotunda_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	rotunda_probe.ambient_color = COLOR_COLD_SHADOW
	rotunda_probe.ambient_color_energy = 0.48
	probe_group.add_child(rotunda_probe)

	# ReflectionProbe 2/2：地下密库书架层 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var vault_probe := ReflectionProbe.new()
	vault_probe.name = "ReflectionProbe_SubVaultStacks"
	vault_probe.position = Vector3(ROTUNDA_CENTER_XZ.x, -2.0, ROTUNDA_CENTER_XZ.y)
	vault_probe.size = Vector3(28.0, 6.0, 28.0)
	vault_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	vault_probe.interior = true
	vault_probe.box_projection = true
	vault_probe.intensity = vault_intensity
	vault_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	vault_probe.ambient_color = Color(0.13, 0.16, 0.21)
	vault_probe.ambient_color_energy = 0.42
	probe_group.add_child(vault_probe)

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
