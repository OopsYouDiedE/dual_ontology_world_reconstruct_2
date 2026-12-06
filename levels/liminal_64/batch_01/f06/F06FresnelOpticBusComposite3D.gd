@tool
class_name F06FresnelOpticBusComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F06 · 离岸礁石灯塔内外双螺旋 (S08-06) — R=2.2m 多环阶梯状菲涅尔透镜、
## 遮光铁罩、双螺旋伸缩连桥、潮汐水闸与全区主光学脉冲四态状态机复合体。
## Local origin (0, 0, 0) maps to F06 footprint [0..16] x [-4..32] x [0..16].

const F06Mats := preload("res://levels/liminal_64/batch_01/f06/F06Materials.gd")

signal optic_phase_changed(phase: String, quadrant_idx: int, shutter_closed_state: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum OpticPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const QUADRANT_PULSES: Array[String] = ["OPT_N", "OPT_E", "OPT_S", "OPT_W"]
const QUADRANT_TARGETS: Array[String] = ["F03", "F08", "F07", "F01"]

const TOWER_CENTER_X: float = 8.00
const TOWER_CENTER_Z: float = 8.00
const LENS_Y: float = 26.00
const LENS_RADIUS: float = 1.85 # 透镜与碰撞圆柱须停在内螺旋石梯内缘 r = 1.9m 之内，真人才能沿梯走过灯室下方

const BRIDGE_Y: float = 16.00
const BRIDGE_RETRACT_X: float = 8.80 # 缩回：桥面止于 r < 1.9m（内螺旋内缘之内），E4 内外梯断开
const BRIDGE_EXTEND_X: float = 12.40 # 伸出：桥面 r = 3.3..5.5m，内缘贴内螺旋外缘、外端搭上外螺旋；伸缩 3.5m / 1.5s

const SLUICE_X: float = 2.40
const SLUICE_CLOSED_Y: float = -2.20
const SLUICE_OPEN_Y: float = 0.80

const TELEGRAPH_DURATION_S: float = 0.45
const STEP_DURATION_S: float = 1.50
const DWELL_DURATION_S: float = 2.00

@export_group("Variant State")
@export_enum("A_Canonical", "B_ShutterTideW3", "C_FogHornLock") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					quadrant_index = 1
					shutter_closed = true
					foghorn_locked = false
				elif variant_mode == 2:
					quadrant_index = 2
					shutter_closed = false
					foghorn_locked = true
				else:
					quadrant_index = 0
					shutter_closed = false
					foghorn_locked = false
				mesh_changed()

@export_range(0, 3) var quadrant_index: int = 0:
	set(v):
		var clamped := posmod(v, 4)
		if quadrant_index != clamped:
			quadrant_index = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var shutter_closed: bool = false:
	set(v):
		if shutter_closed != v:
			shutter_closed = v
			if Engine.is_editor_hint():
				mesh_changed()

@export var foghorn_locked: bool = false:
	set(v):
		if foghorn_locked != v:
			foghorn_locked = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var optic_phase: int = OpticPhase.LOCKED
var _foghorn_lock_cycles: int = 0
var _phase_timer: float = 0.0
var _pending_quadrant: int = 0
var _emit_quadrant_on_finish: bool = false

var _start_angle: float = 0.0
var _end_angle: float = 0.0
var _current_angle: float = 0.0
var _start_bridge_x: float = BRIDGE_EXTEND_X
var _end_bridge_x: float = BRIDGE_EXTEND_X
var _current_bridge_x: float = BRIDGE_EXTEND_X
var _start_sluice_y: float = SLUICE_CLOSED_Y
var _end_sluice_y: float = SLUICE_CLOSED_Y
var _current_sluice_y: float = SLUICE_CLOSED_Y
var _start_shutter_t: float = 0.0
var _end_shutter_t: float = 0.0
var _current_shutter_t: float = 0.0

var _lens_body: AnimatableBody3D = null
var _shutter_hood: Node3D = null
var _bridge_body: AnimatableBody3D = null
var _sluice_body: AnimatableBody3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("FresnelLensBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_pending_quadrant = posmod(quadrant_index, 4)
	_current_angle = -float(_pending_quadrant) * (PI * 0.5)
	_current_shutter_t = 1.0 if shutter_closed else 0.0
	_current_bridge_x = BRIDGE_RETRACT_X if shutter_closed else BRIDGE_EXTEND_X
	_current_sluice_y = SLUICE_OPEN_Y if shutter_closed else SLUICE_CLOSED_Y
	_foghorn_lock_cycles = 2 if foghorn_locked else 0

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, quadrant_index, shutter_closed, foghorn_locked]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(1.5, 0.0, 1.5)),
		to_plan(Vector3(14.5, 0.0, 1.5)),
		to_plan(Vector3(14.5, 0.0, 14.5)),
		to_plan(Vector3(1.5, 0.0, 14.5)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_lens_body = null
	_shutter_hood = null
	_bridge_body = null
	_sluice_body = null
	_safety_area = null

	_sync_state_from_exports()
	_build_lantern_pedestal_and_guides()
	_build_fresnel_lens_body()
	_build_inter_helix_bridge()
	_build_tidal_sluice_gate()
	_build_safety_pocket_tide()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_lens_body = get_node_or_null("FresnelLensBody") as AnimatableBody3D
	_bridge_body = get_node_or_null("InterHelixBridgeBody") as AnimatableBody3D
	_sluice_body = get_node_or_null("TidalSluiceGateBody") as AnimatableBody3D
	if _lens_body != null:
		_lens_body.sync_to_physics = true
		_shutter_hood = _lens_body.get_node_or_null("ShutterHood") as Node3D
	if _bridge_body != null:
		_bridge_body.sync_to_physics = true
	if _sluice_body != null:
		_sluice_body.sync_to_physics = true
	_safety_area = get_node_or_null("SafetyPocket_Tide") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_tide_body_entered):
		_safety_area.body_entered.connect(_on_safety_tide_body_entered)

# ── 公开总线触发接口 ──────────────────────────────────────────────────────────────

## 1. ClockPulse 驱动：CLK_4 驱动菲涅尔透镜步进 90°（若未被雾笛锁定），按象限发射 OPT_N/E/S/W
func apply_clock_pulse(pulse: String) -> void:
	if pulse != "CLK_4":
		return
	if foghorn_locked:
		if _foghorn_lock_cycles > 0:
			_foghorn_lock_cycles -= 1
			if _foghorn_lock_cycles == 0:
				foghorn_locked = false
				optic_phase_changed.emit(PHASE_NAMES[optic_phase], quadrant_index, shutter_closed)
		return
	if optic_phase != OpticPhase.LOCKED:
		return

	_pending_quadrant = posmod(quadrant_index + 1, 4)
	_emit_quadrant_on_finish = true
	_start_angle = _current_angle
	_end_angle = _current_angle - (PI * 0.5)
	_start_bridge_x = _current_bridge_x
	_end_bridge_x = _current_bridge_x
	_start_sluice_y = _current_sluice_y
	_end_sluice_y = _current_sluice_y
	_start_shutter_t = _current_shutter_t
	_end_shutter_t = _current_shutter_t
	_phase_timer = 0.0
	_set_phase(OpticPhase.TELEGRAPH)

## 2. OpticPulse 驱动：OPT_ST 合拢遮光罩切内外梯权限，并开启潮汐闸向 F04 发射 WaterBus W3
func apply_optic_pulse(pulse: String) -> void:
	if pulse != "OPT_ST":
		return
	shutter_closed = true
	_emit_quadrant_on_finish = false
	_pending_quadrant = quadrant_index
	_start_angle = _current_angle
	_end_angle = _current_angle
	_start_shutter_t = _current_shutter_t
	_end_shutter_t = 1.0
	_start_bridge_x = _current_bridge_x
	_end_bridge_x = BRIDGE_RETRACT_X
	_start_sluice_y = _current_sluice_y
	_end_sluice_y = SLUICE_OPEN_Y
	_phase_timer = 0.0
	_set_phase(OpticPhase.TELEGRAPH)
	bus_output_emitted.emit("WaterBus", "W3", "F04")

## 3. PressureBus 驱动：P2 气笛强锁当前象限 2 个周期；P0 解锁
func apply_pressure_bus(tier: int) -> void:
	if tier >= 2:
		foghorn_locked = true
		_foghorn_lock_cycles = 2
		optic_phase_changed.emit(PHASE_NAMES[optic_phase], quadrant_index, shutter_closed)
	elif tier <= 0:
		foghorn_locked = false
		_foghorn_lock_cycles = 0
		optic_phase_changed.emit(PHASE_NAMES[optic_phase], quadrant_index, shutter_closed)

func _set_phase(new_phase: int) -> void:
	optic_phase = new_phase
	optic_phase_changed.emit(PHASE_NAMES[optic_phase], quadrant_index, shutter_closed)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	match optic_phase:
		OpticPhase.LOCKED:
			pass
		OpticPhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(OpticPhase.STEP_TRANSIT)
		OpticPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_current_angle = lerpf(_start_angle, _end_angle, s)
			_current_shutter_t = lerpf(_start_shutter_t, _end_shutter_t, s)
			_current_bridge_x = lerpf(_start_bridge_x, _end_bridge_x, s)
			_current_sluice_y = lerpf(_start_sluice_y, _end_sluice_y, s)
			_apply_transforms()
			if u >= 1.0:
				quadrant_index = _pending_quadrant
				_current_angle = -float(quadrant_index) * (PI * 0.5)
				_current_shutter_t = _end_shutter_t
				_current_bridge_x = _end_bridge_x
				_current_sluice_y = _end_sluice_y
				_apply_transforms()
				if _emit_quadrant_on_finish:
					_emit_quadrant_on_finish = false
					bus_output_emitted.emit("OpticPulse", QUADRANT_PULSES[quadrant_index], QUADRANT_TARGETS[quadrant_index])
				_phase_timer = 0.0
				_set_phase(OpticPhase.DWELL_LOCK)
		OpticPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(OpticPhase.LOCKED)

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
	if _lens_body != null:
		_lens_body.position = Vector3(TOWER_CENTER_X, LENS_Y, TOWER_CENTER_Z)
		_lens_body.rotation = Vector3(0.0, _current_angle, 0.0)
	if _shutter_hood != null:
		# 遮光铁罩在打开时升至顶部 y=+2.05m，合拢时罩住透镜 y=0.0m
		_shutter_hood.position.y = lerpf(2.05, 0.0, _current_shutter_t)
	if _bridge_body != null:
		_bridge_body.position = Vector3(_current_bridge_x, BRIDGE_Y, TOWER_CENTER_Z)
	if _sluice_body != null:
		_sluice_body.position = Vector3(SLUICE_X, _current_sluice_y, TOWER_CENTER_Z)

# ── 1. 灯室水银浮槽基座与导轨固定件 ──────────────────────────────────────────────

func _build_lantern_pedestal_and_guides() -> void:
	var iron := F06Mats.salt_cast_iron()
	var brass := F06Mats.brass_lens_gear()
	var porcelain := F06Mats.porcelain_lantern()

	var grp := Node3D.new()
	grp.name = "LanternFixedHardware"
	add_child(grp)

	# 水银浮槽铸铁基座 + 底部驱动齿轮环
	var pedestal := _make_cyl("MercuryTroughBase", 1.95, 1.40, iron)
	pedestal.position = Vector3(TOWER_CENTER_X, LENS_Y - 1.95, TOWER_CENTER_Z)
	grp.add_child(pedestal)

	var ring_gear := _make_cyl("BaseDriveGear", 1.88, 0.24, brass)
	ring_gear.position = Vector3(TOWER_CENTER_X, LENS_Y - 1.18, TOWER_CENTER_Z)
	grp.add_child(ring_gear)

	# N/E/S/W 四向白瓷象限标牌
	var dirs: Array[Vector3] = [
		Vector3(0.0, 0.0, -3.2),
		Vector3(3.2, 0.0, 0.0),
		Vector3(0.0, 0.0, 3.2),
		Vector3(-3.2, 0.0, 0.0),
	]
	for i in range(4):
		var marker := _make_box("QuadrantMarker_%d" % i, Vector3(0.45, 0.24, 0.06), porcelain)
		marker.position = Vector3(TOWER_CENTER_X, LENS_Y - 1.60, TOWER_CENTER_Z) + dirs[i]
		marker.rotation.y = -float(i) * (PI * 0.5)
		grp.add_child(marker)

	# 底层潮汐水闸固定导向槽
	for z_off in [-1.35, 1.35]:
		var guide := _make_box("SluiceGuide_%.2f" % z_off, Vector3(0.45, 6.2, 0.22), iron)
		guide.position = Vector3(SLUICE_X, -0.7, TOWER_CENTER_Z + z_off)
		grp.add_child(guide)

# ── 2. FresnelLensBody：R=2.2m 多环阶梯状菲涅尔透镜 + 遮光铁罩（AnimatableBody3D） ─

func _build_fresnel_lens_body() -> void:
	var glass := F06Mats.fresnel_glass()
	var brass := F06Mats.brass_lens_gear()
	var iron := F06Mats.salt_cast_iron()

	var body := AnimatableBody3D.new()
	body.name = "FresnelLensBody"
	body.sync_to_physics = true
	body.position = Vector3(TOWER_CENTER_X, LENS_Y, TOWER_CENTER_Z)

	# 多环阶梯状菲涅尔玻璃透镜（5 层同心折反射环，全部 cast_shadow = OFF）
	var ring_heights: Array[float] = [-0.90, -0.45, 0.0, 0.45, 0.90]
	var ring_radii: Array[float] = [1.55, 1.72, LENS_RADIUS, 1.72, 1.55]
	for i in range(ring_heights.size()):
		var ring := MeshInstance3D.new()
		ring.name = "FresnelGlassRing_%d" % i
		var tm := TorusMesh.new()
		tm.inner_radius = ring_radii[i] - 0.14
		tm.outer_radius = ring_radii[i]
		tm.rings = 28
		tm.ring_segments = 10
		ring.mesh = tm
		ring.material_override = glass
		ring.position = Vector3(0.0, ring_heights[i], 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(ring)

	# 4 枚主光束牛眼聚光镜（N/E/S/W）
	for q in range(4):
		var a := float(q) * (PI * 0.5)
		var bullseye := _make_cyl("BullseyeLens_%d" % q, 0.55, 0.16, glass)
		bullseye.rotation = Vector3(PI * 0.5, a, 0.0)
		bullseye.position = Vector3(sin(a) * LENS_RADIUS, 0.0, -cos(a) * LENS_RADIUS)
		body.add_child(bullseye)

	# 黄铜棱镜骨架（8 根竖向黄铜肋 + 上下黄铜箍环 + 中心灯芯座）
	for i in range(8):
		var a := float(i) * (TAU / 8.0)
		var rib := _make_box("BrassRib_%d" % i, Vector3(0.10, 2.25, 0.14), brass)
		rib.position = Vector3(cos(a) * (LENS_RADIUS - 0.06), 0.0, sin(a) * (LENS_RADIUS - 0.06))
		rib.rotation.y = -a
		body.add_child(rib)

	for ry in [-1.05, 1.05]:
		var hoop := _make_cyl("BrassHoop_%.2f" % ry, LENS_RADIUS, 0.14, brass)
		hoop.position = Vector3(0.0, ry, 0.0)
		body.add_child(hoop)

	var burner := _make_cyl("CentralLampBurner", 0.32, 0.90, brass)
	body.add_child(burner)

	# 可合拢遮光铁罩（ShutterHood，合拢时降下包覆透镜）
	var hood := Node3D.new()
	hood.name = "ShutterHood"
	hood.position = Vector3(0.0, 2.05, 0.0)
	for i in range(4):
		var a := float(i) * (PI * 0.5)
		var leaf := _make_box("ShutterLeaf_%d" % i, Vector3(2.45, 2.00, 0.12), iron)
		leaf.position = Vector3(sin(a) * (LENS_RADIUS + 0.16), 0.0, -cos(a) * (LENS_RADIUS + 0.16))
		leaf.rotation.y = a
		hood.add_child(leaf)
	var cap := _make_cyl("ShutterCrown", LENS_RADIUS + 0.22, 0.16, iron)
	cap.position = Vector3(0.0, 1.04, 0.0)
	hood.add_child(cap)
	body.add_child(hood)
	_shutter_hood = hood

	var col := CollisionShape3D.new()
	col.name = "Col_FresnelLens"
	var shape := CylinderShape3D.new()
	shape.radius = LENS_RADIUS - 0.15 # 碰撞略小于玻璃环：留出与内螺旋内缘 r = 1.9m 之间 0.3m 的净空
	shape.height = 2.40
	col.shape = shape
	body.add_child(col)

	add_child(body)
	_lens_body = body

# ── 3. InterHelixBridgeBody：双螺旋伸缩连桥（伸缩 2.5m / 1.5s，AnimatableBody3D） ───

func _build_inter_helix_bridge() -> void:
	var iron := F06Mats.salt_cast_iron()
	var step := F06Mats.wet_granite_step()
	var sill := F06Mats.salt_limestone_sill()

	var body := AnimatableBody3D.new()
	body.name = "InterHelixBridgeBody"
	body.sync_to_physics = true
	body.position = Vector3(_current_bridge_x, BRIDGE_Y, TOWER_CENTER_Z)

	var girder := _make_box("BridgeSteelGirder", Vector3(2.16, 0.28, 1.64), iron)
	girder.position = Vector3(0.0, -0.22, 0.0)
	body.add_child(girder)

	var deck := _make_box("BridgeGraniteDeck", Vector3(2.20, 0.12, 1.80), step)
	deck.position = Vector3(0.0, -0.06, 0.0)
	body.add_child(deck)

	for z_sign in [-1.0, 1.0]:
		var edge := _make_box("BridgeSillEdge_%d" % int(z_sign), Vector3(2.20, 0.05, 0.14), sill)
		edge.position = Vector3(0.0, 0.01, z_sign * 0.84)
		body.add_child(edge)

	var col := CollisionShape3D.new()
	col.name = "Col_InterHelixBridge"
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.24, 0.40, 1.84)
	col.shape = shape
	col.position = Vector3(0.0, -0.20, 0.0)
	body.add_child(col)

	add_child(body)
	_bridge_body = body

# ── 4. TidalSluiceGateBody：底层潮汐水闸（AnimatableBody3D） ───────────────────────

func _build_tidal_sluice_gate() -> void:
	var iron := F06Mats.salt_cast_iron()
	var brass := F06Mats.brass_lens_gear()

	var body := AnimatableBody3D.new()
	body.name = "TidalSluiceGateBody"
	body.sync_to_physics = true
	body.position = Vector3(SLUICE_X, _current_sluice_y, TOWER_CENTER_Z)

	var leaf := _make_box("TidalGateLeaf", Vector3(0.36, 3.20, 2.50), iron)
	body.add_child(leaf)

	var screw := _make_cyl("TidalGateScrew", 0.065, 3.60, brass)
	screw.position = Vector3(0.0, 1.80, 0.0)
	body.add_child(screw)

	var col := CollisionShape3D.new()
	col.name = "Col_TidalGate"
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.42, 3.24, 2.54)
	col.shape = shape
	body.add_child(col)

	add_child(body)
	_sluice_body = body

# ── 5. 底层潮汐防坠 / 回流 Area3D（SafetyPocket_Tide） ────────────────────────────

func _build_safety_pocket_tide() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_Tide"
	area.position = Vector3(TOWER_CENTER_X, -3.40, TOWER_CENTER_Z)
	area.monitoring = true
	area.monitorable = false

	var col := CollisionShape3D.new()
	col.name = "TidalBreakwaterZone"
	var shape := CylinderShape3D.new()
	shape.radius = 7.60
	shape.height = 1.60
	col.shape = shape
	area.add_child(col)

	area.body_entered.connect(_on_safety_tide_body_entered)
	add_child(area)
	_safety_area = area

func _on_safety_tide_body_entered(body: Node3D) -> void:
	if body == null or body == _lens_body or body == _bridge_body or body == _sluice_body:
		return
	safety_pocket_entered.emit(body)

# ── 几何辅助（全关多余阴影） ──────────────────────────────────────────────────────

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
	cm.radial_segments = 20
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
