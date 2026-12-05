@tool
class_name F17DerrickBasketAndPitWaterBusComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F17 · 同心阶梯露天采石场 (S10-03，44×44×20m) — 4 档悬臂运石吊篮、W3 坑底浮式驳台、
## 采坑水潭动态液面、吊篮下方防挤压安全区与四总线状态机复合体。
## Local origin (0, 0, 0) maps to F17 footprint [0..44] x [-12..8] x [0..44], center at (22, 0, 22).

const F17Mats := preload("res://levels/liminal_64/batch_03/f17/F17Materials.gd")

signal basket_phase_changed(phase: String, slot_idx: int, water_lvl: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum BasketPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const BASKET_SLOTS_Y: Array[float] = [-8.00, -4.00, 0.00, 4.00] # Q0..Q3, 4.0m step
const POOL_LEVELS_Y: Array[float] = [-11.60, -9.60, -7.60, -5.20] # W0..W3

const PIT_CENTER_X: float = 22.00
const PIT_CENTER_Z: float = 22.00
const BASKET_X: float = 16.00
const BASKET_Z: float = 22.00
const JIB_TOP_Y: float = 10.00

const PONTOON_X: float = 26.00
const PONTOON_Z: float = 22.00
const PONTOON_LOW_Y: float = -8.00
const PONTOON_FLOOD_Y: float = -4.00

const TELEGRAPH_DURATION_S: float = 0.55
const STEP_DURATION_S: float = 2.20
const DWELL_DURATION_S: float = 2.20

@export_group("Variant State")
@export_enum("A_Canonical", "B_FloodedPitBasketQ2", "C_AxiomRockslideChute") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					basket_slot = 2
					water_tier = 3
					overflow_active = true
				elif variant_mode == 2:
					basket_slot = 0
					water_tier = 0
					overflow_active = false
				else:
					basket_slot = 0
					water_tier = 0
					overflow_active = false
				mesh_changed()

@export_range(0, 3) var basket_slot: int = 0:
	set(v):
		var clamped := clampi(v, 0, 3)
		if basket_slot != clamped:
			basket_slot = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export_range(0, 3) var water_tier: int = 0:
	set(v):
		var clamped := clampi(v, 0, 3)
		if water_tier != clamped:
			water_tier = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var overflow_active: bool = false:
	set(v):
		if overflow_active != v:
			overflow_active = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("Runtime Bus State")
@export_range(0, 3, 1) var pressure_tier: int = 0

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var basket_phase: int = BasketPhase.LOCKED
var _phase_timer: float = 0.0
var _target_slot: int = 0
var _emit_w2_q2_on_finish: bool = false

var _start_basket_y: float = -8.00
var _end_basket_y: float = -8.00
var _current_basket_y: float = -8.00
var _current_pontoon_y: float = PONTOON_LOW_Y
var _target_pontoon_y: float = PONTOON_LOW_Y
var _current_water_y: float = -11.60
var _target_water_y: float = -11.60

var _basket_body: AnimatableBody3D = null
var _hoist_cable: MeshInstance3D = null
var _pontoon_body: AnimatableBody3D = null
var _water_surface: MeshInstance3D = null
var _overflow_water: MeshInstance3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("CantileverStoneBasketBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_target_slot = clampi(basket_slot, 0, 3)
	_current_basket_y = BASKET_SLOTS_Y[_target_slot]
	_current_water_y = POOL_LEVELS_Y[clampi(water_tier, 0, 3)]
	_target_water_y = _current_water_y
	_current_pontoon_y = PONTOON_FLOOD_Y if (water_tier >= 3) else PONTOON_LOW_Y
	_target_pontoon_y = _current_pontoon_y

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, basket_slot, water_tier, overflow_active]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(10.0, 0.0, 10.0)),
		to_plan(Vector3(34.0, 0.0, 10.0)),
		to_plan(Vector3(34.0, 0.0, 34.0)),
		to_plan(Vector3(10.0, 0.0, 34.0)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_basket_body = null
	_hoist_cable = null
	_pontoon_body = null
	_water_surface = null
	_overflow_water = null
	_safety_area = null

	_sync_state_from_exports()
	_build_derrick_jib_and_overflow_flume()
	_build_cantilever_stone_basket()
	_build_floating_quarry_pontoon()
	_build_quarry_pool_water_surface()
	_build_safety_pocket_derrick_under()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_basket_body = get_node_or_null("CantileverStoneBasketBody") as AnimatableBody3D
	_pontoon_body = get_node_or_null("FloatingQuarryPontoonBody") as AnimatableBody3D
	if _basket_body != null:
		_basket_body.sync_to_physics = true
	if _pontoon_body != null:
		_pontoon_body.sync_to_physics = true
	_hoist_cable = get_node_or_null("DerrickHoistCable") as MeshInstance3D
	_water_surface = get_node_or_null("QuarryPoolWaterSurface") as MeshInstance3D
	_overflow_water = get_node_or_null("RimOverflowWaterStrip") as MeshInstance3D
	_safety_area = get_node_or_null("SafetyPocket_DerrickUnder") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_derrick_entered):
		_safety_area.body_entered.connect(_on_safety_derrick_entered)

# ── 四总线公开触发接口 ────────────────────────────────────────────────────────────

## 1. WaterBus 驱动：W3 托浮驳台开溢流发 W3->F18；W2 升吊篮 Q2 发 W2->F18 & W1->F11；W0 干涸锁 Q0 发 W0->F18
func apply_water_bus(tier: int) -> void:
	water_tier = clampi(tier, 0, 3)
	_target_water_y = POOL_LEVELS_Y[water_tier]
	if water_tier >= 3:
		overflow_active = true
		_target_pontoon_y = PONTOON_FLOOD_Y
		basket_phase_changed.emit(PHASE_NAMES[basket_phase], basket_slot, water_tier)
		bus_output_emitted.emit("WaterBus", "W3", "F18")
	elif water_tier == 2:
		overflow_active = false
		_target_pontoon_y = PONTOON_LOW_Y
		_begin_basket_transition(2, true)
	elif water_tier <= 0:
		overflow_active = false
		_target_pontoon_y = PONTOON_LOW_Y
		_begin_basket_transition(0, false)
		bus_output_emitted.emit("WaterBus", "W0", "F18")
	else:
		overflow_active = false
		_target_pontoon_y = PONTOON_LOW_Y
		basket_phase_changed.emit(PHASE_NAMES[basket_phase], basket_slot, water_tier)

## 2. PressureBus 驱动：记录 pressure_tier
func apply_pressure_bus(tier: int) -> void:
	pressure_tier = clampi(tier, 0, 3)

func _begin_basket_transition(desired_slot: int, emit_w2_q2: bool) -> void:
	_target_slot = clampi(desired_slot, 0, 3)
	_emit_w2_q2_on_finish = emit_w2_q2
	_start_basket_y = _current_basket_y
	_end_basket_y = BASKET_SLOTS_Y[_target_slot]
	_phase_timer = 0.0
	_set_phase(BasketPhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	basket_phase = new_phase
	basket_phase_changed.emit(PHASE_NAMES[basket_phase], basket_slot, water_tier)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	var env_moved := false
	if not is_equal_approx(_current_water_y, _target_water_y):
		_current_water_y = move_toward(_current_water_y, _target_water_y, 2.0 * delta)
		env_moved = true
	if not is_equal_approx(_current_pontoon_y, _target_pontoon_y):
		_current_pontoon_y = move_toward(_current_pontoon_y, _target_pontoon_y, 2.0 * delta)
		env_moved = true
	if env_moved:
		_apply_transforms()

	match basket_phase:
		BasketPhase.LOCKED:
			pass
		BasketPhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(BasketPhase.STEP_TRANSIT)
		BasketPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_current_basket_y = lerpf(_start_basket_y, _end_basket_y, s)
			_apply_transforms()
			if u >= 1.0:
				basket_slot = _target_slot
				_current_basket_y = _end_basket_y
				_apply_transforms()
				if _emit_w2_q2_on_finish and basket_slot == 2:
					_emit_w2_q2_on_finish = false
					bus_output_emitted.emit("WaterBus", "W2", "F18")
					bus_output_emitted.emit("WaterBus", "W1", "F11")
				_phase_timer = 0.0
				_set_phase(BasketPhase.DWELL_LOCK)
		BasketPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(BasketPhase.LOCKED)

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
	if _basket_body == null:
		_rebind_existing_nodes()
	if _basket_body != null:
		_basket_body.position = Vector3(BASKET_X, _current_basket_y, BASKET_Z)
	if _hoist_cable != null and _hoist_cable.mesh is CylinderMesh:
		var top_y := _current_basket_y + 2.55
		var cable_len := maxf(0.5, JIB_TOP_Y - top_y)
		(_hoist_cable.mesh as CylinderMesh).height = cable_len
		_hoist_cable.position = Vector3(BASKET_X, top_y + cable_len * 0.5, BASKET_Z)
	if _pontoon_body != null:
		_pontoon_body.position = Vector3(PONTOON_X, _current_pontoon_y, PONTOON_Z)
	if _water_surface != null:
		_water_surface.position = Vector3(PIT_CENTER_X, _current_water_y, PIT_CENTER_Z)
	if _overflow_water != null:
		_overflow_water.visible = overflow_active

# ── 1. 人字扒杆悬臂、提升钢索与坑口溢流渠 ──────────────────────────────────────────

func _build_derrick_jib_and_overflow_flume() -> void:
	var timber := F17Mats.tarred_derrick_timber()
	var iron := F17Mats.cast_iron_flume()
	var brass := F17Mats.brass_winch_handle()
	var water := F17Mats.quarry_pool_water()

	var grp := Node3D.new()
	grp.name = "DerrickJibAndFlume"
	add_child(grp)

	# 扒杆立柱 + 斜伸悬臂梁至 (16.0, 10.0, 22.0)
	var mast := _make_box("DerrickMainMast", Vector3(0.65, 16.0, 0.65), timber)
	mast.position = Vector3(8.5, 4.0, BASKET_Z)
	grp.add_child(mast)

	var boom := _make_box("DerrickCantileverBoom", Vector3(9.2, 0.45, 0.45), timber)
	boom.position = Vector3(12.4, 8.6, BASKET_Z)
	boom.rotation_degrees = Vector3(0.0, 0.0, 18.0)
	grp.add_child(boom)

	var pulley := _make_cyl("JibTipPulley", 0.42, 0.24, brass)
	pulley.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	pulley.position = Vector3(BASKET_X, JIB_TOP_Y, BASKET_Z)
	grp.add_child(pulley)

	# 坑口铸铁溢流渠与溢流水带
	var flume := _make_box("RimOverflowFlume", Vector3(12.0, 0.48, 1.40), iron)
	flume.position = Vector3(22.0, 4.2, 6.0)
	grp.add_child(flume)

	var ov_water := _make_box("RimOverflowWaterStrip", Vector3(11.6, 0.14, 1.05), water)
	ov_water.position = Vector3(22.0, 4.46, 6.0)
	ov_water.visible = overflow_active
	add_child(ov_water)
	_overflow_water = ov_water

	# 实时伸缩吊缆
	var cable := _make_cyl("DerrickHoistCable", 0.055, 14.0, iron)
	cable.position = Vector3(BASKET_X, 2.0, BASKET_Z)
	add_child(cable)
	_hoist_cable = cable

# ── 2. CantileverStoneBasketBody（悬臂运石吊篮平台，Q0..Q3 每步 4m） ─────────────────

func _build_cantilever_stone_basket() -> void:
	var timber := F17Mats.tarred_derrick_timber()
	var stone := F17Mats.stone_dust_bench()
	var edge := F17Mats.fresh_chiseled_edge()
	var iron := F17Mats.cast_iron_flume()
	var brass := F17Mats.brass_winch_handle()

	var body := AnimatableBody3D.new()
	body.name = "CantileverStoneBasketBody"
	body.sync_to_physics = true
	body.position = Vector3(BASKET_X, _current_basket_y, BASKET_Z)

	var bw := 3.40
	var bd := 3.40

	var chassis := _make_box("BasketIronBase", Vector3(bw, 0.30, bd), iron)
	chassis.position = Vector3(0.0, -0.15, 0.0)
	body.add_child(chassis)

	var deck := _make_box("BasketStoneDeck", Vector3(bw - 0.16, 0.10, bd - 0.16), stone)
	deck.position = Vector3(0.0, 0.02, 0.0)
	body.add_child(deck)

	for s_sign in [-1.0, 1.0]:
		var lip := _make_box("BasketEdge_%d" % int(s_sign), Vector3(bw, 0.06, 0.18), edge)
		lip.position = Vector3(0.0, 0.04, s_sign * (bd * 0.5 - 0.09))
		body.add_child(lip)

		var crib := _make_box("BasketTimberCrib_%d" % int(s_sign), Vector3(0.14, 0.72, bd - 0.12), timber)
		crib.position = Vector3(s_sign * (bw * 0.5 - 0.07), 0.36, 0.0)
		body.add_child(crib)

	# 4 根斜拉吊索汇聚至顶部黄铜吊环
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var sling := _make_cyl("BasketSling_%d_%d" % [int(sx), int(sz)], 0.032, 2.8, iron)
			sling.position = Vector3(sx * 0.85, 1.35, sz * 0.85)
			sling.rotation_degrees = Vector3(-sz * 22.0, 0.0, sx * 22.0)
			body.add_child(sling)

	var ring := _make_cyl("BasketBrassShackle", 0.16, 0.32, brass)
	ring.position = Vector3(0.0, 2.55, 0.0)
	body.add_child(ring)

	var col := CollisionShape3D.new()
	col.name = "Col_StoneBasket"
	var shape := BoxShape3D.new()
	shape.size = Vector3(bw, 0.40, bd)
	col.shape = shape
	col.position = Vector3(0.0, -0.15, 0.0)
	body.add_child(col)

	add_child(body)
	_basket_body = body

# ── 3. FloatingQuarryPontoonBody（坑底浮式石料驳台，W3 由 -8m 浮至 -4m） ──────────────

func _build_floating_quarry_pontoon() -> void:
	var iron := F17Mats.cast_iron_flume()
	var timber := F17Mats.tarred_derrick_timber()
	var edge := F17Mats.fresh_chiseled_edge()

	var body := AnimatableBody3D.new()
	body.name = "FloatingQuarryPontoonBody"
	body.sync_to_physics = true
	body.position = Vector3(PONTOON_X, _current_pontoon_y, PONTOON_Z)

	var floats := _make_box("PontoonIronFloats", Vector3(5.4, 0.48, 4.0), iron)
	floats.position = Vector3(0.0, -0.34, 0.0)
	body.add_child(floats)

	var deck := _make_box("PontoonTimberDeck", Vector3(5.6, 0.16, 4.2), timber)
	deck.position = Vector3(0.0, -0.08, 0.0)
	body.add_child(deck)

	for z_sign in [-1.0, 1.0]:
		var lip := _make_box("PontoonEdge_%d" % int(z_sign), Vector3(5.6, 0.06, 0.22), edge)
		lip.position = Vector3(0.0, 0.01, z_sign * 1.99)
		body.add_child(lip)

	var col := CollisionShape3D.new()
	col.name = "Col_QuarryPontoon"
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.64, 0.66, 4.24)
	col.shape = shape
	col.position = Vector3(0.0, -0.33, 0.0)
	body.add_child(col)

	add_child(body)
	_pontoon_body = body

# ── 4. QuarryPoolWaterSurface（坑底水潭液面，cast_shadow = OFF） ─────────────────────

func _build_quarry_pool_water_surface() -> void:
	var water := _make_box("QuarryPoolWaterSurface", Vector3(22.0, 0.08, 22.0), F17Mats.quarry_pool_water())
	water.position = Vector3(PIT_CENTER_X, _current_water_y, PIT_CENTER_Z)
	add_child(water)
	_water_surface = water

# ── 5. 吊篮下方 0.6m 挤压弹出安全区 Area3D（SafetyPocket_DerrickUnder） ────────────────

func _build_safety_pocket_derrick_under() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_DerrickUnder"
	area.monitoring = true
	area.monitorable = false

	var col := CollisionShape3D.new()
	col.name = "DerrickUnderCrushZone"
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.8, 0.60, 3.8)
	col.shape = shape
	col.position = Vector3(BASKET_X, -8.50, BASKET_Z)
	area.add_child(col)

	area.body_entered.connect(_on_safety_derrick_entered)
	add_child(area)
	_safety_area = area

func _on_safety_derrick_entered(body: Node3D) -> void:
	if body == null or body == _basket_body or body == _pontoon_body:
		return
	safety_pocket_entered.emit(body)

# ── 几何辅助（全关多余阴影） ──────────────────────────────────────────────────────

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
	cm.radial_segments = 14
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
