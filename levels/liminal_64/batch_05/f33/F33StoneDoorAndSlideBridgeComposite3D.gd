@tool
class_name F33StoneDoorAndSlideBridgeComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F33 · 玛丽金街被埋地下旧街（S07-02，20×16×36m）气动推拉封堵石门、斜坡浮式滑桥与 4-Bus 状态机复合体。
## 统一坐标系：X in [0..20m], Y in [-12..+4m], Z in [0..36m]。
## 严格遵守三项铁律：
## 1) 所有 AnimatableBody3D(sync_to_physics=true) 先设初始 transform 再 add_child()，每次更新单次原子赋值 transform；
## 2) 安全袋回调严禁 String(body)，仅使用 str(body)；
## 3) apply_pressure_bus 与 apply_water_bus 同帧调用保留各自目标状态与输出队列，互不覆写。

const F33Mats = preload("res://levels/liminal_64/batch_05/f33/F33Materials.gd")

const DOOR_Y: float = -8.2
const DOOR_Z: float = 14.0
const DOOR_CLOSED_X: float = 10.0
const DOOR_OPEN_X: float = 6.0

const BRIDGE_X: float = 10.0
const BRIDGE_Z: float = 22.0
const BRIDGE_LENGTH_X: float = 8.4
const BRIDGE_WIDTH_Z: float = 1.10
const BRIDGE_Y_SLOTS: Array[float] = [-8.0, -4.0, 0.0]         # M0=-8m, M1=-4m, M2=0m 齐平二层窗廊

const WATER_Y_SLOTS: Array[float] = [-11.6, -9.8, -8.0, -5.6]  # W0=-11.6m, W2=-8.0m, W3=-5.6m

const TELEGRAPH_DURATION: float = 0.50
const STEP_TRANSIT_DURATION: float = 2.2
const DWELL_LOCK_DURATION: float = 2.2

enum ClosePhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal close_phase_changed(phase: String, bridge_slot: int, door_open: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_CanonicalBuriedClose", "B_PneumaticCellarOpenP2", "C_FloodedShopBridgeW3") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 2) var bridge_slot: int = 1:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if bridge_slot == clamped:
			return
		bridge_slot = clamped
		_current_bridge_y = BRIDGE_Y_SLOTS[bridge_slot]
		_target_bridge_y = _current_bridge_y
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var water_tier: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if water_tier == clamped:
			return
		water_tier = clamped
		_current_water_y = WATER_Y_SLOTS[water_tier]
		_target_water_y = _current_water_y
		if Engine.is_editor_hint():
			mesh_changed()

@export var door_open: bool = false:
	set(value):
		if door_open == value:
			return
		door_open = value
		_current_door_x = DOOR_OPEN_X if door_open else DOOR_CLOSED_X
		_target_door_x = _current_door_x
		if Engine.is_editor_hint():
			mesh_changed()

var _door_body: AnimatableBody3D = null
var _bridge_body: AnimatableBody3D = null
var _pocket_door_pinch: Area3D = null
var _pocket_cellar_trap: Area3D = null
var _static_guides: Node3D = null
var _water_tile_n: MeshInstance3D = null
var _water_tile_s: MeshInstance3D = null

var _phase: int = ClosePhase.LOCKED
var _phase_timer: float = 0.0

var _start_door_x: float = 10.0
var _target_door_x: float = 10.0
var _current_door_x: float = 10.0
var _target_door_open: bool = false

var _start_bridge_y: float = -4.0
var _target_bridge_y: float = -4.0
var _current_bridge_y: float = -4.0
var _target_bridge_slot: int = 1

var _start_water_y: float = -11.6
var _target_water_y: float = -11.6
var _current_water_y: float = -11.6
var _target_water_tier: int = 0

var _pressure_tier: int = 0
var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("ab_sealed_stone_door"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f33_stone_door_slide_bridge", variant_mode, bridge_slot, water_tier, door_open]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(4.0, 10.0),
		Vector2(16.0, 10.0),
		Vector2(16.0, 28.0),
		Vector2(4.0, 28.0),
	])


func plan_kind() -> String:
	return "dynamic_stone_door_and_slide_bridge"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_door_body = null
	_bridge_body = null
	_pocket_door_pinch = null
	_pocket_cellar_trap = null
	_static_guides = null
	_water_tile_n = null
	_water_tile_s = null

	_sync_state_from_exports()

	_build_static_door_and_bridge_guides()
	_build_sealed_stone_door_body()
	_build_sloped_slide_bridge_body()
	_build_seepage_water_tiles()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_open: bool = door_open
	var init_bridge: int = bridge_slot
	var init_water: int = water_tier

	if variant_mode == 1 and not init_open and init_bridge == 1 and init_water == 0:
		init_open = true
		init_bridge = 1
		init_water = 0
		_pressure_tier = 2
	elif variant_mode == 2 and not init_open and init_bridge == 1 and init_water == 0:
		init_open = false
		init_bridge = 2
		init_water = 3
		_pressure_tier = 0
	else:
		_pressure_tier = 2 if init_open else 0

	door_open = init_open
	bridge_slot = clampi(init_bridge, 0, 2)
	water_tier = clampi(init_water, 0, 3)

	_target_door_open = door_open
	_current_door_x = DOOR_OPEN_X if door_open else DOOR_CLOSED_X
	_start_door_x = _current_door_x
	_target_door_x = _current_door_x

	_target_bridge_slot = bridge_slot
	_current_bridge_y = BRIDGE_Y_SLOTS[_target_bridge_slot]
	_start_bridge_y = _current_bridge_y
	_target_bridge_y = _current_bridge_y

	_target_water_tier = water_tier
	_current_water_y = WATER_Y_SLOTS[_target_water_tier]
	_start_water_y = _current_water_y
	_target_water_y = _current_water_y

	_phase = ClosePhase.LOCKED
	_phase_timer = 0.0
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_door_body = get_node_or_null("ab_sealed_stone_door") as AnimatableBody3D
	_bridge_body = get_node_or_null("ab_sloped_slide_bridge") as AnimatableBody3D
	_pocket_door_pinch = get_node_or_null("SafetyPocket_DoorPinch") as Area3D
	_pocket_cellar_trap = get_node_or_null("SafetyPocket_CellarTrap") as Area3D
	_static_guides = get_node_or_null("CloseDoorAndBridgeGuidesStatic") as Node3D
	_water_tile_n = get_node_or_null("SeepageWaterTile_N") as MeshInstance3D
	_water_tile_s = get_node_or_null("SeepageWaterTile_S") as MeshInstance3D

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_door_pinch, _pocket_cellar_trap]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 4-Bus 公开接口（同帧调用保留各自目标状态与待发信号，互不覆写）
# ==============================================================================

func apply_pressure_bus(tier: int) -> void:
	if _door_body == null:
		_rebind_existing_nodes()

	_pressure_tier = tier
	if tier >= 2:
		_target_door_open = true
		_start_door_x = _current_door_x
		_target_door_x = DOOR_OPEN_X
		_queue_bus_output("PressureBus", "P1", "F34")
		_start_or_refresh_transition()
	elif tier <= 0:
		_target_door_open = false
		_start_door_x = _current_door_x
		_target_door_x = DOOR_CLOSED_X
		_start_or_refresh_transition()


func apply_water_bus(tier: int) -> void:
	if _bridge_body == null:
		_rebind_existing_nodes()

	if tier >= 3:
		_target_water_tier = 3
		_target_bridge_slot = 2
		_queue_bus_output("WaterBus", "W2", "F36")
	elif tier <= 0:
		_target_water_tier = 0
		_target_bridge_slot = 0
		_queue_bus_output("WaterBus", "W0", "F36")
	else:
		_target_water_tier = clampi(tier, 1, 2)
		_target_bridge_slot = 1

	_start_water_y = _current_water_y
	_target_water_y = WATER_Y_SLOTS[_target_water_tier]
	_start_bridge_y = _current_bridge_y
	_target_bridge_y = BRIDGE_Y_SLOTS[_target_bridge_slot]
	_start_or_refresh_transition()


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.50s) → STEP_TRANSIT(2.2s) → DWELL_LOCK(2.2s)
# ==============================================================================

func _queue_bus_output(bus_name: String, state_val: Variant, target_hint: String) -> void:
	for existing in _pending_bus_outputs:
		if String(existing["bus"]) == bus_name and String(existing["target"]) == target_hint:
			existing["val"] = state_val
			return
	_pending_bus_outputs.append({"bus": bus_name, "val": state_val, "target": target_hint})


func _start_or_refresh_transition() -> void:
	if _phase == ClosePhase.LOCKED or _phase == ClosePhase.DWELL_LOCK:
		_set_phase(ClosePhase.TELEGRAPH)
	elif _phase == ClosePhase.STEP_TRANSIT:
		_phase_timer = 0.0


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	close_phase_changed.emit(_phase_to_string(_phase), bridge_slot, door_open)


func _phase_to_string(p: int) -> String:
	match p:
		ClosePhase.LOCKED:
			return "LOCKED"
		ClosePhase.TELEGRAPH:
			return "TELEGRAPH"
		ClosePhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		ClosePhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		ClosePhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(ClosePhase.STEP_TRANSIT)
		ClosePhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_door_x = lerpf(_start_door_x, _target_door_x, eased)
			_current_bridge_y = lerpf(_start_bridge_y, _target_bridge_y, eased)
			_current_water_y = lerpf(_start_water_y, _target_water_y, eased)
			needs_apply = true
			if u >= 1.0:
				_current_door_x = _target_door_x
				_current_bridge_y = _target_bridge_y
				_current_water_y = _target_water_y
				door_open = _target_door_open
				bridge_slot = _target_bridge_slot
				water_tier = _target_water_tier
				_set_phase(ClosePhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		ClosePhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(ClosePhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _door_body == null:
		_rebind_existing_nodes()

	var jitter_x: float = 0.0
	if _phase == ClosePhase.TELEGRAPH:
		jitter_x = sin(_phase_timer * 42.0) * 0.02

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _door_body != null:
		var door_origin := Vector3(_current_door_x + jitter_x, DOOR_Y, DOOR_Z)
		_door_body.transform = Transform3D(Basis.IDENTITY, door_origin)

	if _bridge_body != null:
		var bridge_origin := Vector3(BRIDGE_X, _current_bridge_y, BRIDGE_Z)
		_bridge_body.transform = Transform3D(Basis.IDENTITY, bridge_origin)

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
# 几何构建：1. 静态封堵门导槽与斜坡滑桥竖向导柱
# ==============================================================================

func _build_static_door_and_bridge_guides() -> void:
	_static_guides = Node3D.new()
	_static_guides.name = "CloseDoorAndBridgeGuidesStatic"
	add_child(_static_guides)

	var mat_timber: StandardMaterial3D = F33Mats.tar_black_timber_brace()
	var mat_pipe: StandardMaterial3D = F33Mats.ochre_steam_pipe()
	var mat_sill: StandardMaterial3D = F33Mats.pale_sandstone_windowsill()

	# 封堵石门上下导轨与气动主蒸汽管
	_add_box(_static_guides, "StoneDoorTopTrack", Vector3(8.6, 0.32, 0.92), Vector3(8.0, DOOR_Y + 1.82, DOOR_Z), mat_timber)
	_add_box(_static_guides, "StoneDoorBottomTrack", Vector3(8.6, 0.20, 0.92), Vector3(8.0, DOOR_Y - 1.72, DOOR_Z), mat_sill)
	_add_cylinder(_static_guides, "PneumaticSteamMain", 0.14, 7.6, Vector3(8.0, DOOR_Y + 2.15, DOOR_Z + 0.35), Vector3(0.0, 0.0, PI * 0.5), mat_pipe)

	# 斜坡浮式滑桥东西竖向导向木柱（x = 5.6 / 14.4, z = 22.0）
	for gx in [5.6, 14.4]:
		var g_tag: String = "W" if gx < BRIDGE_X else "E"
		_add_box(_static_guides, "BridgeGuidePost_%s" % g_tag, Vector3(0.32, 10.6, 0.32), Vector3(gx, -4.0, BRIDGE_Z), mat_timber)


# ==============================================================================
# 几何构建：2. ab_sealed_stone_door（封堵墙内气动推拉厚石门，Y=-8.2m, Z=14.0m）
# ==============================================================================

func _build_sealed_stone_door_body() -> void:
	_door_body = AnimatableBody3D.new()
	_door_body.name = "ab_sealed_stone_door"
	_door_body.transform = Transform3D(Basis.IDENTITY, Vector3(_current_door_x, DOOR_Y, DOOR_Z))
	_door_body.sync_to_physics = true
	add_child(_door_body)

	var mat_stone: StandardMaterial3D = F33Mats.damp_dark_sandstone_wall()
	var mat_sill: StandardMaterial3D = F33Mats.pale_sandstone_windowsill()
	var mat_timber: StandardMaterial3D = F33Mats.tar_black_timber_brace()
	var mat_brass: StandardMaterial3D = F33Mats.brass_wall_lamp_valve()
	var mat_num: StandardMaterial3D = F33Mats.white_porcelain_house_number()

	# 3.8 × 3.2 × 0.72m 实心厚砂岩石门与碰撞盒
	_add_box(_door_body, "SealedStoneSlab", Vector3(3.8, 3.2, 0.72), Vector3(0.0, 0.0, 0.0), mat_stone)
	_add_box_collider(_door_body, "SealedStoneDoorCol", Vector3(3.8, 3.2, 0.72), Vector3(0.0, 0.0, 0.0))

	# 浅砂岩门楣压边、沥青黑木斜撑、黄铜气动阀与白瓷门牌
	_add_box(_door_body, "StoneDoorLintel", Vector3(3.9, 0.28, 0.80), Vector3(0.0, 1.48, 0.0), mat_sill)
	for bx in [-1.4, 1.4]:
		_add_box(_door_body, "TimberBrace_%d" % int(bx * 10), Vector3(0.24, 3.1, 0.82), Vector3(bx, 0.0, 0.0), mat_timber)
	_add_cylinder(_door_body, "PneumaticBrassValve", 0.24, 0.22, Vector3(0.0, -0.15, 0.44), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)
	_add_box(_door_body, "CellarHouseNumber", Vector3(0.68, 0.42, 0.08), Vector3(0.0, 0.85, 0.40), mat_num)


# ==============================================================================
# 几何构建：3. ab_sloped_slide_bridge（斜坡浮式木滑桥，宽 1.10m 实心 BoxShape3D）
# ==============================================================================

func _build_sloped_slide_bridge_body() -> void:
	_bridge_body = AnimatableBody3D.new()
	_bridge_body.name = "ab_sloped_slide_bridge"
	_bridge_body.transform = Transform3D(Basis.IDENTITY, Vector3(BRIDGE_X, _current_bridge_y, BRIDGE_Z))
	_bridge_body.sync_to_physics = true
	add_child(_bridge_body)

	var mat_oak: StandardMaterial3D = F33Mats.aged_oak_tenement_floor()
	var mat_timber: StandardMaterial3D = F33Mats.tar_black_timber_brace()
	var mat_sill: StandardMaterial3D = F33Mats.pale_sandstone_windowsill()
	var mat_brass: StandardMaterial3D = F33Mats.brass_wall_lamp_valve()
	var mat_lamp: StandardMaterial3D = F33Mats.warm_gas_sconce_glass()

	# 8.4 × 0.36 × 1.10m 实心可走橡木滑桥与 BoxShape3D 碰撞盒（顶面齐平本地 y = 0.0）
	_add_box(_bridge_body, "SlideBridgeDeck", Vector3(BRIDGE_LENGTH_X, 0.24, BRIDGE_WIDTH_Z), Vector3(0.0, -0.12, 0.0), mat_oak)
	_add_box_collider(_bridge_body, "SlideBridgeWalkCol", Vector3(BRIDGE_LENGTH_X, 0.36, BRIDGE_WIDTH_Z), Vector3(0.0, -0.18, 0.0))

	# 底部浮箱木梁、浅砂岩跳边与北侧护栏
	_add_box(_bridge_body, "BridgeFloatKeel", Vector3(BRIDGE_LENGTH_X - 0.4, 0.42, 0.88), Vector3(0.0, -0.45, 0.0), mat_timber)
	_add_box(_bridge_body, "BridgeCurb_S", Vector3(BRIDGE_LENGTH_X, 0.12, 0.14), Vector3(0.0, 0.06, BRIDGE_WIDTH_Z * 0.5 - 0.07), mat_sill)
	_add_box(_bridge_body, "BridgeRailTop_N", Vector3(BRIDGE_LENGTH_X, 0.09, 0.09), Vector3(0.0, 1.02, -BRIDGE_WIDTH_Z * 0.5 + 0.06), mat_timber)
	for px in [-3.8, -1.9, 0.0, 1.9, 3.8]:
		_add_box(_bridge_body, "BridgePost_%d" % int(px * 10), Vector3(0.09, 0.98, 0.09), Vector3(px, 0.50, -BRIDGE_WIDTH_Z * 0.5 + 0.06), mat_timber)

	_add_cylinder(_bridge_body, "BridgeFloatValve", 0.16, 0.38, Vector3(3.6, 0.35, -0.42), Vector3.ZERO, mat_brass)
	_add_box(_bridge_body, "BridgeGasSconce", Vector3(0.28, 0.36, 0.28), Vector3(-3.6, 1.32, -0.48), mat_lamp)


# ==============================================================================
# 几何构建：4. 渗水水面（南北两块 16×16m 网格，全关阴影）
# ==============================================================================

func _build_seepage_water_tiles() -> void:
	var mat_water: StandardMaterial3D = F33Mats.dark_seepage_water()
	_water_tile_n = _add_box(self, "SeepageWaterTile_N", Vector3(16.0, 0.16, 16.0), Vector3(10.0, _current_water_y, 10.0), mat_water)
	_water_tile_s = _add_box(self, "SeepageWaterTile_S", Vector3(16.0, 0.16, 16.0), Vector3(10.0, _current_water_y, 26.0), mat_water)


# ==============================================================================
# 几何构建：5. 双安全袋 Area3D（SafetyPocket_DoorPinch + SafetyPocket_CellarTrap）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_DoorPinch：气动厚石门防夹安全区
	_pocket_door_pinch = Area3D.new()
	_pocket_door_pinch.name = "SafetyPocket_DoorPinch"
	_pocket_door_pinch.monitoring = true
	_pocket_door_pinch.monitorable = false
	_pocket_door_pinch.position = Vector3(11.9, DOOR_Y, DOOR_Z)
	add_child(_pocket_door_pinch)

	var d_shape := BoxShape3D.new()
	d_shape.size = Vector3(0.5, 3.2, 1.2)
	var d_col := CollisionShape3D.new()
	d_col.name = "DoorPinchShape"
	d_col.shape = d_shape
	_pocket_door_pinch.add_child(d_col)

	_pocket_door_pinch.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_CellarTrap：地窖暗门坑安全捕获区
	_pocket_cellar_trap = Area3D.new()
	_pocket_cellar_trap.name = "SafetyPocket_CellarTrap"
	_pocket_cellar_trap.monitoring = true
	_pocket_cellar_trap.monitorable = false
	_pocket_cellar_trap.position = Vector3(10.0, -10.8, 18.0)
	add_child(_pocket_cellar_trap)

	var c_shape := BoxShape3D.new()
	c_shape.size = Vector3(6.0, 2.0, 8.0)
	var c_col := CollisionShape3D.new()
	c_col.name = "CellarTrapShape"
	c_col.shape = c_shape
	_pocket_cellar_trap.add_child(c_col)

	_pocket_cellar_trap.body_entered.connect(_on_safety_pocket_body_entered)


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
