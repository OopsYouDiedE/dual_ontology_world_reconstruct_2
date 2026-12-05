@tool
class_name F31AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F31 · 多层交错地下圣堂与重力井（S04-07）
## SA-08：声学混响区（REV_3, RT60=5.2s）与 8 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..24m], Y in [-16..+8m], Z in [0..24m]。

signal port_conductance_changed(port_id: String, conductance: Array)

const F31Materials := preload("res://levels/liminal_64/batch_04/f31/F31Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const REVERB_VOLUME_SIZE := Vector3(24.0, 24.0, 24.0)

@export_enum("A_CanonicalGravitySanctum", "B_OpticWaterStepV3", "C_FrozenPressureLockV1") var variant_mode: int = 0:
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
var _counterweight_indicator: Node3D = null
var _current_gravity_slot: int = 2


func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_local_transform(true)
	if _try_bind_existing_children():
		_built_inputs = input_hash()
		Queue.remember(self)
		_apply_variant_gravity_slot(false)
		return
	super._ready()


func shape_key() -> Array:
	return ["f31_acoustics_and_ports", variant_mode, build_collision]


func plan_kind() -> String:
	return "liminal_acoustics_ports"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(24.0, 0.0),
		Vector2(24.0, 24.0),
		Vector2(0.0, 24.0),
	])


func rebuild() -> void:
	_clear_generated_children()
	_ports.clear()
	_counterweight_indicator = null

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()
	_apply_variant_gravity_slot(false)


func _try_bind_existing_children() -> bool:
	var reverb_node := get_node_or_null("ReverbZone_GravitySanctum")
	var ports_root := get_node_or_null("LiminalPorts")
	if reverb_node == null or ports_root == null:
		return false

	_ports.clear()
	var expected_ids: Array[String] = [
		"F31_N_E0",
		"F31_S_E0",
		"F31_E_E1",
		"F31_W_E1",
		"F31_N_E2",
		"F31_E_Em1",
		"F31_UP_E3",
		"F31_DN_Em1",
	]
	for pid: String in expected_ids:
		var p := ports_root.get_node_or_null(pid) as Marker3D
		if p == null:
			return false
		_ports[pid] = p

	_counterweight_indicator = ports_root.get_node_or_null("F31_UP_E3/CounterweightChainRing") as Node3D
	return true


func _apply_variant_gravity_slot(emit_signals: bool) -> void:
	var slot: int = 2
	match variant_mode:
		1:
			slot = 3
		2:
			slot = 1
		_:
			slot = 2
	_apply_gravity_slot_internal(slot, emit_signals)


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
	area.name = "ReverbZone_GravitySanctum"
	area.position = Vector3(12.0, -4.0, 12.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_3"
	area.reverb_bus_amount = 0.64
	area.reverb_bus_uniformity = 0.82
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F31")
	area.set_meta(&"reverb_tier", "REV_3")
	area.set_meta(&"rt60", 5.2)
	area.set_meta(&"rt60_seconds", 5.2)
	area.set_meta(&"room_size", 0.95)
	area.set_meta(&"damping", 0.24)
	area.set_meta(&"wet", 0.64)
	area.set_meta(&"predelay_msec", 130.0)
	area.set_meta(&"noise_floor_dba", 35.0)
	area.set_meta(&"noise_floor_source", "井底抽吸亥姆霍兹低鸣 (25-75Hz) 与穹顶渗水坠井底噪")
	area.set_meta(&"bridge_footstep_dba", 63.0)
	area.set_meta(&"rubble_fall_dba", 79.0)
	area.set_meta(&"counterweight_drop_dba", 91.0)
	area.set_meta(&"waveguide_helmholtz_hz", Vector2(20.0, 60.0))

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
		"F31_ACO_HelmholtzWellFloor",
		"ambient_floor",
		"重力井底亥姆霍兹抽吸低鸣 25-75Hz (35 dBA)",
		Vector3(12.0, -14.5, 12.0),
		35.0
	)
	_add_acoustic_anchor(
		root,
		"F31_ACO_GravityChimneyWaveguide",
		"waveguide_shaft",
		"中央重力井全向垂直声学烟囱 20-60Hz 气压抽吸预警波导",
		Vector3(12.0, -2.0, 12.0),
		63.0
	)
	_add_acoustic_anchor(
		root,
		"F31_ACO_CounterweightDrop",
		"transient_source",
		"配重铁锤坠井与棘爪脱扣共鸣瞬态 (91 dBA)",
		Vector3(12.0, 4.0, 12.0),
		91.0
	)
	_add_acoustic_anchor(
		root,
		"F31_ACO_RubbleShaftFall",
		"transient_source",
		"跨井石桥碎石坠井跨层折射声源 (79 dBA)",
		Vector3(12.0, 0.5, 8.0),
		79.0
	)
	_add_acoustic_anchor(
		root,
		"F31_ACO_BottomPistonAirPipe",
		"mechanical_source",
		"井底红铜高压气室活塞（直连 F32 主闸）",
		Vector3(16.5, -14.0, 12.0),
		74.0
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

	# 1. F31_N_E0: (12, 0, 0)
	var p_n_e0 := _create_port(
		ports_root,
		"F31_N_E0",
		"N",
		"E0(0m)",
		Vector3(12.0, 0.0, 0.0),
		"AP_Nave",
		Vector2(12.0, 8.0),
		PackedFloat32Array([0.90, 0.90, 0.85, 1.00, 0.45]),
		PackedStringArray(["OpticPulse", "WaterBus"]),
		"北侧环井主廊十字肋拱暗影石墩入口"
	)
	_build_sanctum_nave_transition(p_n_e0, Vector3(0.0, 0.0, 1.0))

	# 2. F31_S_E0: (12, 0, 24)
	var p_s_e0 := _create_port(
		ports_root,
		"F31_S_E0",
		"S",
		"E0(0m)",
		Vector3(12.0, 0.0, 24.0),
		"AP_Nave",
		Vector2(12.0, 8.0),
		PackedFloat32Array([0.90, 0.90, 0.85, 1.00, 0.45]),
		PackedStringArray(["OpticPulse", "WaterBus"]),
		"南侧环井主廊十字肋拱暗影石墩出口"
	)
	_build_sanctum_nave_transition(p_s_e0, Vector3(0.0, 0.0, -1.0))

	# 3. F31_E_E1: (24, 4, 12)
	var p_e_e1 := _create_port(
		ports_root,
		"F31_E_E1",
		"E",
		"E1(+4m)",
		Vector3(24.0, 4.0, 12.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.85, 0.90, 0.85, 1.00, 0.70]),
		PackedStringArray(["OpticPulse", "PressureBus"]),
		"东侧 E1 跨井石桥与壁龛连廊口"
	)
	_build_sanctum_gallery_transition(p_e_e1, Vector3(-1.0, 0.0, 0.0))

	# 4. F31_W_E1: (0, 4, 12)
	var p_w_e1 := _create_port(
		ports_root,
		"F31_W_E1",
		"W",
		"E1(+4m)",
		Vector3(0.0, 4.0, 12.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.85, 0.90, 0.85, 1.00, 0.70]),
		PackedStringArray(["OpticPulse", "PressureBus"]),
		"西侧 E1 跨井石桥与冷气气锁接口（接 F29）"
	)
	_build_sanctum_gallery_transition(p_w_e1, Vector3(1.0, 0.0, 0.0))

	# 5. F31_N_E2: (12, 8, 0)
	var p_n_e2 := _create_port(
		ports_root,
		"F31_N_E2",
		"N",
		"E2(+8m)",
		Vector3(12.0, 8.0, 0.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.85, 0.90, 0.90, 0.95, 0.85]),
		PackedStringArray(["OpticPulse"]),
		"北侧 E2 唱诗班挑廊与 45° 对角跨井飞桥口；V3 档位全通"
	)
	_build_sanctum_gallery_transition(p_n_e2, Vector3(0.0, 0.0, 1.0))

	# 6. F31_E_Em1: (24, -4, 12)
	var p_e_em1 := _create_port(
		ports_root,
		"F31_E_Em1",
		"E",
		"E-1(-4m)",
		Vector3(24.0, -4.0, 12.0),
		"AP_Nave",
		Vector2(12.0, 8.0),
		PackedFloat32Array([0.90, 0.85, 0.75, 1.00, 0.25]),
		PackedStringArray(["PressureBus", "WaterBus"]),
		"东侧 E-1 底层十字回廊与圣骨墓室通道；V0/V1 档位完全开放"
	)
	_build_sanctum_nave_transition(p_e_em1, Vector3(-1.0, 0.0, 0.0))

	# 7. F31_UP_E3: (12, 8, 12)
	var p_up_e3 := _create_port(
		ports_root,
		"F31_UP_E3",
		"UP",
		"E3(+8m)",
		Vector3(12.0, 8.0, 12.0),
		"AP_Shaft",
		Vector2(10.0, 10.0),
		PackedFloat32Array([0.00, 0.95, 0.90, 1.00, 1.00]),
		PackedStringArray(["OpticPulse", "GravityBus"]),
		"D10 穹顶铁栅天窗与重力井反拱石栏对齐圈"
	)
	_counterweight_indicator = _build_gravity_well_shaft_transition(p_up_e3, true)

	# 8. F31_DN_Em1: (12, -16, 12)
	var p_dn_em1 := _create_port(
		ports_root,
		"F31_DN_Em1",
		"DOWN",
		"E-4(-16m)",
		Vector3(12.0, -16.0, 12.0),
		"AP_Shaft",
		Vector2(10.0, 10.0),
		PackedFloat32Array([0.00, 0.95, 0.90, 1.00, 1.00]),
		PackedStringArray(["PressureBus", "GravityBus"]),
		"D10 重力井底星盘石坪与红铜高压气室接口（直穿 F32）"
	)
	_build_gravity_well_shaft_transition(p_dn_em1, false)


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


func _build_sanctum_nave_transition(port: Marker3D, inward_dir: Vector3) -> void:
	var pier_mat := F31Materials.damp_limestone_pier()
	var floor_mat := F31Materials.polished_warm_gray_flagstone()
	var edge_mat := F31Materials.pale_limestone_well_edge()
	var grille_mat := F31Materials.dark_wrought_iron_grille()
	var wheel_mat := F31Materials.brass_lock_wheel()
	var dial_mat := F31Materials.white_porcelain_dial()
	var candle_mat := F31Materials.warm_gas_candle_glass()

	var along_x: bool = absf(inward_dir.x) > 0.5
	var floor_size := Vector3(2.2, 0.55, 12.0) if along_x else Vector3(12.0, 0.55, 2.2)
	var edge_size := Vector3(0.38, 0.16, 11.6) if along_x else Vector3(11.6, 0.16, 0.38)

	_add_box_mesh(
		port,
		"FlagstoneNaveThreshold",
		floor_size,
		inward_dir * 1.1 + Vector3(0.0, -0.28, 0.0),
		floor_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"PaleLimestoneEdge",
		edge_size,
		inward_dir * 2.0 + Vector3(0.0, 0.08, 0.0),
		edge_mat,
		false
	)

	# 1.6m 纵深十字肋拱暗影石墩 + 锻铁墓栅 + 石龛煤气烛灯
	for side: float in [-1.0, 1.0]:
		var lateral := Vector3(0.0, 0.0, side * 6.45) if along_x else Vector3(side * 6.45, 0.0, 0.0)
		var pier_size := Vector3(1.8, 8.2, 1.4) if along_x else Vector3(1.4, 8.2, 1.8)
		_add_box_mesh(
			port,
			"CrossRibShadowPier_" + ("A" if side > 0.0 else "B"),
			pier_size,
			inward_dir * 0.9 + lateral + Vector3(0.0, 4.1, 0.0),
			pier_mat,
			build_collision
		)
		var grille_offset := Vector3(0.0, 0.0, side * 5.65) if along_x else Vector3(side * 5.65, 0.0, 0.0)
		_add_box_mesh(
			port,
			"WroughtIronGrille_" + ("A" if side > 0.0 else "B"),
			Vector3(0.24, 6.4, 0.24),
			inward_dir * 0.8 + grille_offset + Vector3(0.0, 3.2, 0.0),
			grille_mat,
			false
		)
		_add_box_mesh(
			port,
			"GasCandleSconce_" + ("A" if side > 0.0 else "B"),
			Vector3(0.26, 0.38, 0.26),
			inward_dir * 1.2 + grille_offset + Vector3(0.0, 3.4, 0.0),
			candle_mat,
			false
		)

	var lintel_size := Vector3(1.8, 0.80, 14.0) if along_x else Vector3(14.0, 0.80, 1.8)
	_add_box_mesh(
		port,
		"SanctumRibLintel",
		lintel_size,
		inward_dir * 0.9 + Vector3(0.0, 8.15, 0.0),
		pier_mat,
		build_collision
	)
	var dial_lat := Vector3(0.0, 0.0, -5.5) if along_x else Vector3(-5.5, 0.0, 0.0)
	_add_cyl_mesh(
		port,
		"BrassLockWheel",
		0.24,
		0.24,
		0.14,
		inward_dir * 1.45 + dial_lat + Vector3(0.0, 1.4, 0.0),
		wheel_mat,
		false
	)
	_add_box_mesh(
		port,
		"PorcelainTierDial",
		Vector3(0.32, 0.32, 0.10),
		inward_dir * 1.45 + dial_lat + Vector3(0.0, 1.95, 0.0),
		dial_mat,
		false
	)


func _build_sanctum_gallery_transition(port: Marker3D, inward_dir: Vector3) -> void:
	var pier_mat := F31Materials.damp_limestone_pier()
	var floor_mat := F31Materials.polished_warm_gray_flagstone()
	var edge_mat := F31Materials.pale_limestone_well_edge()
	var grille_mat := F31Materials.dark_wrought_iron_grille()
	var pipe_mat := F31Materials.red_copper_pressure_pipe()

	var along_x: bool = absf(inward_dir.x) > 0.5
	var floor_size := Vector3(2.0, 0.45, 6.0) if along_x else Vector3(6.0, 0.45, 2.0)
	var edge_size := Vector3(0.36, 0.16, 5.8) if along_x else Vector3(5.8, 0.16, 0.36)

	_add_box_mesh(
		port,
		"GalleryFlagstoneDeck",
		floor_size,
		inward_dir * 1.0 + Vector3(0.0, -0.22, 0.0),
		floor_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"GalleryPaleCoping",
		edge_size,
		inward_dir * 1.85 + Vector3(0.0, 0.08, 0.0),
		edge_mat,
		false
	)

	for side: float in [-1.0, 1.0]:
		var lat := Vector3(0.0, 0.0, side * 3.35) if along_x else Vector3(side * 3.35, 0.0, 0.0)
		var p_size := Vector3(1.6, 4.2, 1.0) if along_x else Vector3(1.0, 4.2, 1.6)
		_add_box_mesh(
			port,
			"GalleryRibPier_" + ("A" if side > 0.0 else "B"),
			p_size,
			inward_dir * 0.8 + lat + Vector3(0.0, 2.1, 0.0),
			pier_mat,
			build_collision
		)
		var ring_lat := Vector3(0.0, 0.0, side * 2.55) if along_x else Vector3(side * 2.55, 0.0, 0.0)
		_add_box_mesh(
			port,
			"IronGrabRingPost_" + ("A" if side > 0.0 else "B"),
			Vector3(0.16, 1.05, 0.16),
			inward_dir * 1.5 + ring_lat + Vector3(0.0, 0.55, 0.0),
			grille_mat,
			false
		)

	var header_size := Vector3(1.6, 0.55, 7.6) if along_x else Vector3(7.6, 0.55, 1.6)
	_add_box_mesh(
		port,
		"GalleryArchLintel",
		header_size,
		inward_dir * 0.8 + Vector3(0.0, 4.2, 0.0),
		pier_mat,
		build_collision
	)
	var pipe := _add_cyl_mesh(
		port,
		"CopperPressureConduit",
		0.12,
		0.12,
		5.4,
		inward_dir * 0.55 + Vector3(0.0, 3.65, 0.0),
		pipe_mat,
		false
	)
	pipe.rotation_degrees = Vector3(90.0, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, 90.0)
	pipe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_gravity_well_shaft_transition(port: Marker3D, is_top: bool) -> Node3D:
	var edge_mat := F31Materials.pale_limestone_well_edge()
	var grille_mat := F31Materials.dark_wrought_iron_grille()
	var pipe_mat := F31Materials.red_copper_pressure_pipe()
	var glow_mat := F31Materials.cold_oculus_shaft_glow()
	var wheel_mat := F31Materials.brass_lock_wheel()

	# D10 上下井口反拱石栏对齐圈（八角/正交 10×10m 井口围框）
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"WellRingNS_" + ("S" if side > 0.0 else "N"),
			Vector3(10.6, 0.55, 0.65),
			Vector3(0.0, 0.0, side * 5.2),
			edge_mat,
			false
		)
		_add_box_mesh(
			port,
			"WellRingEW_" + ("E" if side > 0.0 else "W"),
			Vector3(0.65, 0.55, 10.6),
			Vector3(side * 5.2, 0.0, 0.0),
			edge_mat,
			false
		)

	if is_top:
		var oculus_glow := _add_box_mesh(
			port,
			"ColdOculusLightPane",
			Vector3(4.0, 0.14, 4.0),
			Vector3(0.0, 0.20, 0.0),
			glow_mat,
			false
		)
		oculus_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var chain_ring := Node3D.new()
		chain_ring.name = "CounterweightChainRing"
		chain_ring.position = Vector3(0.0, -4.0, 0.0)
		port.add_child(chain_ring)
		_add_cyl_mesh(
			chain_ring,
			"CentralChainAnchor",
			0.18,
			0.18,
			1.2,
			Vector3.ZERO,
			grille_mat,
			false
		)
		_add_cyl_mesh(
			chain_ring,
			"CounterweightBrassCollar",
			0.42,
			0.42,
			0.22,
			Vector3.ZERO,
			wheel_mat,
			false
		)
		return chain_ring

	# 井底红铜高压气管出线圈（直穿 F32）
	for side: float in [-1.0, 1.0]:
		var cpipe := _add_cyl_mesh(
			port,
			"BottomPistonPipe_" + ("E" if side > 0.0 else "W"),
			0.22,
			0.22,
			9.6,
			Vector3(side * 4.4, 0.35, 0.0),
			pipe_mat,
			false
		)
		cpipe.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		cpipe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return null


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


## 根据中央重力井 4 档交错配重吊台档位 slot (0..3 对应 V0..V3，每步 4.0m)
## 动态更新中上层与底层端口导通向量，并发射 port_conductance_changed(port_id, conductance)。
func set_gravity_slot(slot: int) -> Array[Dictionary]:
	return _apply_gravity_slot_internal(slot, true)


func update_dynamic_conductance(slot: int) -> Array[Dictionary]:
	return _apply_gravity_slot_internal(slot, true)


func _apply_gravity_slot_internal(slot: int, emit_signals: bool) -> Array[Dictionary]:
	_current_gravity_slot = clampi(slot, 0, 3)

	if _counterweight_indicator != null:
		_counterweight_indicator.position.y = -16.0 + float(_current_gravity_slot) * 4.0

	var e0_cond := PackedFloat32Array([0.90, 0.90, 0.85, 1.00, 0.45])
	var e1_cond := PackedFloat32Array([0.85, 0.90, 0.85, 1.00, 0.70])
	var e2_cond := PackedFloat32Array([0.85, 0.90, 0.90, 0.95, 0.85])
	var em1_cond := PackedFloat32Array([0.90, 0.85, 0.75, 1.00, 0.25])

	var e0_note := "V%d 环井主廊常通" % _current_gravity_slot
	var e1_note := "V%d 中层跨井石桥与壁龛连廊" % _current_gravity_slot
	var e2_note := "V%d 上层唱诗班挑廊与对角飞桥" % _current_gravity_slot
	var em1_note := "V%d 底层十字回廊与圣骨墓室" % _current_gravity_slot

	match _current_gravity_slot:
		0:
			e1_cond[0] = 0.70
			e2_cond[0] = 0.55
			em1_cond[0] = 0.98
			e2_note = "V0 配重沉底（W0 断水），上层对角飞桥需绕行螺旋缓坡"
			em1_note = "V0 沉底锁止露井底环廊，向 F32 泄压 P0"
		1:
			e0_cond[0] = 0.95
			e1_cond[0] = 0.78
			e2_cond[0] = 0.65
			em1_cond[0] = 0.95
			e1_note = "V1 冷气气锁抱死（F29 P1），触发跨批 CLK_LOCK"
			em1_note = "V1 气锁开放底层圣骨密道，nav=0.95"
		2:
			e1_cond[0] = 0.92
			e2_cond[0] = 0.85
			em1_cond[0] = 0.82
			e1_note = "V2 标准交错重力井态，中层跨井石桥全通"
		3:
			e0_cond[0] = 0.85
			e1_cond[0] = 0.95
			e2_cond[0] = 0.98
			em1_cond[0] = 0.65
			e1_note = "V3 光学水压步进（OPT_S + W2），打通中上层错层拱门"
			e2_note = "V3 配重顶升齐平 E2，唱诗班挑廊全通（向 F32 发 P3）"
			em1_note = "V3 井底气室高压压缩，底层密道收窄"

	_apply_port_state("F31_N_E0", e0_cond, e0_note, emit_signals)
	_apply_port_state("F31_S_E0", e0_cond, e0_note, emit_signals)
	_apply_port_state("F31_E_E1", e1_cond, e1_note, emit_signals)
	_apply_port_state("F31_W_E1", e1_cond, e1_note, emit_signals)
	_apply_port_state("F31_N_E2", e2_cond, e2_note, emit_signals)
	_apply_port_state("F31_E_Em1", em1_cond, em1_note, emit_signals)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"gravity_slot": _current_gravity_slot,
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
