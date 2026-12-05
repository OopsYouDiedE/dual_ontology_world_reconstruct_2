@tool
class_name F30RooftopBridgeAndWaterComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F30 · 水库沉没村镇屋顶跳岛群（S09-05，Level 7，36×20×40m）动态伸缩木桥、浮木排与分块水面复合体。
## 统一坐标系：X in [0..36m], Y in [-8..+12m], Z in [0..40m]。
## 严格遵守 Godot 4.7.2 铁律：
## 1) 所有 AnimatableBody3D(sync_to_physics=true) 先设初始 transform 再 add_child()，每次更新单次原子赋值 transform；
## 2) 安全袋回调严禁 String(body)，仅使用 str(body)；
## 3) apply_water_bus 与 apply_pressure_bus 同帧调用保留各自 _target_* 互不覆写；
## 4) 4 块水面每块 18×20m（AABB <= 36m）且全部动态与水体网格强制 SHADOW_CASTING_SETTING_OFF。

const F30Mats = preload("res://levels/liminal_64/batch_04/f30/F30Materials.gd")

const BRIDGE_Y: float = 4.2
const BRIDGE_Z: float = 9.0
const BRIDGE_LENGTH_X: float = 8.0
const BRIDGE_VISUAL_WIDTH_Z: float = 0.55
const BRIDGE_COL_WIDTH_Z: float = 1.20
const BRIDGE_COL_THICK_Y: float = 0.50

const BRIDGE_X_SLOTS: Array[float] = [18.0, 22.0, 26.0]         # I0=18m 缩回, I1=22m 二层回廊, I2=26m 直通钟楼
const WATER_Y_SLOTS: Array[float] = [-6.4, -1.2, 0.0, 2.4]      # W0=-6.4m, W1=-1.2m, W2=0.0m, W3=+2.4m

const RAFT_WEST_XZ: Vector2 = Vector2(9.5, 23.0)
const RAFT_CENTER_XZ: Vector2 = Vector2(20.5, 27.0)
const RAFT_MAX_SWAY_RAD: float = deg_to_rad(4.5)                 # 严格 <= 12°

const TELEGRAPH_DURATION: float = 0.45
const STEP_TRANSIT_DURATION: float = 1.8
const DWELL_LOCK_DURATION: float = 2.2

enum BridgePhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal bridge_phase_changed(phase: String, bridge_slot: int, water_tier: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_CanonicalMoonlitFlood", "B_HighWaterW3TowerBridge", "C_DrainedVillageStreetW0") var variant_mode: int = 0:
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
		_current_water_y = WATER_Y_SLOTS[water_tier]
		_target_water_y = _current_water_y
		if Engine.is_editor_hint():
			mesh_changed()

@export var counterweight_locked: bool = false:
	set(value):
		if counterweight_locked == value:
			return
		counterweight_locked = value
		if Engine.is_editor_hint():
			mesh_changed()

var _bridge_body: AnimatableBody3D = null
var _raft_west_body: AnimatableBody3D = null
var _raft_center_body: AnimatableBody3D = null
var _water_tiles: Array[MeshInstance3D] = []
var _pocket_deep_water: Area3D = null
var _pocket_bridge_pinch: Area3D = null
var _static_guides: Node3D = null

var _phase: int = BridgePhase.LOCKED
var _phase_timer: float = 0.0
var _bob_time: float = 0.0
var _pressure_tier: int = 0

var _start_bridge_x: float = 22.0
var _target_bridge_x: float = 22.0
var _current_bridge_x: float = 22.0
var _target_bridge_slot: int = 1

var _start_water_y: float = 0.0
var _target_water_y: float = 0.0
var _current_water_y: float = 0.0
var _target_water_tier: int = 2

var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("ab_rooftop_island"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f30_rooftop_bridge_water", variant_mode, bridge_slot, water_tier, counterweight_locked]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(36.0, 0.0),
		Vector2(36.0, 40.0),
		Vector2(0.0, 40.0),
	])


func plan_kind() -> String:
	return "dynamic_rooftop_bridge_and_water"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_bridge_body = null
	_raft_west_body = null
	_raft_center_body = null
	_water_tiles.clear()
	_pocket_deep_water = null
	_pocket_bridge_pinch = null
	_static_guides = null

	_sync_state_from_exports()

	_build_static_bridge_guides()
	_build_rooftop_island_bridge_body()
	_build_floating_raft_body("FloatingRaftWest", RAFT_WEST_XZ, true)
	_build_floating_raft_body("FloatingRaftCenter", RAFT_CENTER_XZ, false)
	_build_water_tiles()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_water: int = water_tier
	var init_bridge: int = bridge_slot
	if variant_mode == 1 and init_water == 2 and init_bridge == 1:
		init_water = 3
		init_bridge = 2
	elif variant_mode == 2 and init_water == 2 and init_bridge == 1:
		init_water = 0
		init_bridge = 0

	water_tier = clampi(init_water, 0, 3)
	bridge_slot = clampi(init_bridge, 0, 2)

	_target_water_tier = water_tier
	_current_water_y = WATER_Y_SLOTS[_target_water_tier]
	_start_water_y = _current_water_y
	_target_water_y = _current_water_y

	_target_bridge_slot = bridge_slot
	_current_bridge_x = BRIDGE_X_SLOTS[_target_bridge_slot]
	_start_bridge_x = _current_bridge_x
	_target_bridge_x = _current_bridge_x

	_phase = BridgePhase.LOCKED
	_phase_timer = 0.0
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_bridge_body = get_node_or_null("ab_rooftop_island") as AnimatableBody3D
	_raft_west_body = get_node_or_null("FloatingRaftWest") as AnimatableBody3D
	_raft_center_body = get_node_or_null("FloatingRaftCenter") as AnimatableBody3D
	_pocket_deep_water = get_node_or_null("SafetyPocket_DeepWaterReset") as Area3D
	_pocket_bridge_pinch = get_node_or_null("SafetyPocket_BridgePinch") as Area3D
	_static_guides = get_node_or_null("RooftopBridgeGuidesStatic") as Node3D

	_water_tiles.clear()
	for tile_name in ["WaterTile_NW", "WaterTile_NE", "WaterTile_SW", "WaterTile_SE"]:
		var tile := get_node_or_null(tile_name) as MeshInstance3D
		if tile != null:
			_water_tiles.append(tile)

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_deep_water, _pocket_bridge_pinch]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 四总线公开接口（同帧调用保留各自 _target_* 互不覆写）
# ==============================================================================

func apply_water_bus(tier: int) -> void:
	if _bridge_body == null:
		_rebind_existing_nodes()

	if tier >= 3:
		var target_b: int = _target_bridge_slot if counterweight_locked else 2
		var outputs: Array[Dictionary] = [
			{"bus": "OpticPulse", "val": "MIRROR_BEACON", "target": "F06"},
			{"bus": "OpticPulse", "val": "MIRROR_BEACON", "target": "F25"},
			{"bus": "WaterBus", "val": "W2", "target": "F31"},
		]
		_begin_transition(target_b, 3, outputs)
	elif tier == 2:
		var target_b: int = _target_bridge_slot if counterweight_locked else 1
		var outputs: Array[Dictionary] = [{"bus": "WaterBus", "val": "W1", "target": "F31"}]
		_begin_transition(target_b, 2, outputs)
	elif tier == 1:
		var target_b: int = _target_bridge_slot if counterweight_locked else 1
		var outputs: Array[Dictionary] = [{"bus": "WaterBus", "val": "W1", "target": "F31"}]
		_begin_transition(target_b, 1, outputs)
	else:
		var target_b: int = _target_bridge_slot if counterweight_locked else 0
		var outputs: Array[Dictionary] = [{"bus": "WaterBus", "val": "W0", "target": "F31"}]
		_begin_transition(target_b, 0, outputs)


func apply_pressure_bus(tier: int) -> void:
	if _bridge_body == null:
		_rebind_existing_nodes()

	# 仅调节配重锁定压力（P0/P1），严禁覆写 _target_water_tier / _target_water_y / _pending_bus_outputs
	_pressure_tier = clampi(tier, 0, 1)
	counterweight_locked = (_pressure_tier >= 1)
	bridge_phase_changed.emit(_phase_to_string(_phase), bridge_slot, water_tier)


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.45s) → STEP_TRANSIT(1.8s) → DWELL_LOCK(2.2s)
# ==============================================================================

func _begin_transition(target_b: int, target_w: int, outputs: Array[Dictionary]) -> void:
	_target_bridge_slot = clampi(target_b, 0, 2)
	_target_water_tier = clampi(target_w, 0, 3)

	_start_bridge_x = _current_bridge_x
	_target_bridge_x = BRIDGE_X_SLOTS[_target_bridge_slot]

	_start_water_y = _current_water_y
	_target_water_y = WATER_Y_SLOTS[_target_water_tier]

	_pending_bus_outputs = outputs
	_set_phase(BridgePhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	bridge_phase_changed.emit(_phase_to_string(_phase), bridge_slot, water_tier)


func _phase_to_string(p: int) -> String:
	match p:
		BridgePhase.LOCKED:
			return "LOCKED"
		BridgePhase.TELEGRAPH:
			return "TELEGRAPH"
		BridgePhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		BridgePhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	_bob_time += delta
	var needs_apply: bool = true

	match _phase:
		BridgePhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(BridgePhase.STEP_TRANSIT)
		BridgePhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_bridge_x = lerpf(_start_bridge_x, _target_bridge_x, eased)
			_current_water_y = lerpf(_start_water_y, _target_water_y, eased)
			if u >= 1.0:
				_current_bridge_x = _target_bridge_x
				_current_water_y = _target_water_y
				bridge_slot = _target_bridge_slot
				water_tier = _target_water_tier
				_set_phase(BridgePhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		BridgePhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(BridgePhase.LOCKED)

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _bridge_body == null:
		_rebind_existing_nodes()

	var jitter_x: float = 0.0
	if _phase == BridgePhase.TELEGRAPH:
		jitter_x = sin(_phase_timer * 44.0) * 0.02

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _bridge_body != null:
		var bridge_origin := Vector3(_current_bridge_x + jitter_x, BRIDGE_Y, BRIDGE_Z)
		_bridge_body.transform = Transform3D(Basis.IDENTITY, bridge_origin)

	# 2 艘漂浮木筏随水面高度同步起伏，温和摆动倾角严格 <= 12°
	var sway_scale: float = 0.0 if _current_water_y <= WATER_Y_SLOTS[0] + 0.1 else 1.0
	if _raft_west_body != null:
		var pitch_w: float = clampf(sin(_bob_time * 1.15) * RAFT_MAX_SWAY_RAD * sway_scale, -deg_to_rad(12.0), deg_to_rad(12.0))
		var roll_w: float = clampf(cos(_bob_time * 0.85) * RAFT_MAX_SWAY_RAD * 0.75 * sway_scale, -deg_to_rad(12.0), deg_to_rad(12.0))
		var bob_w: float = sin(_bob_time * 1.35) * 0.08 * sway_scale
		var w_basis := Basis.from_euler(Vector3(pitch_w, 0.0, roll_w))
		var w_origin := Vector3(RAFT_WEST_XZ.x, _current_water_y + 0.12 + bob_w, RAFT_WEST_XZ.y)
		_raft_west_body.transform = Transform3D(w_basis, w_origin)

	if _raft_center_body != null:
		var pitch_c: float = clampf(cos(_bob_time * 1.05 + 1.1) * RAFT_MAX_SWAY_RAD * sway_scale, -deg_to_rad(12.0), deg_to_rad(12.0))
		var roll_c: float = clampf(sin(_bob_time * 0.92 + 0.6) * RAFT_MAX_SWAY_RAD * 0.75 * sway_scale, -deg_to_rad(12.0), deg_to_rad(12.0))
		var bob_c: float = cos(_bob_time * 1.25 + 0.8) * 0.08 * sway_scale
		var c_basis := Basis.from_euler(Vector3(pitch_c, 0.0, roll_c))
		var c_origin := Vector3(RAFT_CENTER_XZ.x, _current_water_y + 0.12 + bob_c, RAFT_CENTER_XZ.y)
		_raft_center_body.transform = Transform3D(c_basis, c_origin)

	for tile in _water_tiles:
		tile.position.y = _current_water_y


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	if body == null:
		return
	var _body_label: String = str(body)
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态屋顶滑轨与白瓷水尺
# ==============================================================================

func _build_static_bridge_guides() -> void:
	_static_guides = Node3D.new()
	_static_guides.name = "RooftopBridgeGuidesStatic"
	add_child(_static_guides)

	var mat_iron: StandardMaterial3D = F30Mats.weathered_iron_hardware()
	var mat_gauge: StandardMaterial3D = F30Mats.white_porcelain_water_gauge()
	var mat_ridge: StandardMaterial3D = F30Mats.weathered_limestone_ridge()

	for rz in [BRIDGE_Z - 0.58, BRIDGE_Z + 0.58]:
		var r_tag: String = "N" if rz < BRIDGE_Z else "S"
		_add_box(_static_guides, "BridgeGuideRail_%s" % r_tag, Vector3(13.0, 0.18, 0.14), Vector3(20.5, BRIDGE_Y - 0.34, rz), mat_iron)
	_add_box(_static_guides, "BridgeAnchorStone", Vector3(1.6, 1.4, 2.2), Vector3(14.0, BRIDGE_Y - 0.5, BRIDGE_Z), mat_ridge)
	_add_box(_static_guides, "ReservoirWaterGauge", Vector3(0.14, 9.6, 0.55), Vector3(14.85, -1.6, BRIDGE_Z), mat_gauge)


# ==============================================================================
# 几何构建：2. ab_rooftop_island（0.55m 视觉木桥 + 1.20×0.50m 实心防穿模碰撞盒）
# ==============================================================================

func _build_rooftop_island_bridge_body() -> void:
	_bridge_body = AnimatableBody3D.new()
	_bridge_body.name = "ab_rooftop_island"
	_bridge_body.transform = Transform3D(Basis.IDENTITY, Vector3(_current_bridge_x, BRIDGE_Y, BRIDGE_Z))
	_bridge_body.sync_to_physics = true
	add_child(_bridge_body)

	var mat_timber: StandardMaterial3D = F30Mats.aged_timber_bridge()
	var mat_iron: StandardMaterial3D = F30Mats.weathered_iron_hardware()
	var mat_brass: StandardMaterial3D = F30Mats.brass_mooring_ring()
	var mat_lamp: StandardMaterial3D = F30Mats.warm_lantern_glass()
	var mat_mirror: StandardMaterial3D = F30Mats.flood_beacon_mirror()

	# 视觉 0.55m 宽老旧木板桥（长 8.0m）
	_add_box(_bridge_body, "TimberPlankDeck", Vector3(BRIDGE_LENGTH_X, 0.18, BRIDGE_VISUAL_WIDTH_Z), Vector3(0.0, -0.09, 0.0), mat_timber)
	# 下附 1.20m 宽 × 0.50m 厚实心 BoxShape3D 防穿模碰撞盒（顶面齐平本地 y = 0.0）
	_add_box_collider(
		_bridge_body,
		"AntiTunnelBridgeCol",
		Vector3(BRIDGE_LENGTH_X, BRIDGE_COL_THICK_Y, BRIDGE_COL_WIDTH_Z),
		Vector3(0.0, -BRIDGE_COL_THICK_Y * 0.5, 0.0)
	)

	# 底部铁质配重纵梁与系泊黄铜环
	for sz in [-0.26, 0.26]:
		_add_box(_bridge_body, "IronStringer_%d" % int(sz * 100), Vector3(BRIDGE_LENGTH_X - 0.2, 0.24, 0.10), Vector3(0.0, -0.28, sz), mat_iron)
	for px in [-3.6, 0.0, 3.6]:
		_add_cylinder(_bridge_body, "BrassMooringRing_%d" % int(px * 10), 0.12, 0.08, Vector3(px, 0.06, 0.30), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)

	# 钟楼端头导视灯与反射镜标
	_add_box(_bridge_body, "BridgeEndLantern", Vector3(0.28, 0.38, 0.28), Vector3(3.75, 0.65, -0.26), mat_lamp)
	_add_box(_bridge_body, "BeaconMirrorPlate", Vector3(0.14, 0.52, 0.52), Vector3(3.85, 0.52, 0.24), mat_mirror)


# ==============================================================================
# 几何构建：3. 漂浮木筏（FloatingRaftWest / FloatingRaftCenter）
# ==============================================================================

func _build_floating_raft_body(raft_name: String, xz: Vector2, is_west: bool) -> void:
	var raft := AnimatableBody3D.new()
	raft.name = raft_name
	raft.transform = Transform3D(Basis.IDENTITY, Vector3(xz.x, _current_water_y + 0.12, xz.y))
	raft.sync_to_physics = true
	add_child(raft)

	if is_west:
		_raft_west_body = raft
	else:
		_raft_center_body = raft

	var mat_timber: StandardMaterial3D = F30Mats.aged_timber_bridge()
	var mat_iron: StandardMaterial3D = F30Mats.weathered_iron_hardware()
	var mat_brass: StandardMaterial3D = F30Mats.brass_mooring_ring()
	var mat_lamp: StandardMaterial3D = F30Mats.warm_lantern_glass()

	# 3.6×4.8m 实心浮木排与加厚防穿模碰撞盒
	_add_box(raft, "RaftPlankPlatform", Vector3(3.6, 0.34, 4.8), Vector3(0.0, -0.17, 0.0), mat_timber)
	_add_box_collider(raft, "RaftWalkableCol", Vector3(3.6, 0.50, 4.8), Vector3(0.0, -0.25, 0.0))

	for bz in [-1.8, 0.0, 1.8]:
		_add_box(raft, "RaftCrossBinder_%d" % int(bz * 10), Vector3(3.72, 0.12, 0.22), Vector3(0.0, 0.04, bz), mat_iron)
	for rx in [-1.5, 1.5]:
		_add_cylinder(raft, "RaftBrassRing_%d" % int(rx * 10), 0.14, 0.08, Vector3(rx, 0.12, 2.2), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)
	_add_box(raft, "RaftLantern", Vector3(0.28, 0.36, 0.28), Vector3(-1.4, 0.52, -2.0), mat_lamp)


# ==============================================================================
# 几何构建：4. 分块水库水面（4 块 18×20m 网格，AABB <= 36m，全关阴影）
# ==============================================================================

func _build_water_tiles() -> void:
	var mat_water: StandardMaterial3D = F30Mats.dark_cyan_reservoir_water()
	var specs: Array[Dictionary] = [
		{"name": "WaterTile_NW", "pos": Vector3(9.0, _current_water_y, 10.0)},
		{"name": "WaterTile_NE", "pos": Vector3(27.0, _current_water_y, 10.0)},
		{"name": "WaterTile_SW", "pos": Vector3(9.0, _current_water_y, 30.0)},
		{"name": "WaterTile_SE", "pos": Vector3(27.0, _current_water_y, 30.0)},
	]
	for spec in specs:
		var tile := _add_box(self, String(spec["name"]), Vector3(18.0, 0.16, 20.0), spec["pos"], mat_water)
		_water_tiles.append(tile)


# ==============================================================================
# 几何构建：5. 双安全袋 Area3D（SafetyPocket_DeepWaterReset + SafetyPocket_BridgePinch）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_DeepWaterReset：深水底回浮复位区
	_pocket_deep_water = Area3D.new()
	_pocket_deep_water.name = "SafetyPocket_DeepWaterReset"
	_pocket_deep_water.monitoring = true
	_pocket_deep_water.monitorable = false
	_pocket_deep_water.position = Vector3(18.0, -6.8, 20.0)
	add_child(_pocket_deep_water)

	var d_shape := BoxShape3D.new()
	d_shape.size = Vector3(34.0, 2.4, 38.0)
	var d_col := CollisionShape3D.new()
	d_col.name = "DeepWaterResetShape"
	d_col.shape = d_shape
	_pocket_deep_water.add_child(d_col)

	_pocket_deep_water.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_BridgePinch：伸缩木桥防夹区
	_pocket_bridge_pinch = Area3D.new()
	_pocket_bridge_pinch.name = "SafetyPocket_BridgePinch"
	_pocket_bridge_pinch.monitoring = true
	_pocket_bridge_pinch.monitorable = false
	_pocket_bridge_pinch.position = Vector3(22.0, BRIDGE_Y + 0.2, BRIDGE_Z)
	add_child(_pocket_bridge_pinch)

	var b_shape := BoxShape3D.new()
	b_shape.size = Vector3(9.0, 2.2, 2.0)
	var b_col := CollisionShape3D.new()
	b_col.name = "BridgePinchShape"
	b_col.shape = b_shape
	_pocket_bridge_pinch.add_child(b_col)

	_pocket_bridge_pinch.body_entered.connect(_on_safety_pocket_body_entered)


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
