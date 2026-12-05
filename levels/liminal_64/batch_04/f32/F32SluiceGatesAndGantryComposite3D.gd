@tool
class_name F32SluiceGatesAndGantryComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F32 · 克利希溢流堰与分水闸巨厅（S05-06，全 32 结构 WaterBus 总调度中枢，28×16×40m）。
## 统一坐标系：X in [0..28m], Y in [-8..+8m], Z in [0..40m]。
## 严格遵守三项铁律：
## 1) 所有 AnimatableBody3D(sync_to_physics=true) 先设初始 transform 再 add_child()，每次更新单次原子赋值 transform；
## 2) 安全袋回调严禁 String(body)，仅使用 str(body)；
## 3) apply_pressure_bus 与 apply_water_bus 同帧调用保留各自状态互不覆写。

const F32Mats = preload("res://levels/liminal_64/batch_04/f32/F32Materials.gd")

const HALL_CENTER_X: float = 14.0
const MAIN_GATE_Z: float = 14.0
const SW_GATE_Z: float = 26.0
const GATE_CLOSED_Y: float = -2.0
const GATE_MID_Y: float = 0.0
const GATE_OPEN_Y: float = 2.0

const GANTRY_Y: float = 4.6
const GANTRY_WIDTH_X: float = 16.0
const GANTRY_WALK_Z: float = 1.20
const GANTRY_Z_SLOTS: Array[float] = [12.0, 16.0, 20.0, 24.0]    # C0-C3 每步 4.0m
const WATER_Y_SLOTS: Array[float] = [-6.8, -3.6, -1.6, 0.2]      # W0=-6.8m, W2=-1.6m, W3=+0.2m

const TELEGRAPH_DURATION: float = 0.60
const STEP_TRANSIT_DURATION: float = 2.0
const DWELL_LOCK_DURATION: float = 2.5

enum WeirPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal weir_phase_changed(phase: String, gantry_slot: int, gate_open: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_CanonicalClichyWeir", "B_MasterDispatchP3Active", "C_EmergencyDrainW0Bypass") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var gantry_slot: int = 1:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if gantry_slot == clamped:
			return
		gantry_slot = clamped
		_current_gantry_z = GANTRY_Z_SLOTS[gantry_slot]
		_target_gantry_z = _current_gantry_z
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var water_tier: int = 2:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if water_tier == clamped:
			return
		water_tier = clamped
		_water_tier = water_tier
		_current_water_y = WATER_Y_SLOTS[water_tier]
		_target_water_y = _current_water_y
		if Engine.is_editor_hint():
			mesh_changed()

@export var gate_open: bool = false:
	set(value):
		if gate_open == value:
			return
		gate_open = value
		_current_main_gate_y = GATE_OPEN_Y if gate_open else GATE_CLOSED_Y
		_target_main_gate_y = _current_main_gate_y
		if Engine.is_editor_hint():
			mesh_changed()

var _main_gate_body: AnimatableBody3D = null
var _weir_crest_body: AnimatableBody3D = null
var _sw_gate_body: AnimatableBody3D = null
var _pocket_gate_bottom: Area3D = null
var _pocket_tailrace: Area3D = null
var _static_grooves: Node3D = null
var _water_tile_n: MeshInstance3D = null
var _water_tile_s: MeshInstance3D = null
var _waterfall_curtain: MeshInstance3D = null
var _status_lamp_red: MeshInstance3D = null
var _status_lamp_green: MeshInstance3D = null

var _phase: int = WeirPhase.LOCKED
var _phase_timer: float = 0.0

var _start_main_gate_y: float = 0.0
var _target_main_gate_y: float = 0.0
var _current_main_gate_y: float = 0.0

var _start_sw_gate_y: float = 0.0
var _target_sw_gate_y: float = 0.0
var _current_sw_gate_y: float = 0.0

var _start_gantry_z: float = 16.0
var _target_gantry_z: float = 16.0
var _current_gantry_z: float = 16.0
var _target_gantry_slot: int = 1

var _start_water_y: float = -1.6
var _target_water_y: float = -1.6
var _current_water_y: float = -1.6
var _target_water_tier: int = 2
var _target_gate_open: bool = false

# 独立四总线状态，同帧调用互不覆写
var _pressure_tier: int = 1
var _water_tier: int = 2

var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("ab_sluice_gate"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f32_sluice_gates_gantry", variant_mode, gantry_slot, water_tier, gate_open]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(6.0, 10.0),
		Vector2(22.0, 10.0),
		Vector2(22.0, 30.0),
		Vector2(6.0, 30.0),
	])


func plan_kind() -> String:
	return "dynamic_sluice_gates_and_weir_gantry"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_main_gate_body = null
	_weir_crest_body = null
	_sw_gate_body = null
	_pocket_gate_bottom = null
	_pocket_tailrace = null
	_static_grooves = null
	_water_tile_n = null
	_water_tile_s = null
	_waterfall_curtain = null
	_status_lamp_red = null
	_status_lamp_green = null

	_sync_state_from_exports()

	_build_static_stone_grooves_and_rails()
	_build_main_sluice_gate_body()
	_build_weir_crest_gantry_body()
	_build_sw_sluice_gate_body()
	_build_tiled_water_and_curtain()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_gate_y: float = GATE_MID_Y
	var init_sw_y: float = GATE_MID_Y
	var init_gantry: int = gantry_slot
	var init_water: int = water_tier
	var init_open: bool = gate_open

	if variant_mode == 1 and init_gantry == 1 and init_water == 2:
		init_gate_y = GATE_OPEN_Y
		init_sw_y = GATE_OPEN_Y
		init_gantry = 2
		init_water = 3
		init_open = true
		_pressure_tier = 3
	elif variant_mode == 2 and init_gantry == 1 and init_water == 2:
		init_gate_y = GATE_CLOSED_Y
		init_sw_y = GATE_CLOSED_Y
		init_gantry = 0
		init_water = 0
		init_open = false
		_pressure_tier = 0
	else:
		init_gate_y = GATE_OPEN_Y if init_open else GATE_MID_Y
		init_sw_y = init_gate_y
		_pressure_tier = 1

	gantry_slot = clampi(init_gantry, 0, 3)
	water_tier = clampi(init_water, 0, 3)
	gate_open = init_open
	_water_tier = water_tier

	_current_main_gate_y = init_gate_y
	_start_main_gate_y = init_gate_y
	_target_main_gate_y = init_gate_y

	_current_sw_gate_y = init_sw_y
	_start_sw_gate_y = init_sw_y
	_target_sw_gate_y = init_sw_y

	_target_gantry_slot = gantry_slot
	_current_gantry_z = GANTRY_Z_SLOTS[_target_gantry_slot]
	_start_gantry_z = _current_gantry_z
	_target_gantry_z = _current_gantry_z

	_target_water_tier = water_tier
	_current_water_y = WATER_Y_SLOTS[_target_water_tier]
	_start_water_y = _current_water_y
	_target_water_y = _current_water_y

	_target_gate_open = gate_open
	_phase = WeirPhase.LOCKED
	_phase_timer = 0.0
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_main_gate_body = get_node_or_null("ab_sluice_gate") as AnimatableBody3D
	_weir_crest_body = get_node_or_null("ab_weir_crest") as AnimatableBody3D
	_sw_gate_body = get_node_or_null("SouthWestSluiceGateBody") as AnimatableBody3D
	_pocket_gate_bottom = get_node_or_null("SafetyPocket_SluiceGateBottom") as Area3D
	_pocket_tailrace = get_node_or_null("SafetyPocket_TailraceCurrent") as Area3D
	_static_grooves = get_node_or_null("SluiceGroovesAndRailsStatic") as Node3D

	_water_tile_n = get_node_or_null("CanalWaterTile_N") as MeshInstance3D
	_water_tile_s = get_node_or_null("CanalWaterTile_S") as MeshInstance3D
	_waterfall_curtain = get_node_or_null("WeirWaterfallCurtain") as MeshInstance3D

	if _main_gate_body != null:
		_status_lamp_red = _main_gate_body.get_node_or_null("HydraulicStatusRed") as MeshInstance3D
		_status_lamp_green = _main_gate_body.get_node_or_null("HydraulicStatusGreen") as MeshInstance3D
	else:
		_status_lamp_red = null
		_status_lamp_green = null

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_gate_bottom, _pocket_tailrace]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 4-Bus 公开接口（同帧调用保留各自状态互不覆写）
# ==============================================================================

func apply_pressure_bus(tier: int) -> void:
	if _main_gate_body == null:
		_rebind_existing_nodes()

	_pressure_tier = tier
	if tier >= 3:
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W3", "target": "F25"},
			{"bus": "WaterBus", "val": "W2", "target": "F29"},
			{"bus": "WaterBus", "val": "W0", "target": "F30"},
		]
		_begin_transition(GATE_OPEN_Y, GATE_OPEN_Y, 2, 3, true, outputs)
	elif tier == 2:
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W2", "target": "F04"},
			{"bus": "WaterBus", "val": "W2", "target": "F11"},
		]
		_begin_transition(GATE_MID_Y, GATE_OPEN_Y, 1, 2, true, outputs)
	elif tier <= 0:
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W0", "target": "F25"},
			{"bus": "WaterBus", "val": "W0", "target": "F29"},
			{"bus": "WaterBus", "val": "W0", "target": "F30"},
		]
		_begin_transition(GATE_CLOSED_Y, GATE_CLOSED_Y, 0, 0, false, outputs)


func apply_water_bus(tier: int) -> void:
	if _main_gate_body == null:
		_rebind_existing_nodes()

	_water_tier = clampi(tier, 0, 3)
	if _pressure_tier == 2 and _water_tier >= 2:
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W2", "target": "F04"},
			{"bus": "WaterBus", "val": "W2", "target": "F11"},
		]
		_begin_transition(GATE_MID_Y, GATE_OPEN_Y, 1, 2, true, outputs)
	else:
		# 保留当前 _target_main_gate_y / _target_gantry_slot / _pending_bus_outputs 不被覆写
		_target_water_tier = _water_tier
		_start_water_y = _current_water_y
		_target_water_y = WATER_Y_SLOTS[_target_water_tier]
		if _phase == WeirPhase.LOCKED:
			_set_phase(WeirPhase.TELEGRAPH)


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.60s) → STEP_TRANSIT(2.0s) → DWELL_LOCK(2.5s)
# ==============================================================================

func _begin_transition(
	target_main_y: float,
	target_sw_y: float,
	target_gantry: int,
	target_w: int,
	target_open: bool,
	outputs: Array[Dictionary]
) -> void:
	_start_main_gate_y = _current_main_gate_y
	_target_main_gate_y = target_main_y

	_start_sw_gate_y = _current_sw_gate_y
	_target_sw_gate_y = target_sw_y

	_target_gantry_slot = clampi(target_gantry, 0, 3)
	_start_gantry_z = _current_gantry_z
	_target_gantry_z = GANTRY_Z_SLOTS[_target_gantry_slot]

	_target_water_tier = clampi(target_w, 0, 3)
	_start_water_y = _current_water_y
	_target_water_y = WATER_Y_SLOTS[_target_water_tier]

	_target_gate_open = target_open
	_pending_bus_outputs = outputs
	_set_phase(WeirPhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	weir_phase_changed.emit(_phase_to_string(_phase), gantry_slot, gate_open)


func _phase_to_string(p: int) -> String:
	match p:
		WeirPhase.LOCKED:
			return "LOCKED"
		WeirPhase.TELEGRAPH:
			return "TELEGRAPH"
		WeirPhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		WeirPhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		WeirPhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(WeirPhase.STEP_TRANSIT)
		WeirPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_main_gate_y = lerpf(_start_main_gate_y, _target_main_gate_y, eased)
			_current_sw_gate_y = lerpf(_start_sw_gate_y, _target_sw_gate_y, eased)
			_current_gantry_z = lerpf(_start_gantry_z, _target_gantry_z, eased)
			_current_water_y = lerpf(_start_water_y, _target_water_y, eased)
			needs_apply = true
			if u >= 1.0:
				_current_main_gate_y = _target_main_gate_y
				_current_sw_gate_y = _target_sw_gate_y
				_current_gantry_z = _target_gantry_z
				_current_water_y = _target_water_y
				gantry_slot = _target_gantry_slot
				water_tier = _target_water_tier
				gate_open = _target_gate_open
				_set_phase(WeirPhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		WeirPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(WeirPhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _main_gate_body == null:
		_rebind_existing_nodes()

	var jitter_y: float = 0.0
	if _phase == WeirPhase.TELEGRAPH:
		jitter_y = sin(_phase_timer * 42.0) * 0.022

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _main_gate_body != null:
		var main_origin := Vector3(HALL_CENTER_X, _current_main_gate_y + jitter_y, MAIN_GATE_Z)
		_main_gate_body.transform = Transform3D(Basis.IDENTITY, main_origin)

	if _sw_gate_body != null:
		var sw_origin := Vector3(HALL_CENTER_X, _current_sw_gate_y + jitter_y, SW_GATE_Z)
		_sw_gate_body.transform = Transform3D(Basis.IDENTITY, sw_origin)

	if _weir_crest_body != null:
		var crest_origin := Vector3(HALL_CENTER_X, GANTRY_Y, _current_gantry_z)
		_weir_crest_body.transform = Transform3D(Basis.IDENTITY, crest_origin)

	if _water_tile_n != null:
		_water_tile_n.position.y = _current_water_y
	if _water_tile_s != null:
		_water_tile_s.position.y = _current_water_y
	if _waterfall_curtain != null:
		_waterfall_curtain.visible = (_current_water_y > WATER_Y_SLOTS[1])

	var is_open: bool = (_current_main_gate_y > GATE_CLOSED_Y + 0.5)
	if _status_lamp_green != null:
		_status_lamp_green.visible = is_open
	if _status_lamp_red != null:
		_status_lamp_red.visible = not is_open


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	if body == null:
		return
	var _body_desc: String = str(body)
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态 0.60m 石闸槽与跨渠桁车承轨梁
# ==============================================================================

func _build_static_stone_grooves_and_rails() -> void:
	_static_grooves = Node3D.new()
	_static_grooves.name = "SluiceGroovesAndRailsStatic"
	add_child(_static_grooves)

	var mat_stone: StandardMaterial3D = F32Mats.wet_chiseled_stone()
	var mat_iron: StandardMaterial3D = F32Mats.black_cast_iron_gate()
	var mat_sign: StandardMaterial3D = F32Mats.blue_white_enamel_sign()

	# 主/副闸两侧 0.60m 石闸槽（X = 8.7 / 19.3, Z = 14.0 & 26.0）
	for gz in [MAIN_GATE_Z, SW_GATE_Z]:
		var z_tag: String = "N" if gz < 20.0 else "S"
		for gx in [8.7, 19.3]:
			var x_tag: String = "W" if gx < HALL_CENTER_X else "E"
			_add_box(_static_grooves, "StoneGateGroove_%s_%s" % [z_tag, x_tag], Vector3(0.60, 10.4, 1.20), Vector3(gx, 0.2, gz), mat_stone)
		_add_box(_static_grooves, "GateSignPlaque_%s" % z_tag, Vector3(2.8, 0.72, 0.12), Vector3(HALL_CENTER_X, 5.4, gz - 0.65), mat_sign)

	# 跨渠检修桁车东西双轨（X = 6.2 / 21.8, Y = 4.25, Z in [10..28]）
	for rx in [6.2, 21.8]:
		var r_tag: String = "W" if rx < HALL_CENTER_X else "E"
		_add_box(_static_grooves, "GantryRunwayRail_%s" % r_tag, Vector3(0.32, 0.34, 18.0), Vector3(rx, 4.22, 19.0), mat_iron)


# ==============================================================================
# 几何构建：2. ab_sluice_gate（北/东主铸铁弧形分水闸门，0.50m 实心钢板）
# ==============================================================================

func _build_main_sluice_gate_body() -> void:
	_main_gate_body = AnimatableBody3D.new()
	_main_gate_body.name = "ab_sluice_gate"
	_main_gate_body.transform = Transform3D(Basis.IDENTITY, Vector3(HALL_CENTER_X, _current_main_gate_y, MAIN_GATE_Z))
	_main_gate_body.sync_to_physics = true
	add_child(_main_gate_body)

	var mat_iron: StandardMaterial3D = F32Mats.black_cast_iron_gate()
	var mat_brass: StandardMaterial3D = F32Mats.brass_handwheel()
	var mat_sign: StandardMaterial3D = F32Mats.blue_white_enamel_sign()
	var mat_red: StandardMaterial3D = F32Mats.hydraulic_status_red()
	var mat_green: StandardMaterial3D = F32Mats.hydraulic_status_green()

	# 0.50m 实心铸铁闸板与碰撞盒（10.0 × 4.4 × 0.50m）
	_add_box(_main_gate_body, "MainSluicePlate", Vector3(10.0, 4.4, 0.50), Vector3(0.0, 0.0, 0.0), mat_iron)
	_add_box_collider(_main_gate_body, "MainSluiceCol", Vector3(10.0, 4.4, 0.50), Vector3(0.0, 0.0, 0.0))

	# 弧形铸铁加强肋、丝杠与黄铜启闭手轮
	for rx in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		_add_box(_main_gate_body, "GateRib_%d" % int(rx), Vector3(0.24, 4.3, 0.68), Vector3(rx, 0.0, 0.0), mat_iron)
	for sx in [-3.2, 3.2]:
		_add_cylinder(_main_gate_body, "LiftScrew_%d" % int(sx * 10), 0.11, 5.2, Vector3(sx, 2.8, 0.0), Vector3.ZERO, mat_brass)
		_add_cylinder(_main_gate_body, "BrassHandwheel_%d" % int(sx * 10), 0.44, 0.12, Vector3(sx, 2.55, 0.36), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)

	# 法式蓝白珐琅编号牌与红绿液压状态灯
	_add_box(_main_gate_body, "EnamelDispatchPlate", Vector3(2.2, 0.72, 0.10), Vector3(0.0, 1.35, -0.32), mat_sign)
	_status_lamp_red = _add_box(_main_gate_body, "HydraulicStatusRed", Vector3(0.36, 0.36, 0.24), Vector3(-1.6, 2.45, -0.28), mat_red)
	_status_lamp_green = _add_box(_main_gate_body, "HydraulicStatusGreen", Vector3(0.36, 0.36, 0.24), Vector3(1.6, 2.45, -0.28), mat_green)


# ==============================================================================
# 几何构建：3. ab_weir_crest（跨渠检修桁车 / 活动堰顶桥，宽 1.20m 实心可走）
# ==============================================================================

func _build_weir_crest_gantry_body() -> void:
	_weir_crest_body = AnimatableBody3D.new()
	_weir_crest_body.name = "ab_weir_crest"
	_weir_crest_body.transform = Transform3D(Basis.IDENTITY, Vector3(HALL_CENTER_X, GANTRY_Y, _current_gantry_z))
	_weir_crest_body.sync_to_physics = true
	add_child(_weir_crest_body)

	var mat_crest: StandardMaterial3D = F32Mats.pale_granite_weir_crest()
	var mat_iron: StandardMaterial3D = F32Mats.black_cast_iron_gate()
	var mat_brass: StandardMaterial3D = F32Mats.brass_handwheel()
	var mat_lamp: StandardMaterial3D = F32Mats.warm_gas_lamp_glass()

	# 1.20m 宽实心可走堰顶桥面与 BoxShape3D 碰撞盒（16.0 × 0.42 × 1.20m）
	_add_box(_weir_crest_body, "WeirCrestWalkDeck", Vector3(GANTRY_WIDTH_X, 0.28, GANTRY_WALK_Z), Vector3(0.0, -0.14, 0.0), mat_crest)
	_add_box_collider(_weir_crest_body, "WeirCrestWalkCol", Vector3(GANTRY_WIDTH_X, 0.42, GANTRY_WALK_Z), Vector3(0.0, -0.21, 0.0))

	# 双侧铸铁桁架扶手与滑轮端梁
	for sz in [-GANTRY_WALK_Z * 0.5 + 0.06, GANTRY_WALK_Z * 0.5 - 0.06]:
		var s_tag: String = "N" if sz < 0.0 else "S"
		_add_box(_weir_crest_body, "GantryRailTop_%s" % s_tag, Vector3(GANTRY_WIDTH_X, 0.09, 0.09), Vector3(0.0, 1.05, sz), mat_iron)
		for px in [-7.5, -3.75, 0.0, 3.75, 7.5]:
			_add_box(_weir_crest_body, "GantryPost_%s_%d" % [s_tag, int(px * 10)], Vector3(0.09, 1.02, 0.09), Vector3(px, 0.52, sz), mat_iron)
	for ex in [-7.8, 7.8]:
		_add_box(_weir_crest_body, "GantryEndBogie_%d" % int(ex * 10), Vector3(0.55, 0.45, 1.8), Vector3(ex, -0.25, 0.0), mat_iron)

	# 中央黄铜调度绞盘与暖光煤气灯
	_add_cylinder(_weir_crest_body, "GantryDispatchWheel", 0.36, 0.14, Vector3(0.0, 0.92, -0.45), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)
	_add_box(_weir_crest_body, "GantryCenterLamp", Vector3(0.32, 0.40, 0.32), Vector3(0.0, 1.48, 0.54), mat_lamp)


# ==============================================================================
# 几何构建：4. SouthWestSluiceGateBody（南/西副分水闸）
# ==============================================================================

func _build_sw_sluice_gate_body() -> void:
	_sw_gate_body = AnimatableBody3D.new()
	_sw_gate_body.name = "SouthWestSluiceGateBody"
	_sw_gate_body.transform = Transform3D(Basis.IDENTITY, Vector3(HALL_CENTER_X, _current_sw_gate_y, SW_GATE_Z))
	_sw_gate_body.sync_to_physics = true
	add_child(_sw_gate_body)

	var mat_iron: StandardMaterial3D = F32Mats.black_cast_iron_gate()
	var mat_brass: StandardMaterial3D = F32Mats.brass_handwheel()

	_add_box(_sw_gate_body, "SWSluicePlate", Vector3(10.0, 4.4, 0.50), Vector3(0.0, 0.0, 0.0), mat_iron)
	_add_box_collider(_sw_gate_body, "SWSluiceCol", Vector3(10.0, 4.4, 0.50), Vector3(0.0, 0.0, 0.0))
	for sx in [-3.0, 3.0]:
		_add_cylinder(_sw_gate_body, "SWLiftScrew_%d" % int(sx * 10), 0.10, 4.8, Vector3(sx, 2.6, 0.0), Vector3.ZERO, mat_brass)


# ==============================================================================
# 几何构建：5. 分块暗渠与跌水幕水面（全关阴影，AABB <= 20m）
# ==============================================================================

func _build_tiled_water_and_curtain() -> void:
	var mat_water: StandardMaterial3D = F32Mats.dark_rushing_canal_water()
	_water_tile_n = _add_box(self, "CanalWaterTile_N", Vector3(12.0, 0.18, 14.0), Vector3(HALL_CENTER_X, _current_water_y, 12.0), mat_water)
	_water_tile_s = _add_box(self, "CanalWaterTile_S", Vector3(12.0, 0.18, 14.0), Vector3(HALL_CENTER_X, _current_water_y, 28.0), mat_water)
	_waterfall_curtain = _add_box(self, "WeirWaterfallCurtain", Vector3(9.6, 4.2, 0.24), Vector3(HALL_CENTER_X, -3.2, 20.0), mat_water)


# ==============================================================================
# 几何构建：6. 双安全袋 Area3D（SafetyPocket_SluiceGateBottom + SafetyPocket_TailraceCurrent）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_SluiceGateBottom：闸门底缘 0.6m 防挤压安全袋
	_pocket_gate_bottom = Area3D.new()
	_pocket_gate_bottom.name = "SafetyPocket_SluiceGateBottom"
	_pocket_gate_bottom.monitoring = true
	_pocket_gate_bottom.monitorable = false
	_pocket_gate_bottom.position = Vector3(HALL_CENTER_X, -3.8, MAIN_GATE_Z)
	add_child(_pocket_gate_bottom)

	var g_shape := BoxShape3D.new()
	g_shape.size = Vector3(10.4, 0.6, 1.2)
	var g_col := CollisionShape3D.new()
	g_col.name = "SluiceGateBottomShape"
	g_col.shape = g_shape
	_pocket_gate_bottom.add_child(g_col)

	_pocket_gate_bottom.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_TailraceCurrent：尾水急流安全区
	_pocket_tailrace = Area3D.new()
	_pocket_tailrace.name = "SafetyPocket_TailraceCurrent"
	_pocket_tailrace.monitoring = true
	_pocket_tailrace.monitorable = false
	_pocket_tailrace.position = Vector3(HALL_CENTER_X, -4.2, 32.0)
	add_child(_pocket_tailrace)

	var t_shape := BoxShape3D.new()
	t_shape.size = Vector3(12.0, 3.2, 10.0)
	var t_col := CollisionShape3D.new()
	t_col.name = "TailraceCurrentShape"
	t_col.shape = t_shape
	_pocket_tailrace.add_child(t_col)

	_pocket_tailrace.body_entered.connect(_on_safety_pocket_body_entered)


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
