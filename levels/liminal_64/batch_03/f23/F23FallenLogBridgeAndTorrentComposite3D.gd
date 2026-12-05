@tool
class_name F23FallenLogBridgeAndTorrentComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F23 · 林下干涸峡谷与巨树倒木独木桥（S09-09，28×20×40m）倒木独木桥与急流水位动态复合体。
## 统一坐标系：X in [0..28m], Y in [-8..+12m], Z in [0..40m]。
## 严格遵守两项物理铁律：
## 1) Godot 4.7.2 AnimatableBody3D(sync_to_physics=true) 原子 transform = Transform3D(basis, pos) 赋值；
## 2) 平顶防滑落铁律：ab_fallen_log_bridge 踩踏碰撞使用 1.6m 宽平顶 BoxShape3D，严禁横放 CylinderShape3D！

const F23Mats = preload("res://levels/liminal_64/batch_03/f23/F23Materials.gd")

const LOG_CENTER_X: float = 14.0
const LOG_DECK_Y: float = 4.0
const LOG_LENGTH_X: float = 16.0
const LOG_WALK_WIDTH_Z: float = 1.6

const SLOT_Z: Array[float] = [20.0, 16.0, 24.0]          # M0=20m 中位, M1=16m 树洞密道, M2=24m 高崖栈道
const WATER_Y: Array[float] = [-4.4, -2.8, -2.0, -0.4]   # W0 干涸(-4.4m) .. W3 急流(-0.4m)

const VARIANT_C_FALL_Y: float = -2.2
const VARIANT_C_TILT_RAD: float = deg_to_rad(16.0)

const TELEGRAPH_DURATION: float = 0.50
const STEP_TRANSIT_DURATION: float = 2.2
const DWELL_LOCK_DURATION: float = 2.0

enum LogPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal log_phase_changed(phase: String, log_slot: int, water_tier: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_Canonical", "B_TorrentM2HighTrail", "C_SnappedLogInGorge") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 2) var log_slot: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if log_slot == clamped:
			return
		log_slot = clamped
		_current_log_z = SLOT_Z[log_slot]
		_target_log_z = _current_log_z
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var water_tier: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if water_tier == clamped:
			return
		water_tier = clamped
		_current_water_y = WATER_Y[water_tier]
		_target_water_y = _current_water_y
		if Engine.is_editor_hint():
			mesh_changed()

@export var cable_locked: bool = false:
	set(value):
		if cable_locked == value:
			return
		cable_locked = value
		if Engine.is_editor_hint():
			mesh_changed()

var _log_body: AnimatableBody3D = null
var _water_body: AnimatableBody3D = null
var _pocket_slot_pinch: Area3D = null
var _pocket_canyon_floor: Area3D = null
var _static_slots: Node3D = null

var _phase: int = LogPhase.LOCKED
var _phase_timer: float = 0.0

var _start_log_z: float = 20.0
var _target_log_z: float = 20.0
var _current_log_z: float = 20.0
var _target_log_slot: int = 0

var _start_water_y: float = -4.4
var _target_water_y: float = -4.4
var _current_water_y: float = -4.4
var _target_water_tier: int = 0

var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("ab_fallen_log_bridge"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f23_fallen_log_bridge_torrent", variant_mode, log_slot, water_tier, cable_locked]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(6.0, 14.0),
		Vector2(22.0, 14.0),
		Vector2(22.0, 26.0),
		Vector2(6.0, 26.0),
	])


func plan_kind() -> String:
	return "dynamic_fallen_log_bridge_and_torrent"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_log_body = null
	_water_body = null
	_pocket_slot_pinch = null
	_pocket_canyon_floor = null
	_static_slots = null

	_sync_state_from_exports()

	_build_static_cliff_slots()
	_build_fallen_log_bridge_body()
	_build_torrent_water_plane_body()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_slot: int = log_slot
	var init_water: int = water_tier
	if variant_mode == 1 and init_slot == 0 and init_water == 0:
		init_slot = 2
		init_water = 3

	_target_log_slot = clampi(init_slot, 0, 2)
	_current_log_z = SLOT_Z[_target_log_slot]
	_start_log_z = _current_log_z
	_target_log_z = _current_log_z

	_target_water_tier = clampi(init_water, 0, 3)
	_current_water_y = WATER_Y[_target_water_tier]
	_start_water_y = _current_water_y
	_target_water_y = _current_water_y

	_phase = LogPhase.LOCKED
	_phase_timer = 0.0
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_log_body = get_node_or_null("ab_fallen_log_bridge") as AnimatableBody3D
	_water_body = get_node_or_null("TorrentWaterPlaneBody") as AnimatableBody3D
	_pocket_slot_pinch = get_node_or_null("SafetyPocket_LogSlotPinch") as Area3D
	_pocket_canyon_floor = get_node_or_null("SafetyPocket_CanyonFloorRefuge") as Area3D
	_static_slots = get_node_or_null("CliffStoneSlotsStatic") as Node3D

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_slot_pinch, _pocket_canyon_floor]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 四总线公开接口
# ==============================================================================

func apply_water_bus(tier: int) -> void:
	if _log_body == null:
		_rebind_existing_nodes()

	if tier >= 3:
		var target_slot: int = log_slot if (cable_locked or variant_mode == 2) else 2
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W2", "target": "F17"},
			{"bus": "PressureBus", "val": "P1", "target": "F24"},
		]
		_begin_transition(target_slot, 3, outputs)
	elif tier == 2:
		var target_slot: int = log_slot if (cable_locked or variant_mode == 2) else 1
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W1", "target": "F17"},
		]
		_begin_transition(target_slot, 2, outputs)
	elif tier <= 0:
		var target_slot: int = log_slot if (cable_locked or variant_mode == 2) else 0
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W0", "target": "F17"},
			{"bus": "PressureBus", "val": "P0", "target": "F24"},
		]
		_begin_transition(target_slot, 0, outputs)
	else:
		_begin_transition(log_slot, 1, [])


func apply_pressure_bus(tier: int) -> void:
	if _log_body == null:
		_rebind_existing_nodes()

	cable_locked = (tier >= 2)
	log_phase_changed.emit(_phase_to_string(_phase), log_slot, water_tier)
	bus_output_emitted.emit("PressureBus", "P1" if cable_locked else "P0", "F24")


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.50s) → STEP_TRANSIT(2.2s) → DWELL_LOCK(2.0s)
# ==============================================================================

func _begin_transition(target_slot: int, target_water: int, outputs: Array[Dictionary]) -> void:
	_target_log_slot = clampi(target_slot, 0, 2)
	_target_water_tier = clampi(target_water, 0, 3)

	_start_log_z = _current_log_z
	_target_log_z = SLOT_Z[_target_log_slot]

	_start_water_y = _current_water_y
	_target_water_y = WATER_Y[_target_water_tier]

	_pending_bus_outputs = outputs
	_set_phase(LogPhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	log_phase_changed.emit(_phase_to_string(_phase), log_slot, water_tier)


func _phase_to_string(p: int) -> String:
	match p:
		LogPhase.LOCKED:
			return "LOCKED"
		LogPhase.TELEGRAPH:
			return "TELEGRAPH"
		LogPhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		LogPhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		LogPhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(LogPhase.STEP_TRANSIT)
		LogPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_log_z = lerpf(_start_log_z, _target_log_z, eased)
			_current_water_y = lerpf(_start_water_y, _target_water_y, eased)
			needs_apply = true
			if u >= 1.0:
				_current_log_z = _target_log_z
				_current_water_y = _target_water_y
				log_slot = _target_log_slot
				water_tier = _target_water_tier
				_set_phase(LogPhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		LogPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(LogPhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _log_body == null:
		_rebind_existing_nodes()

	var jitter_z: float = 0.0
	if _phase == LogPhase.TELEGRAPH:
		jitter_z = sin(_phase_timer * 42.0) * 0.025

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _log_body != null:
		if variant_mode == 2:
			# 变体 C：折断坠入谷底 y=-2.2m，倾斜 16°
			var c_basis := Basis.from_euler(Vector3(0.0, deg_to_rad(6.0), VARIANT_C_TILT_RAD))
			var c_origin := Vector3(LOG_CENTER_X, VARIANT_C_FALL_Y, SLOT_Z[0])
			_log_body.transform = Transform3D(c_basis, c_origin)
		else:
			var log_origin := Vector3(LOG_CENTER_X, LOG_DECK_Y, _current_log_z + jitter_z)
			_log_body.transform = Transform3D(Basis.IDENTITY, log_origin)

	if _water_body != null:
		var water_origin := Vector3(LOG_CENTER_X, _current_water_y, 20.0)
		_water_body.transform = Transform3D(Basis.IDENTITY, water_origin)


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态崖壁卡石滑槽与铁拉索锚桩（X=5.8 / 22.2, Z in [15..25]）
# ==============================================================================

func _build_static_cliff_slots() -> void:
	_static_slots = Node3D.new()
	_static_slots.name = "CliffStoneSlotsStatic"
	add_child(_static_slots)

	var mat_rock: StandardMaterial3D = F23Mats.wet_canyon_rock()
	var mat_slot: StandardMaterial3D = F23Mats.cast_iron_slot()
	var mat_brass: StandardMaterial3D = F23Mats.brass_survey_stake()
	var mat_stone: StandardMaterial3D = F23Mats.porcelain_boundary_stone()

	for sx in [5.8, 22.2]:
		var s_tag: String = "W" if sx < LOG_CENTER_X else "E"
		_add_box(_static_slots, "CliffSlotBed_%s" % s_tag, Vector3(1.4, 1.2, 11.2), Vector3(sx, 2.5, 20.0), mat_rock)
		_add_box(_static_slots, "IronSlideRail_%s" % s_tag, Vector3(0.42, 0.24, 10.6), Vector3(sx, 3.22, 20.0), mat_slot)
		# M0/M1/M2 三档白瓷界碑与黄铜测绘限位桩
		for i in range(SLOT_Z.size()):
			var sz: float = SLOT_Z[i]
			_add_box(_static_slots, "SlotMarker_%s_%d" % [s_tag, i], Vector3(0.28, 0.55, 0.28), Vector3(sx + (-0.85 if sx < LOG_CENTER_X else 0.85), 4.25, sz), mat_stone)
			_add_cylinder(_static_slots, "SurveyStake_%s_%d" % [s_tag, i], 0.07, 0.72, Vector3(sx + (-0.55 if sx < LOG_CENTER_X else 0.55), 4.32, sz), Vector3.ZERO, mat_brass)


# ==============================================================================
# 几何构建：2. ab_fallen_log_bridge（16m 巨树倒木独木桥，1.6m 宽平顶 BoxShape3D 防滑落）
# ==============================================================================

func _build_fallen_log_bridge_body() -> void:
	_log_body = AnimatableBody3D.new()
	_log_body.name = "ab_fallen_log_bridge"
	if variant_mode == 2:
		_log_body.transform = Transform3D(
			Basis.from_euler(Vector3(0.0, deg_to_rad(6.0), VARIANT_C_TILT_RAD)),
			Vector3(LOG_CENTER_X, VARIANT_C_FALL_Y, SLOT_Z[0])
		)
	else:
		_log_body.transform = Transform3D(Basis.IDENTITY, Vector3(LOG_CENTER_X, LOG_DECK_Y, _current_log_z))
	_log_body.sync_to_physics = true
	add_child(_log_body)

	var mat_bark: StandardMaterial3D = F23Mats.dark_giant_bark()
	var mat_ridge: StandardMaterial3D = F23Mats.debarked_pale_ridge()
	var mat_moss: StandardMaterial3D = F23Mats.wet_green_moss()
	var mat_iron: StandardMaterial3D = F23Mats.cast_iron_slot()
	var mat_brass: StandardMaterial3D = F23Mats.brass_survey_stake()
	var mat_lantern: StandardMaterial3D = F23Mats.storm_lantern_glow()

	# ★ 物理铁律：严禁横放 CylinderShape3D！必须使用宽度 1.6m (>=1.20m) 平顶加宽 BoxShape3D
	_add_box_collider(
		_log_body,
		"FlatTopWalkableCol",
		Vector3(LOG_LENGTH_X, 1.4, LOG_WALK_WIDTH_Z),
		Vector3(0.0, -0.7, 0.0)
	)

	# 顶面削平 1.6m 泛白去皮踩脊（顶面齐平本地 y = 0.0）
	_add_box(_log_body, "DebarkedFlatRidge", Vector3(LOG_LENGTH_X, 0.18, LOG_WALK_WIDTH_Z), Vector3(0.0, -0.09, 0.0), mat_ridge)

	# 深绿湿苔衬边（沿踩脊两侧 z = ±0.92）
	for sz in [-0.92, 0.92]:
		var s_tag: String = "N" if sz < 0.0 else "S"
		_add_box(_log_body, "WetMossBorder_%s" % s_tag, Vector3(LOG_LENGTH_X - 0.6, 0.24, 0.28), Vector3(0.0, -0.18, sz), mat_moss)

	# 下半部直径 2.4m 巨树树皮外壳（视觉与侧壁）+ 空心树洞内腔结构
	if variant_mode == 2:
		# 变体 C：中段劈裂折断双截树干
		_add_cylinder(_log_body, "LogTrunkVisual_W", 1.18, 7.2, Vector3(-4.2, -1.12, 0.0), Vector3(0.0, 0.0, PI * 0.5 + deg_to_rad(4.0)), mat_bark)
		_add_cylinder(_log_body, "LogTrunkVisual_E", 1.18, 7.2, Vector3(4.2, -1.28, 0.0), Vector3(0.0, 0.0, PI * 0.5 - deg_to_rad(5.0)), mat_bark)
		_add_box(_log_body, "SplinteredBreakCore", Vector3(2.2, 0.9, 1.4), Vector3(0.0, -1.05, 0.0), mat_ridge)
	else:
		# 两侧树皮弧壁（下方留出可窥见的空心树洞内腔）
		_add_cylinder(_log_body, "LogTrunkLowerShell", 1.16, LOG_LENGTH_X, Vector3(0.0, -1.16, 0.0), Vector3(0.0, 0.0, PI * 0.5), mat_bark)
		# 空心树洞端框与内腔肋拱
		for hx in [-6.8, -2.2, 2.2, 6.8]:
			_add_box(_log_body, "HollowCavityRib_%d" % int(hx * 10), Vector3(0.28, 1.25, 0.22), Vector3(hx, -1.12, -0.95), mat_bark)
			_add_box(_log_body, "HollowCavityRibS_%d" % int(hx * 10), Vector3(0.28, 1.25, 0.22), Vector3(hx, -1.12, 0.95), mat_bark)

	# 粗木扶手（北侧 z = -0.88，顶高 +1.05m，含风暴马灯）
	_add_cylinder(_log_body, "TimberHandrailTop", 0.085, LOG_LENGTH_X - 0.8, Vector3(0.0, 1.02, -0.88), Vector3(0.0, 0.0, PI * 0.5), mat_bark)
	for px in [-7.2, -3.6, 0.0, 3.6, 7.2]:
		_add_cylinder(_log_body, "TimberPost_%d" % int(px * 10), 0.075, 1.1, Vector3(px, 0.52, -0.88), Vector3.ZERO, mat_bark)
		_add_cylinder(_log_body, "RailBrassPin_%d" % int(px * 10), 0.04, 0.24, Vector3(px, 1.02, -0.88), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)

	# 两端铁箍卡石滑槽靴 + 外露铁拉索 + 端头风暴马灯
	for ex in [-7.65, 7.65]:
		var e_tag: String = "W" if ex < 0.0 else "E"
		_add_cylinder(_log_body, "IronEndHoop_%s" % e_tag, 1.22, 0.42, Vector3(ex, -1.12, 0.0), Vector3(0.0, 0.0, PI * 0.5), mat_iron)
		_add_box(_log_body, "StoneSlotShoe_%s" % e_tag, Vector3(0.68, 0.42, 2.2), Vector3(ex, -2.05, 0.0), mat_iron)
		_add_box(_log_body, "PortalLantern_%s" % e_tag, Vector3(0.28, 0.38, 0.28), Vector3(ex, 1.38, -0.88), mat_lantern)

	# 外露铁拉索（沿树干两侧张紧，变体 C 呈垂落断裂状）
	for cz in [-1.18, 1.18]:
		var c_tag: String = "N" if cz < 0.0 else "S"
		var c_rot := Vector3(0.0, 0.0, PI * 0.5 + deg_to_rad(12.0)) if variant_mode == 2 else Vector3(0.0, 0.0, PI * 0.5)
		_add_cylinder(_log_body, "TensionCable_%s" % c_tag, 0.045, LOG_LENGTH_X - 0.6, Vector3(0.0, -0.58, cz), c_rot, mat_iron)


# ==============================================================================
# 几何构建：3. TorrentWaterPlaneBody（14×40m 峡谷急流水面体）
# ==============================================================================

func _build_torrent_water_plane_body() -> void:
	_water_body = AnimatableBody3D.new()
	_water_body.name = "TorrentWaterPlaneBody"
	_water_body.transform = Transform3D(Basis.IDENTITY, Vector3(LOG_CENTER_X, _current_water_y, 20.0))
	_water_body.sync_to_physics = true
	add_child(_water_body)

	var mat_water: StandardMaterial3D = F23Mats.torrent_water()
	var mat_foam: StandardMaterial3D = F23Mats.porcelain_boundary_stone()

	_add_box(_water_body, "TorrentWaterSurface", Vector3(14.0, 0.18, 40.0), Vector3(0.0, -0.09, 0.0), mat_water)
	for fz in [-12.0, -4.0, 4.0, 12.0]:
		_add_box(_water_body, "TorrentFoamCrest_%d" % int(fz), Vector3(12.2, 0.06, 0.45), Vector3(0.0, 0.02, fz), mat_foam)


# ==============================================================================
# 几何构建：4. 双安全槽 Area3D（SafetyPocket_LogSlotPinch + SafetyPocket_CanyonFloorRefuge）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_LogSlotPinch：东西崖壁卡石滑槽防挤压安全区
	_pocket_slot_pinch = Area3D.new()
	_pocket_slot_pinch.name = "SafetyPocket_LogSlotPinch"
	_pocket_slot_pinch.monitoring = true
	_pocket_slot_pinch.monitorable = false
	_pocket_slot_pinch.position = Vector3(LOG_CENTER_X, LOG_DECK_Y + 0.2, 20.0)
	add_child(_pocket_slot_pinch)

	for dx in [-8.2, 8.2]:
		var p_tag: String = "W" if dx < 0.0 else "E"
		var p_shape := BoxShape3D.new()
		p_shape.size = Vector3(0.8, 2.4, 10.6)
		var p_col := CollisionShape3D.new()
		p_col.name = "LogSlotPinchShape_%s" % p_tag
		p_col.shape = p_shape
		p_col.position = Vector3(dx, 0.0, 0.0)
		_pocket_slot_pinch.add_child(p_col)

	_pocket_slot_pinch.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_CanyonFloorRefuge：峡谷谷底急流避险区
	_pocket_canyon_floor = Area3D.new()
	_pocket_canyon_floor.name = "SafetyPocket_CanyonFloorRefuge"
	_pocket_canyon_floor.monitoring = true
	_pocket_canyon_floor.monitorable = false
	_pocket_canyon_floor.position = Vector3(LOG_CENTER_X, -2.6, 20.0)
	add_child(_pocket_canyon_floor)

	var f_shape := BoxShape3D.new()
	f_shape.size = Vector3(12.0, 2.8, 34.0)
	var f_col := CollisionShape3D.new()
	f_col.name = "CanyonFloorRefugeShape"
	f_col.shape = f_shape
	_pocket_canyon_floor.add_child(f_col)

	_pocket_canyon_floor.body_entered.connect(_on_safety_pocket_body_entered)


# ==============================================================================
# 通用网格与碰撞体辅助（动态网格全关闭阴影）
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
