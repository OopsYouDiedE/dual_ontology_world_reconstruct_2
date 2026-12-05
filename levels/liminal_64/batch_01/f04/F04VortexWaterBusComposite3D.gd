@tool
class_name F04VortexWaterBusComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F04 · 涡流跌水竖井 (S05-05) — 4 档升降 16 段环形浮桥、横移环形进水闸门、
## 刚性涡流液面、池底漩涡防沉区与 WaterBus/PressureBus 四态状态机复合体。
## Local origin (0, 0, 0) maps to F04 shaft footprint [0..16] x [-4..24] x [0..16].

const F04Mats := preload("res://levels/liminal_64/batch_01/f04/F04Materials.gd")

signal water_phase_changed(phase: String, water_tier_idx: int, gate_open: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum WaterPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const WATER_LEVELS: Array[float] = [-3.60, -2.40, -1.20, 0.40]

const SHAFT_CENTER_X: float = 8.00
const SHAFT_CENTER_Z: float = 8.00
const PONTOON_INNER_R: float = 2.05
const PONTOON_OUTER_R: float = 3.85
const PONTOON_SEGMENTS: int = 16

const GATE_CLOSED_X: float = 8.00
const GATE_OPEN_X: float = 10.40 # 横移 2.4m / 1.4s
const GATE_Y: float = 16.00
const GATE_Z: float = 2.20

const TELEGRAPH_DURATION_S: float = 0.45
const STEP_DURATION_S: float = 1.40
const DWELL_DURATION_S: float = 2.00

@export_group("Variant State")
@export_enum("A_Canonical", "B_HighWaterW3", "C_DrainedSumpW0") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					water_tier = 3
					pneumatic_locked = false
				elif variant_mode == 2:
					water_tier = 0
					pneumatic_locked = false
				else:
					water_tier = 1
					pneumatic_locked = false
				mesh_changed()

@export_range(0, 3) var water_tier: int = 1:
	set(v):
		var clamped := clampi(v, 0, 3)
		if water_tier != clamped:
			water_tier = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var pneumatic_locked: bool = false:
	set(v):
		if pneumatic_locked != v:
			pneumatic_locked = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与动态节点引用 ────────────────────────────────────────────────────
var water_phase: int = WaterPhase.LOCKED
var gate_open: bool = true
var _target_tier: int = 1
var _target_gate_open: bool = true
var _phase_timer: float = 0.0
var _start_y: float = -2.40
var _end_y: float = -2.40
var _current_y: float = -2.40
var _start_gate_x: float = GATE_OPEN_X
var _end_gate_x: float = GATE_OPEN_X
var _current_gate_x: float = GATE_OPEN_X

var _pontoon_bridge: AnimatableBody3D = null
var _sluice_gate: AnimatableBody3D = null
var _water_mesh: Node3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("PontoonRingBridge"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_target_tier = clampi(water_tier, 0, 3)
	gate_open = (not pneumatic_locked) and (_target_tier >= 1)
	_target_gate_open = gate_open
	_current_y = WATER_LEVELS[_target_tier]
	_current_gate_x = GATE_OPEN_X if gate_open else GATE_CLOSED_X

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, water_tier, pneumatic_locked]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(3.5, 0.0, 3.5)),
		to_plan(Vector3(12.5, 0.0, 3.5)),
		to_plan(Vector3(12.5, 0.0, 12.5)),
		to_plan(Vector3(3.5, 0.0, 12.5)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_pontoon_bridge = null
	_sluice_gate = null
	_water_mesh = null
	_safety_area = null

	_sync_state_from_exports()
	_build_fixed_guides_and_scale()
	_build_pontoon_ring_bridge()
	_build_annular_sluice_gate()
	_build_vortex_water_surface()
	_build_safety_pocket_vortex()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_pontoon_bridge = get_node_or_null("PontoonRingBridge") as AnimatableBody3D
	_sluice_gate = get_node_or_null("AnnularSluiceGate") as AnimatableBody3D
	if _pontoon_bridge != null:
		_pontoon_bridge.sync_to_physics = true
	if _sluice_gate != null:
		_sluice_gate.sync_to_physics = true
	_water_mesh = get_node_or_null("VortexWaterSurface") as Node3D
	_safety_area = get_node_or_null("SafetyPocket_Vortex") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_vortex_body_entered):
		_safety_area.body_entered.connect(_on_safety_vortex_body_entered)

# ── 公开总线触发接口 ──────────────────────────────────────────────────────────────

## 1. WaterBus 驱动：W3 托举通顶环廊并发射 W2->F01 & F05；W1 泄水脉冲降至 W0 暴露底门并发射 W3->F07
func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	if pneumatic_locked:
		return
	if clamped >= 3:
		_begin_water_transition(3, true)
		bus_output_emitted.emit("WaterBus", "W2", "F01")
		bus_output_emitted.emit("WaterBus", "W2", "F05")
	elif clamped == 1:
		_begin_water_transition(0, false)
		bus_output_emitted.emit("WaterBus", "W3", "F07")
	else:
		_begin_water_transition(clamped, clamped > 0)

## 2. PressureBus 驱动：P2 气动关闸锁死 W1 并发射断水 W0->F01 & F07；P0 解锁
func apply_pressure_bus(tier: int) -> void:
	if tier >= 2:
		pneumatic_locked = true
		_begin_water_transition(1, false)
		bus_output_emitted.emit("WaterBus", "W0", "F01")
		bus_output_emitted.emit("WaterBus", "W0", "F07")
	elif tier <= 0:
		pneumatic_locked = false
		water_phase_changed.emit(PHASE_NAMES[water_phase], water_tier, gate_open)

func _begin_water_transition(desired_tier: int, desired_gate_open: bool) -> void:
	_target_tier = clampi(desired_tier, 0, 3)
	_target_gate_open = desired_gate_open
	_start_y = _current_y
	_end_y = WATER_LEVELS[_target_tier]
	_start_gate_x = _current_gate_x
	_end_gate_x = GATE_OPEN_X if _target_gate_open else GATE_CLOSED_X
	_phase_timer = 0.0
	_set_phase(WaterPhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	water_phase = new_phase
	water_phase_changed.emit(PHASE_NAMES[water_phase], water_tier, gate_open)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	# 刚性涡流液面缓慢旋转营造旋涡动感（无阴影、零开销）
	if _water_mesh != null:
		var swirl_speed := 0.25 + float(water_tier) * 0.22
		_water_mesh.rotation.y += delta * swirl_speed

	match water_phase:
		WaterPhase.LOCKED:
			pass
		WaterPhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(WaterPhase.STEP_TRANSIT)
		WaterPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_current_y = lerpf(_start_y, _end_y, s)
			_current_gate_x = lerpf(_start_gate_x, _end_gate_x, s)
			_apply_transforms()
			if u >= 1.0:
				water_tier = _target_tier
				gate_open = _target_gate_open
				_current_y = _end_y
				_current_gate_x = _end_gate_x
				_apply_transforms()
				_phase_timer = 0.0
				_set_phase(WaterPhase.DWELL_LOCK)
		WaterPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(WaterPhase.LOCKED)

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
	if _pontoon_bridge != null:
		_pontoon_bridge.position = Vector3(SHAFT_CENTER_X, _current_y, SHAFT_CENTER_Z)
	if _sluice_gate != null:
		_sluice_gate.position = Vector3(_current_gate_x, GATE_Y, GATE_Z)
	if _water_mesh != null:
		_water_mesh.position = Vector3(SHAFT_CENTER_X, _current_y - 0.22, SHAFT_CENTER_Z)

# ── 1. 井壁导向轨、白瓷水位标尺与进水闸门固定框 ────────────────────────────────────

func _build_fixed_guides_and_scale() -> void:
	var iron := F04Mats.verdigris_iron()
	var brick := F04Mats.glazed_brick()
	var gauge := F04Mats.porcelain_gauge()
	var brass := F04Mats.polished_brass()

	var grp := Node3D.new()
	grp.name = "VortexFixedGuides"
	add_child(grp)

	# 4 根沿内径 r=3.95m 竖向浮桥导向轨
	for q in range(4):
		var ang := PI * 0.25 + float(q) * PI * 0.5
		var rail := _make_box("PontoonGuide_%d" % q, Vector3(0.16, 6.2, 0.16), iron)
		rail.position = Vector3(SHAFT_CENTER_X + cos(ang) * 3.95, -1.2, SHAFT_CENTER_Z + sin(ang) * 3.95)
		grp.add_child(rail)

	# 北侧白瓷 W0–W3 水位刻度尺
	var board := _make_box("WaterLevelScale", Vector3(0.38, 5.2, 0.06), gauge)
	board.position = Vector3(SHAFT_CENTER_X, -1.5, SHAFT_CENTER_Z - 3.92)
	grp.add_child(board)
	for i in range(WATER_LEVELS.size()):
		var tick := _make_box("WaterTick_W%d" % i, Vector3(0.30, 0.06, 0.04), brass)
		tick.position = Vector3(SHAFT_CENTER_X, WATER_LEVELS[i], SHAFT_CENTER_Z - 3.88)
		grp.add_child(tick)

	# 顶部切向进水闸门固定导向滑槽框
	var frame_top := _make_box("SluiceFrameTop", Vector3(5.6, 0.32, 0.72), iron)
	frame_top.position = Vector3(9.2, GATE_Y + 1.75, GATE_Z)
	grp.add_child(frame_top)
	var frame_bot := _make_box("SluiceFrameBot", Vector3(5.6, 0.32, 0.72), brick)
	frame_bot.position = Vector3(9.2, GATE_Y - 1.75, GATE_Z)
	grp.add_child(frame_bot)

# ── 2. PontoonRingBridge：16 段钢桁架浮箱 + 斩假石踏面 + 完整环形碰撞 ─────────────────

func _build_pontoon_ring_bridge() -> void:
	var iron := F04Mats.verdigris_iron()
	var stone := F04Mats.dry_bush_stone()
	var edge := F04Mats.light_granite_edge()
	var brass := F04Mats.polished_brass()

	var body := AnimatableBody3D.new()
	body.name = "PontoonRingBridge"
	body.sync_to_physics = true
	body.position = Vector3(SHAFT_CENTER_X, _current_y, SHAFT_CENTER_Z)

	var seg_ang := TAU / float(PONTOON_SEGMENTS)
	var radial_w := PONTOON_OUTER_R - PONTOON_INNER_R
	var mid_r := (PONTOON_INNER_R + PONTOON_OUTER_R) * 0.5
	var mid_chord := 2.0 * mid_r * tan(seg_ang * 0.5)
	var out_chord := 2.0 * PONTOON_OUTER_R * tan(seg_ang * 0.5)
	var in_chord := 2.0 * PONTOON_INNER_R * tan(seg_ang * 0.5)

	for i in range(PONTOON_SEGMENTS):
		var a := float(i) * seg_ang
		var seg := Node3D.new()
		seg.name = "PontoonSeg_%02d" % i
		seg.rotation.y = a
		body.add_child(seg)

		var y_jiggle := 0.0 if (i % 2 == 0) else -0.003

		# 钢桁架浮箱底构（厚 0.52m）
		var pontoon_box := _make_box("SteelPontoonBox", Vector3(radial_w - 0.14, 0.52, mid_chord - 0.08), iron)
		pontoon_box.position = Vector3(mid_r, -0.40, 0.0)
		seg.add_child(pontoon_box)

		# 放射状底面加强肋
		var rib := _make_box("TrussRib", Vector3(radial_w - 0.08, 0.22, 0.14), iron)
		rib.position = Vector3(mid_r, -0.72, 0.0)
		seg.add_child(rib)

		# 斩假石防滑踏面（顶面齐平 y=0.0）
		var deck := _make_box("BushStoneDeck", Vector3(radial_w - 0.34, 0.16, mid_chord - 0.06), stone)
		deck.position = Vector3(mid_r, -0.08 + y_jiggle, 0.0)
		seg.add_child(deck)

		# 内外高对比浅灰花岗岩压边（收短端头防共面闪烁）
		var out_lip := _make_box("OuterEdgeLip", Vector3(0.20, 0.18, out_chord - 0.10), edge)
		out_lip.position = Vector3(PONTOON_OUTER_R - 0.10, -0.06 + y_jiggle, 0.0)
		seg.add_child(out_lip)

		var in_lip := _make_box("InnerEdgeLip", Vector3(0.18, 0.18, in_chord - 0.08), edge)
		in_lip.position = Vector3(PONTOON_INNER_R + 0.09, -0.06 + y_jiggle, 0.0)
		seg.add_child(in_lip)

		# 逢 4 段配一枚黄铜系泊栓
		if i % 4 == 0:
			var bollard := _make_cyl("BrassBollard", 0.07, 0.24, brass)
			bollard.position = Vector3(PONTOON_OUTER_R - 0.22, 0.12, 0.0)
			seg.add_child(bollard)

		# 完整环形 BoxShape3D 碰撞体
		var col := CollisionShape3D.new()
		col.name = "Col_Pontoon_%02d" % i
		var shape := BoxShape3D.new()
		shape.size = Vector3(radial_w, 0.68, mid_chord + 0.08)
		col.shape = shape
		col.position = Vector3(cos(a) * mid_r, -0.34, -sin(a) * mid_r)
		col.rotation.y = a
		body.add_child(col)

	add_child(body)
	_pontoon_bridge = body

# ── 3. AnnularSluiceGate：横移 2.4m 环形进水闸门（AnimatableBody3D） ────────────────

func _build_annular_sluice_gate() -> void:
	var iron := F04Mats.verdigris_iron()
	var brass := F04Mats.polished_brass()
	var granite := F04Mats.wet_blue_granite()

	var body := AnimatableBody3D.new()
	body.name = "AnnularSluiceGate"
	body.sync_to_physics = true
	body.position = Vector3(_current_gate_x, GATE_Y, GATE_Z)

	# 铸铁加劲闸板主体
	var plate := _make_box("SluicePlate", Vector3(2.60, 3.20, 0.44), iron)
	body.add_child(plate)

	for ry in [-1.0, 0.0, 1.0]:
		var rib := _make_box("GateRib_%.1f" % ry, Vector3(2.68, 0.14, 0.56), granite)
		rib.position = Vector3(0.0, ry, 0.0)
		body.add_child(rib)

	# 黄铜传动齿条与顶部手轮
	var screw := _make_cyl("BrassDriveScrew", 0.07, 2.80, brass)
	screw.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	screw.position = Vector3(0.0, 1.72, 0.0)
	body.add_child(screw)

	var col := CollisionShape3D.new()
	col.name = "Col_SluiceGate"
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.64, 3.24, 0.52)
	col.shape = shape
	body.add_child(col)

	add_child(body)
	_sluice_gate = body

# ── 4. 刚性涡流液面网格（cast_shadow = OFF，随 4 档水位平滑升降） ───────────────────

func _build_vortex_water_surface() -> void:
	var water_mat := F04Mats.vortex_water()

	var grp := Node3D.new()
	grp.name = "VortexWaterSurface"
	grp.position = Vector3(SHAFT_CENTER_X, _current_y - 0.22, SHAFT_CENTER_Z)

	# 主消力池环形液面（无阴影）
	var outer_disk := _make_cyl("OuterVortexSheet", 4.10, 0.08, water_mat)
	grp.add_child(outer_disk)

	# 中心涡流漏斗阶梯环（纯刚性网格表现涡流下凹层次）
	var funnel_ring := MeshInstance3D.new()
	funnel_ring.name = "VortexSwirlCollar"
	var tm := TorusMesh.new()
	tm.inner_radius = 1.35
	tm.outer_radius = 2.15
	tm.rings = 24
	tm.ring_segments = 10
	funnel_ring.mesh = tm
	funnel_ring.material_override = water_mat
	funnel_ring.position = Vector3(0.0, -0.06, 0.0)
	funnel_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(funnel_ring)

	add_child(grp)
	_water_mesh = grp

# ── 5. 池底防沉 / 漩涡推力 Area3D（SafetyPocket_Vortex） ────────────────────────────

func _build_safety_pocket_vortex() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_Vortex"
	area.position = Vector3(SHAFT_CENTER_X, -1.70, SHAFT_CENTER_Z)
	area.monitoring = true
	area.monitorable = false

	var col := CollisionShape3D.new()
	col.name = "VortexCoreZone"
	var shape := CylinderShape3D.new()
	shape.radius = 3.90
	shape.height = 4.40
	col.shape = shape
	area.add_child(col)

	area.body_entered.connect(_on_safety_vortex_body_entered)
	add_child(area)
	_safety_area = area

func _on_safety_vortex_body_entered(body: Node3D) -> void:
	if body == null or body == _pontoon_bridge or body == _sluice_gate:
		return
	safety_pocket_entered.emit(body)

# ── 几何辅助（关闭多余阴影） ──────────────────────────────────────────────────────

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
	cm.radial_segments = 24
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
