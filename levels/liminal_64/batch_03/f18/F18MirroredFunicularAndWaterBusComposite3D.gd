@tool
class_name F18MirroredFunicularAndWaterBusComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F18 · 水压重力斜坡缆道 (S10-04，16×48×24m) — 严格反相镜像同步双厢水压缆车、
## 透明绿刻度压载水箱、中段并排水平横渡桥、紧急轨钳与四总线状态机复合体。
## Local origin (0, 0, 0) maps to F18 footprint [0..16] x [-4..20] x [0..48].

const F18Mats := preload("res://levels/liminal_64/batch_03/f18/F18Materials.gd")

signal funicular_phase_changed(phase: String, funicular_t: float, clamped: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum FunicularPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const SLOT_T_VALUES: Array[float] = [0.0, 0.333333, 0.666667, 1.0]

const CAR_A_X: float = 5.60
const CAR_B_X: float = 10.40
const TOP_Z: float = 10.00
const TOP_Y: float = 15.00
const BOT_Z: float = 38.00
const BOT_Y: float = 1.00

const TELEGRAPH_DURATION_S: float = 0.60
const STEP_DURATION_S: float = 2.00
const DWELL_DURATION_S: float = 2.50

@export_group("Variant State")
@export_enum("A_Canonical", "B_MidLoopHorizontalBridge", "C_WaterHammerSwitchJam") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					car_slot = 1
					mid_bridge_locked = true
					emergency_clamped = false
				elif variant_mode == 2:
					car_slot = 2
					mid_bridge_locked = false
					emergency_clamped = true
				else:
					car_slot = 0
					mid_bridge_locked = false
					emergency_clamped = false
				mesh_changed()

@export_range(0, 3) var car_slot: int = 0:
	set(v):
		var clamped := clampi(v, 0, 3)
		if car_slot != clamped:
			car_slot = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var mid_bridge_locked: bool = false:
	set(v):
		if mid_bridge_locked != v:
			mid_bridge_locked = v
			if Engine.is_editor_hint():
				mesh_changed()

@export var emergency_clamped: bool = false:
	set(v):
		if emergency_clamped != v:
			emergency_clamped = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与镜像参数 funicular_t ∈ [0.0, 1.0] ────────────────────────────────
var funicular_phase: int = FunicularPhase.LOCKED
var funicular_t: float = 0.0
var _phase_timer: float = 0.0
var _start_t: float = 0.0
var _target_t: float = 0.0
var _emit_mode_on_finish: String = "" # "W3_SWAP" | "W2_MID" | ""

var _car_a: AnimatableBody3D = null
var _car_b: AnimatableBody3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("FunicularCarA"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	if mid_bridge_locked or variant_mode == 1:
		funicular_t = 0.5
	else:
		funicular_t = SLOT_T_VALUES[clampi(car_slot, 0, 3)]
	_target_t = funicular_t

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, car_slot, mid_bridge_locked, emergency_clamped]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(3.0, 0.0, 8.0)),
		to_plan(Vector3(13.0, 0.0, 8.0)),
		to_plan(Vector3(13.0, 0.0, 42.0)),
		to_plan(Vector3(3.0, 0.0, 42.0)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_car_a = null
	_car_b = null
	_safety_area = null

	_sync_state_from_exports()
	_build_sheave_and_incline_rails()
	_build_mirrored_funicular_cars()
	_build_safety_pocket_funicular_refuge()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_car_a = get_node_or_null("FunicularCarA") as AnimatableBody3D
	_car_b = get_node_or_null("FunicularCarB") as AnimatableBody3D
	if _car_a != null:
		_car_a.sync_to_physics = true
	if _car_b != null:
		_car_b.sync_to_physics = true
	_safety_area = get_node_or_null("SafetyPocket_FunicularRefuge") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_refuge_entered):
		_safety_area.body_entered.connect(_on_safety_refuge_entered)

# ── 四总线公开触发接口 ────────────────────────────────────────────────────────────

## 1. WaterBus 驱动：W3 全行程反相换位发射 W3->F22 & P2->F19；W2 驶至中段并排锁止横渡桥发射 W2->F22 & P1->F19
func apply_water_bus(tier: int) -> void:
	if tier >= 3:
		mid_bridge_locked = false
		emergency_clamped = false
		var dest_t := 1.0 if funicular_t < 0.5 else 0.0
		_begin_funicular_transition(dest_t, "W3_SWAP")
	elif tier == 2:
		emergency_clamped = false
		mid_bridge_locked = true
		_begin_funicular_transition(0.5, "W2_MID")

## 2. PressureBus 驱动：P0 紧急轨钳就地抱死双车，向 F19 发射 P0
func apply_pressure_bus(tier: int) -> void:
	if tier <= 0:
		emergency_clamped = true
		_emit_mode_on_finish = ""
		_phase_timer = 0.0
		_set_phase(FunicularPhase.LOCKED)
		bus_output_emitted.emit("PressureBus", "P0", "F19")

func _begin_funicular_transition(dest_t: float, emit_mode: String) -> void:
	_target_t = clampf(dest_t, 0.0, 1.0)
	_emit_mode_on_finish = emit_mode
	_start_t = funicular_t
	_phase_timer = 0.0
	_set_phase(FunicularPhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	funicular_phase = new_phase
	funicular_phase_changed.emit(PHASE_NAMES[funicular_phase], funicular_t, emergency_clamped)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if emergency_clamped:
		return

	match funicular_phase:
		FunicularPhase.LOCKED:
			pass
		FunicularPhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(FunicularPhase.STEP_TRANSIT)
		FunicularPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			funicular_t = lerpf(_start_t, _target_t, s)
			_apply_transforms()
			if u >= 1.0:
				funicular_t = _target_t
				if is_equal_approx(funicular_t, 0.0):
					car_slot = 0
				elif is_equal_approx(funicular_t, 1.0):
					car_slot = 3
				_apply_transforms()
				if _emit_mode_on_finish == "W3_SWAP":
					_emit_mode_on_finish = ""
					bus_output_emitted.emit("WaterBus", "W3", "F22")
					bus_output_emitted.emit("PressureBus", "P2", "F19")
				elif _emit_mode_on_finish == "W2_MID":
					_emit_mode_on_finish = ""
					bus_output_emitted.emit("WaterBus", "W2", "F22")
					bus_output_emitted.emit("PressureBus", "P1", "F19")
				_phase_timer = 0.0
				_set_phase(FunicularPhase.DWELL_LOCK)
		FunicularPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(FunicularPhase.LOCKED)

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
	if _car_a == null:
		_rebind_existing_nodes()
	if _car_a != null:
		var za := lerpf(TOP_Z, BOT_Z, funicular_t)
		var ya := lerpf(TOP_Y, BOT_Y, funicular_t)
		_car_a.position = Vector3(CAR_A_X, ya, za)
	if _car_b != null:
		var zb := lerpf(BOT_Z, TOP_Z, funicular_t)
		var yb := lerpf(BOT_Y, TOP_Y, funicular_t)
		_car_b.position = Vector3(CAR_B_X, yb, zb)

# ── 1. 坡顶 4m 水平天轮与双轨斜坡路基导轨 ───────────────────────────────────────────

func _build_sheave_and_incline_rails() -> void:
	var rail_mat := F18Mats.black_sleeper_rail()
	var tank_mat := F18Mats.cast_iron_tank()
	var brass := F18Mats.brass_water_valve()

	var grp := Node3D.new()
	grp.name = "FunicularTrackHardware"
	add_child(grp)

	# 坡顶 4m 水平换向天轮（z=7.5, y=16.5）
	var sheave := _make_cyl("TopHorizontalSheave", 2.0, 0.35, tank_mat)
	sheave.position = Vector3(8.0, 16.5, 7.5)
	grp.add_child(sheave)

	var hub := _make_cyl("SheaveBrassHub", 0.42, 0.52, brass)
	hub.position = Vector3(8.0, 16.5, 7.5)
	grp.add_child(hub)

	# 东西双轨 + 中轴齿条步梯导轨（沿 1:2 斜坡 26.565 deg 敷设）
	var slope_len := Vector2(BOT_Z - TOP_Z, TOP_Y - BOT_Y).length()
	var pitch_deg := rad_to_deg(atan2(TOP_Y - BOT_Y, BOT_Z - TOP_Z))
	for rx in [CAR_A_X - 0.7, CAR_A_X + 0.7, 8.0, CAR_B_X - 0.7, CAR_B_X + 0.7]:
		var rail := _make_box("InclineRail_%.1f" % rx, Vector3(0.18, 0.18, slope_len), rail_mat)
		rail.position = Vector3(rx, (TOP_Y + BOT_Y) * 0.5 - 0.45, (TOP_Z + BOT_Z) * 0.5)
		rail.rotation_degrees = Vector3(pitch_deg, 0.0, 0.0)
		grp.add_child(rail)

# ── 2. 严格反相镜像双厢水压缆车（FunicularCarA / FunicularCarB） ────────────────────

func _build_mirrored_funicular_cars() -> void:
	_car_a = _create_funicular_car("FunicularCarA")
	_car_b = _create_funicular_car("FunicularCarB")
	add_child(_car_a)
	add_child(_car_b)

func _create_funicular_car(car_name: String) -> AnimatableBody3D:
	var teak := F18Mats.teak_funicular_car()
	var glass_green := F18Mats.ballast_glass_green()
	var rail_mat := F18Mats.black_sleeper_rail()
	var brass := F18Mats.honed_brass_coping()
	var lamp := F18Mats.station_gaslamp_glow()

	var body := AnimatableBody3D.new()
	body.name = car_name
	body.sync_to_physics = true

	var cw := 2.60
	var cl := 5.40

	# 1) 车底 0.8m 透明玻璃绿色刻度压载水箱 + 钢铁楔形底架
	var tank_frame := _make_box("BallastTankFrame", Vector3(cw - 0.16, 0.82, cl - 0.24), rail_mat)
	tank_frame.position = Vector3(0.0, -0.45, 0.0)
	body.add_child(tank_frame)

	var glass_tank := _make_box("BallastGreenGlass", Vector3(cw - 0.08, 0.64, cl - 0.40), glass_green)
	glass_tank.position = Vector3(0.0, -0.44, 0.0)
	body.add_child(glass_tank)

	# 2) 三级水平柚木阶梯车厢（顶面齐平 y=0.0 方便 t=0.5 并排横渡！）
	var floor_deck := _make_box("TeakMainDeck", Vector3(cw, 0.16, cl), teak)
	floor_deck.position = Vector3(0.0, -0.02, 0.0)
	body.add_child(floor_deck)

	for x_sign in [-1.0, 1.0]:
		var curb := _make_box("BrassCurb_%d" % int(x_sign), Vector3(0.16, 0.05, cl), brass)
		curb.position = Vector3(x_sign * (cw * 0.5 - 0.08), 0.07, 0.0)
		body.add_child(curb)

	# 车厢端壁 + 顶篷（敞开东西双侧供并排横渡！）
	for z_sign in [-1.0, 1.0]:
		var end_wall := _make_box("TeakEndWall_%d" % int(z_sign), Vector3(cw, 2.30, 0.14), teak)
		end_wall.position = Vector3(0.0, 1.15, z_sign * (cl * 0.5 - 0.07))
		body.add_child(end_wall)

	var roof := _make_box("TeakRoofDeck", Vector3(cw + 0.10, 0.16, cl + 0.10), teak)
	roof.position = Vector3(0.0, 2.38, 0.0)
	body.add_child(roof)

	var roof_lamp := _make_cyl("CarriageRoofLantern", 0.14, 0.18, lamp)
	roof_lamp.position = Vector3(0.0, 2.22, 0.0)
	body.add_child(roof_lamp)

	# 可站地板与车顶碰撞体
	var col_floor := CollisionShape3D.new()
	col_floor.name = "Col_CarDeck"
	var sh_f := BoxShape3D.new()
	sh_f.size = Vector3(cw + 0.10, 0.90, cl)
	col_floor.shape = sh_f
	col_floor.position = Vector3(0.0, -0.39, 0.0)
	body.add_child(col_floor)

	var col_roof := CollisionShape3D.new()
	col_roof.name = "Col_CarRoof"
	var sh_r := BoxShape3D.new()
	sh_r.size = Vector3(cw + 0.10, 0.22, cl + 0.10)
	col_roof.shape = sh_r
	col_roof.position = Vector3(0.0, 2.38, 0.0)
	body.add_child(col_roof)

	return body

# ── 3. 车头 0.5m 推离/避车安全区 Area3D（SafetyPocket_FunicularRefuge） ──────────────

func _build_safety_pocket_funicular_refuge() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_FunicularRefuge"
	area.monitoring = true
	area.monitorable = false

	# 中段会车安全岛避险区 + 上下站缓冲推离带
	var zones: Array[Dictionary] = [
		{"name": "MidLoopIslandRefuge", "pos": Vector3(8.0, 8.6, 24.0), "size": Vector3(1.8, 2.4, 5.6)},
		{"name": "LowerStationBuffer", "pos": Vector3(8.0, 1.4, 41.2), "size": Vector3(8.0, 2.0, 0.50)},
		{"name": "UpperStationBuffer", "pos": Vector3(8.0, 15.4, 7.2), "size": Vector3(8.0, 2.0, 0.50)},
	]
	for zn in zones:
		var col := CollisionShape3D.new()
		col.name = zn["name"]
		var shape := BoxShape3D.new()
		shape.size = zn["size"]
		col.shape = shape
		col.position = zn["pos"]
		area.add_child(col)

	area.body_entered.connect(_on_safety_refuge_entered)
	add_child(area)
	_safety_area = area

func _on_safety_refuge_entered(body: Node3D) -> void:
	if body == null or body == _car_a or body == _car_b:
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
	cm.radial_segments = 16
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
