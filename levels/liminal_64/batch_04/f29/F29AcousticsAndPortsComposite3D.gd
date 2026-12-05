@tool
class_name F29AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F29 · 地下氨冷库与亚稳态冰窖腔室（S06-08）
## SA-08：声学混响区（REV_1, RT60=1.5s）与 5 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..24m], Y in [-8..+8m], Z in [0..28m]。

const F29Materials := preload("res://levels/liminal_64/batch_04/f29/F29Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const ENVELOPE_SIZE := Vector3(24.0, 16.0, 28.0)

@export_enum("A_Canonical", "B_SolidIceLockAirlockOpen", "C_AmmoniaBlastRupture") var variant_mode: int = 0:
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
var _airlock_door_n: Node3D = null
var _airlock_door_s: Node3D = null
var _em1_ice_plug: MeshInstance3D = null
var _ammonia_flare_n: MeshInstance3D = null
var _ammonia_flare_s: MeshInstance3D = null
var _current_door_open: int = 0
var _current_ice_phase: int = 1


func shape_key() -> Array:
	return ["f29_acoustics_and_ports", variant_mode, build_collision]


func plan_kind() -> String:
	return "liminal_acoustics_ports"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(24.0, 0.0),
		Vector2(24.0, 28.0),
		Vector2(0.0, 28.0),
	])


func rebuild() -> void:
	_clear_generated_children()
	_ports.clear()
	_airlock_door_n = null
	_airlock_door_s = null
	_em1_ice_plug = null
	_ammonia_flare_n = null
	_ammonia_flare_s = null

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()

	match variant_mode:
		1:
			update_dynamic_conductance(1, 2)
		2:
			update_dynamic_conductance(1, 0)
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
	area.name = "ReverbZone_AmmoniaIceVault"
	area.position = Vector3(12.0, 0.0, 14.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_1"
	area.reverb_bus_amount = 0.38
	area.reverb_bus_uniformity = 0.68
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F29")
	area.set_meta(&"reverb_tier", "REV_1")
	area.set_meta(&"rt60_seconds", 1.5)
	area.set_meta(&"room_size", 0.52)
	area.set_meta(&"damping", 0.64)
	area.set_meta(&"wet", 0.38)
	area.set_meta(&"predelay_msec", 32.0)
	area.set_meta(&"noise_floor_dba", 36.0)
	area.set_meta(&"noise_floor_source", "林德氨压缩机脉动与膨胀阀节流嘶鸣底噪")
	area.set_meta(&"frost_footstep_dba", 63.0)
	area.set_meta(&"cold_door_latch_dba", 82.0)
	area.set_meta(&"metastable_ice_crack_dba", 86.0)
	area.set_meta(&"shatter_trigger_dba", 72.0)
	area.set_meta(&"waveguide_boil_hz", Vector2(800.0, 2500.0))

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
		"F29_ACO_LindeCompressorFloor",
		"ambient_floor",
		"林德氨压缩机脉动与膨胀阀节流嘶鸣底噪 (36 dBA)",
		Vector3(12.0, 0.5, 14.0),
		36.0
	)
	_add_acoustic_anchor(
		root,
		"F29_ACO_AirlockLatchBolt",
		"transient_source",
		"重型软木隔热气闸门插销落锁瞬态 (82 dBA)",
		Vector3(12.0, 1.4, 1.8),
		82.0
	)
	_add_acoustic_anchor(
		root,
		"F29_ACO_MetastableLatticeCrack",
		"transient_source",
		"亚稳态冰层晶格脆裂与闪冻触发声源 (86 dBA)",
		Vector3(16.0, -3.2, 14.0),
		86.0
	)
	_add_acoustic_anchor(
		root,
		"F29_ACO_BrinePipeWaveguide",
		"waveguide_pipe",
		"铸铁盐水排管 800-2500Hz 液氨沸腾高频预警波导",
		Vector3(4.0, 4.5, 14.0),
		72.0
	)
	_add_acoustic_anchor(
		root,
		"F29_ACO_IceHoistShaftEcho",
		"acoustic_reflector",
		"吊冰竖井格栅上下错层声振通道 (63 dBA)",
		Vector3(12.0, 7.2, 14.0),
		63.0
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

	# 1. F29_N_E0: N / E0(0m)
	var p_n_e0 := _create_port(
		ports_root,
		"F29_N_E0",
		"N",
		"E0(0m)",
		Vector3(12.0, 0.0, 0.0),
		"AP_Door",
		Vector2(2.4, 3.2),
		PackedFloat32Array([0.90, 0.35, 0.30, 0.40, 0.05]),
		PackedStringArray(["PressureBus", "FogBus"]),
		"北侧 1.8m 双重软木隔热气闸门；气闸敞开时 phi_gas 跃升至 0.85"
	)
	var n_refs := _build_insulated_airlock_door_transition(p_n_e0, 1.0)
	_airlock_door_n = n_refs["door"]
	_ammonia_flare_n = n_refs["flare"]

	# 2. F29_S_E0: S / E0(0m)
	var p_s_e0 := _create_port(
		ports_root,
		"F29_S_E0",
		"S",
		"E0(0m)",
		Vector3(12.0, 0.0, 28.0),
		"AP_Door",
		Vector2(2.4, 3.2),
		PackedFloat32Array([0.90, 0.35, 0.30, 0.40, 0.05]),
		PackedStringArray(["PressureBus", "FogBus"]),
		"南侧 1.8m 双重软木隔热气闸门；气闸敞开时 phi_gas 跃升至 0.85"
	)
	var s_refs := _build_insulated_airlock_door_transition(p_s_e0, -1.0)
	_airlock_door_s = s_refs["door"]
	_ammonia_flare_s = s_refs["flare"]

	# 3. F29_E_Em1: E / E-1(-4m)
	var p_e_em1 := _create_port(
		ports_root,
		"F29_E_Em1",
		"E",
		"E-1(-4m)",
		Vector3(24.0, -4.0, 14.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.75, 0.65, 0.55, 0.70, 0.20]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"东侧底层融水集水沟与盐水管廊接口；SOLID_ICE 固化封锁时 nav 降至 0.20"
	)
	_em1_ice_plug = _build_brine_gallery_transition(p_e_em1, -1.0, true)

	# 4. F29_W_E1: W / E1(+4m)
	var p_w_e1 := _create_port(
		ports_root,
		"F29_W_E1",
		"W",
		"E1(+4m)",
		Vector3(0.0, 4.0, 14.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.80, 0.70, 0.65, 0.75, 0.55]),
		PackedStringArray(["PressureBus"]),
		"西侧冰柱林架空木格栅栈道与冷凝盘管夹层连廊（接 F26 蒸汽管）"
	)
	_build_brine_gallery_transition(p_w_e1, 1.0, false)

	# 5. F29_UP_E2: UP / E2(+8m)
	var p_up_e2 := _create_port(
		ports_root,
		"F29_UP_E2",
		"UP",
		"E2(+8m)",
		Vector3(12.0, 8.0, 14.0),
		"AP_Shaft",
		Vector2(6.0, 6.0),
		PackedFloat32Array([0.00, 0.80, 0.50, 0.70, 0.95]),
		PackedStringArray(["PressureBus", "FogBus"]),
		"6x6m 吊冰天车竖井与蒸发排管通风口"
	)
	_build_ice_hoist_shaft_transition(p_up_e2)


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


func _build_insulated_airlock_door_transition(port: Marker3D, inward_z: float) -> Dictionary:
	var cork_mat := F29Materials.cork_insulation_panel()
	var plaster_mat := F29Materials.frosted_plaster_wall()
	var basalt_mat := F29Materials.wet_cold_basalt_floor()
	var iron_mat := F29Materials.ammonia_compressor_iron()
	var frost_mat := F29Materials.white_frost_ice_edge()
	var valve_mat := F29Materials.brass_cutoff_valve()
	var verdigris_mat := F29Materials.verdigris_valve_marker()
	var lamp_mat := F29Materials.explosion_proof_sconce_glow()
	var blue_flare_mat := F29Materials.blue_flame_ammonia_glow()

	# 1.8m 纵深双重软木隔热气闸缓冲套 + 锯齿铸铁除霜踏板
	_add_box_mesh(
		port,
		"AirlockBasaltFloor",
		Vector3(2.8, 0.40, 1.8),
		Vector3(0.0, -0.20, inward_z * 0.9),
		basalt_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"SerratedDefrostGrate",
		Vector3(2.3, 0.08, 1.4),
		Vector3(0.0, 0.04, inward_z * 0.9),
		iron_mat,
		false
	)

	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"CorkAirlockJamb_" + ("R" if side > 0.0 else "L"),
			Vector3(0.65, 3.5, 1.8),
			Vector3(side * 1.52, 1.75, inward_z * 0.9),
			cork_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"FrostedInnerLiner_" + ("R" if side > 0.0 else "L"),
			Vector3(0.14, 3.3, 1.6),
			Vector3(side * 1.18, 1.65, inward_z * 0.9),
			plaster_mat,
			false
		)
		_add_box_mesh(
			port,
			"FrostEdgeTrim_" + ("R" if side > 0.0 else "L"),
			Vector3(0.16, 0.16, 1.8),
			Vector3(side * 1.12, 0.08, inward_z * 0.9),
			frost_mat,
			false
		)

	_add_box_mesh(
		port,
		"AirlockHeaderBlock",
		Vector3(3.8, 0.65, 1.8),
		Vector3(0.0, 3.52, inward_z * 0.9),
		cork_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"ExplosionProofSconce",
		Vector3(0.26, 0.34, 0.26),
		Vector3(0.0, 3.05, inward_z * 1.65),
		lamp_mat,
		false
	)
	# 旁置液氨放气截止阀 + 淡绿铜锈阀标
	_add_cyl_mesh(
		port,
		"AmmoniaCutoffValve",
		0.22,
		0.22,
		0.14,
		Vector3(1.55, 1.35, inward_z * 1.85),
		valve_mat,
		false
	)
	_add_box_mesh(
		port,
		"VerdigrisValvePlate",
		Vector3(0.32, 0.24, 0.08),
		Vector3(1.55, 1.72, inward_z * 1.82),
		verdigris_mat,
		false
	)

	# 重型隔热滑门（door_open=0 闭合, door_open=1 滑开 2.6m）
	var door := Node3D.new()
	door.name = "InsulatedSlidingDoor"
	door.position = Vector3(0.0, 1.65, inward_z * 1.6)
	port.add_child(door)
	_add_box_mesh(
		door,
		"CorkDoorLeaf",
		Vector3(2.45, 3.2, 0.42),
		Vector3.ZERO,
		cork_mat,
		false
	)
	_add_box_mesh(
		door,
		"DoorLatchIronBar",
		Vector3(2.2, 0.22, 0.48),
		Vector3(0.0, -0.25, 0.0),
		iron_mat,
		false
	)
	_add_cyl_mesh(
		door,
		"DoorBrassHandle",
		0.14,
		0.14,
		0.26,
		Vector3(-0.85, -0.25, inward_z * 0.26),
		valve_mat,
		false
	)

	# 青焰震爆残留光晕（C_AmmoniaBlastRupture 可见）
	var flare := _add_box_mesh(
		port,
		"AmmoniaBlueFlameGlow",
		Vector3(2.2, 2.8, 0.35),
		Vector3(0.0, 1.5, inward_z * 1.2),
		blue_flare_mat,
		false
	)
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.visible = false

	return {"door": door, "flare": flare}


func _build_brine_gallery_transition(
	port: Marker3D,
	inward_x: float,
	has_ice_plug: bool
) -> MeshInstance3D:
	var plaster_mat := F29Materials.frosted_plaster_wall()
	var basalt_mat := F29Materials.wet_cold_basalt_floor()
	var frost_mat := F29Materials.white_frost_ice_edge()
	var iron_mat := F29Materials.ammonia_compressor_iron()
	var ice_mat := F29Materials.solid_metastable_ice()
	var valve_mat := F29Materials.brass_cutoff_valve()

	# 盐水管廊 / 冰柱栈道门槛与白霜断棱引导边
	_add_box_mesh(
		port,
		"GalleryBasaltDeck",
		Vector3(2.2, 0.45, 6.0),
		Vector3(inward_x * 1.1, -0.22, 0.0),
		basalt_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"WhiteFrostCoping",
		Vector3(0.36, 0.16, 5.8),
		Vector3(inward_x * 2.0, 0.08, 0.0),
		frost_mat,
		false
	)

	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"FrostedGalleryPier_" + ("S" if side > 0.0 else "N"),
			Vector3(1.6, 4.2, 1.1),
			Vector3(inward_x * 0.8, 2.1, side * 3.35),
			plaster_mat,
			build_collision
		)
		# 顶挂铸铁翅片冷凝排管（细管零阴影）
		var pipe := _add_cyl_mesh(
			port,
			"BrineCondenserPipe_" + ("S" if side > 0.0 else "N"),
			0.12,
			0.12,
			5.6,
			Vector3(inward_x * 1.2, 3.65, side * 1.6),
			iron_mat,
			false
		)
		pipe.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		pipe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_add_box_mesh(
		port,
		"GalleryHeaderLintel",
		Vector3(1.6, 0.55, 7.6),
		Vector3(inward_x * 0.8, 4.2, 0.0),
		iron_mat,
		build_collision
	)
	_add_cyl_mesh(
		port,
		"BrineHeaderValve",
		0.24,
		0.24,
		0.14,
		Vector3(inward_x * 1.5, 1.35, -2.75),
		valve_mat,
		false
	)

	if has_ice_plug:
		var ice_plug := _add_box_mesh(
			port,
			"MetastableIcePlug",
			Vector3(0.65, 3.6, 5.4),
			Vector3(inward_x * 1.6, 1.8, 0.0),
			ice_mat,
			false
		)
		ice_plug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return ice_plug

	return null


func _build_ice_hoist_shaft_transition(port: Marker3D) -> void:
	var iron_mat := F29Materials.ammonia_compressor_iron()
	var frost_mat := F29Materials.white_frost_ice_edge()

	# 6×6m 吊冰天车竖井框（零碰撞、零阴影）
	for side: float in [-1.0, 1.0]:
		var beam_ns := _add_box_mesh(
			port,
			"HoistShaftBeamNS_" + ("S" if side > 0.0 else "N"),
			Vector3(6.4, 0.45, 0.45),
			Vector3(0.0, 0.0, side * 3.15),
			iron_mat,
			false
		)
		beam_ns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var beam_ew := _add_box_mesh(
			port,
			"HoistShaftBeamEW_" + ("E" if side > 0.0 else "W"),
			Vector3(0.45, 0.45, 6.4),
			Vector3(side * 3.15, 0.0, 0.0),
			frost_mat,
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


## 根据隔热气闸门状态 door_open (0=闭合气密, 1=敞开步进)
## 与冰窖三相状态 ice_phase (0=LIQUID液态融化, 1=METASTABLE_TELEGRAPH过冷亚稳, 2=SOLID_ICE固态冰锁)
## 动态更新 5 端口导通率与气闸门/冰塞视觉件。
## 注意：严禁在运行期调用 mesh_changed()！
func update_dynamic_conductance(door_open: int, ice_phase: int) -> Array[Dictionary]:
	_current_door_open = clampi(door_open, 0, 1)
	_current_ice_phase = clampi(ice_phase, 0, 2)

	var door_x: float = 2.6 if _current_door_open == 1 else 0.0
	if _airlock_door_n != null:
		_airlock_door_n.position.x = door_x
	if _airlock_door_s != null:
		_airlock_door_s.position.x = -door_x

	if _em1_ice_plug != null:
		_em1_ice_plug.visible = (_current_ice_phase >= 1 and variant_mode != 2)

	var blast_mode: bool = (variant_mode == 2)
	if _ammonia_flare_n != null:
		_ammonia_flare_n.visible = blast_mode
	if _ammonia_flare_s != null:
		_ammonia_flare_s.visible = blast_mode

	var door_cond := PackedFloat32Array([0.90, 0.35, 0.30, 0.40, 0.05])
	var em1_cond := PackedFloat32Array([0.75, 0.65, 0.55, 0.70, 0.20])
	var w_e1_cond := PackedFloat32Array([0.80, 0.70, 0.65, 0.75, 0.55])

	var door_note := "双重软木气闸门闭合，冷气与声学高度隔离"
	var em1_note := "LIQUID 融化态，底层盐水管廊开放"
	var w_e1_note := "E1 冰柱林架空栈道常通"

	if blast_mode:
		door_cond = PackedFloat32Array([0.25, 0.98, 0.45, 0.85, 0.05])
		em1_cond = PackedFloat32Array([0.85, 0.95, 0.60, 0.80, 0.20])
		door_note = "P-04 青焰震爆震裂氨管并震死变形外门，刺鼻寒雾灌满（60s 屏息绝地）"
		em1_note = "亚稳态冰门崩解为松散冰粉，底层通道短暂敞开"
	else:
		if _current_door_open == 1:
			door_cond = PackedFloat32Array([0.95, 0.85, 0.75, 0.80, 0.05])
			door_note = "气闸敞开，phi_gas 跃升至 0.85，冷雾外溢"

		if _current_ice_phase == 2:
			em1_cond = PackedFloat32Array([0.20, 0.25, 0.45, 0.55, 0.20])
			w_e1_cond = PackedFloat32Array([0.95, 0.70, 0.65, 0.78, 0.45])
			em1_note = "SOLID_ICE 瞬时晶化固化封锁底层暗门，nav 降至 0.20"
			w_e1_note = "SOLID_ICE 固化成刚性冰桥，高架通道全通（向 F26 排热 P3）"
		elif _current_ice_phase == 1:
			em1_cond = PackedFloat32Array([0.55, 0.50, 0.52, 0.65, 0.20])
			em1_note = "METASTABLE_TELEGRAPH 过冷亚稳态，>72dBA 锐冲触发闪冻崩裂"

	_apply_port_state("F29_N_E0", door_cond, door_note)
	_apply_port_state("F29_S_E0", door_cond, door_note)
	_apply_port_state("F29_E_Em1", em1_cond, em1_note)
	_apply_port_state("F29_W_E1", w_e1_cond, w_e1_note)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"door_open": _current_door_open,
			"ice_phase": _current_ice_phase,
		})
	return snapshot


func sync_ports_for_state(door_open: int, ice_phase: int) -> Array[Dictionary]:
	return update_dynamic_conductance(door_open, ice_phase)


func _apply_port_state(port_id: String, conductance: PackedFloat32Array, note: String) -> void:
	if not _ports.has(port_id):
		return
	var port: Marker3D = _ports[port_id]
	port.set("conductance", conductance)
	port.set("dynamic_note", note)
