@tool
class_name F33AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F33 · 玛丽金街被埋地下旧街（S07-02）
## SA-08：声学混响区（REV_1, RT60=1.7s）与 5 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..20m], Y in [-12..+4m], Z in [0..36m]。

signal port_conductance_changed(port_id: String, conductance: Array)

const F33Materials := preload("res://levels/liminal_64/batch_05/f33/F33Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const REVERB_VOLUME_SIZE := Vector3(20.0, 16.0, 36.0)

@export_enum("A_CanonicalBuriedClose", "B_PneumaticCellarOpenP2", "C_FloodedShopBridgeW3") var variant_mode: int = 0:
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
var _cellar_stone_door: Node3D = null
var _shop_seepage_water: MeshInstance3D = null
var _floating_bridge_s: Node3D = null
var _current_close_mode: int = 0


func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_local_transform(true)
	if _try_bind_existing_children():
		_built_inputs = input_hash()
		Queue.remember(self)
		_apply_close_state_internal(variant_mode, false)
		return
	super._ready()


func shape_key() -> Array:
	return ["f33_acoustics_and_ports", variant_mode, build_collision]


func plan_kind() -> String:
	return "liminal_acoustics_ports"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(20.0, 0.0),
		Vector2(20.0, 36.0),
		Vector2(0.0, 36.0),
	])


func rebuild() -> void:
	_clear_generated_children()
	_ports.clear()
	_cellar_stone_door = null
	_shop_seepage_water = null
	_floating_bridge_s = null

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()
	_apply_close_state_internal(variant_mode, false)


func _try_bind_existing_children() -> bool:
	var reverb_node := get_node_or_null("ReverbZone_MaryKingsClose")
	var ports_root := get_node_or_null("LiminalPorts")
	if reverb_node == null or ports_root == null:
		return false

	_ports.clear()
	var expected_ids: Array[String] = [
		"F33_N_Em1",
		"F33_S_E1",
		"F33_E_E0",
		"F33_W_E0",
		"F33_UP_E2",
	]
	for pid: String in expected_ids:
		var p := ports_root.get_node_or_null(pid) as Marker3D
		if p == null:
			return false
		_ports[pid] = p

	_cellar_stone_door = ports_root.get_node_or_null("F33_N_Em1/PneumaticCellarStoneDoor") as Node3D
	_shop_seepage_water = ports_root.get_node_or_null("F33_N_Em1/CloseSeepageWater") as MeshInstance3D
	_floating_bridge_s = ports_root.get_node_or_null("F33_S_E1/SlopedTimberSlideBridge") as Node3D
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
	area.name = "ReverbZone_MaryKingsClose"
	area.position = Vector3(10.0, -4.0, 18.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_1"
	area.reverb_bus_amount = 0.42
	area.reverb_bus_uniformity = 0.72
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F33")
	area.set_meta(&"reverb_tier", "REV_1")
	area.set_meta(&"rt60", 1.7)
	area.set_meta(&"rt60_seconds", 1.7)
	area.set_meta(&"room_size", 0.54)
	area.set_meta(&"damping", 0.50)
	area.set_meta(&"wet", 0.42)
	area.set_meta(&"predelay_msec", 24.0)
	area.set_meta(&"noise_floor_dba", 33.0)
	area.set_meta(&"noise_floor_source", "地表马车闷震 (28-80Hz) 与石缝滴水底噪")
	area.set_meta(&"cobble_step_dba", 62.0)
	area.set_meta(&"drain_pipe_flush_dba", 76.0)
	area.set_meta(&"shutter_snap_dba", 80.0)
	area.set_meta(&"waveguide_carriage_hz", Vector2(28.0, 80.0))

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
		"F33_ACO_SurfaceCarriageFloor",
		"ambient_floor",
		"地表马车闷震 28-80Hz 与石缝滴水底噪 (33 dBA)",
		Vector3(10.0, 2.5, 18.0),
		33.0
	)
	_add_acoustic_anchor(
		root,
		"F33_ACO_CobbleCloseSteps",
		"acoustic_reflector",
		"被埋鹅卵石陡巷硬步与锯齿盲巷折返波导 (62 dBA)",
		Vector3(10.0, -3.5, 10.0),
		62.0
	)
	_add_acoustic_anchor(
		root,
		"F33_ACO_CastIronDrainPipe",
		"waveguide_pipe",
		"铸铁排水立管冲水与机械脉冲下传预警 (76 dBA)",
		Vector3(4.5, -1.0, 18.0),
		76.0
	)
	_add_acoustic_anchor(
		root,
		"F33_ACO_RottenShutterSnap",
		"transient_source",
		"空屋朽窗板弹开与自开橡木门栓声源 (80 dBA)",
		Vector3(16.0, 0.8, 22.0),
		80.0
	)
	_add_acoustic_anchor(
		root,
		"F33_ACO_OchreSteamMain",
		"mechanical_source",
		"拱顶赭石色包箍蒸汽管嘶鸣前兆（直指 F37）",
		Vector3(10.0, 3.2, 6.0),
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

	# 1. F33_N_Em1: (10, -4, 0)
	var p_n_em1 := _create_port(
		ports_root,
		"F33_N_Em1",
		"N",
		"E-1(-4m)",
		Vector3(10.0, -4.0, 0.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.95, 0.70, 0.45, 0.75, 0.05]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"北侧最底层鹅卵石陡巷与气动封堵地窖石门；W3 淹没时 nav 降至 0.25"
	)
	var n_refs := _build_close_slope_gallery_transition(p_n_em1, 1.0, true)
	_cellar_stone_door = n_refs["stone_door"]
	_shop_seepage_water = n_refs["water"]

	# 2. F33_S_E1: (10, 4, 36)
	var p_s_e1 := _create_port(
		ports_root,
		"F33_S_E1",
		"S",
		"E1(+4m)",
		Vector3(10.0, 4.0, 36.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.95, 0.75, 0.50, 0.75, 0.30]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"南侧坡顶旧街门洞与跨街石拱桥/浮式木滑桥接口"
	)
	var s_refs := _build_close_slope_gallery_transition(p_s_e1, -1.0, false)
	_floating_bridge_s = s_refs["slide_bridge"]

	# 3. F33_E_E0: (20, 0, 18)
	var p_e_e0 := _create_port(
		ports_root,
		"F33_E_E0",
		"E",
		"E0(0m)",
		Vector3(20.0, 0.0, 18.0),
		"AP_Door",
		Vector2(2.4, 3.2),
		PackedFloat32Array([1.00, 0.55, 0.35, 0.65, 0.05]),
		PackedStringArray(["PressureBus"]),
		"东侧旧石屋暗影双层石门楣与商铺穿堂门洞"
	)
	_build_tenement_door_transition(p_e_e0, -1.0)

	# 4. F33_W_E0: (0, 0, 18)
	var p_w_e0 := _create_port(
		ports_root,
		"F33_W_E0",
		"W",
		"E0(0m)",
		Vector3(0.0, 0.0, 18.0),
		"AP_Door",
		Vector2(2.4, 3.2),
		PackedFloat32Array([1.00, 0.55, 0.35, 0.65, 0.05]),
		PackedStringArray(["PressureBus"]),
		"西侧旧石屋暗影双层石门楣与螺旋石梯入口"
	)
	_build_tenement_door_transition(p_w_e0, 1.0)

	# 5. F33_UP_E2: (10, 4, 18)
	var p_up_e2 := _create_port(
		ports_root,
		"F33_UP_E2",
		"UP",
		"E2(+4m)",
		Vector3(10.0, 4.0, 18.0),
		"AP_Oculus",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.00, 0.75, 0.55, 0.80, 0.85]),
		PackedStringArray(["WindBus", "PressureBus"]),
		"6x4m 上方新街地基铁栅通风井与尘光天窗"
	)
	_build_street_grate_oculus_transition(p_up_e2)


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


func _build_close_slope_gallery_transition(
	port: Marker3D,
	inward_z: float,
	is_lower_north: bool
) -> Dictionary:
	var wall_mat := F33Materials.damp_dark_sandstone_wall()
	var cobble_mat := F33Materials.worn_granite_steep_cobble()
	var sill_mat := F33Materials.pale_sandstone_windowsill()
	var timber_mat := F33Materials.tar_black_timber_brace()
	var pipe_mat := F33Materials.ochre_steam_pipe()
	var plate_mat := F33Materials.white_porcelain_house_number()
	var lamp_mat := F33Materials.warm_gas_sconce_glass()
	var valve_mat := F33Materials.brass_wall_lamp_valve()
	var floor_mat := F33Materials.aged_oak_tenement_floor()
	var water_mat := F33Materials.dark_seepage_water()

	# 磨损花岗岩陡巷门槛 + 砖石承重拱券斜坡压顶墩
	_add_box_mesh(
		port,
		"GraniteCloseThreshold",
		Vector3(6.0, 0.50, 2.2),
		Vector3(0.0, -0.25, inward_z * 1.1),
		cobble_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"PaleSandstoneStepCurb",
		Vector3(5.6, 0.16, 0.36),
		Vector3(0.0, 0.08, inward_z * 2.0),
		sill_mat,
		false
	)

	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"SandstoneArchPier_" + ("R" if side > 0.0 else "L"),
			Vector3(1.1, 4.2, 1.8),
			Vector3(side * 3.35, 2.1, inward_z * 0.9),
			wall_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"TimberPropBrace_" + ("R" if side > 0.0 else "L"),
			Vector3(0.26, 3.8, 0.26),
			Vector3(side * 2.65, 1.9, inward_z * 1.3),
			timber_mat,
			false
		)
		_add_box_mesh(
			port,
			"PorcelainHouseNumber_" + ("R" if side > 0.0 else "L"),
			Vector3(0.10, 0.42, 0.32),
			Vector3(side * 2.78, 2.4, inward_z * 0.6),
			plate_mat,
			false
		)

	_add_box_mesh(
		port,
		"VaultedSlopeCapHeader",
		Vector3(7.8, 0.70, 1.8),
		Vector3(0.0, 4.25, inward_z * 0.9),
		wall_mat,
		build_collision
	)
	# 拱顶明敷赭石色包箍蒸汽管 + 煤气壁灯
	var steam_pipe := _add_cyl_mesh(
		port,
		"OchreSteamPipe",
		0.14,
		0.14,
		5.8,
		Vector3(0.0, 3.68, inward_z * 1.3),
		pipe_mat,
		false
	)
	steam_pipe.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	steam_pipe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_add_box_mesh(
		port,
		"CloseGasSconce",
		Vector3(0.24, 0.34, 0.24),
		Vector3(-2.55, 2.8, inward_z * 1.1),
		lamp_mat,
		false
	)
	_add_cyl_mesh(
		port,
		"BrassLampValve",
		0.14,
		0.14,
		0.12,
		Vector3(-2.55, 2.35, inward_z * 1.1),
		valve_mat,
		false
	)

	var result: Dictionary = {}
	if is_lower_north:
		var stone_door := Node3D.new()
		stone_door.name = "PneumaticCellarStoneDoor"
		stone_door.position = Vector3(0.0, 1.8, inward_z * 1.65)
		port.add_child(stone_door)
		_add_box_mesh(
			stone_door,
			"CellarSealSlab",
			Vector3(2.8, 3.4, 0.45),
			Vector3.ZERO,
			wall_mat,
			false
		)
		_add_box_mesh(
			stone_door,
			"FloodScalePlate",
			Vector3(0.26, 2.4, 0.08),
			Vector3(1.05, 0.0, inward_z * 0.25),
			plate_mat,
			false
		)
		result["stone_door"] = stone_door

		var water := _add_box_mesh(
			port,
			"CloseSeepageWater",
			Vector3(5.6, 0.18, 2.2),
			Vector3(0.0, 1.2, inward_z * 1.1),
			water_mat,
			false
		)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.visible = false
		result["water"] = water
	else:
		var bridge := Node3D.new()
		bridge.name = "SlopedTimberSlideBridge"
		bridge.position = Vector3(0.0, 0.06, inward_z * 2.2)
		port.add_child(bridge)
		_add_box_mesh(
			bridge,
			"OakSlideBridgeDeck",
			Vector3(2.6, 0.28, 2.4),
			Vector3.ZERO,
			floor_mat,
			false
		)
		_add_box_mesh(
			bridge,
			"SlideBridgeRail",
			Vector3(2.7, 0.14, 0.22),
			Vector3(0.0, 0.18, inward_z * 1.0),
			timber_mat,
			false
		)
		result["slide_bridge"] = bridge

	return result


func _build_tenement_door_transition(port: Marker3D, inward_x: float) -> void:
	var wall_mat := F33Materials.damp_dark_sandstone_wall()
	var sill_mat := F33Materials.pale_sandstone_windowsill()
	var floor_mat := F33Materials.aged_oak_tenement_floor()
	var plate_mat := F33Materials.white_porcelain_house_number()
	var valve_mat := F33Materials.brass_wall_lamp_valve()

	# 暗影双层石门楣与 2.4×3.2m 旧石屋门洞
	_add_box_mesh(
		port,
		"TenementOakSill",
		Vector3(1.6, 0.36, 2.6),
		Vector3(inward_x * 0.8, -0.18, 0.0),
		floor_mat,
		build_collision
	)
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"ShadowDoorJamb_" + ("S" if side > 0.0 else "N"),
			Vector3(1.5, 3.4, 0.55),
			Vector3(inward_x * 0.75, 1.7, side * 1.45),
			wall_mat,
			build_collision
		)
	_add_box_mesh(
		port,
		"DoubleStoneLintelLower",
		Vector3(1.5, 0.42, 3.55),
		Vector3(inward_x * 0.75, 3.42, 0.0),
		sill_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"DoubleStoneLintelUpper",
		Vector3(1.7, 0.38, 3.75),
		Vector3(inward_x * 0.85, 3.82, 0.0),
		wall_mat,
		false
	)
	_add_box_mesh(
		port,
		"DoorNumberPorcelain",
		Vector3(0.08, 0.34, 0.44),
		Vector3(inward_x * 1.52, 3.42, 0.0),
		plate_mat,
		false
	)
	_add_cyl_mesh(
		port,
		"BrassDoorKnob",
		0.10,
		0.10,
		0.16,
		Vector3(inward_x * 1.48, 1.2, 1.1),
		valve_mat,
		false
	)


func _build_street_grate_oculus_transition(port: Marker3D) -> void:
	var timber_mat := F33Materials.tar_black_timber_brace()
	var sill_mat := F33Materials.pale_sandstone_windowsill()

	# 6×4m 上方新街地基铁栅通风天窗（零碰撞、零阴影）
	for side: float in [-1.0, 1.0]:
		var curb_ns := _add_box_mesh(
			port,
			"GrateCurbNS_" + ("S" if side > 0.0 else "N"),
			Vector3(6.4, 0.42, 0.45),
			Vector3(0.0, 0.0, side * 2.15),
			sill_mat,
			false
		)
		curb_ns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var curb_ew := _add_box_mesh(
			port,
			"GrateCurbEW_" + ("E" if side > 0.0 else "W"),
			Vector3(0.45, 0.42, 4.4),
			Vector3(side * 3.15, 0.0, 0.0),
			timber_mat,
			false
		)
		curb_ew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for bar_x: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
		var bar := _add_box_mesh(
			port,
			"StreetVentGrateBar_" + str(int(bar_x)),
			Vector3(0.12, 0.16, 3.9),
			Vector3(bar_x, 0.08, 0.0),
			timber_mat,
			false
		)
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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


## 根据地下旧街机械与渗水状态 mode (0=常态被埋旧街, 1=F37 P2气动开地窖石门, 2=F15 W3下渗淹底铺浮桥齐平窗廊)
## 动态更新 5 端口导通率与石门/浮桥/积水视觉件，并发射 port_conductance_changed。
func set_close_state(mode: int) -> Array[Dictionary]:
	return _apply_close_state_internal(mode, true)


func update_dynamic_conductance(mode: int) -> Array[Dictionary]:
	return _apply_close_state_internal(mode, true)


func _apply_close_state_internal(mode: int, emit_signals: bool) -> Array[Dictionary]:
	_current_close_mode = clampi(mode, 0, 2)

	if _cellar_stone_door != null:
		_cellar_stone_door.position.x = 4.0 if _current_close_mode == 1 else 0.0
	if _shop_seepage_water != null:
		_shop_seepage_water.visible = (_current_close_mode == 2)
	if _floating_bridge_s != null:
		_floating_bridge_s.position.y = 0.85 if _current_close_mode == 2 else 0.06

	var n_cond := PackedFloat32Array([0.95, 0.70, 0.45, 0.75, 0.05])
	var s_cond := PackedFloat32Array([0.95, 0.75, 0.50, 0.75, 0.30])
	var door_cond := PackedFloat32Array([1.00, 0.55, 0.35, 0.65, 0.05])

	var n_note := "常态干涸陡巷，地窖封堵石门半闭"
	var s_note := "南侧坡顶旧街门洞与跨街石拱桥常通"
	var door_note := "东西旧石屋商铺穿堂门洞常通"

	match _current_close_mode:
		1:
			n_cond = PackedFloat32Array([1.00, 0.85, 0.65, 0.85, 0.05])
			n_note = "F37 P2 气动移开封堵石门 4m，地窖暗道全开并向 F34 输 P1"
		2:
			n_cond = PackedFloat32Array([0.25, 0.65, 0.35, 0.80, 0.15])
			s_cond = PackedFloat32Array([1.00, 0.78, 0.55, 0.78, 0.25])
			door_cond = PackedFloat32Array([0.60, 0.55, 0.35, 0.70, 0.05])
			n_note = "F15 W3 下渗淹没底层商铺，街尾暗涵向 F36 输 W2（nav=0.25）"
			s_note = "W3 浮式滑桥抬升齐平二层窗廊，高位全通"
			door_note = "底层渗水涉水降速，优先改行二层窗台栈道"

	_apply_port_state("F33_N_Em1", n_cond, n_note, emit_signals)
	_apply_port_state("F33_S_E1", s_cond, s_note, emit_signals)
	_apply_port_state("F33_E_E0", door_cond, door_note, emit_signals)
	_apply_port_state("F33_W_E0", door_cond, door_note, emit_signals)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"close_mode": _current_close_mode,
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
