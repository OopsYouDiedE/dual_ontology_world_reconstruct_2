@tool
class_name F35OreCartAndBulkheadGateComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F35 · 海崖嵌壁锡矿与海底矿道（S08-09，20×28×40m）斜井矿车、海底防水铁闸与 4-Bus 状态机复合体。
## 统一坐标系：X in [0..20m], Y in [-16..+12m], Z in [0..40m]。
## 严格遵守三项铁律：
## 1) 所有 AnimatableBody3D(sync_to_physics=true) 先设初始 transform 再 add_child()，每次更新单次原子赋值 transform；
## 2) 安全袋回调严禁 String(body)，仅使用 str(body)；
## 3) apply_pressure_bus 与 apply_water_bus 同帧调用保留各自状态，潮位输入不覆写泵压目标。

const F35Mats = preload("res://levels/liminal_64/batch_05/f35/F35Materials.gd")

const CART_X: float = 8.5
const CART_Z: float = 20.0
const CART_Y_SLOTS: Array[float] = [-12.0, -8.0, -4.0, 0.0] # K0=-12m, K1=-8m, K2=-4m, K3=0m

const GATE_X: float = 10.0
const GATE_Z: float = 14.0
const GATE_CLOSED_Y: float = -14.0
const GATE_OPEN_Y: float = -10.0

const WATER_Y_SLOTS: Array[float] = [-15.6, -12.8, -11.2, -9.6] # W0=-15.6m, W1=-12.8m, W3=-9.6m

const TELEGRAPH_DURATION: float = 0.60
const STEP_TRANSIT_DURATION: float = 2.2
const DWELL_LOCK_DURATION: float = 2.4

enum MinePhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal mine_phase_changed(phase: String, cart_slot: int, gate_open: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_CanonicalCliffTinMine", "B_FullPumpDrainP3W0", "C_PumpFailSeaFloodP0W3") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var cart_slot: int = 1:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if cart_slot == clamped:
			return
		cart_slot = clamped
		_current_cart_y = CART_Y_SLOTS[cart_slot]
		_target_cart_y = _current_cart_y
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var water_tier: int = 1:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if water_tier == clamped:
			return
		water_tier = clamped
		_current_water_y = WATER_Y_SLOTS[water_tier]
		_target_water_y = _current_water_y
		if Engine.is_editor_hint():
			mesh_changed()

@export var gate_open: bool = false:
	set(value):
		if gate_open == value:
			return
		gate_open = value
		_current_gate_y = GATE_OPEN_Y if gate_open else GATE_CLOSED_Y
		_target_gate_y = _current_gate_y
		if Engine.is_editor_hint():
			mesh_changed()

var _cart_body: AnimatableBody3D = null
var _gate_body: AnimatableBody3D = null
var _pocket_cart: Area3D = null
var _pocket_gate: Area3D = null
var _static_rails: Node3D = null
var _water_tile_n: MeshInstance3D = null
var _water_tile_s: MeshInstance3D = null

var _phase: int = MinePhase.LOCKED
var _phase_timer: float = 0.0

var _start_cart_y: float = -8.0
var _target_cart_y: float = -8.0
var _current_cart_y: float = -8.0
var _target_cart_slot: int = 1

var _start_gate_y: float = -14.0
var _target_gate_y: float = -14.0
var _current_gate_y: float = -14.0
var _target_gate_open: bool = false

var _start_water_y: float = -12.8
var _target_water_y: float = -12.8
var _current_water_y: float = -12.8
var _target_water_tier: int = 1

# 独立总线状态，同帧调用互不覆写
var _pressure_tier: int = 1
var _tidal_input_tier: int = 1
var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("ab_incline_ore_cart"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f35_ore_cart_bulkhead_gate", variant_mode, cart_slot, water_tier, gate_open]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(4.0, 10.0),
		Vector2(16.0, 10.0),
		Vector2(16.0, 26.0),
		Vector2(4.0, 26.0),
	])


func plan_kind() -> String:
	return "dynamic_ore_cart_and_undersea_bulkhead"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_cart_body = null
	_gate_body = null
	_pocket_cart = null
	_pocket_gate = null
	_static_rails = null
	_water_tile_n = null
	_water_tile_s = null

	_sync_state_from_exports()

	_build_static_incline_rails()
	_build_incline_ore_cart_body()
	_build_undersea_bulkhead_gate_body()
	_build_tidal_seawater_tiles()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_cart: int = cart_slot
	var init_gate: bool = gate_open
	var init_water: int = water_tier

	if variant_mode == 1 and init_cart == 1 and not init_gate and init_water == 1:
		init_cart = 3
		init_gate = true
		init_water = 0
		_pressure_tier = 3
	elif variant_mode == 2 and init_cart == 1 and not init_gate and init_water == 1:
		init_cart = 0
		init_gate = false
		init_water = 3
		_pressure_tier = 0
	else:
		_pressure_tier = 3 if init_gate else 1

	cart_slot = clampi(init_cart, 0, 3)
	gate_open = init_gate
	water_tier = clampi(init_water, 0, 3)
	_tidal_input_tier = water_tier

	_target_cart_slot = cart_slot
	_current_cart_y = CART_Y_SLOTS[_target_cart_slot]
	_start_cart_y = _current_cart_y
	_target_cart_y = _current_cart_y

	_target_gate_open = gate_open
	_current_gate_y = GATE_OPEN_Y if gate_open else GATE_CLOSED_Y
	_start_gate_y = _current_gate_y
	_target_gate_y = _current_gate_y

	_target_water_tier = water_tier
	_current_water_y = WATER_Y_SLOTS[_target_water_tier]
	_start_water_y = _current_water_y
	_target_water_y = _current_water_y

	_phase = MinePhase.LOCKED
	_phase_timer = 0.0
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_cart_body = get_node_or_null("ab_incline_ore_cart") as AnimatableBody3D
	_gate_body = get_node_or_null("ab_undersea_bulkhead_gate") as AnimatableBody3D
	_pocket_cart = get_node_or_null("SafetyPocket_OreCartPush") as Area3D
	_pocket_gate = get_node_or_null("SafetyPocket_BulkheadPinch") as Area3D
	_static_rails = get_node_or_null("InclineMineRailsStatic") as Node3D
	_water_tile_n = get_node_or_null("TidalWaterTile_N") as MeshInstance3D
	_water_tile_s = get_node_or_null("TidalWaterTile_S") as MeshInstance3D

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_cart, _pocket_gate]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 4-Bus 公开接口（同帧调用保留各自状态，潮位输入不覆写泵压目标）
# ==============================================================================

func apply_pressure_bus(tier: int) -> void:
	if _cart_body == null:
		_rebind_existing_nodes()

	_pressure_tier = tier
	if tier >= 3:
		var outputs: Array[Dictionary] = [{"bus": "WaterBus", "val": "W3", "target": "F36"}]
		_begin_transition(3, true, 0, outputs)
	elif tier == 2:
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W2", "target": "F36"},
			{"bus": "WaterBus", "val": "W1", "target": "F06"},
		]
		_begin_transition(2, _target_gate_open, 1, outputs)
	elif tier <= 0:
		var outputs: Array[Dictionary] = [{"bus": "WaterBus", "val": "W0", "target": "F36"}]
		_begin_transition(0, false, 3, outputs)


func apply_water_bus(tier: int) -> void:
	if _cart_body == null:
		_rebind_existing_nodes()

	# 仅记录潮位输入，严禁覆写泵压目标（_target_cart_slot / _target_gate_open / _pending_bus_outputs）
	_tidal_input_tier = clampi(tier, 0, 3)
	if _phase == MinePhase.LOCKED and _pressure_tier == 1:
		_target_water_tier = _tidal_input_tier
		_start_water_y = _current_water_y
		_target_water_y = WATER_Y_SLOTS[_target_water_tier]
		_set_phase(MinePhase.TELEGRAPH)


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.60s) → STEP_TRANSIT(2.2s) → DWELL_LOCK(2.4s)
# ==============================================================================

func _begin_transition(
	target_cart: int,
	target_gate: bool,
	target_water: int,
	outputs: Array[Dictionary]
) -> void:
	_target_cart_slot = clampi(target_cart, 0, 3)
	_start_cart_y = _current_cart_y
	_target_cart_y = CART_Y_SLOTS[_target_cart_slot]

	_target_gate_open = target_gate
	_start_gate_y = _current_gate_y
	_target_gate_y = GATE_OPEN_Y if _target_gate_open else GATE_CLOSED_Y

	_target_water_tier = clampi(target_water, 0, 3)
	_start_water_y = _current_water_y
	_target_water_y = WATER_Y_SLOTS[_target_water_tier]

	_pending_bus_outputs = outputs
	_set_phase(MinePhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	mine_phase_changed.emit(_phase_to_string(_phase), cart_slot, gate_open)


func _phase_to_string(p: int) -> String:
	match p:
		MinePhase.LOCKED:
			return "LOCKED"
		MinePhase.TELEGRAPH:
			return "TELEGRAPH"
		MinePhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		MinePhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		MinePhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(MinePhase.STEP_TRANSIT)
		MinePhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_cart_y = lerpf(_start_cart_y, _target_cart_y, eased)
			_current_gate_y = lerpf(_start_gate_y, _target_gate_y, eased)
			_current_water_y = lerpf(_start_water_y, _target_water_y, eased)
			needs_apply = true
			if u >= 1.0:
				_current_cart_y = _target_cart_y
				_current_gate_y = _target_gate_y
				_current_water_y = _target_water_y
				cart_slot = _target_cart_slot
				gate_open = _target_gate_open
				water_tier = _target_water_tier
				_set_phase(MinePhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		MinePhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(MinePhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _cart_body == null:
		_rebind_existing_nodes()

	var jitter_y: float = 0.0
	if _phase == MinePhase.TELEGRAPH:
		jitter_y = sin(_phase_timer * 42.0) * 0.022

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _cart_body != null:
		_cart_body.transform = Transform3D(Basis.IDENTITY, Vector3(CART_X, _current_cart_y + jitter_y, CART_Z))

	if _gate_body != null:
		_gate_body.transform = Transform3D(Basis.IDENTITY, Vector3(GATE_X, _current_gate_y + jitter_y, GATE_Z))

	if _water_tile_n != null:
		_water_tile_n.position.y = _current_water_y
	if _water_tile_s != null:
		_water_tile_s.position.y = _current_water_y


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	if body == null:
		return
	var _body_desc: String = str(body)
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态斜井矿轨与防水闸门槽
# ==============================================================================

func _build_static_incline_rails() -> void:
	_static_rails = Node3D.new()
	_static_rails.name = "InclineMineRailsStatic"
	add_child(_static_rails)

	var mat_iron: StandardMaterial3D = F35Mats.cast_iron_pump_bob_and_rails()
	var mat_timber: StandardMaterial3D = F35Mats.tar_black_mine_timber()
	var mat_stone: StandardMaterial3D = F35Mats.verdigris_waterline_stone()

	# 斜井双导轨与矿木枕梁（X=8.5 ± 1.05, Z=20.0, Y in [-14..+2]）
	for rx in [CART_X - 1.05, CART_X + 1.05]:
		var r_tag: String = "W" if rx < CART_X else "E"
		_add_box(_static_rails, "InclineGuideRail_%s" % r_tag, Vector3(0.22, 16.0, 0.28), Vector3(rx, -6.0, CART_Z), mat_iron)
	for sy in [-12.0, -8.0, -4.0, 0.0]:
		_add_box(_static_rails, "ShaftTimberCross_%d" % int(sy), Vector3(3.2, 0.28, 0.28), Vector3(CART_X, sy - 0.55, CART_Z - 1.8), mat_timber)

	# 海底防水铁闸两侧石槽（Z=14.0, X=6.6 / 13.4）
	for gx in [6.6, 13.4]:
		var g_tag: String = "W" if gx < GATE_X else "E"
		_add_box(_static_rails, "BulkheadStoneGroove_%s" % g_tag, Vector3(0.55, 8.6, 1.05), Vector3(gx, -12.0, GATE_Z), mat_stone)


# ==============================================================================
# 几何构建：2. ab_incline_ore_cart（斜井矿车，4 档 K0-K3 单步 4.0m）
# ==============================================================================

func _build_incline_ore_cart_body() -> void:
	_cart_body = AnimatableBody3D.new()
	_cart_body.name = "ab_incline_ore_cart"
	_cart_body.transform = Transform3D(Basis.IDENTITY, Vector3(CART_X, _current_cart_y, CART_Z))
	_cart_body.sync_to_physics = true
	add_child(_cart_body)

	var mat_iron: StandardMaterial3D = F35Mats.cast_iron_pump_bob_and_rails()
	var mat_timber: StandardMaterial3D = F35Mats.tar_black_mine_timber()
	var mat_ore: StandardMaterial3D = F35Mats.light_gray_crushed_rock_ledge()
	var mat_coping: StandardMaterial3D = F35Mats.salt_bleached_granite_coping()
	var mat_brass: StandardMaterial3D = F35Mats.brass_pump_valve_and_porcelain_depth()
	var mat_lamp: StandardMaterial3D = F35Mats.warm_carbide_lamp_glass()

	# 平顶可站立矿车车厢与实心 BoxShape3D 碰撞盒（2.6 × 0.85 × 3.4m，顶面齐平本地 y = 0.0）
	_add_box(_cart_body, "OreCartChassis", Vector3(2.6, 0.45, 3.4), Vector3(0.0, -0.62, 0.0), mat_iron)
	_add_box(_cart_body, "OreCartTimberBox", Vector3(2.4, 0.42, 3.1), Vector3(0.0, -0.21, 0.0), mat_timber)
	_add_box(_cart_body, "CrushedTinOreTop", Vector3(2.1, 0.14, 2.7), Vector3(0.0, -0.02, 0.0), mat_ore)
	_add_box_collider(_cart_body, "OreCartWalkCol", Vector3(2.6, 0.85, 3.4), Vector3(0.0, -0.425, 0.0))

	# 两侧盐渍亮边、四轮、黄铜绞车钩与电石灯
	for sx in [-1.22, 1.22]:
		_add_box(_cart_body, "CartCopingEdge_%d" % int(sx * 100), Vector3(0.16, 0.12, 3.4), Vector3(sx, 0.06, 0.0), mat_coping)
		for wz in [-1.15, 1.15]:
			_add_cylinder(_cart_body, "CartWheel_%d_%d" % [int(sx * 10), int(wz * 10)], 0.26, 0.18, Vector3(sx, -0.82, wz), Vector3(0.0, 0.0, PI * 0.5), mat_iron)
	_add_cylinder(_cart_body, "CartWinchCoupling", 0.16, 0.52, Vector3(0.0, -0.32, -1.85), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)
	_add_box(_cart_body, "CartCarbideLamp", Vector3(0.28, 0.36, 0.28), Vector3(0.0, 0.32, 1.55), mat_lamp)


# ==============================================================================
# 几何构建：3. ab_undersea_bulkhead_gate（0.60m 海底防水铁闸，X=10.0m, Z=14.0m）
# ==============================================================================

func _build_undersea_bulkhead_gate_body() -> void:
	_gate_body = AnimatableBody3D.new()
	_gate_body.name = "ab_undersea_bulkhead_gate"
	_gate_body.transform = Transform3D(Basis.IDENTITY, Vector3(GATE_X, _current_gate_y, GATE_Z))
	_gate_body.sync_to_physics = true
	add_child(_gate_body)

	var mat_iron: StandardMaterial3D = F35Mats.cast_iron_pump_bob_and_rails()
	var mat_stone: StandardMaterial3D = F35Mats.verdigris_waterline_stone()
	var mat_brass: StandardMaterial3D = F35Mats.brass_pump_valve_and_porcelain_depth()

	_add_box(_gate_body, "BulkheadIronSlab", Vector3(6.4, 4.0, 0.60), Vector3(0.0, 0.0, 0.0), mat_iron)
	_add_box_collider(_gate_body, "BulkheadGateCol", Vector3(6.4, 4.0, 0.60), Vector3(0.0, 0.0, 0.0))

	for rx in [-2.4, 0.0, 2.4]:
		_add_box(_gate_body, "BulkheadRib_%d" % int(rx * 10), Vector3(0.24, 3.9, 0.76), Vector3(rx, 0.0, 0.0), mat_iron)
	_add_box(_gate_body, "BulkheadWaterlineTrim", Vector3(6.44, 0.45, 0.66), Vector3(0.0, -1.2, 0.0), mat_stone)
	_add_cylinder(_gate_body, "BulkheadBrassValve", 0.36, 0.16, Vector3(0.0, 0.65, 0.40), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)


# ==============================================================================
# 几何构建：4. 潮渗海水面（南北两块 16×18m 网格，全关阴影）
# ==============================================================================

func _build_tidal_seawater_tiles() -> void:
	var mat_sea: StandardMaterial3D = F35Mats.atlantic_tidal_seawater()
	_water_tile_n = _add_box(self, "TidalWaterTile_N", Vector3(16.0, 0.18, 18.0), Vector3(10.0, _current_water_y, 11.0), mat_sea)
	_water_tile_s = _add_box(self, "TidalWaterTile_S", Vector3(16.0, 0.18, 18.0), Vector3(10.0, _current_water_y, 29.0), mat_sea)


# ==============================================================================
# 几何构建：5. 双安全袋 Area3D（SafetyPocket_OreCartPush + SafetyPocket_BulkheadPinch）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_OreCartPush：斜井矿车水平推离安全区
	_pocket_cart = Area3D.new()
	_pocket_cart.name = "SafetyPocket_OreCartPush"
	_pocket_cart.monitoring = true
	_pocket_cart.monitorable = false
	_pocket_cart.position = Vector3(CART_X, -6.0, CART_Z)
	add_child(_pocket_cart)

	var c_shape := BoxShape3D.new()
	c_shape.size = Vector3(3.2, 14.0, 4.0)
	var c_col := CollisionShape3D.new()
	c_col.name = "OreCartPushShape"
	c_col.shape = c_shape
	_pocket_cart.add_child(c_col)

	_pocket_cart.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_BulkheadPinch：海底防水铁闸底缘防挤压区
	_pocket_gate = Area3D.new()
	_pocket_gate.name = "SafetyPocket_BulkheadPinch"
	_pocket_gate.monitoring = true
	_pocket_gate.monitorable = false
	_pocket_gate.position = Vector3(GATE_X, -15.4, GATE_Z)
	add_child(_pocket_gate)

	var g_shape := BoxShape3D.new()
	g_shape.size = Vector3(6.8, 0.8, 1.2)
	var g_col := CollisionShape3D.new()
	g_col.name = "BulkheadPinchShape"
	g_col.shape = g_shape
	_pocket_gate.add_child(g_col)

	_pocket_gate.body_entered.connect(_on_safety_pocket_body_entered)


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
	mesh.radial_segments = 14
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
