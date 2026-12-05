@tool
class_name F10ClerestoryBridgeAndSluiceComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F10 · 哥特中殿三叶拱暗廊与高窗检修道 (S04-01，36×24×20m) — E3 高窗悬吊检修渡桥、
## E2 三叶拱石闸门、柱头防跌落安全区与四总线确定性状态机复合体。
## Local origin (0, 0, 0) maps to F10 footprint [0..36] x [-4..24] x [0..20], nave center z=10.0.

const F10Mats := preload("res://levels/liminal_64/batch_02/f10/F10Materials.gd")

signal bridge_phase_changed(phase: String, bay_idx: int, sluice_open: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum BridgePhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const BAY_X_POSITIONS: Array[float] = [8.00, 12.00, 16.00, 20.00] # Bay0..Bay3, 4.0m step

const NAVE_CENTER_Z: float = 10.00
const BRIDGE_Y: float = 12.00
const BRIDGE_SPAN_Z: float = 9.00 # z in [5.5..14.5]
const BRIDGE_WIDTH_X: float = 2.00

const SLUICE_X: float = 18.00
const SLUICE_Z: float = 4.50
const SLUICE_CLOSED_Y: float = 8.00
const SLUICE_OPEN_Y: float = 12.00

const TELEGRAPH_DURATION_S: float = 0.55
const STEP_DURATION_S: float = 2.20
const DWELL_DURATION_S: float = 2.20

@export_group("Variant State")
@export_enum("A_Canonical", "B_OrganPressureBayAdvance", "C_HourlyTraceryRift") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					bay_index = 2
					stone_sluice_open = true
					water_channel_tier = 2
				elif variant_mode == 2:
					bay_index = 3
					stone_sluice_open = false
					water_channel_tier = 1
				else:
					bay_index = 0
					stone_sluice_open = false
					water_channel_tier = 0
				mesh_changed()

@export_range(0, 3) var bay_index: int = 0:
	set(v):
		var clamped := clampi(v, 0, 3)
		if bay_index != clamped:
			bay_index = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var stone_sluice_open: bool = false:
	set(v):
		if stone_sluice_open != v:
			stone_sluice_open = v
			if Engine.is_editor_hint():
				mesh_changed()

@export var water_channel_tier: int = 0:
	set(v):
		var clamped := clampi(v, 0, 3)
		if water_channel_tier != clamped:
			water_channel_tier = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var bridge_phase: int = BridgePhase.LOCKED
var _phase_timer: float = 0.0
var _target_bay: int = 0
var _emit_f14_advance_on_finish: bool = false
var _start_x: float = 8.00
var _end_x: float = 8.00
var _current_x: float = 8.00
var _current_sluice_y: float = SLUICE_CLOSED_Y
var _target_sluice_y: float = SLUICE_CLOSED_Y

var _gondola_body: AnimatableBody3D = null
var _sluice_body: AnimatableBody3D = null
var _water_strip: MeshInstance3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("ClerestoryGondolaBridgeBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_target_bay = clampi(bay_index, 0, 3)
	_current_x = BAY_X_POSITIONS[_target_bay]
	_current_sluice_y = SLUICE_OPEN_Y if stone_sluice_open else SLUICE_CLOSED_Y
	_target_sluice_y = _current_sluice_y

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, bay_index, stone_sluice_open, water_channel_tier]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(6.0, 0.0, 4.0)),
		to_plan(Vector3(24.0, 0.0, 4.0)),
		to_plan(Vector3(24.0, 0.0, 16.0)),
		to_plan(Vector3(6.0, 0.0, 16.0)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_gondola_body = null
	_sluice_body = null
	_water_strip = null
	_safety_area = null

	_sync_state_from_exports()
	_build_clerestory_tracks_and_conduit()
	_build_clerestory_gondola_bridge()
	_build_triforium_stone_sluice()
	_build_safety_pocket_triforium_corbel()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_gondola_body = get_node_or_null("ClerestoryGondolaBridgeBody") as AnimatableBody3D
	_sluice_body = get_node_or_null("TriforiumStoneSluiceBody") as AnimatableBody3D
	if _gondola_body != null:
		_gondola_body.sync_to_physics = true
	if _sluice_body != null:
		_sluice_body.sync_to_physics = true
	_water_strip = get_node_or_null("TriforiumWaterChannel") as MeshInstance3D
	_safety_area = get_node_or_null("SafetyPocket_TriforiumCorbel") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_corbel_body_entered):
		_safety_area.body_entered.connect(_on_safety_corbel_body_entered)

# ── 四总线公开触发接口 ────────────────────────────────────────────────────────────

## 1. PressureBus 驱动：P2/P3 推进 1 跨并发射 W2->F14 & P2->F14；P0 退回 Bay0 闭闸并发射 W0->F14
func apply_pressure_bus(tier: int) -> void:
	if tier >= 2:
		if bridge_phase != BridgePhase.LOCKED:
			return
		var next_bay := mini(bay_index + 1, 3)
		_begin_bay_transition(next_bay, true)
	elif tier <= 0:
		stone_sluice_open = false
		_target_sluice_y = SLUICE_CLOSED_Y
		_begin_bay_transition(0, false)
		bus_output_emitted.emit("WaterBus", "W0", "F14")

## 2. OpticPulse 驱动：OPT_E 玫瑰窗光电锁抬升三叶拱石闸 +4.0m 并发射 OPT_UNLOCK->F14
func apply_optic_pulse(pulse: String) -> void:
	if pulse != "OPT_E":
		return
	stone_sluice_open = true
	_target_sluice_y = SLUICE_OPEN_Y
	bridge_phase_changed.emit(PHASE_NAMES[bridge_phase], bay_index, stone_sluice_open)
	bus_output_emitted.emit("OpticPulse", "OPT_UNLOCK", "F14")

## 3. WaterBus 驱动：记录暗廊水槽水位档位
func apply_water_bus(tier: int) -> void:
	water_channel_tier = clampi(tier, 0, 3)
	if _water_strip != null:
		_water_strip.visible = (water_channel_tier > 0)

func _begin_bay_transition(desired_bay: int, emit_f14_advance: bool) -> void:
	_target_bay = clampi(desired_bay, 0, 3)
	_emit_f14_advance_on_finish = emit_f14_advance
	_start_x = _current_x
	_end_x = BAY_X_POSITIONS[_target_bay]
	_phase_timer = 0.0
	_set_phase(BridgePhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	bridge_phase = new_phase
	bridge_phase_changed.emit(PHASE_NAMES[bridge_phase], bay_index, stone_sluice_open)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	# 三叶拱石闸平滑升降（y=8.0 <-> 12.0m）
	if not is_equal_approx(_current_sluice_y, _target_sluice_y):
		_current_sluice_y = move_toward(_current_sluice_y, _target_sluice_y, 2.0 * delta)
		if _sluice_body != null:
			_sluice_body.position.y = _current_sluice_y

	match bridge_phase:
		BridgePhase.LOCKED:
			pass
		BridgePhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(BridgePhase.STEP_TRANSIT)
		BridgePhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_current_x = lerpf(_start_x, _end_x, s)
			_apply_transforms()
			if u >= 1.0:
				bay_index = _target_bay
				_current_x = _end_x
				_apply_transforms()
				if _emit_f14_advance_on_finish:
					_emit_f14_advance_on_finish = false
					bus_output_emitted.emit("WaterBus", "W2", "F14")
					bus_output_emitted.emit("PressureBus", "P2", "F14")
				_phase_timer = 0.0
				_set_phase(BridgePhase.DWELL_LOCK)
		BridgePhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(BridgePhase.LOCKED)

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
	if _gondola_body != null:
		_gondola_body.position = Vector3(_current_x, BRIDGE_Y, NAVE_CENTER_Z)
	if _sluice_body != null:
		_sluice_body.position = Vector3(SLUICE_X, _current_sluice_y, SLUICE_Z)
	if _water_strip != null:
		_water_strip.visible = (water_channel_tier > 0)

# ── 1. 高窗吊轨与三叶拱水槽固定件 ─────────────────────────────────────────────────

func _build_clerestory_tracks_and_conduit() -> void:
	var iron := F10Mats.forged_iron_rod()
	var water := F10Mats.water_channel()

	var grp := Node3D.new()
	grp.name = "ClerestoryRailTracks"
	add_child(grp)

	# 南北高窗悬吊轨道梁（z=5.6 / 14.4, y=18.2m, x=6..24）
	for z_rail in [5.6, 14.4]:
		var rail := _make_box("GondolaTrack_%.1f" % z_rail, Vector3(18.0, 0.28, 0.24), iron)
		rail.position = Vector3(14.0, 18.2, z_rail)
		grp.add_child(rail)

	# 三叶拱石闸双侧导向槽
	for x_off in [-1.42, 1.42]:
		var guide := _make_box("SluiceGuide_%.2f" % x_off, Vector3(0.24, 7.6, 0.54), iron)
		guide.position = Vector3(SLUICE_X + x_off, 10.2, SLUICE_Z)
		grp.add_child(guide)

	# 暗廊输水槽液面（无阴影）
	var strip := _make_box("TriforiumWaterChannel", Vector3(24.0, 0.08, 1.10), water)
	strip.position = Vector3(18.0, 8.12, SLUICE_Z)
	strip.visible = (water_channel_tier > 0)
	add_child(strip)
	_water_strip = strip

# ── 2. ClerestoryGondolaBridgeBody（E3=+12m 横跨中殿 z=[5.5..14.5] 悬吊检修渡桥） ───

func _build_clerestory_gondola_bridge() -> void:
	var iron := F10Mats.forged_iron_rod()
	var oak := F10Mats.aged_oak_tiebeam()
	var coping := F10Mats.honed_white_coping()
	var copper := F10Mats.red_copper_weight()
	var brass := F10Mats.brass_bell_winch()

	var body := AnimatableBody3D.new()
	body.name = "ClerestoryGondolaBridgeBody"
	body.sync_to_physics = true
	body.position = Vector3(_current_x, BRIDGE_Y, NAVE_CENTER_Z)

	# 锻铁桥底纵梁 + 木格栅桥面（顶面齐平 y=0.0）
	var girder := _make_box("GondolaIronFrame", Vector3(BRIDGE_WIDTH_X - 0.16, 0.34, BRIDGE_SPAN_Z), iron)
	girder.position = Vector3(0.0, -0.25, 0.0)
	body.add_child(girder)

	# 9 块间隔木格栅踏板
	for idx in range(9):
		var tz := -4.0 + float(idx) * 1.0
		var slat := _make_box("OakGrateSlat_%d" % idx, Vector3(BRIDGE_WIDTH_X - 0.24, 0.10, 0.84), oak)
		slat.position = Vector3(0.0, -0.05, tz)
		body.add_child(slat)

	# 东西高对比白石压边 + 锻铁护栏
	for x_sign in [-1.0, 1.0]:
		var edge := _make_box("CopingEdge_%d" % int(x_sign), Vector3(0.18, 0.06, BRIDGE_SPAN_Z), coping)
		edge.position = Vector3(x_sign * (BRIDGE_WIDTH_X * 0.5 - 0.09), 0.01, 0.0)
		body.add_child(edge)

		var rail := _make_box("Handrail_%d" % int(x_sign), Vector3(0.06, 0.06, BRIDGE_SPAN_Z), iron)
		rail.position = Vector3(x_sign * (BRIDGE_WIDTH_X * 0.5 - 0.06), 1.05, 0.0)
		body.add_child(rail)

	# 4 根黑锻铁吊链（连至 y=+6.2m 悬吊轨）+ 2 枚红铜配重球 + 黄铜滑轮
	for z_sign in [-1.0, 1.0]:
		for x_sign in [-1.0, 1.0]:
			var chain := _make_cyl("SuspendChain_%d_%d" % [int(z_sign), int(x_sign)], 0.035, 6.2, iron)
			chain.position = Vector3(x_sign * 0.86, 3.1, z_sign * 4.35)
			body.add_child(chain)

		var cw := MeshInstance3D.new()
		cw.name = "CopperCounterweight_%d" % int(z_sign)
		var sph := SphereMesh.new()
		sph.radius = 0.42
		sph.height = 0.84
		cw.mesh = sph
		cw.material_override = copper
		cw.position = Vector3(0.0, -0.95, z_sign * 4.10)
		cw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(cw)

		var winch := _make_cyl("BrassWinch_%d" % int(z_sign), 0.24, 0.65, brass)
		winch.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		winch.position = Vector3(0.0, 5.85, z_sign * 4.35)
		body.add_child(winch)

	_add_box_col(body, "Col_GondolaDeck", Vector3(BRIDGE_WIDTH_X, 0.48, BRIDGE_SPAN_Z), Vector3(0.0, -0.24, 0.0))
	_add_box_col(body, "Col_GondolaRailW", Vector3(0.12, 1.05, BRIDGE_SPAN_Z), Vector3(-(BRIDGE_WIDTH_X * 0.5 - 0.06), 0.525, 0.0))
	_add_box_col(body, "Col_GondolaRailE", Vector3(0.12, 1.05, BRIDGE_SPAN_Z), Vector3(BRIDGE_WIDTH_X * 0.5 - 0.06, 0.525, 0.0))

	add_child(body)
	_gondola_body = body

# ── 3. TriforiumStoneSluiceBody（E2=+8m 三叶拱石闸门，行程 4.0m） ────────────────────

func _build_triforium_stone_sluice() -> void:
	var stone := F10Mats.warm_gray_limestone()
	var iron := F10Mats.forged_iron_rod()
	var brass := F10Mats.brass_bell_winch()

	var body := AnimatableBody3D.new()
	body.name = "TriforiumStoneSluiceBody"
	body.sync_to_physics = true
	body.position = Vector3(SLUICE_X, _current_sluice_y, SLUICE_Z)

	var slab := _make_box("StoneSluiceSlab", Vector3(2.60, 3.20, 0.48), stone)
	slab.position = Vector3(0.0, 1.60, 0.0)
	body.add_child(slab)

	for sy in [0.5, 1.6, 2.7]:
		var strap := _make_box("IronStrap_%.1f" % sy, Vector3(2.68, 0.14, 0.56), iron)
		strap.position = Vector3(0.0, sy, 0.0)
		body.add_child(strap)

	var screw := _make_cyl("BrassLiftScrew", 0.06, 2.2, brass)
	screw.position = Vector3(0.0, 4.10, 0.0)
	body.add_child(screw)

	_add_box_col(body, "Col_StoneSluice", Vector3(2.64, 3.24, 0.54), Vector3(0.0, 1.60, 0.0))

	add_child(body)
	_sluice_body = body

# ── 4. 柱头二级防跌落安全区 Area3D（SafetyPocket_TriforiumCorbel） ──────────────────

func _build_safety_pocket_triforium_corbel() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_TriforiumCorbel"
	area.monitoring = true
	area.monitorable = false

	for z_corbel in [4.8, 15.2]:
		var col := CollisionShape3D.new()
		col.name = "CorbelCatchZone_%.1f" % z_corbel
		var shape := BoxShape3D.new()
		shape.size = Vector3(24.0, 1.4, 1.4)
		col.shape = shape
		col.position = Vector3(18.0, 9.6, z_corbel)
		area.add_child(col)

	area.body_entered.connect(_on_safety_corbel_body_entered)
	add_child(area)
	_safety_area = area

func _on_safety_corbel_body_entered(body: Node3D) -> void:
	if body == null or body == _gondola_body or body == _sluice_body:
		return
	safety_pocket_entered.emit(body)

# ── 几何与碰撞辅助 ────────────────────────────────────────────────────────────────

func _add_box_col(parent: Node3D, col_name: String, size: Vector3, pos: Vector3) -> void:
	var col := CollisionShape3D.new()
	col.name = col_name
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	parent.add_child(col)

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
