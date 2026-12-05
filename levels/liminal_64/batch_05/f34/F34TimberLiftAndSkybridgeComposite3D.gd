@tool
class_name F34TimberLiftAndSkybridgeComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F34 · 地下盐矿大教堂与木构排架（S08-07，28×20×44m）4 档运盐升降台、伸缩木桁天桥与 4-Bus 状态机复合体。
## 统一坐标系：X in [0..28m], Y in [-16..+4m], Z in [0..44m]。
## 严格遵守三项铁律：
## 1) 所有 AnimatableBody3D(sync_to_physics=true) 先设初始 transform 再 add_child()，每次更新单次原子赋值 transform；
## 2) 安全袋回调严禁 String(body)，仅使用 str(body)；
## 3) apply_pressure_bus / apply_optic_pulse / apply_clock_pulse 同帧调用保留各自状态互不覆写。

const F34Mats = preload("res://levels/liminal_64/batch_05/f34/F34Materials.gd")

const TRESTLE_X: float = 10.5
const COUNTER_X: float = 17.5
const SHAFT_Z: float = 22.0
const LIFT_Y_SLOTS: Array[float] = [-12.0, -8.0, -4.0, 0.0] # S0=-12m, S1=-8m, S2=-4m, S3=0m

const SKYBRIDGE_Y: float = -4.0
const SKYBRIDGE_Z: float = 28.0
const SKYBRIDGE_RETRACT_X: float = 10.0
const SKYBRIDGE_EXTEND_X: float = 14.0

const TELEGRAPH_DURATION: float = 0.55
const STEP_TRANSIT_DURATION: float = 2.0
const DWELL_LOCK_DURATION: float = 2.4

enum TrestlePhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal trestle_phase_changed(phase: String, lift_slot: int, bridge_extended: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_CanonicalSaltCathedral", "B_OpticPressureLiftS3", "C_ClockCounterStepCLK4") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var lift_slot: int = 1:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if lift_slot == clamped:
			return
		lift_slot = clamped
		_current_lift_y = LIFT_Y_SLOTS[lift_slot]
		_target_lift_y = _current_lift_y
		if Engine.is_editor_hint():
			mesh_changed()

@export var bridge_extended: bool = false:
	set(value):
		if bridge_extended == value:
			return
		bridge_extended = value
		_current_bridge_x = SKYBRIDGE_EXTEND_X if bridge_extended else SKYBRIDGE_RETRACT_X
		_target_bridge_x = _current_bridge_x
		if Engine.is_editor_hint():
			mesh_changed()

var _trestle_body: AnimatableBody3D = null
var _skybridge_body: AnimatableBody3D = null
var _counter_body: AnimatableBody3D = null
var _pocket_shaft_bottom: Area3D = null
var _pocket_trestle_pinch: Area3D = null
var _static_guides: Node3D = null

var _phase: int = TrestlePhase.LOCKED
var _phase_timer: float = 0.0

var _start_lift_y: float = -8.0
var _target_lift_y: float = -8.0
var _current_lift_y: float = -8.0
var _target_lift_slot: int = 1

var _start_counter_y: float = -4.0
var _target_counter_y: float = -4.0
var _current_counter_y: float = -4.0

var _start_bridge_x: float = 10.0
var _target_bridge_x: float = 10.0
var _current_bridge_x: float = 10.0
var _target_bridge_extended: bool = false

# 独立四总线状态，同帧调用互不覆写
var _pressure_tier: int = 0
var _optic_unlocked: bool = false
var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("ab_timber_trestle"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f34_timber_lift_skybridge", variant_mode, lift_slot, bridge_extended]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(6.0, 18.0),
		Vector2(22.0, 18.0),
		Vector2(22.0, 32.0),
		Vector2(6.0, 32.0),
	])


func plan_kind() -> String:
	return "dynamic_timber_lift_and_skybridge"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_trestle_body = null
	_skybridge_body = null
	_counter_body = null
	_pocket_shaft_bottom = null
	_pocket_trestle_pinch = null
	_static_guides = null

	_sync_state_from_exports()

	_build_static_timber_shaft_guides()
	_build_timber_trestle_lift_body()
	_build_telescoping_skybridge_body()
	_build_counter_timber_cage_body()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_slot: int = lift_slot
	var init_ext: bool = bridge_extended
	var init_counter_y: float = LIFT_Y_SLOTS[3 - clampi(init_slot, 0, 3)]

	if variant_mode == 1 and init_slot == 1 and not init_ext:
		init_slot = 3
		init_ext = true
		init_counter_y = LIFT_Y_SLOTS[0]
		_pressure_tier = 2
		_optic_unlocked = true
	elif variant_mode == 2 and init_slot == 1 and not init_ext:
		init_slot = 2
		init_ext = false
		init_counter_y = LIFT_Y_SLOTS[0]
		_pressure_tier = 1
		_optic_unlocked = false
	else:
		_pressure_tier = 2 if (init_slot == 3 and init_ext) else 0
		_optic_unlocked = (init_slot == 3 and init_ext)

	lift_slot = clampi(init_slot, 0, 3)
	bridge_extended = init_ext

	_target_lift_slot = lift_slot
	_current_lift_y = LIFT_Y_SLOTS[_target_lift_slot]
	_start_lift_y = _current_lift_y
	_target_lift_y = _current_lift_y

	_current_counter_y = init_counter_y
	_start_counter_y = _current_counter_y
	_target_counter_y = _current_counter_y

	_target_bridge_extended = bridge_extended
	_current_bridge_x = SKYBRIDGE_EXTEND_X if bridge_extended else SKYBRIDGE_RETRACT_X
	_start_bridge_x = _current_bridge_x
	_target_bridge_x = _current_bridge_x

	_phase = TrestlePhase.LOCKED
	_phase_timer = 0.0
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_trestle_body = get_node_or_null("ab_timber_trestle") as AnimatableBody3D
	_skybridge_body = get_node_or_null("TelescopingTimberSkybridgeBody") as AnimatableBody3D
	_counter_body = get_node_or_null("CounterTimberCageBody") as AnimatableBody3D
	_pocket_shaft_bottom = get_node_or_null("SafetyPocket_ShaftBottomRefuge") as Area3D
	_pocket_trestle_pinch = get_node_or_null("SafetyPocket_TrestlePinch") as Area3D
	_static_guides = get_node_or_null("TimberShaftGuidesStatic") as Node3D

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_shaft_bottom, _pocket_trestle_pinch]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 4-Bus 公开接口（同帧调用保留各自状态互不覆写）
# ==============================================================================

func apply_pressure_bus(tier: int) -> void:
	if _trestle_body == null:
		_rebind_existing_nodes()

	_pressure_tier = tier
	if tier <= 0:
		_begin_transition(0, LIFT_Y_SLOTS[3], false, [
			{"bus": "PressureBus", "val": "P0", "target": "F35"},
		])
	elif tier >= 2 and _optic_unlocked:
		_begin_transition(3, LIFT_Y_SLOTS[0], true, [
			{"bus": "OpticPulse", "val": "OPT_S", "target": "F40"},
			{"bus": "PressureBus", "val": "P2", "target": "F35"},
		])


func apply_optic_pulse(state: String) -> void:
	if _trestle_body == null:
		_rebind_existing_nodes()

	_optic_unlocked = (state == "OPT_S" or state == "ON")
	if _optic_unlocked and _pressure_tier >= 2:
		_begin_transition(3, LIFT_Y_SLOTS[0], true, [
			{"bus": "OpticPulse", "val": "OPT_S", "target": "F40"},
			{"bus": "PressureBus", "val": "P2", "target": "F35"},
		])


func apply_clock_pulse(state: String) -> void:
	if _trestle_body == null:
		_rebind_existing_nodes()

	if state != "CLK_4":
		return
	_begin_transition(2, LIFT_Y_SLOTS[0], _target_bridge_extended, [])


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.55s) → STEP_TRANSIT(2.0s) → DWELL_LOCK(2.4s)
# ==============================================================================

func _begin_transition(
	target_slot: int,
	target_counter_y: float,
	target_ext: bool,
	outputs: Array[Dictionary]
) -> void:
	_target_lift_slot = clampi(target_slot, 0, 3)
	_start_lift_y = _current_lift_y
	_target_lift_y = LIFT_Y_SLOTS[_target_lift_slot]

	_start_counter_y = _current_counter_y
	_target_counter_y = target_counter_y

	_target_bridge_extended = target_ext
	_start_bridge_x = _current_bridge_x
	_target_bridge_x = SKYBRIDGE_EXTEND_X if _target_bridge_extended else SKYBRIDGE_RETRACT_X

	_pending_bus_outputs = outputs
	_set_phase(TrestlePhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	trestle_phase_changed.emit(_phase_to_string(_phase), lift_slot, bridge_extended)


func _phase_to_string(p: int) -> String:
	match p:
		TrestlePhase.LOCKED:
			return "LOCKED"
		TrestlePhase.TELEGRAPH:
			return "TELEGRAPH"
		TrestlePhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		TrestlePhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		TrestlePhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(TrestlePhase.STEP_TRANSIT)
		TrestlePhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_lift_y = lerpf(_start_lift_y, _target_lift_y, eased)
			_current_counter_y = lerpf(_start_counter_y, _target_counter_y, eased)
			_current_bridge_x = lerpf(_start_bridge_x, _target_bridge_x, eased)
			needs_apply = true
			if u >= 1.0:
				_current_lift_y = _target_lift_y
				_current_counter_y = _target_counter_y
				_current_bridge_x = _target_bridge_x
				lift_slot = _target_lift_slot
				bridge_extended = _target_bridge_extended
				_set_phase(TrestlePhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		TrestlePhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(TrestlePhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _trestle_body == null:
		_rebind_existing_nodes()

	var jitter_y: float = 0.0
	if _phase == TrestlePhase.TELEGRAPH:
		jitter_y = sin(_phase_timer * 42.0) * 0.022

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _trestle_body != null:
		_trestle_body.transform = Transform3D(Basis.IDENTITY, Vector3(TRESTLE_X, _current_lift_y + jitter_y, SHAFT_Z))

	if _counter_body != null:
		_counter_body.transform = Transform3D(Basis.IDENTITY, Vector3(COUNTER_X, _current_counter_y - jitter_y, SHAFT_Z))

	if _skybridge_body != null:
		_skybridge_body.transform = Transform3D(Basis.IDENTITY, Vector3(_current_bridge_x, SKYBRIDGE_Y, SKYBRIDGE_Z))


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	if body == null:
		return
	var _body_desc: String = str(body)
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态木构排架导向立柱与红铜风管
# ==============================================================================

func _build_static_timber_shaft_guides() -> void:
	_static_guides = Node3D.new()
	_static_guides.name = "TimberShaftGuidesStatic"
	add_child(_static_guides)

	var mat_spruce: StandardMaterial3D = F34Mats.brine_soaked_spruce_cribbing()
	var mat_pipe: StandardMaterial3D = F34Mats.red_copper_air_pipe()
	var mat_brass: StandardMaterial3D = F34Mats.brass_winch_and_porcelain_sign()

	for sx in [8.4, 12.6, 15.4, 19.6]:
		for sz in [SHAFT_Z - 1.1, SHAFT_Z + 1.1]:
			_add_box(_static_guides, "ShaftGuidePost_%d_%d" % [int(sx * 10), int(sz * 10)], Vector3(0.32, 18.0, 0.32), Vector3(sx, -5.5, sz), mat_spruce)

	# 顶部双天轮与红铜风管
	_add_cylinder(_static_guides, "TopWinchSheave_W", 0.56, 0.32, Vector3(TRESTLE_X, 3.2, SHAFT_Z), Vector3(0.0, 0.0, PI * 0.5), mat_brass)
	_add_cylinder(_static_guides, "TopWinchSheave_E", 0.56, 0.32, Vector3(COUNTER_X, 3.2, SHAFT_Z), Vector3(0.0, 0.0, PI * 0.5), mat_brass)
	_add_cylinder(_static_guides, "RedCopperAirMain", 0.14, 18.0, Vector3(14.0, -5.5, SHAFT_Z - 1.4), Vector3.ZERO, mat_pipe)


# ==============================================================================
# 几何构建：2. ab_timber_trestle（重木排架内嵌 4 档运盐升降台，宽 1.20m 平顶 BoxShape3D）
# ==============================================================================

func _build_timber_trestle_lift_body() -> void:
	_trestle_body = AnimatableBody3D.new()
	_trestle_body.name = "ab_timber_trestle"
	_trestle_body.transform = Transform3D(Basis.IDENTITY, Vector3(TRESTLE_X, _current_lift_y, SHAFT_Z))
	_trestle_body.sync_to_physics = true
	add_child(_trestle_body)

	var mat_spruce: StandardMaterial3D = F34Mats.brine_soaked_spruce_cribbing()
	var mat_salt_edge: StandardMaterial3D = F34Mats.pure_white_salt_crust_edge()
	var mat_brass: StandardMaterial3D = F34Mats.brass_winch_and_porcelain_sign()
	var mat_crystal: StandardMaterial3D = F34Mats.salt_crystal_chandelier_glass()
	var mat_lamp: StandardMaterial3D = F34Mats.warm_mine_lamp_glass()

	# 3.6 × 0.48 × 1.20m 平顶实心运盐升降台与 BoxShape3D 碰撞盒（顶面齐平本地 y = 0.0）
	_add_box(_trestle_body, "SaltLiftDeck", Vector3(3.6, 0.36, 1.20), Vector3(0.0, -0.18, 0.0), mat_spruce)
	_add_box_collider(_trestle_body, "SaltLiftFlatTopCol", Vector3(3.6, 0.48, 1.20), Vector3(0.0, -0.24, 0.0))

	# 纯白盐壳导视跳边、木构笼框与黄铜绞盘标牌
	for sz in [-0.54, 0.54]:
		_add_box(_trestle_body, "SaltCrustCurb_%d" % int(sz * 100), Vector3(3.6, 0.12, 0.14), Vector3(0.0, 0.06, sz), mat_salt_edge)
	for cx in [-1.65, 1.65]:
		_add_box(_trestle_body, "LiftFramePost_%d" % int(cx * 10), Vector3(0.18, 2.8, 0.18), Vector3(cx, 1.4, -0.52), mat_spruce)
		_add_box(_trestle_body, "LiftFramePostS_%d" % int(cx * 10), Vector3(0.18, 2.8, 0.18), Vector3(cx, 1.4, 0.52), mat_spruce)
	_add_box(_trestle_body, "LiftTopCrossbeam", Vector3(3.7, 0.28, 1.22), Vector3(0.0, 2.85, 0.0), mat_spruce)
	_add_cylinder(_trestle_body, "BrassWinchDrum", 0.26, 0.85, Vector3(0.0, 3.15, 0.0), Vector3(0.0, 0.0, PI * 0.5), mat_brass)
	_add_box(_trestle_body, "SaltCrystalLantern", Vector3(0.32, 0.44, 0.32), Vector3(0.0, 2.48, 0.0), mat_crystal)
	_add_box(_trestle_body, "WarmMineLamp", Vector3(0.24, 0.30, 0.24), Vector3(1.65, 2.25, -0.52), mat_lamp)


# ==============================================================================
# 几何构建：3. TelescopingTimberSkybridgeBody（中殿伸缩木桁天桥，Y=-4.0m, Z=28.0m）
# ==============================================================================

func _build_telescoping_skybridge_body() -> void:
	_skybridge_body = AnimatableBody3D.new()
	_skybridge_body.name = "TelescopingTimberSkybridgeBody"
	_skybridge_body.transform = Transform3D(Basis.IDENTITY, Vector3(_current_bridge_x, SKYBRIDGE_Y, SKYBRIDGE_Z))
	_skybridge_body.sync_to_physics = true
	add_child(_skybridge_body)

	var mat_spruce: StandardMaterial3D = F34Mats.brine_soaked_spruce_cribbing()
	var mat_salt_edge: StandardMaterial3D = F34Mats.pure_white_salt_crust_edge()
	var mat_brass: StandardMaterial3D = F34Mats.brass_winch_and_porcelain_sign()
	var mat_lamp: StandardMaterial3D = F34Mats.warm_mine_lamp_glass()

	_add_box(_skybridge_body, "SkybridgeDeck", Vector3(8.0, 0.28, 1.40), Vector3(0.0, -0.14, 0.0), mat_spruce)
	_add_box_collider(_skybridge_body, "SkybridgeWalkCol", Vector3(8.0, 0.36, 1.40), Vector3(0.0, -0.18, 0.0))

	for sz in [-0.62, 0.62]:
		var s_tag: String = "N" if sz < 0.0 else "S"
		_add_box(_skybridge_body, "SkybridgeCurb_%s" % s_tag, Vector3(8.0, 0.12, 0.16), Vector3(0.0, 0.06, sz), mat_salt_edge)
		_add_box(_skybridge_body, "SkybridgeRail_%s" % s_tag, Vector3(8.0, 0.10, 0.10), Vector3(0.0, 1.04, sz), mat_spruce)
		for px in [-3.6, -1.8, 0.0, 1.8, 3.6]:
			_add_box(_skybridge_body, "SkybridgePost_%s_%d" % [s_tag, int(px * 10)], Vector3(0.10, 0.98, 0.10), Vector3(px, 0.52, sz), mat_spruce)

	_add_cylinder(_skybridge_body, "SkybridgeLockPin", 0.10, 0.45, Vector3(3.8, 0.16, 0.0), Vector3.ZERO, mat_brass)
	_add_box(_skybridge_body, "SkybridgeEndLamp", Vector3(0.28, 0.36, 0.28), Vector3(3.7, 1.34, -0.62), mat_lamp)


# ==============================================================================
# 几何构建：4. CounterTimberCageBody（东侧对位吊笼，X=17.5m, Z=22.0m）
# ==============================================================================

func _build_counter_timber_cage_body() -> void:
	_counter_body = AnimatableBody3D.new()
	_counter_body.name = "CounterTimberCageBody"
	_counter_body.transform = Transform3D(Basis.IDENTITY, Vector3(COUNTER_X, _current_counter_y, SHAFT_Z))
	_counter_body.sync_to_physics = true
	add_child(_counter_body)

	var mat_spruce: StandardMaterial3D = F34Mats.brine_soaked_spruce_cribbing()
	var mat_salt_edge: StandardMaterial3D = F34Mats.pure_white_salt_crust_edge()
	var mat_brass: StandardMaterial3D = F34Mats.brass_winch_and_porcelain_sign()

	_add_box(_counter_body, "CounterCageDeck", Vector3(3.2, 0.38, 1.80), Vector3(0.0, -0.19, 0.0), mat_spruce)
	_add_box_collider(_counter_body, "CounterCageWalkCol", Vector3(3.2, 0.48, 1.80), Vector3(0.0, -0.24, 0.0))
	for sz in [-0.82, 0.82]:
		_add_box(_counter_body, "CounterSaltEdge_%d" % int(sz * 100), Vector3(3.2, 0.12, 0.14), Vector3(0.0, 0.06, sz), mat_salt_edge)
	_add_box(_counter_body, "CounterTopBar", Vector3(3.3, 0.24, 1.60), Vector3(0.0, 2.65, 0.0), mat_spruce)
	_add_box(_counter_body, "CounterPorcelainSign", Vector3(1.2, 0.55, 0.10), Vector3(0.0, 2.65, -0.84), mat_brass)


# ==============================================================================
# 几何构建：5. 双安全袋 Area3D（SafetyPocket_ShaftBottomRefuge + SafetyPocket_TrestlePinch）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_ShaftBottomRefuge：井底 2.2m 避险槽
	_pocket_shaft_bottom = Area3D.new()
	_pocket_shaft_bottom.name = "SafetyPocket_ShaftBottomRefuge"
	_pocket_shaft_bottom.monitoring = true
	_pocket_shaft_bottom.monitorable = false
	_pocket_shaft_bottom.position = Vector3(14.0, -14.8, SHAFT_Z)
	add_child(_pocket_shaft_bottom)

	var s_shape := BoxShape3D.new()
	s_shape.size = Vector3(11.0, 2.2, 4.0)
	var s_col := CollisionShape3D.new()
	s_col.name = "ShaftBottomRefugeShape"
	s_col.shape = s_shape
	_pocket_shaft_bottom.add_child(s_col)

	_pocket_shaft_bottom.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_TrestlePinch：排架升降井与伸缩天桥防夹区
	_pocket_trestle_pinch = Area3D.new()
	_pocket_trestle_pinch.name = "SafetyPocket_TrestlePinch"
	_pocket_trestle_pinch.monitoring = true
	_pocket_trestle_pinch.monitorable = false
	_pocket_trestle_pinch.position = Vector3(12.0, SKYBRIDGE_Y, 25.0)
	add_child(_pocket_trestle_pinch)

	var p_shape := BoxShape3D.new()
	p_shape.size = Vector3(6.0, 4.0, 2.4)
	var p_col := CollisionShape3D.new()
	p_col.name = "TrestlePinchShape"
	p_col.shape = p_shape
	_pocket_trestle_pinch.add_child(p_col)

	_pocket_trestle_pinch.body_entered.connect(_on_safety_pocket_body_entered)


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
