@tool
class_name F24SuspensionDeckAndPenstockTrolleyComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F24 · 峡谷铁索吊桥与输水压力管（S10-05，16×24×48m）吊桥中段刚性升降台与管顶气动滑车复合体。
## 统一坐标系：X in [0..16m], Y in [-8..+16m], Z in [0..48m]。
## 严格遵守两项铁律：
## 1) 严禁 PinJoint3D/Generic6DOFJoint3D，全部使用确定性 AnimatableBody3D(sync_to_physics=true) 与单次原子赋值 transform；
## 2) 桥面与滑车顶均为平顶加宽 BoxShape3D（宽度 >= 1.20m，断口保留双侧 1.1m 承重纵梁连续碰撞）。

const F24Mats = preload("res://levels/liminal_64/batch_03/f24/F24Materials.gd")

const DECK_X: float = 3.5
const DECK_Z: float = 24.0
const DECK_WIDTH_X: float = 3.0
const DECK_LENGTH_Z: float = 12.0
const DECK_HEIGHTS: Array[float] = [4.0, 8.0] # H0=4.0m, H1=8.0m 齐平压力管顶猫道

const TROLLEY_X: float = 12.0
const TROLLEY_Y: float = 8.5
const TROLLEY_WIDTH_X: float = 2.6
const TROLLEY_LENGTH_Z: float = 3.6
const TROLLEY_Z_SLOTS: Array[float] = [14.0, 18.0, 22.0, 26.0] # C0-C3 每步 4.0m

const VARIANT_C_TILT_RAD: float = deg_to_rad(14.0)

const TELEGRAPH_DURATION: float = 0.55
const STEP_TRANSIT_DURATION: float = 2.0
const DWELL_LOCK_DURATION: float = 2.4

enum SuspPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal suspension_phase_changed(phase: String, deck_slot: int, trolley_slot: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_Canonical", "B_DeckH1TrolleyC3", "C_FracturedDeckTilt14") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 1) var deck_slot: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 1)
		if deck_slot == clamped:
			return
		deck_slot = clamped
		_current_deck_y = DECK_HEIGHTS[deck_slot]
		_target_deck_y = _current_deck_y
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var trolley_slot: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if trolley_slot == clamped:
			return
		trolley_slot = clamped
		_current_trolley_z = TROLLEY_Z_SLOTS[trolley_slot]
		_target_trolley_z = _current_trolley_z
		if Engine.is_editor_hint():
			mesh_changed()

@export var ladder_deployed: bool = false:
	set(value):
		if ladder_deployed == value:
			return
		ladder_deployed = value
		if Engine.is_editor_hint():
			mesh_changed()

var _deck_body: AnimatableBody3D = null
var _trolley_body: AnimatableBody3D = null
var _ladder_group: Node3D = null
var _pocket_fall_catch: Area3D = null
var _pocket_valve_blast: Area3D = null
var _static_rig: Node3D = null

var _phase: int = SuspPhase.LOCKED
var _phase_timer: float = 0.0

var _start_deck_y: float = 4.0
var _target_deck_y: float = 4.0
var _current_deck_y: float = 4.0
var _target_deck_slot: int = 0

var _start_trolley_z: float = 14.0
var _target_trolley_z: float = 14.0
var _current_trolley_z: float = 14.0
var _target_trolley_slot: int = 0

var _pending_ladder_state: bool = false
var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("SuspensionMidDeckBody"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f24_suspension_deck_penstock_trolley", variant_mode, deck_slot, trolley_slot, ladder_deployed]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(1.5, 12.0),
		Vector2(14.5, 12.0),
		Vector2(14.5, 32.0),
		Vector2(1.5, 32.0),
	])


func plan_kind() -> String:
	return "dynamic_suspension_deck_and_penstock_trolley"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_deck_body = null
	_trolley_body = null
	_ladder_group = null
	_pocket_fall_catch = null
	_pocket_valve_blast = null
	_static_rig = null

	_sync_state_from_exports()

	_build_static_cables_and_pipe_rails()
	_build_suspension_mid_deck_body()
	_build_penstock_trolley_body()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_deck: int = deck_slot
	var init_trolley: int = trolley_slot
	if variant_mode == 1 and init_deck == 0 and init_trolley == 0:
		init_deck = 1
		init_trolley = 3

	_target_deck_slot = clampi(init_deck, 0, 1)
	_current_deck_y = DECK_HEIGHTS[_target_deck_slot]
	_start_deck_y = _current_deck_y
	_target_deck_y = _current_deck_y

	_target_trolley_slot = clampi(init_trolley, 0, 3)
	_current_trolley_z = TROLLEY_Z_SLOTS[_target_trolley_slot]
	_start_trolley_z = _current_trolley_z
	_target_trolley_z = _current_trolley_z

	_pending_ladder_state = ladder_deployed
	_phase = SuspPhase.LOCKED
	_phase_timer = 0.0
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_deck_body = get_node_or_null("SuspensionMidDeckBody") as AnimatableBody3D
	_trolley_body = get_node_or_null("PenstockTrolleyBody") as AnimatableBody3D
	_pocket_fall_catch = get_node_or_null("SafetyPocket_GorgeFallCatch") as Area3D
	_pocket_valve_blast = get_node_or_null("SafetyPocket_ValveBlastZone") as Area3D
	_static_rig = get_node_or_null("SuspensionCablesAndPipeRailsStatic") as Node3D

	if _trolley_body != null:
		_ladder_group = _trolley_body.get_node_or_null("InspectionLadderGroup") as Node3D
	else:
		_ladder_group = null

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_fall_catch, _pocket_valve_blast]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 四总线公开接口
# ==============================================================================

func apply_pressure_bus(tier: int) -> void:
	if _deck_body == null:
		_rebind_existing_nodes()

	if tier >= 2:
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W3", "target": "F17"},
			{"bus": "WaterBus", "val": "W3", "target": "F20"},
			{"bus": "PressureBus", "val": "P2", "target": "F17"},
			{"bus": "PressureBus", "val": "P2", "target": "F20"},
		]
		_begin_transition(1, 3, false, outputs)
	elif tier <= 0:
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W0", "target": "F17"},
			{"bus": "WaterBus", "val": "W0", "target": "F20"},
			{"bus": "PressureBus", "val": "P0", "target": "F17"},
			{"bus": "PressureBus", "val": "P0", "target": "F20"},
		]
		_begin_transition(0, 0, false, outputs)


func apply_optic_pulse(pulse: String) -> void:
	if _trolley_body == null:
		_rebind_existing_nodes()
	if pulse.is_empty():
		return

	var outputs: Array[Dictionary] = [
		{"bus": "WaterBus", "val": "W2", "target": "F17"},
	]
	_begin_transition(deck_slot, 2, true, outputs)


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.55s) → STEP_TRANSIT(2.0s) → DWELL_LOCK(2.4s)
# ==============================================================================

func _begin_transition(
	target_deck: int,
	target_trolley: int,
	target_ladder: bool,
	outputs: Array[Dictionary]
) -> void:
	_target_deck_slot = clampi(target_deck, 0, 1)
	_target_trolley_slot = clampi(target_trolley, 0, 3)
	_pending_ladder_state = target_ladder

	_start_deck_y = _current_deck_y
	_target_deck_y = DECK_HEIGHTS[_target_deck_slot]

	_start_trolley_z = _current_trolley_z
	_target_trolley_z = TROLLEY_Z_SLOTS[_target_trolley_slot]

	_pending_bus_outputs = outputs
	_set_phase(SuspPhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	suspension_phase_changed.emit(_phase_to_string(_phase), deck_slot, trolley_slot)


func _phase_to_string(p: int) -> String:
	match p:
		SuspPhase.LOCKED:
			return "LOCKED"
		SuspPhase.TELEGRAPH:
			return "TELEGRAPH"
		SuspPhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		SuspPhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		SuspPhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(SuspPhase.STEP_TRANSIT)
		SuspPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_deck_y = lerpf(_start_deck_y, _target_deck_y, eased)
			_current_trolley_z = lerpf(_start_trolley_z, _target_trolley_z, eased)
			needs_apply = true
			if u >= 1.0:
				_current_deck_y = _target_deck_y
				_current_trolley_z = _target_trolley_z
				deck_slot = _target_deck_slot
				trolley_slot = _target_trolley_slot
				ladder_deployed = _pending_ladder_state
				_set_phase(SuspPhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		SuspPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(SuspPhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _deck_body == null:
		_rebind_existing_nodes()

	var jitter_y: float = 0.0
	if _phase == SuspPhase.TELEGRAPH:
		jitter_y = sin(_phase_timer * 42.0) * 0.022

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _deck_body != null:
		var d_basis: Basis = Basis.IDENTITY
		if variant_mode == 2:
			# 变体 C：轻度倾折断裂 14°
			d_basis = Basis.from_euler(Vector3(VARIANT_C_TILT_RAD, 0.0, deg_to_rad(-4.5)))
		var d_origin := Vector3(DECK_X, _current_deck_y + jitter_y, DECK_Z)
		_deck_body.transform = Transform3D(d_basis, d_origin)

	if _trolley_body != null:
		var t_origin := Vector3(TROLLEY_X, TROLLEY_Y + jitter_y * 0.4, _current_trolley_z)
		_trolley_body.transform = Transform3D(Basis.IDENTITY, t_origin)

	if _ladder_group != null:
		if ladder_deployed:
			_ladder_group.transform = Transform3D(Basis.IDENTITY, Vector3(-1.32, 0.0, 0.0))
			_ladder_group.visible = true
		else:
			# 收拢至滑车顶面侧边
			_ladder_group.transform = Transform3D(Basis.from_euler(Vector3(0.0, 0.0, -PI * 0.5)), Vector3(-1.15, 0.18, 0.0))
			_ladder_group.visible = true


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态吊索导向架与管顶滑车导轨
# ==============================================================================

func _build_static_cables_and_pipe_rails() -> void:
	_static_rig = Node3D.new()
	_static_rig.name = "SuspensionCablesAndPipeRailsStatic"
	add_child(_static_rig)

	var mat_steel: StandardMaterial3D = F24Mats.black_steel_cable_and_pipe()
	var mat_tread: StandardMaterial3D = F24Mats.brushed_steel_tread()
	var mat_bronze: StandardMaterial3D = F24Mats.bronze_copper_flow_ring()
	var mat_jet: StandardMaterial3D = F24Mats.high_pressure_water_jet()

	# 吊桥中段四角垂直牵引钢索导柱（x = 1.9 / 5.1, z = 18.0 / 30.0）
	for cx in [1.9, 5.1]:
		for cz in [18.0, 30.0]:
			_add_cylinder(_static_rig, "LiftGuideCable_%d_%d" % [int(cx * 10), int(cz * 10)], 0.08, 12.0, Vector3(cx, 6.2, cz), Vector3.ZERO, mat_steel)

	# 压力管顶双轨（x = 12.0 ± 1.05, y = 8.18, z in [12..28]）
	for rx in [TROLLEY_X - 1.05, TROLLEY_X + 1.05]:
		var r_tag: String = "W" if rx < TROLLEY_X else "E"
		_add_box(_static_rig, "PenstockTrolleyRail_%s" % r_tag, Vector3(0.18, 0.22, 16.4), Vector3(rx, 8.18, 20.0), mat_tread)

	# 管壁铜质流量箍环与泄压阀射流喷口（z = 24.0）
	_add_cylinder(_static_rig, "PenstockFlowRing", 1.38, 0.55, Vector3(TROLLEY_X, 6.6, 24.0), Vector3(PI * 0.5, 0.0, 0.0), mat_bronze)
	_add_cylinder(_static_rig, "ReliefJetNozzle", 0.22, 1.4, Vector3(TROLLEY_X - 1.55, 6.4, 24.0), Vector3(0.0, 0.0, PI * 0.5), mat_jet)


# ==============================================================================
# 几何构建：2. SuspensionMidDeckBody（北侧 12×3m 刚性升降台，双侧 1.1m 纵梁连续碰撞）
# ==============================================================================

func _build_suspension_mid_deck_body() -> void:
	_deck_body = AnimatableBody3D.new()
	_deck_body.name = "SuspensionMidDeckBody"
	var init_basis := Basis.from_euler(Vector3(VARIANT_C_TILT_RAD, 0.0, deg_to_rad(-4.5))) if variant_mode == 2 else Basis.IDENTITY
	_deck_body.transform = Transform3D(init_basis, Vector3(DECK_X, _current_deck_y, DECK_Z))
	_deck_body.sync_to_physics = true
	add_child(_deck_body)

	var mat_steel: StandardMaterial3D = F24Mats.black_steel_cable_and_pipe()
	var mat_plank: StandardMaterial3D = F24Mats.grey_plank_and_pier()
	var mat_tread: StandardMaterial3D = F24Mats.brushed_steel_tread()
	var mat_stain: StandardMaterial3D = F24Mats.verdigris_alkali_stain()
	var mat_lamp: StandardMaterial3D = F24Mats.anchor_gaslamp_glow()

	# 双侧 1.1m 承重纵梁与拉丝亮钢踏沿（全程贯通，即使中央缺失木板断口仍稳固可走）
	for sx in [-0.95, 0.95]:
		var s_tag: String = "W" if sx < 0.0 else "E"
		_add_box(_deck_body, "LoadStringer_%s" % s_tag, Vector3(1.10, 0.42, DECK_LENGTH_Z), Vector3(sx, -0.21, 0.0), mat_steel)
		_add_box(_deck_body, "BrushedSteelEdge_%s" % s_tag, Vector3(0.32, 0.12, DECK_LENGTH_Z), Vector3(sx + (-0.38 if sx < 0.0 else 0.38), 0.06, 0.0), mat_tread)
		_add_box_collider(_deck_body, "StringerWalkCol_%s" % s_tag, Vector3(1.10, 0.46, DECK_LENGTH_Z), Vector3(sx, -0.21, 0.0))

	# 桥面木板（中央 z in [-1.0..+1.0] 留出局部缺失木板断口，南北两端满铺 3.0m 宽木板与碰撞盒）
	_add_box(_deck_body, "DeckPlanks_North", Vector3(DECK_WIDTH_X, 0.22, 4.8), Vector3(0.0, -0.11, -3.6), mat_plank)
	_add_box(_deck_body, "DeckPlanks_South", Vector3(DECK_WIDTH_X, 0.22, 4.8), Vector3(0.0, -0.11, 3.6), mat_plank)
	_add_box_collider(_deck_body, "DeckFullCol_North", Vector3(DECK_WIDTH_X, 0.46, 4.8), Vector3(0.0, -0.21, -3.6))
	_add_box_collider(_deck_body, "DeckFullCol_South", Vector3(DECK_WIDTH_X, 0.46, 4.8), Vector3(0.0, -0.21, 3.6))

	# 局部残损木板与铜绿碱斑
	_add_box(_deck_body, "DamagedPlankStub", Vector3(0.95, 0.16, 0.52), Vector3(-0.95, -0.08, 0.35), mat_plank)
	_add_box(_deck_body, "DeckVerdigrisStain", Vector3(0.8, 0.06, 2.6), Vector3(0.95, 0.03, -2.5), mat_stain)

	# 护网与扶手：西侧连续封闭；东侧（+X 朝向压力管）中央留 1.4m 跨管检修缺口（z in [-0.7..+0.7] 敞开）
	_add_box(_deck_body, "GuardRail_W_Top", Vector3(0.12, 0.12, DECK_LENGTH_Z), Vector3(-1.46, 1.08, 0.0), mat_steel)
	_add_box(_deck_body, "GuardRail_E_North", Vector3(0.12, 0.12, 5.3), Vector3(1.46, 1.08, -3.35), mat_steel)
	_add_box(_deck_body, "GuardRail_E_South", Vector3(0.12, 0.12, 5.3), Vector3(1.46, 1.08, 3.35), mat_steel)
	for pz in [-5.8, -3.2, -0.75, 0.75, 3.2, 5.8]:
		_add_box(_deck_body, "RailPost_W_%d" % int(pz * 10), Vector3(0.12, 1.08, 0.12), Vector3(-1.46, 0.54, pz), mat_steel)
		_add_box(_deck_body, "RailPost_E_%d" % int(pz * 10), Vector3(0.12, 1.08, 0.12), Vector3(1.46, 0.54, pz), mat_steel)

	# 四角吊耳与端头锚灯
	for az in [-5.7, 5.7]:
		var a_tag: String = "N" if az < 0.0 else "S"
		_add_box(_deck_body, "DeckEndLantern_%s" % a_tag, Vector3(0.28, 0.36, 0.28), Vector3(-1.46, 1.42, az), mat_lamp)


# ==============================================================================
# 几何构建：3. PenstockTrolleyBody（南侧压力管顶 2.6×3.6m 气动滑车 + 可放垂直梯）
# ==============================================================================

func _build_penstock_trolley_body() -> void:
	_trolley_body = AnimatableBody3D.new()
	_trolley_body.name = "PenstockTrolleyBody"
	_trolley_body.transform = Transform3D(Basis.IDENTITY, Vector3(TROLLEY_X, TROLLEY_Y, _current_trolley_z))
	_trolley_body.sync_to_physics = true
	add_child(_trolley_body)

	var mat_steel: StandardMaterial3D = F24Mats.black_steel_cable_and_pipe()
	var mat_tread: StandardMaterial3D = F24Mats.brushed_steel_tread()
	var mat_brass: StandardMaterial3D = F24Mats.brass_relief_valve()
	var mat_bronze: StandardMaterial3D = F24Mats.bronze_copper_flow_ring()
	var mat_lamp: StandardMaterial3D = F24Mats.anchor_gaslamp_glow()

	# 平顶加宽可站立滑车顶台（2.6 × 0.30 × 3.6m，宽度 >= 1.20m）
	_add_box(_trolley_body, "TrolleyChassis", Vector3(TROLLEY_WIDTH_X, 0.34, TROLLEY_LENGTH_Z), Vector3(0.0, -0.17, 0.0), mat_steel)
	_add_box(_trolley_body, "TrolleyWalkDeck", Vector3(TROLLEY_WIDTH_X - 0.16, 0.12, TROLLEY_LENGTH_Z - 0.16), Vector3(0.0, 0.06, 0.0), mat_tread)
	_add_box_collider(_trolley_body, "TrolleyFlatTopCol", Vector3(TROLLEY_WIDTH_X, 0.42, TROLLEY_LENGTH_Z), Vector3(0.0, -0.15, 0.0))

	# 4 个管顶凹槽滑轮
	for wx in [-1.05, 1.05]:
		for wz in [-1.35, 1.35]:
			_add_cylinder(_trolley_body, "TrolleyWheel_%d_%d" % [int(wx * 10), int(wz * 10)], 0.24, 0.20, Vector3(wx, -0.40, wz), Vector3(0.0, 0.0, PI * 0.5), mat_tread)

	# 气动蓄压罐、黄铜操作阀与铜环指示灯
	_add_cylinder(_trolley_body, "PneumaticTank", 0.34, 1.8, Vector3(0.75, 0.46, 0.0), Vector3(PI * 0.5, 0.0, 0.0), mat_bronze)
	_add_cylinder(_trolley_body, "BrassControlValveStem", 0.10, 1.05, Vector3(0.75, 0.95, 0.95), Vector3.ZERO, mat_brass)
	_add_cylinder(_trolley_body, "BrassControlWheel", 0.32, 0.08, Vector3(0.75, 1.48, 0.95), Vector3.ZERO, mat_brass)
	_add_box(_trolley_body, "TrolleyBeaconLamp", Vector3(0.30, 0.38, 0.30), Vector3(0.75, 1.15, -1.35), mat_lamp)

	# 可放垂直检修梯（由 OpticPulse 解锁下放，通向下层悬索）
	_ladder_group = Node3D.new()
	_ladder_group.name = "InspectionLadderGroup"
	_trolley_body.add_child(_ladder_group)

	for lz in [-0.34, 0.34]:
		var l_tag: String = "N" if lz < 0.0 else "S"
		_add_box(_ladder_group, "LadderRail_%s" % l_tag, Vector3(0.08, 4.6, 0.08), Vector3(0.0, -2.3, lz), mat_brass)
	for step_i in range(11):
		var sy: float = -0.35 - float(step_i) * 0.40
		_add_cylinder(_ladder_group, "LadderRung_%d" % step_i, 0.032, 0.68, Vector3(0.0, sy, 0.0), Vector3(PI * 0.5, 0.0, 0.0), mat_tread)


# ==============================================================================
# 几何构建：4. 双安全/捕获槽 Area3D（SafetyPocket_GorgeFallCatch + SafetyPocket_ValveBlastZone）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_GorgeFallCatch：峡谷下方坠落捕获区
	_pocket_fall_catch = Area3D.new()
	_pocket_fall_catch.name = "SafetyPocket_GorgeFallCatch"
	_pocket_fall_catch.monitoring = true
	_pocket_fall_catch.monitorable = false
	_pocket_fall_catch.position = Vector3(8.0, -6.5, 24.0)
	add_child(_pocket_fall_catch)

	var c_shape := BoxShape3D.new()
	c_shape.size = Vector3(16.0, 2.8, 44.0)
	var c_col := CollisionShape3D.new()
	c_col.name = "GorgeFallCatchShape"
	c_col.shape = c_shape
	_pocket_fall_catch.add_child(c_col)

	_pocket_fall_catch.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_ValveBlastZone：压力管泄压阀高压射流安全区
	_pocket_valve_blast = Area3D.new()
	_pocket_valve_blast.name = "SafetyPocket_ValveBlastZone"
	_pocket_valve_blast.monitoring = true
	_pocket_valve_blast.monitorable = false
	_pocket_valve_blast.position = Vector3(TROLLEY_X - 1.5, 6.2, 24.0)
	add_child(_pocket_valve_blast)

	var v_shape := BoxShape3D.new()
	v_shape.size = Vector3(4.8, 4.0, 6.0)
	var v_col := CollisionShape3D.new()
	v_col.name = "ValveBlastZoneShape"
	v_col.shape = v_shape
	_pocket_valve_blast.add_child(v_col)

	_pocket_valve_blast.body_entered.connect(_on_safety_pocket_body_entered)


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
