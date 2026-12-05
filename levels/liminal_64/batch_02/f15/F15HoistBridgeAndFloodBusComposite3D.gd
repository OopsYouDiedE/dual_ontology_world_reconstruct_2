@tool
class_name F15HoistBridgeAndFloodBusComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F15 · 爱丁堡叠层坡地石屋 (S07-01，24×28×24m) — 4 级叠层铸铁配重货梯、
## W3 洪峰浮式石板桥、暗巷动态水位面、货梯井底防挤压区与四总线状态机复合体。
## Local origin (0, 0, 0) maps to F15 footprint [0..24] x [-8..16] x [0..28].

const F15Mats := preload("res://levels/liminal_64/batch_02/f15/F15Materials.gd")

signal hoist_phase_changed(phase: String, slot_idx: int, water_lvl: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum HoistPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const LIFT_SLOTS_Y: Array[float] = [-4.00, 0.00, 4.00, 8.00] # S0..S3, 4.0m step
const WATER_LEVELS_Y: Array[float] = [-4.60, -3.40, -2.20, -0.60] # W0..W3

const LIFT_X: float = 9.50
const LIFT_Z: float = 14.00
const BRIDGE_X: float = 12.00
const BRIDGE_Z: float = 10.00
const BRIDGE_LOW_Y: float = -2.00
const BRIDGE_FLOOD_Y: float = 3.60

const TELEGRAPH_DURATION_S: float = 0.55
const STEP_DURATION_S: float = 2.20
const DWELL_DURATION_S: float = 2.00

@export_group("Variant State")
@export_enum("A_Canonical", "B_FloodPeakFloatingBridge", "C_DoubleLoopCellarCut") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					lift_slot = 3
					water_tier = 3
					floodgate_open = true
				elif variant_mode == 2:
					lift_slot = 0
					water_tier = 0
					floodgate_open = false
				else:
					lift_slot = 0
					water_tier = 0
					floodgate_open = false
				mesh_changed()

@export_range(0, 3) var lift_slot: int = 0:
	set(v):
		var clamped := clampi(v, 0, 3)
		if lift_slot != clamped:
			lift_slot = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export_range(0, 3) var water_tier: int = 0:
	set(v):
		var clamped := clampi(v, 0, 3)
		if water_tier != clamped:
			water_tier = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var floodgate_open: bool = false:
	set(v):
		if floodgate_open != v:
			floodgate_open = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var hoist_phase: int = HoistPhase.LOCKED
var _phase_timer: float = 0.0
var _target_slot: int = 0
var _emit_mode_on_finish: String = "" # "W2_TO_F16_W1" | "W3_FLOOD" | ""

var _start_lift_y: float = -4.00
var _end_lift_y: float = -4.00
var _current_lift_y: float = -4.00
var _current_bridge_y: float = BRIDGE_LOW_Y
var _target_bridge_y: float = BRIDGE_LOW_Y
var _current_water_y: float = -4.60
var _target_water_y: float = -4.60

var _lift_body: AnimatableBody3D = null
var _counterweight_mesh: MeshInstance3D = null
var _floating_bridge: AnimatableBody3D = null
var _water_surface: MeshInstance3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("CounterweightFreightLiftBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_target_slot = clampi(lift_slot, 0, 3)
	_current_lift_y = LIFT_SLOTS_Y[_target_slot]
	_current_water_y = WATER_LEVELS_Y[clampi(water_tier, 0, 3)]
	_target_water_y = _current_water_y
	_current_bridge_y = BRIDGE_FLOOD_Y if (water_tier >= 3) else BRIDGE_LOW_Y
	_target_bridge_y = _current_bridge_y

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, lift_slot, water_tier, floodgate_open]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(6.0, 0.0, 6.0)),
		to_plan(Vector3(18.0, 0.0, 6.0)),
		to_plan(Vector3(18.0, 0.0, 20.0)),
		to_plan(Vector3(6.0, 0.0, 20.0)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_lift_body = null
	_counterweight_mesh = null
	_floating_bridge = null
	_water_surface = null
	_safety_area = null

	_sync_state_from_exports()
	_build_hoist_shaft_and_culvert()
	_build_counterweight_freight_lift()
	_build_floating_slab_bridge()
	_build_close_water_surface()
	_build_safety_pocket_hoist_well()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_lift_body = get_node_or_null("CounterweightFreightLiftBody") as AnimatableBody3D
	_floating_bridge = get_node_or_null("FloatingSlabBridgeBody") as AnimatableBody3D
	if _lift_body != null:
		_lift_body.sync_to_physics = true
	if _floating_bridge != null:
		_floating_bridge.sync_to_physics = true
	_counterweight_mesh = get_node_or_null("RedBalanceCounterweight") as MeshInstance3D
	_water_surface = get_node_or_null("CloseWaterSurface") as MeshInstance3D
	_safety_area = get_node_or_null("SafetyPocket_HoistWell") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_hoist_well_entered):
		_safety_area.body_entered.connect(_on_safety_hoist_well_entered)

# ── 四总线公开触发接口 ────────────────────────────────────────────────────────────

## 1. WaterBus 驱动：W2 抬货梯 S2 发射 W1->F16；W3 抬货梯 S3 + 浮桥通中层 + 开泄洪门并发射 W3->F16 & W2->F04
func apply_water_bus(tier: int) -> void:
	water_tier = clampi(tier, 0, 3)
	_target_water_y = WATER_LEVELS_Y[water_tier]
	if water_tier == 2:
		_target_bridge_y = BRIDGE_LOW_Y
		_begin_lift_transition(2, "W2_TO_F16_W1")
	elif water_tier >= 3:
		floodgate_open = true
		_target_bridge_y = BRIDGE_FLOOD_Y
		_begin_lift_transition(3, "W3_FLOOD")
	else:
		_target_bridge_y = BRIDGE_LOW_Y
		hoist_phase_changed.emit(PHASE_NAMES[hoist_phase], lift_slot, water_tier)

## 2. PressureBus 驱动：F11 送 P2 虹吸排水 -> 排空 W0、货梯锁底 S0、开放干地窖并发射 W0->F16
func apply_pressure_bus(tier: int) -> void:
	if tier >= 2:
		water_tier = 0
		floodgate_open = false
		_target_water_y = WATER_LEVELS_Y[0]
		_target_bridge_y = BRIDGE_LOW_Y
		_begin_lift_transition(0, "")
		bus_output_emitted.emit("WaterBus", "W0", "F16")

func _begin_lift_transition(desired_slot: int, emit_mode: String) -> void:
	_target_slot = clampi(desired_slot, 0, 3)
	_emit_mode_on_finish = emit_mode
	_start_lift_y = _current_lift_y
	_end_lift_y = LIFT_SLOTS_Y[_target_slot]
	_phase_timer = 0.0
	_set_phase(HoistPhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	hoist_phase = new_phase
	hoist_phase_changed.emit(PHASE_NAMES[hoist_phase], lift_slot, water_tier)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	var env_moved := false
	if not is_equal_approx(_current_water_y, _target_water_y):
		_current_water_y = move_toward(_current_water_y, _target_water_y, 1.8 * delta)
		env_moved = true
	if not is_equal_approx(_current_bridge_y, _target_bridge_y):
		_current_bridge_y = move_toward(_current_bridge_y, _target_bridge_y, 2.2 * delta)
		env_moved = true
	if env_moved:
		_apply_transforms()

	match hoist_phase:
		HoistPhase.LOCKED:
			pass
		HoistPhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(HoistPhase.STEP_TRANSIT)
		HoistPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_current_lift_y = lerpf(_start_lift_y, _end_lift_y, s)
			_apply_transforms()
			if u >= 1.0:
				lift_slot = _target_slot
				_current_lift_y = _end_lift_y
				_apply_transforms()
				if _emit_mode_on_finish == "W2_TO_F16_W1":
					_emit_mode_on_finish = ""
					bus_output_emitted.emit("WaterBus", "W1", "F16")
				elif _emit_mode_on_finish == "W3_FLOOD":
					_emit_mode_on_finish = ""
					bus_output_emitted.emit("WaterBus", "W3", "F16")
					bus_output_emitted.emit("WaterBus", "W2", "F04")
				_phase_timer = 0.0
				_set_phase(HoistPhase.DWELL_LOCK)
		HoistPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(HoistPhase.LOCKED)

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
	if _lift_body == null:
		_rebind_existing_nodes()
	if _lift_body != null:
		_lift_body.position = Vector3(LIFT_X, _current_lift_y, LIFT_Z)
	if _counterweight_mesh != null:
		_counterweight_mesh.position = Vector3(LIFT_X - 1.85, 4.0 - _current_lift_y, LIFT_Z)
	if _floating_bridge != null:
		_floating_bridge.position = Vector3(BRIDGE_X, _current_bridge_y, BRIDGE_Z)
	if _water_surface != null:
		_water_surface.position = Vector3(BRIDGE_X, _current_water_y, 12.0)

# ── 1. 货梯井架、红色平衡锤与青铜暗渠固定件 ─────────────────────────────────────────

func _build_hoist_shaft_and_culvert() -> void:
	var iron := F15Mats.black_cast_iron_stair()
	var brass := F15Mats.brass_lamp_valve()
	var culvert := F15Mats.bronze_culvert()
	var red_cw := F15Mats.red_counterweight()

	var grp := Node3D.new()
	grp.name = "HoistShaftHardware"
	add_child(grp)

	for sx in [-1.42, 1.42]:
		var guide := _make_box("HoistGuide_%.2f" % sx, Vector3(0.14, 18.0, 0.16), iron)
		guide.position = Vector3(LIFT_X + sx, 3.5, LIFT_Z)
		grp.add_child(guide)

	var sheave := _make_cyl("HoistTopWinch", 0.52, 0.45, brass)
	sheave.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	sheave.position = Vector3(LIFT_X, 13.0, LIFT_Z)
	grp.add_child(sheave)

	# 陡坡明敷青铜暗渠导水槽
	var flume := _make_box("BronzeFlumeConduit", Vector3(1.2, 0.65, 16.0), culvert)
	flume.position = Vector3(16.2, -1.8, 12.0)
	grp.add_child(flume)

	# 窗洞悬红色平衡锤指示层位
	var cw := _make_box("RedBalanceCounterweight", Vector3(0.55, 1.40, 0.55), red_cw)
	cw.position = Vector3(LIFT_X - 1.85, 4.0 - _current_lift_y, LIFT_Z)
	add_child(cw)
	_counterweight_mesh = cw

# ── 2. CounterweightFreightLiftBody（叠层铸铁配重货梯，S0..S3 每步 4m） ───────────────

func _build_counterweight_freight_lift() -> void:
	var iron := F15Mats.black_cast_iron_stair()
	var cobble := F15Mats.rain_granite_cobble()
	var coping := F15Mats.honed_sandstone_coping()
	var brass := F15Mats.brass_lamp_valve()

	var body := AnimatableBody3D.new()
	body.name = "CounterweightFreightLiftBody"
	body.sync_to_physics = true
	body.position = Vector3(LIFT_X, _current_lift_y, LIFT_Z)

	var lw := 2.60
	var ld := 2.60
	var lh := 3.00

	var chassis := _make_box("LiftIronChassis", Vector3(lw, 0.34, ld), iron)
	chassis.position = Vector3(0.0, -0.17, 0.0)
	body.add_child(chassis)

	var deck := _make_box("LiftGraniteDeck", Vector3(lw - 0.14, 0.08, ld - 0.14), cobble)
	deck.position = Vector3(0.0, 0.02, 0.0)
	body.add_child(deck)

	for z_sign in [-1.0, 1.0]:
		var lip := _make_box("LiftSandstoneLip_%d" % int(z_sign), Vector3(lw - 0.10, 0.05, 0.16), coping)
		lip.position = Vector3(0.0, 0.03, z_sign * (ld * 0.5 - 0.08))
		body.add_child(lip)

	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var post := _make_box("LiftPost_%d_%d" % [int(sx), int(sz)], Vector3(0.12, lh, 0.12), iron)
			post.position = Vector3(sx * (lw * 0.5 - 0.06), lh * 0.5, sz * (ld * 0.5 - 0.06))
			body.add_child(post)

		var side_rail := _make_box("LiftSideGuard_%d" % int(sx), Vector3(0.08, 1.15, ld - 0.12), iron)
		side_rail.position = Vector3(sx * (lw * 0.5 - 0.06), 0.60, 0.0)
		body.add_child(side_rail)

	var top_beam := _make_box("LiftTopYoke", Vector3(lw + 0.08, 0.20, 0.42), iron)
	top_beam.position = Vector3(0.0, lh + 0.10, 0.0)
	body.add_child(top_beam)

	var shackle := _make_cyl("LiftBrassShackle", 0.14, 0.32, brass)
	shackle.position = Vector3(0.0, lh + 0.32, 0.0)
	body.add_child(shackle)

	_add_box_col(body, "Col_LiftFloor", Vector3(lw, 0.42, ld), Vector3(0.0, -0.21, 0.0))
	_add_box_col(body, "Col_LiftWallL", Vector3(0.12, lh, ld), Vector3(-(lw * 0.5 - 0.06), lh * 0.5, 0.0))
	_add_box_col(body, "Col_LiftWallR", Vector3(0.12, lh, ld), Vector3(lw * 0.5 - 0.06, lh * 0.5, 0.0))

	add_child(body)
	_lift_body = body

# ── 3. FloatingSlabBridgeBody（中央暗巷浮式石板桥，y=-2.0 <-> +3.6m） ─────────────────

func _build_floating_slab_bridge() -> void:
	var culvert := F15Mats.bronze_culvert()
	var cobble := F15Mats.rain_granite_cobble()
	var coping := F15Mats.honed_sandstone_coping()

	var body := AnimatableBody3D.new()
	body.name = "FloatingSlabBridgeBody"
	body.sync_to_physics = true
	body.position = Vector3(BRIDGE_X, _current_bridge_y, BRIDGE_Z)

	var pontoon := _make_box("BridgeBronzePontoon", Vector3(6.2, 0.40, 2.4), culvert)
	pontoon.position = Vector3(0.0, -0.28, 0.0)
	body.add_child(pontoon)

	var slab := _make_box("BridgeStoneSlab", Vector3(6.4, 0.16, 2.6), cobble)
	slab.position = Vector3(0.0, -0.08, 0.0)
	body.add_child(slab)

	for z_sign in [-1.0, 1.0]:
		var edge := _make_box("BridgeCoping_%d" % int(z_sign), Vector3(6.4, 0.06, 0.22), coping)
		edge.position = Vector3(0.0, 0.01, z_sign * 1.19)
		body.add_child(edge)

	_add_box_col(body, "Col_FloatingBridge", Vector3(6.44, 0.56, 2.64), Vector3(0.0, -0.28, 0.0))

	add_child(body)
	_floating_bridge = body

# ── 4. CloseWaterSurface（暗巷水位面，cast_shadow = OFF） ───────────────────────────

func _build_close_water_surface() -> void:
	var water := _make_box("CloseWaterSurface", Vector3(18.0, 0.08, 20.0), F15Mats.close_flood_water())
	water.position = Vector3(BRIDGE_X, _current_water_y, 12.0)
	add_child(water)
	_water_surface = water

# ── 5. 货梯井底防挤压安全区 Area3D（SafetyPocket_HoistWell） ────────────────────────

func _build_safety_pocket_hoist_well() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_HoistWell"
	area.monitoring = true
	area.monitorable = false

	var col := CollisionShape3D.new()
	col.name = "HoistWellSumpZone"
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.2, 1.8, 3.2)
	col.shape = shape
	col.position = Vector3(LIFT_X, -5.2, LIFT_Z)
	area.add_child(col)

	area.body_entered.connect(_on_safety_hoist_well_entered)
	add_child(area)
	_safety_area = area

func _on_safety_hoist_well_entered(body: Node3D) -> void:
	if body == null or body == _lift_body or body == _floating_bridge:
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
