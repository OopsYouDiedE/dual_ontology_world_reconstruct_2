@tool
class_name F28SteppedLockGatesAndWavefrontComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F28 · 五级阶梯船闸（S05-09，20×20×48m）6 组人字闸门联动天桥与五级水位波前复合体。
## 统一坐标系：X in [0..20m], Y in [-4..+16m], Z in [0..48m]（5 级闸室 Z=4..44，每级 8m，高程北 y=8 阶梯降至南 y=0）。
## 严格遵守两项铁律：
## 1) AnimatableBody3D(sync_to_physics=true) 每次更新采用单次原子赋值 body.transform = Transform3D(basis, pos)；
## 2) 水面拆分为 5 级独立 6×8m 网格（单块 AABB <= 10m），全部动态与水体网格强制 SHADOW_CASTING_SETTING_OFF。

const F28Mats = preload("res://levels/liminal_64/batch_04/f28/F28Materials.gd")

const CANAL_CENTER_X: float = 10.0
const GATE_Z_POS: Array[float] = [4.0, 12.0, 20.0, 28.0, 36.0, 44.0]
const GATE_Y_POS: Array[float] = [8.0, 8.0, 6.0, 4.0, 2.0, 0.0]

const WAVEFRONT_Z: Array[float] = [8.0, 16.0, 24.0, 32.0, 40.0]    # LK0-LK4 驳船波前 Z
const CHAMBER_BASE_Y: Array[float] = [8.0, 6.0, 4.0, 2.0, 0.0]     # 5 级闸室阶梯基准标高

const BRIDGE_X_SLOTS: Array[float] = [0.0, 4.0]                    # 0=闭合通东西, 1=步进平移 4m 开航道
const DRAINED_WATER_Y: float = -2.8

const TELEGRAPH_DURATION: float = 0.55
const STEP_TRANSIT_DURATION: float = 2.2
const DWELL_LOCK_DURATION: float = 2.4

enum LockPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal lock_phase_changed(phase: String, wavefront_slot: int, water_tier: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_Canonical", "B_WavefrontLK4BottomFlush", "C_BrokenMiterBeam34") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 1) var bridge_open: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 1)
		if bridge_open == clamped:
			return
		bridge_open = clamped
		_current_bridge_x = BRIDGE_X_SLOTS[bridge_open]
		_target_bridge_x = _current_bridge_x
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 4) var wavefront_slot: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 4)
		if wavefront_slot == clamped:
			return
		wavefront_slot = clamped
		_current_barge_z = WAVEFRONT_Z[wavefront_slot]
		_target_barge_z = _current_barge_z
		_current_barge_y = _compute_barge_y(wavefront_slot, water_tier)
		_target_barge_y = _current_barge_y
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var water_tier: int = 2:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if water_tier == clamped:
			return
		water_tier = clamped
		_current_water_blend = float(water_tier)
		_target_water_blend = _current_water_blend
		_current_barge_y = _compute_barge_y(wavefront_slot, water_tier)
		_target_barge_y = _current_barge_y
		if Engine.is_editor_hint():
			mesh_changed()

var _gate_bridge_body: AnimatableBody3D = null
var _wavefront_body: AnimatableBody3D = null
var _pocket_miter: Area3D = null
var _pocket_still: Area3D = null
var _chamber_water_meshes: Array[MeshInstance3D] = []
var _green_beacons: Array[MeshInstance3D] = []
var _red_beacons: Array[MeshInstance3D] = []

var _phase: int = LockPhase.LOCKED
var _phase_timer: float = 0.0
var _clk_locked: bool = false

var _start_bridge_x: float = 0.0
var _target_bridge_x: float = 0.0
var _current_bridge_x: float = 0.0
var _target_bridge_open: int = 0

var _start_barge_z: float = 8.0
var _target_barge_z: float = 8.0
var _current_barge_z: float = 8.0
var _target_wavefront_slot: int = 0

var _start_barge_y: float = 8.0
var _target_barge_y: float = 8.0
var _current_barge_y: float = 8.0

var _start_water_blend: float = 2.0
var _target_water_blend: float = 2.0
var _current_water_blend: float = 2.0
var _target_water_tier: int = 2

var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("ab_lock_gate_bridge"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f28_stepped_lock_gates_wavefront", variant_mode, bridge_open, wavefront_slot, water_tier]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(4.0, 3.0),
		Vector2(18.0, 3.0),
		Vector2(18.0, 45.0),
		Vector2(4.0, 45.0),
	])


func plan_kind() -> String:
	return "dynamic_stepped_lock_gates_and_wavefront"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_gate_bridge_body = null
	_wavefront_body = null
	_pocket_miter = null
	_pocket_still = null
	_chamber_water_meshes.clear()
	_green_beacons.clear()
	_red_beacons.clear()

	_sync_state_from_exports()

	_build_lock_gate_bridge_body()
	_build_wavefront_water_and_barge_body()
	_build_safety_pockets()

	_apply_transforms()


func _compute_chamber_water_y(chamber_idx: int, w_blend: float) -> float:
	var base_y: float = CHAMBER_BASE_Y[clampi(chamber_idx, 0, 4)]
	if w_blend <= 0.05:
		return DRAINED_WATER_Y
	var fill_offset: float = lerpf(-1.6, 0.35, clampf(w_blend / 3.0, 0.0, 1.0))
	return lerpf(DRAINED_WATER_Y, base_y + fill_offset, clampf(w_blend, 0.0, 1.0))


func _compute_barge_y(slot_idx: int, w_tier: int) -> float:
	return _compute_chamber_water_y(slot_idx, float(w_tier)) + 0.35


func _sync_state_from_exports() -> void:
	var init_open: int = bridge_open
	var init_wf: int = wavefront_slot
	var init_water: int = water_tier
	if variant_mode == 1 and init_wf == 0 and init_open == 0:
		init_wf = 4
		init_open = 1
		init_water = 3

	_target_bridge_open = clampi(init_open, 0, 1)
	_current_bridge_x = BRIDGE_X_SLOTS[_target_bridge_open]
	_start_bridge_x = _current_bridge_x
	_target_bridge_x = _current_bridge_x

	_target_wavefront_slot = clampi(init_wf, 0, 4)
	_current_barge_z = WAVEFRONT_Z[_target_wavefront_slot]
	_start_barge_z = _current_barge_z
	_target_barge_z = _current_barge_z

	_target_water_tier = clampi(init_water, 0, 3)
	_current_water_blend = float(_target_water_tier)
	_start_water_blend = _current_water_blend
	_target_water_blend = _current_water_blend

	_current_barge_y = _compute_barge_y(_target_wavefront_slot, _target_water_tier)
	_start_barge_y = _current_barge_y
	_target_barge_y = _current_barge_y

	_phase = LockPhase.LOCKED
	_phase_timer = 0.0
	_clk_locked = false
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_gate_bridge_body = get_node_or_null("ab_lock_gate_bridge") as AnimatableBody3D
	_wavefront_body = get_node_or_null("LockWavefrontWaterBody") as AnimatableBody3D
	_pocket_miter = get_node_or_null("SafetyPocket_MiterPinch") as Area3D
	_pocket_still = get_node_or_null("SafetyPocket_StillWell") as Area3D

	_chamber_water_meshes.clear()
	if _wavefront_body != null:
		for i in range(5):
			var wm := _wavefront_body.get_node_or_null("ChamberWater_%d" % i) as MeshInstance3D
			if wm != null:
				_chamber_water_meshes.append(wm)

	_green_beacons.clear()
	_red_beacons.clear()
	if _gate_bridge_body != null:
		for i in range(6):
			var gb := _gate_bridge_body.get_node_or_null("GateBeaconGreen_%d" % i) as MeshInstance3D
			var rb := _gate_bridge_body.get_node_or_null("GateBeaconRed_%d" % i) as MeshInstance3D
			if gb != null:
				_green_beacons.append(gb)
			if rb != null:
				_red_beacons.append(rb)

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_miter, _pocket_still]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 四总线公开接口
# ==============================================================================

func apply_water_bus(tier: int) -> void:
	if _gate_bridge_body == null:
		_rebind_existing_nodes()

	_clk_locked = false
	if tier >= 3:
		_begin_transition(1, wavefront_slot, 3, [])
	elif tier == 2:
		var outputs: Array[Dictionary] = [{"bus": "WaterBus", "val": "W2", "target": "F30"}]
		_begin_transition(0, wavefront_slot, 2, outputs)
	elif tier <= 0:
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W0", "target": "F30"},
			{"bus": "PressureBus", "val": "P0", "target": "F32"},
		]
		_begin_transition(0, wavefront_slot, 0, outputs)
	else:
		_begin_transition(bridge_open, wavefront_slot, 1, [])


func apply_clock_pulse(pulse: String) -> void:
	if _gate_bridge_body == null:
		_rebind_existing_nodes()

	if pulse == "CLK_LOCK":
		_clk_locked = true
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W0", "target": "F30"},
			{"bus": "PressureBus", "val": "P0", "target": "F32"},
		]
		_begin_transition(0, wavefront_slot, 0, outputs)
		return

	if pulse != "CLK_4" or _clk_locked:
		return

	var next_wf: int = mini(wavefront_slot + 1, 4)
	var outputs: Array[Dictionary] = []
	if next_wf == 4:
		outputs.append({"bus": "WaterBus", "val": "W3", "target": "F30"})
		outputs.append({"bus": "PressureBus", "val": "P2", "target": "F32"})
	_begin_transition(1, next_wf, 3, outputs)


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.55s) → STEP_TRANSIT(2.2s) → DWELL_LOCK(2.4s)
# ==============================================================================

func _begin_transition(
	target_open: int,
	target_wf: int,
	target_water: int,
	outputs: Array[Dictionary]
) -> void:
	_target_bridge_open = clampi(target_open, 0, 1)
	_target_wavefront_slot = clampi(target_wf, 0, 4)
	_target_water_tier = clampi(target_water, 0, 3)

	_start_bridge_x = _current_bridge_x
	_target_bridge_x = BRIDGE_X_SLOTS[_target_bridge_open]

	_start_barge_z = _current_barge_z
	_target_barge_z = WAVEFRONT_Z[_target_wavefront_slot]

	_start_water_blend = _current_water_blend
	_target_water_blend = float(_target_water_tier)

	_start_barge_y = _current_barge_y
	_target_barge_y = _compute_barge_y(_target_wavefront_slot, _target_water_tier)

	_pending_bus_outputs = outputs
	_set_phase(LockPhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	lock_phase_changed.emit(_phase_to_string(_phase), wavefront_slot, water_tier)


func _phase_to_string(p: int) -> String:
	match p:
		LockPhase.LOCKED:
			return "LOCKED"
		LockPhase.TELEGRAPH:
			return "TELEGRAPH"
		LockPhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		LockPhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		LockPhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(LockPhase.STEP_TRANSIT)
		LockPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_bridge_x = lerpf(_start_bridge_x, _target_bridge_x, eased)
			_current_barge_z = lerpf(_start_barge_z, _target_barge_z, eased)
			_current_barge_y = lerpf(_start_barge_y, _target_barge_y, eased)
			_current_water_blend = lerpf(_start_water_blend, _target_water_blend, eased)
			needs_apply = true
			if u >= 1.0:
				_current_bridge_x = _target_bridge_x
				_current_barge_z = _target_barge_z
				_current_barge_y = _target_barge_y
				_current_water_blend = _target_water_blend
				bridge_open = _target_bridge_open
				wavefront_slot = _target_wavefront_slot
				water_tier = _target_water_tier
				_set_phase(LockPhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		LockPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(LockPhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _gate_bridge_body == null:
		_rebind_existing_nodes()

	var jitter_x: float = 0.0
	if _phase == LockPhase.TELEGRAPH:
		jitter_x = sin(_phase_timer * 42.0) * 0.02

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _gate_bridge_body != null:
		_gate_bridge_body.transform = Transform3D(Basis.IDENTITY, Vector3(_current_bridge_x + jitter_x, 0.0, 0.0))

	if _wavefront_body != null:
		var barge_origin := Vector3(CANAL_CENTER_X, _current_barge_y, _current_barge_z)
		_wavefront_body.transform = Transform3D(Basis.IDENTITY, barge_origin)
		# 5 级独立 6×8m 闸室水面保持锚定于各自闸室世界坐标
		for i in range(mini(_chamber_water_meshes.size(), 5)):
			var wy: float = _compute_chamber_water_y(i, _current_water_blend)
			_chamber_water_meshes[i].position = Vector3(0.0, wy - _current_barge_y, WAVEFRONT_Z[i] - _current_barge_z)

	var is_open: bool = (_current_bridge_x > 1.5)
	for gb in _green_beacons:
		gb.visible = not is_open
	for rb in _red_beacons:
		rb.visible = is_open


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. ab_lock_gate_bridge（6 组 140° 人字闸门 + 1.15m 联动人行天桥）
# ==============================================================================

func _build_lock_gate_bridge_body() -> void:
	_gate_bridge_body = AnimatableBody3D.new()
	_gate_bridge_body.name = "ab_lock_gate_bridge"
	_gate_bridge_body.transform = Transform3D(Basis.IDENTITY, Vector3(_current_bridge_x, 0.0, 0.0))
	_gate_bridge_body.sync_to_physics = true
	add_child(_gate_bridge_body)

	var mat_oak: StandardMaterial3D = F28Mats.black_oak_miter_gate()
	var mat_bridge: StandardMaterial3D = F28Mats.pale_coping_and_footbridge()
	var mat_brass: StandardMaterial3D = F28Mats.brass_crank_and_plate()
	var mat_green: StandardMaterial3D = F28Mats.gate_beacon_green()
	var mat_red: StandardMaterial3D = F28Mats.gate_beacon_red()
	var mat_alkali: StandardMaterial3D = F28Mats.alkali_waterline_band()

	for i in range(GATE_Z_POS.size()):
		var gz: float = GATE_Z_POS[i]
		var gy: float = GATE_Y_POS[i]
		var broken_c: bool = (variant_mode == 2 and (i == 2 or i == 3))

		# 双扇 140° 人字门叶（左右各宽 3.4m，向北张角 ±20° 形成 140° 尖角）
		var leaf_l := _add_box(_gate_bridge_body, "MiterLeafL_%d" % i, Vector3(3.4, 3.6, 0.42), Vector3(CANAL_CENTER_X - 1.55, gy - 1.8, gz - 0.55), mat_oak)
		leaf_l.rotation = Vector3(deg_to_rad(10.0) if broken_c else 0.0, deg_to_rad(-20.0), deg_to_rad(-12.0) if broken_c else 0.0)

		var leaf_r := _add_box(_gate_bridge_body, "MiterLeafR_%d" % i, Vector3(3.4, 3.6, 0.42), Vector3(CANAL_CENTER_X + 1.55, gy - 1.8, gz - 0.55), mat_oak)
		leaf_r.rotation = Vector3(deg_to_rad(-10.0) if broken_c else 0.0, deg_to_rad(20.0), deg_to_rad(14.0) if broken_c else 0.0)

		# 门体底部水线碱斑
		_add_box(_gate_bridge_body, "GateAlkali_%d" % i, Vector3(6.2, 0.42, 0.48), Vector3(CANAL_CENTER_X, gy - 2.6, gz - 0.55), mat_alkali)

		# 顶面 1.15m 宽联动人行天桥（跨度 7.4m 贯通东西岸，配平顶实心碰撞盒）
		var fb_rot := Vector3(0.0, 0.0, deg_to_rad(11.0 if i == 2 else -11.0)) if broken_c else Vector3.ZERO
		var fb_mesh := _add_box(_gate_bridge_body, "GateFootbridge_%d" % i, Vector3(7.4, 0.24, 1.15), Vector3(CANAL_CENTER_X, gy + 0.12, gz), mat_bridge)
		fb_mesh.rotation = fb_rot
		var fb_col := _add_box_collider(_gate_bridge_body, "GateFootbridgeCol_%d" % i, Vector3(7.4, 0.28, 1.15), Vector3(CANAL_CENTER_X, gy + 0.12, gz))
		fb_col.rotation = fb_rot

		# 平衡拉梁与黄铜启闭绞盘
		_add_box(_gate_bridge_body, "BalanceBeam_%d" % i, Vector3(2.4, 0.26, 0.26), Vector3(CANAL_CENTER_X - 4.4, gy + 0.85, gz), mat_oak)
		_add_cylinder(_gate_bridge_body, "BrassCrank_%d" % i, 0.22, 0.95, Vector3(CANAL_CENTER_X - 3.6, gy + 0.55, gz + 0.52), Vector3.ZERO, mat_brass)

		# 绿闭 / 红开信号灯罩
		var gb := _add_box(_gate_bridge_body, "GateBeaconGreen_%d" % i, Vector3(0.32, 0.36, 0.32), Vector3(CANAL_CENTER_X + 3.6, gy + 1.35, gz), mat_green)
		var rb := _add_box(_gate_bridge_body, "GateBeaconRed_%d" % i, Vector3(0.32, 0.36, 0.32), Vector3(CANAL_CENTER_X + 3.6, gy + 1.35, gz), mat_red)
		_green_beacons.append(gb)
		_red_beacons.append(rb)


# ==============================================================================
# 几何构建：2. LockWavefrontWaterBody（5 级独立 6×8m 水面 + 4.2×6.0m 可站立驳船）
# ==============================================================================

func _build_wavefront_water_and_barge_body() -> void:
	_wavefront_body = AnimatableBody3D.new()
	_wavefront_body.name = "LockWavefrontWaterBody"
	_wavefront_body.transform = Transform3D(Basis.IDENTITY, Vector3(CANAL_CENTER_X, _current_barge_y, _current_barge_z))
	_wavefront_body.sync_to_physics = true
	add_child(_wavefront_body)

	var mat_water: StandardMaterial3D = F28Mats.lock_chamber_water()
	var mat_oak: StandardMaterial3D = F28Mats.black_oak_miter_gate()
	var mat_deck: StandardMaterial3D = F28Mats.granite_towpath()
	var mat_coping: StandardMaterial3D = F28Mats.pale_coping_and_footbridge()
	var mat_brass: StandardMaterial3D = F28Mats.brass_crank_and_plate()
	var mat_lamp: StandardMaterial3D = F28Mats.capstan_gaslamp_glow()

	# 铁律：5 级独立 6×8m 水面网格（单块 AABB <= 10m，全关阴影）
	for i in range(5):
		var wy: float = _compute_chamber_water_y(i, _current_water_blend)
		var wm := _add_box(
			_wavefront_body,
			"ChamberWater_%d" % i,
			Vector3(6.0, 0.16, 8.0),
			Vector3(0.0, wy - _current_barge_y, WAVEFRONT_Z[i] - _current_barge_z),
			mat_water
		)
		_chamber_water_meshes.append(wm)

	# 浮于当前波前闸室的木钢驳船（4.2×6.0m 可站立甲板，居中于 _wavefront_body 原点）
	_add_box(_wavefront_body, "BargeHull", Vector3(4.2, 0.72, 6.0), Vector3(0.0, -0.36, 0.0), mat_oak)
	_add_box(_wavefront_body, "BargeDeck", Vector3(3.8, 0.14, 5.6), Vector3(0.0, 0.07, 0.0), mat_deck)
	_add_box_collider(_wavefront_body, "BargeWalkableCol", Vector3(4.2, 0.80, 6.0), Vector3(0.0, -0.32, 0.0))

	# 船舷亮白护边、系缆桩与船艏煤气灯
	for sx in [-1.98, 1.98]:
		_add_box(_wavefront_body, "BargeGunwale_%d" % int(sx * 10), Vector3(0.22, 0.24, 6.0), Vector3(sx, 0.16, 0.0), mat_coping)
	for bz in [-2.5, 2.5]:
		_add_cylinder(_wavefront_body, "BargeBollard_%d" % int(bz * 10), 0.12, 0.42, Vector3(0.0, 0.28, bz), Vector3.ZERO, mat_brass)
	_add_box(_wavefront_body, "BargeBowLamp", Vector3(0.32, 0.38, 0.32), Vector3(0.0, 0.85, 2.75), mat_lamp)


# ==============================================================================
# 几何构建：3. 双安全槽 Area3D（SafetyPocket_MiterPinch + SafetyPocket_StillWell）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_MiterPinch：6 组人字闸门 0.5m 防夹区
	_pocket_miter = Area3D.new()
	_pocket_miter.name = "SafetyPocket_MiterPinch"
	_pocket_miter.monitoring = true
	_pocket_miter.monitorable = false
	_pocket_miter.position = Vector3(CANAL_CENTER_X, 0.0, 0.0)
	add_child(_pocket_miter)

	for i in range(GATE_Z_POS.size()):
		var m_shape := BoxShape3D.new()
		m_shape.size = Vector3(7.0, 2.8, 0.5)
		var m_col := CollisionShape3D.new()
		m_col.name = "MiterPinchShape_%d" % i
		m_col.shape = m_shape
		m_col.position = Vector3(0.0, GATE_Y_POS[i] - 0.8, GATE_Z_POS[i])
		_pocket_miter.add_child(m_col)

	_pocket_miter.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_StillWell：南端底闸消力井避险槽
	_pocket_still = Area3D.new()
	_pocket_still.name = "SafetyPocket_StillWell"
	_pocket_still.monitoring = true
	_pocket_still.monitorable = false
	_pocket_still.position = Vector3(CANAL_CENTER_X, -2.0, WAVEFRONT_Z[4])
	add_child(_pocket_still)

	var s_shape := BoxShape3D.new()
	s_shape.size = Vector3(6.4, 2.8, 7.6)
	var s_col := CollisionShape3D.new()
	s_col.name = "StillWellShape"
	s_col.shape = s_shape
	_pocket_still.add_child(s_col)

	_pocket_still.body_entered.connect(_on_safety_pocket_body_entered)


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
	mesh.radial_segments = 14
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
