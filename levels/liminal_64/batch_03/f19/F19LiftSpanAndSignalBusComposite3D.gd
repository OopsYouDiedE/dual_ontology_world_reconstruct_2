@tool
class_name F19LiftSpanAndSignalBusComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F19 · 双层抛物线铁拱桥（S01-06，48×24×16m）核心动态下层中跨垂直升降段、信号门与四总线复合体。
## 坐标系：中跨 x in [18..30]（中心 x=24.0, z=8.0），E0=0.0m, E1=+4.0m, E2=+8.0m。
## 所有动态可站立机构均使用 AnimatableBody3D(sync_to_physics=true)，零占位几何，全用 F19Materials。

const F19Mats = preload("res://levels/liminal_64/batch_03/f19/F19Materials.gd")

const MID_SPAN_CENTER_X: float = 24.0
const MID_SPAN_CENTER_Z: float = 8.0
const DECK_LENGTH_X: float = 12.0
const DECK_WIDTH_Z: float = 10.0
const DECK_THICKNESS_Y: float = 0.8

const GATE_POS_X: float = 18.0
const GATE_CLOSED_Y: float = 0.0
const GATE_OPEN_Y: float = 3.0
const GATE_TRANSIT_DURATION: float = 0.65

const SLOT_HEIGHTS: Array[float] = [0.0, 4.0, 8.0]

const TELEGRAPH_DURATION: float = 0.55
const STEP_TRANSIT_DURATION: float = 2.4
const DWELL_LOCK_DURATION: float = 2.4

enum LiftPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal lift_phase_changed(phase: String, slot_idx: int, gate_open: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_Canonical", "B_MidSpanLiftedD2", "C_ResonanceSnappedHangers") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 2) var deck_slot: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if deck_slot == clamped:
			return
		deck_slot = clamped
		_current_deck_y = SLOT_HEIGHTS[deck_slot]
		_target_deck_y = _current_deck_y
		if Engine.is_editor_hint():
			mesh_changed()

@export var signal_gate_open: bool = true:
	set(value):
		if signal_gate_open == value:
			return
		signal_gate_open = value
		_target_gate_y = GATE_OPEN_Y if signal_gate_open else GATE_CLOSED_Y
		_current_gate_y = _target_gate_y
		if Engine.is_editor_hint():
			mesh_changed()

var _lift_body: AnimatableBody3D = null
var _gate_body: AnimatableBody3D = null
var _safety_pocket: Area3D = null
var _static_rig: Node3D = null
var _telegraph_lamps: Array[MeshInstance3D] = []

var _phase: int = LiftPhase.LOCKED
var _phase_timer: float = 0.0
var _start_deck_y: float = 0.0
var _target_deck_y: float = 0.0
var _current_deck_y: float = 0.0
var _target_slot: int = 0

var _current_gate_y: float = GATE_OPEN_Y
var _target_gate_y: float = GATE_OPEN_Y
var _gate_animating: bool = false
var _gate_start_y: float = GATE_OPEN_Y
var _gate_timer: float = 0.0

var _pending_d2_bus: bool = false
var _pending_d0_bus: bool = false


func _ready() -> void:
	if has_node("MidSpanLiftDeckBody"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f19_lift_span", variant_mode, deck_slot, signal_gate_open]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(18.0, 3.0),
		Vector2(30.0, 3.0),
		Vector2(30.0, 13.0),
		Vector2(18.0, 13.0),
	])


func plan_kind() -> String:
	return "dynamic_lift_bridge"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_lift_body = null
	_gate_body = null
	_safety_pocket = null
	_static_rig = null
	_telegraph_lamps.clear()

	_sync_state_from_exports()

	_build_static_tower_rig()
	_build_mid_span_lift_deck()
	_build_tower_signal_gate()
	_build_safety_pocket()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_slot: int = deck_slot
	if variant_mode == 1 and init_slot == 0:
		init_slot = 2
	_target_slot = init_slot
	_current_deck_y = SLOT_HEIGHTS[init_slot]
	_start_deck_y = _current_deck_y
	_target_deck_y = _current_deck_y
	_phase = LiftPhase.LOCKED
	_phase_timer = 0.0
	_pending_d2_bus = false
	_pending_d0_bus = false

	_target_gate_y = GATE_OPEN_Y if signal_gate_open else GATE_CLOSED_Y
	_current_gate_y = _target_gate_y
	_gate_start_y = _current_gate_y
	_gate_animating = false
	_gate_timer = 0.0


func _rebind_existing_nodes() -> void:
	_lift_body = get_node_or_null("MidSpanLiftDeckBody") as AnimatableBody3D
	_gate_body = get_node_or_null("TowerSignalGateBody") as AnimatableBody3D
	_safety_pocket = get_node_or_null("SafetyPocket_LiftSpan") as Area3D
	_static_rig = get_node_or_null("LiftTowerRigStatic") as Node3D

	_telegraph_lamps.clear()
	if _lift_body != null:
		for lamp_name in ["DeckLamp_NW", "DeckLamp_SE"]:
			var lamp := _lift_body.get_node_or_null(lamp_name) as MeshInstance3D
			if lamp != null:
				_telegraph_lamps.append(lamp)

	if _safety_pocket != null:
		var cb := Callable(self, "_on_safety_pocket_body_entered")
		if not _safety_pocket.body_entered.is_connected(cb):
			_safety_pocket.body_entered.connect(cb)


# ==============================================================================
# 四总线公开接口
# ==============================================================================

func apply_pressure_bus(tier: int) -> void:
	if _lift_body == null:
		_rebind_existing_nodes()

	if tier >= 2:
		if _phase != LiftPhase.LOCKED:
			return
		var next_slot: int = mini(deck_slot + 1, 2)
		if next_slot == deck_slot:
			if deck_slot == 2:
				bus_output_emitted.emit("PressureBus", "P2", "F20")
				bus_output_emitted.emit("ClockPulse", "CLK_4", "F20")
			return
		_begin_deck_transition(next_slot, next_slot == 2, false)
	elif tier <= 0:
		if deck_slot == 0 and _phase == LiftPhase.LOCKED:
			bus_output_emitted.emit("PressureBus", "P1", "F07")
			return
		_begin_deck_transition(0, false, true)


func apply_clock_pulse(pulse: String) -> void:
	if _gate_body == null:
		_rebind_existing_nodes()

	if pulse != "CLK_1":
		return

	signal_gate_open = not signal_gate_open
	_gate_start_y = _current_gate_y
	_target_gate_y = GATE_OPEN_Y if signal_gate_open else GATE_CLOSED_Y
	_gate_timer = 0.0
	_gate_animating = true

	lift_phase_changed.emit(_phase_to_string(_phase), deck_slot, signal_gate_open)
	bus_output_emitted.emit("ClockPulse", "CLK_4", "F20")


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.55s) → STEP_TRANSIT(2.4s) → DWELL_LOCK(2.4s)
# ==============================================================================

func _begin_deck_transition(target_slot: int, emit_d2_on_arrive: bool, emit_d0_on_arrive: bool) -> void:
	_target_slot = clampi(target_slot, 0, 2)
	_start_deck_y = _current_deck_y
	_target_deck_y = SLOT_HEIGHTS[_target_slot]
	_pending_d2_bus = emit_d2_on_arrive
	_pending_d0_bus = emit_d0_on_arrive
	_set_phase(LiftPhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	lift_phase_changed.emit(_phase_to_string(_phase), deck_slot, signal_gate_open)


func _phase_to_string(p: int) -> String:
	match p:
		LiftPhase.LOCKED:
			return "LOCKED"
		LiftPhase.TELEGRAPH:
			return "TELEGRAPH"
		LiftPhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		LiftPhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		LiftPhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(LiftPhase.STEP_TRANSIT)
		LiftPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_deck_y = lerpf(_start_deck_y, _target_deck_y, eased)
			needs_apply = true
			if u >= 1.0:
				_current_deck_y = _target_deck_y
				deck_slot = _target_slot
				_set_phase(LiftPhase.DWELL_LOCK)
				if _pending_d2_bus and deck_slot == 2:
					_pending_d2_bus = false
					bus_output_emitted.emit("PressureBus", "P2", "F20")
					bus_output_emitted.emit("ClockPulse", "CLK_4", "F20")
				if _pending_d0_bus and deck_slot == 0:
					_pending_d0_bus = false
					bus_output_emitted.emit("PressureBus", "P1", "F07")
		LiftPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(LiftPhase.LOCKED)
				needs_apply = true

	if _gate_animating:
		_gate_timer += delta
		var gu: float = clampf(_gate_timer / GATE_TRANSIT_DURATION, 0.0, 1.0)
		var geased: float = gu * gu * (3.0 - 2.0 * gu)
		_current_gate_y = lerpf(_gate_start_y, _target_gate_y, geased)
		needs_apply = true
		if gu >= 1.0:
			_current_gate_y = _target_gate_y
			_gate_animating = false

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _lift_body == null:
		_rebind_existing_nodes()

	if _lift_body != null:
		var jitter_y: float = 0.0
		if _phase == LiftPhase.TELEGRAPH:
			jitter_y = sin(_phase_timer * 42.0) * 0.025
		var target_pos := Vector3(MID_SPAN_CENTER_X, _current_deck_y + jitter_y, MID_SPAN_CENTER_Z)
		var target_basis := Basis.IDENTITY
		if variant_mode == 2:
			# 变体 C：中央吊杆崩断导致桥面轻度不对称倾斜破口
			target_basis = Basis.from_euler(Vector3(deg_to_rad(3.2), 0.0, deg_to_rad(-2.4)))
		_lift_body.transform = Transform3D(target_basis, target_pos)

	if _gate_body != null:
		_gate_body.position = Vector3(GATE_POS_X, _current_gate_y, MID_SPAN_CENTER_Z)


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态导向立柱、顶部 D2 触顶阀与变体 C 崩断吊杆残段
# ==============================================================================

func _build_static_tower_rig() -> void:
	_static_rig = Node3D.new()
	_static_rig.name = "LiftTowerRigStatic"
	add_child(_static_rig)

	var mat_iron: StandardMaterial3D = F19Mats.dark_wrought_iron()
	var mat_brass: StandardMaterial3D = F19Mats.brass_signal_gate()
	var mat_chain: StandardMaterial3D = F19Mats.cast_steel_comb_joint()
	var mat_rust: StandardMaterial3D = F19Mats.rust_drip_stain()

	# 四角配重拉链导向立柱（x = 18.0 / 30.0, z = 2.7 / 13.3）
	var corner_xs: Array[float] = [18.0, 30.0]
	var corner_zs: Array[float] = [2.7, 13.3]
	var idx: int = 0
	for cx in corner_xs:
		for cz in corner_zs:
			idx += 1
			_add_box(
				_static_rig,
				"GuideColumn_%d" % idx,
				Vector3(0.45, 13.0, 0.45),
				Vector3(cx, 5.5, cz),
				mat_iron
			)
			# 顶部导向滑轮鼓
			_add_cylinder(
				_static_rig,
				"TopSheave_%d" % idx,
				0.48,
				0.32,
				Vector3(cx, 12.1, cz),
				Vector3(0.0, 0.0, PI * 0.5),
				mat_chain
			)
			# 垂直垂挂配重铁链
			_add_cylinder(
				_static_rig,
				"CounterweightChain_%d" % idx,
				0.075,
				12.0,
				Vector3(cx, 6.0, cz + (0.38 if cz > MID_SPAN_CENTER_Z else -0.38)),
				Vector3.ZERO,
				mat_chain
			)
			# 铁锈暗渍顺腹杆下垂
			_add_box(
				_static_rig,
				"RustDrip_%d" % idx,
				Vector3(0.18, 2.2, 0.06),
				Vector3(cx, 2.6, cz + (0.24 if cz < MID_SPAN_CENTER_Z else -0.24)),
				mat_rust
			)

	# D2 (+8.0m) 顶部黄铜触顶阀横梁与双侧限位阀（触发 PressureBus=P2 + CLK_4 -> F20）
	for sz in [3.1, 12.9]:
		var side_tag: String = "N" if sz < MID_SPAN_CENTER_Z else "S"
		_add_box(
			_static_rig,
			"D2ValveBeam_%s" % side_tag,
			Vector3(12.4, 0.34, 0.34),
			Vector3(MID_SPAN_CENTER_X, 9.2, sz),
			mat_iron
		)
		_add_cylinder(
			_static_rig,
			"D2TopLimitValve_%s" % side_tag,
			0.26,
			0.75,
			Vector3(MID_SPAN_CENTER_X, 8.75, sz),
			Vector3.ZERO,
			mat_brass
		)

	# 桥塔信号门顶部导向门楣（x = 18.0）
	_add_box(
		_static_rig,
		"SignalPortalHeader",
		Vector3(0.9, 0.65, 9.6),
		Vector3(GATE_POS_X, 6.8, MID_SPAN_CENTER_Z),
		mat_iron
	)
	_add_cylinder(
		_static_rig,
		"SignalClockBell",
		0.42,
		0.55,
		Vector3(GATE_POS_X, 7.45, MID_SPAN_CENTER_Z),
		Vector3.ZERO,
		mat_brass
	)

	# 变体 C：中央两根崩断吊杆的上部残段（从拱腹悬垂并弯折）
	if variant_mode == 2:
		for hx in [MID_SPAN_CENTER_X - 1.8, MID_SPAN_CENTER_X + 1.8]:
			for hz in [3.1, 12.9]:
				var h_mesh := _add_cylinder(
					_static_rig,
					"SnappedUpperHanger_%d_%d" % [int(hx), int(hz)],
					0.09,
					3.4,
					Vector3(hx, 10.2, hz),
					Vector3(deg_to_rad(14.0 if hz < MID_SPAN_CENTER_Z else -14.0), 0.0, deg_to_rad(9.0 if hx < MID_SPAN_CENTER_X else -9.0)),
					mat_iron
				)
				h_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 几何构建：2. MidSpanLiftDeckBody（12×10×0.8m 可站立下层中跨垂直升降桥面）
# ==============================================================================

func _build_mid_span_lift_deck() -> void:
	_lift_body = AnimatableBody3D.new()
	_lift_body.name = "MidSpanLiftDeckBody"
	var init_basis := Basis.from_euler(Vector3(deg_to_rad(3.2), 0.0, deg_to_rad(-2.4))) if variant_mode == 2 else Basis.IDENTITY
	_lift_body.transform = Transform3D(init_basis, Vector3(MID_SPAN_CENTER_X, _current_deck_y, MID_SPAN_CENTER_Z))
	_lift_body.sync_to_physics = true
	add_child(_lift_body)

	var mat_deck: StandardMaterial3D = F19Mats.flagstone_deck()
	var mat_curb: StandardMaterial3D = F19Mats.pale_curb_steel_edge()
	var mat_iron: StandardMaterial3D = F19Mats.dark_wrought_iron()
	var mat_comb: StandardMaterial3D = F19Mats.cast_steel_comb_joint()
	var mat_brass: StandardMaterial3D = F19Mats.brass_signal_gate()
	var mat_lamp: StandardMaterial3D = F19Mats.bridge_gaslamp_glow()
	var mat_rust: StandardMaterial3D = F19Mats.rust_drip_stain()

	if variant_mode == 2:
		# 变体 C：左右两块完好石板 + 中央局部倾斜破口，保留可通行侧缘石带
		_add_box(_lift_body, "DeckSlab_West", Vector3(4.6, DECK_THICKNESS_Y, DECK_WIDTH_Z), Vector3(-3.7, -0.4, 0.0), mat_deck)
		_add_box(_lift_body, "DeckSlab_East", Vector3(4.6, DECK_THICKNESS_Y, DECK_WIDTH_Z), Vector3(3.7, -0.4, 0.0), mat_deck)
		_add_box(_lift_body, "DeckSideWalk_North", Vector3(2.8, DECK_THICKNESS_Y, 2.4), Vector3(0.0, -0.4, -3.8), mat_deck)
		_add_box(_lift_body, "DeckSideWalk_South", Vector3(2.8, DECK_THICKNESS_Y, 2.4), Vector3(0.0, -0.4, 3.8), mat_deck)
		# 中央断裂倾斜石板残片
		var broken_plate := _add_box(
			_lift_body,
			"RupturedCenterSlab",
			Vector3(2.5, 0.32, 3.2),
			Vector3(0.15, -0.58, 0.25),
			mat_deck
		)
		broken_plate.rotation = Vector3(deg_to_rad(18.0), deg_to_rad(5.0), deg_to_rad(-22.0))
		_add_box_collider(_lift_body, "DeckCol_West", Vector3(4.6, DECK_THICKNESS_Y, DECK_WIDTH_Z), Vector3(-3.7, -0.4, 0.0))
		_add_box_collider(_lift_body, "DeckCol_East", Vector3(4.6, DECK_THICKNESS_Y, DECK_WIDTH_Z), Vector3(3.7, -0.4, 0.0))
		_add_box_collider(_lift_body, "DeckCol_North", Vector3(2.8, DECK_THICKNESS_Y, 2.4), Vector3(0.0, -0.4, -3.8))
		_add_box_collider(_lift_body, "DeckCol_South", Vector3(2.8, DECK_THICKNESS_Y, 2.4), Vector3(0.0, -0.4, 3.8))
	else:
		# 完整 12×10×0.8m 石板桥面主承重板
		_add_box(
			_lift_body,
			"DeckMainSlab",
			Vector3(DECK_LENGTH_X, DECK_THICKNESS_Y, DECK_WIDTH_Z),
			Vector3(0.0, -0.4, 0.0),
			mat_deck
		)
		_add_box_collider(
			_lift_body,
			"DeckMainCollision",
			Vector3(DECK_LENGTH_X, DECK_THICKNESS_Y, DECK_WIDTH_Z),
			Vector3(0.0, -0.4, 0.0)
		)

	# 双侧磨白缘石与 32mm 倒角导视跳边（z = ±4.7m）
	for sz in [-4.7, 4.7]:
		var side_tag: String = "N" if sz < 0.0 else "S"
		_add_box(_lift_body, "PaleCurb_%s" % side_tag, Vector3(DECK_LENGTH_X, 0.18, 0.42), Vector3(0.0, 0.09, sz), mat_curb)
		# 桥栏（中央留 1.4m 拱背检修缺口：x in [-0.7..+0.7] 敞开）
		_add_box(_lift_body, "RailTop_W_%s" % side_tag, Vector3(5.3, 0.12, 0.14), Vector3(-3.35, 1.05, sz * 1.04), mat_iron)
		_add_box(_lift_body, "RailTop_E_%s" % side_tag, Vector3(5.3, 0.12, 0.14), Vector3(3.35, 1.05, sz * 1.04), mat_iron)
		for px in [-5.6, -3.2, -0.8, 0.8, 3.2, 5.6]:
			_add_box(_lift_body, "RailPost_%s_%d" % [side_tag, int(px * 10)], Vector3(0.14, 1.05, 0.14), Vector3(px, 0.52, sz * 1.04), mat_iron)
		# 边缘栏杆碰撞防止误滑落
		_add_box_collider(_lift_body, "RailCol_W_%s" % side_tag, Vector3(5.3, 1.1, 0.2), Vector3(-3.35, 0.55, sz * 1.04))
		_add_box_collider(_lift_body, "RailCol_E_%s" % side_tag, Vector3(5.3, 1.1, 0.2), Vector3(3.35, 0.55, sz * 1.04))

	# 东西两端铸钢梳齿伸缩缝
	for ex in [-5.88, 5.88]:
		var end_tag: String = "W" if ex < 0.0 else "E"
		_add_box(_lift_body, "CombExpansionJoint_%s" % end_tag, Vector3(0.28, 0.14, DECK_WIDTH_Z - 0.8), Vector3(ex, 0.02, 0.0), mat_comb)

	# 桥底铆接锻铁纵梁与横梁桁架
	for gz in [-4.5, -1.6, 1.6, 4.5]:
		_add_box(_lift_body, "UnderStringer_%d" % int(gz * 10), Vector3(DECK_LENGTH_X - 0.2, 0.42, 0.28), Vector3(0.0, -0.95, gz), mat_iron)
	for gx in [-5.4, -2.7, 0.0, 2.7, 5.4]:
		_add_box(_lift_body, "CrossGirder_%d" % int(gx * 10), Vector3(0.32, 0.46, DECK_WIDTH_Z - 0.2), Vector3(gx, -0.98, 0.0), mat_iron)

	# 四角配重拉链吊耳、黄铜锁止套筒与铁锈暗渍
	var c_idx: int = 0
	for cx in [-5.75, 5.75]:
		for cz in [-4.95, 4.95]:
			c_idx += 1
			_add_box(_lift_body, "LiftYoke_%d" % c_idx, Vector3(0.52, 0.65, 0.52), Vector3(cx, 0.15, cz), mat_comb)
			_add_cylinder(_lift_body, "BrassLockCollar_%d" % c_idx, 0.22, 0.42, Vector3(cx, 0.68, cz), Vector3.ZERO, mat_brass)
			_add_cylinder(_lift_body, "LiftPullChain_%d" % c_idx, 0.08, 3.2, Vector3(cx, 2.35, cz), Vector3.ZERO, mat_comb)
			_add_box(_lift_body, "YokeRust_%d" % c_idx, Vector3(0.28, 0.6, 0.08), Vector3(cx, -0.45, cz), mat_rust)

	# 变体 C：中央崩断吊杆下端残茬
	if variant_mode == 2:
		for hx in [-1.8, 1.8]:
			for hz in [-4.9, 4.9]:
				_add_cylinder(
					_lift_body,
					"SnappedLowerHanger_%d_%d" % [int(hx * 10), int(hz * 10)],
					0.09,
					1.35,
					Vector3(hx, 0.65, hz),
					Vector3(deg_to_rad(-24.0 if hz < 0.0 else 24.0), 0.0, deg_to_rad(-16.0 if hx < 0.0 else 16.0)),
					mat_iron
				)

	# 桥面四角对角 2500K 煤气路灯柱（同步作为 TELEGRAPH 预告指示灯）
	var lamp_coords: Array[Dictionary] = [
		{"name": "DeckLamp_NW", "pos": Vector3(-5.2, 2.35, -4.7)},
		{"name": "DeckLamp_SE", "pos": Vector3(5.2, 2.35, 4.7)},
	]
	for lc in lamp_coords:
		var p: Vector3 = lc["pos"]
		_add_cylinder(_lift_body, "%s_Post" % lc["name"], 0.08, 2.2, Vector3(p.x, 1.15, p.z), Vector3.ZERO, mat_iron)
		var bulb := _add_box(_lift_body, lc["name"], Vector3(0.32, 0.44, 0.32), p, mat_lamp)
		_telegraph_lamps.append(bulb)


# ==============================================================================
# 几何构建：3. TowerSignalGateBody（桥塔黄铜信号闸门，CLK_1 步进升降 3.0m）
# ==============================================================================

func _build_tower_signal_gate() -> void:
	_gate_body = AnimatableBody3D.new()
	_gate_body.name = "TowerSignalGateBody"
	_gate_body.sync_to_physics = true
	add_child(_gate_body)

	var mat_brass: StandardMaterial3D = F19Mats.brass_signal_gate()
	var mat_iron: StandardMaterial3D = F19Mats.dark_wrought_iron()
	var mat_comb: StandardMaterial3D = F19Mats.cast_steel_comb_joint()
	var mat_lamp: StandardMaterial3D = F19Mats.bridge_gaslamp_glow()

	# 闸门主体框架（宽 8.4m × 高 3.2m × 厚 0.48m，底边在本地 y=0.0）
	_add_box(_gate_body, "GateBottomBeam", Vector3(0.46, 0.34, 8.4), Vector3(0.0, 0.17, 0.0), mat_iron)
	_add_box(_gate_body, "GateTopBeam", Vector3(0.48, 0.42, 8.4), Vector3(0.0, 3.0, 0.0), mat_brass)
	_add_box(_gate_body, "GateMidCrossbar", Vector3(0.36, 0.24, 8.2), Vector3(0.0, 1.6, 0.0), mat_brass)

	for side_z in [-4.05, 4.05]:
		var s_tag: String = "N" if side_z < 0.0 else "S"
		_add_box(_gate_body, "GateSideStile_%s" % s_tag, Vector3(0.48, 3.2, 0.32), Vector3(0.0, 1.6, side_z), mat_iron)
		# 铸钢升降齿条
		_add_box(_gate_body, "GateRack_%s" % s_tag, Vector3(0.24, 3.4, 0.16), Vector3(0.0, 1.8, side_z * 1.06), mat_comb)

	# 垂直黄铜信号栅栏条（11 根，清晰透光剪影）
	for i in range(-5, 6):
		var bz: float = float(i) * 0.72
		_add_cylinder(_gate_body, "BrassBar_%d" % (i + 5), 0.065, 2.7, Vector3(0.0, 1.6, bz), Vector3.ZERO, mat_brass)

	# 中央黄铜信号圆盾与煤气信号灯
	_add_cylinder(_gate_body, "SignalMedallion", 0.55, 0.18, Vector3(0.0, 1.6, 0.0), Vector3(0.0, 0.0, PI * 0.5), mat_brass)
	_add_box(_gate_body, "SignalGateLantern", Vector3(0.44, 0.38, 0.44), Vector3(0.0, 3.42, 0.0), mat_lamp)

	# 闸门实体碰撞体（闭门阻挡通行，升起 3.0m 后下方净高 3.0m 畅通）
	_add_box_collider(_gate_body, "SignalGateCollision", Vector3(0.55, 3.2, 8.4), Vector3(0.0, 1.6, 0.0))


# ==============================================================================
# 几何构建：4. SafetyPocket_LiftSpan（桥下/升降口防挤压安全区 Area3D）
# ==============================================================================

func _build_safety_pocket() -> void:
	_safety_pocket = Area3D.new()
	_safety_pocket.name = "SafetyPocket_LiftSpan"
	_safety_pocket.monitoring = true
	_safety_pocket.monitorable = false
	_safety_pocket.position = Vector3(MID_SPAN_CENTER_X, -1.6, MID_SPAN_CENTER_Z)
	add_child(_safety_pocket)

	var shape := BoxShape3D.new()
	shape.size = Vector3(DECK_LENGTH_X + 1.2, 2.8, DECK_WIDTH_Z + 1.2)
	var col := CollisionShape3D.new()
	col.name = "SafetyPocketShape"
	col.shape = shape
	_safety_pocket.add_child(col)

	_safety_pocket.body_entered.connect(_on_safety_pocket_body_entered)


# ==============================================================================
# 通用网格与碰撞体辅助（全部关闭阴影以守卫 Forward+ 阴影预算）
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
