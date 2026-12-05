@tool
class_name F16LightingAndAtmosphereComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F16 · 360° 螺旋穿山铁路隧道 (S08-08, 36×36×16m) — 第 07/10 模块：机车头灯、雪山竖井天光与拱顶煤烟雾组合体。
## 严守 Forward+ 预算：投影光源严格 == 2 盏（LocoHeadlampKey + VentShaftSnowKey），
## 5 盏沿螺旋弧距分布的无阴影壁挂信号灯 OmniLight3D（omni_range=8.0, 2600K；变体 C 吹熄冷暗态），
## 拱顶煤烟 Box FogVolume (28×10×28m)，ReflectionProbe == 2 个 (UPDATE_ONCE, box_projection=true)，SubViewport = 0。

const COLOR_HEADLAMP_2600K := Color(1.0, 0.80, 0.54)
const COLOR_SNOW_SKY_6900K := Color(0.78, 0.88, 1.0)
const COLOR_SNUFFED_COLD := Color(0.68, 0.76, 0.86)
const COLOR_FOG_SOOT := Color("#878f99")
const COLOR_COLD_SHADOW := Color(0.10, 0.14, 0.20)

const SPIRAL_CENTER_XZ := Vector2(18.0, 18.0)
const SIGNAL_RING_RADIUS := 12.5
const SIGNAL_LAMP_COUNT := 5

@export_enum("A_Canonical", "B_FloodGateClosedK3", "C_PhaseShiftCollapse") var variant_mode: int = 0:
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
	_build_spiral_signal_lamps()
	_build_tunnel_smoke_fog_volume()
	_build_reflection_probes()

func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _build_key_spot_lights() -> void:
	var key_group := Node3D.new()
	key_group.name = "KeyShadowLights"
	add_child(key_group)

	var headlamp_energy: float = 3.8
	var vent_energy: float = 3.0
	var vent_color: Color = COLOR_SNOW_SKY_6900K

	match variant_mode:
		1: # B_FloodGateClosedK3: 防洪闸闭合 K3，头灯与竖井天光清晰稳定
			headlamp_energy = 4.1
			vent_energy = 3.2
			vent_color = Color(0.81, 0.90, 1.0)
		2: # C_PhaseShiftCollapse: 相移塌方态，头灯衰减、竖井冷光压暗
			headlamp_energy = 2.4
			vent_energy = 2.6
			vent_color = Color(0.72, 0.84, 0.98)

	# 投影主光 1/2：LocoHeadlampKey (2600K 暖机车头灯沿切线照射弧形隧道壁, energy=3.8, range=32m, angle=34deg, shadow=true)
	var loco_key := SpotLight3D.new()
	loco_key.name = "LocoHeadlampKey"
	loco_key.position = Vector3(8.0, -1.2, 24.0)
	loco_key.rotation_degrees = Vector3(-4.0, -35.0, 0.0)
	loco_key.light_color = COLOR_HEADLAMP_2600K
	loco_key.light_energy = headlamp_energy
	loco_key.spot_range = 32.0
	loco_key.spot_angle = 34.0
	loco_key.spot_attenuation = 0.85
	loco_key.shadow_enabled = true
	loco_key.shadow_bias = 0.06
	loco_key.shadow_blur = 1.2
	key_group.add_child(loco_key)

	# 投影主光 2/2：VentShaftSnowKey (6900K 雪山冷天光自中央排烟竖井顶垂直射下, energy=3.0, range=24m, angle=44deg, shadow=true)
	var vent_key := SpotLight3D.new()
	vent_key.name = "VentShaftSnowKey"
	vent_key.position = Vector3(SPIRAL_CENTER_XZ.x, 11.6, SPIRAL_CENTER_XZ.y)
	vent_key.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	vent_key.light_color = vent_color
	vent_key.light_energy = vent_energy
	vent_key.spot_range = 24.0
	vent_key.spot_angle = 44.0
	vent_key.spot_attenuation = 0.85
	vent_key.shadow_enabled = true
	vent_key.shadow_bias = 0.06
	vent_key.shadow_blur = 1.25
	key_group.add_child(vent_key)

func _build_spiral_signal_lamps() -> void:
	var lamp_group := Node3D.new()
	lamp_group.name = "SpiralWallSignalLamps"
	add_child(lamp_group)

	var lamp_color: Color = COLOR_HEADLAMP_2600K
	var lamp_energy: float = 1.55
	match variant_mode:
		1: # B_FloodGateClosedK3
			lamp_energy = 1.7
		2: # C_PhaseShiftCollapse: 极低吹熄冷暗态
			lamp_color = COLOR_SNUFFED_COLD
			lamp_energy = 0.35

	# 5 盏沿螺旋弧距分布的无阴影壁挂信号灯 OmniLight3D (shadow_enabled=false, omni_range=8.0, 2600K)
	for i in range(SIGNAL_LAMP_COUNT):
		var frac := float(i) / float(SIGNAL_LAMP_COUNT)
		var angle := frac * TAU + 0.4
		var lx := SPIRAL_CENTER_XZ.x + cos(angle) * SIGNAL_RING_RADIUS
		var lz := SPIRAL_CENTER_XZ.y + sin(angle) * SIGNAL_RING_RADIUS
		var ly := -1.6 + frac * 8.8

		var omni := OmniLight3D.new()
		omni.name = "SignalLamp_Arc_%02d" % (i + 1)
		omni.position = Vector3(lx, ly, lz)
		omni.light_color = lamp_color
		omni.light_energy = lamp_energy
		omni.omni_range = 8.0
		omni.omni_attenuation = 1.1
		omni.shadow_enabled = false
		lamp_group.add_child(omni)

func _build_tunnel_smoke_fog_volume() -> void:
	var fog_density: float = 0.10
	var fog_emission := Color(0.05, 0.058, 0.068)

	match variant_mode:
		1: # B_FloodGateClosedK3
			fog_density = 0.08
			fog_emission = Color(0.042, 0.05, 0.058)
		2: # C_PhaseShiftCollapse
			fog_density = 0.17
			fog_emission = Color(0.075, 0.088, 0.105)

	var fog_mat := FogMaterial.new()
	fog_mat.density = fog_density
	fog_mat.albedo = COLOR_FOG_SOOT
	fog_mat.emission = fog_emission
	fog_mat.edge_fade = 0.35

	var fog_vol := FogVolume.new()
	fog_vol.name = "FogVolume_VaultCoalSmoke"
	fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_vol.size = Vector3(28.0, 10.0, 28.0)
	fog_vol.position = Vector3(SPIRAL_CENTER_XZ.x, 3.0, SPIRAL_CENTER_XZ.y)
	fog_vol.material = fog_mat
	add_child(fog_vol)

func _build_reflection_probes() -> void:
	var probe_group := Node3D.new()
	probe_group.name = "ReflectionProbes"
	add_child(probe_group)

	var tunnel_intensity: float = 0.88
	var shaft_intensity: float = 0.94
	match variant_mode:
		1:
			tunnel_intensity = 0.94
			shaft_intensity = 0.98
		2:
			tunnel_intensity = 0.72
			shaft_intensity = 0.80

	# ReflectionProbe 1/2：主螺旋隧道洞体 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var tunnel_probe := ReflectionProbe.new()
	tunnel_probe.name = "ReflectionProbe_SpiralTunnelLoop"
	tunnel_probe.position = Vector3(SPIRAL_CENTER_XZ.x, 3.0, SPIRAL_CENTER_XZ.y)
	tunnel_probe.size = Vector3(36.0, 16.0, 36.0)
	tunnel_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	tunnel_probe.interior = true
	tunnel_probe.box_projection = true
	tunnel_probe.intensity = tunnel_intensity
	tunnel_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	tunnel_probe.ambient_color = COLOR_COLD_SHADOW
	tunnel_probe.ambient_color_energy = 0.42
	probe_group.add_child(tunnel_probe)

	# ReflectionProbe 2/2：中央排烟竖井 (UPDATE_ONCE, box_projection=true, SubViewport = 0)
	var shaft_probe := ReflectionProbe.new()
	shaft_probe.name = "ReflectionProbe_CentralVentShaft"
	shaft_probe.position = Vector3(SPIRAL_CENTER_XZ.x, 6.0, SPIRAL_CENTER_XZ.y)
	shaft_probe.size = Vector3(12.0, 18.0, 12.0)
	shaft_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	shaft_probe.interior = true
	shaft_probe.box_projection = true
	shaft_probe.intensity = shaft_intensity
	shaft_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	shaft_probe.ambient_color = Color(0.13, 0.19, 0.27)
	shaft_probe.ambient_color_energy = 0.48
	probe_group.add_child(shaft_probe)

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
