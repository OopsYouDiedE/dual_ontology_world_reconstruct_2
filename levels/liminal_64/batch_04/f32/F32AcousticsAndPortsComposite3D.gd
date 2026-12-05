@tool
class_name F32AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F32 · 克利希溢流堰与分水闸巨厅（S05-06，吸收 S05-01）
## SA-08：声学混响区（REV_3, RT60=4.5s）与 8 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..28m], Y in [-8..+8m], Z in [0..40m]。

signal port_conductance_changed(port_id: String, conductance: Array)

const F32Materials := preload("res://levels/liminal_64/batch_04/f32/F32Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const REVERB_VOLUME_SIZE := Vector3(28.0, 16.0, 40.0)

@export_enum("A_CanonicalClichyWeir", "B_MasterDispatchP3Active", "C_EmergencyDrainW0Bypass") var variant_mode: int = 0:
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
var _sluice_gates: Dictionary = {}
var _status_lamps: Dictionary = {}
var _canal_waters: Dictionary = {}
var _current_dispatch_mode: int = 0


func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_local_transform(true)
	if _try_bind_existing_children():
		_built_inputs = input_hash()
		Queue.remember(self)
		_apply_dispatch_state_internal(variant_mode, false)
		return
	super._ready()


func shape_key() -> Array:
	return ["f32_acoustics_and_ports", variant_mode, build_collision]


func plan_kind() -> String:
	return "liminal_acoustics_ports"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(28.0, 0.0),
		Vector2(28.0, 40.0),
		Vector2(0.0, 40.0),
	])


func rebuild() -> void:
	_clear_generated_children()
	_ports.clear()
	_sluice_gates.clear()
	_status_lamps.clear()
	_canal_waters.clear()

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()
	_apply_dispatch_state_internal(variant_mode, false)


func _try_bind_existing_children() -> bool:
	var reverb_node := get_node_or_null("ReverbZone_ClichyWeirHall")
	var ports_root := get_node_or_null("LiminalPorts")
	if reverb_node == null or ports_root == null:
		return false

	_ports.clear()
	_sluice_gates.clear()
	_status_lamps.clear()
	_canal_waters.clear()

	var expected_ids: Array[String] = [
		"F32_N_Em1",
		"F32_S_Em1",
		"F32_E_Em1",
		"F32_W_Em1",
		"F32_N_E0",
		"F32_S_E0",
		"F32_E_E1",
		"F32_UP_E2",
	]
	for pid: String in expected_ids:
		var p := ports_root.get_node_or_null(pid) as Marker3D
		if p == null:
			return false
		_ports[pid] = p

	for cid: String in ["F32_N_Em1", "F32_S_Em1", "F32_E_Em1", "F32_W_Em1"]:
		var gate := ports_root.get_node_or_null(cid + "/RadialSluiceGate") as Node3D
		var lamp := ports_root.get_node_or_null(cid + "/HydraulicStatusLamp") as MeshInstance3D
		var water := ports_root.get_node_or_null(cid + "/CanalWaterSill") as MeshInstance3D
		if gate != null:
			_sluice_gates[cid] = gate
		if lamp != null:
			_status_lamps[cid] = lamp
		if water != null:
			_canal_waters[cid] = water
	return true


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
	area.name = "ReverbZone_ClichyWeirHall"
	area.position = Vector3(14.0, 0.0, 20.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_3"
	area.reverb_bus_amount = 0.60
	area.reverb_bus_uniformity = 0.78
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F32")
	area.set_meta(&"reverb_tier", "REV_3")
	area.set_meta(&"rt60", 4.5)
	area.set_meta(&"rt60_seconds", 4.5)
	area.set_meta(&"room_size", 0.91)
	area.set_meta(&"damping", 0.44)
	area.set_meta(&"wet", 0.60)
	area.set_meta(&"predelay_msec", 112.0)
	area.set_meta(&"noise_floor_dba", 50.0)
	area.set_meta(&"noise_floor_source", "溢流堰宽带洪流咆哮与铸铁闸门受压震颤底噪")
	area.set_meta(&"grating_step_dba", 76.0)
	area.set_meta(&"worm_gear_screech_dba", 89.0)
	area.set_meta(&"flood_crest_roar_dba", 95.0)
	area.set_meta(&"waveguide_surge_hz", Vector2(30.0, 90.0))
	area.set_meta(&"waveguide_metal_hz", Vector2(2500.0, 5500.0))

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
		"F32_ACO_WeirTorrentFloor",
		"ambient_floor",
		"溢流堰宽带洪流咆哮与铸铁闸门震颤底噪 (50 dBA)",
		Vector3(14.0, -2.5, 20.0),
		50.0
	)
	_add_acoustic_anchor(
		root,
		"F32_ACO_WormGearActuator",
		"mechanical_source",
		"齿条蜗杆闭闸尖啸与分水铜铃前兆 (89 dBA)",
		Vector3(14.0, 3.8, 20.0),
		89.0
	)
	_add_acoustic_anchor(
		root,
		"F32_ACO_FloodCrestRoar",
		"transient_source",
		"洪峰过堰雷鸣瞬态 (95 dBA)",
		Vector3(14.0, -3.5, 34.0),
		95.0
	)
	_add_acoustic_anchor(
		root,
		"F32_ACO_TrunkCulvertWaveguide",
		"waveguide_culvert",
		"多支路砖拱主干暗渠 30-90Hz 洪峰提前 8-12s 预警波导",
		Vector3(14.0, -4.0, 6.0),
		78.0
	)
	_add_acoustic_anchor(
		root,
		"F32_ACO_CatwalkMetalWaveguide",
		"waveguide_vault",
		"铁栈道 2.5-5.5kHz 金属撞击沿砖拱直传控制室 (76 dBA)",
		Vector3(24.0, 4.2, 20.0),
		76.0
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

	# 1. F32_N_Em1: N / E-1(-4m) -> 北向 F25 主干渠
	var p_n_em1 := _create_port(
		ports_root,
		"F32_N_Em1",
		"N",
		"E-1(-4m)",
		Vector3(14.0, -4.0, 0.0),
		"AP_Chasm",
		Vector2(16.0, 12.0),
		PackedFloat32Array([0.55, 1.00, 0.85, 1.00, 0.25]),
		PackedStringArray(["WaterBus", "PressureBus", "ClockPulse"]),
		"北向 F25 铸铁弧形分水闸与进水隧洞口"
	)
	_build_sluice_canal_transition(p_n_em1, Vector3(0.0, 0.0, 1.0), 16.0, 12.0)

	# 2. F32_S_Em1: S / E-1(-4m) -> 南向 F30 尾水深槽
	var p_s_em1 := _create_port(
		ports_root,
		"F32_S_Em1",
		"S",
		"E-1(-4m)",
		Vector3(14.0, -4.0, 40.0),
		"AP_Chasm",
		Vector2(16.0, 12.0),
		PackedFloat32Array([0.55, 1.00, 0.85, 1.00, 0.25]),
		PackedStringArray(["WaterBus", "PressureBus", "ClockPulse"]),
		"南向 F30 尾水深槽与铸铁弧形分水闸口"
	)
	_build_sluice_canal_transition(p_s_em1, Vector3(0.0, 0.0, -1.0), 16.0, 12.0)

	# 3. F32_E_Em1: E / E-1(-4m) -> 东向 F29 暗渠
	var p_e_em1 := _create_port(
		ports_root,
		"F32_E_Em1",
		"E",
		"E-1(-4m)",
		Vector3(28.0, -4.0, 20.0),
		"AP_Nave",
		Vector2(12.0, 8.0),
		PackedFloat32Array([0.65, 0.95, 0.80, 1.00, 0.20]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"东向 F29 分水暗渠与铸铁闸门槽石墩"
	)
	_build_sluice_canal_transition(p_e_em1, Vector3(-1.0, 0.0, 0.0), 12.0, 8.0)

	# 4. F32_W_Em1: W / E-1(-4m) -> 西向 F04/F11 水力大环回水
	var p_w_em1 := _create_port(
		ports_root,
		"F32_W_Em1",
		"W",
		"E-1(-4m)",
		Vector3(0.0, -4.0, 20.0),
		"AP_Nave",
		Vector2(12.0, 8.0),
		PackedFloat32Array([0.65, 0.95, 0.80, 1.00, 0.20]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"西向 F04/F11 水力大环回水主干暗渠"
	)
	_build_sluice_canal_transition(p_w_em1, Vector3(1.0, 0.0, 0.0), 12.0, 8.0)

	# 5. F32_N_E0: N / E0(0m)
	var p_n_e0 := _create_port(
		ports_root,
		"F32_N_E0",
		"N",
		"E0(0m)",
		Vector3(14.0, 0.0, 0.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([1.00, 0.90, 0.90, 0.95, 0.45]),
		PackedStringArray(["PressureBus"]),
		"北侧 E0 溢流堰顶岸堤干道与拱顶悬吊防潮挑台"
	)
	_build_weir_gallery_transition(p_n_e0, 1.0)

	# 6. F32_S_E0: S / E0(0m)
	var p_s_e0 := _create_port(
		ports_root,
		"F32_S_E0",
		"S",
		"E0(0m)",
		Vector3(14.0, 0.0, 40.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([1.00, 0.90, 0.90, 0.95, 0.45]),
		PackedStringArray(["PressureBus"]),
		"南侧 E0 溢流堰顶岸堤干道与拱顶悬吊防潮挑台"
	)
	_build_weir_gallery_transition(p_s_e0, -1.0)

	# 7. F32_E_E1: E / E1(+4m)
	var p_e_e1 := _create_port(
		ports_root,
		"F32_E_E1",
		"E",
		"E1(+4m)",
		Vector3(28.0, 4.0, 20.0),
		"AP_Door",
		Vector2(2.4, 3.2),
		PackedFloat32Array([1.00, 0.70, 0.50, 0.85, 0.55]),
		PackedStringArray(["PressureBus", "ClockPulse"]),
		"东侧 E1 齿条手摇闸门操作栈道防洪铁门（联动 S-07 锁闭）"
	)
	_build_control_flood_door_transition(p_e_e1)

	# 8. F32_UP_E2: UP / E2(+8m)
	var p_up_e2 := _create_port(
		ports_root,
		"F32_UP_E2",
		"UP",
		"E2(+8m)",
		Vector3(14.0, 8.0, 20.0),
		"AP_Shaft",
		Vector2(8.0, 8.0),
		PackedFloat32Array([0.00, 0.95, 0.65, 0.90, 1.00]),
		PackedStringArray(["WindBus", "PressureBus"]),
		"8x8m 砖砌扁壳筒拱顶铸铁通风采光竖井"
	)
	_build_vault_vent_shaft_transition(p_up_e2)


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


func _build_sluice_canal_transition(
	port: Marker3D,
	inward_dir: Vector3,
	width: float,
	height: float
) -> void:
	var stone_mat := F32Materials.wet_chiseled_stone()
	var brick_mat := F32Materials.glazed_brick_vault_wall()
	var crest_mat := F32Materials.pale_granite_weir_crest()
	var gate_mat := F32Materials.black_cast_iron_gate()
	var sign_mat := F32Materials.blue_white_enamel_sign()
	var green_mat := F32Materials.hydraulic_status_green()
	var water_mat := F32Materials.dark_rushing_canal_water()
	var wheel_mat := F32Materials.brass_handwheel()

	var along_x: bool = absf(inward_dir.x) > 0.5
	var half_w: float = width * 0.5
	var floor_size := Vector3(2.8, 0.60, width) if along_x else Vector3(width, 0.60, 2.8)
	_add_box_mesh(
		port,
		"CanalInvertFloor",
		floor_size,
		inward_dir * 1.4 + Vector3(0.0, -0.30, 0.0),
		stone_mat,
		build_collision
	)

	# 两侧铸铁分水闸门槽石墩 + 釉面砖衬墙 + 蓝白珐琅方向渠牌
	for side: float in [-1.0, 1.0]:
		var lat := Vector3(0.0, 0.0, side * (half_w + 0.7)) if along_x else Vector3(side * (half_w + 0.7), 0.0, 0.0)
		var pier_size := Vector3(2.4, height, 1.4) if along_x else Vector3(1.4, height, 2.4)
		_add_box_mesh(
			port,
			"SluiceSlotPier_" + ("A" if side > 0.0 else "B"),
			pier_size,
			inward_dir * 1.2 + lat + Vector3(0.0, height * 0.5, 0.0),
			stone_mat,
			build_collision
		)
		var crest_lat := Vector3(0.0, 0.0, side * half_w) if along_x else Vector3(side * half_w, 0.0, 0.0)
		var crest_size := Vector3(2.4, 0.30, 0.45) if along_x else Vector3(0.45, 0.30, 2.4)
		_add_box_mesh(
			port,
			"WeirCrestTrim_" + ("A" if side > 0.0 else "B"),
			crest_size,
			inward_dir * 1.2 + crest_lat + Vector3(0.0, 0.15, 0.0),
			crest_mat,
			false
		)

	var lintel_size := Vector3(2.2, 0.85, width + 2.8) if along_x else Vector3(width + 2.8, 0.85, 2.2)
	_add_box_mesh(
		port,
		"CanalArchHeader",
		lintel_size,
		inward_dir * 1.2 + Vector3(0.0, height + 0.35, 0.0),
		brick_mat,
		build_collision
	)
	var enamel_size := Vector3(0.14, 0.85, 2.4) if along_x else Vector3(2.4, 0.85, 0.14)
	_add_box_mesh(
		port,
		"EnamelDirectionSign",
		enamel_size,
		inward_dir * 2.35 + Vector3(0.0, height - 0.6, 0.0),
		sign_mat,
		false
	)

	# 液压红/绿状态灯
	var lamp := _add_box_mesh(
		port,
		"HydraulicStatusLamp",
		Vector3(0.38, 0.38, 0.38),
		inward_dir * 2.35 + Vector3(0.0, height - 1.45, 0.0),
		green_mat,
		false
	)
	_status_lamps[port.name] = lamp

	# 竖向铸铁弧形分水闸门（0.50m 实心钢板，单步 4.0m 升降）
	var gate := Node3D.new()
	gate.name = "RadialSluiceGate"
	gate.position = inward_dir * 0.9 + Vector3(0.0, 2.5, 0.0)
	port.add_child(gate)
	var leaf_size := Vector3(0.50, 4.8, width - 0.4) if along_x else Vector3(width - 0.4, 4.8, 0.50)
	_add_box_mesh(
		gate,
		"CastIronGateLeaf",
		leaf_size,
		Vector3.ZERO,
		gate_mat,
		false
	)
	_add_cyl_mesh(
		gate,
		"GateRackBrassCap",
		0.22,
		0.22,
		0.18,
		Vector3(0.0, 2.55, 0.0),
		wheel_mat,
		false
	)
	_sluice_gates[port.name] = gate

	# 奔涌主干渠水体（零阴影）
	var water_size := Vector3(2.6, 0.22, width - 0.4) if along_x else Vector3(width - 0.4, 0.22, 2.6)
	var water := _add_box_mesh(
		port,
		"CanalWaterSill",
		water_size,
		inward_dir * 1.4 + Vector3(0.0, 1.8, 0.0),
		water_mat,
		false
	)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_canal_waters[port.name] = water


func _build_weir_gallery_transition(port: Marker3D, inward_z: float) -> void:
	var stone_mat := F32Materials.wet_chiseled_stone()
	var brick_mat := F32Materials.glazed_brick_vault_wall()
	var crest_mat := F32Materials.pale_granite_weir_crest()
	var wheel_mat := F32Materials.brass_handwheel()
	var lamp_mat := F32Materials.warm_gas_lamp_glass()

	# E0 溢流堰顶宽道与磨白花岗岩堰冠
	_add_box_mesh(
		port,
		"WeirGalleryDeck",
		Vector3(6.0, 0.50, 2.2),
		Vector3(0.0, -0.25, inward_z * 1.1),
		stone_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"PaleWeirCrestEdge",
		Vector3(5.8, 0.16, 0.40),
		Vector3(0.0, 0.08, inward_z * 2.0),
		crest_mat,
		false
	)
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"GalleryBrickPier_" + ("R" if side > 0.0 else "L"),
			Vector3(1.1, 4.2, 1.6),
			Vector3(side * 3.35, 2.1, inward_z * 0.8),
			brick_mat,
			build_collision
		)
	_add_box_mesh(
		port,
		"SuspendedDampCanopy",
		Vector3(7.6, 0.55, 1.8),
		Vector3(0.0, 4.2, inward_z * 0.9),
		brick_mat,
		build_collision
	)
	_add_cyl_mesh(
		port,
		"WeirBrassHandwheel",
		0.28,
		0.28,
		0.14,
		Vector3(2.4, 1.25, inward_z * 1.4),
		wheel_mat,
		false
	)
	_add_box_mesh(
		port,
		"GalleryGasLamp",
		Vector3(0.28, 0.36, 0.28),
		Vector3(0.0, 3.65, inward_z * 1.1),
		lamp_mat,
		false
	)


func _build_control_flood_door_transition(port: Marker3D) -> void:
	var stone_mat := F32Materials.wet_chiseled_stone()
	var gate_mat := F32Materials.black_cast_iron_gate()
	var wheel_mat := F32Materials.brass_handwheel()
	var sign_mat := F32Materials.blue_white_enamel_sign()

	# 2.4×3.2m 东侧 E1 齿条闸门操作栈道防洪铁门
	_add_box_mesh(
		port,
		"FloodDoorSill",
		Vector3(1.8, 0.36, 2.6),
		Vector3(-0.9, -0.18, 0.0),
		stone_mat,
		build_collision
	)
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"FloodDoorJamb_" + ("S" if side > 0.0 else "N"),
			Vector3(1.5, 3.4, 0.55),
			Vector3(-0.75, 1.7, side * 1.45),
			stone_mat,
			build_collision
		)
	_add_box_mesh(
		port,
		"FloodDoorIronLintel",
		Vector3(1.5, 0.55, 3.55),
		Vector3(-0.75, 3.45, 0.0),
		gate_mat,
		build_collision
	)
	_add_cyl_mesh(
		port,
		"FloodDoorHandwheel",
		0.26,
		0.26,
		0.14,
		Vector3(-1.55, 1.4, -1.2),
		wheel_mat,
		false
	)
	_add_box_mesh(
		port,
		"ControlRoomEnamelPlate",
		Vector3(0.10, 0.45, 1.2),
		Vector3(-1.55, 3.45, 0.0),
		sign_mat,
		false
	)


func _build_vault_vent_shaft_transition(port: Marker3D) -> void:
	var gate_mat := F32Materials.black_cast_iron_gate()
	var crest_mat := F32Materials.pale_granite_weir_crest()

	# 8×8m 砖砌扁壳筒拱顶铸铁通风采光竖井框（零碰撞、零阴影）
	for side: float in [-1.0, 1.0]:
		var beam_ns := _add_box_mesh(
			port,
			"VentShaftCurbNS_" + ("S" if side > 0.0 else "N"),
			Vector3(8.6, 0.50, 0.55),
			Vector3(0.0, 0.0, side * 4.2),
			gate_mat,
			false
		)
		beam_ns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var beam_ew := _add_box_mesh(
			port,
			"VentShaftCurbEW_" + ("E" if side > 0.0 else "W"),
			Vector3(0.55, 0.50, 8.6),
			Vector3(side * 4.2, 0.0, 0.0),
			crest_mat,
			false
		)
		beam_ew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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


## 根据总分水枢纽调度模式 mode (0=常态均衡分流, 1=F31 P3高压主闸调度, 2=P0/W0紧急排空暗涵)
## 动态更新 8 端口导通率与四向弧形闸门/液压信号灯状态，并发射 port_conductance_changed。
func set_dispatch_state(mode: int) -> Array[Dictionary]:
	return _apply_dispatch_state_internal(mode, true)


func update_dynamic_conductance(mode: int) -> Array[Dictionary]:
	return _apply_dispatch_state_internal(mode, true)


func _apply_dispatch_state_internal(mode: int, emit_signals: bool) -> Array[Dictionary]:
	_current_dispatch_mode = clampi(mode, 0, 2)

	var green_mat := F32Materials.hydraulic_status_green()
	var red_mat := F32Materials.hydraulic_status_red()

	var n_cond := PackedFloat32Array([0.55, 1.00, 0.85, 1.00, 0.25])
	var s_cond := PackedFloat32Array([0.55, 1.00, 0.85, 1.00, 0.25])
	var e_cond := PackedFloat32Array([0.65, 0.95, 0.80, 1.00, 0.20])
	var w_cond := PackedFloat32Array([0.65, 0.95, 0.80, 1.00, 0.20])
	var e1_cond := PackedFloat32Array([1.00, 0.70, 0.50, 0.85, 0.55])

	var n_note := "常态均衡分流，北向 F25 稳态供水"
	var s_note := "常态均衡分流，南向 F30 尾水常流"
	var e_note := "常态均衡分流，东向 F29 暗渠常通"
	var w_note := "常态均衡分流，西向 F04/F11 闭合水力大环 W2"
	var e1_note := "操作栈道防洪铁门解锁常通"

	match _current_dispatch_mode:
		1:
			# P3 主闸调度：北/东升闸强供，南闭抽排 F30(W0)
			_set_canal_visual("F32_N_Em1", 6.5, true, 3.0, red_mat)
			_set_canal_visual("F32_E_Em1", 6.5, true, 2.2, red_mat)
			_set_canal_visual("F32_S_Em1", 2.4, false, 0.5, green_mat)
			_set_canal_visual("F32_W_Em1", 4.5, true, 1.8, green_mat)
			n_cond = PackedFloat32Array([0.25, 0.95, 0.78, 1.00, 0.35])
			e_cond = PackedFloat32Array([0.35, 0.92, 0.75, 1.00, 0.30])
			s_cond = PackedFloat32Array([0.85, 1.00, 0.90, 1.00, 0.20])
			w_cond = PackedFloat32Array([0.65, 0.95, 0.80, 1.00, 0.20])
			e1_cond = PackedFloat32Array([0.85, 0.70, 0.50, 0.88, 0.55])
			n_note = "P3 主闸激活：北闸升 4m 向 F25 强供 W3(4.0m)"
			e_note = "P3 主闸激活：东闸升 4m 向 F29 供水 W2(2.4m)"
			s_note = "P3 主闸激活：南闸落闭抽排 F30(W0)，尾水浅滩可通行"
			w_note = "西闸稳供 W2 维持 F04/F11 大环"
			e1_note = "主闸高压联动（S-07），操作栈道防洪门半限"
		2:
			# P0/W0 紧急排空：四向落闸排空露堰底暗涵捷径
			_set_canal_visual("F32_N_Em1", 2.4, false, 0.2, green_mat)
			_set_canal_visual("F32_S_Em1", 2.4, false, 0.2, green_mat)
			_set_canal_visual("F32_E_Em1", 2.4, false, 0.2, green_mat)
			_set_canal_visual("F32_W_Em1", 2.4, false, 0.2, green_mat)
			n_cond = PackedFloat32Array([0.90, 1.00, 0.92, 1.00, 0.20])
			s_cond = PackedFloat32Array([0.90, 1.00, 0.92, 1.00, 0.20])
			e_cond = PackedFloat32Array([0.90, 0.98, 0.88, 1.00, 0.15])
			w_cond = PackedFloat32Array([0.90, 0.98, 0.88, 1.00, 0.15])
			e1_cond = PackedFloat32Array([0.35, 0.65, 0.40, 0.85, 0.55])
			n_note = "W0 紧急排空：北渠干涸露堰底暗涵捷径（广播 W0 至 F25）"
			s_note = "W0 紧急排空：南渠干涸露堰底暗涵捷径（广播 W0 至 F30）"
			e_note = "W0 紧急排空：东渠干涸露堰底暗涵捷径（广播 W0 至 F29）"
			w_note = "W0 紧急排空：西渠干涸，四向暗涵互通"
			e1_note = "三闸齐闭触发 S-07 映射，高廊防洪铁门机械锁闭"
		_:
			_set_canal_visual("F32_N_Em1", 4.5, true, 1.8, green_mat)
			_set_canal_visual("F32_S_Em1", 4.5, true, 1.8, green_mat)
			_set_canal_visual("F32_E_Em1", 4.5, true, 1.8, green_mat)
			_set_canal_visual("F32_W_Em1", 4.5, true, 1.8, green_mat)

	_apply_port_state("F32_N_Em1", n_cond, n_note, emit_signals)
	_apply_port_state("F32_S_Em1", s_cond, s_note, emit_signals)
	_apply_port_state("F32_E_Em1", e_cond, e_note, emit_signals)
	_apply_port_state("F32_W_Em1", w_cond, w_note, emit_signals)
	_apply_port_state("F32_E_E1", e1_cond, e1_note, emit_signals)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"dispatch_mode": _current_dispatch_mode,
		})
	return snapshot


func _set_canal_visual(
	port_id: String,
	gate_y: float,
	water_vis: bool,
	water_y: float,
	lamp_mat: Material
) -> void:
	if _sluice_gates.has(port_id):
		var gate: Node3D = _sluice_gates[port_id]
		gate.position.y = gate_y
	if _canal_waters.has(port_id):
		var water: MeshInstance3D = _canal_waters[port_id]
		water.visible = water_vis
		water.position.y = water_y
	if _status_lamps.has(port_id):
		var lamp: MeshInstance3D = _status_lamps[port_id]
		lamp.material_override = lamp_mat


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
