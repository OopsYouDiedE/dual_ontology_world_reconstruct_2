@tool
class_name F35AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F35 · 海崖嵌壁锡矿与海底矿道（S08-09，吸收 S10-02）
## SA-08：声学混响区（REV_2, RT60=2.6s）与 5 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..20m], Y in [-16..+12m], Z in [0..40m]。

signal port_conductance_changed(port_id: String, conductance: Array)

const F35Materials := preload("res://levels/liminal_64/batch_05/f35/F35Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const REVERB_VOLUME_SIZE := Vector3(20.0, 28.0, 40.0)

@export_enum("A_CanonicalCliffTinMine", "B_FullPumpDrainP3W0", "C_PumpFailSeaFloodP0W3") var variant_mode: int = 0:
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
var _subsea_iron_gate: Node3D = null
var _seabed_water_plane: MeshInstance3D = null
var _tidal_adit_water: MeshInstance3D = null
var _current_mine_mode: int = 0


func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_local_transform(true)
	if _try_bind_existing_children():
		_built_inputs = input_hash()
		Queue.remember(self)
		_apply_mine_state_internal(variant_mode, false)
		return
	super._ready()


func shape_key() -> Array:
	return ["f35_acoustics_and_ports", variant_mode, build_collision]


func plan_kind() -> String:
	return "liminal_acoustics_ports"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(20.0, 0.0),
		Vector2(20.0, 40.0),
		Vector2(0.0, 40.0),
	])


func rebuild() -> void:
	_clear_generated_children()
	_ports.clear()
	_subsea_iron_gate = null
	_seabed_water_plane = null
	_tidal_adit_water = null

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()
	_apply_mine_state_internal(variant_mode, false)


func _try_bind_existing_children() -> bool:
	var reverb_node := get_node_or_null("ReverbZone_CliffTinMine")
	var ports_root := get_node_or_null("LiminalPorts")
	if reverb_node == null or ports_root == null:
		return false

	_ports.clear()
	var expected_ids: Array[String] = [
		"F35_E_E2",
		"F35_E_E1",
		"F35_W_Em1",
		"F35_S_E0",
		"F35_UP_E3",
	]
	for pid: String in expected_ids:
		var p := ports_root.get_node_or_null(pid) as Marker3D
		if p == null:
			return false
		_ports[pid] = p

	_subsea_iron_gate = ports_root.get_node_or_null("F35_W_Em1/SubseaWaterproofGate") as Node3D
	_seabed_water_plane = ports_root.get_node_or_null("F35_W_Em1/SeabedFloodWater") as MeshInstance3D
	_tidal_adit_water = ports_root.get_node_or_null("F35_S_E0/TidalAditWater") as MeshInstance3D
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
	area.name = "ReverbZone_CliffTinMine"
	area.position = Vector3(10.0, -2.0, 20.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_2"
	area.reverb_bus_amount = 0.48
	area.reverb_bus_uniformity = 0.68
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F35")
	area.set_meta(&"reverb_tier", "REV_2")
	area.set_meta(&"rt60", 2.6)
	area.set_meta(&"rt60_seconds", 2.6)
	area.set_meta(&"room_size", 0.72)
	area.set_meta(&"damping", 0.32)
	area.set_meta(&"wet", 0.48)
	area.set_meta(&"predelay_msec", 22.0)
	area.set_meta(&"noise_floor_dba", 44.0)
	area.set_meta(&"noise_floor_source", "海底巨浪拖拽鹅卵石滚过顶板沉雷 (32-130Hz) 与高压渗水嘶鸣底噪")
	area.set_meta(&"rail_step_dba", 71.0)
	area.set_meta(&"pump_rod_thud_dba", 83.0)
	area.set_meta(&"watertight_door_slam_dba", 89.0)
	area.set_meta(&"waveguide_pump_surge_hz", Vector2(45.0, 150.0))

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
		"F35_ACO_SeabedCobbleThunder",
		"ambient_floor",
		"海底巨浪拖拽鹅卵石滚过顶板沉雷 32-130Hz (44 dBA)",
		Vector3(6.0, -4.0, 20.0),
		44.0
	)
	_add_acoustic_anchor(
		root,
		"F35_ACO_PumpBobRodWaveguide",
		"waveguide_metal",
		"固体铸铁泵杆 45-150Hz 抽水失速喘振提前 6-10s 预警波导 (83 dBA)",
		Vector3(16.0, 6.0, 20.0),
		83.0
	)
	_add_acoustic_anchor(
		root,
		"F35_ACO_WatertightGateSlam",
		"transient_source",
		"海底防水铁闸重砸与警铃前兆 (89 dBA)",
		Vector3(2.5, -4.0, 20.0),
		89.0
	)
	_add_acoustic_anchor(
		root,
		"F35_ACO_FloodedRailSteps",
		"acoustic_reflector",
		"积水矿轨踏步与门字木棚反射声源 (71 dBA)",
		Vector3(10.0, -2.5, 28.0),
		71.0
	)
	_add_acoustic_anchor(
		root,
		"F35_ACO_TidalAditSurge",
		"ambient_source",
		"贴海平硐出海石码头大西洋涌浪拍崖声源",
		Vector3(10.0, 0.5, 38.0),
		68.0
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

	# 1. F35_E_E2: (20, 8, 20)
	var p_e_e2 := _create_port(
		ports_root,
		"F35_E_E2",
		"E",
		"E2(+8m)",
		Vector3(20.0, 8.0, 20.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.90, 1.00, 1.00, 0.85, 0.85]),
		PackedStringArray(["PressureBus", "WindBus"]),
		"东侧嵌壁引擎房摇臂检修廊与跨海蚀沟铁桥入口"
	)
	_build_cliff_engine_gallery_transition(p_e_e2)

	# 2. F35_E_E1: (20, 4, 20)
	var p_e_e1 := _create_port(
		ports_root,
		"F35_E_E1",
		"E",
		"E1(+4m)",
		Vector3(20.0, 4.0, 20.0),
		"AP_Door",
		Vector2(2.4, 3.2),
		PackedFloat32Array([0.95, 0.85, 0.75, 0.80, 0.60]),
		PackedStringArray(["PressureBus"]),
		"东侧嵌壁蒸汽泵房底层石砌拱门与贴崖凿石栈道口"
	)
	_build_pump_house_door_transition(p_e_e1, Vector3(-1.0, 0.0, 0.0), false)

	# 3. F35_W_Em1: (0, -4, 20)
	var p_w_em1 := _create_port(
		ports_root,
		"F35_W_Em1",
		"W",
		"E-1(-4m)",
		Vector3(0.0, -4.0, 20.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.90, 0.75, 0.45, 0.90, 0.10]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"西侧海底水平掘进矿道木支护防水闸框；P0 停泵倒灌 W3 时 nav 降至 0.15"
	)
	var w_refs := _build_subsea_drift_gallery_transition(p_w_em1)
	_subsea_iron_gate = w_refs["gate"]
	_seabed_water_plane = w_refs["water"]

	# 4. F35_S_E0: (10, 0, 40)
	var p_s_e0 := _create_port(
		ports_root,
		"F35_S_E0",
		"S",
		"E0(0m)",
		Vector3(10.0, 0.0, 40.0),
		"AP_Door",
		Vector2(2.4, 3.2),
		PackedFloat32Array([0.85, 0.90, 0.70, 0.85, 0.50]),
		PackedStringArray(["WaterBus", "WindBus"]),
		"南侧贴海防浪平硐出海石码头门洞（排海总管直泻 F36）"
	)
	_tidal_adit_water = _build_pump_house_door_transition(p_s_e0, Vector3(0.0, 0.0, -1.0), true)

	# 5. F35_UP_E3: (10, 12, 20)
	var p_up_e3 := _create_port(
		ports_root,
		"F35_UP_E3",
		"UP",
		"E3(+12m)",
		Vector3(10.0, 12.0, 20.0),
		"AP_Shaft",
		Vector2(6.0, 6.0),
		PackedFloat32Array([0.00, 1.00, 0.90, 0.85, 1.00]),
		PackedStringArray(["WindBus", "PressureBus"]),
		"6x6m 崖顶分选场通风天井与烟囱基座天口"
	)
	_build_cliff_top_shaft_transition(p_up_e3)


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


func _build_cliff_engine_gallery_transition(port: Marker3D) -> void:
	var rock_mat := F35Materials.dark_hornfels_cliff_rock()
	var ledge_mat := F35Materials.light_gray_crushed_rock_ledge()
	var coping_mat := F35Materials.salt_bleached_granite_coping()
	var iron_mat := F35Materials.cast_iron_pump_bob_and_rails()
	var brass_mat := F35Materials.brass_pump_valve_and_porcelain_depth()
	var lamp_mat := F35Materials.warm_carbide_lamp_glass()

	# 粗砌花岗岩嵌壁护墙墩（填平斜崖三角空腔）+ 浅灰碎石台 + 海盐泛白花岗岩压顶
	_add_box_mesh(
		port,
		"CliffGalleryLedge",
		Vector3(2.4, 0.55, 6.0),
		Vector3(-1.2, -0.28, 0.0),
		ledge_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"SaltBleachedCoping",
		Vector3(0.40, 0.16, 5.8),
		Vector3(-2.15, 0.08, 0.0),
		coping_mat,
		false
	)
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"HornfelsAbutmentPier_" + ("S" if side > 0.0 else "N"),
			Vector3(1.8, 4.2, 1.2),
			Vector3(-0.9, 2.1, side * 3.4),
			rock_mat,
			build_collision
		)
		# 矿车铁轨与摇臂铸铁梁
		_add_box_mesh(
			port,
			"CastIronRail_" + ("S" if side > 0.0 else "N"),
			Vector3(2.2, 0.12, 0.16),
			Vector3(-1.1, 0.06, side * 0.65),
			iron_mat,
			false
		)

	_add_box_mesh(
		port,
		"EngineBobBeamHeader",
		Vector3(1.6, 0.55, 7.6),
		Vector3(-0.9, 4.2, 0.0),
		iron_mat,
		build_collision
	)
	_add_cyl_mesh(
		port,
		"BrassPumpValve",
		0.24,
		0.24,
		0.14,
		Vector3(-1.6, 1.4, -2.65),
		brass_mat,
		false
	)
	_add_box_mesh(
		port,
		"CarbideWallLamp",
		Vector3(0.24, 0.34, 0.24),
		Vector3(-1.4, 2.8, 2.65),
		lamp_mat,
		false
	)


func _build_subsea_drift_gallery_transition(port: Marker3D) -> Dictionary:
	var timber_mat := F35Materials.tar_black_mine_timber()
	var rock_mat := F35Materials.dark_hornfels_cliff_rock()
	var ledge_mat := F35Materials.light_gray_crushed_rock_ledge()
	var verdigris_mat := F35Materials.verdigris_waterline_stone()
	var iron_mat := F35Materials.cast_iron_pump_bob_and_rails()
	var brass_mat := F35Materials.brass_pump_valve_and_porcelain_depth()
	var water_mat := F35Materials.atlantic_tidal_seawater()
	var lamp_mat := F35Materials.warm_carbide_lamp_glass()

	# 海底巷道木支护防水闸框与矿轨底板
	_add_box_mesh(
		port,
		"SubseaDriftFloor",
		Vector3(2.4, 0.50, 6.0),
		Vector3(1.2, -0.25, 0.0),
		ledge_mat,
		build_collision
	)
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"MineTimberSetPost_" + ("S" if side > 0.0 else "N"),
			Vector3(0.55, 4.0, 0.55),
			Vector3(0.9, 2.0, side * 2.85),
			timber_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"HornfelsDriftWall_" + ("S" if side > 0.0 else "N"),
			Vector3(2.0, 4.2, 0.9),
			Vector3(1.0, 2.1, side * 3.55),
			rock_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"VerdigrisTideLine_" + ("S" if side > 0.0 else "N"),
			Vector3(1.9, 0.45, 0.10),
			Vector3(1.0, 1.2, side * 3.05),
			verdigris_mat,
			false
		)

	_add_box_mesh(
		port,
		"TimberSetCapBeam",
		Vector3(0.65, 0.55, 6.4),
		Vector3(0.9, 4.15, 0.0),
		timber_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"PorcelainDepthMarker",
		Vector3(0.12, 1.4, 0.34),
		Vector3(1.6, 1.8, -2.75),
		brass_mat,
		false
	)
	_add_box_mesh(
		port,
		"DriftCarbideLamp",
		Vector3(0.24, 0.32, 0.24),
		Vector3(1.6, 3.1, 2.55),
		lamp_mat,
		false
	)

	# 竖向海底防水铁闸（单步 4.0m 升降）
	var gate := Node3D.new()
	gate.name = "SubseaWaterproofGate"
	gate.position = Vector3(1.65, 2.0, 0.0)
	port.add_child(gate)
	_add_box_mesh(
		gate,
		"WaterproofIronPlate",
		Vector3(0.45, 3.8, 5.2),
		Vector3.ZERO,
		iron_mat,
		false
	)
	_add_box_mesh(
		gate,
		"GateSealBrassStrip",
		Vector3(0.50, 0.24, 5.2),
		Vector3(0.0, -1.8, 0.0),
		brass_mat,
		false
	)

	# 海底矿道海水面（零阴影）
	var water := _add_box_mesh(
		port,
		"SeabedFloodWater",
		Vector3(2.2, 0.18, 5.4),
		Vector3(1.2, 0.65, 0.0),
		water_mat,
		false
	)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return {"gate": gate, "water": water}


func _build_pump_house_door_transition(
	port: Marker3D,
	inward_dir: Vector3,
	has_tidal_water: bool
) -> MeshInstance3D:
	var rock_mat := F35Materials.dark_hornfels_cliff_rock()
	var coping_mat := F35Materials.salt_bleached_granite_coping()
	var iron_mat := F35Materials.cast_iron_pump_bob_and_rails()
	var water_mat := F35Materials.atlantic_tidal_seawater()
	var verdigris_mat := F35Materials.verdigris_waterline_stone()

	var along_x: bool = absf(inward_dir.x) > 0.5
	var sill_size := Vector3(1.8, 0.40, 2.6) if along_x else Vector3(2.6, 0.40, 1.8)
	_add_box_mesh(
		port,
		"AditGraniteSill",
		sill_size,
		inward_dir * 0.9 + Vector3(0.0, -0.20, 0.0),
		coping_mat,
		build_collision
	)
	for side: float in [-1.0, 1.0]:
		var lat := Vector3(0.0, 0.0, side * 1.45) if along_x else Vector3(side * 1.45, 0.0, 0.0)
		var jamb_size := Vector3(1.6, 3.4, 0.55) if along_x else Vector3(0.55, 3.4, 1.6)
		_add_box_mesh(
			port,
			"AditDoorJamb_" + ("A" if side > 0.0 else "B"),
			jamb_size,
			inward_dir * 0.8 + lat + Vector3(0.0, 1.7, 0.0),
			rock_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"SaltWaterlineBand_" + ("A" if side > 0.0 else "B"),
			Vector3(1.64, 0.35, 0.58) if along_x else Vector3(0.58, 0.35, 1.64),
			inward_dir * 0.8 + lat + Vector3(0.0, 0.8, 0.0),
			verdigris_mat,
			false
		)

	var lintel_size := Vector3(1.6, 0.55, 3.55) if along_x else Vector3(3.55, 0.55, 1.6)
	_add_box_mesh(
		port,
		"AditIronLintel",
		lintel_size,
		inward_dir * 0.8 + Vector3(0.0, 3.45, 0.0),
		iron_mat,
		build_collision
	)

	if has_tidal_water:
		var water := _add_box_mesh(
			port,
			"TidalAditWater",
			Vector3(2.3, 0.16, 1.8),
			inward_dir * 0.9 + Vector3(0.0, 0.35, 0.0),
			water_mat,
			false
		)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return water

	return null


func _build_cliff_top_shaft_transition(port: Marker3D) -> void:
	var coping_mat := F35Materials.salt_bleached_granite_coping()
	var iron_mat := F35Materials.cast_iron_pump_bob_and_rails()

	# 6×6m 崖顶分选场通风天井围框（零碰撞、零阴影）
	for side: float in [-1.0, 1.0]:
		var curb_ns := _add_box_mesh(
			port,
			"VentCurbNS_" + ("S" if side > 0.0 else "N"),
			Vector3(6.4, 0.48, 0.48),
			Vector3(0.0, 0.0, side * 3.15),
			coping_mat,
			false
		)
		curb_ns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var curb_ew := _add_box_mesh(
			port,
			"VentCurbEW_" + ("E" if side > 0.0 else "W"),
			Vector3(0.48, 0.48, 6.4),
			Vector3(side * 3.15, 0.0, 0.0),
			iron_mat,
			false
		)
		curb_ew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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


## 根据海崖锡矿抽水压力与潮汐状态 mode (0=常态P2稳压浅水W1, 1=F37 P3满载强排W0升闸, 2=P0停泵倒灌W3降闸闭锁)
## 动态更新 5 端口导通率与防水铁闸/海水液面，并发射 port_conductance_changed。
func set_mine_state(mode: int) -> Array[Dictionary]:
	return _apply_mine_state_internal(mode, true)


func update_dynamic_conductance(mode: int) -> Array[Dictionary]:
	return _apply_mine_state_internal(mode, true)


func _apply_mine_state_internal(mode: int, emit_signals: bool) -> Array[Dictionary]:
	_current_mine_mode = clampi(mode, 0, 2)

	var gate_y: float = 3.8
	var seabed_water_vis: bool = true
	var seabed_water_y: float = 0.45
	var tidal_water_vis: bool = true
	var tidal_water_y: float = 0.30

	var w_em1_cond := PackedFloat32Array([0.90, 0.75, 0.45, 0.90, 0.10])
	var s_e0_cond := PackedFloat32Array([0.85, 0.90, 0.70, 0.85, 0.50])
	var w_note := "常态 F34 P2 稳压浅水 W1(1.2m)，海底矿道涉水通行"
	var s_note := "平硐出海石码头常态潮位，向 F36 输出 W2"

	match _current_mine_mode:
		1:
			gate_y = 5.6
			seabed_water_vis = false
			tidal_water_vis = false
			w_em1_cond = PackedFloat32Array([1.00, 0.85, 0.60, 0.95, 0.10])
			s_e0_cond = PackedFloat32Array([0.95, 0.92, 0.75, 0.85, 0.50])
			w_note = "F37 P3 满载强排至 W0，海底防水铁闸升起 4m，深海矿道全干开放"
			s_note = "强排巨量排水直泻 F36(W3)，平硐干燥全通"
		2:
			gate_y = 1.9
			seabed_water_vis = true
			seabed_water_y = 2.4
			tidal_water_vis = true
			tidal_water_y = 1.4
			w_em1_cond = PackedFloat32Array([0.15, 0.10, 0.15, 0.70, 0.25])
			s_e0_cond = PackedFloat32Array([0.45, 0.85, 0.60, 0.90, 0.55])
			w_note = "F37 P0 停泵海水倒灌 W3，防水铁闸降落闭锁（nav=0.15）"
			s_note = "大西洋高潮涌浪倒灌平硐，向 F36 断流 W0"

	if _subsea_iron_gate != null:
		_subsea_iron_gate.position.y = gate_y
	if _seabed_water_plane != null:
		_seabed_water_plane.visible = seabed_water_vis
		_seabed_water_plane.position.y = seabed_water_y
	if _tidal_adit_water != null:
		_tidal_adit_water.visible = tidal_water_vis
		_tidal_adit_water.position.y = tidal_water_y

	_apply_port_state("F35_W_Em1", w_em1_cond, w_note, emit_signals)
	_apply_port_state("F35_S_E0", s_e0_cond, s_note, emit_signals)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"mine_mode": _current_mine_mode,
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
