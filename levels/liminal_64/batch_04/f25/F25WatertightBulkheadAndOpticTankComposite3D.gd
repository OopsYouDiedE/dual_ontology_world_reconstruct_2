@tool
class_name F25WatertightBulkheadAndOpticTankComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F25 · 地下玻璃水族馆（S02-09，24×16×36m）弧形防水隔舱滑门与顶置光学水镜缸复合体。
## 统一坐标系：X in [0..24m], Y in [-8..+8m], Z in [0..36m]。
## 严格遵守两项铁律：
## 1) AnimatableBody3D(sync_to_physics=true) 每次更新采用单次原子赋值 body.transform = Transform3D(basis, pos)；
## 2) 全部玻璃、水体与动态网格强制 SHADOW_CASTING_SETTING_OFF。

const F25Mats = preload("res://levels/liminal_64/batch_04/f25/F25Materials.gd")

const GALLERY_CENTER_X: float = 12.0
const BULKHEAD_Z: float = 18.0
const BULKHEAD_Y: float = 0.0
const BULKHEAD_WIDTH_X: float = 7.6
const BULKHEAD_HEIGHT_Y: float = 5.2
const BULKHEAD_THICKNESS_Z: float = 0.6

const DOOR_X_SLOTS: Array[float] = [12.0, 8.0, 4.0]          # D0=12m 闭合, D1=8m 半开, D2=4m 全开
const WATER_Y_SLOTS: Array[float] = [4.2, 5.4, 6.6, 7.6]     # W0=4.2m 排空 .. W3=7.6m 满水折射

const TANK_WIDTH_X: float = 8.0
const TANK_LENGTH_Z: float = 14.0

const TELEGRAPH_DURATION: float = 0.50
const STEP_TRANSIT_DURATION: float = 2.0
const DWELL_LOCK_DURATION: float = 2.2

enum BulkheadPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal bulkhead_phase_changed(phase: String, door_slot: int, water_tier: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_Canonical", "B_DrainedOpticUnlockD2", "C_CrackedBulkheadSeepage") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 2) var door_slot: int = 1:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if door_slot == clamped:
			return
		door_slot = clamped
		_current_door_x = DOOR_X_SLOTS[door_slot]
		_target_door_x = _current_door_x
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

var _door_body: AnimatableBody3D = null
var _tank_body: AnimatableBody3D = null
var _pocket_pinch: Area3D = null
var _pocket_sump: Area3D = null
var _static_frame: Node3D = null

var _phase: int = BulkheadPhase.LOCKED
var _phase_timer: float = 0.0

var _start_door_x: float = 8.0
var _target_door_x: float = 8.0
var _current_door_x: float = 8.0
var _target_door_slot: int = 1

var _start_water_y: float = 6.6
var _target_water_y: float = 6.6
var _current_water_y: float = 6.6
var _target_water_tier: int = 2

var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("ArchedBulkheadDoorBody"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f25_watertight_bulkhead_optic_tank", variant_mode, door_slot, water_tier]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(4.0, 11.0),
		Vector2(16.0, 11.0),
		Vector2(16.0, 25.0),
		Vector2(4.0, 25.0),
	])


func plan_kind() -> String:
	return "dynamic_watertight_bulkhead_and_optic_tank"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_door_body = null
	_tank_body = null
	_pocket_pinch = null
	_pocket_sump = null
	_static_frame = null

	_sync_state_from_exports()

	_build_static_bulkhead_tracks()
	_build_arched_bulkhead_door_body()
	_build_optic_lens_water_body()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_door: int = door_slot
	var init_water: int = water_tier
	if variant_mode == 1 and init_door == 1 and init_water == 2:
		init_door = 2
		init_water = 0

	_target_door_slot = clampi(init_door, 0, 2)
	_current_door_x = DOOR_X_SLOTS[_target_door_slot]
	_start_door_x = _current_door_x
	_target_door_x = _current_door_x

	_target_water_tier = clampi(init_water, 0, 3)
	_current_water_y = WATER_Y_SLOTS[_target_water_tier]
	_start_water_y = _current_water_y
	_target_water_y = _current_water_y

	_phase = BulkheadPhase.LOCKED
	_phase_timer = 0.0
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_door_body = get_node_or_null("ArchedBulkheadDoorBody") as AnimatableBody3D
	_tank_body = get_node_or_null("OpticLensWaterBody") as AnimatableBody3D
	_pocket_pinch = get_node_or_null("SafetyPocket_BulkheadPinch") as Area3D
	_pocket_sump = get_node_or_null("SafetyPocket_TankDrainSump") as Area3D
	_static_frame = get_node_or_null("BulkheadTrackAndTankFrameStatic") as Node3D

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_pinch, _pocket_sump]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 四总线公开接口
# ==============================================================================

func apply_water_bus(tier: int) -> void:
	if _door_body == null:
		_rebind_existing_nodes()

	if tier >= 3:
		var outputs: Array[Dictionary] = [
			{"bus": "OpticPulse", "val": "OPT_S", "target": "F31"},
		]
		_begin_transition(0, 3, outputs)
	elif tier <= 0:
		var outputs: Array[Dictionary] = [
			{"bus": "OpticPulse", "val": "OPT_0", "target": "F31"},
			{"bus": "WaterBus", "val": "W0", "target": "F26"},
		]
		_begin_transition(door_slot, 0, outputs)
	else:
		_begin_transition(door_slot, clampi(tier, 1, 2), [])


func apply_optic_pulse(pulse: String) -> void:
	if _door_body == null:
		_rebind_existing_nodes()
	if pulse.is_empty():
		return

	if water_tier == 0:
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W2", "target": "F26"},
		]
		_begin_transition(2, 0, outputs)
	elif water_tier >= 3:
		bus_output_emitted.emit("OpticPulse", "OPT_S", "F31")


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.50s) → STEP_TRANSIT(2.0s) → DWELL_LOCK(2.2s)
# ==============================================================================

func _begin_transition(target_door: int, target_water: int, outputs: Array[Dictionary]) -> void:
	_target_door_slot = clampi(target_door, 0, 2)
	_target_water_tier = clampi(target_water, 0, 3)

	_start_door_x = _current_door_x
	_target_door_x = DOOR_X_SLOTS[_target_door_slot]

	_start_water_y = _current_water_y
	_target_water_y = WATER_Y_SLOTS[_target_water_tier]

	_pending_bus_outputs = outputs
	_set_phase(BulkheadPhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	bulkhead_phase_changed.emit(_phase_to_string(_phase), door_slot, water_tier)


func _phase_to_string(p: int) -> String:
	match p:
		BulkheadPhase.LOCKED:
			return "LOCKED"
		BulkheadPhase.TELEGRAPH:
			return "TELEGRAPH"
		BulkheadPhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		BulkheadPhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		BulkheadPhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(BulkheadPhase.STEP_TRANSIT)
		BulkheadPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_door_x = lerpf(_start_door_x, _target_door_x, eased)
			_current_water_y = lerpf(_start_water_y, _target_water_y, eased)
			needs_apply = true
			if u >= 1.0:
				_current_door_x = _target_door_x
				_current_water_y = _target_water_y
				door_slot = _target_door_slot
				water_tier = _target_water_tier
				_set_phase(BulkheadPhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		BulkheadPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(BulkheadPhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _door_body == null:
		_rebind_existing_nodes()

	var jitter_x: float = 0.0
	if _phase == BulkheadPhase.TELEGRAPH:
		jitter_x = sin(_phase_timer * 42.0) * 0.02

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _door_body != null:
		var door_basis: Basis = Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(3.2))) if variant_mode == 2 else Basis.IDENTITY
		var door_origin := Vector3(_current_door_x + jitter_x, BULKHEAD_Y, BULKHEAD_Z)
		_door_body.transform = Transform3D(door_basis, door_origin)

	if _tank_body != null:
		var tank_origin := Vector3(GALLERY_CENTER_X, _current_water_y, BULKHEAD_Z)
		_tank_body.transform = Transform3D(Basis.IDENTITY, tank_origin)


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态防水滑门导轨与顶置水镜缸铸铁支架
# ==============================================================================

func _build_static_bulkhead_tracks() -> void:
	_static_frame = Node3D.new()
	_static_frame.name = "BulkheadTrackAndTankFrameStatic"
	add_child(_static_frame)

	var mat_iron: StandardMaterial3D = F25Mats.blackened_cast_iron()
	var mat_marble: StandardMaterial3D = F25Mats.pale_marble_coping()
	var mat_copper: StandardMaterial3D = F25Mats.verdigris_copper_trim()
	var mat_puddle: StandardMaterial3D = F25Mats.salt_frost_puddle()

	# 滑门上下嵌入式导槽（x in [0.5..16.2], z=18.0）
	_add_box(_static_frame, "BulkheadFloorTrack", Vector3(15.8, 0.16, 0.92), Vector3(8.4, -0.06, BULKHEAD_Z), mat_iron)
	_add_box(_static_frame, "BulkheadHeaderTrack", Vector3(15.8, 0.42, 0.96), Vector3(8.4, 5.42, BULKHEAD_Z), mat_iron)
	_add_box(_static_frame, "BulkheadEastJamb", Vector3(0.55, 5.6, 1.05), Vector3(16.05, 2.8, BULKHEAD_Z), mat_copper)

	# 顶置光学水镜缸四角悬吊立柱与底部光电锁基座（W0 排空时直射解锁）
	for cx in [7.8, 16.2]:
		for cz in [11.2, 24.8]:
			_add_box(_static_frame, "TankSupportCol_%d_%d" % [int(cx * 10), int(cz * 10)], Vector3(0.38, 4.2, 0.38), Vector3(cx, 6.0, cz), mat_iron)
	_add_box(_static_frame, "DryTankOpticLockPedestal", Vector3(1.6, 0.32, 1.6), Vector3(GALLERY_CENTER_X, 0.16, BULKHEAD_Z - 3.0), mat_marble)

	if variant_mode == 2:
		_add_box(_static_frame, "BulkheadSeepagePuddle", Vector3(6.4, 0.05, 4.2), Vector3(11.0, 0.025, BULKHEAD_Z), mat_puddle)


# ==============================================================================
# 几何构建：2. ArchedBulkheadDoorBody（7.6×5.2×0.6m 青铜铆接弧形防水隔舱滑门）
# ==============================================================================

func _build_arched_bulkhead_door_body() -> void:
	_door_body = AnimatableBody3D.new()
	_door_body.name = "ArchedBulkheadDoorBody"
	var init_basis := Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(3.2))) if variant_mode == 2 else Basis.IDENTITY
	_door_body.transform = Transform3D(init_basis, Vector3(_current_door_x, BULKHEAD_Y, BULKHEAD_Z))
	_door_body.sync_to_physics = true
	add_child(_door_body)

	var mat_copper: StandardMaterial3D = F25Mats.verdigris_copper_trim()
	var mat_iron: StandardMaterial3D = F25Mats.blackened_cast_iron()
	var mat_brass: StandardMaterial3D = F25Mats.brass_pump_valve()
	var mat_glass: StandardMaterial3D = F25Mats.thick_cast_glass()
	var mat_lamp: StandardMaterial3D = F25Mats.gallery_gas_sconce_glow()
	var mat_gasket: StandardMaterial3D = F25Mats.wet_basalt_grotto()

	# 主隔舱门叶（宽 7.6m × 高 5.2m × 厚 0.6m，底边在本地 y = 0.0）
	_add_box(_door_body, "BulkheadMainPlate", Vector3(BULKHEAD_WIDTH_X, 3.8, BULKHEAD_THICKNESS_Z), Vector3(0.0, 1.9, 0.0), mat_copper)
	_add_box(_door_body, "BulkheadUpperArchCap", Vector3(BULKHEAD_WIDTH_X - 1.2, 1.4, BULKHEAD_THICKNESS_Z), Vector3(0.0, 4.5, 0.0), mat_copper)
	_add_box_collider(_door_body, "BulkheadDoorCol", Vector3(BULKHEAD_WIDTH_X, BULKHEAD_HEIGHT_Y, BULKHEAD_THICKNESS_Z), Vector3(0.0, 2.6, 0.0))

	# 铆接锻铁加强肋与顶部弧形边框
	for rx in [-3.4, -1.7, 0.0, 1.7, 3.4]:
		_add_box(_door_body, "BulkheadRib_%d" % int(rx * 10), Vector3(0.24, 4.8, BULKHEAD_THICKNESS_Z + 0.14), Vector3(rx, 2.4, 0.0), mat_iron)
	_add_box(_door_body, "BulkheadMidTransom", Vector3(BULKHEAD_WIDTH_X + 0.1, 0.28, BULKHEAD_THICKNESS_Z + 0.16), Vector3(0.0, 2.6, 0.0), mat_iron)

	# 橡胶泄气防水胶条（前沿与底沿）
	_add_box(_door_body, "RubberBleedGasket_E", Vector3(0.18, BULKHEAD_HEIGHT_Y, BULKHEAD_THICKNESS_Z + 0.18), Vector3(BULKHEAD_WIDTH_X * 0.5 + 0.05, 2.6, 0.0), mat_gasket)
	_add_box(_door_body, "RubberBleedGasket_Bottom", Vector3(BULKHEAD_WIDTH_X, 0.16, BULKHEAD_THICKNESS_Z + 0.18), Vector3(0.0, 0.08, 0.0), mat_gasket)

	# 双面黄铜压紧手轮 + 铸玻璃观察舷窗 + 警示煤气灯
	for fz in [-0.38, 0.38]:
		var f_tag: String = "N" if fz < 0.0 else "S"
		_add_cylinder(_door_body, "BrassHandwheel_%s" % f_tag, 0.52, 0.14, Vector3(0.0, 1.65, fz), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)
		_add_cylinder(_door_body, "BrassHub_%s" % f_tag, 0.16, 0.26, Vector3(0.0, 1.65, fz), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)
		_add_cylinder(_door_body, "PortholeFrame_%s" % f_tag, 0.46, 0.12, Vector3(0.0, 3.35, fz), Vector3(PI * 0.5, 0.0, 0.0), mat_brass)
		_add_cylinder(_door_body, "PortholeGlass_%s" % f_tag, 0.36, 0.16, Vector3(0.0, 3.35, fz), Vector3(PI * 0.5, 0.0, 0.0), mat_glass)
		_add_box(_door_body, "WarningSconce_%s" % f_tag, Vector3(0.32, 0.42, 0.26), Vector3(2.8, 3.9, fz), mat_lamp)


# ==============================================================================
# 几何构建：3. OpticLensWaterBody（8×14m 顶置光学水镜缸水体与悬垂棱镜导光槽）
# ==============================================================================

func _build_optic_lens_water_body() -> void:
	_tank_body = AnimatableBody3D.new()
	_tank_body.name = "OpticLensWaterBody"
	_tank_body.transform = Transform3D(Basis.IDENTITY, Vector3(GALLERY_CENTER_X, _current_water_y, BULKHEAD_Z))
	_tank_body.sync_to_physics = true
	add_child(_tank_body)

	var mat_water: StandardMaterial3D = F25Mats.aquarium_deep_water()
	var mat_glass: StandardMaterial3D = F25Mats.thick_cast_glass()
	var mat_brass: StandardMaterial3D = F25Mats.brass_pump_valve()
	var mat_marble: StandardMaterial3D = F25Mats.pale_marble_coping()
	var mat_iron: StandardMaterial3D = F25Mats.blackened_cast_iron()

	# 顶置光学水镜缸透明厚铸玻璃底盘与水体（全关阴影）
	_add_box(_tank_body, "OpticTankWaterVolume", Vector3(TANK_WIDTH_X, 0.72, TANK_LENGTH_Z), Vector3(0.0, 0.36, 0.0), mat_water)
	_add_box(_tank_body, "OpticLensGlassBase", Vector3(TANK_WIDTH_X + 0.2, 0.22, TANK_LENGTH_Z + 0.2), Vector3(0.0, -0.11, 0.0), mat_glass)
	# 干缸可通行边缘大理石压顶与平顶碰撞盒（W0 排空时开放干缸捷径）
	_add_box(_tank_body, "TankRimCoping_W", Vector3(0.65, 0.24, TANK_LENGTH_Z), Vector3(-TANK_WIDTH_X * 0.5 + 0.32, 0.12, 0.0), mat_marble)
	_add_box(_tank_body, "TankRimCoping_E", Vector3(0.65, 0.24, TANK_LENGTH_Z), Vector3(TANK_WIDTH_X * 0.5 - 0.32, 0.12, 0.0), mat_marble)
	_add_box_collider(_tank_body, "OpticTankFloorCol", Vector3(TANK_WIDTH_X, 0.32, TANK_LENGTH_Z), Vector3(0.0, -0.06, 0.0))

	# 悬垂棱镜导光槽与黄铜调焦环（挂于缸底中心下方）
	_add_box(_tank_body, "SuspendedPrismTrough", Vector3(2.4, 0.55, 10.6), Vector3(0.0, -0.52, 0.0), mat_glass)
	for pz in [-4.5, 0.0, 4.5]:
		_add_box(_tank_body, "PrismBrassGimbal_%d" % int(pz * 10), Vector3(2.7, 0.18, 0.28), Vector3(0.0, -0.48, pz), mat_brass)
		_add_box(_tank_body, "PrismIronStrap_%d" % int(pz * 10), Vector3(TANK_WIDTH_X + 0.3, 0.16, 0.24), Vector3(0.0, -0.24, pz), mat_iron)


# ==============================================================================
# 几何构建：4. 双安全槽 Area3D（SafetyPocket_BulkheadPinch + SafetyPocket_TankDrainSump）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_BulkheadPinch：0.4m 隔舱门关闭防夹区
	_pocket_pinch = Area3D.new()
	_pocket_pinch.name = "SafetyPocket_BulkheadPinch"
	_pocket_pinch.monitoring = true
	_pocket_pinch.monitorable = false
	_pocket_pinch.position = Vector3(15.8, 2.6, BULKHEAD_Z)
	add_child(_pocket_pinch)

	var p_shape := BoxShape3D.new()
	p_shape.size = Vector3(0.4, 5.2, 1.6)
	var p_col := CollisionShape3D.new()
	p_col.name = "BulkheadPinchShape"
	p_col.shape = p_shape
	_pocket_pinch.add_child(p_col)

	_pocket_pinch.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_TankDrainSump：顶缸下方排水集水安全槽
	_pocket_sump = Area3D.new()
	_pocket_sump.name = "SafetyPocket_TankDrainSump"
	_pocket_sump.monitoring = true
	_pocket_sump.monitorable = false
	_pocket_sump.position = Vector3(GALLERY_CENTER_X, -2.2, BULKHEAD_Z)
	add_child(_pocket_sump)

	var s_shape := BoxShape3D.new()
	s_shape.size = Vector3(8.4, 2.2, 14.4)
	var s_col := CollisionShape3D.new()
	s_col.name = "TankDrainSumpShape"
	s_col.shape = s_shape
	_pocket_sump.add_child(s_col)

	_pocket_sump.body_entered.connect(_on_safety_pocket_body_entered)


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
