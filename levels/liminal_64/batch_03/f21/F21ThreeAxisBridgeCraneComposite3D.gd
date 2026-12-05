@tool
class_name F21ThreeAxisBridgeCraneComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F21 · 重型铸造厂与三轴桥式行车厅（S06-05，24×20×48m）三轴正交桥式行车与四总线复合体。
## 统一坐标系：X in [0..24m], Y in [-4..+16m], Z in [0..48m]。
## 严格遵守 Godot 4.7.2 AnimatableBody3D(sync_to_physics=true) 铁律：
## 1) 三级运动体均作为本节点直接子节点，由代码统一同步绝对物理坐标；
## 2) 每次位姿更新均使用单次原子赋值 body.transform = Transform3D(target_basis, target_pos)；
## 3) rebuild() 中先设初始 transform 与 sync_to_physics=true 再 add_child()；
## 4) _ready() 若已存在 CraneBridgeGirderBody 则仅重绑既有节点，_apply_transforms() 入口懒重绑。

const F21Mats = preload("res://levels/liminal_64/batch_03/f21/F21Materials.gd")

const BRIDGE_CENTER_X: float = 12.0
const BRIDGE_Y: float = 9.5
const TROLLEY_Y: float = 10.6

const BRIDGE_Z_SLOTS: Array[float] = [16.0, 20.0, 24.0, 28.0] # X0-X3 沿 Z 轴
const TROLLEY_X_SLOTS: Array[float] = [8.0, 12.0, 16.0]       # Y0-Y2 沿 X 轴
const HOIST_Y_SLOTS: Array[float] = [8.0, 4.0, 0.0]           # Z0-Z2 沿 Y 轴

const TELEGRAPH_DURATION: float = 0.50
const STEP_TRANSIT_DURATION: float = 2.0
const DWELL_LOCK_DURATION: float = 2.0

enum CranePhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal crane_phase_changed(phase: String, bridge_slot: int, hoist_slot: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_Canonical", "B_LadleQuenchX3Z2", "C_GraphiteCabTiltedJam") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var bridge_slot: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if bridge_slot == clamped:
			return
		bridge_slot = clamped
		_current_bridge_z = BRIDGE_Z_SLOTS[bridge_slot]
		_target_bridge_z = _current_bridge_z
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 2) var trolley_slot: int = 1:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if trolley_slot == clamped:
			return
		trolley_slot = clamped
		_current_trolley_x = TROLLEY_X_SLOTS[trolley_slot]
		_target_trolley_x = _current_trolley_x
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 2) var hoist_slot: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if hoist_slot == clamped:
			return
		hoist_slot = clamped
		_current_hoist_y = HOIST_Y_SLOTS[hoist_slot]
		_target_hoist_y = _current_hoist_y
		if Engine.is_editor_hint():
			mesh_changed()

var _bridge_body: AnimatableBody3D = null
var _trolley_body: AnimatableBody3D = null
var _hoist_body: AnimatableBody3D = null
var _pocket_buffer: Area3D = null
var _pocket_ladle: Area3D = null
var _static_rails: Node3D = null
var _hoist_cable_l: MeshInstance3D = null
var _hoist_cable_r: MeshInstance3D = null

var _phase: int = CranePhase.LOCKED
var _phase_timer: float = 0.0
var _brake_locked: bool = false

var _start_bridge_z: float = 16.0
var _target_bridge_z: float = 16.0
var _current_bridge_z: float = 16.0
var _target_bridge_slot: int = 0

var _start_trolley_x: float = 12.0
var _target_trolley_x: float = 12.0
var _current_trolley_x: float = 12.0
var _target_trolley_slot: int = 1

var _start_hoist_y: float = 8.0
var _target_hoist_y: float = 8.0
var _current_hoist_y: float = 8.0
var _target_hoist_slot: int = 0

var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("CraneBridgeGirderBody"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f21_three_axis_bridge_crane", variant_mode, bridge_slot, trolley_slot, hoist_slot]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(5.0, 14.0),
		Vector2(19.0, 14.0),
		Vector2(19.0, 30.0),
		Vector2(5.0, 30.0),
	])


func plan_kind() -> String:
	return "dynamic_three_axis_bridge_crane"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_bridge_body = null
	_trolley_body = null
	_hoist_body = null
	_pocket_buffer = null
	_pocket_ladle = null
	_static_rails = null
	_hoist_cable_l = null
	_hoist_cable_r = null

	_sync_state_from_exports()

	_build_static_runway_rails()
	_build_bridge_girder_body()
	_build_trolley_car_body()
	_build_ladle_hoist_body()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_bridge: int = bridge_slot
	var init_trolley: int = trolley_slot
	var init_hoist: int = hoist_slot

	if variant_mode == 1 and init_bridge == 0 and init_hoist == 0:
		init_bridge = 3
		init_hoist = 2
	elif variant_mode == 2:
		init_hoist = 0

	_target_bridge_slot = clampi(init_bridge, 0, 3)
	_current_bridge_z = BRIDGE_Z_SLOTS[_target_bridge_slot]
	_start_bridge_z = _current_bridge_z
	_target_bridge_z = _current_bridge_z

	_target_trolley_slot = clampi(init_trolley, 0, 2)
	_current_trolley_x = TROLLEY_X_SLOTS[_target_trolley_slot]
	_start_trolley_x = _current_trolley_x
	_target_trolley_x = _current_trolley_x

	_target_hoist_slot = clampi(init_hoist, 0, 2)
	_current_hoist_y = HOIST_Y_SLOTS[_target_hoist_slot]
	_start_hoist_y = _current_hoist_y
	_target_hoist_y = _current_hoist_y

	_phase = CranePhase.LOCKED
	_phase_timer = 0.0
	_brake_locked = (variant_mode == 2)
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_bridge_body = get_node_or_null("CraneBridgeGirderBody") as AnimatableBody3D
	_trolley_body = get_node_or_null("CraneTrolleyCarBody") as AnimatableBody3D
	_hoist_body = get_node_or_null("CraneLadleHoistBody") as AnimatableBody3D
	_pocket_buffer = get_node_or_null("SafetyPocket_CraneBuffer") as Area3D
	_pocket_ladle = get_node_or_null("SafetyPocket_LadleDrop") as Area3D
	_static_rails = get_node_or_null("CraneRunwayRailsStatic") as Node3D

	if _hoist_body != null:
		_hoist_cable_l = _hoist_body.get_node_or_null("HoistCable_W") as MeshInstance3D
		_hoist_cable_r = _hoist_body.get_node_or_null("HoistCable_E") as MeshInstance3D
	else:
		_hoist_cable_l = null
		_hoist_cable_r = null

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_buffer, _pocket_ladle]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 四总线公开接口
# ==============================================================================

func apply_pressure_bus(tier: int) -> void:
	if _bridge_body == null:
		_rebind_existing_nodes()

	if tier <= 0:
		_engage_all_axis_brake()
		return

	if tier >= 3:
		if variant_mode == 2:
			return
		_brake_locked = false
		var outputs: Array[Dictionary] = [
			{"bus": "PressureBus", "val": "P3", "target": "F19"},
			{"bus": "PressureBus", "val": "P2", "target": "F24"},
		]
		if _phase == CranePhase.LOCKED and bridge_slot == 3 and hoist_slot == 2:
			_emit_bus_list(outputs)
			return
		_begin_transition(3, trolley_slot, 2, outputs)


func apply_clock_pulse(pulse: String) -> void:
	if _bridge_body == null:
		_rebind_existing_nodes()

	if pulse == "CLK_LOCK":
		_engage_all_axis_brake()
		return

	if pulse != "CLK_1":
		return
	if _brake_locked or variant_mode == 2:
		return
	if _phase != CranePhase.LOCKED:
		return

	var next_bridge: int = (bridge_slot + 1) % 4
	var outputs: Array[Dictionary] = []
	if next_bridge == 3:
		outputs.append({"bus": "PressureBus", "val": "P1", "target": "F24"})
	_begin_transition(next_bridge, trolley_slot, hoist_slot, outputs)


func _engage_all_axis_brake() -> void:
	_brake_locked = true
	_pending_bus_outputs.clear()
	_start_bridge_z = _current_bridge_z
	_target_bridge_z = _current_bridge_z
	_start_trolley_x = _current_trolley_x
	_target_trolley_x = _current_trolley_x
	_start_hoist_y = _current_hoist_y
	_target_hoist_y = _current_hoist_y
	_set_phase(CranePhase.LOCKED)
	_apply_transforms()
	bus_output_emitted.emit("PressureBus", "P0", "F19")
	bus_output_emitted.emit("PressureBus", "P0", "F24")


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.50s) → STEP_TRANSIT(2.0s) → DWELL_LOCK(2.0s)
# ==============================================================================

func _begin_transition(
	target_b: int,
	target_t: int,
	target_h: int,
	outputs: Array[Dictionary]
) -> void:
	_target_bridge_slot = clampi(target_b, 0, 3)
	_target_trolley_slot = clampi(target_t, 0, 2)
	_target_hoist_slot = clampi(target_h, 0, 2)

	_start_bridge_z = _current_bridge_z
	_target_bridge_z = BRIDGE_Z_SLOTS[_target_bridge_slot]

	_start_trolley_x = _current_trolley_x
	_target_trolley_x = TROLLEY_X_SLOTS[_target_trolley_slot]

	_start_hoist_y = _current_hoist_y
	_target_hoist_y = HOIST_Y_SLOTS[_target_hoist_slot]

	_pending_bus_outputs = outputs
	_set_phase(CranePhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	crane_phase_changed.emit(_phase_to_string(_phase), bridge_slot, hoist_slot)


func _phase_to_string(p: int) -> String:
	match p:
		CranePhase.LOCKED:
			return "LOCKED"
		CranePhase.TELEGRAPH:
			return "TELEGRAPH"
		CranePhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		CranePhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	if _brake_locked:
		return

	var needs_apply: bool = false

	match _phase:
		CranePhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(CranePhase.STEP_TRANSIT)
		CranePhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_bridge_z = lerpf(_start_bridge_z, _target_bridge_z, eased)
			_current_trolley_x = lerpf(_start_trolley_x, _target_trolley_x, eased)
			_current_hoist_y = lerpf(_start_hoist_y, _target_hoist_y, eased)
			needs_apply = true
			if u >= 1.0:
				_current_bridge_z = _target_bridge_z
				_current_trolley_x = _target_trolley_x
				_current_hoist_y = _target_hoist_y
				bridge_slot = _target_bridge_slot
				trolley_slot = _target_trolley_slot
				hoist_slot = _target_hoist_slot
				_set_phase(CranePhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		CranePhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(CranePhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _bridge_body == null:
		_rebind_existing_nodes()

	var jitter_y: float = 0.0
	if _phase == CranePhase.TELEGRAPH:
		jitter_y = sin(_phase_timer * 44.0) * 0.02

	var girder_basis: Basis = Basis.IDENTITY
	var hoist_basis: Basis = Basis.IDENTITY
	if variant_mode == 2:
		# 变体 C：高空轻度倾斜卡死
		girder_basis = Basis.from_euler(Vector3(deg_to_rad(2.2), 0.0, deg_to_rad(-3.0)))
		hoist_basis = Basis.from_euler(Vector3(deg_to_rad(3.5), 0.0, deg_to_rad(-4.5)))

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _bridge_body != null:
		var bridge_pos := Vector3(BRIDGE_CENTER_X, BRIDGE_Y + jitter_y, _current_bridge_z)
		_bridge_body.transform = Transform3D(girder_basis, bridge_pos)

	if _trolley_body != null:
		var trolley_pos := Vector3(_current_trolley_x, TROLLEY_Y + jitter_y, _current_bridge_z)
		_trolley_body.transform = Transform3D(girder_basis, trolley_pos)

	if _hoist_body != null:
		var hoist_pos := Vector3(_current_trolley_x, _current_hoist_y + jitter_y, _current_bridge_z)
		_hoist_body.transform = Transform3D(hoist_basis, hoist_pos)

	# 动态拉伸双钢索连接小车与铁水包
	var cable_span: float = maxf(0.8, (TROLLEY_Y - 0.35) - (_current_hoist_y + 1.55))
	for cable in [_hoist_cable_l, _hoist_cable_r]:
		if cable != null:
			cable.scale = Vector3(1.0, cable_span, 1.0)
			cable.position.y = 1.55 + cable_span * 0.5


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态大车纵向承轨梁与轨端缓冲止挡（X = 5.4 / 18.6, Z in [14..30]）
# ==============================================================================

func _build_static_runway_rails() -> void:
	_static_rails = Node3D.new()
	_static_rails.name = "CraneRunwayRailsStatic"
	add_child(_static_rails)

	var mat_steel: StandardMaterial3D = F21Mats.soot_steel_truss()
	var mat_rail: StandardMaterial3D = F21Mats.pale_pit_curb_and_rail()
	var mat_brass: StandardMaterial3D = F21Mats.brass_lever_and_tonnage_plate()

	for rx in [5.4, 18.6]:
		var side_tag: String = "W" if rx < BRIDGE_CENTER_X else "E"
		_add_box(_static_rails, "RunwayBeam_%s" % side_tag, Vector3(0.65, 0.9, 17.6), Vector3(rx, 8.45, 22.0), mat_steel)
		_add_box(_static_rails, "RunwayRail_%s" % side_tag, Vector3(0.24, 0.22, 17.6), Vector3(rx, 9.01, 22.0), mat_rail)
		# 轨端橡胶/黄铜止挡缓冲器（Z=14.4 与 Z=29.6）
		for bz in [14.4, 29.6]:
			var end_tag: String = "N" if bz < 22.0 else "S"
			_add_box(_static_rails, "EndBuffer_%s_%s" % [side_tag, end_tag], Vector3(0.55, 0.72, 0.55), Vector3(rx, 9.45, bz), mat_brass)


# ==============================================================================
# 几何构建：2. CraneBridgeGirderBody（大车双箱梁 + 可走猫道 + 玻璃驾驶室 + 白瓷吨位牌）
# ==============================================================================

func _build_bridge_girder_body() -> void:
	_bridge_body = AnimatableBody3D.new()
	_bridge_body.name = "CraneBridgeGirderBody"
	var init_basis := Basis.from_euler(Vector3(deg_to_rad(2.2), 0.0, deg_to_rad(-3.0))) if variant_mode == 2 else Basis.IDENTITY
	_bridge_body.transform = Transform3D(init_basis, Vector3(BRIDGE_CENTER_X, BRIDGE_Y, _current_bridge_z))
	_bridge_body.sync_to_physics = true
	add_child(_bridge_body)

	var mat_steel: StandardMaterial3D = F21Mats.soot_steel_truss()
	var mat_rail: StandardMaterial3D = F21Mats.pale_pit_curb_and_rail()
	var mat_brass: StandardMaterial3D = F21Mats.brass_lever_and_tonnage_plate()
	var mat_porcelain: StandardMaterial3D = F21Mats.quartz_sand_wayfinding()
	var mat_glass: StandardMaterial3D = F21Mats.graphite_smeared_glass() if variant_mode == 2 else F21Mats.cab_glass_pane()

	# 1.0×1.5m 双主箱梁（跨度 13.2m：X in [-6.6..+6.6]，居中于 z = ±1.35）
	for gz in [-1.35, 1.35]:
		var g_tag: String = "N" if gz < 0.0 else "S"
		_add_box(_bridge_body, "MainBoxGirder_%s" % g_tag, Vector3(13.2, 1.5, 1.0), Vector3(0.0, 0.0, gz), mat_steel)
		_add_box(_bridge_body, "TrolleyRail_%s" % g_tag, Vector3(12.6, 0.16, 0.22), Vector3(0.0, 0.83, gz), mat_rail)
		_add_box_collider(_bridge_body, "GirderCol_%s" % g_tag, Vector3(13.2, 1.5, 1.0), Vector3(0.0, 0.0, gz))

	# 东西端梁与大车行轮箱（x = ±6.35）
	for ex in [-6.35, 6.35]:
		var e_tag: String = "W" if ex < 0.0 else "E"
		_add_box(_bridge_body, "EndCarriage_%s" % e_tag, Vector3(0.75, 1.1, 4.4), Vector3(ex, -0.1, 0.0), mat_steel)
		for wz in [-1.6, 1.6]:
			_add_cylinder(_bridge_body, "BridgeWheel_%s_%d" % [e_tag, int(wz * 10)], 0.36, 0.26, Vector3(ex, -0.45, wz), Vector3(0.0, 0.0, PI * 0.5), mat_rail)

	# 沿南侧主梁悬挑的可走大梁猫道（宽 1.1m，顶面 y=+0.65，带护栏与可站立碰撞体）
	_add_box(_bridge_body, "GirderCatwalkDeck", Vector3(12.8, 0.18, 1.1), Vector3(0.0, 0.56, 2.40), mat_rail)
	_add_box_collider(_bridge_body, "GirderCatwalkCol", Vector3(12.8, 0.22, 1.1), Vector3(0.0, 0.56, 2.40))
	_add_box(_bridge_body, "CatwalkHandrailTop", Vector3(12.8, 0.09, 0.09), Vector3(0.0, 1.62, 2.90), mat_steel)
	for px in [-6.2, -3.1, 0.0, 3.1, 6.2]:
		_add_box(_bridge_body, "CatwalkPost_%d" % int(px * 10), Vector3(0.10, 1.05, 0.10), Vector3(px, 1.10, 2.90), mat_steel)

	# 白瓷吨位牌与黄铜边框（挂于南主梁正面中央）
	_add_box(_bridge_body, "TonnagePlateFrame", Vector3(3.2, 0.88, 0.12), Vector3(0.0, 0.0, 1.90), mat_brass)
	_add_box(_bridge_body, "TonnagePlateFace", Vector3(2.96, 0.68, 0.14), Vector3(0.0, 0.0, 1.93), mat_porcelain)

	# 悬吊式玻璃驾驶室（西端下方 x=-4.8, y=-1.85, z=0.0；变体 C 使用石墨机油涂黑玻璃）
	_add_box(_bridge_body, "OperatorCabFloor", Vector3(2.2, 0.24, 2.2), Vector3(-4.8, -2.75, 0.0), mat_steel)
	_add_box(_bridge_body, "OperatorCabRoof", Vector3(2.3, 0.20, 2.3), Vector3(-4.8, -0.85, 0.0), mat_steel)
	_add_box(_bridge_body, "OperatorCabGlass_E", Vector3(0.08, 1.72, 1.95), Vector3(-3.72, -1.80, 0.0), mat_glass)
	_add_box(_bridge_body, "OperatorCabGlass_N", Vector3(1.95, 1.72, 0.08), Vector3(-4.8, -1.80, -1.08), mat_glass)
	_add_box(_bridge_body, "OperatorCabGlass_S", Vector3(1.95, 1.72, 0.08), Vector3(-4.8, -1.80, 1.08), mat_glass)
	_add_cylinder(_bridge_body, "OperatorBrassLever", 0.06, 0.85, Vector3(-4.35, -2.2, 0.0), Vector3(0.0, 0.0, deg_to_rad(-16.0)), mat_brass)
	_add_box_collider(_bridge_body, "OperatorCabCol", Vector3(2.2, 2.1, 2.2), Vector3(-4.8, -1.80, 0.0))


# ==============================================================================
# 几何构建：3. CraneTrolleyCarBody（小车：卷扬滚筒 + 黄铜制动轮 + 可站立顶台）
# ==============================================================================

func _build_trolley_car_body() -> void:
	_trolley_body = AnimatableBody3D.new()
	_trolley_body.name = "CraneTrolleyCarBody"
	var init_basis := Basis.from_euler(Vector3(deg_to_rad(2.2), 0.0, deg_to_rad(-3.0))) if variant_mode == 2 else Basis.IDENTITY
	_trolley_body.transform = Transform3D(init_basis, Vector3(_current_trolley_x, TROLLEY_Y, _current_bridge_z))
	_trolley_body.sync_to_physics = true
	add_child(_trolley_body)

	var mat_steel: StandardMaterial3D = F21Mats.soot_steel_truss()
	var mat_rail: StandardMaterial3D = F21Mats.pale_pit_curb_and_rail()
	var mat_brass: StandardMaterial3D = F21Mats.brass_lever_and_tonnage_plate()

	# 小车车架与可站立顶台（3.2×0.32×3.4m）
	_add_box(_trolley_body, "TrolleyChassis", Vector3(3.2, 0.34, 3.4), Vector3(0.0, 0.0, 0.0), mat_steel)
	_add_box(_trolley_body, "TrolleyTopPlatform", Vector3(3.0, 0.14, 3.2), Vector3(0.0, 1.28, 0.0), mat_rail)
	_add_box_collider(_trolley_body, "TrolleyDeckCol", Vector3(3.2, 1.45, 3.4), Vector3(0.0, 0.62, 0.0))

	# 卷扬滚筒与黄铜制动轮
	_add_cylinder(_trolley_body, "HoistWindingDrum", 0.52, 2.1, Vector3(0.0, 0.65, 0.0), Vector3(0.0, 0.0, PI * 0.5), mat_steel)
	_add_cylinder(_trolley_body, "BrassBrakeWheel_W", 0.62, 0.22, Vector3(-1.22, 0.65, 0.0), Vector3(0.0, 0.0, PI * 0.5), mat_brass)
	_add_cylinder(_trolley_body, "BrassBrakeWheel_E", 0.62, 0.22, Vector3(1.22, 0.65, 0.0), Vector3(0.0, 0.0, PI * 0.5), mat_brass)

	# 小车四轮
	for wx in [-1.1, 1.1]:
		for wz in [-1.35, 1.35]:
			_add_cylinder(_trolley_body, "TrolleyWheel_%d_%d" % [int(wx * 10), int(wz * 10)], 0.24, 0.18, Vector3(wx, -0.22, wz), Vector3(PI * 0.5, 0.0, 0.0), mat_rail)


# ==============================================================================
# 几何构建：4. CraneLadleHoistBody（钢索吊架 + 可踩铁水包顶框 + 炽热铁水 + 十字红光落点）
# ==============================================================================

func _build_ladle_hoist_body() -> void:
	_hoist_body = AnimatableBody3D.new()
	_hoist_body.name = "CraneLadleHoistBody"
	var init_basis := Basis.from_euler(Vector3(deg_to_rad(3.5), 0.0, deg_to_rad(-4.5))) if variant_mode == 2 else Basis.IDENTITY
	_hoist_body.transform = Transform3D(init_basis, Vector3(_current_trolley_x, _current_hoist_y, _current_bridge_z))
	_hoist_body.sync_to_physics = true
	add_child(_hoist_body)

	var mat_steel: StandardMaterial3D = F21Mats.soot_steel_truss()
	var mat_brick: StandardMaterial3D = F21Mats.sooty_fire_brick()
	var mat_rail: StandardMaterial3D = F21Mats.pale_pit_curb_and_rail()
	var mat_brass: StandardMaterial3D = F21Mats.brass_lever_and_tonnage_plate()
	var mat_molten: StandardMaterial3D = F21Mats.molten_ladle_glow()

	# 双钢索（单位高度 1.0m，在 _apply_transforms 中按小车与吊笼实时高差动态缩放）
	_hoist_cable_l = _add_cylinder(_hoist_body, "HoistCable_W", 0.055, 1.0, Vector3(-1.15, 2.05, 0.0), Vector3.ZERO, mat_rail)
	_hoist_cable_r = _add_cylinder(_hoist_body, "HoistCable_E", 0.055, 1.0, Vector3(1.15, 2.05, 0.0), Vector3.ZERO, mat_rail)

	# 吊架横梁与双侧吊耳
	_add_box(_hoist_body, "HoistSpreaderBeam", Vector3(2.9, 0.34, 0.56), Vector3(0.0, 1.55, 0.0), mat_steel)
	for sx in [-1.32, 1.32]:
		var s_tag: String = "W" if sx < 0.0 else "E"
		_add_box(_hoist_body, "HoistShackleArm_%s" % s_tag, Vector3(0.24, 1.75, 0.36), Vector3(sx, 0.65, 0.0), mat_steel)
		_add_cylinder(_hoist_body, "LadleTrunnion_%s" % s_tag, 0.20, 0.42, Vector3(sx, -0.15, 0.0), Vector3(0.0, 0.0, PI * 0.5), mat_brass)

	# 可踩铁水包顶框（宽 2.8×2.8m 钢圈围框，供玩家落脚通行）
	_add_box(_hoist_body, "LadleWalkRim_N", Vector3(2.8, 0.22, 0.48), Vector3(0.0, 0.52, -1.16), mat_rail)
	_add_box(_hoist_body, "LadleWalkRim_S", Vector3(2.8, 0.22, 0.48), Vector3(0.0, 0.52, 1.16), mat_rail)
	_add_box(_hoist_body, "LadleWalkRim_W", Vector3(0.48, 0.22, 1.84), Vector3(-1.16, 0.52, 0.0), mat_rail)
	_add_box(_hoist_body, "LadleWalkRim_E", Vector3(0.48, 0.22, 1.84), Vector3(1.16, 0.52, 0.0), mat_rail)
	_add_box_collider(_hoist_body, "LadleStandableCol", Vector3(2.8, 1.9, 2.8), Vector3(0.0, -0.32, 0.0))

	# 铁水包钢桶外壳 + 耐火砖内衬 + 炽热铁水/重钢锭
	_add_cylinder(_hoist_body, "LadleSteelShell", 1.18, 1.75, Vector3(0.0, -0.35, 0.0), Vector3.ZERO, mat_steel)
	_add_cylinder(_hoist_body, "LadleBrickLining", 1.04, 1.65, Vector3(0.0, -0.28, 0.0), Vector3.ZERO, mat_brick)
	_add_cylinder(_hoist_body, "MoltenIronCore", 0.94, 0.22, Vector3(0.0, 0.36, 0.0), Vector3.ZERO, mat_molten)

	# 底部垂直十字红光落点标定（清晰标示铁水包/淬火池正下方落点）
	_add_box(_hoist_body, "DropCrosshair_X", Vector3(2.4, 0.08, 0.14), Vector3(0.0, -1.28, 0.0), mat_molten)
	_add_box(_hoist_body, "DropCrosshair_Z", Vector3(0.14, 0.08, 2.4), Vector3(0.0, -1.28, 0.0), mat_molten)
	_add_cylinder(_hoist_body, "DropPlumbBeam", 0.045, 2.4, Vector3(0.0, -2.50, 0.0), Vector3.ZERO, mat_molten)


# ==============================================================================
# 几何构建：5. 双水平推离安全槽 Area3D
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_CraneBuffer：0.6m 轨端缓冲推离区（南北轨端 Z=15.2 与 Z=28.8）
	_pocket_buffer = Area3D.new()
	_pocket_buffer.name = "SafetyPocket_CraneBuffer"
	_pocket_buffer.monitoring = true
	_pocket_buffer.monitorable = false
	_pocket_buffer.position = Vector3(BRIDGE_CENTER_X, BRIDGE_Y + 0.3, 22.0)
	add_child(_pocket_buffer)

	for dz in [-6.8, 6.8]:
		var b_tag: String = "N" if dz < 0.0 else "S"
		var b_shape := BoxShape3D.new()
		b_shape.size = Vector3(13.6, 2.6, 0.6)
		var b_col := CollisionShape3D.new()
		b_col.name = "CraneBufferShape_%s" % b_tag
		b_col.shape = b_shape
		b_col.position = Vector3(0.0, 0.0, dz)
		_pocket_buffer.add_child(b_col)

	_pocket_buffer.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_LadleDrop：0.6m 铁水包淬火落点安全环（X=12.0, Y=0.3, Z=28.0）
	_pocket_ladle = Area3D.new()
	_pocket_ladle.name = "SafetyPocket_LadleDrop"
	_pocket_ladle.monitoring = true
	_pocket_ladle.monitorable = false
	_pocket_ladle.position = Vector3(BRIDGE_CENTER_X, 0.3, BRIDGE_Z_SLOTS[3])
	add_child(_pocket_ladle)

	var l_shape := BoxShape3D.new()
	l_shape.size = Vector3(3.8, 1.8, 3.8)
	var l_col := CollisionShape3D.new()
	l_col.name = "LadleDropRingShape"
	l_col.shape = l_shape
	_pocket_ladle.add_child(l_col)

	_pocket_ladle.body_entered.connect(_on_safety_pocket_body_entered)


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
