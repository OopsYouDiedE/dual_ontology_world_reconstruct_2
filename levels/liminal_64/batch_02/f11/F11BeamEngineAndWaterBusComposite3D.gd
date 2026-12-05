@tool
class_name F11BeamEngineAndWaterBusComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F11 · 克罗斯内斯蒸汽泵站“铸铁大教堂” (S05-04，24×32×24m) — 四联 12m 赭红铸铁蒸汽摇臂总成、
## 巨型铸铁飞轮、E-1 泵井动态液面、下压死点安全区与四总线动力水头中枢状态机复合体。
## Local origin (0, 0, 0) maps to F11 footprint [0..24] x [-4..20] x [0..32], center at (12, 0, 16).

const F11Mats := preload("res://levels/liminal_64/batch_02/f11/F11Materials.gd")

signal beam_phase_changed(phase: String, stroke_idx: int, water_lvl: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum BeamPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const STROKE_OFFSETS_Y: Array[float] = [0.00, 1.33, 2.66, 4.00] # S0..S3
const WATER_LEVELS_Y: Array[float] = [-3.80, -2.60, -1.40, 0.20] # W0..W3

const HALL_CENTER_X: float = 12.00
const HALL_CENTER_Z: float = 16.00
const BEAM_BASE_Y: float = 6.00
const FLYWHEEL_Y: float = 4.00
const FLYWHEEL_R: float = 4.20

const TELEGRAPH_DURATION_S: float = 0.60
const STEP_DURATION_S: float = 2.40
const DWELL_DURATION_S: float = 2.50

@export_group("Variant State")
@export_enum("A_Canonical", "B_FullPumpWaterW3", "C_CyanFlameValveBlast") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					stroke_slot = 3
					water_tier = 3
					pressure_tier = 3
				elif variant_mode == 2:
					stroke_slot = 0
					water_tier = 0
					pressure_tier = 0
				else:
					stroke_slot = 1
					water_tier = 1
					pressure_tier = 1
				mesh_changed()

@export_range(0, 3) var stroke_slot: int = 1:
	set(v):
		var clamped := clampi(v, 0, 3)
		if stroke_slot != clamped:
			stroke_slot = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export_range(0, 3) var water_tier: int = 1:
	set(v):
		var clamped := clampi(v, 0, 3)
		if water_tier != clamped:
			water_tier = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export_range(0, 3) var pressure_tier: int = 1:
	set(v):
		var clamped := clampi(v, 0, 3)
		if pressure_tier != clamped:
			pressure_tier = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var beam_phase: int = BeamPhase.LOCKED
var _phase_timer: float = 0.0
var _target_stroke: int = 1
var _target_water_tier: int = 1
var _emit_full_pump_on_finish: bool = false
var _last_clock_pulse: String = ""

var _start_stroke_y: float = 1.33
var _end_stroke_y: float = 1.33
var _current_stroke_y: float = 1.33
var _current_water_y: float = -2.60
var _target_water_y: float = -2.60
var _current_flywheel_angle: float = 0.0
var _target_flywheel_angle: float = 0.0

var _beam_body: AnimatableBody3D = null
var _flywheel_body: AnimatableBody3D = null
var _water_surface: MeshInstance3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("RockerBeamAssemblyBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_target_stroke = clampi(stroke_slot, 0, 3)
	_target_water_tier = clampi(water_tier, 0, 3)
	_current_stroke_y = STROKE_OFFSETS_Y[_target_stroke]
	_current_water_y = WATER_LEVELS_Y[_target_water_tier]
	_target_water_y = _current_water_y

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, stroke_slot, water_tier, pressure_tier]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(3.0, 0.0, 4.0)),
		to_plan(Vector3(21.0, 0.0, 4.0)),
		to_plan(Vector3(21.0, 0.0, 28.0)),
		to_plan(Vector3(3.0, 0.0, 28.0)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_beam_body = null
	_flywheel_body = null
	_water_surface = null
	_safety_area = null

	_sync_state_from_exports()
	_build_engine_pedestals_and_valves()
	_build_rocker_beam_assembly()
	_build_flywheel_rotor()
	_build_wet_well_water_surface()
	_build_safety_pocket_dead_center()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_beam_body = get_node_or_null("RockerBeamAssemblyBody") as AnimatableBody3D
	_flywheel_body = get_node_or_null("FlywheelRotorBody") as AnimatableBody3D
	if _beam_body != null:
		_beam_body.sync_to_physics = true
	if _flywheel_body != null:
		_flywheel_body.sync_to_physics = true
	_water_surface = get_node_or_null("WetWellWaterSurface") as MeshInstance3D
	_safety_area = get_node_or_null("SafetyPocket_DeadCenter") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_dead_center_entered):
		_safety_area.body_entered.connect(_on_safety_dead_center_entered)

# ── 四总线公开触发接口 ────────────────────────────────────────────────────────────

## 1. WaterBus 驱动：W2 回水满载 -> 摇臂步进抬至 S3(+4.0m)、底坑淹至 W2，到位发射 W3->F12 & P3->F10
func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	if clamped >= 2:
		_target_water_tier = 2
		_target_water_y = WATER_LEVELS_Y[2]
		_begin_stroke_transition(3, true)
	else:
		water_tier = clamped
		_target_water_tier = clamped
		_target_water_y = WATER_LEVELS_Y[clamped]
		beam_phase_changed.emit(PHASE_NAMES[beam_phase], stroke_slot, water_tier)

## 2. PressureBus 驱动：P1 锁中位 S1 成水平桥并发射 P2->F15 & W2->F12；P0 沉降 S0 排空 W0 并发射 P0->F10 & W0->F04
func apply_pressure_bus(tier: int) -> void:
	pressure_tier = clampi(tier, 0, 3)
	if pressure_tier == 1:
		_begin_stroke_transition(1, false)
		bus_output_emitted.emit("PressureBus", "P2", "F15")
		bus_output_emitted.emit("WaterBus", "W2", "F12")
	elif pressure_tier <= 0:
		_target_water_tier = 0
		_target_water_y = WATER_LEVELS_Y[0]
		_begin_stroke_transition(0, false)
		bus_output_emitted.emit("PressureBus", "P0", "F10")
		bus_output_emitted.emit("WaterBus", "W0", "F04")

## 3. ClockPulse 驱动：记录脉冲并微调飞轮相位
func apply_clock_pulse(pulse: String) -> void:
	_last_clock_pulse = pulse
	_target_flywheel_angle += PI / 6.0

func _begin_stroke_transition(desired_stroke: int, emit_full_pump: bool) -> void:
	_target_stroke = clampi(desired_stroke, 0, 3)
	_emit_full_pump_on_finish = emit_full_pump
	_start_stroke_y = _current_stroke_y
	_end_stroke_y = STROKE_OFFSETS_Y[_target_stroke]
	_target_flywheel_angle += PI * 0.5
	_phase_timer = 0.0
	_set_phase(BeamPhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	beam_phase = new_phase
	beam_phase_changed.emit(PHASE_NAMES[beam_phase], stroke_slot, water_tier)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	# 泵井液面平滑升降
	if not is_equal_approx(_current_water_y, _target_water_y):
		_current_water_y = move_toward(_current_water_y, _target_water_y, 1.5 * delta)
		if _water_surface != null:
			_water_surface.position.y = _current_water_y

	# 飞轮相位平滑跟随
	if not is_equal_approx(_current_flywheel_angle, _target_flywheel_angle):
		_current_flywheel_angle = move_toward(_current_flywheel_angle, _target_flywheel_angle, 1.2 * delta)
		if _flywheel_body != null:
			_flywheel_body.rotation.x = _current_flywheel_angle

	match beam_phase:
		BeamPhase.LOCKED:
			pass
		BeamPhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(BeamPhase.STEP_TRANSIT)
		BeamPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_current_stroke_y = lerpf(_start_stroke_y, _end_stroke_y, s)
			_apply_transforms()
			if u >= 1.0:
				stroke_slot = _target_stroke
				water_tier = _target_water_tier
				_current_stroke_y = _end_stroke_y
				_apply_transforms()
				if _emit_full_pump_on_finish:
					_emit_full_pump_on_finish = false
					bus_output_emitted.emit("WaterBus", "W3", "F12")
					bus_output_emitted.emit("PressureBus", "P3", "F10")
				_phase_timer = 0.0
				_set_phase(BeamPhase.DWELL_LOCK)
		BeamPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(BeamPhase.LOCKED)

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
	if _beam_body != null:
		_beam_body.position = Vector3(HALL_CENTER_X, BEAM_BASE_Y + _current_stroke_y, HALL_CENTER_Z)
	if _flywheel_body != null:
		_flywheel_body.position = Vector3(HALL_CENTER_X, FLYWHEEL_Y, HALL_CENTER_Z)
		_flywheel_body.rotation = Vector3(_current_flywheel_angle, 0.0, 0.0)
	if _water_surface != null:
		_water_surface.position = Vector3(HALL_CENTER_X, _current_water_y, HALL_CENTER_Z)

# ── 1. 蒸汽缸底座、排汽阀与变体 C 青焰泄压口 ──────────────────────────────────────

func _build_engine_pedestals_and_valves() -> void:
	var green := F11Mats.victorian_green_iron()
	var copper := F11Mats.copper_bronze_pipe()
	var brass := F11Mats.brass_valve_enamel()

	var grp := Node3D.new()
	grp.name = "PumpEngineFixedBase"
	add_child(grp)

	for z_cyl in [10.5, 21.5]:
		for x_cyl in [8.2, 15.8]:
			var cyl := _make_cyl("SteamCylinder_%.1f_%.1f" % [x_cyl, z_cyl], 0.95, 5.2, green)
			cyl.position = Vector3(x_cyl, 2.4, z_cyl)
			grp.add_child(cyl)

			var manifold := _make_cyl("CopperExhaust_%.1f_%.1f" % [x_cyl, z_cyl], 0.22, 4.2, copper)
			manifold.position = Vector3(x_cyl, 5.8, z_cyl)
			grp.add_child(manifold)

	# 变体 C 青焰泄压阀指示火舌
	if variant_mode == 2:
		var flame := _make_cyl("CyanReliefValveFlare", 0.35, 1.4, F11Mats.cyan_flame_glow())
		flame.position = Vector3(HALL_CENTER_X, 6.8, 10.5)
		grp.add_child(flame)
	else:
		var cap := _make_cyl("BrassReliefCap", 0.32, 0.45, brass)
		cap.position = Vector3(HALL_CENTER_X, 6.2, 10.5)
		grp.add_child(cap)

# ── 2. RockerBeamAssemblyBody：4 根 12m 赭红铸铁蒸汽摇臂总成（可走顶部检修桥面） ────

func _build_rocker_beam_assembly() -> void:
	var red_iron := F11Mats.ochre_red_iron()
	var steel := F11Mats.machined_bright_steel()
	var green := F11Mats.victorian_green_iron()
	var grating := F11Mats.terrazzo_grating_floor()
	var brass := F11Mats.brass_valve_enamel()

	var body := AnimatableBody3D.new()
	body.name = "RockerBeamAssemblyBody"
	body.sync_to_physics = true
	body.position = Vector3(HALL_CENTER_X, BEAM_BASE_Y + _current_stroke_y, HALL_CENTER_Z)

	# 4 根 12m 赭红铸铁摇臂（沿 Z 轴展开 z ∈ [-6..+6]）
	for bx in [-3.8, -1.6, 1.6, 3.8]:
		var web := _make_box("RockerBeamWeb_%.1f" % bx, Vector3(0.42, 1.15, 12.0), red_iron)
		web.position = Vector3(bx, -0.58, 0.0)
		body.add_child(web)

		var flange := _make_box("RockerBeamFlange_%.1f" % bx, Vector3(0.68, 0.14, 12.2), steel)
		flange.position = Vector3(bx, -0.07, 0.0)
		body.add_child(flange)

		# 前后竖向活塞连杆
		for pz in [-5.4, 5.4]:
			var rod := _make_cyl("PumpPistonRod_%.1f_%.1f" % [bx, pz], 0.14, 4.6, steel)
			rod.position = Vector3(bx, -2.8, pz)
			body.add_child(rod)

	# 中央横贯枢轴与黄铜注油杯
	var axle := _make_cyl("BeamTrunnionAxle", 0.36, 9.2, green)
	axle.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	axle.position = Vector3(0.0, -0.58, 0.0)
	body.add_child(axle)

	var oiler := _make_cyl("BrassLubricator", 0.18, 0.38, brass)
	oiler.position = Vector3(0.0, 0.22, 0.0)
	body.add_child(oiler)

	# 摇臂顶部可走检修桥面（跨接 4 根摇臂，顶面齐平 y=0.0）
	var walkway := _make_box("BeamTopWalkway", Vector3(8.4, 0.14, 11.6), grating)
	walkway.position = Vector3(0.0, -0.07, 0.0)
	body.add_child(walkway)

	for x_sign in [-1.0, 1.0]:
		var edge := _make_box("WalkwaySteelEdge_%d" % int(x_sign), Vector3(0.18, 0.06, 11.6), steel)
		edge.position = Vector3(x_sign * 4.12, 0.02, 0.0)
		body.add_child(edge)

	_add_box_col(body, "Col_RockerWalkway", Vector3(8.4, 1.24, 12.0), Vector3(0.0, -0.62, 0.0))

	add_child(body)
	_beam_body = body

# ── 3. FlywheelRotorBody：大型赭红+亮钢铸铁飞轮（AnimatableBody3D） ────────────────

func _build_flywheel_rotor() -> void:
	var red_iron := F11Mats.ochre_red_iron()
	var steel := F11Mats.machined_bright_steel()
	var brass := F11Mats.brass_valve_enamel()

	var body := AnimatableBody3D.new()
	body.name = "FlywheelRotorBody"
	body.sync_to_physics = true
	body.position = Vector3(HALL_CENTER_X, FLYWHEEL_Y, HALL_CENTER_Z)

	var rim := MeshInstance3D.new()
	rim.name = "FlywheelSteelRim"
	var tm := TorusMesh.new()
	tm.inner_radius = FLYWHEEL_R - 0.42
	tm.outer_radius = FLYWHEEL_R
	tm.rings = 32
	tm.ring_segments = 12
	rim.mesh = tm
	rim.material_override = steel
	rim.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(rim)

	for i in range(8):
		var a := float(i) * (TAU / 8.0)
		var spoke := _make_box("FlywheelSpoke_%d" % i, Vector3(0.32, FLYWHEEL_R * 1.85, 0.36), red_iron)
		spoke.rotation.x = a
		body.add_child(spoke)

	var hub := _make_cyl("FlywheelBrassHub", 0.75, 0.90, brass)
	hub.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	body.add_child(hub)

	var col := CollisionShape3D.new()
	col.name = "Col_Flywheel"
	var shape := CylinderShape3D.new()
	shape.radius = FLYWHEEL_R
	shape.height = 0.85
	col.shape = shape
	col.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	body.add_child(col)

	add_child(body)
	_flywheel_body = body

# ── 4. WetWellWaterSurface（E-1 泵井动态液面，cast_shadow = OFF） ───────────────────

func _build_wet_well_water_surface() -> void:
	var water := _make_box("WetWellWaterSurface", Vector3(18.0, 0.08, 24.0), F11Mats.pump_well_water())
	water.position = Vector3(HALL_CENTER_X, _current_water_y, HALL_CENTER_Z)
	add_child(water)
	_water_surface = water

# ── 5. 下压死点 0.5m 击退/避险 Area3D（SafetyPocket_DeadCenter） ────────────────────

func _build_safety_pocket_dead_center() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_DeadCenter"
	area.monitoring = true
	area.monitorable = false

	var col := CollisionShape3D.new()
	col.name = "DeadCenterSweepZone"
	var shape := BoxShape3D.new()
	shape.size = Vector3(9.0, 0.50, 12.6)
	col.shape = shape
	col.position = Vector3(HALL_CENTER_X, -0.25, HALL_CENTER_Z)
	area.add_child(col)

	area.body_entered.connect(_on_safety_dead_center_entered)
	add_child(area)
	_safety_area = area

func _on_safety_dead_center_entered(body: Node3D) -> void:
	if body == null or body == _beam_body or body == _flywheel_body:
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
