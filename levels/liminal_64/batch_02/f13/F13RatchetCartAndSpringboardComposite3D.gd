@tool
class_name F13RatchetCartAndSpringboardComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F13 · 木构过山车排架空腔 (S02-07，48×20×24m) — 深红木包铜 5 档棘轮过山车台车、
## E3 侧向滑动跳板、避车安全台与四总线确定性状态机复合体。
## Local origin (0, 0, 0) maps to F13 footprint [0..48] x [-4..20] x [0..24].

const F13Mats := preload("res://levels/liminal_64/batch_02/f13/F13Materials.gd")

signal cart_phase_changed(phase: String, slot_idx: int, board_extended: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum CartPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const CART_SLOTS_X: Array[float] = [12.00, 16.00, 20.00, 24.00, 28.00] # T0..T4, 4.0m step

const TRACK_Y: float = 12.40
const TRACK_Z: float = 12.00

const BOARD_X: float = 20.00
const BOARD_Y: float = 12.00
const BOARD_RETRACT_Z: float = 14.20
const BOARD_EXTEND_Z: float = 17.00 # 侧向滑出 2.8m

const TELEGRAPH_DURATION_S: float = 0.45
const STEP_DURATION_S: float = 1.80
const DWELL_DURATION_S: float = 2.00

@export_group("Variant State")
@export_enum("A_Canonical", "B_RatchetCartAtT4", "C_JammedCartBrokenCatwalk") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					cart_slot = 4
					springboard_extended = false
					cart_locked = false
				elif variant_mode == 2:
					cart_slot = 2
					springboard_extended = true
					cart_locked = true
				else:
					cart_slot = 0
					springboard_extended = false
					cart_locked = false
				mesh_changed()

@export_range(0, 4) var cart_slot: int = 0:
	set(v):
		var clamped := clampi(v, 0, 4)
		if cart_slot != clamped:
			cart_slot = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var springboard_extended: bool = false:
	set(v):
		if springboard_extended != v:
			springboard_extended = v
			if Engine.is_editor_hint():
				mesh_changed()

@export var cart_locked: bool = false:
	set(v):
		if cart_locked != v:
			cart_locked = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("Runtime Bus State")
@export_range(0, 3, 1) var pressure_tier: int = 2

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var cart_phase: int = CartPhase.LOCKED
var _phase_timer: float = 0.0
var _target_slot: int = 0
var _emit_t4_on_finish: bool = false

var _start_x: float = 12.00
var _end_x: float = 12.00
var _current_x: float = 12.00
var _current_board_z: float = BOARD_RETRACT_Z
var _target_board_z: float = BOARD_RETRACT_Z

var _cart_body: AnimatableBody3D = null
var _board_body: AnimatableBody3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("RatchetCoasterCartBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_target_slot = clampi(cart_slot, 0, 4)
	_current_x = CART_SLOTS_X[_target_slot]
	_current_board_z = BOARD_EXTEND_Z if springboard_extended else BOARD_RETRACT_Z
	_target_board_z = _current_board_z

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, cart_slot, springboard_extended, cart_locked]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(10.0, 0.0, 9.0)),
		to_plan(Vector3(32.0, 0.0, 9.0)),
		to_plan(Vector3(32.0, 0.0, 19.0)),
		to_plan(Vector3(10.0, 0.0, 19.0)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_cart_body = null
	_board_body = null
	_safety_area = null

	_sync_state_from_exports()
	_build_crest_track_and_markers()
	_build_ratchet_coaster_cart()
	_build_side_springboard()
	_build_safety_pocket_track_bay()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_cart_body = get_node_or_null("RatchetCoasterCartBody") as AnimatableBody3D
	_board_body = get_node_or_null("SideSpringboardBody") as AnimatableBody3D
	if _cart_body != null:
		_cart_body.sync_to_physics = true
	if _board_body != null:
		_board_body.sync_to_physics = true
	_safety_area = get_node_or_null("SafetyPocket_TrackBay") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_track_bay_entered):
		_safety_area.body_entered.connect(_on_safety_track_bay_entered)

# ── 四总线公开触发接口 ────────────────────────────────────────────────────────────

## 1. PressureBus 驱动：记录 pressure_tier；F16 回传 P0 时解锁、收回跳板并退回 T0 封锁顶层出口
func apply_pressure_bus(tier: int) -> void:
	pressure_tier = clampi(tier, 0, 3)
	if pressure_tier <= 0:
		cart_locked = false
		springboard_extended = false
		_target_board_z = BOARD_RETRACT_Z
		_begin_cart_transition(0, false)

## 2. ClockPulse 驱动：CLK_1 且 P2+ 且未锁死时步进一档（抵 T4 发射 P2->F16）；CLK_LOCK 锁车伸跳板发射 CLK_4->F14
func apply_clock_pulse(pulse: String) -> void:
	if pulse == "CLK_1":
		if pressure_tier < 2 or cart_locked:
			return
		if cart_phase != CartPhase.LOCKED:
			return
		var next_slot := mini(cart_slot + 1, 4)
		_begin_cart_transition(next_slot, next_slot == 4)
	elif pulse == "CLK_LOCK":
		cart_locked = true
		springboard_extended = true
		_target_board_z = BOARD_EXTEND_Z
		_phase_timer = 0.0
		_set_phase(CartPhase.LOCKED)
		bus_output_emitted.emit("ClockPulse", "CLK_4", "F14")

func _begin_cart_transition(desired_slot: int, emit_t4: bool) -> void:
	_target_slot = clampi(desired_slot, 0, 4)
	_emit_t4_on_finish = emit_t4
	_start_x = _current_x
	_end_x = CART_SLOTS_X[_target_slot]
	_phase_timer = 0.0
	_set_phase(CartPhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	cart_phase = new_phase
	cart_phase_changed.emit(PHASE_NAMES[cart_phase], cart_slot, springboard_extended)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	# 侧向滑动跳板平滑伸出/收回 2.8m
	if not is_equal_approx(_current_board_z, _target_board_z):
		_current_board_z = move_toward(_current_board_z, _target_board_z, 2.2 * delta)
		if _board_body != null:
			_board_body.position.z = _current_board_z

	if cart_locked:
		return

	match cart_phase:
		CartPhase.LOCKED:
			pass
		CartPhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(CartPhase.STEP_TRANSIT)
		CartPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_current_x = lerpf(_start_x, _end_x, s)
			_apply_transforms()
			if u >= 1.0:
				cart_slot = _target_slot
				_current_x = _end_x
				_apply_transforms()
				if _emit_t4_on_finish and cart_slot == 4:
					_emit_t4_on_finish = false
					bus_output_emitted.emit("PressureBus", "P2", "F16")
				_phase_timer = 0.0
				_set_phase(CartPhase.DWELL_LOCK)
		CartPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(CartPhase.LOCKED)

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
	if _cart_body == null:
		_rebind_existing_nodes()
	if _cart_body != null:
		_cart_body.position = Vector3(_current_x, TRACK_Y, TRACK_Z)
	if _board_body != null:
		_board_body.position = Vector3(BOARD_X, BOARD_Y, _current_board_z)

# ── 1. 顶峰过山车双轨、棘轮齿条与 T0–T4 白瓷区段牌 ─────────────────────────────────

func _build_crest_track_and_markers() -> void:
	var iron := F13Mats.black_iron_bolt()
	var pine := F13Mats.asphalt_dark_pine()
	var porcelain := F13Mats.porcelain_zone_plaque()

	var grp := Node3D.new()
	grp.name = "CrestRatchetTrack"
	add_child(grp)

	# 双股钢轨 + 中央防倒退棘轮齿条（x=10..32）
	for z_off in [-0.85, 0.85]:
		var rail := _make_box("TrackSteelRail_%.2f" % z_off, Vector3(22.0, 0.16, 0.14), iron)
		rail.position = Vector3(21.0, TRACK_Y - 0.42, TRACK_Z + z_off)
		grp.add_child(rail)

	var ratchet := _make_box("CenterRatchetRack", Vector3(22.0, 0.14, 0.26), iron)
	ratchet.position = Vector3(21.0, TRACK_Y - 0.44, TRACK_Z)
	grp.add_child(ratchet)

	# 每 4m 涂白瓷区段编号牌（T0..T4）+ 重木轨枕
	for idx in range(CART_SLOTS_X.size()):
		var tx := CART_SLOTS_X[idx]
		var sleeper := _make_box("TrackSleeper_T%d" % idx, Vector3(0.50, 0.50, 2.60), pine)
		sleeper.position = Vector3(tx, TRACK_Y - 0.72, TRACK_Z)
		grp.add_child(sleeper)

		var plaque := _make_box("ZonePlaque_T%d" % idx, Vector3(0.55, 0.34, 0.06), porcelain)
		plaque.position = Vector3(tx, TRACK_Y + 0.50, TRACK_Z - 1.45)
		grp.add_child(plaque)

# ── 2. RatchetCoasterCartBody（1900 深红木包铜过山车台车，顶部平顺可站踏板） ────────

func _build_ratchet_coaster_cart() -> void:
	var redwood := F13Mats.redwood_coaster_car()
	var brass := F13Mats.brass_brake_lever()
	var iron := F13Mats.black_iron_bolt()
	var catwalk := F13Mats.gray_pine_catwalk()
	var edge := F13Mats.bleached_hardwood_edge()

	var body := AnimatableBody3D.new()
	body.name = "RatchetCoasterCartBody"
	body.sync_to_physics = true
	body.position = Vector3(_current_x, TRACK_Y, TRACK_Z)

	# 车体底盘 + 深红木厢体
	var chassis := _make_box("CartIronChassis", Vector3(3.60, 0.24, 2.00), iron)
	chassis.position = Vector3(0.0, -0.18, 0.0)
	body.add_child(chassis)

	var hull := _make_box("RedwoodCartBody", Vector3(3.40, 0.82, 2.10), redwood)
	hull.position = Vector3(0.0, 0.35, 0.0)
	body.add_child(hull)

	# 顶部平顺可站立踏板 + 日晒发白硬木跳缘
	var top_deck := _make_box("CartTopWalkDeck", Vector3(3.50, 0.12, 2.20), catwalk)
	top_deck.position = Vector3(0.0, 0.82, 0.0)
	body.add_child(top_deck)

	for z_sign in [-1.0, 1.0]:
		var lip := _make_box("CartBleachedEdge_%d" % int(z_sign), Vector3(3.50, 0.06, 0.16), edge)
		lip.position = Vector3(0.0, 0.89, z_sign * 1.02)
		body.add_child(lip)

	# 包铜护角、黄铜闸把与 4 只黑铁钢轮
	for x_sign in [-1.0, 1.0]:
		var bumper := _make_box("BrassBumper_%d" % int(x_sign), Vector3(0.14, 0.55, 2.18), brass)
		bumper.position = Vector3(x_sign * 1.74, 0.35, 0.0)
		body.add_child(bumper)

		for z_sign in [-1.0, 1.0]:
			var wheel := _make_cyl("SteelWheel_%d_%d" % [int(x_sign), int(z_sign)], 0.28, 0.16, iron)
			wheel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			wheel.position = Vector3(x_sign * 1.25, -0.22, z_sign * 0.85)
			body.add_child(wheel)

	var lever := _make_cyl("BrassBrakeLever", 0.04, 0.85, brass)
	lever.position = Vector3(1.20, 1.20, -0.82)
	lever.rotation_degrees = Vector3(0.0, 0.0, -18.0)
	body.add_child(lever)

	var col := CollisionShape3D.new()
	col.name = "Col_CoasterCart"
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.60, 1.20, 2.24)
	col.shape = shape
	col.position = Vector3(0.0, 0.30, 0.0)
	body.add_child(col)

	add_child(body)
	_cart_body = body

# ── 3. SideSpringboardBody（E3=+12m 侧向滑动跳板，滑出 2.8m） ───────────────────────

func _build_side_springboard() -> void:
	var iron := F13Mats.black_iron_bolt()
	var catwalk := F13Mats.gray_pine_catwalk()
	var edge := F13Mats.bleached_hardwood_edge()

	var body := AnimatableBody3D.new()
	body.name = "SideSpringboardBody"
	body.sync_to_physics = true
	body.position = Vector3(BOARD_X, BOARD_Y, _current_board_z)

	var frame := _make_box("SpringboardIronFrame", Vector3(2.40, 0.24, 3.20), iron)
	frame.position = Vector3(0.0, -0.18, 0.0)
	body.add_child(frame)

	var deck := _make_box("SpringboardPineDeck", Vector3(2.40, 0.10, 3.20), catwalk)
	deck.position = Vector3(0.0, -0.05, 0.0)
	body.add_child(deck)

	var lip := _make_box("SpringboardFrontEdge", Vector3(2.40, 0.06, 0.20), edge)
	lip.position = Vector3(0.0, 0.01, 1.50)
	body.add_child(lip)

	var col := CollisionShape3D.new()
	col.name = "Col_Springboard"
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.44, 0.36, 3.24)
	col.shape = shape
	col.position = Vector3(0.0, -0.18, 0.0)
	body.add_child(col)

	add_child(body)
	_board_body = body

# ── 4. 避车安全台 Area3D（SafetyPocket_TrackBay） ──────────────────────────────────

func _build_safety_pocket_track_bay() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_TrackBay"
	area.monitoring = true
	area.monitorable = false

	for bx in [14.0, 26.0]:
		var col := CollisionShape3D.new()
		col.name = "TrackRefugeBay_%.1f" % bx
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.0, 2.2, 1.4)
		col.shape = shape
		col.position = Vector3(bx, TRACK_Y + 0.8, TRACK_Z + 2.2)
		area.add_child(col)

	area.body_entered.connect(_on_safety_track_bay_entered)
	add_child(area)
	_safety_area = area

func _on_safety_track_bay_entered(body: Node3D) -> void:
	if body == null or body == _cart_body or body == _board_body:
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
