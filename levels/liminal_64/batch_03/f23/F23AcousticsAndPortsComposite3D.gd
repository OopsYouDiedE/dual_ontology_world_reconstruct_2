@tool
class_name F23AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F23 · 林下干涸峡谷与巨树倒木独木桥（S09-09，吸收 S09-02）
## SA-08：声学混响区（REV_0, RT60=0.8s）与 6 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..28m], Y in [-8..+12m], Z in [0..40m]。

const F23Materials := preload("res://levels/liminal_64/batch_03/f23/F23Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const ENVELOPE_SIZE := Vector3(28.0, 20.0, 40.0)
const ENVELOPE_ORIGIN := Vector3(0.0, -8.0, 0.0)

@export_enum("A_Canonical", "B_TorrentFloodM2", "C_CollapsedHollowLog") var variant_mode: int = 0:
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
var _log_sled_w: Node3D = null
var _log_sled_e: Node3D = null
var _torrent_sill_n: MeshInstance3D = null
var _torrent_sill_s: MeshInstance3D = null
var _current_log_slot: int = 0
var _current_water_tier: int = 0


func shape_key() -> Array:
	return ["f23_acoustics_and_ports", variant_mode, build_collision]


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
	_log_sled_w = null
	_log_sled_e = null
	_torrent_sill_n = null
	_torrent_sill_s = null

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()

	match variant_mode:
		1:
			update_dynamic_conductance(2, 3)
		2:
			update_dynamic_conductance(1, 1)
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
	area.name = "ReverbZone_DryCanyonCanopy"
	area.position = Vector3(14.0, 2.0, 20.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_0"
	area.reverb_bus_amount = 0.22
	area.reverb_bus_uniformity = 0.65
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F23")
	area.set_meta(&"reverb_tier", "REV_0")
	area.set_meta(&"rt60_seconds", 0.8)
	area.set_meta(&"room_size", 0.30)
	area.set_meta(&"damping", 0.78)
	area.set_meta(&"wet", 0.22)
	area.set_meta(&"predelay_msec", 22.0)
	area.set_meta(&"noise_floor_dba", 32.0)
	area.set_meta(&"noise_floor_source", "林冠松涛与微风枯叶底噪")
	area.set_meta(&"dry_twig_snap_dba", 60.0)
	area.set_meta(&"log_fiber_tear_dba", 78.0)
	area.set_meta(&"log_chute_impact_dba", 84.0)
	area.set_meta(&"waveguide_low_hz", Vector2(80.0, 320.0))
	area.set_meta(&"waveguide_high_hz", Vector2(2000.0, 5000.0))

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
		"F23_ACO_CanopyFloor",
		"ambient_floor",
		"林冠松涛与微风枯叶底噪 (32 dBA)",
		Vector3(14.0, 10.5, 20.0),
		32.0
	)
	_add_acoustic_anchor(
		root,
		"F23_ACO_HollowLogWaveguide",
		"waveguide_tube",
		"中空倒木管状低频波导 80-320Hz / 纤维撕裂 (78 dBA)",
		Vector3(14.0, 4.6, 20.0),
		78.0
	)
	_add_acoustic_anchor(
		root,
		"F23_ACO_CanyonTwigReflector",
		"acoustic_reflector",
		"V形干涸谷底枯枝脆响 2-5kHz 向上反射区 (60 dBA)",
		Vector3(14.0, -3.5, 20.0),
		60.0
	)
	_add_acoustic_anchor(
		root,
		"F23_ACO_LogChuteImpact",
		"transient_source",
		"上方溜木道原木撞击瞬态 (84 dBA)",
		Vector3(24.5, 8.2, 14.0),
		84.0
	)
	_add_acoustic_anchor(
		root,
		"F23_ACO_WaterwheelRatchet",
		"mechanical_source",
		"水轮棘爪脱扣与铸铁滑槽 M0-M2 步进声源",
		Vector3(4.0, 1.5, 20.0),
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

	# 1. F23_N_Em1: N / E-1(-4m)
	var p_n_em1 := _create_port(
		ports_root,
		"F23_N_Em1",
		"N",
		"E-1(-4m)",
		Vector3(14.0, -4.0, 0.0),
		"AP_Chasm",
		Vector2(16.0, 12.0),
		PackedFloat32Array([0.85, 0.90, 0.70, 0.80, 0.15]),
		PackedStringArray(["WaterBus", "FogBus"]),
		"干涸鹅卵石河床北峡口；W3 急流封谷底时 nav 降至 0.15"
	)
	_torrent_sill_n = _build_canyon_chasm_transition(p_n_em1, 1.0)

	# 2. F23_S_Em1: S / E-1(-4m)
	var p_s_em1 := _create_port(
		ports_root,
		"F23_S_Em1",
		"S",
		"E-1(-4m)",
		Vector3(14.0, -4.0, 40.0),
		"AP_Chasm",
		Vector2(16.0, 12.0),
		PackedFloat32Array([0.85, 0.90, 0.70, 0.80, 0.15]),
		PackedStringArray(["WaterBus", "FogBus"]),
		"干涸峡谷南峡口与下游暗涵入口；W3 急流封谷底时 nav 降至 0.15"
	)
	_torrent_sill_s = _build_canyon_chasm_transition(p_s_em1, -1.0)

	# 3. F23_W_E1: W / E1(+4m)
	var p_w_e1 := _create_port(
		ports_root,
		"F23_W_E1",
		"W",
		"E1(+4m)",
		Vector3(0.0, 4.0, 20.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.75, 0.95, 0.80, 0.85, 0.85]),
		PackedStringArray(["MechanicalBus", "PressureBus"]),
		"西崖倒木桥头与 M0-M2 铸铁滑槽；倒木折断时 nav 降至 0.20"
	)
	_log_sled_w = _build_log_bridge_gallery_transition(p_w_e1, 1.0)

	# 4. F23_E_E1: E / E1(+4m)
	var p_e_e1 := _create_port(
		ports_root,
		"F23_E_E1",
		"E",
		"E1(+4m)",
		Vector3(28.0, 4.0, 20.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.75, 0.95, 0.80, 0.85, 0.85]),
		PackedStringArray(["MechanicalBus", "PressureBus"]),
		"东崖倒木桥台与碎石斜槽接口；倒木折断时 nav 降至 0.20"
	)
	_log_sled_e = _build_log_bridge_gallery_transition(p_e_e1, -1.0)

	# 5. F23_E_E2: E / E2(+8m)
	var p_e_e2 := _create_port(
		ports_root,
		"F23_E_E2",
		"E",
		"E2(+8m)",
		Vector3(28.0, 8.0, 20.0),
		"AP_Nave",
		Vector2(12.0, 8.0),
		PackedFloat32Array([0.90, 0.95, 0.75, 0.80, 0.65]),
		PackedStringArray(["PressureBus", "FogBus"]),
		"东侧高崖林缘步道与 F24 拉索接口；M2 档位时与高位栈道全通"
	)
	_build_upper_forest_nave_transition(p_e_e2)

	# 6. F23_UP_E3: UP / 林冠隙
	var p_up_e3 := _create_port(
		ports_root,
		"F23_UP_E3",
		"UP",
		"E3(+12m)",
		Vector3(14.0, 12.0, 20.0),
		"AP_Shaft",
		Vector2(16.0, 24.0),
		PackedFloat32Array([0.00, 0.85, 0.60, 0.80, 0.95]),
		PackedStringArray(["FogBus", "WindBus"]),
		"16x24m 林冠月光裂隙与松涛通气竖井（树叶零碰撞零遮挡）"
	)
	_build_canopy_shaft_transition(p_up_e3)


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


func _build_canyon_chasm_transition(port: Marker3D, inward_z: float) -> MeshInstance3D:
	var rock_mat := F23Materials.wet_canyon_rock()
	var bark_mat := F23Materials.dark_giant_bark()
	var cobble_mat := F23Materials.cobble_riverbed()
	var moss_mat := F23Materials.wet_green_moss()
	var porcelain_mat := F23Materials.porcelain_boundary_stone()
	var brass_mat := F23Materials.brass_survey_stake()
	var water_mat := F23Materials.torrent_water()

	# 鹅卵石河床平滑过渡门槛
	_add_box_mesh(
		port,
		"CobbleRiverbedSill",
		Vector3(16.0, 0.6, 2.8),
		Vector3(0.0, -0.3, inward_z * 1.4),
		cobble_mat,
		build_collision
	)

	# 两侧干砌毛石护崖翼墙 + 盘根树根嵌合护岸
	for side: float in [-1.0, 1.0]:
		var wing_x: float = side * 8.6
		_add_box_mesh(
			port,
			"CanyonWingRock_" + ("R" if side > 0.0 else "L"),
			Vector3(1.6, 11.6, 3.2),
			Vector3(wing_x, 5.5, inward_z * 1.5),
			rock_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"MossLedge_" + ("R" if side > 0.0 else "L"),
			Vector3(1.9, 0.5, 3.4),
			Vector3(wing_x, 11.4, inward_z * 1.5),
			moss_mat,
			false
		)
		# 盘根斜撑树根（与风化岩块嵌合）
		var root_buttress := _add_box_mesh(
			port,
			"RootButtress_" + ("R" if side > 0.0 else "L"),
			Vector3(0.85, 5.2, 0.95),
			Vector3(side * 7.6, 2.4, inward_z * 1.9),
			bark_mat,
			build_collision
		)
		root_buttress.rotation_degrees = Vector3(0.0, 0.0, side * 14.0)

		# 白瓷界碑与黄铜经纬仪基桩
		_add_box_mesh(
			port,
			"PorcelainBoundary_" + ("R" if side > 0.0 else "L"),
			Vector3(0.32, 0.95, 0.24),
			Vector3(side * 7.3, 0.48, inward_z * 0.7),
			porcelain_mat,
			false
		)
		_add_cyl_mesh(
			port,
			"BrassSurveyStake_" + ("R" if side > 0.0 else "L"),
			0.07,
			0.09,
			0.75,
			Vector3(side * 6.8, 0.38, inward_z * 0.55),
			brass_mat,
			false
		)

	# 急流液面（W2/W3 可见）
	var torrent := _add_box_mesh(
		port,
		"TorrentWaterSill",
		Vector3(15.6, 0.35, 3.0),
		Vector3(0.0, 1.4, inward_z * 1.5),
		water_mat,
		false
	)
	torrent.visible = false
	return torrent


func _build_log_bridge_gallery_transition(port: Marker3D, inward_x: float) -> Node3D:
	var rock_mat := F23Materials.wet_canyon_rock()
	var ridge_mat := F23Materials.debarked_pale_ridge()
	var slot_mat := F23Materials.cast_iron_slot()
	var bark_mat := F23Materials.dark_giant_bark()
	var moss_mat := F23Materials.wet_green_moss()
	var brass_mat := F23Materials.brass_survey_stake()
	var lantern_mat := F23Materials.storm_lantern_glow()

	# 1.2m 干砌毛石护崖桥台与楔形土坡石台
	_add_box_mesh(
		port,
		"DryStoneAbutment",
		Vector3(2.4, 2.4, 6.8),
		Vector3(inward_x * 1.2, -1.2, 0.0),
		rock_mat,
		build_collision
	)
	# 去皮泛白踩脊引导门槛（明确可走边沿）
	_add_box_mesh(
		port,
		"DebarkedApproachRidge",
		Vector3(2.2, 0.22, 1.6),
		Vector3(inward_x * 1.1, 0.11, 0.0),
		ridge_mat,
		build_collision
	)
	# M0-M2 铸铁横向步进滑槽（长度覆盖 ±4m 偏移）
	_add_box_mesh(
		port,
		"CastIronSlideTrack",
		Vector3(0.65, 0.28, 10.4),
		Vector3(inward_x * 2.1, -0.08, 0.0),
		slot_mat,
		build_collision
	)

	# 两侧桥头石墩、留 1.2m 缺口的林业木栏与桥头煤气风灯柱
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"GalleryPier_" + ("S" if side > 0.0 else "N"),
			Vector3(1.2, 4.2, 1.1),
			Vector3(inward_x * 0.65, 2.0, side * 3.45),
			rock_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"PierMossCap_" + ("S" if side > 0.0 else "N"),
			Vector3(1.35, 0.28, 1.25),
			Vector3(inward_x * 0.65, 4.2, side * 3.45),
			moss_mat,
			false
		)
		_add_box_mesh(
			port,
			"ForestryHandrail_" + ("S" if side > 0.0 else "N"),
			Vector3(2.0, 0.16, 0.16),
			Vector3(inward_x * 1.4, 1.05, side * 2.15),
			bark_mat,
			false
		)
		_add_cyl_mesh(
			port,
			"BrassSlotMarker_" + ("S" if side > 0.0 else "N"),
			0.06,
			0.06,
			0.55,
			Vector3(inward_x * 2.1, 0.26, side * 4.0),
			brass_mat,
			false
		)

	# 桥头煤气风灯（视觉灯罩，零额外阴影开销）
	_add_cyl_mesh(
		port,
		"StormLanternPost",
		0.08,
		0.10,
		2.3,
		Vector3(inward_x * 1.4, 1.15, -2.55),
		slot_mat,
		false
	)
	_add_box_mesh(
		port,
		"StormLanternGlobe",
		Vector3(0.26, 0.36, 0.26),
		Vector3(inward_x * 1.4, 2.45, -2.55),
		lantern_mat,
		false
	)

	# 可沿 Z 轴 M0/M1/M2 平移的倒木铁箍滑靴
	var sled := Node3D.new()
	sled.name = "LogIronCollarSled"
	sled.position = Vector3(inward_x * 2.1, 0.12, 0.0)
	port.add_child(sled)

	_add_box_mesh(
		sled,
		"IronCollarClamp",
		Vector3(0.85, 0.45, 2.2),
		Vector3.ZERO,
		slot_mat,
		false
	)
	_add_box_mesh(
		sled,
		"LogEndPaleTrim",
		Vector3(0.70, 0.18, 1.4),
		Vector3(0.0, 0.28, 0.0),
		ridge_mat,
		false
	)
	return sled


func _build_upper_forest_nave_transition(port: Marker3D) -> void:
	var rock_mat := F23Materials.wet_canyon_rock()
	var bark_mat := F23Materials.dark_giant_bark()
	var ridge_mat := F23Materials.debarked_pale_ridge()
	var moss_mat := F23Materials.wet_green_moss()
	var porcelain_mat := F23Materials.porcelain_boundary_stone()
	var slot_mat := F23Materials.cast_iron_slot()

	# 东侧 E2 崖顶林缘门槛与去皮引导缘石
	_add_box_mesh(
		port,
		"CliffEdgeThreshold",
		Vector3(2.4, 0.6, 12.0),
		Vector3(-1.2, -0.3, 0.0),
		rock_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"CliffEdgePaleCurb",
		Vector3(0.45, 0.16, 11.4),
		Vector3(-2.15, 0.08, 0.0),
		ridge_mat,
		false
	)

	# 两侧巨树主干门柱与通向 F24 的铁拉索导轮座
	for side: float in [-1.0, 1.0]:
		_add_cyl_mesh(
			port,
			"GiantTrunkPortal_" + ("S" if side > 0.0 else "N"),
			0.95,
			1.25,
			8.2,
			Vector3(-1.1, 4.1, side * 6.4),
			bark_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"RootCollarMoss_" + ("S" if side > 0.0 else "N"),
			Vector3(2.2, 0.45, 2.2),
			Vector3(-1.1, 0.22, side * 6.4),
			moss_mat,
			false
		)

	_add_box_mesh(
		port,
		"PorcelainTrailStone",
		Vector3(0.30, 1.05, 0.30),
		Vector3(-0.75, 0.52, -5.2),
		porcelain_mat,
		false
	)
	_add_box_mesh(
		port,
		"F24TensionCableBlock",
		Vector3(0.9, 0.55, 0.75),
		Vector3(-1.3, 0.35, 5.1),
		slot_mat,
		build_collision
	)


func _build_canopy_shaft_transition(port: Marker3D) -> void:
	var bark_mat := F23Materials.dark_giant_bark()
	var needle_mat := F23Materials.pine_canopy_needle()

	# 16×24m 林冠月光裂隙四周的巨枝围框与松针冠檐（树叶严格零碰撞、零阴影）
	for side: float in [-1.0, 1.0]:
		var branch_x := _add_box_mesh(
			port,
			"CanopyLimbEW_" + ("E" if side > 0.0 else "W"),
			Vector3(1.1, 0.85, 24.4),
			Vector3(side * 8.4, -0.35, 0.0),
			bark_mat,
			false
		)
		branch_x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var needle_ew := _add_box_mesh(
			port,
			"PineSkirtEW_" + ("E" if side > 0.0 else "W"),
			Vector3(2.8, 0.55, 25.0),
			Vector3(side * 9.2, 0.25, 0.0),
			needle_mat,
			false
		)
		needle_ew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var branch_z := _add_box_mesh(
			port,
			"CanopyLimbNS_" + ("S" if side > 0.0 else "N"),
			Vector3(16.8, 0.85, 1.1),
			Vector3(0.0, -0.35, side * 12.4),
			bark_mat,
			false
		)
		branch_z.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var needle_ns := _add_box_mesh(
			port,
			"PineSkirtNS_" + ("S" if side > 0.0 else "N"),
			Vector3(18.0, 0.55, 2.8),
			Vector3(0.0, 0.25, side * 13.2),
			needle_mat,
			false
		)
		needle_ns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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


## 根据倒木步进档位 log_slot (0=M0中位, 1=M1左移-4m接树洞, 2=M2右移+4m接栈道)
## 与河床水位档位 water_tier (0=W0干涸, 1=W1 1.2m, 2=W2 2.4m, 3=W3 4.0m急流封谷)
## 动态更新 6 端口导通率与桥头滑靴位移。
func update_dynamic_conductance(log_slot: int, water_tier: int) -> Array[Dictionary]:
	_current_log_slot = clampi(log_slot, 0, 2)
	_current_water_tier = clampi(water_tier, 0, 3)

	var sled_offset_z: float = 0.0
	if _current_log_slot == 1:
		sled_offset_z = -4.0
	elif _current_log_slot == 2:
		sled_offset_z = 4.0

	if _log_sled_w != null:
		_log_sled_w.position.z = sled_offset_z
		_log_sled_w.visible = (variant_mode != 2)
	if _log_sled_e != null:
		_log_sled_e.position.z = sled_offset_z
		_log_sled_e.visible = (variant_mode != 2)

	var flood_visible: bool = _current_water_tier >= 2
	var flood_y: float = 0.8 if _current_water_tier == 2 else 2.2
	if _torrent_sill_n != null:
		_torrent_sill_n.visible = flood_visible
		_torrent_sill_n.position.y = flood_y
	if _torrent_sill_s != null:
		_torrent_sill_s.visible = flood_visible
		_torrent_sill_s.position.y = flood_y

	# 1. 峡谷底南北端口（受 WaterBus 控制）
	var canyon_cond := PackedFloat32Array([0.85, 0.90, 0.70, 0.80, 0.15])
	var canyon_note := "W0/W1 干涸或浅溪河床可全线通行"
	if _current_water_tier >= 3:
		canyon_cond = PackedFloat32Array([0.15, 0.85, 0.65, 0.92, 0.45])
		canyon_note = "W3 急流封锁干谷底，nav 降至 0.15"
	elif _current_water_tier == 2:
		canyon_cond = PackedFloat32Array([0.45, 0.88, 0.68, 0.86, 0.28])
		canyon_note = "W2 溪流漫滩涉水减速，nav 降至 0.45"

	_apply_port_state("F23_N_Em1", canyon_cond, canyon_note)
	_apply_port_state("F23_S_Em1", canyon_cond, canyon_note)

	# 2. 东西 E1 倒木桥口与东 E2 高崖林缘口（受 M0-M2 滑槽及折断变体控制）
	var w_e1_cond := PackedFloat32Array([0.75, 0.95, 0.80, 0.85, 0.85])
	var e_e1_cond := PackedFloat32Array([0.75, 0.95, 0.80, 0.85, 0.85])
	var e_e2_cond := PackedFloat32Array([0.90, 0.95, 0.75, 0.80, 0.65])
	var bridge_note := "M0 中位主崖倒木桥贯通"

	if variant_mode == 2:
		w_e1_cond = PackedFloat32Array([0.20, 0.95, 0.85, 0.82, 0.98])
		e_e1_cond = PackedFloat32Array([0.20, 0.95, 0.85, 0.82, 0.98])
		bridge_note = "公理回滚致空心倒木折断坠谷，E1 桥面永久中断"
	elif _current_log_slot == 1:
		w_e1_cond = PackedFloat32Array([0.65, 0.95, 0.78, 0.88, 0.85])
		e_e1_cond = PackedFloat32Array([0.55, 0.95, 0.78, 0.88, 0.88])
		bridge_note = "M1 档位左移 4m 对接空心树洞密道"
	elif _current_log_slot == 2:
		w_e1_cond = PackedFloat32Array([0.60, 0.95, 0.80, 0.85, 0.88])
		e_e1_cond = PackedFloat32Array([0.85, 0.95, 0.80, 0.85, 0.80])
		e_e2_cond = PackedFloat32Array([0.95, 0.95, 0.78, 0.82, 0.60])
		bridge_note = "M2 档位右移 4m 接通高崖栈道并拉索触发 F24(P1)"

	_apply_port_state("F23_W_E1", w_e1_cond, bridge_note)
	_apply_port_state("F23_E_E1", e_e1_cond, bridge_note)
	_apply_port_state("F23_E_E2", e_e2_cond, bridge_note)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"log_slot": _current_log_slot,
			"water_tier": _current_water_tier,
		})
	return snapshot


func sync_ports_for_state(log_slot: int, water_tier: int) -> Array[Dictionary]:
	return update_dynamic_conductance(log_slot, water_tier)


func _apply_port_state(port_id: String, conductance: PackedFloat32Array, note: String) -> void:
	if not _ports.has(port_id):
		return
	var port: Marker3D = _ports[port_id]
	port.set("conductance", conductance)
	port.set("dynamic_note", note)
