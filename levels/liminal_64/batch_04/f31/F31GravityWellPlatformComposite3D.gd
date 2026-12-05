@tool
class_name F31GravityWellPlatformComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F31 · 多层交错地下圣堂与重力井（S04-07，24×24×24m）中央重力井配重吊台与 4-Bus 状态机复合体。
## 统一坐标系：X in [0..24m], Y in [-16..+8m], Z in [0..24m]，重力井中心 (12.0, y, 12.0)。
## 严格遵守三项铁律：
## 1) 所有 AnimatableBody3D(sync_to_physics=true) 先设初始 transform 再 add_child()，每次更新单次原子赋值 transform；
## 2) 安全袋回调严禁 String(body)，仅使用 str(body)；
## 3) apply_optic_pulse / apply_water_bus / apply_pressure_bus 同帧调用保留各自状态互不覆写。

const F31Mats = preload("res://levels/liminal_64/batch_04/f31/F31Materials.gd")

const WELL_CENTER_X: float = 12.0
const WELL_CENTER_Z: float = 12.0
const PLATFORM_SIZE_XZ: float = 4.2
const PLATFORM_THICK_Y: float = 0.60

const SLOT_Y: Array[float] = [-12.0, -8.0, -4.0, 0.0] # V0=-12m, V1=-8m, V2=-4m, V3=0m
const CW_NORTH_Z: float = 9.0
const CW_SOUTH_Z: float = 15.0

const TELEGRAPH_DURATION: float = 0.55
const STEP_TRANSIT_DURATION: float = 2.2
const DWELL_LOCK_DURATION: float = 2.4

enum GravityPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal gravity_phase_changed(phase: String, slot: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_CanonicalGravitySanctum", "B_OpticWaterStepV3", "C_FrozenPressureLockV1") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var platform_slot: int = 2:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if platform_slot == clamped:
			return
		platform_slot = clamped
		_current_y = SLOT_Y[platform_slot]
		_target_y = _current_y
		if Engine.is_editor_hint():
			mesh_changed()

var _well_body: AnimatableBody3D = null
var _cw_north_body: AnimatableBody3D = null
var _cw_south_body: AnimatableBody3D = null
var _pocket_core: Area3D = null
var _pocket_wall_pinch: Area3D = null
var _static_guides: Node3D = null

var _phase: int = GravityPhase.LOCKED
var _phase_timer: float = 0.0

var _start_y: float = -4.0
var _target_y: float = -4.0
var _current_y: float = -4.0
var _target_slot: int = 2

# 独立四总线状态，同帧调用互不覆写
var _optic_unlocked: bool = false
var _water_tier: int = 1
var _pressure_tier: int = 0

var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("ab_gravity_well"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f31_gravity_well_platform", variant_mode, platform_slot]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(8.5, 8.5),
		Vector2(15.5, 8.5),
		Vector2(15.5, 15.5),
		Vector2(8.5, 15.5),
	])


func plan_kind() -> String:
	return "dynamic_gravity_well_platform"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_well_body = null
	_cw_north_body = null
	_cw_south_body = null
	_pocket_core = null
	_pocket_wall_pinch = null
	_static_guides = null

	_sync_state_from_exports()

	_build_static_well_guides()
	_build_gravity_well_platform_body()
	_build_counterweight_body("CounterweightNorth", CW_NORTH_Z, true)
	_build_counterweight_body("CounterweightSouth", CW_SOUTH_Z, false)
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_slot: int = platform_slot
	if variant_mode == 1 and init_slot == 2:
		init_slot = 3
		_optic_unlocked = true
		_water_tier = 2
		_pressure_tier = 0
	elif variant_mode == 2 and init_slot == 2:
		init_slot = 1
		_optic_unlocked = false
		_water_tier = 1
		_pressure_tier = 1
	else:
		_optic_unlocked = (init_slot == 3)
		_water_tier = 2 if init_slot == 3 else (0 if init_slot == 0 else 1)
		_pressure_tier = 1 if init_slot == 1 else 0

	platform_slot = clampi(init_slot, 0, 3)
	_target_slot = platform_slot
	_current_y = SLOT_Y[_target_slot]
	_start_y = _current_y
	_target_y = _current_y

	_phase = GravityPhase.LOCKED
	_phase_timer = 0.0
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_well_body = get_node_or_null("ab_gravity_well") as AnimatableBody3D
	_cw_north_body = get_node_or_null("CounterweightNorth") as AnimatableBody3D
	_cw_south_body = get_node_or_null("CounterweightSouth") as AnimatableBody3D
	_pocket_core = get_node_or_null("SafetyPocket_GravityWellCore") as Area3D
	_pocket_wall_pinch = get_node_or_null("SafetyPocket_WellWallPinch") as Area3D
	_static_guides = get_node_or_null("GravityWellGuidesStatic") as Node3D

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_core, _pocket_wall_pinch]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 4-Bus 公开接口（同帧调用保留各自状态互不覆写）
# ==============================================================================

func apply_optic_pulse(state: String) -> void:
	if _well_body == null:
		_rebind_existing_nodes()

	_optic_unlocked = (state == "OPT_S" or state == "ON")
	if _optic_unlocked and _water_tier >= 2:
		_begin_transition(3, [{"bus": "PressureBus", "val": "P3", "target": "F32"}])


func apply_water_bus(tier: int) -> void:
	if _well_body == null:
		_rebind_existing_nodes()

	_water_tier = tier
	if tier <= 0:
		_begin_transition(0, [{"bus": "PressureBus", "val": "P0", "target": "F32"}])
	elif tier >= 2 and _optic_unlocked:
		_begin_transition(3, [{"bus": "PressureBus", "val": "P3", "target": "F32"}])


func apply_pressure_bus(tier: int) -> void:
	if _well_body == null:
		_rebind_existing_nodes()

	_pressure_tier = tier
	if tier == 1:
		_begin_transition(1, [{"bus": "ClockBus", "val": "CLK_LOCK", "target": "F03"}])


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.55s) → STEP_TRANSIT(2.2s) → DWELL_LOCK(2.4s)
# ==============================================================================

func _begin_transition(target_slot: int, outputs: Array[Dictionary]) -> void:
	_target_slot = clampi(target_slot, 0, 3)
	_start_y = _current_y
	_target_y = SLOT_Y[_target_slot]
	_pending_bus_outputs = outputs
	_set_phase(GravityPhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	gravity_phase_changed.emit(_phase_to_string(_phase), platform_slot)


func _phase_to_string(p: int) -> String:
	match p:
		GravityPhase.LOCKED:
			return "LOCKED"
		GravityPhase.TELEGRAPH:
			return "TELEGRAPH"
		GravityPhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		GravityPhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		GravityPhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(GravityPhase.STEP_TRANSIT)
		GravityPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_y = lerpf(_start_y, _target_y, eased)
			needs_apply = true
			if u >= 1.0:
				_current_y = _target_y
				platform_slot = _target_slot
				_set_phase(GravityPhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		GravityPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(GravityPhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _well_body == null:
		_rebind_existing_nodes()

	var jitter_y: float = 0.0
	if _phase == GravityPhase.TELEGRAPH:
		jitter_y = sin(_phase_timer * 42.0) * 0.022

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _well_body != null:
		var well_origin := Vector3(WELL_CENTER_X, _current_y + jitter_y, WELL_CENTER_Z)
		_well_body.transform = Transform3D(Basis.IDENTITY, well_origin)

	# 南北配重锤严格反相升降：cw_y = -12.0 - _current_y
	var cw_y: float = -12.0 - _current_y
	if _cw_north_body != null:
		var n_origin := Vector3(WELL_CENTER_X, cw_y - jitter_y, CW_NORTH_Z)
		_cw_north_body.transform = Transform3D(Basis.IDENTITY, n_origin)

	if _cw_south_body != null:
		var s_origin := Vector3(WELL_CENTER_X, cw_y - jitter_y, CW_SOUTH_Z)
		_cw_south_body.transform = Transform3D(Basis.IDENTITY, s_origin)


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	if body == null:
		return
	var _body_desc: String = str(body)
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态井壁导轨与配重天轮
# ==============================================================================

func _build_static_well_guides() -> void:
	_static_guides = Node3D.new()
	_static_guides.name = "GravityWellGuidesStatic"
	add_child(_static_guides)

	var mat_iron: StandardMaterial3D = F31Mats.dark_wrought_iron_grille()
	var mat_copper: StandardMaterial3D = F31Mats.red_copper_pressure_pipe()
	var mat_brass: StandardMaterial3D = F31Mats.brass_lock_wheel()

	# 四角井壁竖向导向槽与红铜平衡压管（Y in [-14..+6]）
	for dx in [-2.35, 2.35]:
		for dz in [-2.35, 2.35]:
			_add_box(_static_guides, "WellGuideRail_%d_%d" % [int(dx * 10), int(dz * 10)], Vector3(0.24, 20.0, 0.24), Vector3(WELL_CENTER_X + dx, -4.0, WELL_CENTER_Z + dz), mat_iron)
	for px in [9.35, 14.65]:
		_add_cylinder(_static_guides, "CopperBalancePipe_%d" % int(px * 10), 0.14, 20.0, Vector3(px, -4.0, WELL_CENTER_Z), Vector3.ZERO, mat_copper)

	# 顶部南北配重天轮（y = +6.2m）
	for cz in [CW_NORTH_Z, CW_SOUTH_Z]:
		var tag: String = "N" if cz < WELL_CENTER_Z else "S"
		_add_cylinder(_static_guides, "OverheadSheave_%s" % tag, 0.62, 0.34, Vector3(WELL_CENTER_X, 6.2, cz), Vector3(0.0, 0.0, PI * 0.5), mat_brass)


# ==============================================================================
# 几何构建：2. ab_gravity_well（4.2×4.2×0.60m 配重石吊台，磨白跳边 + 黄铜棘爪锁轮）
# ==============================================================================

func _build_gravity_well_platform_body() -> void:
	_well_body = AnimatableBody3D.new()
	_well_body.name = "ab_gravity_well"
	_well_body.transform = Transform3D(Basis.IDENTITY, Vector3(WELL_CENTER_X, _current_y, WELL_CENTER_Z))
	_well_body.sync_to_physics = true
	add_child(_well_body)

	var mat_flagstone: StandardMaterial3D = F31Mats.polished_warm_gray_flagstone()
	var mat_edge: StandardMaterial3D = F31Mats.pale_limestone_well_edge()
	var mat_iron: StandardMaterial3D = F31Mats.dark_wrought_iron_grille()
	var mat_brass: StandardMaterial3D = F31Mats.brass_lock_wheel()
	var mat_copper: StandardMaterial3D = F31Mats.red_copper_pressure_pipe()
	var mat_candle: StandardMaterial3D = F31Mats.warm_gas_candle_glass()

	# 4.2 × 4.2 × 0.60m 实心石吊台与防穿模 BoxShape3D 碰撞盒（顶面本地 y = 0.0）
	_add_box(_well_body, "PlatformFlagstoneSlab", Vector3(PLATFORM_SIZE_XZ, PLATFORM_THICK_Y, PLATFORM_SIZE_XZ), Vector3(0.0, -PLATFORM_THICK_Y * 0.5, 0.0), mat_flagstone)
	_add_box_collider(
		_well_body,
		"GravityWellPlatformCol",
		Vector3(PLATFORM_SIZE_XZ, PLATFORM_THICK_Y, PLATFORM_SIZE_XZ),
		Vector3(0.0, -PLATFORM_THICK_Y * 0.5, 0.0)
	)

	# 四周磨白石灰岩跳边（4 条压边）
	for sx in [-PLATFORM_SIZE_XZ * 0.5 + 0.16, PLATFORM_SIZE_XZ * 0.5 - 0.16]:
		_add_box(_well_body, "PaleJumpEdgeX_%d" % int(sx * 10), Vector3(0.32, 0.12, PLATFORM_SIZE_XZ), Vector3(sx, 0.06, 0.0), mat_edge)
	for sz in [-PLATFORM_SIZE_XZ * 0.5 + 0.16, PLATFORM_SIZE_XZ * 0.5 - 0.16]:
		_add_box(_well_body, "PaleJumpEdgeZ_%d" % int(sz * 10), Vector3(PLATFORM_SIZE_XZ, 0.12, 0.32), Vector3(0.0, 0.06, sz), mat_edge)

	# 四角黄铜棘爪锁轮、锻铁吊耳与暖光煤气烛灯
	var c_idx: int = 0
	for cx in [-1.85, 1.85]:
		for cz in [-1.85, 1.85]:
			c_idx += 1
			_add_cylinder(_well_body, "BrassRatchetWheel_%d" % c_idx, 0.34, 0.18, Vector3(cx, 0.38, cz), Vector3(0.0, 0.0, PI * 0.5), mat_brass)
			_add_box(_well_body, "CornerIronPost_%d" % c_idx, Vector3(0.18, 1.25, 0.18), Vector3(cx, 0.62, cz), mat_iron)
			_add_box(_well_body, "CornerCandleLantern_%d" % c_idx, Vector3(0.24, 0.32, 0.24), Vector3(cx, 1.42, cz), mat_candle)

	# 底部锻铁承重井字梁与红铜泄压环管
	_add_box(_well_body, "UnderCrossBeam_X", Vector3(PLATFORM_SIZE_XZ - 0.2, 0.32, 0.36), Vector3(0.0, -0.76, 0.0), mat_iron)
	_add_box(_well_body, "UnderCrossBeam_Z", Vector3(0.36, 0.32, PLATFORM_SIZE_XZ - 0.2), Vector3(0.0, -0.76, 0.0), mat_iron)
	_add_cylinder(_well_body, "UnderCopperEqualizer", 0.12, 3.6, Vector3(0.0, -0.76, 1.45), Vector3(0.0, 0.0, PI * 0.5), mat_copper)


# ==============================================================================
# 几何构建：3. 联动反相配重锤（CounterweightNorth / CounterweightSouth，刻白瓷 V0-V3 牌）
# ==============================================================================

func _build_counterweight_body(cw_name: String, world_z: float, is_north: bool) -> void:
	var cw := AnimatableBody3D.new()
	cw.name = cw_name
	var init_cw_y: float = -12.0 - _current_y
	cw.transform = Transform3D(Basis.IDENTITY, Vector3(WELL_CENTER_X, init_cw_y, world_z))
	cw.sync_to_physics = true
	add_child(cw)

	if is_north:
		_cw_north_body = cw
	else:
		_cw_south_body = cw

	var mat_pier: StandardMaterial3D = F31Mats.damp_limestone_pier()
	var mat_iron: StandardMaterial3D = F31Mats.dark_wrought_iron_grille()
	var mat_dial: StandardMaterial3D = F31Mats.white_porcelain_dial()
	var mat_brass: StandardMaterial3D = F31Mats.brass_lock_wheel()

	# 2.8 × 2.4 × 0.85m 贴井壁石铁配重锤与碰撞盒
	_add_box(cw, "CounterweightBlock", Vector3(2.8, 2.4, 0.85), Vector3(0.0, 0.0, 0.0), mat_pier)
	_add_box(cw, "CounterweightIronFrame", Vector3(2.96, 2.52, 0.42), Vector3(0.0, 0.0, 0.0), mat_iron)
	_add_box_collider(cw, "CounterweightCol", Vector3(2.8, 2.4, 0.85), Vector3(0.0, 0.0, 0.0))

	# 朝向井心的白瓷 V0-V3 刻度牌与黄铜指针
	var face_z: float = 0.46 if is_north else -0.46
	_add_box(cw, "PorcelainV0V3Plaque", Vector3(1.4, 1.1, 0.08), Vector3(0.0, 0.15, face_z), mat_dial)
	_add_box(cw, "BrassDialNeedle", Vector3(0.95, 0.10, 0.12), Vector3(0.0, 0.15, face_z + (0.04 if is_north else -0.04)), mat_brass)


# ==============================================================================
# 几何构建：4. 双安全袋 Area3D（SafetyPocket_GravityWellCore + SafetyPocket_WellWallPinch）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_GravityWellCore：井底核心防挤压安全区
	_pocket_core = Area3D.new()
	_pocket_core.name = "SafetyPocket_GravityWellCore"
	_pocket_core.monitoring = true
	_pocket_core.monitorable = false
	_pocket_core.position = Vector3(WELL_CENTER_X, -14.2, WELL_CENTER_Z)
	add_child(_pocket_core)

	var c_shape := BoxShape3D.new()
	c_shape.size = Vector3(4.8, 2.8, 4.8)
	var c_col := CollisionShape3D.new()
	c_col.name = "GravityWellCoreShape"
	c_col.shape = c_shape
	_pocket_core.add_child(c_col)

	_pocket_core.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_WellWallPinch：井壁四周防夹缝安全区
	_pocket_wall_pinch = Area3D.new()
	_pocket_wall_pinch.name = "SafetyPocket_WellWallPinch"
	_pocket_wall_pinch.monitoring = true
	_pocket_wall_pinch.monitorable = false
	_pocket_wall_pinch.position = Vector3(WELL_CENTER_X, -6.0, WELL_CENTER_Z)
	add_child(_pocket_wall_pinch)

	for sx in [-2.35, 2.35]:
		var s_tag: String = "W" if sx < 0.0 else "E"
		var w_shape := BoxShape3D.new()
		w_shape.size = Vector3(0.45, 14.0, 4.6)
		var w_col := CollisionShape3D.new()
		w_col.name = "WallPinchShape_%s" % s_tag
		w_col.shape = w_shape
		w_col.position = Vector3(sx, 0.0, 0.0)
		_pocket_wall_pinch.add_child(w_col)

	for sz in [-2.35, 2.35]:
		var s_tag: String = "N" if sz < 0.0 else "S"
		var w_shape := BoxShape3D.new()
		w_shape.size = Vector3(4.6, 14.0, 0.45)
		var w_col := CollisionShape3D.new()
		w_col.name = "WallPinchShape_%s" % s_tag
		w_col.shape = w_shape
		w_col.position = Vector3(0.0, 0.0, sz)
		_pocket_wall_pinch.add_child(w_col)

	_pocket_wall_pinch.body_entered.connect(_on_safety_pocket_body_entered)


# ==============================================================================
# 通用网格与碰撞体辅助（全部强制 SHADOW_CASTING_SETTING_OFF）
# ==============================================================================

func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_cylinder(
	parent: Node3D,
	node_name: String,
	radius: float,
	height: float,
	pos: Vector3,
	rot: Vector3,
	mat: Material
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_box_collider(parent: Node3D, node_name: String, size: Vector3, pos: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.name = node_name
	col.shape = shape
	col.position = pos
	parent.add_child(col)
	return col
