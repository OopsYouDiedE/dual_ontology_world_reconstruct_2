@tool
class_name F16SpiralRailcarAndFloodGateComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F16 · 360° 螺旋穿山铁路隧道 (S08-08，36×36×16m) — 4 档螺旋检修台车、
## 西侧下洞口防洪铁闸、避车壁龛防碾压安全区与四总线确定性状态机复合体。
## Local origin (0, 0, 0) maps to F16 footprint [0..36] x [-4..16] x [0..36], center at (18, 0, 18).

const F16Mats := preload("res://levels/liminal_64/batch_02/f16/F16Materials.gd")

signal railcar_phase_changed(phase: String, slot_idx: int, gate_closed: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum RailcarPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const SLOT_ANGLES_DEG: Array[float] = [210.0, 240.0, 270.0, 300.0] # K0..K3
const SLOT_HEIGHTS_Y: Array[float] = [-3.30, -2.60, -1.90, -1.20]

const SPIRAL_CENTER_X: float = 18.00
const SPIRAL_CENTER_Z: float = 18.00
const SPIRAL_RADIUS: float = 12.00

const FLOOD_GATE_X: float = 1.20
const FLOOD_GATE_Z: float = 18.00
const FLOOD_GATE_OPEN_Y: float = 0.00
const FLOOD_GATE_CLOSED_Y: float = -4.00

const TELEGRAPH_DURATION_S: float = 0.60
const STEP_DURATION_S: float = 2.00
const DWELL_DURATION_S: float = 2.40

@export_group("Variant State")
@export_enum("A_Canonical", "B_FloodGateClosedK3", "C_PhaseShiftCollapse") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					cart_slot = 3
					flood_gate_closed = true
					water_tier = 3
				elif variant_mode == 2:
					cart_slot = 2
					flood_gate_closed = true
					water_tier = 2
				else:
					cart_slot = 0
					flood_gate_closed = false
					water_tier = 0
				mesh_changed()

@export_range(0, 3) var cart_slot: int = 0:
	set(v):
		var clamped := clampi(v, 0, 3)
		if cart_slot != clamped:
			cart_slot = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var flood_gate_closed: bool = false:
	set(v):
		if flood_gate_closed != v:
			flood_gate_closed = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_range(0, 3) var water_tier: int = 0:
	set(v):
		var clamped := clampi(v, 0, 3)
		if water_tier != clamped:
			water_tier = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var railcar_phase: int = RailcarPhase.LOCKED
var _phase_timer: float = 0.0
var _target_slot: int = 0
var _emit_k3_on_finish: bool = false

var _start_angle_deg: float = 210.0
var _end_angle_deg: float = 210.0
var _current_angle_deg: float = 210.0
var _start_y: float = -3.30
var _end_y: float = -3.30
var _current_y: float = -3.30
var _current_gate_y: float = FLOOD_GATE_OPEN_Y
var _target_gate_y: float = FLOOD_GATE_OPEN_Y

var _railcar_body: AnimatableBody3D = null
var _flood_gate: AnimatableBody3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("SpiralRailcarBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_target_slot = clampi(cart_slot, 0, 3)
	_current_angle_deg = SLOT_ANGLES_DEG[_target_slot]
	_current_y = SLOT_HEIGHTS_Y[_target_slot]
	_current_gate_y = FLOOD_GATE_CLOSED_Y if flood_gate_closed else FLOOD_GATE_OPEN_Y
	_target_gate_y = _current_gate_y

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, cart_slot, flood_gate_closed, water_tier]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(1.0, 0.0, 4.0)),
		to_plan(Vector3(32.0, 0.0, 4.0)),
		to_plan(Vector3(32.0, 0.0, 32.0)),
		to_plan(Vector3(1.0, 0.0, 32.0)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_railcar_body = null
	_flood_gate = null
	_safety_area = null

	_sync_state_from_exports()
	_build_km_markers_and_portal_guides()
	_build_spiral_railcar_body()
	_build_portal_flood_gate()
	_build_safety_pocket_tunnel_refuge()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_railcar_body = get_node_or_null("SpiralRailcarBody") as AnimatableBody3D
	_flood_gate = get_node_or_null("PortalFloodGateBody") as AnimatableBody3D
	if _railcar_body != null:
		_railcar_body.sync_to_physics = true
	if _flood_gate != null:
		_flood_gate.sync_to_physics = true
	_safety_area = get_node_or_null("SafetyPocket_TunnelRefuge") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_refuge_entered):
		_safety_area.body_entered.connect(_on_safety_refuge_entered)

# ── 四总线公开触发接口 ────────────────────────────────────────────────────────────

## 1. PressureBus 驱动：F13 发 P2 且 LOCKED 时步进 1 档；抵 K3 跨批向 F07 发射 CLK_1 & P2
func apply_pressure_bus(tier: int) -> void:
	if tier < 2:
		return
	if railcar_phase != RailcarPhase.LOCKED:
		return
	var next_slot := mini(cart_slot + 1, 3)
	_begin_railcar_transition(next_slot, next_slot == 3)

## 2. WaterBus 驱动：F15 灌 W3 降防洪闸锁闭并回水 W2->F11 + P0->F13；排 W0 升闸并同步 W0->F07
func apply_water_bus(tier: int) -> void:
	water_tier = clampi(tier, 0, 3)
	if water_tier >= 3:
		flood_gate_closed = true
		_target_gate_y = FLOOD_GATE_CLOSED_Y
		railcar_phase_changed.emit(PHASE_NAMES[railcar_phase], cart_slot, flood_gate_closed)
		bus_output_emitted.emit("WaterBus", "W2", "F11")
		bus_output_emitted.emit("PressureBus", "P0", "F13")
	elif water_tier <= 0:
		flood_gate_closed = false
		_target_gate_y = FLOOD_GATE_OPEN_Y
		railcar_phase_changed.emit(PHASE_NAMES[railcar_phase], cart_slot, flood_gate_closed)
		bus_output_emitted.emit("WaterBus", "W0", "F07")

## 3. ClockPulse 驱动：收到 CLK_1 且未锁死时亦可驱动台车步进 1 档
func apply_clock_pulse(pulse: String) -> void:
	if pulse != "CLK_1":
		return
	if railcar_phase != RailcarPhase.LOCKED:
		return
	var next_slot := mini(cart_slot + 1, 3)
	_begin_railcar_transition(next_slot, next_slot == 3)

func _begin_railcar_transition(desired_slot: int, emit_k3: bool) -> void:
	_target_slot = clampi(desired_slot, 0, 3)
	_emit_k3_on_finish = emit_k3
	_start_angle_deg = _current_angle_deg
	_end_angle_deg = SLOT_ANGLES_DEG[_target_slot]
	_start_y = _current_y
	_end_y = SLOT_HEIGHTS_Y[_target_slot]
	_phase_timer = 0.0
	_set_phase(RailcarPhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	railcar_phase = new_phase
	railcar_phase_changed.emit(PHASE_NAMES[railcar_phase], cart_slot, flood_gate_closed)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	# 下洞口防洪铁闸平滑升降 4.0m
	if not is_equal_approx(_current_gate_y, _target_gate_y):
		_current_gate_y = move_toward(_current_gate_y, _target_gate_y, 2.0 * delta)
		if _flood_gate != null:
			_flood_gate.position.y = _current_gate_y

	match railcar_phase:
		RailcarPhase.LOCKED:
			pass
		RailcarPhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(RailcarPhase.STEP_TRANSIT)
		RailcarPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_current_angle_deg = lerpf(_start_angle_deg, _end_angle_deg, s)
			_current_y = lerpf(_start_y, _end_y, s)
			_apply_transforms()
			if u >= 1.0:
				cart_slot = _target_slot
				_current_angle_deg = _end_angle_deg
				_current_y = _end_y
				_apply_transforms()
				if _emit_k3_on_finish and cart_slot == 3:
					_emit_k3_on_finish = false
					bus_output_emitted.emit("ClockPulse", "CLK_1", "F07")
					bus_output_emitted.emit("PressureBus", "P2", "F07")
				_phase_timer = 0.0
				_set_phase(RailcarPhase.DWELL_LOCK)
		RailcarPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(RailcarPhase.LOCKED)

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
	if _railcar_body == null:
		_rebind_existing_nodes()
	if _railcar_body != null:
		var rad := deg_to_rad(_current_angle_deg)
		var px := SPIRAL_CENTER_X + cos(rad) * SPIRAL_RADIUS
		var pz := SPIRAL_CENTER_Z + sin(rad) * SPIRAL_RADIUS
		_railcar_body.position = Vector3(px, _current_y, pz)
		# 车体切向对齐螺旋轨道前进方向
		_railcar_body.rotation = Vector3(0.0, -rad, 0.0)
	if _flood_gate != null:
		_flood_gate.position = Vector3(FLOOD_GATE_X, _current_gate_y, FLOOD_GATE_Z)

# ── 1. K0–K3 白瓷公里标、红铜回流气管与西洞口防洪闸槽 ────────────────────────────────

func _build_km_markers_and_portal_guides() -> void:
	var porcelain := F16Mats.porcelain_km_marker()
	var steel := F16Mats.soot_arch_steel()
	var copper := F16Mats.copper_air_pipe()

	var grp := Node3D.new()
	grp.name = "TunnelRailcarGuides"
	add_child(grp)

	for i in range(4):
		var rad := deg_to_rad(SLOT_ANGLES_DEG[i])
		var mx := SPIRAL_CENTER_X + cos(rad) * (SPIRAL_RADIUS - 2.6)
		var mz := SPIRAL_CENTER_Z + sin(rad) * (SPIRAL_RADIUS - 2.6)
		var plaque := _make_box("KmPlaque_K%d" % i, Vector3(0.10, 0.36, 0.56), porcelain)
		plaque.position = Vector3(mx, SLOT_HEIGHTS_Y[i] + 1.8, mz)
		plaque.rotation.y = -rad
		grp.add_child(plaque)

	# 西下洞口防洪铁闸双侧导槽 + 顶部红铜气压回流管
	for z_off in [-3.25, 3.25]:
		var guide := _make_box("FloodGateGuide_%.2f" % z_off, Vector3(0.56, 8.6, 0.32), steel)
		guide.position = Vector3(FLOOD_GATE_X, -2.0, FLOOD_GATE_Z + z_off)
		grp.add_child(guide)

	var air_pipe := _make_cyl("PortalCopperAirPipe", 0.14, 6.8, copper)
	air_pipe.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	air_pipe.position = Vector3(FLOOD_GATE_X + 0.4, 2.4, FLOOD_GATE_Z)
	grp.add_child(air_pipe)

# ── 2. SpiralRailcarBody（1900 隧道手摇/气压检修台车 + 暖色机车头灯罩 + 可站踏台） ───

func _build_spiral_railcar_body() -> void:
	var steel := F16Mats.soot_arch_steel()
	var sleeper := F16Mats.creosote_sleeper()
	var coping := F16Mats.pale_refuge_coping()
	var brass := F16Mats.brass_phone_box()
	var lamp := F16Mats.signal_lamp_glow()

	var body := AnimatableBody3D.new()
	body.name = "SpiralRailcarBody"
	body.sync_to_physics = true

	# 车架底盘 + 可站木踏台（顶面齐平 y=+0.55m，带高对比浅白跳缘）
	var chassis := _make_box("RailcarSteelChassis", Vector3(2.10, 0.28, 3.80), steel)
	chassis.position = Vector3(0.0, 0.30, 0.0)
	body.add_child(chassis)

	var deck := _make_box("RailcarTimberDeck", Vector3(2.24, 0.14, 3.90), sleeper)
	deck.position = Vector3(0.0, 0.50, 0.0)
	body.add_child(deck)

	for x_sign in [-1.0, 1.0]:
		var edge := _make_box("DeckPaleEdge_%d" % int(x_sign), Vector3(0.16, 0.06, 3.90), coping)
		edge.position = Vector3(x_sign * 1.04, 0.58, 0.0)
		body.add_child(edge)

		for z_sign in [-1.0, 1.0]:
			var wheel := _make_cyl("RailWheel_%d_%d" % [int(x_sign), int(z_sign)], 0.28, 0.16, steel)
			wheel.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			wheel.position = Vector3(x_sign * 0.82, 0.16, z_sign * 1.35)
			body.add_child(wheel)

	# 中央手摇/气压压杆泵塔
	var pump_post := _make_box("PneumaticPumpTower", Vector3(0.45, 0.95, 0.45), brass)
	pump_post.position = Vector3(0.0, 1.02, -0.20)
	body.add_child(pump_post)

	var lever_bar := _make_box("HandPumpBar", Vector3(0.10, 0.08, 1.45), steel)
	lever_bar.position = Vector3(0.0, 1.52, -0.20)
	body.add_child(lever_bar)

	# 前向暖色机车头灯罩（无阴影）
	var bezel := _make_cyl("HeadlampBrassBezel", 0.28, 0.34, brass)
	bezel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	bezel.position = Vector3(0.0, 0.92, 1.85)
	body.add_child(bezel)

	var lens := _make_cyl("HeadlampWarmLens", 0.23, 0.08, lamp)
	lens.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	lens.position = Vector3(0.0, 0.92, 2.02)
	body.add_child(lens)

	var col := CollisionShape3D.new()
	col.name = "Col_SpiralRailcar"
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.26, 0.72, 3.96)
	col.shape = shape
	col.position = Vector3(0.0, 0.36, 0.0)
	body.add_child(col)

	add_child(body)
	_railcar_body = body

# ── 3. PortalFloodGateBody（西侧下洞口 x=1.2, z=18.0 防洪铁闸，行程 4.0m） ───────────

func _build_portal_flood_gate() -> void:
	var steel := F16Mats.soot_arch_steel()
	var brass := F16Mats.brass_phone_box()
	var red_sig := F16Mats.semaphore_red_glow()

	var body := AnimatableBody3D.new()
	body.name = "PortalFloodGateBody"
	body.sync_to_physics = true
	body.position = Vector3(FLOOD_GATE_X, _current_gate_y, FLOOD_GATE_Z)

	var leaf := _make_box("FloodGateSteelLeaf", Vector3(0.46, 4.20, 6.20), steel)
	leaf.position = Vector3(0.0, 2.10, 0.0)
	body.add_child(leaf)

	for ry in [0.8, 2.1, 3.4]:
		var rib := _make_box("FloodGateRib_%.1f" % ry, Vector3(0.58, 0.16, 6.24), steel)
		rib.position = Vector3(0.0, ry, 0.0)
		body.add_child(rib)

	var screw := _make_cyl("FloodGateLiftScrew", 0.08, 2.6, brass)
	screw.position = Vector3(0.0, 5.20, 0.0)
	body.add_child(screw)

	var lamp := _make_cyl("FloodGateSemaphoreLamp", 0.18, 0.22, red_sig)
	lamp.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	lamp.position = Vector3(0.32, 3.60, 0.0)
	body.add_child(lamp)

	var col := CollisionShape3D.new()
	col.name = "Col_PortalFloodGate"
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.56, 4.24, 6.24)
	col.shape = shape
	col.position = Vector3(0.0, 2.10, 0.0)
	body.add_child(col)

	add_child(body)
	_flood_gate = body

# ── 4. 避车壁龛防碾压推入安全区 Area3D（SafetyPocket_TunnelRefuge） ──────────────────

func _build_safety_pocket_tunnel_refuge() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_TunnelRefuge"
	area.monitoring = true
	area.monitorable = false

	for i in range(4):
		var rad := deg_to_rad(SLOT_ANGLES_DEG[i])
		var rx := SPIRAL_CENTER_X + cos(rad) * (SPIRAL_RADIUS - 2.1)
		var rz := SPIRAL_CENTER_Z + sin(rad) * (SPIRAL_RADIUS - 2.1)
		var col := CollisionShape3D.new()
		col.name = "TunnelRefugeNiche_K%d" % i
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.4, 2.3, 1.8)
		col.shape = shape
		col.position = Vector3(rx, SLOT_HEIGHTS_Y[i] + 1.15, rz)
		col.rotation.y = -rad
		area.add_child(col)

	area.body_entered.connect(_on_safety_refuge_entered)
	add_child(area)
	_safety_area = area

func _on_safety_refuge_entered(body: Node3D) -> void:
	if body == null or body == _railcar_body or body == _flood_gate:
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
