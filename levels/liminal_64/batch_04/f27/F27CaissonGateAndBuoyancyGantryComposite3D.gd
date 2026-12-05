@tool
class_name F27CaissonGateAndBuoyancyGantryComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F27 · 汤普森干船坞阶梯坞壁（S05-08，28×16×48m）浮箱坞门与浮式龙门架动态复合体。
## 统一坐标系：X in [0..28m], Y in [-8..+8m], Z in [0..48m]。
## 严格遵守两项铁律：
## 1) AnimatableBody3D(sync_to_physics=true) 每次更新使用单次原子赋值 body.transform = Transform3D(basis, pos)；
## 2) 浮箱底碰撞加厚至 0.60m；南北两块 19×18m 水面网格 AABB <= 20m 且全部动态/水体网格关闭阴影。

const F27Mats = preload("res://levels/liminal_64/batch_04/f27/F27Materials.gd")

const DOCK_CENTER_X: float = 14.0
const DOCK_CENTER_Z: float = 24.0

const GATE_Y: float = -2.0
const GATE_Z: float = 44.0
const GATE_WIDTH_X: float = 20.0
const GATE_HEIGHT_Y: float = 12.0
const GATE_THICKNESS_Z: float = 4.0
const GATE_X_SLOTS: Array[float] = [14.0, 18.0, 22.0] # G0=14m 闭合, G1=18m 滑开4m, G2=22m 全开8m

const GANTRY_WIDTH_X: float = 11.0
const GANTRY_LENGTH_Z: float = 6.0
const GANTRY_BOTTOM_THICK_Y: float = 0.60
const GANTRY_Y: Array[float] = [-7.6, -4.0, 0.0, 4.0]
const WATER_Y: Array[float] = [-8.2, -4.0, 0.0, 3.6]

const VARIANT_C_WATER_Y: float = -6.0
const VARIANT_C_GANTRY_Y: float = -5.4

const TELEGRAPH_DURATION: float = 0.60
const STEP_TRANSIT_DURATION: float = 2.4
const DWELL_LOCK_DURATION: float = 2.6

enum DockPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal dock_phase_changed(phase: String, gate_slot: int, water_tier: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_Canonical", "B_FloodedDockW3G1", "C_SealRuptureFlood2m") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 2) var gate_slot: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if gate_slot == clamped:
			return
		gate_slot = clamped
		_current_gate_x = GATE_X_SLOTS[gate_slot]
		_target_gate_x = _current_gate_x
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var water_tier: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if water_tier == clamped:
			return
		water_tier = clamped
		_current_water_y = VARIANT_C_WATER_Y if variant_mode == 2 else WATER_Y[water_tier]
		_target_water_y = _current_water_y
		_current_gantry_y = VARIANT_C_GANTRY_Y if variant_mode == 2 else GANTRY_Y[water_tier]
		_target_gantry_y = _current_gantry_y
		if Engine.is_editor_hint():
			mesh_changed()

var _gate_body: AnimatableBody3D = null
var _gantry_body: AnimatableBody3D = null
var _water_body: AnimatableBody3D = null
var _pocket_groove: Area3D = null
var _pocket_sump: Area3D = null
var _static_tracks: Node3D = null

var _phase: int = DockPhase.LOCKED
var _phase_timer: float = 0.0

var _start_gate_x: float = 14.0
var _target_gate_x: float = 14.0
var _current_gate_x: float = 14.0
var _target_gate_slot: int = 0

var _start_gantry_y: float = -7.6
var _target_gantry_y: float = -7.6
var _current_gantry_y: float = -7.6

var _start_water_y: float = -8.2
var _target_water_y: float = -8.2
var _current_water_y: float = -8.2
var _target_water_tier: int = 0

var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("ab_caisson_gate"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f27_caisson_gate_buoyancy_gantry", variant_mode, gate_slot, water_tier]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(4.0, 6.0),
		Vector2(24.0, 6.0),
		Vector2(24.0, 46.0),
		Vector2(4.0, 46.0),
	])


func plan_kind() -> String:
	return "dynamic_caisson_gate_and_buoyancy_gantry"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_gate_body = null
	_gantry_body = null
	_water_body = null
	_pocket_groove = null
	_pocket_sump = null
	_static_tracks = null

	_sync_state_from_exports()

	_build_static_gate_groove()
	_build_caisson_gate_body()
	_build_floating_gantry_pontoon_body()
	_build_dock_water_level_body()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_gate: int = gate_slot
	var init_water: int = water_tier
	if variant_mode == 1 and init_gate == 0 and init_water == 0:
		init_gate = 1
		init_water = 3

	_target_gate_slot = clampi(init_gate, 0, 2)
	_current_gate_x = GATE_X_SLOTS[_target_gate_slot]
	_start_gate_x = _current_gate_x
	_target_gate_x = _current_gate_x

	_target_water_tier = clampi(init_water, 0, 3)
	_current_water_y = VARIANT_C_WATER_Y if variant_mode == 2 else WATER_Y[_target_water_tier]
	_start_water_y = _current_water_y
	_target_water_y = _current_water_y

	_current_gantry_y = VARIANT_C_GANTRY_Y if variant_mode == 2 else GANTRY_Y[_target_water_tier]
	_start_gantry_y = _current_gantry_y
	_target_gantry_y = _current_gantry_y

	_phase = DockPhase.LOCKED
	_phase_timer = 0.0
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_gate_body = get_node_or_null("ab_caisson_gate") as AnimatableBody3D
	_gantry_body = get_node_or_null("FloatingGantryPontoonBody") as AnimatableBody3D
	_water_body = get_node_or_null("DockWaterLevelBody") as AnimatableBody3D
	_pocket_groove = get_node_or_null("SafetyPocket_GateGroovePinch") as Area3D
	_pocket_sump = get_node_or_null("SafetyPocket_PumpSump") as Area3D
	_static_tracks = get_node_or_null("CaissonGateGrooveStatic") as Node3D

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_groove, _pocket_sump]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 四总线公开接口
# ==============================================================================

func apply_water_bus(tier: int) -> void:
	if _gate_body == null:
		_rebind_existing_nodes()

	if tier >= 3:
		var outputs: Array[Dictionary] = [{"bus": "WaterBus", "val": "W3", "target": "F28"}]
		_begin_transition(1, 3, outputs)
	elif tier == 2:
		var outputs: Array[Dictionary] = [{"bus": "WaterBus", "val": "W2", "target": "F28"}]
		_begin_transition(1, 2, outputs)
	elif tier <= 0:
		var outputs: Array[Dictionary] = [{"bus": "WaterBus", "val": "W0", "target": "F28"}]
		_begin_transition(0, 0, outputs)
	else:
		_begin_transition(gate_slot, 1, [])


func apply_pressure_bus(tier: int) -> void:
	if _gate_body == null:
		_rebind_existing_nodes()

	if tier >= 3:
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W2", "target": "F20"},
			{"bus": "WaterBus", "val": "W2", "target": "F32"},
			{"bus": "WaterBus", "val": "W0", "target": "F28"},
		]
		_begin_transition(0, 0, outputs)


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.60s) → STEP_TRANSIT(2.4s) → DWELL_LOCK(2.6s)
# ==============================================================================

func _begin_transition(target_gate: int, target_water: int, outputs: Array[Dictionary]) -> void:
	_target_gate_slot = clampi(target_gate, 0, 2)
	_target_water_tier = clampi(target_water, 0, 3)

	_start_gate_x = _current_gate_x
	_target_gate_x = GATE_X_SLOTS[_target_gate_slot]

	_start_water_y = _current_water_y
	_target_water_y = VARIANT_C_WATER_Y if variant_mode == 2 else WATER_Y[_target_water_tier]

	_start_gantry_y = _current_gantry_y
	_target_gantry_y = VARIANT_C_GANTRY_Y if variant_mode == 2 else GANTRY_Y[_target_water_tier]

	_pending_bus_outputs = outputs
	_set_phase(DockPhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	dock_phase_changed.emit(_phase_to_string(_phase), gate_slot, water_tier)


func _phase_to_string(p: int) -> String:
	match p:
		DockPhase.LOCKED:
			return "LOCKED"
		DockPhase.TELEGRAPH:
			return "TELEGRAPH"
		DockPhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		DockPhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		DockPhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(DockPhase.STEP_TRANSIT)
		DockPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_gate_x = lerpf(_start_gate_x, _target_gate_x, eased)
			_current_gantry_y = lerpf(_start_gantry_y, _target_gantry_y, eased)
			_current_water_y = lerpf(_start_water_y, _target_water_y, eased)
			needs_apply = true
			if u >= 1.0:
				_current_gate_x = _target_gate_x
				_current_gantry_y = _target_gantry_y
				_current_water_y = _target_water_y
				gate_slot = _target_gate_slot
				water_tier = _target_water_tier
				_set_phase(DockPhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		DockPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(DockPhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _gate_body == null:
		_rebind_existing_nodes()

	var jitter_x: float = 0.0
	if _phase == DockPhase.TELEGRAPH:
		jitter_x = sin(_phase_timer * 40.0) * 0.024

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _gate_body != null:
		var gate_origin := Vector3(_current_gate_x + jitter_x, GATE_Y, GATE_Z)
		_gate_body.transform = Transform3D(Basis.IDENTITY, gate_origin)

	if _gantry_body != null:
		var gantry_origin := Vector3(DOCK_CENTER_X, _current_gantry_y, DOCK_CENTER_Z)
		_gantry_body.transform = Transform3D(Basis.IDENTITY, gantry_origin)

	if _water_body != null:
		var water_origin := Vector3(DOCK_CENTER_X, _current_water_y, DOCK_CENTER_Z)
		_water_body.transform = Transform3D(Basis.IDENTITY, water_origin)


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态坞门滑槽与龙骨墩底座
# ==============================================================================

func _build_static_gate_groove() -> void:
	_static_tracks = Node3D.new()
	_static_tracks.name = "CaissonGateGrooveStatic"
	add_child(_static_tracks)

	var mat_granite: StandardMaterial3D = F27Mats.wet_dark_granite()
	var mat_corner: StandardMaterial3D = F27Mats.polished_granite_corner()
	var mat_steel: StandardMaterial3D = F27Mats.riveted_steel_caisson()

	# 南端坞门底轨滑槽（z = 44.0, y = -8.2）
	_add_box(_static_tracks, "GateBottomTrack", Vector3(24.0, 0.4, 4.8), Vector3(16.0, -8.2, GATE_Z), mat_granite)
	_add_box(_static_tracks, "GateSlideRail_N", Vector3(23.6, 0.22, 0.28), Vector3(16.0, -7.92, GATE_Z - 1.8), mat_steel)
	_add_box(_static_tracks, "GateSlideRail_S", Vector3(23.6, 0.22, 0.28), Vector3(16.0, -7.92, GATE_Z + 1.8), mat_steel)
	_add_box(_static_tracks, "GateWestJamb", Vector3(0.7, 12.2, 4.6), Vector3(3.65, -2.0, GATE_Z), mat_corner)


# ==============================================================================
# 几何构建：2. ab_caisson_gate（20×12×4m 铆接钢浮箱坞门，顶桥 y=+4.0m 齐平坞口）
# ==============================================================================

func _build_caisson_gate_body() -> void:
	_gate_body = AnimatableBody3D.new()
	_gate_body.name = "ab_caisson_gate"
	_gate_body.transform = Transform3D(Basis.IDENTITY, Vector3(_current_gate_x, GATE_Y, GATE_Z))
	_gate_body.sync_to_physics = true
	add_child(_gate_body)

	var mat_steel: StandardMaterial3D = F27Mats.riveted_steel_caisson()
	var mat_corner: StandardMaterial3D = F27Mats.polished_granite_corner()
	var mat_brass: StandardMaterial3D = F27Mats.brass_pump_wheel_and_gauge()
	var mat_seal: StandardMaterial3D = F27Mats.tarred_keel_block()
	var mat_stain: StandardMaterial3D = F27Mats.dark_green_waterline_stain()
	var mat_water: StandardMaterial3D = F27Mats.dock_harbor_water()
	var mat_lamp: StandardMaterial3D = F27Mats.searchlight_gas_glow()

	# 主浮箱钢体（20×12×4m，居中于本地 y=0.0，顶面在本地 y=+6.0 -> 世界 y=+4.0m 齐平坞口）
	_add_box(_gate_body, "CaissonMainHull", Vector3(GATE_WIDTH_X, GATE_HEIGHT_Y, GATE_THICKNESS_Z), Vector3(0.0, 0.0, 0.0), mat_steel)
	_add_box_collider(_gate_body, "CaissonMainCol", Vector3(GATE_WIDTH_X, GATE_HEIGHT_Y, GATE_THICKNESS_Z), Vector3(0.0, 0.0, 0.0))

	# 顶部可通行坞门桥面与双侧护栏
	_add_box(_gate_body, "CaissonTopDeck", Vector3(GATE_WIDTH_X, 0.22, GATE_THICKNESS_Z - 0.3), Vector3(0.0, 6.11, 0.0), mat_corner)
	for rz in [-1.85, 1.85]:
		var r_tag: String = "N" if rz < 0.0 else "S"
		_add_box(_gate_body, "GateTopRail_%s" % r_tag, Vector3(GATE_WIDTH_X - 0.4, 0.12, 0.12), Vector3(0.0, 7.15, rz), mat_steel)
		for px in [-9.0, -4.5, 0.0, 4.5, 9.0]:
			_add_box(_gate_body, "GateRailPost_%s_%d" % [r_tag, int(px * 10)], Vector3(0.12, 1.0, 0.12), Vector3(px, 6.65, rz), mat_steel)

	# 两侧水线青苔暗渍与竖向铆接肋板
	_add_box(_gate_body, "CaissonWaterlineBand", Vector3(GATE_WIDTH_X + 0.08, 1.4, GATE_THICKNESS_Z + 0.08), Vector3(0.0, 1.2, 0.0), mat_stain)
	for rx in [-7.5, -2.5, 2.5, 7.5]:
		_add_box(_gate_body, "CaissonVerticalRib_%d" % int(rx * 10), Vector3(0.32, GATE_HEIGHT_Y - 0.4, GATE_THICKNESS_Z + 0.24), Vector3(rx, 0.0, 0.0), mat_steel)

	# 红白/黄铜液压标杆、注水阀轮与探照煤气灯
	for gx in [-8.2, 8.2]:
		var g_tag: String = "W" if gx < 0.0 else "E"
		_add_cylinder(_gate_body, "HydraulicPoleLower_%s" % g_tag, 0.09, 1.4, Vector3(gx, 6.9, 0.0), Vector3.ZERO, mat_corner)
		_add_cylinder(_gate_body, "HydraulicPoleUpper_%s" % g_tag, 0.095, 1.0, Vector3(gx, 8.1, 0.0), Vector3.ZERO, mat_brass)
		_add_box(_gate_body, "GateSearchlight_%s" % g_tag, Vector3(0.38, 0.42, 0.38), Vector3(gx, 8.75, 0.0), mat_lamp)
	_add_cylinder(_gate_body, "CaissonFloodValveWheel", 0.56, 0.14, Vector3(0.0, 6.65, -1.45), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)

	# 橡胶止水带（东西端与底沿；变体 C 撕裂向外翘起并向坞内喷水）
	for sx in [-10.05, 10.05]:
		var s_tag: String = "W" if sx < 0.0 else "E"
		var seal_rot := Vector3(deg_to_rad(14.0), 0.0, deg_to_rad(-18.0)) if (variant_mode == 2 and sx < 0.0) else Vector3.ZERO
		_add_box(_gate_body, "RubberWaterStop_%s" % s_tag, Vector3(0.26, GATE_HEIGHT_Y, GATE_THICKNESS_Z + 0.16), Vector3(sx, 0.0, 0.0), mat_seal).rotation = seal_rot
	_add_box(_gate_body, "RubberWaterStop_Bottom", Vector3(GATE_WIDTH_X, 0.28, GATE_THICKNESS_Z + 0.16), Vector3(0.0, -6.05, 0.0), mat_seal)

	if variant_mode == 2:
		# 变体 C：撕裂止水带喷水射流（向北 -Z 射入干船坞）
		for jx in [-8.8, -5.2, -1.6]:
			var jet := _add_cylinder(_gate_body, "RuptureWaterJet_%d" % int(jx * 10), 0.24, 5.6, Vector3(jx, -3.4, -4.6), Vector3(PI * 0.5 + deg_to_rad(14.0), 0.0, 0.0), mat_water)
			jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 几何构建：3. FloatingGantryPontoonBody（11×6m 浮式木钢龙门载体，0.60m 实心底碰撞）
# ==============================================================================

func _build_floating_gantry_pontoon_body() -> void:
	_gantry_body = AnimatableBody3D.new()
	_gantry_body.name = "FloatingGantryPontoonBody"
	_gantry_body.transform = Transform3D(Basis.IDENTITY, Vector3(DOCK_CENTER_X, _current_gantry_y, DOCK_CENTER_Z))
	_gantry_body.sync_to_physics = true
	add_child(_gantry_body)

	var mat_steel: StandardMaterial3D = F27Mats.riveted_steel_caisson()
	var mat_timber: StandardMaterial3D = F27Mats.tarred_keel_block()
	var mat_deck: StandardMaterial3D = F27Mats.dry_pale_granite_floor()
	var mat_corner: StandardMaterial3D = F27Mats.polished_granite_corner()
	var mat_brass: StandardMaterial3D = F27Mats.brass_pump_wheel_and_gauge()
	var mat_lamp: StandardMaterial3D = F27Mats.searchlight_gas_glow()

	# 铁律：0.60m 加厚实心底碰撞盒（11.0 × 0.60 × 6.0m，顶面在本地 y = 0.0）
	_add_box(_gantry_body, "GantryPontoonBase", Vector3(GANTRY_WIDTH_X, GANTRY_BOTTOM_THICK_Y, GANTRY_LENGTH_Z), Vector3(0.0, -0.30, 0.0), mat_steel)
	_add_box(_gantry_body, "GantryWalkableDeck", Vector3(GANTRY_WIDTH_X - 0.5, 0.12, GANTRY_LENGTH_Z - 0.5), Vector3(0.0, 0.06, 0.0), mat_deck)
	_add_box_collider(_gantry_body, "GantryThickBottomCol", Vector3(GANTRY_WIDTH_X, GANTRY_BOTTOM_THICK_Y, GANTRY_LENGTH_Z), Vector3(0.0, -0.30, 0.0))

	# 边缘亮石导视压边
	for sz in [-GANTRY_LENGTH_Z * 0.5 + 0.14, GANTRY_LENGTH_Z * 0.5 - 0.14]:
		_add_box(_gantry_body, "GantryEdgeTrim_%d" % int(sz * 10), Vector3(GANTRY_WIDTH_X, 0.18, 0.28), Vector3(0.0, 0.09, sz), mat_corner)

	# 东西双侧木钢门式龙门柱 + 顶部跨梁（高 4.4m，中央净空方便通行）
	for sx in [-4.8, 4.8]:
		var s_tag: String = "W" if sx < 0.0 else "E"
		for pz in [-2.2, 2.2]:
			_add_box(_gantry_body, "GantryLeg_%s_%d" % [s_tag, int(pz * 10)], Vector3(0.42, 4.4, 0.42), Vector3(sx, 2.2, pz), mat_timber)
		_add_box(_gantry_body, "GantrySideBrace_%s" % s_tag, Vector3(0.36, 0.36, 4.8), Vector3(sx, 4.2, 0.0), mat_steel)
	_add_box(_gantry_body, "GantryOverheadBeam", Vector3(10.2, 0.52, 0.85), Vector3(0.0, 4.45, 0.0), mat_steel)
	_add_cylinder(_gantry_body, "GantryHoistWheel", 0.44, 0.24, Vector3(0.0, 3.95, 0.0), Vector3(0.0, 0.0, PI * 0.5), mat_brass)
	_add_box(_gantry_body, "GantryTopLamp", Vector3(0.38, 0.40, 0.38), Vector3(0.0, 4.92, 0.0), mat_lamp)


# ==============================================================================
# 几何构建：4. DockWaterLevelBody（南北两块 19×18m 水面网格 AABB<=20m）
# ==============================================================================

func _build_dock_water_level_body() -> void:
	_water_body = AnimatableBody3D.new()
	_water_body.name = "DockWaterLevelBody"
	_water_body.transform = Transform3D(Basis.IDENTITY, Vector3(DOCK_CENTER_X, _current_water_y, DOCK_CENTER_Z))
	_water_body.sync_to_physics = true
	add_child(_water_body)

	var mat_water: StandardMaterial3D = F27Mats.dock_harbor_water()

	# 铁律：单块水面网格 AABB <= 20m 且 CAST_SHADOW_OFF（南北 2 块 19×18m）
	_add_box(_water_body, "DockWaterSurface_North", Vector3(19.0, 0.16, 18.0), Vector3(0.0, -0.08, -9.0), mat_water)
	_add_box(_water_body, "DockWaterSurface_South", Vector3(19.0, 0.16, 18.0), Vector3(0.0, -0.08, 9.0), mat_water)


# ==============================================================================
# 几何构建：5. 双安全槽 Area3D（SafetyPocket_GateGroovePinch + SafetyPocket_PumpSump）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_GateGroovePinch：门槽 0.6m 防挤压区
	_pocket_groove = Area3D.new()
	_pocket_groove.name = "SafetyPocket_GateGroovePinch"
	_pocket_groove.monitoring = true
	_pocket_groove.monitorable = false
	_pocket_groove.position = Vector3(24.2, GATE_Y, GATE_Z)
	add_child(_pocket_groove)

	var g_shape := BoxShape3D.new()
	g_shape.size = Vector3(0.6, GATE_HEIGHT_Y, 4.6)
	var g_col := CollisionShape3D.new()
	g_col.name = "GateGroovePinchShape"
	g_col.shape = g_shape
	_pocket_groove.add_child(g_col)

	_pocket_groove.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_PumpSump：坞底抽水泵坑安全槽
	_pocket_sump = Area3D.new()
	_pocket_sump.name = "SafetyPocket_PumpSump"
	_pocket_sump.monitoring = true
	_pocket_sump.monitorable = false
	_pocket_sump.position = Vector3(DOCK_CENTER_X, -7.6, 8.0)
	add_child(_pocket_sump)

	var s_shape := BoxShape3D.new()
	s_shape.size = Vector3(6.0, 2.0, 6.0)
	var s_col := CollisionShape3D.new()
	s_col.name = "PumpSumpShape"
	s_col.shape = s_shape
	_pocket_sump.add_child(s_col)

	_pocket_sump.body_entered.connect(_on_safety_pocket_body_entered)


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
