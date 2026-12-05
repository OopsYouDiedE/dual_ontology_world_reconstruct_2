@tool
class_name F03ClockworkMechanismComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F03 · 巨型塔钟重力擒纵齿轮室 (S06-10) — 半径 6.0m 12 齿青铜主齿轮、双整点重排悬空钢桥、
## 4 档蓄能重力锤、全区主时钟四态状态机与四总线信号复合体。
## Local origin (0, 0, 0) maps to F03 tower footprint [0..16] x [-4..28] x [0..16].

const F03Mats := preload("res://levels/liminal_64/batch_01/f03/F03Materials.gd")

signal clockwork_phase_changed(phase: String, gear_idx: int, weight_e: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum ClockworkPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]

const TOWER_CENTER_X: float = 8.00
const TOWER_CENTER_Z: float = 8.00
const GEAR_Y: float = 12.00
const GEAR_OUTER_R: float = 6.00
const GEAR_INNER_R: float = 4.60
const GEAR_TEETH: int = 12
const STEP_ANGLE_RAD: float = TAU / 12.0 # 30 deg per tick, rim arc = 3.1416 m

const BRIDGE_Y: float = 8.00
const BRIDGE_LEN: float = 8.00
const BRIDGE_WIDTH: float = 2.00
const BRIDGE_N_REST_Z: float = 2.50
const BRIDGE_N_OPEN_Z: float = 6.50
const BRIDGE_S_REST_Z: float = 13.50
const BRIDGE_S_OPEN_Z: float = 9.50

const WEIGHT_X: float = 2.60
const WEIGHT_Z: float = 8.00
const WEIGHT_BASE_Y: float = -2.50
const WEIGHT_STEP_Y: float = 4.00

const TELEGRAPH_DURATION_S: float = 0.50
const STEP_DURATION_S: float = 1.60
const DWELL_DURATION_S: float = 2.50

@export_group("Variant State")
@export_enum("A_Canonical", "B_HourlyShiftOpen", "C_StalledClockLock") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					gear_index = 4
					weight_energy = 3
				elif variant_mode == 2:
					gear_index = 0
					weight_energy = 0
				else:
					gear_index = 0
					weight_energy = 2
				mesh_changed()

@export_range(0, 11) var gear_index: int = 0:
	set(v):
		var clamped := posmod(v, GEAR_TEETH)
		if gear_index != clamped:
			gear_index = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export_range(0, 3) var weight_energy: int = 2:
	set(v):
		var clamped := clampi(v, 0, 3)
		if weight_energy != clamped:
			weight_energy = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var clockwork_phase: int = ClockworkPhase.LOCKED
var _stalled_lock: bool = false
var _phase_timer: float = 0.0
var _step_start_angle: float = 0.0
var _step_end_angle: float = 0.0
var _current_gear_angle: float = 0.0
var _step_start_bridge_t: float = 0.0
var _step_end_bridge_t: float = 0.0
var _current_bridge_t: float = 0.0
var _step_start_weight_y: float = 0.0
var _step_end_weight_y: float = 0.0
var _current_weight_y: float = 0.0
var _pending_target_gear: int = 0

var _main_gear: AnimatableBody3D = null
var _bridge_n: AnimatableBody3D = null
var _bridge_s: AnimatableBody3D = null
var _weight_body: AnimatableBody3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("MainGearBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_stalled_lock = (variant_mode == 2 or weight_energy <= 0)
	_current_gear_angle = float(gear_index) * STEP_ANGLE_RAD
	_current_bridge_t = _bridge_open_factor(gear_index, variant_mode)
	_current_weight_y = WEIGHT_BASE_Y + float(weight_energy) * WEIGHT_STEP_Y

static func _bridge_open_factor(g_idx: int, v_mode: int) -> float:
	if v_mode == 1:
		return 1.0
	if v_mode == 2:
		return 0.0
	return 1.0 if (posmod(g_idx, 4) == 0 and g_idx > 0) else 0.0

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, gear_index, weight_energy]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(1.5, 0.0, 1.5)),
		to_plan(Vector3(14.5, 0.0, 1.5)),
		to_plan(Vector3(14.5, 0.0, 14.5)),
		to_plan(Vector3(1.5, 0.0, 14.5)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_main_gear = null
	_bridge_n = null
	_bridge_s = null
	_weight_body = null
	_safety_area = null

	_sync_state_from_exports()
	_build_fixed_clockwork_frame()
	_build_main_gear_body()
	_build_hourly_bridges()
	_build_gravity_weight_body()
	_build_safety_pocket_gear()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_main_gear = get_node_or_null("MainGearBody") as AnimatableBody3D
	_bridge_n = get_node_or_null("HourlyBridge_N") as AnimatableBody3D
	_bridge_s = get_node_or_null("HourlyBridge_S") as AnimatableBody3D
	_weight_body = get_node_or_null("GravityWeightBody") as AnimatableBody3D
	for b in [_main_gear, _bridge_n, _bridge_s, _weight_body]:
		if b != null:
			b.sync_to_physics = true
	_safety_area = get_node_or_null("SafetyPocket_Gear") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_gear_body_entered):
		_safety_area.body_entered.connect(_on_safety_gear_body_entered)

# ── 公开总线触发接口 ──────────────────────────────────────────────────────────────

## 1. 消耗重锤蓄能步进 1 齿（G0..G11）：发 CLK_1->F02；每 4 步发 CLK_4->F06；重锤落底 E0 自锁 G0 广播 CLK_LOCK->ALL
func trigger_step_tick() -> bool:
	if clockwork_phase != ClockworkPhase.LOCKED:
		return false
	if _stalled_lock or weight_energy <= 0:
		_engage_stalled_clock_lock()
		return false

	_pending_target_gear = posmod(gear_index + 1, GEAR_TEETH)
	_step_start_angle = _current_gear_angle
	_step_end_angle = _current_gear_angle + STEP_ANGLE_RAD
	_step_start_bridge_t = _current_bridge_t
	_step_end_bridge_t = 1.0 if (_pending_target_gear % 4 == 0) else 0.0
	_step_start_weight_y = _current_weight_y
	weight_energy = maxi(0, weight_energy - 1)
	_step_end_weight_y = WEIGHT_BASE_Y + float(weight_energy) * WEIGHT_STEP_Y
	_phase_timer = 0.0
	_set_phase(ClockworkPhase.TELEGRAPH)
	return true

## 2. 光学脉冲复位：收到 OPT_N 强制复位 G0、恢复蓄能 weight_energy=3，并向 F05 发射 P3
func apply_optic_pulse(pulse: String) -> void:
	if pulse != "OPT_N":
		return
	_stalled_lock = false
	gear_index = 0
	weight_energy = 3
	_current_gear_angle = 0.0
	_current_bridge_t = 0.0
	_current_weight_y = WEIGHT_BASE_Y + float(weight_energy) * WEIGHT_STEP_Y
	_phase_timer = 0.0
	_apply_transforms()
	_set_phase(ClockworkPhase.LOCKED)
	bus_output_emitted.emit("PressureBus", "P3", "F05")

## 3. 气压总线上弦：P2/P3 恢复重锤蓄能并解除低能自锁
func apply_pressure_bus(tier: int) -> void:
	if tier < 2:
		return
	_stalled_lock = false
	weight_energy = clampi(tier, 2, 3)
	_current_weight_y = WEIGHT_BASE_Y + float(weight_energy) * WEIGHT_STEP_Y
	_apply_transforms()
	clockwork_phase_changed.emit(PHASE_NAMES[clockwork_phase], gear_index, weight_energy)

func _engage_stalled_clock_lock() -> void:
	_stalled_lock = true
	gear_index = 0
	weight_energy = 0
	_current_gear_angle = 0.0
	_current_bridge_t = 0.0
	_current_weight_y = WEIGHT_BASE_Y
	_phase_timer = 0.0
	_apply_transforms()
	_set_phase(ClockworkPhase.LOCKED)
	bus_output_emitted.emit("ClockPulse", "CLK_LOCK", "ALL")

func _set_phase(new_phase: int) -> void:
	clockwork_phase = new_phase
	clockwork_phase_changed.emit(PHASE_NAMES[clockwork_phase], gear_index, weight_energy)

# ── 主时钟四态确定性状态机（_physics_process） ──────────────────────────────────────

func _physics_process(delta: float) -> void:
	if _stalled_lock:
		return

	match clockwork_phase:
		ClockworkPhase.LOCKED:
			pass
		ClockworkPhase.TELEGRAPH:
			_phase_timer += delta
			# 前兆擒纵棘爪轻微预振
			if _main_gear != null:
				_main_gear.rotation.y = _step_start_angle + sin(_phase_timer * 50.0) * 0.004
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(ClockworkPhase.STEP_TRANSIT)
		ClockworkPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_current_gear_angle = lerpf(_step_start_angle, _step_end_angle, s)
			_current_bridge_t = lerpf(_step_start_bridge_t, _step_end_bridge_t, s)
			_current_weight_y = lerpf(_step_start_weight_y, _step_end_weight_y, s)
			_apply_transforms()
			if u >= 1.0:
				gear_index = _pending_target_gear
				_current_gear_angle = float(gear_index) * STEP_ANGLE_RAD
				_current_bridge_t = _step_end_bridge_t
				_current_weight_y = _step_end_weight_y
				_apply_transforms()
				# 发射跨结构时钟脉冲
				bus_output_emitted.emit("ClockPulse", "CLK_1", "F02")
				if gear_index % 4 == 0:
					bus_output_emitted.emit("ClockPulse", "CLK_4", "F06")
				# 若重锤落底 E0，立即自锁 G0 并广播 CLK_LOCK
				if weight_energy <= 0:
					_engage_stalled_clock_lock()
				else:
					_phase_timer = 0.0
					_set_phase(ClockworkPhase.DWELL_LOCK)
		ClockworkPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(ClockworkPhase.LOCKED)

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
	if _main_gear != null:
		_main_gear.position = Vector3(TOWER_CENTER_X, GEAR_Y, TOWER_CENTER_Z)
		_main_gear.rotation = Vector3(0.0, _current_gear_angle, 0.0)
	if _bridge_n != null:
		var zn := lerpf(BRIDGE_N_REST_Z, BRIDGE_N_OPEN_Z, _current_bridge_t)
		_bridge_n.position = Vector3(TOWER_CENTER_X, BRIDGE_Y, zn)
	if _bridge_s != null:
		var zs := lerpf(BRIDGE_S_REST_Z, BRIDGE_S_OPEN_Z, _current_bridge_t)
		_bridge_s.position = Vector3(TOWER_CENTER_X, BRIDGE_Y, zs)
	if _weight_body != null:
		_weight_body.position = Vector3(WEIGHT_X, _current_weight_y, WEIGHT_Z)

# ── 1. 固定机架、齿条滑轨、止挡墩与蓄能刻度尺 ──────────────────────────────────────

func _build_fixed_clockwork_frame() -> void:
	var iron := F03Mats.wrought_iron()
	var steel := F03Mats.machined_steel()
	var stone := F03Mats.limestone_ashlar()
	var brass := F03Mats.polished_brass()
	var porcelain := F03Mats.porcelain_scale()

	var grp := Node3D.new()
	grp.name = "ClockworkFixedFrame"
	add_child(grp)

	# 中央主轴钢柱（贯穿 y=-4..+22m）
	var arbor := _make_cyl("CentralArborShaft", 0.52, 26.0, steel)
	arbor.position = Vector3(TOWER_CENTER_X, 9.0, TOWER_CENTER_Z)
	grp.add_child(arbor)

	# 4m 齿条滑轨（南北双桥各配左右两条齿条导轨 + 0.6m 实心止挡墩）
	for x_rail in [4.3, 11.7]:
		var rack_n := _make_box("RackRail_N_%.1f" % x_rail, Vector3(0.24, 0.28, 6.2), steel)
		rack_n.position = Vector3(x_rail, BRIDGE_Y - 0.58, 4.5)
		grp.add_child(rack_n)
		var rack_s := _make_box("RackRail_S_%.1f" % x_rail, Vector3(0.24, 0.28, 6.2), steel)
		rack_s.position = Vector3(x_rail, BRIDGE_Y - 0.58, 11.5)
		grp.add_child(rack_s)

		# 端头 0.6m 实心止挡墩
		for z_stop in [1.2, 7.8, 8.2, 14.8]:
			var stop := _make_box("StopPier_%.1f_%.1f" % [x_rail, z_stop], Vector3(0.60, 0.90, 0.60), stone)
			stop.position = Vector3(x_rail, BRIDGE_Y - 0.35, z_stop)
			grp.add_child(stop)

	# 重锤配重井导向轨 + 顶部滑轮 + 白瓷 E0..E3 蓄能刻度尺
	for z_off in [-0.72, 0.72]:
		var w_rail := _make_box("WeightGuide_%.2f" % z_off, Vector3(0.12, 16.5, 0.12), iron)
		w_rail.position = Vector3(WEIGHT_X, 4.5, WEIGHT_Z + z_off)
		grp.add_child(w_rail)

	var sheave := _make_cyl("WeightTopSheave", 0.55, 0.22, brass)
	sheave.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	sheave.position = Vector3(WEIGHT_X, 13.0, WEIGHT_Z)
	grp.add_child(sheave)

	var scale_board := _make_box("WeightEnergyScale", Vector3(0.06, 13.0, 0.42), porcelain)
	scale_board.position = Vector3(WEIGHT_X - 0.85, 3.5, WEIGHT_Z)
	grp.add_child(scale_board)

# ── 2. MainGearBody：半径 6.0m 12 齿青铜主齿轮（AnimatableBody3D） ──────────────────

func _build_main_gear_body() -> void:
	var brass := F03Mats.polished_brass()
	var steel := F03Mats.machined_steel()
	var iron := F03Mats.wrought_iron()
	var pine := F03Mats.aged_pine()

	var body := AnimatableBody3D.new()
	body.name = "MainGearBody"
	body.sync_to_physics = true
	body.position = Vector3(TOWER_CENTER_X, GEAR_Y, TOWER_CENTER_Z)

	# 中心轮毂
	var hub := _make_cyl("GearHub", 1.15, 0.85, brass)
	hub.position = Vector3(0.0, -0.35, 0.0)
	body.add_child(hub)

	var hub_ring := _make_cyl("GearHubCollar", 1.38, 0.22, iron)
	hub_ring.position = Vector3(0.0, -0.05, 0.0)
	body.add_child(hub_ring)

	var mid_r := (GEAR_INNER_R + GEAR_OUTER_R) * 0.5
	var rim_w := GEAR_OUTER_R - GEAR_INNER_R
	var rim_chord := 2.0 * mid_r * tan(STEP_ANGLE_RAD * 0.5)

	for i in range(GEAR_TEETH):
		var a := float(i) * STEP_ANGLE_RAD
		var sector := Node3D.new()
		sector.name = "GearSector_%02d" % i
		sector.rotation.y = a
		body.add_child(sector)

		# 12 根放射状重型钢/青铜辐条（hub -> rim）
		var spoke_len := GEAR_INNER_R - 0.95
		var spoke := _make_box("SpokeBeam", Vector3(spoke_len, 0.34, 0.28), steel)
		spoke.position = Vector3(0.95 + spoke_len * 0.5, -0.26, 0.0)
		sector.add_child(spoke)

		var spoke_flange := _make_box("SpokeTopRib", Vector3(spoke_len, 0.08, 0.42), brass)
		spoke_flange.position = Vector3(0.95 + spoke_len * 0.5, -0.08, 0.0)
		sector.add_child(spoke_flange)

		# 外轮缘宽幅可站平台（收短端头防共面闪烁，顶面齐平 y=0.0）
		var y_off := 0.0 if (i % 2 == 0) else -0.003
		var rim_struct := _make_box("RimGirder", Vector3(rim_w, 0.38, rim_chord - 0.08), brass)
		rim_struct.position = Vector3(mid_r, -0.25 + y_off, 0.0)
		sector.add_child(rim_struct)

		var rim_deck := _make_box("RimWalkDeck", Vector3(rim_w - 0.24, 0.08, rim_chord - 0.10), pine)
		rim_deck.position = Vector3(mid_r, -0.04 + y_off, 0.0)
		sector.add_child(rim_deck)

		# 12 枚巨型青铜外轮齿（r=6.0..6.58m）
		var tooth_base := _make_box("GearToothBase", Vector3(0.42, 0.42, 0.62), brass)
		tooth_base.position = Vector3(GEAR_OUTER_R + 0.18, -0.22, 0.0)
		sector.add_child(tooth_base)

		var tooth_tip := _make_box("GearToothTip", Vector3(0.24, 0.38, 0.38), brass)
		tooth_tip.position = Vector3(GEAR_OUTER_R + 0.46, -0.22, 0.0)
		sector.add_child(tooth_tip)

		# 12 个简化 BoxShape3D 可站轮缘碰撞体
		var col := CollisionShape3D.new()
		col.name = "Col_GearRim_%02d" % i
		var shape := BoxShape3D.new()
		shape.size = Vector3(rim_w + 0.10, 0.48, rim_chord + 0.08)
		col.shape = shape
		col.position = Vector3(cos(a) * mid_r, -0.24, -sin(a) * mid_r)
		col.rotation.y = a
		body.add_child(col)

	add_child(body)
	_main_gear = body

# ── 3. 双整点重排悬空钢桥（HourlyBridge_N / HourlyBridge_S，各 8×2m + 0.5m 箱梁） ───

func _build_hourly_bridges() -> void:
	_bridge_n = _create_hourly_bridge("HourlyBridge_N", BRIDGE_N_REST_Z)
	_bridge_s = _create_hourly_bridge("HourlyBridge_S", BRIDGE_S_REST_Z)
	add_child(_bridge_n)
	add_child(_bridge_s)

func _create_hourly_bridge(bridge_name: String, init_z: float) -> AnimatableBody3D:
	var iron := F03Mats.wrought_iron()
	var steel := F03Mats.machined_steel()
	var pine := F03Mats.aged_pine()
	var brass := F03Mats.polished_brass()

	var body := AnimatableBody3D.new()
	body.name = bridge_name
	body.sync_to_physics = true
	body.position = Vector3(TOWER_CENTER_X, BRIDGE_Y, init_z)

	# 0.50m 实心钢箱梁底构
	var box_girder := _make_box("BoxGirder", Vector3(BRIDGE_LEN, 0.50, BRIDGE_WIDTH - 0.16), steel)
	box_girder.position = Vector3(0.0, -0.35, 0.0)
	body.add_child(box_girder)

	# 桥面防滑木甲板 + 双侧黄铜踏缘（顶面齐平 y=0.0）
	var deck := _make_box("BridgeDeck", Vector3(BRIDGE_LEN, 0.10, BRIDGE_WIDTH), pine)
	deck.position = Vector3(0.0, -0.05, 0.0)
	body.add_child(deck)

	for z_sign in [-1.0, 1.0]:
		var edge := _make_box("BrassEdge_%d" % int(z_sign), Vector3(BRIDGE_LEN, 0.04, 0.12), brass)
		edge.position = Vector3(0.0, 0.01, z_sign * (BRIDGE_WIDTH * 0.5 - 0.06))
		body.add_child(edge)

		var handrail := _make_box("BridgeRail_%d" % int(z_sign), Vector3(BRIDGE_LEN, 0.05, 0.05), iron)
		handrail.position = Vector3(0.0, 1.02, z_sign * (BRIDGE_WIDTH * 0.5 - 0.05))
		body.add_child(handrail)

		for px in [-3.6, -1.8, 0.0, 1.8, 3.6]:
			var post := _make_box("RailPost_%d_%.1f" % [int(z_sign), px], Vector3(0.05, 1.02, 0.05), iron)
			post.position = Vector3(px, 0.51, z_sign * (BRIDGE_WIDTH * 0.5 - 0.05))
			body.add_child(post)

	# 齿条滑靴
	for x_shoe in [-3.7, 3.7]:
		var shoe := _make_box("RackShoe_%.1f" % x_shoe, Vector3(0.42, 0.24, 0.55), iron)
		shoe.position = Vector3(x_shoe, -0.58, 0.0)
		body.add_child(shoe)

	# 实心 BoxShape3D 桥面碰撞体
	var col := CollisionShape3D.new()
	col.name = "Col_BridgeDeck"
	var shape := BoxShape3D.new()
	shape.size = Vector3(BRIDGE_LEN, 0.60, BRIDGE_WIDTH)
	col.shape = shape
	col.position = Vector3(0.0, -0.30, 0.0)
	body.add_child(col)

	return body

# ── 4. GravityWeightBody：4 档蓄能重锤（E0–E3） ───────────────────────────────────

func _build_gravity_weight_body() -> void:
	var lead := F03Mats.weight_lead()
	var iron := F03Mats.wrought_iron()
	var brass := F03Mats.polished_brass()

	var body := AnimatableBody3D.new()
	body.name = "GravityWeightBody"
	body.sync_to_physics = true
	body.position = Vector3(WEIGHT_X, _current_weight_y, WEIGHT_Z)

	# 叠层铅块配重主体 + 铸铁箍带 + 顶部黄铜吊环
	var core := _make_box("LeadWeightCore", Vector3(1.10, 1.65, 1.10), lead)
	body.add_child(core)

	for sy in [-0.55, 0.0, 0.55]:
		var strap := _make_box("IronStrap_%.2f" % sy, Vector3(1.18, 0.12, 1.18), iron)
		strap.position = Vector3(0.0, sy, 0.0)
		body.add_child(strap)

	var shackle := _make_cyl("BrassShackle", 0.16, 0.36, brass)
	shackle.position = Vector3(0.0, 1.00, 0.0)
	body.add_child(shackle)

	var col := CollisionShape3D.new()
	col.name = "Col_GravityWeight"
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.16, 1.72, 1.16)
	col.shape = shape
	body.add_child(col)

	add_child(body)
	_weight_body = body

# ── 5. 摆锤扫掠与齿啮合安全检测区（SafetyPocket_Gear） ────────────────────────────

func _build_safety_pocket_gear() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_Gear"
	area.monitoring = true
	area.monitorable = false

	# 1) 底坑摆锤扫掠腔检测盒（y=-3.8..-0.6m）
	var col_pendulum := CollisionShape3D.new()
	col_pendulum.name = "PendulumSweepZone"
	var sh_p := BoxShape3D.new()
	sh_p.size = Vector3(8.5, 3.2, 4.0)
	col_pendulum.shape = sh_p
	col_pendulum.position = Vector3(TOWER_CENTER_X, -2.2, TOWER_CENTER_Z)
	area.add_child(col_pendulum)

	# 2) 主齿轮啮合危险点检测盒（东西两侧 r=6.35m, y=12.0m）
	for x_sign in [-1.0, 1.0]:
		var col_mesh := CollisionShape3D.new()
		col_mesh.name = "GearMeshPinch_%d" % int(x_sign)
		var sh_m := BoxShape3D.new()
		sh_m.size = Vector3(1.0, 1.2, 2.2)
		col_mesh.shape = sh_m
		col_mesh.position = Vector3(TOWER_CENTER_X + x_sign * 6.35, GEAR_Y, TOWER_CENTER_Z)
		area.add_child(col_mesh)

	area.body_entered.connect(_on_safety_gear_body_entered)
	add_child(area)
	_safety_area = area

func _on_safety_gear_body_entered(body: Node3D) -> void:
	if body == null:
		return
	if body == _main_gear or body == _bridge_n or body == _bridge_s or body == _weight_body:
		return
	safety_pocket_entered.emit(body)

# ── 几何辅助（关闭多余阴影，严守 Forward+ 光源预算） ──────────────────────────────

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
