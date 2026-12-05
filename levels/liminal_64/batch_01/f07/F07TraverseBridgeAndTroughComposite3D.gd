@tool
class_name F07TraverseBridgeAndTroughComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F07 · 单跨拱棚站台与下沉轨槽 (S01-01，巴黎奥赛) — 18×4m 铸铁桁架平移渡桥、
## 浮式木驳船、轨槽液面、站台下 0.9×1.3m 避险安全槽与四总线状态机复合体。
## Local origin (0, 0, 0) maps to F07 footprint [0..32] x [-4..20] x [0..48].

const F07Mats := preload("res://levels/liminal_64/batch_01/f07/F07Materials.gd")

signal bridge_phase_changed(phase: String, slot_idx: int, flooded: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum BridgePhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const BRIDGE_SLOTS_Z: Array[float] = [16.00, 24.00, 32.00] # B0 / B1 / B2

const HALL_CENTER_X: float = 16.00
const BRIDGE_Y: float = 4.00
const BRIDGE_SPAN_X: float = 18.00
const BRIDGE_WIDTH_Z: float = 4.00

const BARGE_DRY_Y: float = -1.60
const BARGE_FLOOD_Y: float = 3.20
const WATER_DRY_Y: float = -2.20
const WATER_FLOOD_Y: float = 2.85

const TELEGRAPH_DURATION_S: float = 0.50
const STEP_DURATION_S: float = 3.40 # 8.0m / 3.4s -> v_peak = 2.94 m/s <= 3.0 m/s
const DWELL_DURATION_S: float = 2.00

@export_group("Variant State")
@export_enum("A_Canonical", "B_FloodedTroughBarge", "C_OpticLockMaintenance") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					bridge_slot = 0
					trough_flooded = true
					optic_locked_b1 = false
				elif variant_mode == 2:
					bridge_slot = 1
					trough_flooded = false
					optic_locked_b1 = true
				else:
					bridge_slot = 0
					trough_flooded = false
					optic_locked_b1 = false
				mesh_changed()

@export_range(0, 2) var bridge_slot: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if bridge_slot != clamped:
			bridge_slot = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var trough_flooded: bool = false:
	set(v):
		if trough_flooded != v:
			trough_flooded = v
			if Engine.is_editor_hint():
				mesh_changed()

@export var optic_locked_b1: bool = false:
	set(v):
		if optic_locked_b1 != v:
			optic_locked_b1 = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("Runtime Bus State")
@export_range(0, 3, 1) var pressure_tier: int = 1

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var bridge_phase: int = BridgePhase.LOCKED
var _phase_timer: float = 0.0
var _target_slot: int = 0
var _start_z: float = 16.00
var _end_z: float = 16.00
var _current_z: float = 16.00
var _current_barge_y: float = BARGE_DRY_Y
var _target_barge_y: float = BARGE_DRY_Y
var _current_water_y: float = WATER_DRY_Y
var _target_water_y: float = WATER_DRY_Y
var _emit_b2_on_finish: bool = false

var _bridge_body: AnimatableBody3D = null
var _maint_ladder: Node3D = null
var _barge_body: AnimatableBody3D = null
var _water_surface: MeshInstance3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("TraverseBridgeBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_target_slot = 1 if optic_locked_b1 else clampi(bridge_slot, 0, 2)
	bridge_slot = _target_slot
	_current_z = BRIDGE_SLOTS_Z[_target_slot]
	_current_barge_y = BARGE_FLOOD_Y if trough_flooded else BARGE_DRY_Y
	_target_barge_y = _current_barge_y
	_current_water_y = WATER_FLOOD_Y if trough_flooded else WATER_DRY_Y
	_target_water_y = _current_water_y

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, bridge_slot, trough_flooded, optic_locked_b1]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(6.0, 0.0, 8.0)),
		to_plan(Vector3(26.0, 0.0, 8.0)),
		to_plan(Vector3(26.0, 0.0, 44.0)),
		to_plan(Vector3(6.0, 0.0, 44.0)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_bridge_body = null
	_maint_ladder = null
	_barge_body = null
	_water_surface = null
	_safety_area = null

	_sync_state_from_exports()
	_build_fixed_trough_rails_and_valves()
	_build_traverse_bridge_body()
	_build_floating_barge_body()
	_build_trough_water_surface()
	_build_safety_pocket_under_platform()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_bridge_body = get_node_or_null("TraverseBridgeBody") as AnimatableBody3D
	if _bridge_body != null:
		_bridge_body.sync_to_physics = true
		_maint_ladder = _bridge_body.get_node_or_null("MaintenanceLadder") as Node3D
	_barge_body = get_node_or_null("FloatingBargeBody") as AnimatableBody3D
	if _barge_body != null:
		_barge_body.sync_to_physics = true
	_water_surface = get_node_or_null("TroughWaterSurface") as MeshInstance3D
	_safety_area = get_node_or_null("SafetyPocket_UnderPlatform") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_pocket_body_entered):
		_safety_area.body_entered.connect(_on_safety_pocket_body_entered)

# ── 公开总线触发接口 ──────────────────────────────────────────────────────────────

## 1. WaterBus 驱动：W3 满水托起浮式木驳船至 +3.2m 并发射 W1->F08；W0 排干
func apply_water_bus(tier: int) -> void:
	if tier >= 3:
		trough_flooded = true
		_target_barge_y = BARGE_FLOOD_Y
		_target_water_y = WATER_FLOOD_Y
		bridge_phase_changed.emit(PHASE_NAMES[bridge_phase], bridge_slot, trough_flooded)
		bus_output_emitted.emit("WaterBus", "W1", "F08")
	elif tier <= 0:
		trough_flooded = false
		_target_barge_y = BARGE_DRY_Y
		_target_water_y = WATER_DRY_Y
		bridge_phase_changed.emit(PHASE_NAMES[bridge_phase], bridge_slot, trough_flooded)

## 2. PressureBus 驱动：记录气压档位（>= 1 允许 CLK_1 步进）
func apply_pressure_bus(tier: int) -> void:
	pressure_tier = clampi(tier, 0, 3)

## 3. ClockPulse 驱动：pressure_tier >= 1 且未光电锁死时收到 CLK_1 步进一档；抵 B2 发射 P2->F06
func apply_clock_pulse(pulse: String) -> void:
	if pulse != "CLK_1":
		return
	if pressure_tier < 1 or optic_locked_b1:
		return
	if bridge_phase != BridgePhase.LOCKED:
		return
	var next_slot := (bridge_slot + 1) % 3
	_begin_bridge_transition(next_slot, next_slot == 2)

## 4. OpticPulse 驱动：OPT_S 光电道岔锁死于 B1 放检修扶梯并发射 P1->F08
func apply_optic_pulse(pulse: String) -> void:
	if pulse != "OPT_S":
		return
	optic_locked_b1 = true
	if bridge_slot != 1:
		_begin_bridge_transition(1, false)
	else:
		_apply_transforms()
		bridge_phase_changed.emit(PHASE_NAMES[bridge_phase], bridge_slot, trough_flooded)
	bus_output_emitted.emit("PressureBus", "P1", "F08")

func _begin_bridge_transition(desired_slot: int, emit_b2: bool) -> void:
	_target_slot = clampi(desired_slot, 0, 2)
	_emit_b2_on_finish = emit_b2
	_start_z = _current_z
	_end_z = BRIDGE_SLOTS_Z[_target_slot]
	_phase_timer = 0.0
	_set_phase(BridgePhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	bridge_phase = new_phase
	bridge_phase_changed.emit(PHASE_NAMES[bridge_phase], bridge_slot, trough_flooded)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	# 浮式木驳船与轨槽液面平滑升降
	var water_moved := false
	if not is_equal_approx(_current_barge_y, _target_barge_y):
		_current_barge_y = move_toward(_current_barge_y, _target_barge_y, 2.0 * delta)
		water_moved = true
	if not is_equal_approx(_current_water_y, _target_water_y):
		_current_water_y = move_toward(_current_water_y, _target_water_y, 2.0 * delta)
		water_moved = true
	if water_moved:
		_apply_water_and_barge()

	match bridge_phase:
		BridgePhase.LOCKED:
			pass
		BridgePhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(BridgePhase.STEP_TRANSIT)
		BridgePhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_current_z = lerpf(_start_z, _end_z, s)
			_apply_bridge_transform()
			if u >= 1.0:
				bridge_slot = _target_slot
				_current_z = _end_z
				_apply_bridge_transform()
				if _emit_b2_on_finish and bridge_slot == 2:
					_emit_b2_on_finish = false
					bus_output_emitted.emit("PressureBus", "P2", "F06")
				_phase_timer = 0.0
				_set_phase(BridgePhase.DWELL_LOCK)
		BridgePhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(BridgePhase.LOCKED)

static func _trapezoidal_ease(u: float) -> float:
	var a := 0.20
	var denom := 1.0 - a
	if u <= 0.0:
		return 0.0
	if u >= 1.0:
		return 1.0
	if u < a:
		return (0.5 * u * u / a) / denom
	if u <= 1.0 - a:
		return (u - 0.5 * a) / denom
	var r := 1.0 - u
	return 1.0 - (0.5 * r * r / a) / denom

func _apply_transforms() -> void:
	_apply_bridge_transform()
	_apply_water_and_barge()

func _apply_bridge_transform() -> void:
	if _bridge_body != null:
		_bridge_body.position = Vector3(HALL_CENTER_X, BRIDGE_Y, _current_z)
	if _maint_ladder != null:
		_maint_ladder.visible = optic_locked_b1

func _apply_water_and_barge() -> void:
	if _barge_body != null:
		_barge_body.position = Vector3(HALL_CENTER_X, _current_barge_y, 24.0)
	if _water_surface != null:
		_water_surface.position = Vector3(HALL_CENTER_X, _current_water_y, 26.0)
		_water_surface.visible = (_current_water_y > WATER_DRY_Y + 0.05)

# ── 1. 固定平移轨道、B2 气压撞击阀与 B1 光电道岔盒 ────────────────────────────────

func _build_fixed_trough_rails_and_valves() -> void:
	var iron := F07Mats.smoked_arch_iron()
	var brass := F07Mats.brass_lever_clock()

	var grp := Node3D.new()
	grp.name = "TroughGuideRails"
	add_child(grp)

	# 东西站台边沿平移渡桥导轨（x=7.2 / 24.8, z=12..36）
	for rx in [7.2, 24.8]:
		var rail := _make_box("BridgeGuideRail_%.1f" % rx, Vector3(0.24, 0.16, 26.0), iron)
		rail.position = Vector3(rx, BRIDGE_Y - 0.52, 24.0)
		grp.add_child(rail)

	# B2 端气压撞击阀（z=34.3m）+ B1 光电道岔指示盒（z=24.0m）
	var trip_valve := _make_box("B2_PneumaticTripValve", Vector3(0.65, 0.85, 0.50), brass)
	trip_valve.position = Vector3(7.2, BRIDGE_Y + 0.42, 34.4)
	grp.add_child(trip_valve)

	var optic_box := _make_box("B1_OpticSwitchHousing", Vector3(0.55, 0.75, 0.55), brass)
	optic_box.position = Vector3(24.8, BRIDGE_Y + 0.38, 24.0)
	grp.add_child(optic_box)

# ── 2. TraverseBridgeBody：18×4m 铸铁桁架跨轨平移渡桥（AnimatableBody3D） ──────────

func _build_traverse_bridge_body() -> void:
	var iron := F07Mats.smoked_arch_iron()
	var basalt := F07Mats.basalt_platform()
	var curb := F07Mats.pale_granite_curb()
	var brass := F07Mats.brass_lever_clock()

	var body := AnimatableBody3D.new()
	body.name = "TraverseBridgeBody"
	body.sync_to_physics = true
	body.position = Vector3(HALL_CENTER_X, BRIDGE_Y, _current_z)

	# 0.55m 实心钢箱底梁 + 玄武岩防滑桥面（顶面齐平 y=0.0）
	var girder := _make_box("BridgeBoxGirder", Vector3(BRIDGE_SPAN_X, 0.52, BRIDGE_WIDTH_Z - 0.24), iron)
	girder.position = Vector3(0.0, -0.34, 0.0)
	body.add_child(girder)

	var deck := _make_box("BridgeBasaltDeck", Vector3(BRIDGE_SPAN_X, 0.10, BRIDGE_WIDTH_Z), basalt)
	deck.position = Vector3(0.0, -0.05, 0.0)
	body.add_child(deck)

	# 南北两侧浅灰花岗岩高对比踏缘 + 铸铁桁架护栏
	for z_sign in [-1.0, 1.0]:
		var edge := _make_box("CurbEdge_%d" % int(z_sign), Vector3(BRIDGE_SPAN_X, 0.06, 0.22), curb)
		edge.position = Vector3(0.0, 0.01, z_sign * (BRIDGE_WIDTH_Z * 0.5 - 0.11))
		body.add_child(edge)

		var top_chord := _make_box("TrussTopChord_%d" % int(z_sign), Vector3(BRIDGE_SPAN_X, 0.10, 0.10), iron)
		top_chord.position = Vector3(0.0, 1.15, z_sign * (BRIDGE_WIDTH_Z * 0.5 - 0.08))
		body.add_child(top_chord)

		for px in [-8.4, -5.6, -2.8, 0.0, 2.8, 5.6, 8.4]:
			var post := _make_box("TrussPost_%d_%.1f" % [int(z_sign), px], Vector3(0.09, 1.15, 0.09), iron)
			post.position = Vector3(px, 0.575, z_sign * (BRIDGE_WIDTH_Z * 0.5 - 0.08))
			body.add_child(post)

	# 东西端平移轮架
	for x_end in [-8.7, 8.7]:
		var bogie := _make_box("WheelBogie_%.1f" % x_end, Vector3(0.55, 0.35, BRIDGE_WIDTH_Z - 0.30), iron)
		bogie.position = Vector3(x_end, -0.45, 0.0)
		body.add_child(bogie)

	# 光电锁死 B1 时放下的检修扶梯
	var ladder := Node3D.new()
	ladder.name = "MaintenanceLadder"
	ladder.position = Vector3(0.0, -3.0, BRIDGE_WIDTH_Z * 0.5 + 0.15)
	for lx in [-0.32, 0.32]:
		var rail := _make_box("LadderRail_%.2f" % lx, Vector3(0.06, 6.0, 0.06), brass)
		rail.position = Vector3(lx, 0.0, 0.0)
		ladder.add_child(rail)
	for r_idx in range(12):
		var rung := _make_box("LadderRung_%d" % r_idx, Vector3(0.64, 0.04, 0.04), brass)
		rung.position = Vector3(0.0, -2.6 + float(r_idx) * 0.48, 0.0)
		ladder.add_child(rung)
	ladder.visible = optic_locked_b1
	body.add_child(ladder)
	_maint_ladder = ladder

	# 桥面与两侧护栏碰撞体
	_add_box_col(body, "Col_BridgeDeck", Vector3(BRIDGE_SPAN_X, 0.62, BRIDGE_WIDTH_Z), Vector3(0.0, -0.31, 0.0))
	_add_box_col(body, "Col_RailN", Vector3(BRIDGE_SPAN_X, 1.15, 0.14), Vector3(0.0, 0.575, -(BRIDGE_WIDTH_Z * 0.5 - 0.07)))
	_add_box_col(body, "Col_RailS", Vector3(BRIDGE_SPAN_X, 1.15, 0.14), Vector3(0.0, 0.575, BRIDGE_WIDTH_Z * 0.5 - 0.07))

	add_child(body)
	_bridge_body = body

# ── 3. FloatingBargeBody：浮式木驳船（AnimatableBody3D，W3 满水浮至 +3.2m） ─────────

func _build_floating_barge_body() -> void:
	var wood := F07Mats.carriage_wood()
	var iron := F07Mats.smoked_arch_iron()
	var curb := F07Mats.pale_granite_curb()
	var brass := F07Mats.brass_lever_clock()

	var body := AnimatableBody3D.new()
	body.name = "FloatingBargeBody"
	body.sync_to_physics = true
	body.position = Vector3(HALL_CENTER_X, _current_barge_y, 24.0)

	var hull := _make_box("BargeHull", Vector3(6.40, 1.10, 14.00), wood)
	hull.position = Vector3(0.0, -0.55, 0.0)
	body.add_child(hull)

	var gunwale := _make_box("BargeIronBand", Vector3(6.54, 0.18, 14.14), iron)
	gunwale.position = Vector3(0.0, -0.12, 0.0)
	body.add_child(gunwale)

	for x_sign in [-1.0, 1.0]:
		var lip := _make_box("BargeEdge_%d" % int(x_sign), Vector3(0.22, 0.06, 13.60), curb)
		lip.position = Vector3(x_sign * 3.05, 0.03, 0.0)
		body.add_child(lip)
		for bz in [-5.8, 5.8]:
			var bollard := _make_cyl("BargeBollard_%d_%.1f" % [int(x_sign), bz], 0.10, 0.34, brass)
			bollard.position = Vector3(x_sign * 2.85, 0.17, bz)
			body.add_child(bollard)

	_add_box_col(body, "Col_BargeDeck", Vector3(6.44, 1.14, 14.04), Vector3(0.0, -0.55, 0.0))

	add_child(body)
	_barge_body = body

# ── 4. 轨槽水位面（cast_shadow = OFF） ────────────────────────────────────────────

func _build_trough_water_surface() -> void:
	var water := _make_box("TroughWaterSurface", Vector3(17.60, 0.08, 40.00), F07Mats.trough_water())
	water.position = Vector3(HALL_CENTER_X, _current_water_y, 26.0)
	water.visible = trough_flooded
	add_child(water)
	_water_surface = water

# ── 5. 站台下 0.9m × 1.3m 避险安全槽 Area3D（SafetyPocket_UnderPlatform） ───────────

func _build_safety_pocket_under_platform() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_UnderPlatform"
	area.monitoring = true
	area.monitorable = false

	# 东西双侧站台悬挑沿下方各设 0.9m 宽 × 1.3m 高防碾压避车安全槽
	for x_pocket in [6.55, 25.45]:
		var col := CollisionShape3D.new()
		col.name = "UnderPlatformPocket_%.2f" % x_pocket
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.90, 1.30, 40.00)
		col.shape = shape
		col.position = Vector3(x_pocket, 2.65, 26.0)
		area.add_child(col)

	area.body_entered.connect(_on_safety_pocket_body_entered)
	add_child(area)
	_safety_area = area

func _on_safety_pocket_body_entered(body: Node3D) -> void:
	if body == null or body == _bridge_body or body == _barge_body:
		return
	safety_pocket_entered.emit(body)

# ── 几何与碰撞辅助 ────────────────────────────────────────────────────────────────

func _add_box_col(parent: Node3D, col_name: String, size: Vector3, pos: Vector3) -> void:
	var col := CollisionShape3D.new()
	col.name = col_name
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	parent.add_child(col)

func _make_box(node_name: String, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _make_cyl(node_name: String, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
