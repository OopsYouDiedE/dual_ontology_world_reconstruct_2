@tool
class_name F20SwingAqueductAndBoatLiftComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F20 · 巴顿平旋渡槽与安德顿升船机（S05-10，28×20×44m）核心动态机构与四总线状态机复合体。
## 统一坐标系：X in [0..28m], Y in [-4..+16m], Z in [0..44m]。
## 严格遵守 Godot 4.7.2 AnimatableBody3D(sync_to_physics=true) 铁律：
## 1) 所有位姿更新均采用单次原子赋值 body.transform = Transform3D(target_basis, target_pos)；
## 2) rebuild() 中先设初始 transform 与 sync_to_physics=true 再 add_child()；
## 3) _ready() 检测到 SwingAqueductBody 时重绑既有节点不重复生成，_apply_transforms() 入口懒重绑。

const F20Mats = preload("res://levels/liminal_64/batch_03/f20/F20Materials.gd")

const SWING_PIVOT_POS: Vector3 = Vector3(14.0, 8.0, 22.0)
const SWING_LENGTH_X: float = 20.0
const SWING_WIDTH_Z: float = 8.0
const TOWPATH_CANTILEVER_Z: float = 1.15

const CAISSON_WEST_XZ: Vector2 = Vector2(25.0, 13.0) # 北厢
const CAISSON_EAST_XZ: Vector2 = Vector2(25.0, 31.0) # 南厢
const CAISSON_SIZE_X: float = 4.8
const CAISSON_SIZE_Z: float = 8.0

const SLOT_HEIGHTS: Array[float] = [0.0, 4.0, 8.0]
const SWING_ANGLES_RAD: Array[float] = [0.0, PI * 0.5]
const VARIANT_C_JAM_RAD: float = PI * 0.25

const TELEGRAPH_DURATION: float = 0.60
const STEP_TRANSIT_DURATION: float = 2.2
const DWELL_LOCK_DURATION: float = 2.6

enum MechPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal mechanism_phase_changed(phase: String, swing_idx: int, lift_idx: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_Canonical", "B_SwungOpenSW1", "C_Jammed45DiagonalBridge") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 1) var swing_state: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 1)
		if swing_state == clamped:
			return
		swing_state = clamped
		_current_swing_rad = _resolve_swing_angle_rad(swing_state)
		_target_swing_rad = _current_swing_rad
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 2) var lift_slot: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if lift_slot == clamped:
			return
		lift_slot = clamped
		_current_west_y = SLOT_HEIGHTS[lift_slot]
		_target_west_y = _current_west_y
		if Engine.is_editor_hint():
			mesh_changed()

var _swing_body: AnimatableBody3D = null
var _caisson_west_body: AnimatableBody3D = null
var _caisson_east_body: AnimatableBody3D = null
var _pocket_shear_seam: Area3D = null
var _pocket_ram_pit: Area3D = null
var _static_rig: Node3D = null
var _swing_water_mesh: MeshInstance3D = null

var _phase: int = MechPhase.LOCKED
var _phase_timer: float = 0.0

var _start_swing_rad: float = 0.0
var _target_swing_rad: float = 0.0
var _current_swing_rad: float = 0.0
var _target_swing_state: int = 0

var _start_west_y: float = 0.0
var _target_west_y: float = 0.0
var _current_west_y: float = 0.0
var _target_lift_slot: int = 0

var _dry_corridor: bool = false
var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("SwingAqueductBody"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f20_swing_aqueduct_boat_lift", variant_mode, swing_state, lift_slot]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(4.0, 9.0),
		Vector2(28.0, 9.0),
		Vector2(28.0, 35.0),
		Vector2(4.0, 35.0),
	])


func plan_kind() -> String:
	return "dynamic_swing_aqueduct_and_boat_lift"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_swing_body = null
	_caisson_west_body = null
	_caisson_east_body = null
	_pocket_shear_seam = null
	_pocket_ram_pit = null
	_static_rig = null
	_swing_water_mesh = null

	_sync_state_from_exports()

	_build_static_pivot_and_guides()
	_build_swing_aqueduct_body()
	_build_caisson_body(true)
	_build_caisson_body(false)
	_build_safety_pockets()

	_apply_transforms()


func _resolve_swing_angle_rad(sw_idx: int) -> float:
	if variant_mode == 2:
		return VARIANT_C_JAM_RAD
	return SWING_ANGLES_RAD[clampi(sw_idx, 0, 1)]


func _sync_state_from_exports() -> void:
	var init_swing: int = swing_state
	if variant_mode == 1 and init_swing == 0:
		init_swing = 1
	_target_swing_state = init_swing
	_current_swing_rad = _resolve_swing_angle_rad(init_swing)
	_start_swing_rad = _current_swing_rad
	_target_swing_rad = _current_swing_rad

	_target_lift_slot = clampi(lift_slot, 0, 2)
	_current_west_y = SLOT_HEIGHTS[_target_lift_slot]
	_start_west_y = _current_west_y
	_target_west_y = _current_west_y

	_phase = MechPhase.LOCKED
	_phase_timer = 0.0
	_dry_corridor = false
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_swing_body = get_node_or_null("SwingAqueductBody") as AnimatableBody3D
	_caisson_west_body = get_node_or_null("BoatLiftCaissonWestBody") as AnimatableBody3D
	_caisson_east_body = get_node_or_null("BoatLiftCaissonEastBody") as AnimatableBody3D
	_pocket_shear_seam = get_node_or_null("SafetyPocket_ShearSeam") as Area3D
	_pocket_ram_pit = get_node_or_null("SafetyPocket_RamPit") as Area3D
	_static_rig = get_node_or_null("AqueductPivotAndGuideStatic") as Node3D

	if _swing_body != null:
		_swing_water_mesh = _swing_body.get_node_or_null("AqueductCanalWater") as MeshInstance3D
	else:
		_swing_water_mesh = null

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_shear_seam, _pocket_ram_pit]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 四总线公开接口
# ==============================================================================

func apply_pressure_bus(tier: int) -> void:
	if _swing_body == null:
		_rebind_existing_nodes()

	if tier >= 2:
		# 变体 C 卡死在 45°，不响应渡槽旋转
		if variant_mode == 2:
			return
		var outputs: Array[Dictionary] = [{"bus": "PressureBus", "val": "P3", "target": "F21"}]
		if _phase == MechPhase.LOCKED and swing_state == 1:
			_emit_bus_list(outputs)
			return
		_dry_corridor = false
		_begin_transition(1, lift_slot, outputs)
	elif tier <= 0:
		# 锁回 SW0 (0°) 与 L1 (4.0m) 干步廊，到位发射 WaterBus=W0->F22
		var outputs: Array[Dictionary] = [{"bus": "WaterBus", "val": "W0", "target": "F22"}]
		_dry_corridor = true
		var desired_swing: int = swing_state if variant_mode == 2 else 0
		if _phase == MechPhase.LOCKED and swing_state == desired_swing and lift_slot == 1:
			_apply_transforms()
			_emit_bus_list(outputs)
			return
		_begin_transition(desired_swing, 1, outputs)


func apply_clock_pulse(pulse: String) -> void:
	if _swing_body == null:
		_rebind_existing_nodes()

	if pulse != "CLK_4":
		return
	if variant_mode == 2:
		return

	var outputs: Array[Dictionary] = [{"bus": "PressureBus", "val": "P3", "target": "F21"}]
	if _phase == MechPhase.LOCKED and swing_state == 1:
		_emit_bus_list(outputs)
		return
	_dry_corridor = false
	_begin_transition(1, lift_slot, outputs)


func apply_water_bus(tier: int) -> void:
	if _swing_body == null:
		_rebind_existing_nodes()

	if tier < 3:
		return

	var outputs: Array[Dictionary] = [
		{"bus": "WaterBus", "val": "W3", "target": "F22"},
		{"bus": "WaterBus", "val": "W2", "target": "F11"},
	]
	_dry_corridor = false
	var desired_swing: int = swing_state if variant_mode == 2 else 0
	var next_lift: int = 2 if lift_slot != 2 else 0
	_begin_transition(desired_swing, next_lift, outputs)


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.60s) → STEP_TRANSIT(2.2s) → DWELL_LOCK(2.6s)
# ==============================================================================

func _begin_transition(target_swing: int, target_lift: int, outputs: Array[Dictionary]) -> void:
	_target_swing_state = clampi(target_swing, 0, 1)
	_target_lift_slot = clampi(target_lift, 0, 2)

	_start_swing_rad = _current_swing_rad
	_target_swing_rad = _resolve_swing_angle_rad(_target_swing_state)

	_start_west_y = _current_west_y
	_target_west_y = SLOT_HEIGHTS[_target_lift_slot]

	_pending_bus_outputs = outputs
	_set_phase(MechPhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	mechanism_phase_changed.emit(_phase_to_string(_phase), swing_state, lift_slot)


func _phase_to_string(p: int) -> String:
	match p:
		MechPhase.LOCKED:
			return "LOCKED"
		MechPhase.TELEGRAPH:
			return "TELEGRAPH"
		MechPhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		MechPhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		MechPhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(MechPhase.STEP_TRANSIT)
		MechPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_swing_rad = lerpf(_start_swing_rad, _target_swing_rad, eased)
			_current_west_y = lerpf(_start_west_y, _target_west_y, eased)
			needs_apply = true
			if u >= 1.0:
				_current_swing_rad = _target_swing_rad
				_current_west_y = _target_west_y
				swing_state = _target_swing_state
				lift_slot = _target_lift_slot
				_set_phase(MechPhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		MechPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(MechPhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _swing_body == null:
		_rebind_existing_nodes()

	var jitter_y: float = 0.0
	var jitter_yaw: float = 0.0
	if _phase == MechPhase.TELEGRAPH:
		jitter_y = sin(_phase_timer * 38.0) * 0.022
		if variant_mode != 2:
			jitter_yaw = sin(_phase_timer * 34.0) * 0.004

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _swing_body != null:
		var yaw: float = VARIANT_C_JAM_RAD if variant_mode == 2 else (_current_swing_rad + jitter_yaw)
		var swing_basis := Basis(Vector3.UP, yaw)
		var swing_origin := SWING_PIVOT_POS + Vector3(0.0, jitter_y * 0.4, 0.0)
		_swing_body.transform = Transform3D(swing_basis, swing_origin)

	if _swing_water_mesh != null:
		_swing_water_mesh.visible = not _dry_corridor

	var east_y: float = 8.0 - _current_west_y
	if _caisson_west_body != null:
		var west_origin := Vector3(CAISSON_WEST_XZ.x, _current_west_y + jitter_y, CAISSON_WEST_XZ.y)
		_caisson_west_body.transform = Transform3D(Basis.IDENTITY, west_origin)

	if _caisson_east_body != null:
		var east_origin := Vector3(CAISSON_EAST_XZ.x, east_y - jitter_y, CAISSON_EAST_XZ.y)
		_caisson_east_body.transform = Transform3D(Basis.IDENTITY, east_origin)


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态中央旋转滚轮墩与液压柱塞导筒
# ==============================================================================

func _build_static_pivot_and_guides() -> void:
	_static_rig = Node3D.new()
	_static_rig.name = "AqueductPivotAndGuideStatic"
	add_child(_static_rig)

	var mat_iron: StandardMaterial3D = F20Mats.asphalt_cast_iron()
	var mat_brick: StandardMaterial3D = F20Mats.wet_brick_pier()
	var mat_brass: StandardMaterial3D = F20Mats.brass_lever_and_gauge()
	var mat_lime: StandardMaterial3D = F20Mats.lime_waterline_stain()

	# 中央滚轮旋转支承圆墩与回转齿圈（位于渡槽枢轴下方 y=6.5）
	_add_cylinder(_static_rig, "PivotRollerPier", 3.6, 10.6, Vector3(SWING_PIVOT_POS.x, 1.5, SWING_PIVOT_POS.z), Vector3.ZERO, mat_brick)
	_add_cylinder(_static_rig, "PivotLimeBand", 3.66, 0.55, Vector3(SWING_PIVOT_POS.x, 0.35, SWING_PIVOT_POS.z), Vector3.ZERO, mat_lime)
	_add_cylinder(_static_rig, "PivotTurntableRing", 3.85, 0.52, Vector3(SWING_PIVOT_POS.x, 6.72, SWING_PIVOT_POS.z), Vector3.ZERO, mat_iron)
	for i in range(8):
		var a: float = float(i) * PI * 0.25
		_add_cylinder(
			_static_rig,
			"PivotRoller_%d" % i,
			0.26,
			0.46,
			Vector3(SWING_PIVOT_POS.x + cos(a) * 3.3, 6.95, SWING_PIVOT_POS.z + sin(a) * 3.3),
			Vector3(0.0, -a, PI * 0.5),
			mat_brass
		)

	# 升船机双厢液压缸套与导向立柱（北厢 z=13.0，南厢 z=31.0）
	for tag_pos in [
		{"tag": "North", "xz": CAISSON_WEST_XZ},
		{"tag": "South", "xz": CAISSON_EAST_XZ},
	]:
		var xz: Vector2 = tag_pos["xz"]
		var tag: String = tag_pos["tag"]
		_add_cylinder(_static_rig, "RamCylinderCollar_%s" % tag, 0.72, 3.6, Vector3(xz.x, -2.2, xz.y), Vector3.ZERO, mat_iron)
		_add_cylinder(_static_rig, "RamBrassGland_%s" % tag, 0.80, 0.34, Vector3(xz.x, -0.35, xz.y), Vector3.ZERO, mat_brass)
		for gx in [-2.65, 2.65]:
			for gz in [-4.25, 4.25]:
				_add_box(
					_static_rig,
					"LiftGuideCol_%s_%d_%d" % [tag, int(gx * 10), int(gz * 10)],
					Vector3(0.32, 14.5, 0.32),
					Vector3(xz.x + gx, 4.2, xz.y + gz),
					mat_iron
				)


# ==============================================================================
# 几何构建：2. SwingAqueductBody（20×8m 平旋渡槽 + 1.15m 两侧可走纤道）
# ==============================================================================

func _build_swing_aqueduct_body() -> void:
	_swing_body = AnimatableBody3D.new()
	_swing_body.name = "SwingAqueductBody"
	var init_yaw: float = VARIANT_C_JAM_RAD if variant_mode == 2 else _current_swing_rad
	_swing_body.transform = Transform3D(Basis(Vector3.UP, init_yaw), SWING_PIVOT_POS)
	_swing_body.sync_to_physics = true
	add_child(_swing_body)

	var mat_iron: StandardMaterial3D = F20Mats.asphalt_cast_iron()
	var mat_towpath: StandardMaterial3D = F20Mats.granite_towpath()
	var mat_coping: StandardMaterial3D = F20Mats.pale_coping_steel_edge()
	var mat_brass: StandardMaterial3D = F20Mats.brass_lever_and_gauge()
	var mat_gauge: StandardMaterial3D = F20Mats.porcelain_water_gauge()
	var mat_water: StandardMaterial3D = F20Mats.canal_water()
	var mat_gasket: StandardMaterial3D = F20Mats.rubber_seal_gasket()
	var mat_lamp: StandardMaterial3D = F20Mats.tower_gaslamp_glow()
	var mat_lime: StandardMaterial3D = F20Mats.lime_waterline_stain()

	# 1.0m 实心铆接钢底板（X in [-10..+10], Z in [-4..+4], y in [-1.0..0.0]）
	_add_box(_swing_body, "TroughBottomPlate", Vector3(SWING_LENGTH_X, 1.0, SWING_WIDTH_Z), Vector3(0.0, -0.5, 0.0), mat_iron)
	_add_box_collider(_swing_body, "TroughBottomCol", Vector3(SWING_LENGTH_X, 1.0, SWING_WIDTH_Z), Vector3(0.0, -0.5, 0.0))

	# 底部径向加强肋梁
	for rx in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		_add_box(_swing_body, "UnderRib_%d" % int(rx), Vector3(0.42, 0.55, SWING_WIDTH_Z + 2.1), Vector3(rx, -1.25, 0.0), mat_iron)

	# 两侧 2.6m 高实心槽壁 + 外侧 1.15m 悬挑可走随动纤道 + 亮钢缘石 + 透明/瓷釉水尺面板
	for side in [-1.0, 1.0]:
		var s_tag: String = "N" if side < 0.0 else "S"
		var wall_z: float = side * 3.725
		_add_box(_swing_body, "TroughSideWall_%s" % s_tag, Vector3(SWING_LENGTH_X, 2.6, 0.55), Vector3(0.0, 1.3, wall_z), mat_iron)
		_add_box_collider(_swing_body, "TroughSideWallCol_%s" % s_tag, Vector3(SWING_LENGTH_X, 2.6, 0.55), Vector3(0.0, 1.3, wall_z))
		# 槽内石灰水线痕迹
		_add_box(_swing_body, "InnerLimeLine_%s" % s_tag, Vector3(SWING_LENGTH_X - 0.6, 0.36, 0.06), Vector3(0.0, 1.85, side * 3.43), mat_lime)

		# 两侧悬挑 1.15m 可走随动纤道（外延至 z = ±5.15m，顶面 y = 2.25m）
		var tp_z: float = side * (4.0 + TOWPATH_CANTILEVER_Z * 0.5)
		_add_box(_swing_body, "CantileverTowpath_%s" % s_tag, Vector3(SWING_LENGTH_X, 0.28, TOWPATH_CANTILEVER_Z), Vector3(0.0, 2.11, tp_z), mat_towpath)
		_add_box_collider(_swing_body, "CantileverTowpathCol_%s" % s_tag, Vector3(SWING_LENGTH_X, 0.28, TOWPATH_CANTILEVER_Z), Vector3(0.0, 2.11, tp_z))
		# 亮钢缘石与外侧护栏
		var outer_z: float = side * (4.0 + TOWPATH_CANTILEVER_Z - 0.09)
		_add_box(_swing_body, "TowpathCoping_%s" % s_tag, Vector3(SWING_LENGTH_X, 0.14, 0.18), Vector3(0.0, 2.30, outer_z), mat_coping)
		_add_box(_swing_body, "TowpathRailTop_%s" % s_tag, Vector3(SWING_LENGTH_X, 0.10, 0.10), Vector3(0.0, 3.25, outer_z), mat_iron)
		for px in [-9.6, -6.4, -3.2, 0.0, 3.2, 6.4, 9.6]:
			_add_box(_swing_body, "TowpathPost_%s_%d" % [s_tag, int(px * 10)], Vector3(0.11, 0.95, 0.11), Vector3(px, 2.75, outer_z), mat_iron)

		# 瓷釉水尺刻度面板与黄铜边框
		_add_box(_swing_body, "WaterGaugePanel_%s" % s_tag, Vector3(1.1, 1.85, 0.08), Vector3(0.0, 1.35, side * 4.02), mat_gauge)
		_add_box(_swing_body, "WaterGaugeFrame_%s" % s_tag, Vector3(1.24, 0.14, 0.12), Vector3(0.0, 2.30, side * 4.03), mat_brass)

	# 两端联动水密端闸 + 橡胶止水垫圈 + 端头煤气信号灯
	for ex in [-9.85, 9.85]:
		var e_tag: String = "W" if ex < 0.0 else "E"
		_add_box(_swing_body, "EndSealGate_%s" % e_tag, Vector3(0.28, 2.35, 6.9), Vector3(ex, 1.18, 0.0), mat_iron)
		_add_box(_swing_body, "EndSealGasket_%s" % e_tag, Vector3(0.14, 2.45, 7.1), Vector3(ex + (0.16 if ex > 0.0 else -0.16), 1.22, 0.0), mat_gasket)
		_add_box(_swing_body, "EndGateCoping_%s" % e_tag, Vector3(0.34, 0.16, 7.0), Vector3(ex, 2.40, 0.0), mat_coping)
		_add_cylinder(_swing_body, "EndGateActuator_%s" % e_tag, 0.16, 0.75, Vector3(ex, 2.82, 0.0), Vector3.ZERO, mat_brass)
		_add_box(_swing_body, "EndSignalLantern_%s" % e_tag, Vector3(0.34, 0.42, 0.34), Vector3(ex, 3.45, 0.0), mat_lamp)

	# 内部运河水面（干步廊模式下自动隐藏）
	_swing_water_mesh = _add_box(
		_swing_body,
		"AqueductCanalWater",
		Vector3(SWING_LENGTH_X - 0.65, 0.16, SWING_WIDTH_Z - 1.15),
		Vector3(0.0, 1.72, 0.0),
		mat_water
	)


# ==============================================================================
# 几何构建：3. BoatLiftCaissonWestBody（北厢）与 BoatLiftCaissonEastBody（南厢）
# ==============================================================================

func _build_caisson_body(is_west_north: bool) -> void:
	var body := AnimatableBody3D.new()
	body.name = "BoatLiftCaissonWestBody" if is_west_north else "BoatLiftCaissonEastBody"
	var xz: Vector2 = CAISSON_WEST_XZ if is_west_north else CAISSON_EAST_XZ
	var init_y: float = _current_west_y if is_west_north else (8.0 - _current_west_y)
	body.transform = Transform3D(Basis.IDENTITY, Vector3(xz.x, init_y, xz.y))
	body.sync_to_physics = true
	add_child(body)

	if is_west_north:
		_caisson_west_body = body
	else:
		_caisson_east_body = body

	var mat_iron: StandardMaterial3D = F20Mats.asphalt_cast_iron()
	var mat_towpath: StandardMaterial3D = F20Mats.granite_towpath()
	var mat_coping: StandardMaterial3D = F20Mats.pale_coping_steel_edge()
	var mat_brass: StandardMaterial3D = F20Mats.brass_lever_and_gauge()
	var mat_gauge: StandardMaterial3D = F20Mats.porcelain_water_gauge()
	var mat_water: StandardMaterial3D = F20Mats.canal_water()
	var mat_gasket: StandardMaterial3D = F20Mats.rubber_seal_gasket()

	# 4.8×8.0m 实心钢船厢底板 + 可站立花岗岩踏板
	_add_box(body, "CaissonFloor", Vector3(CAISSON_SIZE_X, 0.72, CAISSON_SIZE_Z), Vector3(0.0, -0.36, 0.0), mat_iron)
	_add_box(body, "CaissonWalkTread", Vector3(CAISSON_SIZE_X - 0.8, 0.14, CAISSON_SIZE_Z - 0.8), Vector3(0.0, 0.07, 0.0), mat_towpath)
	_add_box_collider(body, "CaissonFloorCol", Vector3(CAISSON_SIZE_X, 0.82, CAISSON_SIZE_Z), Vector3(0.0, -0.31, 0.0))

	# 左右侧钢壁 + 顶部亮钢闸沿（可踩踏边缘）
	for sx in [-2.22, 2.22]:
		var s_tag: String = "W" if sx < 0.0 else "E"
		_add_box(body, "CaissonSideWall_%s" % s_tag, Vector3(0.36, 2.2, CAISSON_SIZE_Z), Vector3(sx, 1.1, 0.0), mat_iron)
		_add_box(body, "CaissonCoping_%s" % s_tag, Vector3(0.44, 0.16, CAISSON_SIZE_Z), Vector3(sx, 2.26, 0.0), mat_coping)
		_add_box_collider(body, "CaissonSideCol_%s" % s_tag, Vector3(0.40, 2.3, CAISSON_SIZE_Z), Vector3(sx, 1.15, 0.0))

	# 南北两端闸门沿与橡胶密封垫
	for ez in [-3.85, 3.85]:
		var e_tag: String = "N" if ez < 0.0 else "S"
		_add_box(body, "CaissonEndGate_%s" % e_tag, Vector3(CAISSON_SIZE_X - 0.6, 1.6, 0.24), Vector3(0.0, 0.8, ez), mat_iron)
		_add_box(body, "CaissonEndCoping_%s" % e_tag, Vector3(CAISSON_SIZE_X - 0.5, 0.16, 0.34), Vector3(0.0, 1.66, ez), mat_coping)
		_add_box(body, "CaissonEndGasket_%s" % e_tag, Vector3(CAISSON_SIZE_X - 0.6, 1.65, 0.10), Vector3(0.0, 0.82, ez + (0.14 if ez > 0.0 else -0.14)), mat_gasket)

	# 船厢外侧水尺与黄铜操纵杆
	_add_box(body, "CaissonGauge", Vector3(0.08, 1.5, 0.8), Vector3(-2.44, 1.2, 0.0), mat_gauge)
	_add_cylinder(body, "CaissonBrassLever", 0.08, 1.1, Vector3(-2.15, 2.65, 0.0), Vector3(0.0, 0.0, deg_to_rad(18.0)), mat_brass)

	# 厢内浅水层
	_add_box(body, "CaissonWater", Vector3(CAISSON_SIZE_X - 0.85, 0.12, CAISSON_SIZE_Z - 0.7), Vector3(0.0, 1.15, 0.0), mat_water)

	# 底部中央液压柱塞杆（向下伸入 E-1 柱塞井）
	_add_cylinder(body, "HydraulicRamPlunger", 0.48, 10.2, Vector3(0.0, -5.8, 0.0), Vector3.ZERO, mat_iron)
	_add_cylinder(body, "HydraulicRamFootRing", 0.62, 0.28, Vector3(0.0, -0.82, 0.0), Vector3.ZERO, mat_brass)


# ==============================================================================
# 几何构建：4. 双安全槽 Area3D（SafetyPocket_ShearSeam + SafetyPocket_RamPit）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) 渡槽东西对接缝 0.5m 剪切安全区
	_pocket_shear_seam = Area3D.new()
	_pocket_shear_seam.name = "SafetyPocket_ShearSeam"
	_pocket_shear_seam.monitoring = true
	_pocket_shear_seam.monitorable = false
	_pocket_shear_seam.position = SWING_PIVOT_POS
	add_child(_pocket_shear_seam)

	for sx in [-10.0, 10.0]:
		var s_tag: String = "W" if sx < 0.0 else "E"
		var seam_shape := BoxShape3D.new()
		seam_shape.size = Vector3(0.5, 3.2, 10.6)
		var seam_col := CollisionShape3D.new()
		seam_col.name = "ShearSeamShape_%s" % s_tag
		seam_col.shape = seam_shape
		seam_col.position = Vector3(sx, 1.1, 0.0)
		_pocket_shear_seam.add_child(seam_col)

	_pocket_shear_seam.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) E-1 液压柱塞井底 2.4m 避险槽
	_pocket_ram_pit = Area3D.new()
	_pocket_ram_pit.name = "SafetyPocket_RamPit"
	_pocket_ram_pit.monitoring = true
	_pocket_ram_pit.monitorable = false
	_pocket_ram_pit.position = Vector3(CAISSON_WEST_XZ.x, -2.4, 22.0)
	add_child(_pocket_ram_pit)

	var pit_shape := BoxShape3D.new()
	pit_shape.size = Vector3(6.8, 2.4, 26.0)
	var pit_col := CollisionShape3D.new()
	pit_col.name = "RamPitShape"
	pit_col.shape = pit_shape
	_pocket_ram_pit.add_child(pit_col)

	_pocket_ram_pit.body_entered.connect(_on_safety_pocket_body_entered)


# ==============================================================================
# 通用网格与碰撞体辅助（动态网格全关闭阴影）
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
