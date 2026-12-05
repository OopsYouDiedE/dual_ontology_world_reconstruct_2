@tool
class_name F27AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F27 · 汤普森干船坞阶梯坞壁（S05-08，吸收 S08-01 浮力）
## SA-08：声学混响区（REV_2, RT60=3.2s）与 6 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..28m], Y in [-8..+8m], Z in [0..48m]。

const F27Materials := preload("res://levels/liminal_64/batch_04/f27/F27Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const ENVELOPE_SIZE := Vector3(28.0, 16.0, 48.0)

@export_enum("A_Canonical", "B_FloodedDockGateG2W3", "C_CrackedSealHarborInrush") var variant_mode: int = 0:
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
var _caisson_gate_leaf: Node3D = null
var _dock_water_sill: MeshInstance3D = null
var _current_gate_slot: int = 0
var _current_water_tier: int = 0


func shape_key() -> Array:
	return ["f27_acoustics_and_ports", variant_mode, build_collision]


func plan_kind() -> String:
	return "liminal_acoustics_ports"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(28.0, 0.0),
		Vector2(28.0, 48.0),
		Vector2(0.0, 48.0),
	])


func rebuild() -> void:
	_clear_generated_children()
	_ports.clear()
	_caisson_gate_leaf = null
	_dock_water_sill = null

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()

	match variant_mode:
		1:
			update_dynamic_conductance(2, 3)
		2:
			update_dynamic_conductance(1, 2)
		_:
			update_dynamic_conductance(0, 0)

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
	area.name = "ReverbZone_ThompsonDryDock"
	area.position = Vector3(14.0, 0.0, 24.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_2"
	area.reverb_bus_amount = 0.48
	area.reverb_bus_uniformity = 0.62
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F27")
	area.set_meta(&"reverb_tier", "REV_2")
	area.set_meta(&"rt60_seconds", 3.2)
	area.set_meta(&"room_size", 0.80)
	area.set_meta(&"damping", 0.34)
	area.set_meta(&"wet", 0.48)
	area.set_meta(&"predelay_msec", 155.0)
	area.set_meta(&"noise_floor_dba", 38.0)
	area.set_meta(&"noise_floor_source", "坞门外海浪闷震、渗水沟与港风底噪")
	area.set_meta(&"keel_footstep_dba", 65.0)
	area.set_meta(&"iron_chain_drop_dba", 83.0)
	area.set_meta(&"caisson_fill_valve_dba", 92.0)
	area.set_meta(&"waveguide_culvert_hz", Vector2(40.0, 160.0))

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
		"F27_ACO_HarborSwellFloor",
		"ambient_floor",
		"坞门外海浪闷震与港风渗水底噪 (38 dBA)",
		Vector3(14.0, -2.0, 44.0),
		38.0
	)
	_add_acoustic_anchor(
		root,
		"F27_ACO_CaissonFillValve",
		"transient_source",
		"南口浮箱沉箱充水阀轰鸣与雾号前兆 (92 dBA)",
		Vector3(14.0, -3.2, 46.0),
		92.0
	)
	_add_acoustic_anchor(
		root,
		"F27_ACO_IronChainDrop",
		"transient_source",
		"阶梯坞壁铁梯链坠落与金属撞击折射 (83 dBA)",
		Vector3(24.0, 1.0, 24.0),
		83.0
	)
	_add_acoustic_anchor(
		root,
		"F27_ACO_DrainageUWaveguide",
		"waveguide_culvert",
		"坞底排水暗涵 U 型导管 40-160Hz 注水预警波导",
		Vector3(4.0, -4.0, 24.0),
		72.0
	)
	_add_acoustic_anchor(
		root,
		"F27_ACO_KeelBlockFloor",
		"acoustic_reflector",
		"坞底花岗岩干坪与龙骨墩阵脚步反射 (65 dBA)",
		Vector3(14.0, -4.0, 20.0),
		65.0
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

	# 1. F27_S_Em1: S / E-1(-4m)
	var p_s_em1 := _create_port(
		ports_root,
		"F27_S_Em1",
		"S",
		"E-1(-4m)",
		Vector3(14.0, -4.0, 48.0),
		"AP_Chasm",
		Vector2(24.0, 12.0),
		PackedFloat32Array([0.85, 1.00, 0.95, 0.95, 0.25]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"南口钢浮箱闸门槽钢密封框与坞底通航口；注水满坞 W3 时 nav 降至 0.15"
	)
	var s_refs := _build_south_caisson_chasm_transition(p_s_em1)
	_caisson_gate_leaf = s_refs["gate_leaf"]
	_dock_water_sill = s_refs["water_sill"]

	# 2. F27_N_E2: N / E1(+4m)
	var p_n_e2 := _create_port(
		ports_root,
		"F27_N_E2",
		"N",
		"E1(+4m)",
		Vector3(14.0, 4.0, 0.0),
		"AP_Chasm",
		Vector2(24.0, 12.0),
		PackedFloat32Array([0.95, 1.00, 1.00, 0.90, 0.80]),
		PackedStringArray(["WaterBus", "WindBus"]),
		"北端阶梯花岗岩坞首翼墩与圆弧坞头正交过渡口"
	)
	_build_north_dockhead_chasm_transition(p_n_e2)

	# 3. F27_E_E1: E / E1(+4m)
	var p_e_e1 := _create_port(
		ports_root,
		"F27_E_E1",
		"E",
		"E1(+4m)",
		Vector3(28.0, 4.0, 24.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.90, 0.95, 0.95, 0.90, 0.65]),
		PackedStringArray(["PressureBus"]),
		"东侧阶梯坞壁顶环道与龙门吊侧翼廊接口"
	)
	_build_altar_gallery_transition(p_e_e1, -1.0)

	# 4. F27_W_E1: W / E1(+4m)
	var p_w_e1 := _create_port(
		ports_root,
		"F27_W_E1",
		"W",
		"E1(+4m)",
		Vector3(0.0, 4.0, 24.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.90, 0.95, 0.95, 0.90, 0.65]),
		PackedStringArray(["PressureBus"]),
		"西侧阶梯坞壁顶环道与泵房竖井接口"
	)
	_build_altar_gallery_transition(p_w_e1, 1.0)

	# 5. F27_W_Em1: W / E-1(-4m)
	var p_w_em1 := _create_port(
		ports_root,
		"F27_W_Em1",
		"W",
		"E-1(-4m)",
		Vector3(0.0, -4.0, 24.0),
		"AP_Door",
		Vector2(2.4, 3.2),
		PackedFloat32Array([1.00, 0.70, 0.45, 0.85, 0.00]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"西侧坞底排水泵房涵洞暗门；注水满坞 W3 时 nav 降至 0.15"
	)
	_build_pump_culvert_door_transition(p_w_em1)

	# 6. F27_UP_E3: UP / 坞口
	var p_up_e3 := _create_port(
		ports_root,
		"F27_UP_E3",
		"UP",
		"E3(+8m)",
		Vector3(14.0, 8.0, 24.0),
		"AP_Shaft",
		Vector2(24.0, 24.0),
		PackedFloat32Array([0.00, 1.00, 1.00, 0.95, 1.00]),
		PackedStringArray(["WindBus", "FogBus"]),
		"24x24m 露天船坞坞口与悬臂船台起重机净空天口"
	)
	_build_dock_mouth_shaft_transition(p_up_e3)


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


func _build_south_caisson_chasm_transition(port: Marker3D) -> Dictionary:
	var wet_granite := F27Materials.wet_dark_granite()
	var dry_granite := F27Materials.dry_pale_granite_floor()
	var corner_mat := F27Materials.polished_granite_corner()
	var steel_mat := F27Materials.riveted_steel_caisson()
	var stain_mat := F27Materials.dark_green_waterline_stain()
	var brass_mat := F27Materials.brass_pump_wheel_and_gauge()
	var keel_mat := F27Materials.tarred_keel_block()
	var water_mat := F27Materials.dock_harbor_water()

	# 抗浮倒拱干坞门槛底板 + 焦油黑木引导龙骨墩
	_add_box_mesh(
		port,
		"DryDockInvertSill",
		Vector3(24.0, 0.8, 3.2),
		Vector3(0.0, -0.4, -1.6),
		dry_granite,
		build_collision
	)
	for offset_x: float in [-3.2, 0.0, 3.2]:
		_add_box_mesh(
			port,
			"ThresholdKeelBlock_" + str(int(offset_x)),
			Vector3(1.1, 0.85, 1.4),
			Vector3(offset_x, 0.42, -2.2),
			keel_mat,
			build_collision
		)

	# 两侧阶梯花岗岩坞壁转正交翼墩 + 槽钢密封框 + 黑绿水渍线 + 吃水尺
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"CaissonWingPier_" + ("R" if side > 0.0 else "L"),
			Vector3(2.2, 12.0, 3.0),
			Vector3(side * 12.6, 5.8, -1.5),
			wet_granite,
			build_collision
		)
		_add_box_mesh(
			port,
			"PolishedAltarCorner_" + ("R" if side > 0.0 else "L"),
			Vector3(0.32, 11.6, 0.32),
			Vector3(side * 11.45, 5.7, -2.85),
			corner_mat,
			false
		)
		_add_box_mesh(
			port,
			"CaissonSteelChannel_" + ("R" if side > 0.0 else "L"),
			Vector3(0.55, 11.8, 0.90),
			Vector3(side * 11.65, 5.8, -0.55),
			steel_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"WaterlineAlgaeBand_" + ("R" if side > 0.0 else "L"),
			Vector3(0.12, 0.55, 2.8),
			Vector3(side * 11.46, 3.6, -1.5),
			stain_mat,
			false
		)
		_add_box_mesh(
			port,
			"BrassDraftGauge_" + ("R" if side > 0.0 else "L"),
			Vector3(0.14, 4.2, 0.30),
			Vector3(side * 11.42, 2.4, -2.2),
			brass_mat,
			false
		)

	# 滑动钢浮箱坞门板（G0=闭, G1=半开4m, G2=全开8m）
	var gate_leaf := Node3D.new()
	gate_leaf.name = "SlidingCaissonGateLeaf"
	gate_leaf.position = Vector3(0.0, 4.5, -0.55)
	port.add_child(gate_leaf)
	_add_box_mesh(
		gate_leaf,
		"CaissonSteelHull",
		Vector3(11.6, 8.8, 1.4),
		Vector3.ZERO,
		steel_mat,
		false
	)
	_add_box_mesh(
		gate_leaf,
		"CaissonTopWalkway",
		Vector3(11.8, 0.25, 1.7),
		Vector3(0.0, 4.52, 0.0),
		corner_mat,
		false
	)

	# 坞口港湾水位视觉面（W1-W3 可见，零阴影）
	var water_sill := _add_box_mesh(
		port,
		"DockFloodWaterPlane",
		Vector3(22.6, 0.24, 3.0),
		Vector3(0.0, 1.2, -1.6),
		water_mat,
		false
	)
	water_sill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water_sill.visible = false

	return {"gate_leaf": gate_leaf, "water_sill": water_sill}


func _build_north_dockhead_chasm_transition(port: Marker3D) -> void:
	var wet_granite := F27Materials.wet_dark_granite()
	var dry_granite := F27Materials.dry_pale_granite_floor()
	var corner_mat := F27Materials.polished_granite_corner()
	var lamp_mat := F27Materials.searchlight_gas_glow()
	var steel_mat := F27Materials.riveted_steel_caisson()

	# 北端坞口环道门槛与磨白花岗岩阳角
	_add_box_mesh(
		port,
		"NorthDockheadApron",
		Vector3(24.0, 0.65, 2.6),
		Vector3(0.0, -0.32, 1.3),
		dry_granite,
		build_collision
	)
	_add_box_mesh(
		port,
		"NorthCopingCorner",
		Vector3(23.6, 0.22, 0.42),
		Vector3(0.0, 0.11, 2.42),
		corner_mat,
		false
	)

	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"DockheadWingPier_" + ("R" if side > 0.0 else "L"),
			Vector3(2.0, 4.2, 2.6),
			Vector3(side * 12.6, 2.0, 1.3),
			wet_granite,
			build_collision
		)
		_add_cyl_mesh(
			port,
			"MooringBollard_" + ("R" if side > 0.0 else "L"),
			0.28,
			0.34,
			0.95,
			Vector3(side * 10.6, 0.48, 1.3),
			steel_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"DockSearchlightLamp_" + ("R" if side > 0.0 else "L"),
			Vector3(0.32, 0.36, 0.32),
			Vector3(side * 11.4, 3.8, 1.3),
			lamp_mat,
			false
		)


func _build_altar_gallery_transition(port: Marker3D, inward_x: float) -> void:
	var wet_granite := F27Materials.wet_dark_granite()
	var dry_granite := F27Materials.dry_pale_granite_floor()
	var corner_mat := F27Materials.polished_granite_corner()
	var steel_mat := F27Materials.riveted_steel_caisson()
	var brass_mat := F27Materials.brass_pump_wheel_and_gauge()

	# 东西阶梯坞顶环道门槛
	_add_box_mesh(
		port,
		"AltarGalleryDeck",
		Vector3(2.2, 0.55, 6.0),
		Vector3(inward_x * 1.1, -0.28, 0.0),
		dry_granite,
		build_collision
	)
	_add_box_mesh(
		port,
		"AltarPolishedEdge",
		Vector3(0.38, 0.18, 5.8),
		Vector3(inward_x * 2.0, 0.09, 0.0),
		corner_mat,
		false
	)

	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"AltarWingPier_" + ("S" if side > 0.0 else "N"),
			Vector3(1.6, 4.0, 1.1),
			Vector3(inward_x * 0.8, 2.0, side * 3.4),
			wet_granite,
			build_collision
		)
		_add_cyl_mesh(
			port,
			"ChainStanchion_" + ("S" if side > 0.0 else "N"),
			0.08,
			0.10,
			1.1,
			Vector3(inward_x * 1.9, 0.55, side * 2.3),
			steel_mat,
			false
		)

	_add_cyl_mesh(
		port,
		"HydraulicIndicatorPost",
		0.14,
		0.14,
		1.4,
		Vector3(inward_x * 1.4, 0.7, -2.75),
		brass_mat,
		false
	)


func _build_pump_culvert_door_transition(port: Marker3D) -> void:
	var wet_granite := F27Materials.wet_dark_granite()
	var dry_granite := F27Materials.dry_pale_granite_floor()
	var steel_mat := F27Materials.riveted_steel_caisson()
	var brass_mat := F27Materials.brass_pump_wheel_and_gauge()
	var stain_mat := F27Materials.dark_green_waterline_stain()

	# 2.4×3.2m 西侧坞底排水泵房涵洞暗门
	_add_box_mesh(
		port,
		"PumpDoorThreshold",
		Vector3(1.8, 0.40, 2.6),
		Vector3(0.9, -0.20, 0.0),
		dry_granite,
		build_collision
	)
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"PumpDoorJamb_" + ("S" if side > 0.0 else "N"),
			Vector3(1.5, 3.4, 0.60),
			Vector3(0.75, 1.7, side * 1.45),
			wet_granite,
			build_collision
		)
		_add_box_mesh(
			port,
			"PumpDoorMossLine_" + ("S" if side > 0.0 else "N"),
			Vector3(1.56, 0.40, 0.64),
			Vector3(0.75, 0.65, side * 1.45),
			stain_mat,
			false
		)
	_add_box_mesh(
		port,
		"PumpDoorSteelLintel",
		Vector3(1.5, 0.55, 3.55),
		Vector3(0.75, 3.45, 0.0),
		steel_mat,
		build_collision
	)
	_add_cyl_mesh(
		port,
		"MainDrainPumpWheel",
		0.32,
		0.32,
		0.18,
		Vector3(1.55, 1.45, -1.25),
		brass_mat,
		false
	)


func _build_dock_mouth_shaft_transition(port: Marker3D) -> void:
	var steel_mat := F27Materials.riveted_steel_caisson()
	var corner_mat := F27Materials.polished_granite_corner()

	# 24×24m 露天船坞顶口龙门吊轨道限框（零碰撞、零阴影）
	for side: float in [-1.0, 1.0]:
		var rail_ew := _add_box_mesh(
			port,
			"CraneGantryRail_" + ("E" if side > 0.0 else "W"),
			Vector3(0.65, 0.55, 24.4),
			Vector3(side * 12.2, 0.0, 0.0),
			steel_mat,
			false
		)
		rail_ew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var tie_ns := _add_box_mesh(
			port,
			"MouthTrimBeam_" + ("S" if side > 0.0 else "N"),
			Vector3(24.4, 0.35, 0.55),
			Vector3(0.0, 0.0, side * 12.2),
			corner_mat,
			false
		)
		tie_ns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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


## 根据浮箱坞门档位 gate_slot (0=G0闭合, 1=G1半开4m, 2=G2全开8m)
## 与干船坞水位档位 water_tier (0=W0干坞, 1=W1 1.2m, 2=W2 2.4m, 3=W3 4.0m满坞)
## 动态更新 6 端口导通率与浮箱门/水位视觉件。
## 注意：严禁在运行期调用 mesh_changed()！
func update_dynamic_conductance(gate_slot: int, water_tier: int) -> Array[Dictionary]:
	_current_gate_slot = clampi(gate_slot, 0, 2)
	_current_water_tier = clampi(water_tier, 0, 3)

	if _caisson_gate_leaf != null:
		_caisson_gate_leaf.position.x = float(_current_gate_slot) * 4.0

	if _dock_water_sill != null:
		_dock_water_sill.visible = (_current_water_tier > 0)
		_dock_water_sill.position.y = float(_current_water_tier) * 1.2

	var s_em1_cond := PackedFloat32Array([0.85, 1.00, 0.95, 0.95, 0.25])
	var w_em1_cond := PackedFloat32Array([1.00, 0.70, 0.45, 0.85, 0.00])
	var s_note := "G%d 浮箱坞门 / W%d 干坞状态" % [_current_gate_slot, _current_water_tier]
	var w_note := "坞底排水泵房涵洞暗门常通"

	if variant_mode == 2:
		s_em1_cond = PackedFloat32Array([0.20, 0.95, 0.82, 0.95, 0.35])
		w_em1_cond = PackedFloat32Array([0.20, 0.55, 0.30, 0.85, 0.00])
		s_note = "龙骨墩震塌并震裂浮箱止水带，海港水倒灌 2m 淹没坞底"
		w_note = "海港倒灌淹没泵房暗门退路，nav 降至 0.20"
	elif _current_water_tier >= 3:
		s_em1_cond = PackedFloat32Array([0.15, 0.92, 0.80, 0.95, 0.40])
		w_em1_cond = PackedFloat32Array([0.15, 0.45, 0.25, 0.82, 0.00])
		s_note = "W3 注水满坞淹没龙骨墩并向 F28 输水，nav 降至 0.15"
		w_note = "W3 满坞水压封锁坞底泵房暗门，nav 降至 0.15"
	elif _current_water_tier == 2:
		s_em1_cond = PackedFloat32Array([0.45, 0.96, 0.88, 0.95, 0.30])
		w_em1_cond = PackedFloat32Array([0.40, 0.60, 0.35, 0.85, 0.00])
		s_note = "W2 中水位浮架停中阶，G%d 坞门涉水限速" % _current_gate_slot
		w_note = "W2 坞底积水，泵房涵洞门半淹"
	elif _current_gate_slot == 0:
		s_note = "G0 浮箱门闭锁恢复坞口步道，W0 干坞露龙骨墩暗门"

	_apply_port_state("F27_S_Em1", s_em1_cond, s_note)
	_apply_port_state("F27_W_Em1", w_em1_cond, w_note)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"gate_slot": _current_gate_slot,
			"water_tier": _current_water_tier,
		})
	return snapshot


func sync_ports_for_state(gate_slot: int, water_tier: int) -> Array[Dictionary]:
	return update_dynamic_conductance(gate_slot, water_tier)


func _apply_port_state(port_id: String, conductance: PackedFloat32Array, note: String) -> void:
	if not _ports.has(port_id):
		return
	var port: Marker3D = _ports[port_id]
	port.set("conductance", conductance)
	port.set("dynamic_note", note)
