@tool
class_name F26RetractablePoolBridgeAndWaterBusComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F26 · 维多利亚公共浴场巨池（S05-07，Level 37，28×16×40m）双段伸缩活动桥与池水位动态复合体。
## 统一坐标系：X in [0..28m], Y in [-4..+12m], Z in [0..40m]。
## 严格遵守两项铁律：
## 1) AnimatableBody3D(sync_to_physics=true) 每次更新使用单次原子赋值 body.transform = Transform3D(basis, pos)；
## 2) 单块水面 AABB <= 20m：池面水体拆分为南北 2 块 12×14m 独立网格（全关闭阴影）。

const F26Mats = preload("res://levels/liminal_64/batch_04/f26/F26Materials.gd")

const POOL_CENTER_X: float = 14.0
const POOL_CENTER_Z: float = 20.0
const BRIDGE_Y: float = 0.25
const BRIDGE_Z: float = 20.0
const BRIDGE_LENGTH_X: float = 8.0
const BRIDGE_WIDTH_Z: float = 2.2

const BRIDGE_X_SLOTS: Array[float] = [4.0, 8.0, 12.0]             # B0=4m 缩回, B1=8m 通池心岛, B2=12m 全跨
const WATER_Y_SLOTS: Array[float] = [-3.65, -1.8, -0.4, 0.4]      # W0=-3.65m 排空 .. W3=+0.4m 满池溢流
const VARIANT_C_WATER_Y: float = -1.9                             # 变体 C 水位骤降 1.5m 至 -1.9m

const TELEGRAPH_DURATION: float = 0.55
const STEP_TRANSIT_DURATION: float = 2.0
const DWELL_LOCK_DURATION: float = 2.0

enum PoolPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal pool_phase_changed(phase: String, bridge_slot: int, water_tier: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_Canonical", "B_DrainedPoolSecretDoor", "C_WaterDrop1500mm") var variant_mode: int = 0:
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
		_current_bridge_x = BRIDGE_X_SLOTS[bridge_slot]
		_target_bridge_x = _current_bridge_x
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var water_tier: int = 2:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if water_tier == clamped:
			return
		water_tier = clamped
		_current_water_y = VARIANT_C_WATER_Y if variant_mode == 2 else WATER_Y_SLOTS[water_tier]
		_target_water_y = _current_water_y
		if Engine.is_editor_hint():
			mesh_changed()

var _bridge_body: AnimatableBody3D = null
var _water_body: AnimatableBody3D = null
var _pocket_drain: Area3D = null
var _pocket_retract: Area3D = null
var _static_guides: Node3D = null

var _phase: int = PoolPhase.LOCKED
var _phase_timer: float = 0.0
var _bridge_locked: bool = false

var _start_bridge_x: float = 8.0
var _target_bridge_x: float = 8.0
var _current_bridge_x: float = 8.0
var _target_bridge_slot: int = 1

var _start_water_y: float = -0.4
var _target_water_y: float = -0.4
var _current_water_y: float = -0.4
var _target_water_tier: int = 2

var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("RetractableTimberBridgeBody"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f26_retractable_pool_bridge_water_bus", variant_mode, bridge_slot, water_tier]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(4.0, 6.0),
		Vector2(20.0, 6.0),
		Vector2(20.0, 34.0),
		Vector2(4.0, 34.0),
	])


func plan_kind() -> String:
	return "dynamic_retractable_pool_bridge_and_water"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_bridge_body = null
	_water_body = null
	_pocket_drain = null
	_pocket_retract = null
	_static_guides = null

	_sync_state_from_exports()

	_build_static_bridge_tracks()
	_build_retractable_timber_bridge_body()
	_build_pool_water_level_body()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_bridge: int = bridge_slot
	var init_water: int = water_tier
	if variant_mode == 1 and init_bridge == 1 and init_water == 2:
		init_bridge = 0
		init_water = 0

	_target_bridge_slot = clampi(init_bridge, 0, 2)
	_current_bridge_x = BRIDGE_X_SLOTS[_target_bridge_slot]
	_start_bridge_x = _current_bridge_x
	_target_bridge_x = _current_bridge_x

	_target_water_tier = clampi(init_water, 0, 3)
	_current_water_y = VARIANT_C_WATER_Y if variant_mode == 2 else WATER_Y_SLOTS[_target_water_tier]
	_start_water_y = _current_water_y
	_target_water_y = _current_water_y

	_phase = PoolPhase.LOCKED
	_phase_timer = 0.0
	_bridge_locked = false
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_bridge_body = get_node_or_null("RetractableTimberBridgeBody") as AnimatableBody3D
	_water_body = get_node_or_null("PoolWaterLevelBody") as AnimatableBody3D
	_pocket_drain = get_node_or_null("SafetyPocket_DrainSluice") as Area3D
	_pocket_retract = get_node_or_null("SafetyPocket_BridgeRetractGap") as Area3D
	_static_guides = get_node_or_null("PoolBridgeTracksStatic") as Node3D

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_drain, _pocket_retract]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 四总线公开接口
# ==============================================================================

func apply_water_bus(tier: int) -> void:
	if _bridge_body == null:
		_rebind_existing_nodes()

	if tier >= 2:
		var target_w: int = clampi(tier, 2, 3)
		var target_y: float = WATER_Y_SLOTS[target_w]
		var target_b: int = bridge_slot if _bridge_locked else 1
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W3", "target": "F27"},
			{"bus": "PressureBus", "val": "P2", "target": "F29"},
		]
		_begin_transition(target_b, target_w, target_y, outputs)
	elif tier <= 0:
		var target_b: int = bridge_slot if _bridge_locked else 0
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W0", "target": "F27"},
		]
		_begin_transition(target_b, 0, WATER_Y_SLOTS[0], outputs)
	else:
		_begin_transition(bridge_slot, 1, WATER_Y_SLOTS[1], [])


func apply_pressure_bus(tier: int) -> void:
	if _bridge_body == null:
		_rebind_existing_nodes()

	if tier >= 3:
		_bridge_locked = false
		var target_b: int = 2 if bridge_slot >= 1 else 1
		var outputs: Array[Dictionary] = [
			{"bus": "PressureBus", "val": "P2", "target": "F29"},
			{"bus": "WaterBus", "val": "W3", "target": "F27"},
		]
		_begin_transition(target_b, water_tier, _current_water_y, outputs)
	elif tier <= 0:
		_bridge_locked = true
		_pending_bus_outputs.clear()
		_start_bridge_x = _current_bridge_x
		_target_bridge_x = _current_bridge_x
		_start_water_y = _current_water_y
		_target_water_y = _current_water_y
		_set_phase(PoolPhase.LOCKED)
		_apply_transforms()
		bus_output_emitted.emit("PressureBus", "P0", "F29")


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.55s) → STEP_TRANSIT(2.0s) → DWELL_LOCK(2.0s)
# ==============================================================================

func _begin_transition(
	target_b: int,
	target_w: int,
	target_y: float,
	outputs: Array[Dictionary]
) -> void:
	_target_bridge_slot = clampi(target_b, 0, 2)
	_target_water_tier = clampi(target_w, 0, 3)

	_start_bridge_x = _current_bridge_x
	_target_bridge_x = BRIDGE_X_SLOTS[_target_bridge_slot]

	_start_water_y = _current_water_y
	_target_water_y = VARIANT_C_WATER_Y if variant_mode == 2 else target_y

	_pending_bus_outputs = outputs
	_set_phase(PoolPhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	pool_phase_changed.emit(_phase_to_string(_phase), bridge_slot, water_tier)


func _phase_to_string(p: int) -> String:
	match p:
		PoolPhase.LOCKED:
			return "LOCKED"
		PoolPhase.TELEGRAPH:
			return "TELEGRAPH"
		PoolPhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		PoolPhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		PoolPhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(PoolPhase.STEP_TRANSIT)
		PoolPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_bridge_x = lerpf(_start_bridge_x, _target_bridge_x, eased)
			_current_water_y = lerpf(_start_water_y, _target_water_y, eased)
			needs_apply = true
			if u >= 1.0:
				_current_bridge_x = _target_bridge_x
				_current_water_y = _target_water_y
				bridge_slot = _target_bridge_slot
				water_tier = _target_water_tier
				_set_phase(PoolPhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		PoolPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(PoolPhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _bridge_body == null:
		_rebind_existing_nodes()

	var jitter_x: float = 0.0
	if _phase == PoolPhase.TELEGRAPH:
		jitter_x = sin(_phase_timer * 42.0) * 0.02

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _bridge_body != null:
		var b_origin := Vector3(_current_bridge_x + jitter_x, BRIDGE_Y, BRIDGE_Z)
		_bridge_body.transform = Transform3D(Basis.IDENTITY, b_origin)

	if _water_body != null:
		var w_origin := Vector3(POOL_CENTER_X, _current_water_y, POOL_CENTER_Z)
		_water_body.transform = Transform3D(Basis.IDENTITY, w_origin)


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态活动桥滑轨槽与水尺深度牌
# ==============================================================================

func _build_static_bridge_tracks() -> void:
	_static_guides = Node3D.new()
	_static_guides.name = "PoolBridgeTracksStatic"
	add_child(_static_guides)

	var mat_marble: StandardMaterial3D = F26Mats.carrara_marble_coping()
	var mat_bronze: StandardMaterial3D = F26Mats.dark_bronze_railing()
	var mat_brass: StandardMaterial3D = F26Mats.brass_valve_and_depth_plate()

	for rz in [BRIDGE_Z - 1.18, BRIDGE_Z + 1.18]:
		var r_tag: String = "N" if rz < BRIDGE_Z else "S"
		_add_box(_static_guides, "BridgeSlideTrack_%s" % r_tag, Vector3(12.4, 0.18, 0.22), Vector3(6.8, BRIDGE_Y - 0.22, rz), mat_bronze)
		_add_box(_static_guides, "TrackCoping_%s" % r_tag, Vector3(6.4, 0.14, 0.32), Vector3(3.8, BRIDGE_Y - 0.18, rz), mat_marble)

	# 池壁黄铜水深标尺牌
	_add_box(_static_guides, "PoolDepthPlate", Vector3(0.12, 3.6, 0.65), Vector3(8.05, -1.6, 10.0), mat_brass)


# ==============================================================================
# 几何构建：2. RetractableTimberBridgeBody（8.0×2.2m 伸缩木质活动桥）
# ==============================================================================

func _build_retractable_timber_bridge_body() -> void:
	_bridge_body = AnimatableBody3D.new()
	_bridge_body.name = "RetractableTimberBridgeBody"
	_bridge_body.transform = Transform3D(Basis.IDENTITY, Vector3(_current_bridge_x, BRIDGE_Y, BRIDGE_Z))
	_bridge_body.sync_to_physics = true
	add_child(_bridge_body)

	var mat_teak: StandardMaterial3D = F26Mats.teak_retractable_bridge()
	var mat_marble: StandardMaterial3D = F26Mats.carrara_marble_coping()
	var mat_bronze: StandardMaterial3D = F26Mats.dark_bronze_railing()
	var mat_brass: StandardMaterial3D = F26Mats.brass_valve_and_depth_plate()
	var mat_lamp: StandardMaterial3D = F26Mats.cloister_gas_globe_glow()

	# 平顶实心 8.0×2.2m 柚木活动桥面与碰撞体
	_add_box(_bridge_body, "TimberBridgeDeck", Vector3(BRIDGE_LENGTH_X, 0.26, BRIDGE_WIDTH_Z), Vector3(0.0, -0.13, 0.0), mat_teak)
	_add_box_collider(_bridge_body, "TimberBridgeCol", Vector3(BRIDGE_LENGTH_X, 0.30, BRIDGE_WIDTH_Z), Vector3(0.0, -0.13, 0.0))

	# 两侧卡拉拉大理石收边与黄铜护栏
	for sz in [-BRIDGE_WIDTH_Z * 0.5 + 0.09, BRIDGE_WIDTH_Z * 0.5 - 0.09]:
		var s_tag: String = "N" if sz < 0.0 else "S"
		_add_box(_bridge_body, "BridgeEdgeCoping_%s" % s_tag, Vector3(BRIDGE_LENGTH_X, 0.12, 0.18), Vector3(0.0, 0.06, sz), mat_marble)
		_add_box(_bridge_body, "BrassHandrailTop_%s" % s_tag, Vector3(BRIDGE_LENGTH_X - 0.3, 0.09, 0.09), Vector3(0.0, 1.02, sz), mat_brass)
		for px in [-3.7, -1.85, 0.0, 1.85, 3.7]:
			_add_box(_bridge_body, "RailPost_%s_%d" % [s_tag, int(px * 10)], Vector3(0.09, 0.96, 0.09), Vector3(px, 0.52, sz), mat_bronze)

	# 铜蒸汽哨、锁销与端头煤气球灯
	_add_cylinder(_bridge_body, "CopperSteamWhistle", 0.10, 0.72, Vector3(3.65, 1.32, -0.95), Vector3.ZERO, mat_brass)
	_add_cylinder(_bridge_body, "BridgeLockPin_N", 0.08, 0.44, Vector3(3.85, 0.14, -0.75), Vector3.ZERO, mat_brass)
	_add_cylinder(_bridge_body, "BridgeLockPin_S", 0.08, 0.44, Vector3(3.85, 0.14, 0.75), Vector3.ZERO, mat_brass)
	_add_box(_bridge_body, "BridgeEndGasGlobe", Vector3(0.32, 0.36, 0.32), Vector3(3.65, 1.30, 0.95), mat_lamp)


# ==============================================================================
# 几何构建：3. PoolWaterLevelBody（南北 2 块 12×14m 水体 AABB<=20m + 池底排污暗闸板）
# ==============================================================================

func _build_pool_water_level_body() -> void:
	_water_body = AnimatableBody3D.new()
	_water_body.name = "PoolWaterLevelBody"
	_water_body.transform = Transform3D(Basis.IDENTITY, Vector3(POOL_CENTER_X, _current_water_y, POOL_CENTER_Z))
	_water_body.sync_to_physics = true
	add_child(_water_body)

	var mat_water: StandardMaterial3D = F26Mats.pool_aqua_water()
	var mat_mosaic: StandardMaterial3D = F26Mats.mosaic_waterline_blue()
	var mat_bronze: StandardMaterial3D = F26Mats.dark_bronze_railing()
	var mat_brass: StandardMaterial3D = F26Mats.brass_valve_and_depth_plate()

	# 铁律：单块水面 AABB <= 20m，拆分为南北 2 块 12×14m 网格（世界 z=13.0 与 z=27.0），全关阴影
	_add_box(_water_body, "PoolWaterSurface_North", Vector3(12.0, 0.16, 14.0), Vector3(0.0, -0.08, -7.0), mat_water)
	_add_box(_water_body, "PoolWaterSurface_South", Vector3(12.0, 0.16, 14.0), Vector3(0.0, -0.08, 7.0), mat_water)

	# 水面边缘蓝瓷水线浮标条
	_add_box(_water_body, "WaterlineTrim_N", Vector3(11.8, 0.08, 0.24), Vector3(0.0, 0.01, -13.9), mat_mosaic)
	_add_box(_water_body, "WaterlineTrim_S", Vector3(11.8, 0.08, 0.24), Vector3(0.0, 0.01, 13.9), mat_mosaic)

	# 池底排污暗闸板（随水位结构同步锚于水体下方）
	_add_box(_water_body, "DrainSluiceGatePlate", Vector3(2.8, 0.24, 2.8), Vector3(0.0, -0.55, 0.0), mat_bronze)
	_add_cylinder(_water_body, "DrainSluiceHandwheel", 0.42, 0.14, Vector3(0.0, -0.34, 0.0), Vector3.ZERO, mat_brass)


# ==============================================================================
# 几何构建：4. 双安全槽 Area3D（SafetyPocket_DrainSluice + SafetyPocket_BridgeRetractGap）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_DrainSluice：池底排污暗闸防抽吸安全槽
	_pocket_drain = Area3D.new()
	_pocket_drain.name = "SafetyPocket_DrainSluice"
	_pocket_drain.monitoring = true
	_pocket_drain.monitorable = false
	_pocket_drain.position = Vector3(POOL_CENTER_X, -3.4, POOL_CENTER_Z)
	add_child(_pocket_drain)

	var d_shape := BoxShape3D.new()
	d_shape.size = Vector3(4.8, 1.6, 4.8)
	var d_col := CollisionShape3D.new()
	d_col.name = "DrainSluicePocketShape"
	d_col.shape = d_shape
	_pocket_drain.add_child(d_col)

	_pocket_drain.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_BridgeRetractGap：活动桥回缩岸口防夹安全槽
	_pocket_retract = Area3D.new()
	_pocket_retract.name = "SafetyPocket_BridgeRetractGap"
	_pocket_retract.monitoring = true
	_pocket_retract.monitorable = false
	_pocket_retract.position = Vector3(6.0, 0.6, BRIDGE_Z)
	add_child(_pocket_retract)

	var r_shape := BoxShape3D.new()
	r_shape.size = Vector3(2.4, 2.2, 3.0)
	var r_col := CollisionShape3D.new()
	r_col.name = "BridgeRetractGapShape"
	r_col.shape = r_shape
	_pocket_retract.add_child(r_col)

	_pocket_retract.body_entered.connect(_on_safety_pocket_body_entered)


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
