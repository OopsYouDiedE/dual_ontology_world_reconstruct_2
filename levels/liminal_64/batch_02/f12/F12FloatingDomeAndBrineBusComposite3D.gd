@tool
class_name F12FloatingDomeAndBrineBusComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F12 · 尼斯天文台浮式旋转穹顶 (S10-06，28×28×24m) — 直径 24m 埃菲尔双壳浮式钢穹顶、
## E2 旋转裙部走道、3.2m 滑动天窗缝、W3 外环浮式登顶桥、盐水浮槽液面与四总线状态机复合体。
## Local origin (0, 0, 0) maps to F12 footprint [0..28] x [-4..24] x [0..28], center at (14, 0, 14).

const F12Mats := preload("res://levels/liminal_64/batch_02/f12/F12Materials.gd")

signal dome_phase_changed(phase: String, azimuth_idx: int, floated: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum DomePhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const BRINE_LEVELS_Y: Array[float] = [4.20, 5.20, 6.40, 7.20] # W0..W3

const HALL_CENTER_X: float = 14.00
const HALL_CENTER_Z: float = 14.00
const DOME_RADIUS: float = 12.00
const DOME_FLOAT_Y: float = 8.40
const DOME_GROUNDED_Y: float = 7.80
const AZIMUTH_STEP_RAD: float = TAU / 8.0 # 45 deg per slot A0..A7

const OUTER_BRIDGE_LOW_Y: float = 7.40
const OUTER_BRIDGE_HIGH_Y: float = 12.00 # E3 外环登顶桥 (W3)

const TELEGRAPH_DURATION_S: float = 0.55
const STEP_DURATION_S: float = 2.00
const DWELL_DURATION_S: float = 2.60

@export_group("Variant State")
@export_enum("A_Canonical", "B_BrineFloatOpticAlign", "C_DrySumpSaltRime") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					azimuth_slot = 1
					water_tier = 3
					optic_locked_a1 = true
				elif variant_mode == 2:
					azimuth_slot = 0
					water_tier = 0
					optic_locked_a1 = false
				else:
					azimuth_slot = 0
					water_tier = 2
					optic_locked_a1 = false
				mesh_changed()

@export_range(0, 7) var azimuth_slot: int = 0:
	set(v):
		var clamped := posmod(v, 8)
		if azimuth_slot != clamped:
			azimuth_slot = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export_range(0, 3) var water_tier: int = 2:
	set(v):
		var clamped := clampi(v, 0, 3)
		if water_tier != clamped:
			water_tier = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var optic_locked_a1: bool = false:
	set(v):
		if optic_locked_a1 != v:
			optic_locked_a1 = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var dome_phase: int = DomePhase.LOCKED
var _phase_timer: float = 0.0
var _target_azimuth: int = 0
var _emit_optic_align_on_finish: bool = false
var _emit_clock_azimuth_on_finish: bool = false

var _start_angle: float = 0.0
var _end_angle: float = 0.0
var _current_angle: float = 0.0
var _current_dome_y: float = DOME_FLOAT_Y
var _target_dome_y: float = DOME_FLOAT_Y
var _current_bridge_y: float = OUTER_BRIDGE_LOW_Y
var _target_bridge_y: float = OUTER_BRIDGE_LOW_Y
var _current_brine_y: float = 6.40
var _target_brine_y: float = 6.40

var _dome_body: AnimatableBody3D = null
var _outer_bridge: AnimatableBody3D = null
var _brine_surface: MeshInstance3D = null
var _salt_crust_ring: MeshInstance3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("FloatingSteelDomeBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_target_azimuth = posmod(azimuth_slot, 8)
	_current_angle = -float(_target_azimuth) * AZIMUTH_STEP_RAD
	var floated := (water_tier >= 2)
	_current_dome_y = DOME_FLOAT_Y if floated else DOME_GROUNDED_Y
	_target_dome_y = _current_dome_y
	_current_bridge_y = OUTER_BRIDGE_HIGH_Y if (water_tier >= 3) else OUTER_BRIDGE_LOW_Y
	_target_bridge_y = _current_bridge_y
	_current_brine_y = BRINE_LEVELS_Y[clampi(water_tier, 0, 3)]
	_target_brine_y = _current_brine_y

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, azimuth_slot, water_tier, optic_locked_a1]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(1.5, 0.0, 1.5)),
		to_plan(Vector3(26.5, 0.0, 1.5)),
		to_plan(Vector3(26.5, 0.0, 26.5)),
		to_plan(Vector3(1.5, 0.0, 26.5)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_dome_body = null
	_outer_bridge = null
	_brine_surface = null
	_salt_crust_ring = null
	_safety_area = null

	_sync_state_from_exports()
	_build_azimuth_markers_and_trough()
	_build_floating_steel_dome()
	_build_outer_floating_bridge()
	_build_brine_water_surface()
	_build_safety_pocket_brine_trough()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_dome_body = get_node_or_null("FloatingSteelDomeBody") as AnimatableBody3D
	_outer_bridge = get_node_or_null("OuterFloatingBridgeBody") as AnimatableBody3D
	if _dome_body != null:
		_dome_body.sync_to_physics = true
	if _outer_bridge != null:
		_outer_bridge.sync_to_physics = true
	_brine_surface = get_node_or_null("BrineWaterSurface") as MeshInstance3D
	_salt_crust_ring = get_node_or_null("DrySumpSaltRimeRing") as MeshInstance3D
	_safety_area = get_node_or_null("SafetyPocket_BrineTrough") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_brine_body_entered):
		_safety_area.body_entered.connect(_on_safety_brine_body_entered)

# ── 四总线公开触发接口 ────────────────────────────────────────────────────────────

## 1. WaterBus 驱动：W0/W1 坐底锁死并发射 OPT_0->F09；W2 托浮解锁；W3 升起 E3 外环浮式登顶桥
func apply_water_bus(tier: int) -> void:
	water_tier = clampi(tier, 0, 3)
	var floated := (water_tier >= 2)
	_target_dome_y = DOME_FLOAT_Y if floated else DOME_GROUNDED_Y
	_target_bridge_y = OUTER_BRIDGE_HIGH_Y if (water_tier >= 3) else OUTER_BRIDGE_LOW_Y
	_target_brine_y = BRINE_LEVELS_Y[water_tier]
	if not floated:
		_emit_optic_align_on_finish = false
		_emit_clock_azimuth_on_finish = false
		_phase_timer = 0.0
		_set_phase(DomePhase.LOCKED)
		bus_output_emitted.emit("OpticPulse", "OPT_0", "F09")
	else:
		dome_phase_changed.emit(PHASE_NAMES[dome_phase], azimuth_slot, floated)

## 2. ClockPulse 驱动：CLK_4 且托浮 (water_tier >= 2) 且未光电锁死且 LOCKED 时步进 45°
func apply_clock_pulse(pulse: String) -> void:
	if pulse != "CLK_4":
		return
	if water_tier < 2 or optic_locked_a1:
		return
	if dome_phase != DomePhase.LOCKED:
		return
	var next_slot := posmod(azimuth_slot + 1, 8)
	_begin_azimuth_transition(next_slot, true, false)

## 3. OpticPulse 驱动：托浮时收到有效 OpticPulse 自动校准并锁死 A1 (45°)，到位发射 OPT_N->F09 & P2->F11
func apply_optic_pulse(pulse: String) -> void:
	if pulse.is_empty() or water_tier < 2:
		return
	optic_locked_a1 = true
	if azimuth_slot == 1 and dome_phase == DomePhase.LOCKED:
		dome_phase_changed.emit(PHASE_NAMES[dome_phase], azimuth_slot, true)
		bus_output_emitted.emit("OpticPulse", "OPT_N", "F09")
		bus_output_emitted.emit("PressureBus", "P2", "F11")
		return
	_begin_azimuth_transition(1, false, true)

func _begin_azimuth_transition(desired_slot: int, from_clock: bool, from_optic_align: bool) -> void:
	_target_azimuth = posmod(desired_slot, 8)
	_emit_clock_azimuth_on_finish = from_clock
	_emit_optic_align_on_finish = from_optic_align
	_start_angle = _current_angle
	_end_angle = -float(_target_azimuth) * AZIMUTH_STEP_RAD
	# 取最短旋转角差，避免大跨度回绕
	var diff := fposmod(_end_angle - _start_angle + PI, TAU) - PI
	_end_angle = _start_angle + diff
	_phase_timer = 0.0
	_set_phase(DomePhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	dome_phase = new_phase
	dome_phase_changed.emit(PHASE_NAMES[dome_phase], azimuth_slot, water_tier >= 2)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	var vertical_moved := false
	if not is_equal_approx(_current_dome_y, _target_dome_y):
		_current_dome_y = move_toward(_current_dome_y, _target_dome_y, 1.2 * delta)
		vertical_moved = true
	if not is_equal_approx(_current_bridge_y, _target_bridge_y):
		_current_bridge_y = move_toward(_current_bridge_y, _target_bridge_y, 2.2 * delta)
		vertical_moved = true
	if not is_equal_approx(_current_brine_y, _target_brine_y):
		_current_brine_y = move_toward(_current_brine_y, _target_brine_y, 1.6 * delta)
		vertical_moved = true
	if vertical_moved:
		_apply_transforms()

	if water_tier < 2:
		return

	match dome_phase:
		DomePhase.LOCKED:
			pass
		DomePhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(DomePhase.STEP_TRANSIT)
		DomePhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_current_angle = lerpf(_start_angle, _end_angle, s)
			_apply_transforms()
			if u >= 1.0:
				azimuth_slot = _target_azimuth
				_current_angle = -float(azimuth_slot) * AZIMUTH_STEP_RAD
				_apply_transforms()
				if _emit_optic_align_on_finish:
					_emit_optic_align_on_finish = false
					bus_output_emitted.emit("OpticPulse", "OPT_N", "F09")
					bus_output_emitted.emit("PressureBus", "P2", "F11")
				elif _emit_clock_azimuth_on_finish:
					_emit_clock_azimuth_on_finish = false
					if azimuth_slot == 1:
						bus_output_emitted.emit("OpticPulse", "OPT_N", "F09")
					elif azimuth_slot == 5:
						bus_output_emitted.emit("OpticPulse", "OPT_E", "F14")
				_phase_timer = 0.0
				_set_phase(DomePhase.DWELL_LOCK)
		DomePhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(DomePhase.LOCKED)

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
	if _dome_body == null:
		_rebind_existing_nodes()
	if _dome_body != null:
		_dome_body.position = Vector3(HALL_CENTER_X, _current_dome_y, HALL_CENTER_Z)
		_dome_body.rotation = Vector3(0.0, _current_angle, 0.0)
	if _outer_bridge != null:
		_outer_bridge.position = Vector3(HALL_CENTER_X, _current_bridge_y, 2.20)
	if _brine_surface != null:
		_brine_surface.position = Vector3(HALL_CENTER_X, _current_brine_y, HALL_CENTER_Z)
	if _salt_crust_ring != null:
		_salt_crust_ring.visible = (variant_mode == 2 or water_tier <= 1)

# ── 1. 方位角白瓷刻度标牌与盐水浮槽内壁 ────────────────────────────────────────────

func _build_azimuth_markers_and_trough() -> void:
	var porcelain := F12Mats.porcelain_azimuth()
	var salt := F12Mats.salt_rime_crust()

	var grp := Node3D.new()
	grp.name = "AzimuthDialMarkers"
	add_child(grp)

	for i in range(8):
		var a := float(i) * AZIMUTH_STEP_RAD
		var plaque := _make_box("AzimuthPlaque_A%d" % i, Vector3(0.55, 0.28, 0.06), porcelain)
		plaque.position = Vector3(HALL_CENTER_X + sin(a) * 12.6, 8.6, HALL_CENTER_Z - cos(a) * 12.6)
		plaque.rotation.y = -a
		grp.add_child(plaque)

	# 变体 C / 低水位盐霜结晶环
	var salt_ring := MeshInstance3D.new()
	salt_ring.name = "DrySumpSaltRimeRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 10.6
	tm.outer_radius = 12.2
	tm.rings = 32
	tm.ring_segments = 10
	salt_ring.mesh = tm
	salt_ring.material_override = salt
	salt_ring.position = Vector3(HALL_CENTER_X, 5.4, HALL_CENTER_Z)
	salt_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	salt_ring.visible = (variant_mode == 2 or water_tier <= 1)
	add_child(salt_ring)
	_salt_crust_ring = salt_ring

# ── 2. FloatingSteelDomeBody：直径 24m 埃菲尔双壳浮式旋转钢穹顶 + E2 裙部走道 ───────

func _build_floating_steel_dome() -> void:
	var steel := F12Mats.dark_steel_blue_dome()
	var basalt := F12Mats.basalt_floor()
	var coping := F12Mats.pale_granite_coping()
	var brass := F12Mats.brass_equatorial()
	var red_line := F12Mats.red_float_line()
	var beam_glow := F12Mats.starlight_beam_glow()

	var body := AnimatableBody3D.new()
	body.name = "FloatingSteelDomeBody"
	body.sync_to_physics = true
	body.position = Vector3(HALL_CENTER_X, _current_dome_y, HALL_CENTER_Z)

	# 1) 底部环形钢浮箱（r=10.6..12.0m, y=-1.6..0.0m）+ 红色吃水标线
	var float_tank := MeshInstance3D.new()
	float_tank.name = "AnnularFloatPontoon"
	var tm_tank := TorusMesh.new()
	tm_tank.inner_radius = 10.6
	tm_tank.outer_radius = DOME_RADIUS
	tm_tank.rings = 32
	tm_tank.ring_segments = 12
	float_tank.mesh = tm_tank
	float_tank.material_override = steel
	float_tank.position = Vector3(0.0, -0.80, 0.0)
	float_tank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(float_tank)

	var float_line := MeshInstance3D.new()
	float_line.name = "RedWaterlineBand"
	var tm_red := TorusMesh.new()
	tm_red.inner_radius = DOME_RADIUS - 0.05
	tm_red.outer_radius = DOME_RADIUS + 0.08
	tm_red.rings = 32
	tm_red.ring_segments = 8
	float_line.mesh = tm_red
	float_line.material_override = red_line
	float_line.position = Vector3(0.0, -0.60, 0.0)
	float_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(float_line)

	# 2) E2 旋转裙部随动走道（16 段可站玄武岩踏面 + 高对比浅灰花岗岩压边 + 16 块环形碰撞体）
	var segs := 16
	var seg_ang := TAU / float(segs)
	var r_in := 9.00
	var r_out := 10.80
	var mid_r := (r_in + r_out) * 0.5
	var radial_w := r_out - r_in
	var mid_chord := 2.0 * mid_r * tan(seg_ang * 0.5)

	for i in range(segs):
		var a := float(i) * seg_ang
		var seg := Node3D.new()
		seg.name = "SkirtWalkSeg_%02d" % i
		seg.rotation.y = a
		body.add_child(seg)

		var y_jiggle := 0.0 if (i % 2 == 0) else -0.003
		var deck := _make_box("SkirtBasaltDeck", Vector3(radial_w, 0.22, mid_chord - 0.06), basalt)
		deck.position = Vector3(mid_r, -0.11 + y_jiggle, 0.0)
		seg.add_child(deck)

		var lip := _make_box("SkirtCopingLip", Vector3(0.24, 0.06, mid_chord - 0.10), coping)
		lip.position = Vector3(r_in + 0.12, 0.01 + y_jiggle, 0.0)
		seg.add_child(lip)

		# 埃菲尔双壳钢穹顶 16 根放射弧肋（北向 i==0 留出 3.2m 观察天窗缝！）
		if i != 0:
			for step_idx in range(4):
				var elev_a := float(step_idx) * 0.36 + 0.18
				var rr := cos(elev_a) * (DOME_RADIUS - 0.25)
				var ry := sin(elev_a) * (DOME_RADIUS - 0.25)
				var rib := _make_box("DomeShellRib_%d" % step_idx, Vector3(0.32, 3.2, mid_chord * 0.85), steel)
				rib.position = Vector3(rr, ry, 0.0)
				rib.rotation.z = elev_a
				seg.add_child(rib)

		var col := CollisionShape3D.new()
		col.name = "Col_SkirtWalk_%02d" % i
		var shape := BoxShape3D.new()
		shape.size = Vector3(radial_w, 0.30, mid_chord + 0.08)
		col.shape = shape
		col.position = Vector3(cos(a) * mid_r, -0.15, -sin(a) * mid_r)
		col.rotation.y = a
		body.add_child(col)

	# 3) 3.2m 滑动天窗观察缝双侧黄铜导轨 + 实体星月光柱（沿 -Z 方位斜射入厅）
	for x_slit in [-1.65, 1.65]:
		var slit_rail := _make_box("SlitBrassRail_%.2f" % x_slit, Vector3(0.22, 0.35, 11.5), brass)
		slit_rail.position = Vector3(x_slit, 9.2, -5.8)
		slit_rail.rotation_degrees = Vector3(36.0, 0.0, 0.0)
		body.add_child(slit_rail)

	var star_beam := _make_box("StarlightSlitBeam", Vector3(2.8, 13.5, 1.2), beam_glow)
	star_beam.position = Vector3(0.0, 4.8, -4.6)
	star_beam.rotation_degrees = Vector3(34.0, 0.0, 0.0)
	body.add_child(star_beam)

	add_child(body)
	_dome_body = body

# ── 3. OuterFloatingBridgeBody（W3 浮升至 E3=+12m 外环登顶桥） ───────────────────────

func _build_outer_floating_bridge() -> void:
	var steel := F12Mats.dark_steel_blue_dome()
	var basalt := F12Mats.basalt_floor()
	var coping := F12Mats.pale_granite_coping()

	var body := AnimatableBody3D.new()
	body.name = "OuterFloatingBridgeBody"
	body.sync_to_physics = true
	body.position = Vector3(HALL_CENTER_X, _current_bridge_y, 2.20)

	var pontoon := _make_box("BridgePontoon", Vector3(6.0, 0.42, 2.4), steel)
	pontoon.position = Vector3(0.0, -0.28, 0.0)
	body.add_child(pontoon)

	var deck := _make_box("BridgeBasaltDeck", Vector3(6.0, 0.14, 2.4), basalt)
	deck.position = Vector3(0.0, -0.07, 0.0)
	body.add_child(deck)

	for z_sign in [-1.0, 1.0]:
		var edge := _make_box("BridgeCoping_%d" % int(z_sign), Vector3(6.0, 0.05, 0.22), coping)
		edge.position = Vector3(0.0, 0.01, z_sign * 1.09)
		body.add_child(edge)

	var col := CollisionShape3D.new()
	col.name = "Col_OuterBridge"
	var shape := BoxShape3D.new()
	shape.size = Vector3(6.04, 0.56, 2.44)
	col.shape = shape
	col.position = Vector3(0.0, -0.28, 0.0)
	body.add_child(col)

	add_child(body)
	_outer_bridge = body

# ── 4. BrineWaterSurface（盐水浮槽环形液面，cast_shadow = OFF） ─────────────────────

func _build_brine_water_surface() -> void:
	var torus := MeshInstance3D.new()
	torus.name = "BrineWaterSurface"
	var tm := TorusMesh.new()
	tm.inner_radius = 10.4
	tm.outer_radius = 12.2
	tm.rings = 32
	tm.ring_segments = 10
	torus.mesh = tm
	torus.material_override = F12Mats.brine_water()
	torus.position = Vector3(HALL_CENTER_X, _current_brine_y, HALL_CENTER_Z)
	torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(torus)
	_brine_surface = torus

# ── 5. 浮槽外缘 0.8m 剪切隔离安全区 Area3D（SafetyPocket_BrineTrough） ────────────────

func _build_safety_pocket_brine_trough() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_BrineTrough"
	area.monitoring = true
	area.monitorable = false

	# 4 段环绕浮槽外缘的 0.8m 宽剪切隔离安全检测带
	var ring_boxes: Array[Dictionary] = [
		{"name": "BrineShear_N", "pos": Vector3(HALL_CENTER_X, 6.6, HALL_CENTER_Z - 11.4), "size": Vector3(22.0, 1.8, 0.80)},
		{"name": "BrineShear_S", "pos": Vector3(HALL_CENTER_X, 6.6, HALL_CENTER_Z + 11.4), "size": Vector3(22.0, 1.8, 0.80)},
		{"name": "BrineShear_W", "pos": Vector3(HALL_CENTER_X - 11.4, 6.6, HALL_CENTER_Z), "size": Vector3(0.80, 1.8, 22.0)},
		{"name": "BrineShear_E", "pos": Vector3(HALL_CENTER_X + 11.4, 6.6, HALL_CENTER_Z), "size": Vector3(0.80, 1.8, 22.0)},
	]
	for rb in ring_boxes:
		var col := CollisionShape3D.new()
		col.name = rb["name"]
		var shape := BoxShape3D.new()
		shape.size = rb["size"]
		col.shape = shape
		col.position = rb["pos"]
		area.add_child(col)

	area.body_entered.connect(_on_safety_brine_body_entered)
	add_child(area)
	_safety_area = area

func _on_safety_brine_body_entered(body: Node3D) -> void:
	if body == null or body == _dome_body or body == _outer_bridge:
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
