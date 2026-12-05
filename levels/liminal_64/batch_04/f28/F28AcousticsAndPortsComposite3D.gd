@tool
class_name F28AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F28 · 五级阶梯船闸（S05-09，吸收 S05-02 连通器）
## SA-08：声学混响区（REV_1, RT60=1.8s）与 5 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..20m], Y in [-4..+16m], Z in [0..48m]。

const F28Materials := preload("res://levels/liminal_64/batch_04/f28/F28Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const ENVELOPE_SIZE := Vector3(20.0, 20.0, 48.0)

@export_enum("A_Canonical", "B_CascadeWaveLK4W3", "C_WaterHammerShatteredLocks") var variant_mode: int = 0:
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
var _miter_n_left: Node3D = null
var _miter_n_right: Node3D = null
var _miter_s_left: Node3D = null
var _miter_s_right: Node3D = null
var _beacon_n: MeshInstance3D = null
var _beacon_s: MeshInstance3D = null
var _water_n: MeshInstance3D = null
var _water_s: MeshInstance3D = null
var _current_wavefront_slot: int = 2
var _current_water_tier: int = 2


func shape_key() -> Array:
	return ["f28_acoustics_and_ports", variant_mode, build_collision]


func plan_kind() -> String:
	return "liminal_acoustics_ports"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(20.0, 0.0),
		Vector2(20.0, 48.0),
		Vector2(0.0, 48.0),
	])


func rebuild() -> void:
	_clear_generated_children()
	_ports.clear()
	_miter_n_left = null
	_miter_n_right = null
	_miter_s_left = null
	_miter_s_right = null
	_beacon_n = null
	_beacon_s = null
	_water_n = null
	_water_s = null

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()

	match variant_mode:
		1:
			update_dynamic_conductance(4, 3)
		2:
			update_dynamic_conductance(2, 0)
		_:
			update_dynamic_conductance(2, 2)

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
	area.name = "ReverbZone_FiveTierLockFlight"
	area.position = Vector3(10.0, 6.0, 24.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_1"
	area.reverb_bus_amount = 0.38
	area.reverb_bus_uniformity = 0.55
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F28")
	area.set_meta(&"reverb_tier", "REV_1")
	area.set_meta(&"rt60_seconds", 1.8)
	area.set_meta(&"room_size", 0.56)
	area.set_meta(&"damping", 0.48)
	area.set_meta(&"wet", 0.38)
	area.set_meta(&"predelay_msec", 40.0)
	area.set_meta(&"noise_floor_dba", 43.0)
	area.set_meta(&"noise_floor_source", "闸门缝跌水幕嘶响与旁通暗渠涌流底噪")
	area.set_meta(&"towpath_footstep_dba", 70.0)
	area.set_meta(&"iron_rack_gear_dba", 81.0)
	area.set_meta(&"miter_gate_slam_dba", 88.0)
	area.set_meta(&"waveguide_bypass_hz", Vector2(50.0, 200.0))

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
		"F28_ACO_WeirCurtainFloor",
		"ambient_floor",
		"人字闸门缝跌水幕嘶响与旁通暗渠涌流底噪 (43 dBA)",
		Vector3(10.0, 2.0, 24.0),
		43.0
	)
	_add_acoustic_anchor(
		root,
		"F28_ACO_IronRackActuator",
		"mechanical_source",
		"绞盘铁齿条启闭与平衡木联动声源 (81 dBA)",
		Vector3(16.5, 4.5, 24.0),
		81.0
	)
	_add_acoustic_anchor(
		root,
		"F28_ACO_MiterGateSlam",
		"transient_source",
		"双扇橡木包铁人字门合拢砸水瞬态 (88 dBA)",
		Vector3(10.0, -2.5, 44.0),
		88.0
	)
	_add_acoustic_anchor(
		root,
		"F28_ACO_BypassCulvertWaveguide",
		"waveguide_culvert",
		"旁通输水涵道 50-200Hz 水锤逐级下传预警波导",
		Vector3(3.5, 6.0, 12.0),
		74.0
	)
	_add_acoustic_anchor(
		root,
		"F28_ACO_EmptyChamberEcho",
		"acoustic_reflector",
		"空闸深石壁步音向上级闸口反射区 (70 dBA)",
		Vector3(10.0, 8.2, 6.0),
		70.0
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

	# 1. F28_S_Em1: S / E-1(-4m)
	var p_s_em1 := _create_port(
		ports_root,
		"F28_S_Em1",
		"S",
		"E-1(-4m)",
		Vector3(10.0, -4.0, 48.0),
		"AP_Chasm",
		Vector2(16.0, 12.0),
		PackedFloat32Array([0.65, 0.95, 0.90, 0.90, 0.20]),
		PackedStringArray(["WaterBus", "ClockPulse", "PressureBus"]),
		"南端下闸首花岗岩墩与第 5 级人字门；LK4+W3 放水向 F30 输水时 nav 降至 0.30"
	)
	var s_refs := _build_lockhead_chasm_transition(p_s_em1, -1.0)
	_miter_s_left = s_refs["miter_l"]
	_miter_s_right = s_refs["miter_r"]
	_beacon_s = s_refs["beacon"]
	_water_s = s_refs["water"]

	# 2. F28_N_E2: N / E2(+8m)
	var p_n_e2 := _create_port(
		ports_root,
		"F28_N_E2",
		"N",
		"E2(+8m)",
		Vector3(10.0, 8.0, 0.0),
		"AP_Chasm",
		Vector2(16.0, 12.0),
		PackedFloat32Array([0.70, 1.00, 0.95, 0.90, 0.70]),
		PackedStringArray(["WaterBus", "ClockPulse"]),
		"北端上闸首蓄水台与第 1 级人字门（接 F27 供水）"
	)
	var n_refs := _build_lockhead_chasm_transition(p_n_e2, 1.0)
	_miter_n_left = n_refs["miter_l"]
	_miter_n_right = n_refs["miter_r"]
	_beacon_n = n_refs["beacon"]
	_water_n = n_refs["water"]

	# 3. F28_E_E0: E / E0(0m)
	var p_e_e0 := _create_port(
		ports_root,
		"F28_E_E0",
		"E",
		"E0(0m)",
		Vector3(20.0, 0.0, 36.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.95, 0.95, 0.90, 0.90, 0.45]),
		PackedStringArray(["ClockPulse", "PressureBus"]),
		"东侧下级挽马纤道与绞盘操作台侧口"
	)
	_build_towpath_gallery_transition(p_e_e0, -1.0)

	# 4. F28_W_E1: W / E1(+4m)
	var p_w_e1 := _create_port(
		ports_root,
		"F28_W_E1",
		"W",
		"E1(+4m)",
		Vector3(0.0, 4.0, 24.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.90, 0.95, 0.90, 0.90, 0.55]),
		PackedStringArray(["ClockPulse", "PressureBus"]),
		"西侧中级挽马纤道与旁通泄水暗渠检修口"
	)
	_build_towpath_gallery_transition(p_w_e1, 1.0)

	# 5. F28_UP_E3: UP / 闸顶
	var p_up_e3 := _create_port(
		ports_root,
		"F28_UP_E3",
		"UP",
		"E3(+12m)",
		Vector3(10.0, 12.0, 24.0),
		"AP_Shaft",
		Vector2(16.0, 24.0),
		PackedFloat32Array([0.00, 1.00, 1.00, 0.90, 1.00]),
		PackedStringArray(["WindBus", "FogBus"]),
		"16x24m 五级阶梯闸顶露天敞口与五旗杆水位波视域口"
	)
	_build_lock_top_shaft_transition(p_up_e3)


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


func _build_lockhead_chasm_transition(port: Marker3D, inward_z: float) -> Dictionary:
	var masonry_mat := F28Materials.wet_dark_masonry_wall()
	var towpath_mat := F28Materials.granite_towpath()
	var coping_mat := F28Materials.pale_coping_and_footbridge()
	var oak_mat := F28Materials.black_oak_miter_gate()
	var brass_mat := F28Materials.brass_crank_and_plate()
	var alkali_mat := F28Materials.alkali_waterline_band()
	var water_mat := F28Materials.lock_chamber_water()
	var green_mat := F28Materials.gate_beacon_green()
	var lamp_mat := F28Materials.capstan_gaslamp_glow()

	# 0.80m 石门槛与水下叠层水位跌坎止水裙板
	_add_box_mesh(
		port,
		"MiterStoneSill",
		Vector3(16.0, 0.80, 2.4),
		Vector3(0.0, -0.40, inward_z * 1.2),
		masonry_mat,
		build_collision
	)

	# 两侧花岗岩闸首墩（含 1.2m 踏步纤道挑台）+ 白碱水线 + 绞盘与防风煤气灯
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"LockheadPier_" + ("R" if side > 0.0 else "L"),
			Vector3(4.5, 4.6, 2.8),
			Vector3(side * 5.75, 2.0, inward_z * 1.4),
			masonry_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"TowpathCantilever_" + ("R" if side > 0.0 else "L"),
			Vector3(4.6, 0.32, 2.9),
			Vector3(side * 5.75, 4.35, inward_z * 1.4),
			towpath_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"PaleLockCoping_" + ("R" if side > 0.0 else "L"),
			Vector3(0.36, 0.18, 2.9),
			Vector3(side * 3.55, 4.52, inward_z * 1.4),
			coping_mat,
			false
		)
		_add_box_mesh(
			port,
			"AlkaliWaterline_" + ("R" if side > 0.0 else "L"),
			Vector3(0.10, 0.45, 2.6),
			Vector3(side * 3.46, 2.2, inward_z * 1.4),
			alkali_mat,
			false
		)
		# 黄铜绞盘摇柄与防风煤气灯
		_add_cyl_mesh(
			port,
			"CapstanCrank_" + ("R" if side > 0.0 else "L"),
			0.24,
			0.30,
			1.05,
			Vector3(side * 4.8, 5.05, inward_z * 1.3),
			brass_mat,
			false
		)
		_add_box_mesh(
			port,
			"CapstanGaslamp_" + ("R" if side > 0.0 else "L"),
			Vector3(0.28, 0.34, 0.28),
			Vector3(side * 4.8, 6.2, inward_z * 1.3),
			lamp_mat,
			false
		)

	# 双扇橡木包铁人字闸门（转轴枢轴置于左右闸墩内缘）
	var miter_l := Node3D.new()
	miter_l.name = "MiterGateLeftPivot"
	miter_l.position = Vector3(-3.35, 2.2, inward_z * 1.4)
	port.add_child(miter_l)
	_add_box_mesh(
		miter_l,
		"MiterLeafLeft",
		Vector3(3.6, 4.2, 0.55),
		Vector3(1.8, 0.0, 0.0),
		oak_mat,
		false
	)
	_add_box_mesh(
		miter_l,
		"FootbridgePlankLeft",
		Vector3(3.6, 0.18, 1.15),
		Vector3(1.8, 2.18, 0.0),
		coping_mat,
		false
	)

	var miter_r := Node3D.new()
	miter_r.name = "MiterGateRightPivot"
	miter_r.position = Vector3(3.35, 2.2, inward_z * 1.4)
	port.add_child(miter_r)
	_add_box_mesh(
		miter_r,
		"MiterLeafRight",
		Vector3(3.6, 4.2, 0.55),
		Vector3(-1.8, 0.0, 0.0),
		oak_mat,
		false
	)
	_add_box_mesh(
		miter_r,
		"FootbridgePlankRight",
		Vector3(3.6, 0.18, 1.15),
		Vector3(-1.8, 2.18, 0.0),
		coping_mat,
		false
	)

	# 门顶步桥绿闭/红开信号灯
	var beacon := _add_box_mesh(
		port,
		"GateBridgeBeacon",
		Vector3(0.36, 0.36, 0.36),
		Vector3(4.2, 5.4, inward_z * 0.6),
		green_mat,
		false
	)

	# 闸室水体（零阴影）
	var water := _add_box_mesh(
		port,
		"LockChamberWaterPlane",
		Vector3(6.8, 0.22, 2.6),
		Vector3(0.0, 2.0, inward_z * 1.4),
		water_mat,
		false
	)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return {
		"miter_l": miter_l,
		"miter_r": miter_r,
		"beacon": beacon,
		"water": water,
	}


func _build_towpath_gallery_transition(port: Marker3D, inward_x: float) -> void:
	var masonry_mat := F28Materials.wet_dark_masonry_wall()
	var towpath_mat := F28Materials.granite_towpath()
	var coping_mat := F28Materials.pale_coping_and_footbridge()
	var brass_mat := F28Materials.brass_crank_and_plate()

	# 东西挽马纤道侧口门槛与泛白闸沿
	_add_box_mesh(
		port,
		"TowpathGalleryDeck",
		Vector3(2.2, 0.50, 6.0),
		Vector3(inward_x * 1.1, -0.25, 0.0),
		towpath_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"TowpathPaleCurb",
		Vector3(0.36, 0.16, 5.8),
		Vector3(inward_x * 2.0, 0.08, 0.0),
		coping_mat,
		false
	)
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"TowpathWingWall_" + ("S" if side > 0.0 else "N"),
			Vector3(1.5, 4.0, 1.0),
			Vector3(inward_x * 0.75, 2.0, side * 3.35),
			masonry_mat,
			build_collision
		)
	_add_box_mesh(
		port,
		"TierNumberBrassPlate",
		Vector3(0.14, 0.65, 0.45),
		Vector3(inward_x * 0.5, 2.2, -2.8),
		brass_mat,
		false
	)


func _build_lock_top_shaft_transition(port: Marker3D) -> void:
	var oak_mat := F28Materials.black_oak_miter_gate()
	var coping_mat := F28Materials.pale_coping_and_footbridge()

	# 16×24m 闸顶露天敞口围框（零碰撞、零阴影）
	for side: float in [-1.0, 1.0]:
		var beam_ew := _add_box_mesh(
			port,
			"TopTieBeamEW_" + ("E" if side > 0.0 else "W"),
			Vector3(0.55, 0.45, 24.2),
			Vector3(side * 8.15, 0.0, 0.0),
			oak_mat,
			false
		)
		beam_ew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var beam_ns := _add_box_mesh(
			port,
			"TopTieBeamNS_" + ("S" if side > 0.0 else "N"),
			Vector3(16.2, 0.35, 0.55),
			Vector3(0.0, 0.0, side * 12.15),
			coping_mat,
			false
		)
		beam_ns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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


## 根据五级船闸离散波前档位 wavefront_slot (0..4 对应 LK0..LK4)
## 与供水水位档位 water_tier (0=W0排空, 1=W1 1.2m, 2=W2 2.4m均衡, 3=W3 4.0m高水位波前)
## 动态更新 5 端口导通率与南北人字门/红绿信号灯状态。
## 注意：严禁在运行期调用 mesh_changed()！
func update_dynamic_conductance(wavefront_slot: int, water_tier: int) -> Array[Dictionary]:
	_current_wavefront_slot = clampi(wavefront_slot, 0, 4)
	_current_water_tier = clampi(water_tier, 0, 3)

	var n_open: bool = (_current_water_tier >= 3 and _current_wavefront_slot == 0)
	var s_open: bool = (_current_water_tier >= 3 and _current_wavefront_slot == 4)

	var angle_n: float = 68.0 if n_open else 20.0
	var angle_s: float = 68.0 if s_open else 20.0
	if _miter_n_left != null:
		_miter_n_left.rotation_degrees.y = -angle_n
	if _miter_n_right != null:
		_miter_n_right.rotation_degrees.y = angle_n
	if _miter_s_left != null:
		_miter_s_left.rotation_degrees.y = angle_s
	if _miter_s_right != null:
		_miter_s_right.rotation_degrees.y = -angle_s

	var green_mat := F28Materials.gate_beacon_green()
	var red_mat := F28Materials.gate_beacon_red()
	if _beacon_n != null:
		_beacon_n.material_override = red_mat if (n_open or variant_mode == 2) else green_mat
	if _beacon_s != null:
		_beacon_s.material_override = red_mat if (s_open or variant_mode == 2) else green_mat

	var has_water: bool = (_current_water_tier > 0 and variant_mode != 2)
	var wy: float = 0.8 + float(_current_water_tier) * 0.9
	if _water_n != null:
		_water_n.visible = has_water
		_water_n.position.y = wy
	if _water_s != null:
		_water_s.visible = has_water
		_water_s.position.y = wy

	var s_cond := PackedFloat32Array([0.65, 0.95, 0.90, 0.90, 0.20])
	var n_cond := PackedFloat32Array([0.70, 1.00, 0.95, 0.90, 0.70])
	var e_cond := PackedFloat32Array([0.95, 0.95, 0.90, 0.90, 0.45])
	var w_cond := PackedFloat32Array([0.90, 0.95, 0.90, 0.90, 0.55])

	var s_note := "LK%d / W%d 下闸首常态" % [_current_wavefront_slot, _current_water_tier]
	var n_note := "LK%d / W%d 上闸首常态" % [_current_wavefront_slot, _current_water_tier]
	var side_note := "挽马纤道与门顶步桥常通"

	if variant_mode == 2:
		s_cond = PackedFloat32Array([0.35, 0.95, 0.88, 0.92, 0.35])
		n_cond = PackedFloat32Array([0.25, 1.00, 0.95, 0.92, 0.85])
		e_cond = PackedFloat32Array([0.35, 0.95, 0.90, 0.90, 0.65])
		w_cond = PackedFloat32Array([0.35, 0.95, 0.90, 0.90, 0.70])
		s_note = "叠浪水锤崩断 3、4 号人字门横梁，船闸永久损毁"
		n_note = "上游河段放空，上闸首高落差断行"
		side_note = "中段门顶步桥损毁，仅余单侧纤道迂回"
	elif _current_water_tier == 0:
		s_cond = PackedFloat32Array([0.85, 0.95, 0.90, 0.92, 0.25])
		n_cond = PackedFloat32Array([0.85, 1.00, 0.95, 0.92, 0.75])
		s_note = "W0 全排空露闸底干涸涵洞，向 F30 截流 W0"
		n_note = "W0 干涸状态，上闸首干式检修通行"
	elif _current_water_tier == 2:
		e_cond[0] = 1.00
		w_cond[0] = 1.00
		side_note = "W2 五级均衡 2.4m，全部门顶步桥绿灯闭合通东西"
	elif _current_water_tier >= 3:
		if s_open:
			s_cond = PackedFloat32Array([0.30, 0.92, 0.85, 0.95, 0.35])
			s_note = "LK4+W3 高水位波前抵底闸，人字门红灯开启向 F30 输 W3"
		if n_open:
			n_cond = PackedFloat32Array([0.35, 0.95, 0.90, 0.95, 0.80])
			n_note = "LK0+W3 上闸首红灯开闸接纳 F27 高水位波前"

	_apply_port_state("F28_S_Em1", s_cond, s_note)
	_apply_port_state("F28_N_E2", n_cond, n_note)
	_apply_port_state("F28_E_E0", e_cond, side_note)
	_apply_port_state("F28_W_E1", w_cond, side_note)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"wavefront_slot": _current_wavefront_slot,
			"water_tier": _current_water_tier,
		})
	return snapshot


func sync_ports_for_state(wavefront_slot: int, water_tier: int) -> Array[Dictionary]:
	return update_dynamic_conductance(wavefront_slot, water_tier)


func _apply_port_state(port_id: String, conductance: PackedFloat32Array, note: String) -> void:
	if not _ports.has(port_id):
		return
	var port: Marker3D = _ports[port_id]
	port.set("conductance", conductance)
	port.set("dynamic_note", note)
