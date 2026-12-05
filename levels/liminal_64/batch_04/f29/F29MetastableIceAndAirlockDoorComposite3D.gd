@tool
class_name F29MetastableIceAndAirlockDoorComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F29 · 地下氨冷库与亚稳态冰窖腔室（S06-08，24×16×28m）亚稳态冰面相变平台与重型隔热滑门复合体。
## 统一坐标系：X in [0..24m], Y in [-8..+8m], Z in [0..28m]。
## 严格遵守两项铁律：
## 1) AnimatableBody3D(sync_to_physics=true) 每次更新使用单次原子赋值 body.transform = Transform3D(basis, pos)；
## 2) 亚稳态冰面命名 ab_metastable_ice，整块 0.50m 刚体 BoxShape3D 切换（严禁碎冰薄片），冰面与动态网格全关阴影。

const F29Mats = preload("res://levels/liminal_64/batch_04/f29/F29Materials.gd")

const ICE_CENTER_X: float = 12.0
const ICE_CENTER_Z: float = 14.0
const ICE_WIDTH_X: float = 11.4
const ICE_LENGTH_Z: float = 15.4
const ICE_THICKNESS_Y: float = 0.50
const ICE_Y_SLOTS: Array[float] = [-7.6, -5.8, -3.6, -1.2] # W0 排空露底盘管 .. W3 满位

const DOOR_Y: float = 0.0
const DOOR_Z: float = 6.0
const DOOR_WIDTH_X: float = 4.0
const DOOR_HEIGHT_Y: float = 3.4
const DOOR_THICKNESS_Z: float = 0.60
const DOOR_X_SLOTS: Array[float] = [12.0, 8.0] # 0=CLOSED(12m), 1=OPEN(8m)

const TELEGRAPH_DURATION: float = 0.50
const STEP_TRANSIT_DURATION: float = 2.0
const DWELL_LOCK_DURATION: float = 2.5

enum IceMachPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

enum IceState {
	LIQUID = 0,
	METASTABLE_TELEGRAPH = 1,
	SOLID_ICE = 2,
}

signal ice_phase_changed(phase: String, ice_state: int, door_open: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_Canonical", "B_DrainedCoilMazeW0", "C_AmmoniaLeakBlueFrost") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var water_tier: int = 2:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if water_tier == clamped:
			return
		water_tier = clamped
		_current_ice_y = ICE_Y_SLOTS[water_tier]
		_target_ice_y = _current_ice_y
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 2) var ice_phase: int = 2:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if ice_phase == clamped:
			return
		ice_phase = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 1) var door_open: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 1)
		if door_open == clamped:
			return
		door_open = clamped
		_current_door_x = DOOR_X_SLOTS[door_open]
		_target_door_x = _current_door_x
		if Engine.is_editor_hint():
			mesh_changed()

var _ice_body: AnimatableBody3D = null
var _door_body: AnimatableBody3D = null
var _ice_collider: CollisionShape3D = null
var _ice_frost_glow: MeshInstance3D = null
var _pocket_ice_push: Area3D = null
var _pocket_airlock: Area3D = null
var _static_rails: Node3D = null

var _phase: int = IceMachPhase.LOCKED
var _phase_timer: float = 0.0

var _start_ice_y: float = -3.6
var _target_ice_y: float = -3.6
var _current_ice_y: float = -3.6
var _target_water_tier: int = 2
var _target_ice_phase: int = IceState.SOLID_ICE

var _start_door_x: float = 12.0
var _target_door_x: float = 12.0
var _current_door_x: float = 12.0
var _target_door_open: int = 0

var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("ab_metastable_ice"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f29_metastable_ice_airlock_door", variant_mode, water_tier, ice_phase, door_open]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(6.0, 5.0),
		Vector2(18.0, 5.0),
		Vector2(18.0, 22.0),
		Vector2(6.0, 22.0),
	])


func plan_kind() -> String:
	return "dynamic_metastable_ice_and_airlock_door"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_ice_body = null
	_door_body = null
	_ice_collider = null
	_ice_frost_glow = null
	_pocket_ice_push = null
	_pocket_airlock = null
	_static_rails = null

	_sync_state_from_exports()

	_build_static_airlock_tracks()
	_build_metastable_ice_body()
	_build_insulated_airlock_door_body()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_water: int = water_tier
	var init_ice: int = ice_phase
	var init_door: int = door_open
	if variant_mode == 1 and init_water == 2 and init_door == 0:
		init_water = 0
		init_ice = IceState.LIQUID
		init_door = 1

	_target_water_tier = clampi(init_water, 0, 3)
	_current_ice_y = ICE_Y_SLOTS[_target_water_tier]
	_start_ice_y = _current_ice_y
	_target_ice_y = _current_ice_y

	_target_ice_phase = clampi(init_ice, 0, 2)
	_target_door_open = clampi(init_door, 0, 1)
	_current_door_x = DOOR_X_SLOTS[_target_door_open]
	_start_door_x = _current_door_x
	_target_door_x = _current_door_x

	_phase = IceMachPhase.LOCKED
	_phase_timer = 0.0
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_ice_body = get_node_or_null("ab_metastable_ice") as AnimatableBody3D
	_door_body = get_node_or_null("InsulatedAirlockDoorBody") as AnimatableBody3D
	_pocket_ice_push = get_node_or_null("SafetyPocket_FallingIcePush") as Area3D
	_pocket_airlock = get_node_or_null("SafetyPocket_AirlockPinch") as Area3D
	_static_rails = get_node_or_null("AirlockDoorTrackStatic") as Node3D

	if _ice_body != null:
		_ice_collider = _ice_body.get_node_or_null("MetastableIceSlabCol") as CollisionShape3D
		_ice_frost_glow = _ice_body.get_node_or_null("AmmoniaFrostTelegraphStrip") as MeshInstance3D
	else:
		_ice_collider = null
		_ice_frost_glow = null

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_ice_push, _pocket_airlock]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 四总线公开接口
# ==============================================================================

func apply_water_bus(tier: int) -> void:
	if _ice_body == null:
		_rebind_existing_nodes()

	var clamped_w: int = clampi(tier, 0, 3)
	var outputs: Array[Dictionary] = []
	if tier <= 0:
		outputs.append({"bus": "PressureBus", "val": "P0", "target": "F26"})
	_begin_transition(clamped_w, _target_ice_phase, _target_door_open, outputs)


func apply_pressure_bus(tier: int) -> void:
	if _ice_body == null:
		_rebind_existing_nodes()

	if tier >= 3:
		var outputs: Array[Dictionary] = [
			{"bus": "PressureBus", "val": "P3", "target": "F26"},
			{"bus": "PressureBus", "val": "P1", "target": "F31"},
		]
		_begin_transition(_target_water_tier, IceState.SOLID_ICE, 0, outputs)
	elif tier == 2:
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W1", "target": "F32"},
		]
		_begin_transition(_target_water_tier, IceState.LIQUID, 1, outputs)
	elif tier <= 0:
		_begin_transition(_target_water_tier, IceState.LIQUID, 1, [])


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.50s) → STEP_TRANSIT(2.0s) → DWELL_LOCK(2.5s)
# ==============================================================================

func _begin_transition(
	target_water: int,
	target_ice: int,
	target_door: int,
	outputs: Array[Dictionary]
) -> void:
	_target_water_tier = clampi(target_water, 0, 3)
	_target_ice_phase = clampi(target_ice, 0, 2)
	_target_door_open = clampi(target_door, 0, 1)

	_start_ice_y = _current_ice_y
	_target_ice_y = ICE_Y_SLOTS[_target_water_tier]

	_start_door_x = _current_door_x
	_target_door_x = DOOR_X_SLOTS[_target_door_open]

	_pending_bus_outputs = outputs
	if _target_ice_phase != ice_phase:
		ice_phase = IceState.METASTABLE_TELEGRAPH
	_set_phase(IceMachPhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	ice_phase_changed.emit(_phase_to_string(_phase), ice_phase, door_open)


func _phase_to_string(p: int) -> String:
	match p:
		IceMachPhase.LOCKED:
			return "LOCKED"
		IceMachPhase.TELEGRAPH:
			return "TELEGRAPH"
		IceMachPhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		IceMachPhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		IceMachPhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(IceMachPhase.STEP_TRANSIT)
		IceMachPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_ice_y = lerpf(_start_ice_y, _target_ice_y, eased)
			_current_door_x = lerpf(_start_door_x, _target_door_x, eased)
			needs_apply = true
			if u >= 1.0:
				_current_ice_y = _target_ice_y
				_current_door_x = _target_door_x
				water_tier = _target_water_tier
				ice_phase = _target_ice_phase
				door_open = _target_door_open
				_set_phase(IceMachPhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		IceMachPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(IceMachPhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _ice_body == null:
		_rebind_existing_nodes()

	var jitter_x: float = 0.0
	if _phase == IceMachPhase.TELEGRAPH:
		jitter_x = sin(_phase_timer * 46.0) * 0.02

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _ice_body != null:
		var ice_origin := Vector3(ICE_CENTER_X, _current_ice_y, ICE_CENTER_Z)
		_ice_body.transform = Transform3D(Basis.IDENTITY, ice_origin)

	if _ice_collider != null:
		# 整块 0.50m 刚体 BoxShape3D 碰撞按液态/固态切换，严禁碎冰薄片
		_ice_collider.disabled = (ice_phase == IceState.LIQUID)

	if _ice_frost_glow != null:
		_ice_frost_glow.visible = (ice_phase == IceState.METASTABLE_TELEGRAPH or variant_mode == 2)

	if _door_body != null:
		var door_origin := Vector3(_current_door_x + jitter_x, DOOR_Y, DOOR_Z)
		_door_body.transform = Transform3D(Basis.IDENTITY, door_origin)


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态隔热门轨道与冷库阀组支架
# ==============================================================================

func _build_static_airlock_tracks() -> void:
	_static_rails = Node3D.new()
	_static_rails.name = "AirlockDoorTrackStatic"
	add_child(_static_rails)

	var mat_iron: StandardMaterial3D = F29Mats.ammonia_compressor_iron()
	var mat_frost: StandardMaterial3D = F29Mats.white_frost_ice_edge()
	var mat_verdigris: StandardMaterial3D = F29Mats.verdigris_valve_marker()

	_add_box(_static_rails, "AirlockTopTrack", Vector3(8.8, 0.34, 0.86), Vector3(10.0, 3.58, DOOR_Z), mat_iron)
	_add_box(_static_rails, "AirlockFloorThreshold", Vector3(8.8, 0.14, 0.86), Vector3(10.0, -0.05, DOOR_Z), mat_frost)
	_add_box(_static_rails, "AirlockEastJamb", Vector3(0.45, 3.8, 0.92), Vector3(14.22, 1.85, DOOR_Z), mat_verdigris)


# ==============================================================================
# 几何构建：2. ab_metastable_ice（11.4×15.4×0.50m 整块亚稳态冰面刚体平台）
# ==============================================================================

func _build_metastable_ice_body() -> void:
	_ice_body = AnimatableBody3D.new()
	_ice_body.name = "ab_metastable_ice"
	_ice_body.transform = Transform3D(Basis.IDENTITY, Vector3(ICE_CENTER_X, _current_ice_y, ICE_CENTER_Z))
	_ice_body.sync_to_physics = true
	add_child(_ice_body)

	var mat_ice: StandardMaterial3D = F29Mats.solid_metastable_ice()
	var mat_frost: StandardMaterial3D = F29Mats.white_frost_ice_edge()
	var mat_blue: StandardMaterial3D = F29Mats.blue_flame_ammonia_glow()

	# 铁律：整块 11.4 × 0.50 × 15.4m 刚体 BoxShape3D，冰面网格全关阴影
	_add_box(_ice_body, "MetastableIceSlabMesh", Vector3(ICE_WIDTH_X, ICE_THICKNESS_Y, ICE_LENGTH_Z), Vector3(0.0, -0.25, 0.0), mat_ice)
	_ice_collider = _add_box_collider(_ice_body, "MetastableIceSlabCol", Vector3(ICE_WIDTH_X, ICE_THICKNESS_Y, ICE_LENGTH_Z), Vector3(0.0, -0.25, 0.0))

	# 四周白霜断棱导视边沿
	for sx in [-ICE_WIDTH_X * 0.5 + 0.18, ICE_WIDTH_X * 0.5 - 0.18]:
		_add_box(_ice_body, "FrostFractureEdgeX_%d" % int(sx * 10), Vector3(0.36, 0.12, ICE_LENGTH_Z), Vector3(sx, 0.04, 0.0), mat_frost)
	for sz in [-ICE_LENGTH_Z * 0.5 + 0.18, ICE_LENGTH_Z * 0.5 - 0.18]:
		_add_box(_ice_body, "FrostFractureEdgeZ_%d" % int(sz * 10), Vector3(ICE_WIDTH_X, 0.12, 0.36), Vector3(0.0, 0.04, sz), mat_frost)

	# 亚稳态相变蓝焰氨霜预告带
	_ice_frost_glow = _add_box(_ice_body, "AmmoniaFrostTelegraphStrip", Vector3(ICE_WIDTH_X - 1.2, 0.06, 0.45), Vector3(0.0, 0.03, 0.0), mat_blue)


# ==============================================================================
# 几何构建：3. InsulatedAirlockDoorBody（4.0×3.4×0.60m 重型软木包铁隔热滑门）
# ==============================================================================

func _build_insulated_airlock_door_body() -> void:
	_door_body = AnimatableBody3D.new()
	_door_body.name = "InsulatedAirlockDoorBody"
	_door_body.transform = Transform3D(Basis.IDENTITY, Vector3(_current_door_x, DOOR_Y, DOOR_Z))
	_door_body.sync_to_physics = true
	add_child(_door_body)

	var mat_cork: StandardMaterial3D = F29Mats.cork_insulation_panel()
	var mat_iron: StandardMaterial3D = F29Mats.ammonia_compressor_iron()
	var mat_frost: StandardMaterial3D = F29Mats.white_frost_ice_edge()
	var mat_brass: StandardMaterial3D = F29Mats.brass_cutoff_valve()
	var mat_lamp: StandardMaterial3D = F29Mats.explosion_proof_sconce_glow()

	# 主门芯（0.60m 软木隔热核心）与实心碰撞体
	_add_box(_door_body, "AirlockCorkCore", Vector3(DOOR_WIDTH_X - 0.36, DOOR_HEIGHT_Y - 0.36, DOOR_THICKNESS_Z - 0.08), Vector3(0.0, DOOR_HEIGHT_Y * 0.5, 0.0), mat_cork)
	_add_box_collider(_door_body, "AirlockDoorCol", Vector3(DOOR_WIDTH_X, DOOR_HEIGHT_Y, DOOR_THICKNESS_Z), Vector3(0.0, DOOR_HEIGHT_Y * 0.5, 0.0))

	# 包铁外框与结霜气密边条
	_add_box(_door_body, "IronCladTop", Vector3(DOOR_WIDTH_X, 0.24, DOOR_THICKNESS_Z), Vector3(0.0, DOOR_HEIGHT_Y - 0.12, 0.0), mat_iron)
	_add_box(_door_body, "IronCladBottom", Vector3(DOOR_WIDTH_X, 0.24, DOOR_THICKNESS_Z), Vector3(0.0, 0.12, 0.0), mat_iron)
	_add_box(_door_body, "IronCladW", Vector3(0.24, DOOR_HEIGHT_Y, DOOR_THICKNESS_Z), Vector3(-DOOR_WIDTH_X * 0.5 + 0.12, DOOR_HEIGHT_Y * 0.5, 0.0), mat_iron)
	_add_box(_door_body, "IronCladE", Vector3(0.24, DOOR_HEIGHT_Y, DOOR_THICKNESS_Z), Vector3(DOOR_WIDTH_X * 0.5 - 0.12, DOOR_HEIGHT_Y * 0.5, 0.0), mat_iron)
	_add_box(_door_body, "DoorFrostSealE", Vector3(0.10, DOOR_HEIGHT_Y - 0.1, DOOR_THICKNESS_Z + 0.08), Vector3(DOOR_WIDTH_X * 0.5 + 0.03, DOOR_HEIGHT_Y * 0.5, 0.0), mat_frost)

	# 双面黄铜压紧扳手与防爆壁灯
	for fz in [-0.34, 0.34]:
		var f_tag: String = "N" if fz < 0.0 else "S"
		_add_cylinder(_door_body, "BrassLatchWheel_%s" % f_tag, 0.36, 0.12, Vector3(1.15, 1.45, fz), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)
		_add_box(_door_body, "ExplosionProofLamp_%s" % f_tag, Vector3(0.28, 0.36, 0.24), Vector3(0.0, 2.85, fz), mat_lamp)


# ==============================================================================
# 几何构建：4. 双安全槽 Area3D（SafetyPocket_FallingIcePush + SafetyPocket_AirlockPinch）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_FallingIcePush：0.6m 侧向推离安全区
	_pocket_ice_push = Area3D.new()
	_pocket_ice_push.name = "SafetyPocket_FallingIcePush"
	_pocket_ice_push.monitoring = true
	_pocket_ice_push.monitorable = false
	_pocket_ice_push.position = Vector3(ICE_CENTER_X, -3.6, ICE_CENTER_Z)
	add_child(_pocket_ice_push)

	for sx in [-ICE_WIDTH_X * 0.5 - 0.3, ICE_WIDTH_X * 0.5 + 0.3]:
		var p_tag: String = "W" if sx < 0.0 else "E"
		var p_shape := BoxShape3D.new()
		p_shape.size = Vector3(0.6, 6.8, ICE_LENGTH_Z)
		var p_col := CollisionShape3D.new()
		p_col.name = "FallingIcePushShape_%s" % p_tag
		p_col.shape = p_shape
		p_col.position = Vector3(sx, 0.0, 0.0)
		_pocket_ice_push.add_child(p_col)

	_pocket_ice_push.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_AirlockPinch：重型隔热滑门防夹区
	_pocket_airlock = Area3D.new()
	_pocket_airlock.name = "SafetyPocket_AirlockPinch"
	_pocket_airlock.monitoring = true
	_pocket_airlock.monitorable = false
	_pocket_airlock.position = Vector3(14.0, DOOR_HEIGHT_Y * 0.5, DOOR_Z)
	add_child(_pocket_airlock)

	var a_shape := BoxShape3D.new()
	a_shape.size = Vector3(0.5, DOOR_HEIGHT_Y, 1.2)
	var a_col := CollisionShape3D.new()
	a_col.name = "AirlockPinchShape"
	a_col.shape = a_shape
	_pocket_airlock.add_child(a_col)

	_pocket_airlock.body_entered.connect(_on_safety_pocket_body_entered)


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
