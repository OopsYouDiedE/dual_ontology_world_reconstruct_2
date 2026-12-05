@tool
class_name F22SubmersiblePontoonsAndGangwayComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F22 · 可沉降模块化浮桥与木桩码头网（S09-07，32×16×40m）模块化可沉降浮箱网与伸缩跳板复合体。
## 统一坐标系：X in [0..32m], Y in [-4..+12m], Z in [0..40m]。
## 严格遵守 Godot 4.7.2 AnimatableBody3D(sync_to_physics=true) 铁律：
## 1) 每次更新位姿均使用单次原子赋值 body.transform = Transform3D(target_basis, target_pos)；
## 2) rebuild() 中先设初始 transform 与 sync_to_physics=true 再 add_child()；
## 3) _ready() 检测到 PontoonGridBody 时仅重绑既有节点，_apply_transforms() 入口懒重绑。

const F22Mats = preload("res://levels/liminal_64/batch_03/f22/F22Materials.gd")

const GRID_PIVOT_XZ: Vector2 = Vector2(16.0, 20.0)
const PONTOON_LOCAL_OFFSETS: Array[Vector2] = [
	Vector2(-5.5, -9.0), # 西列北 (10.5, 11.0)
	Vector2(-5.5,  0.0), # 西列中 (10.5, 20.0)
	Vector2(-5.5,  9.0), # 西列南 (10.5, 29.0)
	Vector2( 5.5, -9.0), # 东列北 (21.5, 11.0)
	Vector2( 5.5,  0.0), # 东列中 (21.5, 20.0)
	Vector2( 5.5,  9.0), # 东列南 (21.5, 29.0)
]

const WATER_HEIGHTS: Array[float] = [-0.35, 1.2, 2.4, 4.0]
const BALLAST_HALF_SUBMERGE_Y: float = 0.8

const GANGWAY_X_SLOTS: Array[float] = [22.0, 18.0, 14.0] # J0-J2 单步 4.0m
const GANGWAY_Y: float = 2.4
const GANGWAY_Z: float = 20.0
const GANGWAY_WIDTH_Z: float = 1.15
const GANGWAY_LENGTH_X: float = 4.6

const TELEGRAPH_DURATION: float = 0.45
const STEP_TRANSIT_DURATION: float = 1.8
const DWELL_LOCK_DURATION: float = 2.2

enum PontoonPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

signal pontoon_phase_changed(phase: String, water_tier: int, gangway_slot: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

@export_enum("A_Canonical", "B_HighTideW3LevelBank", "C_SealedPortholePitch8Jam") var variant_mode: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 3) var water_tier: int = 1:
	set(value):
		var clamped: int = clampi(value, 0, 3)
		if water_tier == clamped:
			return
		water_tier = clamped
		_current_pontoon_y = WATER_HEIGHTS[water_tier]
		_target_pontoon_y = _current_pontoon_y
		if Engine.is_editor_hint():
			mesh_changed()

@export_range(0, 2) var gangway_slot: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if gangway_slot == clamped:
			return
		gangway_slot = clamped
		_current_gangway_x = GANGWAY_X_SLOTS[gangway_slot]
		_target_gangway_x = _current_gangway_x
		if Engine.is_editor_hint():
			mesh_changed()

var _pontoon_body: AnimatableBody3D = null
var _gangway_body: AnimatableBody3D = null
var _pocket_seam: Area3D = null
var _pocket_slip: Area3D = null
var _static_guides: Node3D = null

var _phase: int = PontoonPhase.LOCKED
var _phase_timer: float = 0.0
var _ballast_half_submerged: bool = false

var _start_pontoon_y: float = 1.2
var _target_pontoon_y: float = 1.2
var _current_pontoon_y: float = 1.2
var _target_water_tier: int = 1

var _start_gangway_x: float = 22.0
var _target_gangway_x: float = 22.0
var _current_gangway_x: float = 22.0
var _target_gangway_slot: int = 0

var _pending_bus_outputs: Array[Dictionary] = []


func _ready() -> void:
	if has_node("PontoonGridBody"):
		_rebind_existing_nodes()
		_sync_state_from_exports()
		_apply_transforms()
		set_physics_process(not Engine.is_editor_hint())
	else:
		super._ready()
		set_physics_process(not Engine.is_editor_hint())


func shape_key() -> Array:
	return ["f22_submersible_pontoons_gangway", variant_mode, water_tier, gangway_slot]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(8.0, 7.0),
		Vector2(24.0, 7.0),
		Vector2(24.0, 33.0),
		Vector2(8.0, 33.0),
	])


func plan_kind() -> String:
	return "dynamic_submersible_pontoons_and_gangway"


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_pontoon_body = null
	_gangway_body = null
	_pocket_seam = null
	_pocket_slip = null
	_static_guides = null

	_sync_state_from_exports()

	_build_static_guide_piles()
	_build_pontoon_grid_body()
	_build_telescoping_gangway_body()
	_build_safety_pockets()

	_apply_transforms()


func _sync_state_from_exports() -> void:
	var init_tier: int = water_tier
	if variant_mode == 1 and init_tier == 1:
		init_tier = 3

	_target_water_tier = clampi(init_tier, 0, 3)
	_ballast_half_submerged = (variant_mode == 2)
	_current_pontoon_y = BALLAST_HALF_SUBMERGE_Y if _ballast_half_submerged else WATER_HEIGHTS[_target_water_tier]
	_start_pontoon_y = _current_pontoon_y
	_target_pontoon_y = _current_pontoon_y

	_target_gangway_slot = clampi(gangway_slot, 0, 2)
	_current_gangway_x = GANGWAY_X_SLOTS[_target_gangway_slot]
	_start_gangway_x = _current_gangway_x
	_target_gangway_x = _current_gangway_x

	_phase = PontoonPhase.LOCKED
	_phase_timer = 0.0
	_pending_bus_outputs.clear()


func _rebind_existing_nodes() -> void:
	_pontoon_body = get_node_or_null("PontoonGridBody") as AnimatableBody3D
	_gangway_body = get_node_or_null("TelescopingGangwayBody") as AnimatableBody3D
	_pocket_seam = get_node_or_null("SafetyPocket_PontoonSeam") as Area3D
	_pocket_slip = get_node_or_null("SafetyPocket_LandingSlip") as Area3D
	_static_guides = get_node_or_null("PontoonGuidePilesStatic") as Node3D

	var cb := Callable(self, "_on_safety_pocket_body_entered")
	for area in [_pocket_seam, _pocket_slip]:
		if area != null and not area.body_entered.is_connected(cb):
			area.body_entered.connect(cb)


# ==============================================================================
# 四总线公开接口
# ==============================================================================

func apply_water_bus(tier: int) -> void:
	if _pontoon_body == null:
		_rebind_existing_nodes()

	_ballast_half_submerged = false
	if tier >= 3:
		var outputs: Array[Dictionary] = [{"bus": "WaterBus", "val": "W3", "target": "F23"}]
		_begin_transition(3, WATER_HEIGHTS[3], gangway_slot, outputs)
	elif tier == 2:
		var outputs: Array[Dictionary] = [
			{"bus": "WaterBus", "val": "W2", "target": "F23"},
			{"bus": "WaterBus", "val": "W2", "target": "F04"},
		]
		_begin_transition(2, WATER_HEIGHTS[2], 1, outputs)
	elif tier <= 0:
		var outputs: Array[Dictionary] = [{"bus": "WaterBus", "val": "W0", "target": "F23"}]
		_begin_transition(0, WATER_HEIGHTS[0], gangway_slot, outputs)
	else:
		_begin_transition(1, WATER_HEIGHTS[1], gangway_slot, [])


func apply_pressure_bus(tier: int) -> void:
	if _pontoon_body == null:
		_rebind_existing_nodes()

	if tier >= 2:
		_ballast_half_submerged = true
		_begin_transition(water_tier, BALLAST_HALF_SUBMERGE_Y, gangway_slot, [])
	elif tier <= 0:
		_ballast_half_submerged = false
		_begin_transition(water_tier, WATER_HEIGHTS[water_tier], gangway_slot, [])


func get_phase_name() -> String:
	return _phase_to_string(_phase)


# ==============================================================================
# 确定性 4 态状态机：LOCKED → TELEGRAPH(0.45s) → STEP_TRANSIT(1.8s) → DWELL_LOCK(2.2s)
# ==============================================================================

func _begin_transition(
	target_tier: int,
	target_y: float,
	target_gw_slot: int,
	outputs: Array[Dictionary]
) -> void:
	_target_water_tier = clampi(target_tier, 0, 3)
	_target_gangway_slot = clampi(target_gw_slot, 0, 2)

	_start_pontoon_y = _current_pontoon_y
	_target_pontoon_y = target_y

	_start_gangway_x = _current_gangway_x
	_target_gangway_x = GANGWAY_X_SLOTS[_target_gangway_slot]

	_pending_bus_outputs = outputs
	_set_phase(PontoonPhase.TELEGRAPH)


func _set_phase(new_phase: int) -> void:
	_phase = new_phase
	_phase_timer = 0.0
	pontoon_phase_changed.emit(_phase_to_string(_phase), water_tier, gangway_slot)


func _phase_to_string(p: int) -> String:
	match p:
		PontoonPhase.LOCKED:
			return "LOCKED"
		PontoonPhase.TELEGRAPH:
			return "TELEGRAPH"
		PontoonPhase.STEP_TRANSIT:
			return "STEP_TRANSIT"
		PontoonPhase.DWELL_LOCK:
			return "DWELL_LOCK"
	return "LOCKED"


func _emit_bus_list(outputs: Array[Dictionary]) -> void:
	for item in outputs:
		bus_output_emitted.emit(String(item["bus"]), item["val"], String(item["target"]))


func _physics_process(delta: float) -> void:
	var needs_apply: bool = false

	match _phase:
		PontoonPhase.TELEGRAPH:
			_phase_timer += delta
			needs_apply = true
			if _phase_timer >= TELEGRAPH_DURATION:
				_set_phase(PontoonPhase.STEP_TRANSIT)
		PontoonPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u: float = clampf(_phase_timer / STEP_TRANSIT_DURATION, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			_current_pontoon_y = lerpf(_start_pontoon_y, _target_pontoon_y, eased)
			_current_gangway_x = lerpf(_start_gangway_x, _target_gangway_x, eased)
			needs_apply = true
			if u >= 1.0:
				_current_pontoon_y = _target_pontoon_y
				_current_gangway_x = _target_gangway_x
				water_tier = _target_water_tier
				gangway_slot = _target_gangway_slot
				_set_phase(PontoonPhase.DWELL_LOCK)
				if not _pending_bus_outputs.is_empty():
					var to_emit: Array[Dictionary] = _pending_bus_outputs.duplicate()
					_pending_bus_outputs.clear()
					_emit_bus_list(to_emit)
		PontoonPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_LOCK_DURATION:
				_set_phase(PontoonPhase.LOCKED)
				needs_apply = true

	if needs_apply:
		_apply_transforms()


func _apply_transforms() -> void:
	if _pontoon_body == null:
		_rebind_existing_nodes()

	var jitter_y: float = 0.0
	if _phase == PontoonPhase.TELEGRAPH:
		jitter_y = sin(_phase_timer * 40.0) * 0.025

	# 原子赋值 Transform3D（严禁分别写 .position 和 .rotation）
	if _pontoon_body != null:
		var p_basis: Basis = Basis.IDENTITY
		var p_offset: Vector3 = Vector3.ZERO
		if variant_mode == 2:
			# 变体 C：整体纵倾 8° 半沉错位
			p_basis = Basis.from_euler(Vector3(deg_to_rad(8.0), 0.0, deg_to_rad(-2.2)))
			p_offset = Vector3(0.35, -0.25, 0.45)
		var p_origin := Vector3(GRID_PIVOT_XZ.x, _current_pontoon_y + jitter_y, GRID_PIVOT_XZ.y) + p_offset
		_pontoon_body.transform = Transform3D(p_basis, p_origin)

	if _gangway_body != null:
		var gw_origin := Vector3(_current_gangway_x, GANGWAY_Y + jitter_y * 0.5, GANGWAY_Z)
		_gangway_body.transform = Transform3D(Basis.IDENTITY, gw_origin)


func _on_safety_pocket_body_entered(body: Node3D) -> void:
	safety_pocket_entered.emit(body)


# ==============================================================================
# 几何构建：1. 静态导向木桩与伸缩跳板滑轨架
# ==============================================================================

func _build_static_guide_piles() -> void:
	_static_guides = Node3D.new()
	_static_guides.name = "PontoonGuidePilesStatic"
	add_child(_static_guides)

	var mat_pile: StandardMaterial3D = F22Mats.tarred_oak_pile()
	var mat_algae: StandardMaterial3D = F22Mats.algae_tide_ring()
	var mat_beam: StandardMaterial3D = F22Mats.salt_frosted_beam()

	# 浮箱阵列四角导向木桩（供浮箱垂直导向升降）
	for px in [8.2, 12.8, 19.2, 23.8]:
		for pz in [6.8, 15.5, 24.5, 33.2]:
			_add_cylinder(_static_guides, "GuidePile_%d_%d" % [int(px * 10), int(pz * 10)], 0.24, 9.2, Vector3(px, 1.4, pz), Vector3.ZERO, mat_pile)
			_add_cylinder(_static_guides, "PileAlgae_%d_%d" % [int(px * 10), int(pz * 10)], 0.26, 0.75, Vector3(px, 0.45, pz), Vector3.ZERO, mat_algae)

	# 东码头至灯标岛伸缩跳板导轨横梁（z = 20.0 ± 0.72, y = 2.15）
	for gz in [GANGWAY_Z - 0.72, GANGWAY_Z + 0.72]:
		var g_tag: String = "N" if gz < GANGWAY_Z else "S"
		_add_box(_static_guides, "GangwayGuideRail_%s" % g_tag, Vector3(11.6, 0.20, 0.16), Vector3(18.5, GANGWAY_Y - 0.22, gz), mat_beam)


# ==============================================================================
# 几何构建：2. PontoonGridBody（6 组 4×8m 闭合铆接铁浮箱，避开中央灯标岛）
# ==============================================================================

func _build_pontoon_grid_body() -> void:
	_pontoon_body = AnimatableBody3D.new()
	_pontoon_body.name = "PontoonGridBody"
	var init_basis := Basis.from_euler(Vector3(deg_to_rad(8.0), 0.0, deg_to_rad(-2.2))) if variant_mode == 2 else Basis.IDENTITY
	var init_offset := Vector3(0.35, -0.25, 0.45) if variant_mode == 2 else Vector3.ZERO
	_pontoon_body.transform = Transform3D(init_basis, Vector3(GRID_PIVOT_XZ.x, _current_pontoon_y, GRID_PIVOT_XZ.y) + init_offset)
	_pontoon_body.sync_to_physics = true
	add_child(_pontoon_body)

	var mat_hull: StandardMaterial3D = F22Mats.tarred_oak_pile()
	var mat_deck: StandardMaterial3D = F22Mats.weathered_oak_deck()
	var mat_salt: StandardMaterial3D = F22Mats.salt_frosted_beam()
	var mat_brass: StandardMaterial3D = F22Mats.brass_air_valve()
	var mat_porcelain: StandardMaterial3D = F22Mats.porcelain_tide_gauge()
	var mat_red: StandardMaterial3D = F22Mats.warehouse_brick()
	var mat_fender: StandardMaterial3D = F22Mats.hemp_rope_and_fender()
	var mat_algae: StandardMaterial3D = F22Mats.algae_tide_ring()
	var mat_porthole: StandardMaterial3D = F22Mats.tarred_oak_pile() if variant_mode == 2 else F22Mats.bollard_gaslamp_glow()

	for i in range(PONTOON_LOCAL_OFFSETS.size()):
		var off: Vector2 = PONTOON_LOCAL_OFFSETS[i]
		var jitter_c: Vector3 = Vector3.ZERO
		if variant_mode == 2:
			jitter_c = Vector3(0.18 if i % 2 == 0 else -0.18, -0.12 * float(i % 3), 0.22 if i < 3 else -0.22)
		var base := Vector3(off.x, 0.0, off.y) + jitter_c

		# 1.0m 深实心闭合铆接铁浮箱船体与碰撞盒（4.0 × 1.0 × 8.0m）
		_add_box(_pontoon_body, "PontoonHull_%d" % i, Vector3(4.0, 1.0, 8.0), base + Vector3(0.0, -0.5, 0.0), mat_hull)
		_add_box(_pontoon_body, "PontoonAlgaeBand_%d" % i, Vector3(4.06, 0.34, 8.06), base + Vector3(0.0, -0.78, 0.0), mat_algae)
		_add_box_collider(_pontoon_body, "PontoonCol_%d" % i, Vector3(4.0, 1.0, 8.0), base + Vector3(0.0, -0.5, 0.0))

		# 顶部风化橡木甲板与盐霜泛白边梁
		_add_box(_pontoon_body, "PontoonDeck_%d" % i, Vector3(3.64, 0.14, 7.64), base + Vector3(0.0, 0.07, 0.0), mat_deck)
		for sx in [-1.92, 1.92]:
			_add_box(_pontoon_body, "SaltBeamX_%d_%d" % [i, int(sx * 10)], Vector3(0.18, 0.20, 8.02), base + Vector3(sx, 0.10, 0.0), mat_salt)
		for sz in [-3.92, 3.92]:
			_add_box(_pontoon_body, "SaltBeamZ_%d_%d" % [i, int(sz * 10)], Vector3(4.02, 0.20, 0.18), base + Vector3(0.0, 0.10, sz), mat_salt)

		# 四角红白相间气阀标杆
		var c_idx: int = 0
		for cx in [-1.82, 1.82]:
			for cz in [-3.78, 3.78]:
				c_idx += 1
				_add_cylinder(_pontoon_body, "AirPoleW_%d_%d" % [i, c_idx], 0.06, 0.65, base + Vector3(cx, 0.42, cz), Vector3.ZERO, mat_porcelain)
				_add_cylinder(_pontoon_body, "AirPoleR_%d_%d" % [i, c_idx], 0.064, 0.45, base + Vector3(cx, 0.92, cz), Vector3.ZERO, mat_red)

		# 黄铜注气阀与压载手轮
		_add_cylinder(_pontoon_body, "BrassAirValve_%d" % i, 0.18, 0.46, base + Vector3(0.0, 0.32, 0.0), Vector3.ZERO, mat_brass)
		_add_cylinder(_pontoon_body, "BrassValveWheel_%d" % i, 0.28, 0.06, base + Vector3(0.0, 0.56, 0.0), Vector3.ZERO, mat_brass)

		# 两侧舷窗（变体 C 拧紧铁盖封死）+ 麻绳防撞护舷
		for side_x in [-2.04, 2.04]:
			var s_tag: String = "W" if side_x < 0.0 else "E"
			for pz in [-2.2, 2.2]:
				_add_cylinder(_pontoon_body, "PortholeFrame_%d_%s_%d" % [i, s_tag, int(pz * 10)], 0.24, 0.08, base + Vector3(side_x, -0.35, pz), Vector3(0.0, 0.0, PI * 0.5), mat_brass)
				_add_cylinder(_pontoon_body, "PortholeGlass_%d_%s_%d" % [i, s_tag, int(pz * 10)], 0.18, 0.11, base + Vector3(side_x, -0.35, pz), Vector3(0.0, 0.0, PI * 0.5), mat_porthole)
			_add_box(_pontoon_body, "HempFender_%d_%s" % [i, s_tag], Vector3(0.14, 0.22, 6.2), base + Vector3(side_x * 1.03, -0.12, 0.0), mat_fender)

		# 相邻浮箱间铰接铁销（变体 C 呈现崩断翘起状）
		if i % 3 != 2:
			var pin_rot := Vector3(deg_to_rad(28.0), 0.0, deg_to_rad(-18.0)) if variant_mode == 2 else Vector3.ZERO
			_add_box(_pontoon_body, "HingePin_%d" % i, Vector3(1.6, 0.16, 1.1), base + Vector3(0.0, 0.02, 4.5), mat_brass if variant_mode != 2 else mat_hull).rotation = pin_rot


# ==============================================================================
# 几何构建：3. TelescopingGangwayBody（横向伸缩跳板 J0-J2，宽 1.15m）
# ==============================================================================

func _build_telescoping_gangway_body() -> void:
	_gangway_body = AnimatableBody3D.new()
	_gangway_body.name = "TelescopingGangwayBody"
	_gangway_body.transform = Transform3D(Basis.IDENTITY, Vector3(_current_gangway_x, GANGWAY_Y, GANGWAY_Z))
	_gangway_body.sync_to_physics = true
	add_child(_gangway_body)

	var mat_deck: StandardMaterial3D = F22Mats.weathered_oak_deck()
	var mat_salt: StandardMaterial3D = F22Mats.salt_frosted_beam()
	var mat_pile: StandardMaterial3D = F22Mats.tarred_oak_pile()
	var mat_brass: StandardMaterial3D = F22Mats.brass_air_valve()

	# 主踏板（4.6 × 0.24 × 1.15m）与实心碰撞盒
	_add_box(_gangway_body, "GangwayDeck", Vector3(GANGWAY_LENGTH_X, 0.24, GANGWAY_WIDTH_Z), Vector3(0.0, -0.12, 0.0), mat_deck)
	_add_box_collider(_gangway_body, "GangwayDeckCol", Vector3(GANGWAY_LENGTH_X + 0.5, 0.28, GANGWAY_WIDTH_Z), Vector3(0.0, -0.12, 0.0))

	# 盐霜边梁与护栏
	for sz in [-GANGWAY_WIDTH_Z * 0.5 + 0.07, GANGWAY_WIDTH_Z * 0.5 - 0.07]:
		var s_tag: String = "N" if sz < 0.0 else "S"
		_add_box(_gangway_body, "GangwayCurb_%s" % s_tag, Vector3(GANGWAY_LENGTH_X, 0.14, 0.12), Vector3(0.0, 0.07, sz), mat_salt)
		_add_box(_gangway_body, "GangwayRail_%s" % s_tag, Vector3(GANGWAY_LENGTH_X, 0.08, 0.08), Vector3(0.0, 1.02, sz), mat_pile)
		for px in [-2.1, -0.7, 0.7, 2.1]:
			_add_box(_gangway_body, "GangwayPost_%s_%d" % [s_tag, int(px * 10)], Vector3(0.08, 0.96, 0.08), Vector3(px, 0.52, sz), mat_pile)

	# 两端防夹搭接斜板（黄铜铰链 + 斜坡搭接舌板）
	for ex in [-2.42, 2.42]:
		var e_tag: String = "W" if ex < 0.0 else "E"
		var apron := _add_box(_gangway_body, "AntiPinchApron_%s" % e_tag, Vector3(0.42, 0.08, GANGWAY_WIDTH_Z - 0.12), Vector3(ex, -0.02, 0.0), mat_brass)
		apron.rotation = Vector3(0.0, 0.0, deg_to_rad(10.0 if ex < 0.0 else -10.0))


# ==============================================================================
# 几何构建：4. 双安全槽 Area3D（SafetyPocket_PontoonSeam + SafetyPocket_LandingSlip）
# ==============================================================================

func _build_safety_pockets() -> void:
	# 1) SafetyPocket_PontoonSeam：浮箱拼接缝防夹安全区
	_pocket_seam = Area3D.new()
	_pocket_seam.name = "SafetyPocket_PontoonSeam"
	_pocket_seam.monitoring = true
	_pocket_seam.monitorable = false
	_pocket_seam.position = Vector3(GRID_PIVOT_XZ.x, 1.6, GRID_PIVOT_XZ.y)
	add_child(_pocket_seam)

	var s_idx: int = 0
	for sx in [-5.5, 5.5]:
		for sz in [-4.5, 4.5]:
			s_idx += 1
			var s_shape := BoxShape3D.new()
			s_shape.size = Vector3(4.2, 4.8, 1.0)
			var s_col := CollisionShape3D.new()
			s_col.name = "PontoonSeamShape_%d" % s_idx
			s_col.shape = s_shape
			s_col.position = Vector3(sx, 0.0, sz)
			_pocket_seam.add_child(s_col)

	_pocket_seam.body_entered.connect(_on_safety_pocket_body_entered)

	# 2) SafetyPocket_LandingSlip：伸缩跳板搭接防夹安全槽
	_pocket_slip = Area3D.new()
	_pocket_slip.name = "SafetyPocket_LandingSlip"
	_pocket_slip.monitoring = true
	_pocket_slip.monitorable = false
	_pocket_slip.position = Vector3(18.0, GANGWAY_Y + 0.4, GANGWAY_Z)
	add_child(_pocket_slip)

	var l_shape := BoxShape3D.new()
	l_shape.size = Vector3(9.6, 2.2, 2.2)
	var l_col := CollisionShape3D.new()
	l_col.name = "LandingSlipShape"
	l_col.shape = l_shape
	_pocket_slip.add_child(l_col)

	_pocket_slip.body_entered.connect(_on_safety_pocket_body_entered)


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
