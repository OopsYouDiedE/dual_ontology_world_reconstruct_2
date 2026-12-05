@tool
class_name F30AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F30 · 水库沉没村镇屋顶跳岛群（S09-05，吸收 S04-10，Level 7）
## SA-08：声学混响区（REV_0, RT60=1.1s）与 5 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..36m], Y in [-8..+12m], Z in [0..40m]。

signal port_conductance_changed(port_id: String, conductance: Array)

const F30Materials := preload("res://levels/liminal_64/batch_04/f30/F30Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const REVERB_VOLUME_SIZE := Vector3(36.0, 22.0, 40.0)

@export_enum("A_CanonicalMoonlitFlood", "B_HighWaterW3TowerBridge", "C_DrainedVillageStreetW0") var variant_mode: int = 0:
	set(value):
		var clamped := clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint() and is_inside_tree():
			mesh_changed()

@export var build_collision: bool = true:
	set(value):
		if build_collision == value:
			return
		build_collision = value
		if Engine.is_editor_hint() and is_inside_tree():
			mesh_changed()

var _ports: Dictionary = {}
var _water_plane_n: MeshInstance3D = null
var _water_plane_s: MeshInstance3D = null
var _water_plane_w: MeshInstance3D = null
var _tower_bridge_e: Node3D = null
var _current_water_tier: int = 2


func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_local_transform(true)
	if _try_bind_existing_children():
		_built_inputs = input_hash()
		Queue.remember(self)
		_apply_variant_water_state(false)
		return
	super._ready()


func shape_key() -> Array:
	return ["f30_acoustics_and_ports", variant_mode, build_collision]


func plan_kind() -> String:
	return "liminal_acoustics_ports"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(36.0, 0.0),
		Vector2(36.0, 40.0),
		Vector2(0.0, 40.0),
	])


func rebuild() -> void:
	_clear_generated_children()
	_ports.clear()
	_water_plane_n = null
	_water_plane_s = null
	_water_plane_w = null
	_tower_bridge_e = null

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()
	_apply_variant_water_state(false)


func _try_bind_existing_children() -> bool:
	var reverb_node := get_node_or_null("ReverbZone_FloodedVillage")
	var ports_root := get_node_or_null("LiminalPorts")
	if reverb_node == null or ports_root == null:
		return false

	_ports.clear()
	for pid: String in ["F30_N_E0", "F30_S_E0", "F30_E_E1", "F30_W_Em1", "F30_UP_E3"]:
		var p := ports_root.get_node_or_null(pid) as Marker3D
		if p == null:
			return false
		_ports[pid] = p

	_water_plane_n = ports_root.get_node_or_null("F30_N_E0/ReservoirWaterSill") as MeshInstance3D
	_water_plane_s = ports_root.get_node_or_null("F30_S_E0/ReservoirWaterSill") as MeshInstance3D
	_water_plane_w = ports_root.get_node_or_null("F30_W_Em1/SubmergedStreetWater") as MeshInstance3D
	_tower_bridge_e = ports_root.get_node_or_null("F30_E_E1/TowerCounterweightBridge") as Node3D
	return true


func _apply_variant_water_state(emit_signals: bool) -> void:
	var tier: int = 2
	match variant_mode:
		1:
			tier = 3
		2:
			tier = 0
		_:
			tier = 2
	_apply_water_state_internal(tier, emit_signals)


func _clear_generated_children() -> void:
	var to_remove: Array[Node] = []
	for child: Node in get_children():
		if child.has_meta(GENERATED_META):
			to_remove.append(child)
	for node: Node in to_remove:
		remove_child(node)
		node.queue_free()


func _mark_generated(node: Node) -> void:
	node.set_meta(GENERATED_META, true)


func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_FloodedVillage"
	area.position = Vector3(18.0, 2.0, 20.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_0"
	area.reverb_bus_amount = 0.26
	area.reverb_bus_uniformity = 0.50
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F30")
	area.set_meta(&"reverb_tier", "REV_0")
	area.set_meta(&"rt60", 1.1)
	area.set_meta(&"rt60_seconds", 1.1)
	area.set_meta(&"room_size", 0.42)
	area.set_meta(&"damping", 0.32)
	area.set_meta(&"wet", 0.26)
	area.set_meta(&"predelay_msec", 220.0)
	area.set_meta(&"noise_floor_dba", 34.0)
	area.set_meta(&"noise_floor_source", "深水缓浪拍墙与阔水面微风底噪")
	area.set_meta(&"roof_tile_step_dba", 63.0)
	area.set_meta(&"water_splash_dba", 81.0)
	area.set_meta(&"submerged_bell_dba", 85.0)
	area.set_meta(&"waveguide_mirror_hz", Vector2(35.0, 110.0))

	var shape_node := CollisionShape3D.new()
	shape_node.name = "ReverbBounds"
	var box := BoxShape3D.new()
	box.size = REVERB_VOLUME_SIZE
	shape_node.shape = box
	area.add_child(shape_node)

	_mark_generated(area)
	add_child(area)


func _build_acoustic_anchors() -> void:
	var root := Node3D.new()
	root.name = "AcousticAnchors"
	_mark_generated(root)
	add_child(root)

	_add_acoustic_anchor(
		root,
		"F30_ACO_ReservoirSwellFloor",
		"ambient_floor",
		"深水缓浪拍墙与阔水面微风底噪 (34 dBA)",
		Vector3(18.0, 0.5, 20.0),
		34.0
	)
	_add_acoustic_anchor(
		root,
		"F30_ACO_SlateRoofSteps",
		"transient_source",
		"湿滑石板瓦脊踏步与碎瓦滑落 (63 dBA)",
		Vector3(24.0, 4.4, 16.0),
		63.0
	)
	_add_acoustic_anchor(
		root,
		"F30_ACO_BlackWaterSplash",
		"transient_source",
		"落水扑通与半潜木排撞击声源 (81 dBA)",
		Vector3(12.0, 0.0, 26.0),
		81.0
	)
	_add_acoustic_anchor(
		root,
		"F30_ACO_SubmergedBelfryBell",
		"transient_source",
		"半淹教堂钟楼水下铜钟余鸣与相移回波 (85 dBA)",
		Vector3(30.0, 7.5, 8.0),
		85.0
	)
	_add_acoustic_anchor(
		root,
		"F30_ACO_MirrorWaterWaveguide",
		"waveguide_surface",
		"平静深水面超视距镜面声波导 35-110Hz (220ms predelay)",
		Vector3(18.0, 0.2, 6.0),
		58.0
	)


func _add_acoustic_anchor(
	parent: Node3D,
	anchor_id: String,
	role: String,
	label_text: String,
	pos: Vector3,
	spl_dba: float
) -> void:
	var anchor: Node3D = LevelAnchor3DScript.new()
	anchor.name = anchor_id
	anchor.set("anchor_id", anchor_id)
	anchor.set("role", role)
	anchor.set("label", label_text)
	anchor.position = pos
	anchor.set_meta(&"spl_dba", spl_dba)
	parent.add_child(anchor)


func _build_all_ports() -> void:
	var ports_root := Node3D.new()
	ports_root.name = "LiminalPorts"
	_mark_generated(ports_root)
	add_child(ports_root)

	# 1. F30_N_E0: 北侧 (18.0, 0.0, 0.0)
	var p_n_e0 := _create_port(
		ports_root,
		"F30_N_E0",
		"N",
		"E0(0m)",
		Vector3(18.0, 0.0, 0.0),
		"AP_Chasm",
		Vector2(24.0, 12.0),
		PackedFloat32Array([0.55, 1.00, 1.00, 0.90, 0.50]),
		PackedStringArray(["WaterBus", "WindBus"]),
		"北侧残垣山墙挑板跳台与水面切面护坦；W0 枯水露堤升至 0.85，W3 高水降至 0.40"
	)
	_water_plane_n = _build_reservoir_chasm_transition(p_n_e0, 1.0)

	# 2. F30_S_E0: 南侧 (18.0, 0.0, 40.0)
	var p_s_e0 := _create_port(
		ports_root,
		"F30_S_E0",
		"S",
		"E0(0m)",
		Vector3(18.0, 0.0, 40.0),
		"AP_Chasm",
		Vector2(24.0, 12.0),
		PackedFloat32Array([0.55, 1.00, 1.00, 0.90, 0.50]),
		PackedStringArray(["WaterBus", "WindBus"]),
		"南侧重力坝弧形护坦翼墙与半沉防浪堤；W0 枯水露堤升至 0.85，W3 高水降至 0.40"
	)
	_water_plane_s = _build_reservoir_chasm_transition(p_s_e0, -1.0)

	# 3. F30_E_E1: 东侧 (36.0, 4.0, 20.0)
	var p_e_e1 := _create_port(
		ports_root,
		"F30_E_E1",
		"E",
		"E1(+4m)",
		Vector3(36.0, 4.0, 20.0),
		"AP_Nave",
		Vector2(12.0, 8.0),
		PackedFloat32Array([0.95, 1.00, 1.00, 0.90, 0.70]),
		PackedStringArray(["WaterBus", "OpticPulse"]),
		"东侧高坡屋脊栈道、钟楼配重伸缩木桥与反光镜接口"
	)
	_tower_bridge_e = _build_east_rooftop_nave_transition(p_e_e1)

	# 4. F30_W_Em1: 西侧 (0.0, -4.0, 20.0)
	var p_w_em1 := _create_port(
		ports_root,
		"F30_W_Em1",
		"W",
		"E-1(-4m)",
		Vector3(0.0, -4.0, 20.0),
		"AP_Chasm",
		Vector2(16.0, 12.0),
		PackedFloat32Array([0.25, 0.95, 0.90, 0.85, 0.10]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"西侧水下石板村街与半淹石桥拱口；W0 枯水排空时 nav 跃升至 0.90"
	)
	_water_plane_w = _build_submerged_street_chasm_transition(p_w_em1)

	# 5. F30_UP_E3: 顶面露天 (18.0, 12.0, 20.0)
	var p_up_e3 := _create_port(
		ports_root,
		"F30_UP_E3",
		"UP",
		"E3(+12m)",
		Vector3(18.0, 12.0, 20.0),
		"AP_Shaft",
		Vector2(24.0, 24.0),
		PackedFloat32Array([0.00, 1.00, 1.00, 0.95, 1.00]),
		PackedStringArray(["WindBus", "OpticPulse"]),
		"24x24m 露天月光雾海天口与钟楼顶信号反光口"
	)
	_build_open_reservoir_shaft_transition(p_up_e3)


func _create_port(
	parent: Node3D,
	port_id: String,
	face: String,
	elevation_tag: String,
	pos: Vector3,
	aperture_family: String,
	aperture_size: Vector2,
	conductance: PackedFloat32Array,
	buses: PackedStringArray,
	dynamic_note: String
) -> Marker3D:
	var port: Marker3D = LiminalPort3DScript.new()
	port.name = port_id
	port.position = pos
	port.set("port_id", port_id)
	port.set("face", face)
	port.set("elevation_tag", elevation_tag)
	port.set("aperture_family", aperture_family)
	port.set("aperture_size", aperture_size)
	port.set("conductance", conductance)
	port.set("buses", buses)
	port.set("dynamic_note", dynamic_note)
	parent.add_child(port)
	_ports[port_id] = port
	return port


func _build_reservoir_chasm_transition(port: Marker3D, inward_z: float) -> MeshInstance3D:
	var wall_mat := F30Materials.wet_rubble_stone_wall()
	var roof_mat := F30Materials.rain_slate_roof_tile()
	var ridge_mat := F30Materials.weathered_limestone_ridge()
	var timber_mat := F30Materials.aged_timber_bridge()
	var brass_mat := F30Materials.brass_mooring_ring()
	var gauge_mat := F30Materials.white_porcelain_water_gauge()
	var water_mat := F30Materials.dark_cyan_reservoir_water()
	var lamp_mat := F30Materials.warm_lantern_glass()

	# 残垣山墙挑板跳台（将斜屋面转平直 E0 门槛，1.20m 平顶碰撞）
	_add_box_mesh(
		port,
		"GableTimberJumpPlatform",
		Vector3(8.0, 0.50, 2.2),
		Vector3(0.0, -0.25, inward_z * 1.1),
		timber_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"LimestoneStepCoping",
		Vector3(7.6, 0.16, 0.36),
		Vector3(0.0, 0.08, inward_z * 2.05),
		ridge_mat,
		false
	)

	# 两侧乱石山墙翼墩 + 石板瓦檐 + 黄铜系缆环 + 白瓷水位牌 + 浮标风灯
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"RubbleGableWing_" + ("R" if side > 0.0 else "L"),
			Vector3(2.0, 5.2, 2.6),
			Vector3(side * 11.4, 2.4, inward_z * 1.3),
			wall_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"SlateEaveCap_" + ("R" if side > 0.0 else "L"),
			Vector3(2.4, 0.36, 2.9),
			Vector3(side * 11.4, 5.15, inward_z * 1.3),
			roof_mat,
			false
		)
		_add_cyl_mesh(
			port,
			"BrassMooringRing_" + ("R" if side > 0.0 else "L"),
			0.18,
			0.18,
			0.12,
			Vector3(side * 10.35, 0.85, inward_z * 1.2),
			brass_mat,
			false
		)
		_add_box_mesh(
			port,
			"PorcelainWaterGauge_" + ("R" if side > 0.0 else "L"),
			Vector3(0.14, 2.8, 0.28),
			Vector3(side * 10.35, 1.4, inward_z * 2.1),
			gauge_mat,
			false
		)
		_add_box_mesh(
			port,
			"BuoyWindLantern_" + ("R" if side > 0.0 else "L"),
			Vector3(0.28, 0.36, 0.28),
			Vector3(side * 4.2, 0.55, inward_z * 1.4),
			lamp_mat,
			false
		)

	# 端口冷青深水面（单块小 AABB <= 24m，零阴影）
	var water := _add_box_mesh(
		port,
		"ReservoirWaterSill",
		Vector3(22.4, 0.18, 3.0),
		Vector3(0.0, -0.35, inward_z * 1.6),
		water_mat,
		false
	)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return water


func _build_east_rooftop_nave_transition(port: Marker3D) -> Node3D:
	var wall_mat := F30Materials.wet_rubble_stone_wall()
	var ridge_mat := F30Materials.weathered_limestone_ridge()
	var roof_mat := F30Materials.rain_slate_roof_tile()
	var timber_mat := F30Materials.aged_timber_bridge()
	var iron_mat := F30Materials.weathered_iron_hardware()
	var mirror_mat := F30Materials.flood_beacon_mirror()

	# 东侧 E1 高坡屋脊主廊门槛（平顶 1.20m 以上防滑刚体）
	_add_box_mesh(
		port,
		"EastRidgeThreshold",
		Vector3(2.4, 0.55, 12.0),
		Vector3(-1.2, -0.28, 0.0),
		roof_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"LimestoneRidgeWalk",
		Vector3(0.45, 0.18, 11.6),
		Vector3(-2.15, 0.09, 0.0),
		ridge_mat,
		false
	)

	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"EastBelfryPier_" + ("S" if side > 0.0 else "N"),
			Vector3(1.8, 7.6, 1.4),
			Vector3(-0.95, 3.8, side * 6.4),
			wall_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"IronBracket_" + ("S" if side > 0.0 else "N"),
			Vector3(1.2, 0.30, 0.30),
			Vector3(-1.85, 3.2, side * 5.65),
			iron_mat,
			false
		)

	# 钟楼反光信号镜座（W3 高水位向 F06/F25 输 OpticPulse）
	_add_box_mesh(
		port,
		"FloodBeaconMirror",
		Vector3(0.35, 1.1, 1.1),
		Vector3(-1.4, 6.2, -5.2),
		mirror_mat,
		false
	)

	# 钟楼配重伸缩木桥（I0/I1/I2 随水位伸展）
	var bridge := Node3D.new()
	bridge.name = "TowerCounterweightBridge"
	bridge.position = Vector3(-2.6, 0.05, 0.0)
	port.add_child(bridge)
	_add_box_mesh(
		bridge,
		"RetractableTimberSpan",
		Vector3(3.6, 0.35, 2.2),
		Vector3.ZERO,
		timber_mat,
		false
	)
	_add_box_mesh(
		bridge,
		"BridgeIronTie",
		Vector3(3.7, 0.12, 0.24),
		Vector3(0.0, 0.20, 0.95),
		iron_mat,
		false
	)
	return bridge


func _build_submerged_street_chasm_transition(port: Marker3D) -> MeshInstance3D:
	var cobble_mat := F30Materials.mossy_cobble_street()
	var wall_mat := F30Materials.wet_rubble_stone_wall()
	var ridge_mat := F30Materials.weathered_limestone_ridge()
	var water_mat := F30Materials.dark_cyan_reservoir_water()
	var gauge_mat := F30Materials.white_porcelain_water_gauge()

	# 水下苔藓石板村街底板（W0 排空后完全可走）
	_add_box_mesh(
		port,
		"MossyCobbleStreetSill",
		Vector3(2.8, 0.60, 16.0),
		Vector3(1.4, -0.30, 0.0),
		cobble_mat,
		build_collision
	)
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"SubmergedHouseWall_" + ("S" if side > 0.0 else "N"),
			Vector3(2.6, 11.2, 1.6),
			Vector3(1.3, 5.4, side * 8.4),
			wall_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"StreetCurbStone_" + ("S" if side > 0.0 else "N"),
			Vector3(2.6, 0.26, 0.42),
			Vector3(1.3, 0.13, side * 7.4),
			ridge_mat,
			false
		)

	_add_box_mesh(
		port,
		"StreetFloodGauge",
		Vector3(0.28, 3.6, 0.14),
		Vector3(1.2, 2.2, -7.55),
		gauge_mat,
		false
	)

	var water := _add_box_mesh(
		port,
		"SubmergedStreetWater",
		Vector3(2.6, 0.22, 15.2),
		Vector3(1.4, 3.8, 0.0),
		water_mat,
		false
	)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return water


func _build_open_reservoir_shaft_transition(port: Marker3D) -> void:
	var iron_mat := F30Materials.weathered_iron_hardware()
	var ridge_mat := F30Materials.weathered_limestone_ridge()

	# 24×24m 露天月光雾海天口标识角柱（零碰撞、零阴影）
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var marker := _add_box_mesh(
				port,
				"SkyShaftCorner_%d_%d" % [int(sx), int(sz)],
				Vector3(0.65, 0.45, 0.65),
				Vector3(sx * 12.0, 0.0, sz * 12.0),
				iron_mat if sx > 0.0 else ridge_mat,
				false
			)
			marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_box_mesh(
	parent: Node3D,
	mesh_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	with_collision: bool
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

	if with_collision:
		var body := StaticBody3D.new()
		body.name = mesh_name + "_Col"
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)

	return mi


func _add_cyl_mesh(
	parent: Node3D,
	mesh_name: String,
	top_radius: float,
	bottom_radius: float,
	height: float,
	pos: Vector3,
	mat: Material,
	with_collision: bool
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = top_radius
	cyl.bottom_radius = bottom_radius
	cyl.height = height
	cyl.radial_segments = 12
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

	if with_collision:
		var body := StaticBody3D.new()
		body.name = mesh_name + "_Col"
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = maxf(top_radius, bottom_radius)
		shape.height = height
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)

	return mi


## 根据水库水位档位 water_tier (0=W0枯水排空露村街, 1=W1 1.2m, 2=W2 2.4m常水位, 3=W3 4.0m高水位)
## 动态更新 F30_W_Em1、F30_N_E0、F30_S_E0 导通率并发射 port_conductance_changed 信号。
func set_water_state(water_tier: int) -> Array[Dictionary]:
	return _apply_water_state_internal(water_tier, true)


func update_dynamic_conductance(water_tier: int) -> Array[Dictionary]:
	return _apply_water_state_internal(water_tier, true)


func _apply_water_state_internal(water_tier: int, emit_signals: bool) -> Array[Dictionary]:
	_current_water_tier = clampi(water_tier, 0, 3)

	var has_water: bool = (_current_water_tier > 0)
	var e0_water_y: float = -1.2 + float(_current_water_tier) * 0.45
	if _water_plane_n != null:
		_water_plane_n.visible = has_water
		_water_plane_n.position.y = e0_water_y
	if _water_plane_s != null:
		_water_plane_s.visible = has_water
		_water_plane_s.position.y = e0_water_y
	if _water_plane_w != null:
		_water_plane_w.visible = has_water
		_water_plane_w.position.y = 1.0 + float(_current_water_tier) * 1.1

	if _tower_bridge_e != null:
		var ext: float = 0.0
		if _current_water_tier >= 3:
			ext = -3.2
		elif _current_water_tier == 2:
			ext = -1.6
		_tower_bridge_e.position.x = -2.2 + ext
		_tower_bridge_e.visible = (_current_water_tier >= 2)

	var ns_cond := PackedFloat32Array([0.55, 1.00, 1.00, 0.90, 0.50])
	var w_cond := PackedFloat32Array([0.25, 0.95, 0.90, 0.85, 0.10])
	var ns_note := "W2 常水位半沉屋顶跳岛与浮木排通行"
	var w_note := "W2 水下石板村街半淹，需涉水或绕行屋脊"

	if _current_water_tier == 0:
		ns_cond = PackedFloat32Array([0.85, 1.00, 1.00, 0.92, 0.35])
		w_cond = PackedFloat32Array([0.90, 0.98, 0.95, 0.90, 0.10])
		ns_note = "W0 枯水露底，防浪堤与干涸石堤全线可走"
		w_note = "W0 枯水排空，干涸石板村街与广场井口完全开放（nav=0.90）"
	elif _current_water_tier == 1:
		ns_cond = PackedFloat32Array([0.70, 1.00, 1.00, 0.90, 0.45])
		w_cond = PackedFloat32Array([0.55, 0.96, 0.92, 0.88, 0.10])
		ns_note = "W1 低水位，浅滩石桥与低屋顶半露"
		w_note = "W1 浅滩涉水道（深 0.3m）可减速通行"
	elif _current_water_tier >= 3:
		ns_cond = PackedFloat32Array([0.40, 1.00, 1.00, 0.90, 0.65])
		w_cond = PackedFloat32Array([0.15, 0.90, 0.85, 0.82, 0.15])
		ns_note = "W3 满水洪峰仅露高屋脊跳岛，钟楼配重桥全伸接通最高脊线"
		w_note = "W3 村街深淹封锁，仅余暗涵向 F31 输水 W2"

	_apply_port_state("F30_N_E0", ns_cond, ns_note, emit_signals)
	_apply_port_state("F30_S_E0", ns_cond, ns_note, emit_signals)
	_apply_port_state("F30_W_Em1", w_cond, w_note, emit_signals)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"water_tier": _current_water_tier,
		})
	return snapshot


func _apply_port_state(
	port_id: String,
	conductance: PackedFloat32Array,
	note: String,
	emit_signals: bool
) -> void:
	if not _ports.has(port_id):
		return
	var port: Marker3D = _ports[port_id]
	port.set("conductance", conductance)
	port.set("dynamic_note", note)
	if emit_signals:
		var cond_arr: Array = []
		for v: float in conductance:
			cond_arr.append(v)
		port_conductance_changed.emit(port_id, cond_arr)
