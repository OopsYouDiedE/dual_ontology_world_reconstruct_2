@tool
class_name F26AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F26 · 维多利亚公共浴场巨池（S05-07，Level 37）
## SA-08：声学混响区（REV_3, RT60=5.6s）与 6 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..28m], Y in [-4..+12m], Z in [0..40m]。

const F26Materials := preload("res://levels/liminal_64/batch_04/f26/F26Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const ENVELOPE_SIZE := Vector3(28.0, 16.0, 40.0)

@export_enum("A_Canonical", "B_SteamingHighWaterB2W3", "C_DrainedPoolMistCulvert") var variant_mode: int = 0:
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
var _bridge_apron_n: Node3D = null
var _bridge_apron_s: Node3D = null
var _water_sill_n: MeshInstance3D = null
var _water_sill_s: MeshInstance3D = null
var _current_bridge_slot: int = 1
var _current_water_tier: int = 2


func shape_key() -> Array:
	return ["f26_acoustics_and_ports", variant_mode, build_collision]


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
	_bridge_apron_n = null
	_bridge_apron_s = null
	_water_sill_n = null
	_water_sill_s = null

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()

	match variant_mode:
		1:
			update_dynamic_conductance(2, 3)
		2:
			update_dynamic_conductance(0, 0)
		_:
			update_dynamic_conductance(1, 2)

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
	area.name = "ReverbZone_VictorianBathhousePool"
	area.position = Vector3(14.0, 4.0, 20.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_3"
	area.reverb_bus_amount = 0.68
	area.reverb_bus_uniformity = 0.85
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F26")
	area.set_meta(&"reverb_tier", "REV_3")
	area.set_meta(&"rt60_seconds", 5.6)
	area.set_meta(&"room_size", 0.98)
	area.set_meta(&"damping", 0.14)
	area.set_meta(&"wet", 0.68)
	area.set_meta(&"predelay_msec", 128.0)
	area.set_meta(&"noise_floor_dba", 33.0)
	area.set_meta(&"noise_floor_source", "溢水槽细流、稀疏水滴与热水管低鸣底噪")
	area.set_meta(&"wading_step_dba", 62.0)
	area.set_meta(&"deep_splash_dba", 80.0)
	area.set_meta(&"steam_valve_vent_dba", 87.0)
	area.set_meta(&"wake_threshold_dba", 65.0)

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
		"F26_ACO_OverflowDripFloor",
		"ambient_floor",
		"溢水槽细流与稀疏水滴底噪 (33 dBA)",
		Vector3(14.0, 0.5, 20.0),
		33.0
	)
	_add_acoustic_anchor(
		root,
		"F26_ACO_WadingSplashPlane",
		"transient_source",
		"浅水台阶涉水与深水泼水声源 (62-80 dBA)",
		Vector3(14.0, -0.4, 14.0),
		62.0
	)
	_add_acoustic_anchor(
		root,
		"F26_ACO_SteamBrassValve",
		"transient_source",
		"蒸汽铜阀泄汽与铜蒸汽哨前兆 (87 dBA)",
		Vector3(3.2, -3.0, 20.0),
		87.0
	)
	_add_acoustic_anchor(
		root,
		"F26_ACO_TiledVaultWaveguide",
		"waveguide_vault",
		"釉面瓷砖筒拱 5.6s 低损耗迷宫波导",
		Vector3(14.0, 7.5, 20.0),
		65.0
	)
	_add_acoustic_anchor(
		root,
		"F26_ACO_SubmergedArchCulvert",
		"waveguide_culvert",
		"水下瓷砖暗渠分水拱门折射通道",
		Vector3(14.0, -3.2, 26.0),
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

	# 1. F26_N_E0: N / E0(0m)
	var p_n_e0 := _create_port(
		ports_root,
		"F26_N_E0",
		"N",
		"E0(0m)",
		Vector3(14.0, 0.0, 0.0),
		"AP_Nave",
		Vector2(12.0, 8.0),
		PackedFloat32Array([0.90, 0.90, 0.95, 0.95, 0.30]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"北侧主浴池瓷砖拱门与可伸缩柚木活动桥接口"
	)
	var n_refs := _build_bathhouse_nave_transition(p_n_e0, 1.0)
	_bridge_apron_n = n_refs["bridge_apron"]
	_water_sill_n = n_refs["water_sill"]

	# 2. F26_S_E0: S / E0(0m)
	var p_s_e0 := _create_port(
		ports_root,
		"F26_S_E0",
		"S",
		"E0(0m)",
		Vector3(14.0, 0.0, 40.0),
		"AP_Nave",
		Vector2(12.0, 8.0),
		PackedFloat32Array([0.90, 0.90, 0.95, 0.95, 0.30]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"南侧主浴池瓷砖拱门与可伸缩柚木活动桥接口"
	)
	var s_refs := _build_bathhouse_nave_transition(p_s_e0, -1.0)
	_bridge_apron_s = s_refs["bridge_apron"]
	_water_sill_s = s_refs["water_sill"]

	# 3. F26_E_E1: E / E1(+4m)
	var p_e_e1 := _create_port(
		ports_root,
		"F26_E_E1",
		"E",
		"E1(+4m)",
		Vector3(28.0, 4.0, 20.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([1.00, 0.90, 0.95, 0.95, 0.55]),
		PackedStringArray(["PressureBus"]),
		"东侧二层更衣拱券观景挑廊与跨池瓷砖拱桥入口"
	)
	_build_cloister_gallery_transition(p_e_e1, -1.0)

	# 4. F26_W_E1: W / E1(+4m)
	var p_w_e1 := _create_port(
		ports_root,
		"F26_W_E1",
		"W",
		"E1(+4m)",
		Vector3(0.0, 4.0, 20.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([1.00, 0.90, 0.95, 0.95, 0.55]),
		PackedStringArray(["PressureBus"]),
		"西侧二层更衣拱券观景挑廊与蒸汽主管接口（直通 F29）"
	)
	_build_cloister_gallery_transition(p_w_e1, 1.0)

	# 5. F26_W_Em1: W / E-1(-4m)
	var p_w_em1 := _create_port(
		ports_root,
		"F26_W_Em1",
		"W",
		"E-1(-4m)",
		Vector3(0.0, -4.0, 20.0),
		"AP_Door",
		Vector2(2.4, 3.2),
		PackedFloat32Array([0.95, 0.75, 0.40, 0.80, 0.00]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"西侧池底锅炉干廊与暗渠排污暗门；冷雾倒灌暗渠时 nav 降至 0.25"
	)
	_build_boiler_culvert_door_transition(p_w_em1)

	# 6. F26_UP_E2: UP / E2(+8m)
	var p_up_e2 := _create_port(
		ports_root,
		"F26_UP_E2",
		"UP",
		"E2(+8m)",
		Vector3(14.0, 8.0, 20.0),
		"AP_Oculus",
		Vector2(16.0, 8.0),
		PackedFloat32Array([0.00, 0.85, 1.00, 0.85, 0.90]),
		PackedStringArray(["PressureBus", "WindBus"]),
		"16x8m 中跨通长磨砂天窗与防雾百叶采光口"
	)
	_build_frosted_skylight_oculus_transition(p_up_e2)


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


func _build_bathhouse_nave_transition(port: Marker3D, inward_z: float) -> Dictionary:
	var cream_mat := F26Materials.cream_glazed_tile()
	var slate_mat := F26Materials.slate_poolside_tile()
	var marble_mat := F26Materials.carrara_marble_coping()
	var mosaic_mat := F26Materials.mosaic_waterline_blue()
	var bronze_mat := F26Materials.dark_bronze_railing()
	var brass_mat := F26Materials.brass_valve_and_depth_plate()
	var teak_mat := F26Materials.teak_retractable_bridge()
	var water_mat := F26Materials.pool_aqua_water()
	var lamp_mat := F26Materials.cloister_gas_globe_glow()

	# 青灰陶砖池畔门槛 + 卡拉拉大理石池沿 + 防滑排水篦子带
	_add_box_mesh(
		port,
		"PoolsideSlateDeck",
		Vector3(12.0, 0.50, 2.2),
		Vector3(0.0, -0.25, inward_z * 1.1),
		slate_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"CarraraPoolCoping",
		Vector3(11.8, 0.16, 0.45),
		Vector3(0.0, 0.08, inward_z * 2.05),
		marble_mat,
		false
	)
	_add_box_mesh(
		port,
		"DrainageGrateStrip",
		Vector3(11.4, 0.06, 0.36),
		Vector3(0.0, 0.03, inward_z * 0.45),
		bronze_mat,
		false
	)

	# 1.2m 纵深彩釉陶土拱门柱墩 + 深蓝马赛克水位线 + 白瓷水深牌 + 煤气球灯
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"GlazedArchPier_" + ("R" if side > 0.0 else "L"),
			Vector3(1.3, 8.2, 1.4),
			Vector3(side * 6.45, 4.1, inward_z * 0.7),
			cream_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"MosaicWaterlineBand_" + ("R" if side > 0.0 else "L"),
			Vector3(1.36, 0.32, 1.46),
			Vector3(side * 6.45, 1.4, inward_z * 0.7),
			mosaic_mat,
			false
		)
		_add_box_mesh(
			port,
			"BrassDepthPlate_" + ("R" if side > 0.0 else "L"),
			Vector3(0.14, 1.2, 0.32),
			Vector3(side * 5.75, 1.5, inward_z * 0.8),
			brass_mat,
			false
		)
		_add_box_mesh(
			port,
			"CloisterGasGlobe_" + ("R" if side > 0.0 else "L"),
			Vector3(0.30, 0.30, 0.30),
			Vector3(side * 5.65, 3.6, inward_z * 0.9),
			lamp_mat,
			false
		)

	# 门头防雾百叶风幕套
	_add_box_mesh(
		port,
		"DemisterLouverHeader",
		Vector3(13.8, 0.85, 1.4),
		Vector3(0.0, 8.15, inward_z * 0.7),
		cream_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"LouverBronzeBaffle",
		Vector3(11.8, 0.28, 0.45),
		Vector3(0.0, 7.62, inward_z * 1.15),
		bronze_mat,
		false
	)

	# 池面双段可伸缩柚木活动桥端头衔接板（B0/B1/B2 步进）
	var apron := Node3D.new()
	apron.name = "TeakBridgeApron"
	apron.position = Vector3(0.0, 0.04, inward_z * 2.6)
	port.add_child(apron)
	_add_box_mesh(
		apron,
		"TeakBridgeDeck",
		Vector3(3.4, 0.24, 3.2),
		Vector3.ZERO,
		teak_mat,
		false
	)
	_add_box_mesh(
		apron,
		"BridgeBrassLockPin",
		Vector3(3.6, 0.14, 0.22),
		Vector3(0.0, 0.14, -inward_z * 1.4),
		brass_mat,
		false
	)

	# 端口池水液面（单块小 AABB <= 12m，零阴影）
	var water_sill := _add_box_mesh(
		port,
		"PoolWaterEdgePlane",
		Vector3(11.4, 0.18, 2.4),
		Vector3(0.0, -0.35, inward_z * 3.4),
		water_mat,
		false
	)
	water_sill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return {"bridge_apron": apron, "water_sill": water_sill}


func _build_cloister_gallery_transition(port: Marker3D, inward_x: float) -> void:
	var cream_mat := F26Materials.cream_glazed_tile()
	var slate_mat := F26Materials.slate_poolside_tile()
	var marble_mat := F26Materials.carrara_marble_coping()
	var bronze_mat := F26Materials.dark_bronze_railing()
	var brass_mat := F26Materials.brass_valve_and_depth_plate()

	# 二层拱券观景廊瓷砖地板与卡拉拉大理石跳边
	_add_box_mesh(
		port,
		"GalleryTileDeck",
		Vector3(2.0, 0.45, 6.0),
		Vector3(inward_x * 1.0, -0.22, 0.0),
		slate_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"GalleryMarbleEdge",
		Vector3(0.36, 0.16, 5.8),
		Vector3(inward_x * 1.85, 0.08, 0.0),
		marble_mat,
		false
	)

	# 两侧釉面砖方柱与留 1.3m 缺口的暗古铜栏杆
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"CloisterPier_" + ("S" if side > 0.0 else "N"),
			Vector3(1.2, 4.2, 1.0),
			Vector3(inward_x * 0.65, 2.1, side * 3.35),
			cream_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"BronzeBalustrade_" + ("S" if side > 0.0 else "N"),
			Vector3(0.14, 1.05, 2.1),
			Vector3(inward_x * 1.75, 0.55, side * 1.75),
			bronze_mat,
			false
		)

	_add_box_mesh(
		port,
		"CloisterArchLintel",
		Vector3(1.2, 0.55, 7.6),
		Vector3(inward_x * 0.65, 4.2, 0.0),
		cream_mat,
		build_collision
	)
	# 明敷蒸汽主管铜箍
	_add_cyl_mesh(
		port,
		"SteamHeaderPipe",
		0.16,
		0.16,
		5.6,
		Vector3(inward_x * 0.5, 3.65, 0.0),
		brass_mat,
		false
	)


func _build_boiler_culvert_door_transition(port: Marker3D) -> void:
	var cream_mat := F26Materials.cream_glazed_tile()
	var slate_mat := F26Materials.slate_poolside_tile()
	var bronze_mat := F26Materials.dark_bronze_railing()
	var brass_mat := F26Materials.brass_valve_and_depth_plate()

	# 2.4×3.2m 池底锅炉干廊与暗渠排污暗门
	_add_box_mesh(
		port,
		"CulvertDoorSill",
		Vector3(1.6, 0.36, 2.6),
		Vector3(0.8, -0.18, 0.0),
		slate_mat,
		build_collision
	)
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"CulvertDoorJamb_" + ("S" if side > 0.0 else "N"),
			Vector3(1.4, 3.4, 0.55),
			Vector3(0.7, 1.7, side * 1.45),
			cream_mat,
			build_collision
		)
	_add_box_mesh(
		port,
		"CulvertDoorLintel",
		Vector3(1.4, 0.55, 3.45),
		Vector3(0.7, 3.45, 0.0),
		bronze_mat,
		build_collision
	)
	_add_cyl_mesh(
		port,
		"SteamVentWheel",
		0.26,
		0.26,
		0.18,
		Vector3(1.45, 1.45, -1.25),
		brass_mat,
		false
	)


func _build_frosted_skylight_oculus_transition(port: Marker3D) -> void:
	var bronze_mat := F26Materials.dark_bronze_railing()
	var glass_mat := F26Materials.frosted_skylight_glass()
	var cream_mat := F26Materials.cream_glazed_tile()

	# 16×8m 中跨通长磨砂天窗钢木桁架框
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"SkylightCurbNS_" + ("S" if side > 0.0 else "N"),
			Vector3(16.6, 0.55, 0.65),
			Vector3(0.0, 0.0, side * 4.25),
			cream_mat,
			false
		)
		_add_box_mesh(
			port,
			"SkylightCurbEW_" + ("E" if side > 0.0 else "W"),
			Vector3(0.65, 0.55, 8.6),
			Vector3(side * 8.25, 0.0, 0.0),
			bronze_mat,
			false
		)

	var skylight := _add_box_mesh(
		port,
		"FrostedSkylightGlass",
		Vector3(15.8, 0.16, 7.8),
		Vector3(0.0, 0.12, 0.0),
		glass_mat,
		false
	)
	skylight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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


## 根据池面伸缩木质活动桥档位 bridge_slot (0=B0缩回, 1=B1伸出4m通池心岛, 2=B2全伸8m)
## 与巨池水位档位 water_tier (0=W0排空露池底暗门, 1=W1 1.2m, 2=W2 2.4m, 3=W3 4.0m满水溢流)
## 动态更新 6 端口导通率与活动桥/液面视觉件。
## 注意：严禁在运行期调用 mesh_changed()，避免重建环警告！
func update_dynamic_conductance(bridge_slot: int, water_tier: int) -> Array[Dictionary]:
	_current_bridge_slot = clampi(bridge_slot, 0, 2)
	_current_water_tier = clampi(water_tier, 0, 3)

	var ext_offset: float = float(_current_bridge_slot) * 1.4
	if _bridge_apron_n != null:
		_bridge_apron_n.position.z = 1.6 + ext_offset
		_bridge_apron_n.visible = (_current_bridge_slot > 0)
	if _bridge_apron_s != null:
		_bridge_apron_s.position.z = -(1.6 + ext_offset)
		_bridge_apron_s.visible = (_current_bridge_slot > 0)

	var water_vis: bool = (_current_water_tier > 0)
	var water_y: float = -1.2 + float(_current_water_tier) * 0.35
	if _water_sill_n != null:
		_water_sill_n.visible = water_vis
		_water_sill_n.position.y = water_y
	if _water_sill_s != null:
		_water_sill_s.visible = water_vis
		_water_sill_s.position.y = water_y

	var e0_cond := PackedFloat32Array([0.90, 0.90, 0.95, 0.95, 0.30])
	var em1_cond := PackedFloat32Array([0.95, 0.75, 0.40, 0.80, 0.00])
	var e0_note := "活动桥 B%d / 水位 W%d 正常开放" % [_current_bridge_slot, _current_water_tier]
	var em1_note := "池底锅炉干廊与排污暗门常通"

	if variant_mode == 2:
		e0_cond = PackedFloat32Array([0.85, 0.96, 0.72, 0.95, 0.55])
		em1_cond = PackedFloat32Array([0.25, 0.98, 0.10, 0.85, 0.00])
		e0_note = "陶瓷浮球阀震碎水位骤降，池面活动桥缩回 B0"
		em1_note = "浓冷白雾倒吸灌满全部水下暗渠（触发 01），水下捷径报废"
	else:
		if _current_bridge_slot == 0:
			e0_cond[0] = 0.72
			e0_note = "活动桥缩回 B0，仅池畔回廊可通行"
		elif _current_bridge_slot == 2:
			e0_cond[0] = 0.98
			e0_note = "活动桥全伸 B2 贯通池心，双向高速通行"

		if _current_water_tier == 0:
			e0_cond[4] = 0.55
			em1_cond = PackedFloat32Array([1.00, 0.80, 0.50, 0.85, 0.00])
			em1_note = "W0 排空巨池，池底斜坡与锅炉房暗门全干燥开放"
		elif _current_water_tier >= 3:
			e0_cond[1] = 0.82
			em1_cond = PackedFloat32Array([0.65, 0.60, 0.30, 0.75, 0.00])
			em1_note = "W3 高水位热气升腾并向 F27 溢流，暗渠涉水限速"

	_apply_port_state("F26_N_E0", e0_cond, e0_note)
	_apply_port_state("F26_S_E0", e0_cond, e0_note)
	_apply_port_state("F26_W_Em1", em1_cond, em1_note)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"bridge_slot": _current_bridge_slot,
			"water_tier": _current_water_tier,
		})
	return snapshot


func sync_ports_for_state(bridge_slot: int, water_tier: int) -> Array[Dictionary]:
	return update_dynamic_conductance(bridge_slot, water_tier)


func _apply_port_state(port_id: String, conductance: PackedFloat32Array, note: String) -> void:
	if not _ports.has(port_id):
		return
	var port: Marker3D = _ports[port_id]
	port.set("conductance", conductance)
	port.set("dynamic_note", note)
