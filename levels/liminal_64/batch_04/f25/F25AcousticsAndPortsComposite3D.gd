@tool
class_name F25AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F25 · 地下玻璃水族馆（S02-09，吸收 S08-01 割边）
## SA-08：声学混响区（REV_2, RT60=2.7s）与 6 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..24m], Y in [-8..+8m], Z in [0..36m]。

const F25Materials := preload("res://levels/liminal_64/batch_04/f25/F25Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const ENVELOPE_SIZE := Vector3(24.0, 16.0, 36.0)

@export_enum("A_Canonical", "B_FloodedBulkheadD2W3", "C_ShatteredDryTankSaltFlood") var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint() and is_inside_tree():
			rebuild()

@export var build_collision: bool = true:
	set(value):
		build_collision = value
		if Engine.is_editor_hint() and is_inside_tree():
			rebuild()

var _ports: Dictionary = {}
var _bulkhead_e: Node3D = null
var _bulkhead_w: Node3D = null
var _oculus_water_pane: MeshInstance3D = null
var _salt_puddle_e: MeshInstance3D = null
var _salt_puddle_w: MeshInstance3D = null
var _current_door_slot: int = 0
var _current_water_tier: int = 1


func shape_key() -> Array:
	return ["f25_acoustics_and_ports", variant_mode, build_collision]


func plan_kind() -> String:
	return "liminal_acoustics_ports"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(24.0, 0.0),
		Vector2(24.0, 36.0),
		Vector2(0.0, 36.0),
	])


func rebuild() -> void:
	_clear_generated_children()
	_ports.clear()
	_bulkhead_e = null
	_bulkhead_w = null
	_oculus_water_pane = null
	_salt_puddle_e = null
	_salt_puddle_w = null

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()

	match variant_mode:
		1:
			update_dynamic_conductance(2, 3)
		2:
			update_dynamic_conductance(0, 0)
		_:
			update_dynamic_conductance(0, 1)

	mesh_changed()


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
	area.name = "ReverbZone_UndergroundAquarium"
	area.position = Vector3(12.0, 0.0, 18.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_2"
	area.reverb_bus_amount = 0.50
	area.reverb_bus_uniformity = 0.72
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F25")
	area.set_meta(&"reverb_tier", "REV_2")
	area.set_meta(&"rt60_seconds", 2.7)
	area.set_meta(&"room_size", 0.73)
	area.set_meta(&"damping", 0.28)
	area.set_meta(&"wet", 0.50)
	area.set_meta(&"predelay_msec", 42.0)
	area.set_meta(&"noise_floor_dba", 36.0)
	area.set_meta(&"noise_floor_source", "气泵深水鼓泡与滤水管细流底噪")
	area.set_meta(&"terrazzo_footstep_dba", 64.0)
	area.set_meta(&"thick_glass_thud_dba", 79.0)
	area.set_meta(&"valve_waterhammer_dba", 85.0)
	area.set_meta(&"waveguide_sublow_hz", Vector2(30.0, 100.0))

	var shape_node := CollisionShape3D.new()
	shape_node.name = "ReverbBounds"
	var box := BoxShape3D.new()
	box.size = ENVELOPE_SIZE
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
		"F25_ACO_AirPumpBubbles",
		"ambient_floor",
		"气泵深水鼓泡与滤水管细流底噪 (36 dBA)",
		Vector3(12.0, 1.5, 18.0),
		36.0
	)
	_add_acoustic_anchor(
		root,
		"F25_ACO_GlassMembraneWaveguide",
		"waveguide_glass",
		"厚浇铸玻璃膜共振与受压闷响 30-100Hz (79 dBA)",
		Vector3(6.5, 0.5, 18.0),
		79.0
	)
	_add_acoustic_anchor(
		root,
		"F25_ACO_ValveWaterHammer",
		"transient_source",
		"循环水主渠阀门骤闭水击瞬态 (85 dBA)",
		Vector3(12.0, -3.5, 32.0),
		85.0
	)
	_add_acoustic_anchor(
		root,
		"F25_ACO_TerrazzoGalleryEcho",
		"acoustic_reflector",
		"水磨石观景长廊脚步混响反射 (64 dBA)",
		Vector3(18.0, 0.2, 18.0),
		64.0
	)
	_add_acoustic_anchor(
		root,
		"F25_ACO_TopFeedingCatwalk",
		"mechanical_source",
		"缸顶投喂栈桥隔舱胶条泄气嘶鸣声源",
		Vector3(12.0, 4.8, 18.0),
		72.0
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

	# 1. F25_E_E0: E / E0(0m)
	var p_e_e0 := _create_port(
		ports_root,
		"F25_E_E0",
		"E",
		"E0(0m)",
		Vector3(24.0, 0.0, 18.0),
		"AP_Nave",
		Vector2(12.0, 8.0),
		PackedFloat32Array([1.00, 0.70, 0.85, 0.80, 0.00]),
		PackedStringArray(["WaterBus", "PressureBus", "OpticPulse"]),
		"东侧主展厅暗调观景廊入口；D2 水密隔舱门闭合时 nav 降至 0.15"
	)
	var e_refs := _build_aquarium_nave_transition(p_e_e0, -1.0)
	_bulkhead_e = e_refs["bulkhead"]
	_salt_puddle_e = e_refs["salt_puddle"]

	# 2. F25_W_E0: W / E0(0m)
	var p_w_e0 := _create_port(
		ports_root,
		"F25_W_E0",
		"W",
		"E0(0m)",
		Vector3(0.0, 0.0, 18.0),
		"AP_Nave",
		Vector2(12.0, 8.0),
		PackedFloat32Array([1.00, 0.70, 0.85, 0.80, 0.00]),
		PackedStringArray(["WaterBus", "PressureBus", "OpticPulse"]),
		"西侧主展厅暗调观景廊出口；D2 水密隔舱门闭合时 nav 降至 0.15"
	)
	var w_refs := _build_aquarium_nave_transition(p_w_e0, 1.0)
	_bulkhead_w = w_refs["bulkhead"]
	_salt_puddle_w = w_refs["salt_puddle"]

	# 3. F25_N_E1: N / E1(+4m)
	var p_n_e1 := _create_port(
		ports_root,
		"F25_N_E1",
		"N",
		"E1(+4m)",
		Vector3(12.0, 4.0, 0.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.90, 0.85, 0.75, 0.85, 0.50]),
		PackedStringArray(["PressureBus", "OpticPulse"]),
		"北侧缸中层投喂栈道与跨缸检修桥接口；W3 满水时优先高架通行"
	)
	_build_feeding_gallery_transition(p_n_e1, 1.0)

	# 4. F25_S_E1: S / E1(+4m)
	var p_s_e1 := _create_port(
		ports_root,
		"F25_S_E1",
		"S",
		"E1(+4m)",
		Vector3(12.0, 4.0, 36.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.90, 0.85, 0.75, 0.85, 0.50]),
		PackedStringArray(["PressureBus", "OpticPulse"]),
		"南侧缸中层投喂栈道与气泵桥接口；W3 满水时优先高架通行"
	)
	_build_feeding_gallery_transition(p_s_e1, -1.0)

	# 5. F25_S_Em1: S / E-1(-4m)
	var p_s_em1 := _create_port(
		ports_root,
		"F25_S_Em1",
		"S",
		"E-1(-4m)",
		Vector3(12.0, -4.0, 36.0),
		"AP_Door",
		Vector2(2.4, 3.2),
		PackedFloat32Array([1.00, 0.60, 0.35, 0.70, 0.00]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"南侧地下砂缸过滤泵房防水暗门（向 F26 泄水联动）"
	)
	_build_pump_room_door_transition(p_s_em1)

	# 6. F25_UP_E2: UP / E2(+8m)
	var p_up_e2 := _create_port(
		ports_root,
		"F25_UP_E2",
		"UP",
		"E2(+8m)",
		Vector3(12.0, 8.0, 18.0),
		"AP_Oculus",
		Vector2(12.0, 8.0),
		PackedFloat32Array([0.00, 0.30, 0.85, 0.45, 0.15]),
		PackedStringArray(["OpticPulse", "WaterBus"]),
		"12x8m 顶置光学水镜缸与采光天窗（W3 折射 OPT_S，W0 直射）"
	)
	_oculus_water_pane = _build_optical_oculus_transition(p_up_e2)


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


func _build_aquarium_nave_transition(port: Marker3D, inward_x: float) -> Dictionary:
	var basalt_mat := F25Materials.wet_basalt_grotto()
	var iron_mat := F25Materials.blackened_cast_iron()
	var terrazzo_mat := F25Materials.grey_terrazzo_floor()
	var marble_mat := F25Materials.pale_marble_coping()
	var verdigris_mat := F25Materials.verdigris_copper_trim()
	var valve_mat := F25Materials.brass_pump_valve()
	var glass_mat := F25Materials.thick_cast_glass()
	var salt_mat := F25Materials.salt_frost_puddle()
	var lamp_mat := F25Materials.gallery_gas_sconce_glow()

	# 水磨石主廊门槛 + 0.50m 磨白大理石止水槛
	_add_box_mesh(
		port,
		"TerrazzoThreshold",
		Vector3(2.4, 0.5, 12.0),
		Vector3(inward_x * 1.2, -0.25, 0.0),
		terrazzo_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"MarbleWaterStopCurb",
		Vector3(0.50, 0.14, 11.6),
		Vector3(inward_x * 0.25, 0.07, 0.0),
		marble_mat,
		false
	)

	# 两侧青铜铆接双层水密观察框（吸收弧面缸壁与平墙交线）
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"BasaltGrottoPier_" + ("S" if side > 0.0 else "N"),
			Vector3(2.2, 8.2, 1.4),
			Vector3(inward_x * 1.1, 4.1, side * 6.5),
			basalt_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"CastIronRibFrame_" + ("S" if side > 0.0 else "N"),
			Vector3(0.55, 8.0, 0.55),
			Vector3(inward_x * 0.45, 4.0, side * 5.75),
			iron_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"VerdigrisSealTrim_" + ("S" if side > 0.0 else "N"),
			Vector3(0.18, 7.6, 0.22),
			Vector3(inward_x * 0.8, 3.8, side * 5.45),
			verdigris_mat,
			false
		)
		# 肋柱铜质水尺与煤气壁灯
		_add_box_mesh(
			port,
			"BrassWaterGauge_" + ("S" if side > 0.0 else "N"),
			Vector3(0.12, 3.2, 0.24),
			Vector3(inward_x * 1.6, 2.2, side * 5.75),
			valve_mat,
			false
		)
		_add_box_mesh(
			port,
			"GalleryGasSconce_" + ("S" if side > 0.0 else "N"),
			Vector3(0.24, 0.34, 0.24),
			Vector3(inward_x * 1.2, 3.3, side * 5.5),
			lamp_mat,
			false
		)

		# 侧翼观景厚玻璃压框（玻璃零阴影）
		var side_glass := _add_box_mesh(
			port,
			"ViewingGlassPanel_" + ("S" if side > 0.0 else "N"),
			Vector3(0.28, 6.2, 1.6),
			Vector3(inward_x * 2.0, 3.6, side * 6.5),
			glass_mat,
			false
		)
		side_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 拱门上横梁
	_add_box_mesh(
		port,
		"WatertightPortalHeader",
		Vector3(2.2, 0.75, 13.8),
		Vector3(inward_x * 1.1, 8.15, 0.0),
		iron_mat,
		build_collision
	)

	# 弧形防水隔舱滑门（D0=开启让出, D1=半步 4m, D2=闭合水密）
	var bulkhead := Node3D.new()
	bulkhead.name = "WatertightBulkheadDoor"
	bulkhead.position = Vector3(inward_x * 0.85, 3.8, -8.0)
	port.add_child(bulkhead)
	_add_box_mesh(
		bulkhead,
		"BulkheadSteelLeaf",
		Vector3(0.42, 7.4, 7.8),
		Vector3.ZERO,
		iron_mat,
		false
	)
	_add_box_mesh(
		bulkhead,
		"BulkheadCopperSeal",
		Vector3(0.48, 7.2, 0.35),
		Vector3(0.0, 0.0, 3.85),
		verdigris_mat,
		false
	)
	_add_cyl_mesh(
		bulkhead,
		"BulkheadLatchWheel",
		0.32,
		0.32,
		0.16,
		Vector3(inward_x * 0.28, -1.6, 2.2),
		valve_mat,
		false
	)

	# 破缸冷海水咸水洼与白盐霜（C_ShatteredDryTankSaltFlood 可见）
	var puddle := _add_box_mesh(
		port,
		"SaltFrostPuddle",
		Vector3(2.2, 0.06, 10.8),
		Vector3(inward_x * 1.1, 0.04, 0.0),
		salt_mat,
		false
	)
	puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puddle.visible = false

	return {"bulkhead": bulkhead, "salt_puddle": puddle}


func _build_feeding_gallery_transition(port: Marker3D, inward_z: float) -> void:
	var iron_mat := F25Materials.blackened_cast_iron()
	var marble_mat := F25Materials.pale_marble_coping()
	var verdigris_mat := F25Materials.verdigris_copper_trim()
	var basalt_mat := F25Materials.wet_basalt_grotto()
	var valve_mat := F25Materials.brass_pump_valve()

	# 缸顶投喂栈桥门槛与 45° 磨白大理石护沿
	_add_box_mesh(
		port,
		"FeedingCatwalkDeck",
		Vector3(6.0, 0.42, 2.2),
		Vector3(0.0, -0.21, inward_z * 1.1),
		iron_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"PaleMarbleCoping",
		Vector3(5.8, 0.16, 0.38),
		Vector3(0.0, 0.08, inward_z * 2.0),
		marble_mat,
		false
	)

	# 两侧承压钢柱与留 1.2m 铰链破口的铜栏
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"GalleryColumn_" + ("R" if side > 0.0 else "L"),
			Vector3(0.95, 4.2, 1.4),
			Vector3(side * 3.3, 2.1, inward_z * 0.9),
			basalt_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"CopperHandrail_" + ("R" if side > 0.0 else "L"),
			Vector3(0.14, 1.05, 1.8),
			Vector3(side * 2.45, 0.55, inward_z * 1.1),
			verdigris_mat,
			false
		)

	_add_box_mesh(
		port,
		"GalleryHeaderBeam",
		Vector3(7.4, 0.48, 1.4),
		Vector3(0.0, 4.15, inward_z * 0.9),
		iron_mat,
		build_collision
	)
	_add_cyl_mesh(
		port,
		"AirLineBrassValve",
		0.20,
		0.20,
		0.14,
		Vector3(2.6, 1.4, inward_z * 1.2),
		valve_mat,
		false
	)


func _build_pump_room_door_transition(port: Marker3D) -> void:
	var iron_mat := F25Materials.blackened_cast_iron()
	var basalt_mat := F25Materials.wet_basalt_grotto()
	var terrazzo_mat := F25Materials.grey_terrazzo_floor()
	var valve_mat := F25Materials.brass_pump_valve()
	var verdigris_mat := F25Materials.verdigris_copper_trim()

	# 2.4×3.2m 地下过滤泵房防水暗门框与止水门槛
	_add_box_mesh(
		port,
		"PumpDoorSill",
		Vector3(2.6, 0.35, 1.6),
		Vector3(0.0, -0.18, -0.8),
		terrazzo_mat,
		build_collision
	)
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"PumpDoorJamb_" + ("R" if side > 0.0 else "L"),
			Vector3(0.55, 3.4, 1.4),
			Vector3(side * 1.45, 1.7, -0.7),
			basalt_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"WatertightGasket_" + ("R" if side > 0.0 else "L"),
			Vector3(0.12, 3.2, 0.22),
			Vector3(side * 1.16, 1.6, -0.35),
			verdigris_mat,
			false
		)
	_add_box_mesh(
		port,
		"PumpDoorLintel",
		Vector3(3.5, 0.55, 1.5),
		Vector3(0.0, 3.45, -0.7),
		iron_mat,
		build_collision
	)
	_add_cyl_mesh(
		port,
		"SluiceDrainValve",
		0.28,
		0.28,
		0.18,
		Vector3(-1.35, 1.35, -1.45),
		valve_mat,
		false
	)


func _build_optical_oculus_transition(port: Marker3D) -> MeshInstance3D:
	var iron_mat := F25Materials.blackened_cast_iron()
	var glass_mat := F25Materials.thick_cast_glass()
	var water_mat := F25Materials.aquarium_deep_water()
	var verdigris_mat := F25Materials.verdigris_copper_trim()

	# 12×8m 顶置光学水镜缸采光天窗钢框
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"OculusBeamNS_" + ("S" if side > 0.0 else "N"),
			Vector3(12.6, 0.55, 0.65),
			Vector3(0.0, 0.0, side * 4.25),
			iron_mat,
			false
		)
		_add_box_mesh(
			port,
			"OculusBeamEW_" + ("E" if side > 0.0 else "W"),
			Vector3(0.65, 0.55, 8.6),
			Vector3(side * 6.25, 0.0, 0.0),
			iron_mat,
			false
		)
		_add_box_mesh(
			port,
			"PrismLightChute_" + ("E" if side > 0.0 else "W"),
			Vector3(0.24, 0.24, 7.6),
			Vector3(side * 5.65, -0.35, 0.0),
			verdigris_mat,
			false
		)

	# 采光井底厚浇铸玻璃板（零阴影、零遮挡）
	var glass_pane := _add_box_mesh(
		port,
		"OculusCastGlass",
		Vector3(11.8, 0.22, 7.8),
		Vector3(0.0, -0.18, 0.0),
		glass_mat,
		false
	)
	glass_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 顶置光学水镜缸水体（W0 排空隐藏，W1-W3 可见折射）
	var water_pane := _add_box_mesh(
		port,
		"OpticalTankWaterLayer",
		Vector3(11.6, 0.45, 7.6),
		Vector3(0.0, 0.18, 0.0),
		water_mat,
		false
	)
	water_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return water_pane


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


## 根据弧形防水隔舱滑门档位 door_slot (0=D0全开, 1=D1半步4m, 2=D2水密闭合)
## 与水缸水位档位 water_tier (0=W0排空直射, 1=W1 1.2m, 2=W2 2.4m, 3=W3 4.0m满水折射)
## 动态更新 6 端口导通率与隔舱门位置。
## 注意：严格不调用 mesh_changed()，避免触发重建环警告。
func update_dynamic_conductance(door_slot: int, water_tier: int) -> Array[Dictionary]:
	_current_door_slot = clampi(door_slot, 0, 2)
	_current_water_tier = clampi(water_tier, 0, 3)

	# 隔舱滑门单步 4.0m：D0=-8.0m(完全让出), D1=-4.0m(半步), D2=0.0m(水密闭合)
	var door_z: float = -8.0 + float(_current_door_slot) * 4.0
	if _bulkhead_e != null:
		_bulkhead_e.position.z = door_z
	if _bulkhead_w != null:
		_bulkhead_w.position.z = door_z

	if _oculus_water_pane != null:
		_oculus_water_pane.visible = (_current_water_tier > 0)

	var salt_flood: bool = (variant_mode == 2)
	if _salt_puddle_e != null:
		_salt_puddle_e.visible = salt_flood
	if _salt_puddle_w != null:
		_salt_puddle_w.visible = salt_flood

	var e0_cond := PackedFloat32Array([1.00, 0.70, 0.85, 0.80, 0.00])
	var e1_cond := PackedFloat32Array([0.90, 0.85, 0.75, 0.85, 0.50])
	var em1_cond := PackedFloat32Array([1.00, 0.60, 0.35, 0.70, 0.00])
	var up_cond := PackedFloat32Array([0.00, 0.30, 0.85, 0.45, 0.15])

	var e0_note := "D0 隔舱全开，水磨石主廊常通"
	var e1_note := "E1 缸顶投喂栈道常通"
	var em1_note := "E-1 砂缸过滤泵房防水暗门常通"
	var up_note := "顶置光学水镜缸 W%d 状态" % _current_water_tier

	if salt_flood:
		e0_cond = PackedFloat32Array([0.45, 0.65, 0.75, 0.85, 0.05])
		em1_cond = PackedFloat32Array([0.85, 0.60, 0.35, 0.75, 0.00])
		e0_note = "4号缸破壁冷海水漫廊，白盐霜咬死相邻铜闩（触发 H5）"
		em1_note = "破壁直穿地下泵房控制室"
	elif _current_door_slot == 2:
		e0_cond = PackedFloat32Array([0.15, 0.10, 0.25, 0.25, 0.00])
		e1_cond = PackedFloat32Array([0.95, 0.85, 0.78, 0.85, 0.50])
		e0_note = "D2 弧形水密隔舱门闭合，底层阻断并开放 E1 高架栈道"
		e1_note = "D2 防水闭合，高架投喂栈道作为主通道"
	elif _current_door_slot == 1:
		e0_cond = PackedFloat32Array([0.60, 0.45, 0.55, 0.55, 0.00])
		e0_note = "D1 隔舱门半步（4m）收窄通行"

	if _current_water_tier >= 3:
		up_cond = PackedFloat32Array([0.00, 0.20, 0.65, 0.40, 0.15])
		em1_cond[0] = minf(em1_cond[0], 0.75)
		up_note = "W3 满水折射偏转，向 F31 输出 OPT_S"
	elif _current_water_tier == 0:
		up_cond = PackedFloat32Array([0.00, 0.45, 0.95, 0.60, 0.15])
		up_note = "W0 干缸直射 OpticPulse 激活底部光电锁，向 F26 泄水"

	_apply_port_state("F25_E_E0", e0_cond, e0_note)
	_apply_port_state("F25_W_E0", e0_cond, e0_note)
	_apply_port_state("F25_N_E1", e1_cond, e1_note)
	_apply_port_state("F25_S_E1", e1_cond, e1_note)
	_apply_port_state("F25_S_Em1", em1_cond, em1_note)
	_apply_port_state("F25_UP_E2", up_cond, up_note)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"door_slot": _current_door_slot,
			"water_tier": _current_water_tier,
		})
	return snapshot


func sync_ports_for_state(door_slot: int, water_tier: int) -> Array[Dictionary]:
	return update_dynamic_conductance(door_slot, water_tier)


func _apply_port_state(port_id: String, conductance: PackedFloat32Array, note: String) -> void:
	if not _ports.has(port_id):
		return
	var port: Marker3D = _ports[port_id]
	port.set("conductance", conductance)
	port.set("dynamic_note", note)
