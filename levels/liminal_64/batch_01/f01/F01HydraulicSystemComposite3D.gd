@tool
class_name F01HydraulicSystemComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F01 · 叶凯士整层液压升降大厅 (S10-07) — v3 可踩可物理升降液压圆盘、四根伸缩柱塞、
## 本地黄铜手轮操纵台、四态确定性状态机与四总线信号复合体。
## Local origin (0, 0, 0) maps to hall center at E0 (14.0, 0.0, 14.0); pit floor sits at y = -4.0m.

signal lift_phase_changed(phase: String, current_tier: int, target_tier: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum LiftPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]

# 18m 直径环形圆盘，内径 3.26m 避开 4.4×4.4m 中央隔震石墩（角距 3.11m + 0.15m 视觉缝）
const DISK_INNER_R: float = 3.26
const DISK_OUTER_R: float = 9.00
const DISK_SEGMENTS: int = 16
const PIT_FLOOR_Y: float = -4.00
const PISTON_RING_R: float = 7.00
const TIER_STEP_M: float = 4.00
const TELEGRAPH_DURATION_S: float = 0.55
const STEP_DURATION_S: float = 2.00
const DWELL_DURATION_S: float = 2.40

@export_group("Variant State")
## 升降圆盘初始标高：0.0 (H0 / 变体A低位 / 变体C抱死), 4.0 (H1 / 变体B中位), 8.0 (H2 高位)
@export_range(0.0, 8.0, 0.5) var disk_height_m: float = 0.0:
	set(v):
		disk_height_m = clampf(v, 0.0, 8.0)
		_current_disk_y = disk_height_m
		current_tier = clampi(int(round(disk_height_m / TIER_STEP_M)), 0, 2)
		target_tier = current_tier
		shape_changed()

## 时钟脉冲机械抱死插销状态（变体C闭合）
@export var locked_by_clock_pin: bool = false:
	set(v):
		locked_by_clock_pin = v
		mesh_changed()

## 底坑水位高度：-3.8 (W0 干坑浅积水), -1.6 (W2 变体C水浸)
@export_range(-4.0, -0.5, 0.1) var sump_water_level_m: float = -3.8:
	set(v):
		sump_water_level_m = clampf(v, -4.0, -0.5)
		_current_water_y = sump_water_level_m
		if Engine.is_editor_hint():
			mesh_changed()
		else:
			_sync_water_visual()

@export_group("Runtime Bus State")
@export_range(0, 3, 1) var pressure_tier: int = 1
@export_range(0, 3, 1) var water_tier: int = 0

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与动态节点引用 ────────────────────────────────────────────────────
var lift_phase: int = LiftPhase.LOCKED
var current_tier: int = 0
var target_tier: int = 0
var _phase_timer: float = 0.0
var _step_start_y: float = 0.0
var _step_end_y: float = 0.0
var _current_disk_y: float = 0.0
var _current_water_y: float = -3.8

var _disk_body: AnimatableBody3D = null
var _console_wheel: Node3D = null
var _console_needle_l: MeshInstance3D = null
var _console_needle_r: MeshInstance3D = null
var _piston_rods: Array[MeshInstance3D] = []
var _piston_caps: Array[MeshInstance3D] = []
var _piston_pointers: Array[MeshInstance3D] = []
var _plumb_cable: MeshInstance3D = null
var _plumb_group: Node3D = null
var _lock_bolts: Array[MeshInstance3D] = []
var _lock_collars: Array[MeshInstance3D] = []
var _lock_flags: Array[MeshInstance3D] = []
var _water_surface: MeshInstance3D = null
var _water_collar: MeshInstance3D = null
var _mats: Dictionary = {}

func _ready() -> void:
	_current_disk_y = disk_height_m
	_current_water_y = sump_water_level_m
	current_tier = clampi(int(round(disk_height_m / TIER_STEP_M)), 0, 2)
	target_tier = current_tier
	super._ready()
	if _disk_body == null:
		_disk_body = find_child("HydraulicDiskBody", true, false) as AnimatableBody3D
	if _disk_body == null:
		rebuild()
	set_physics_process(not Engine.is_editor_hint())

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [disk_height_m, locked_by_clock_pin, sump_water_level_m]

func plan_outline() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(DISK_SEGMENTS):
		var a := TAU * float(i) / float(DISK_SEGMENTS)
		pts.append(to_plan(Vector3(cos(a) * (DISK_OUTER_R + 0.8), 0.0, sin(a) * (DISK_OUTER_R + 0.8))))
	return pts

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_disk_body = null
	_console_wheel = null
	_console_needle_l = null
	_console_needle_r = null
	_piston_rods.clear()
	_piston_caps.clear()
	_piston_pointers.clear()
	_plumb_cable = null
	_plumb_group = null
	_lock_bolts.clear()
	_lock_collars.clear()
	_lock_flags.clear()
	_water_surface = null
	_water_collar = null

	_mats = _create_materials()
	_current_disk_y = disk_height_m
	_current_water_y = sump_water_level_m

	_build_lifting_disk(_mats)
	_build_four_hydraulic_pistons(_mats)
	_build_counter_plumb_indicator(_mats)
	_build_sump_manifold_and_valves(_mats)
	_build_sump_water(_mats)
	_build_clock_lock_pins(_mats)
	_build_safety_pocket_area()
	_sync_dynamic_visuals()

# ── 公开触发接口（4 种总线与本地触发条件） ─────────────────────────────────────────

## 1. 本地摇阀：需 pressure_tier >= 1、未时钟抱死、底坑未淹没 (water_tier < 2)
func operate_valve(delta_tier: int) -> bool:
	if delta_tier == 0:
		return false
	if pressure_tier < 1 or locked_by_clock_pin or water_tier >= 2:
		return false
	if lift_phase != LiftPhase.LOCKED:
		return false
	var next_tier := clampi(current_tier + (1 if delta_tier > 0 else -1), 0, 2)
	if next_tier == current_tier:
		return false
	_begin_tier_transition(next_tier)
	return true

## 2. 外部气压总线驱动：P0 强制降底 H0；P2 升 H1(+4m)；P3 升 H2(+8m) 并发射 P2->F08
func set_pressure_tier(p: int) -> void:
	pressure_tier = clampi(p, 0, 3)
	_update_console_gauges()
	if locked_by_clock_pin:
		return
	if water_tier >= 2:
		_command_tier_if_needed(0)
		return
	if pressure_tier == 0:
		_command_tier_if_needed(0)
	elif pressure_tier == 2:
		_command_tier_if_needed(1)
	elif pressure_tier >= 3:
		_command_tier_if_needed(2)
		bus_output_emitted.emit("PressureBus", "P2", "F08")

## 3. 外部水压总线驱动：W2 淹没底坑强制锁底 H0 并发射 W1->F07
func set_water_tier(w: int) -> void:
	water_tier = clampi(w, 0, 3)
	var levels: Array[float] = [-3.8, -2.8, -1.6, -0.8]
	sump_water_level_m = levels[water_tier]
	if water_tier >= 2:
		if not locked_by_clock_pin:
			_command_tier_if_needed(0)
		bus_output_emitted.emit("WaterBus", "W1", "F07")

## 4. 外部时钟脉冲抱死：CLK_LOCK 立即抱死当前档位并发射 P0->F02
func set_clock_lock(locked: bool) -> void:
	locked_by_clock_pin = locked
	if locked:
		current_tier = clampi(int(round(_current_disk_y / TIER_STEP_M)), 0, 2)
		target_tier = current_tier
		_phase_timer = 0.0
		_set_phase(LiftPhase.LOCKED)
		_sync_lock_pins_visual()
		bus_output_emitted.emit("PressureBus", "P0", "F02")
	else:
		_sync_lock_pins_visual()

func _command_tier_if_needed(desired_tier: int) -> void:
	var clamped := clampi(desired_tier, 0, 2)
	if clamped == target_tier and lift_phase != LiftPhase.LOCKED:
		return
	if clamped == current_tier and lift_phase == LiftPhase.LOCKED:
		return
	_begin_tier_transition(clamped)

func _begin_tier_transition(desired_tier: int) -> void:
	target_tier = clampi(desired_tier, 0, 2)
	_phase_timer = 0.0
	_set_phase(LiftPhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	lift_phase = new_phase
	lift_phase_changed.emit(PHASE_NAMES[lift_phase], current_tier, target_tier)

# ── 运行时确定性四态物理步进（v_peak = 2.50 m/s <= 3.0 m/s） ────────────────────────

func _physics_process(delta: float) -> void:
	# 平滑更新底坑水位
	if not is_equal_approx(_current_water_y, sump_water_level_m):
		_current_water_y = move_toward(_current_water_y, sump_water_level_m, 1.4 * delta)
		_sync_water_visual()

	if locked_by_clock_pin:
		return

	match lift_phase:
		LiftPhase.LOCKED:
			pass
		LiftPhase.TELEGRAPH:
			_phase_timer += delta
			if _console_wheel != null:
				_console_wheel.rotation.y += delta * 4.5
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_step_start_y = _current_disk_y
				var step_dir := 1 if target_tier > current_tier else -1
				_step_end_y = float(current_tier + step_dir) * TIER_STEP_M
				_set_phase(LiftPhase.STEP_TRANSIT)
		LiftPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_current_disk_y = lerpf(_step_start_y, _step_end_y, s)
			if _console_wheel != null:
				_console_wheel.rotation.y += delta * 2.2
			_sync_dynamic_visuals()
			if u >= 1.0:
				_current_disk_y = _step_end_y
				current_tier = clampi(int(round(_current_disk_y / TIER_STEP_M)), 0, 2)
				_sync_dynamic_visuals()
				_phase_timer = 0.0
				if current_tier == 2:
					bus_output_emitted.emit("PressureBus", "P2", "F08")
				_set_phase(LiftPhase.DWELL_LOCK)
		LiftPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				if current_tier != target_tier:
					_set_phase(LiftPhase.TELEGRAPH)
				else:
					_set_phase(LiftPhase.LOCKED)

## 梯形速度曲线（加速 20% / 匀速 60% / 减速 20%）：4.0m / 2.0s 时 v_peak = 2.50 m/s <= 3.0 m/s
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

func _sync_dynamic_visuals() -> void:
	if _disk_body != null:
		_disk_body.position = Vector3(0.0, _current_disk_y, 0.0)

	# 4 根伸缩液压活塞杆实时跟随圆盘底面伸缩（油缸顶 y = 0.0m，圆盘桁架底 y = disk_y - 1.15m）
	var rod_bot := -0.15
	var rod_top := maxf(rod_bot + 0.30, _current_disk_y - 1.05)
	var rod_h := rod_top - rod_bot
	for i in range(_piston_rods.size()):
		var rod := _piston_rods[i]
		if rod != null and rod.mesh is CylinderMesh:
			(rod.mesh as CylinderMesh).height = rod_h
			rod.position = Vector3(0.0, rod_bot + rod_h * 0.5, 0.0)
		if i < _piston_caps.size() and _piston_caps[i] != null:
			_piston_caps[i].position = Vector3(0.0, rod_top + 0.08, 0.0)
		if i < _piston_pointers.size() and _piston_pointers[i] != null:
			_piston_pointers[i].position = Vector3(0.0, _current_disk_y, 0.62)

	# 反向铅锤实时联动（y = 8.0 - disk_y）
	var plumb_y := 8.0 - _current_disk_y
	if _plumb_group != null:
		_plumb_group.position.y = plumb_y
	if _plumb_cable != null and _plumb_cable.mesh is CylinderMesh:
		var cable_h := maxf(0.4, 10.35 - plumb_y)
		(_plumb_cable.mesh as CylinderMesh).height = cable_h
		_plumb_cable.position = Vector3(0.0, plumb_y + cable_h * 0.5, -0.14)

	_update_console_gauges()
	_sync_lock_pins_visual()
	_sync_water_visual()

func _update_console_gauges() -> void:
	if _console_needle_l != null:
		_console_needle_l.rotation_degrees = Vector3(0.0, 0.0, float(pressure_tier) * 42.0 - 65.0)
	if _console_needle_r != null:
		_console_needle_r.rotation_degrees = Vector3(0.0, 0.0, _current_disk_y * 15.0 - 60.0)

func _sync_lock_pins_visual() -> void:
	var lock_y := _current_disk_y - 0.40
	var pin_r := 8.78 if locked_by_clock_pin else 9.76
	var flag_rot := 0.0 if locked_by_clock_pin else -75.0
	var flag_mat: Material = _mats.get("red") if locked_by_clock_pin else _mats.get("iron")
	for i in range(_lock_bolts.size()):
		if _lock_bolts[i] != null:
			_lock_bolts[i].position = Vector3(0.0, lock_y, -pin_r)
		if i < _lock_collars.size() and _lock_collars[i] != null:
			_lock_collars[i].position = Vector3(0.0, lock_y, -pin_r - 0.35)
		if i < _lock_flags.size() and _lock_flags[i] != null:
			_lock_flags[i].position = Vector3(0.0, lock_y + 0.56, -9.70)
			_lock_flags[i].rotation_degrees = Vector3(flag_rot, 0.0, 0.0)
			if flag_mat != null:
				_lock_flags[i].material_override = flag_mat

func _sync_water_visual() -> void:
	var visible_water := (_current_water_y - PIT_FLOOR_Y) > 0.04
	if _water_surface != null:
		_water_surface.visible = visible_water
		_water_surface.position.y = _current_water_y
	if _water_collar != null:
		_water_collar.visible = visible_water
		_water_collar.position.y = _current_water_y + 0.02

# ── 材质定义（1900 真实工业质感，零黄漆） ──────────────────────────────────────────

func _create_materials() -> Dictionary:
	var m_cast_iron := _make_mat(Color(0.08, 0.09, 0.10, 1.0), 0.48, 0.78)
	var m_steel_box := _make_mat(Color(0.14, 0.16, 0.18, 1.0), 0.44, 0.72)
	var m_polished_steel := _make_mat(Color(0.64, 0.67, 0.70, 1.0), 0.16, 0.92)
	var m_walnut_a := _make_mat(Color(0.28, 0.20, 0.13, 1.0), 0.58, 0.04)
	var m_walnut_b := _make_mat(Color(0.22, 0.15, 0.10, 1.0), 0.62, 0.04)
	var m_granite := _make_mat(Color(0.61, 0.62, 0.63, 1.0), 0.62, 0.02)
	var m_brass := _make_mat(Color(0.76, 0.60, 0.28, 1.0), 0.26, 0.88)
	var m_porcelain := _make_mat(Color(0.87, 0.86, 0.82, 1.0), 0.28, 0.02)
	var m_red_enamel := _make_mat(Color(0.58, 0.14, 0.12, 1.0), 0.40, 0.18)
	var m_oil := _make_mat(Color(0.06, 0.05, 0.04, 1.0), 0.14, 0.15)
	var m_rubber := _make_mat(Color(0.07, 0.07, 0.08, 1.0), 0.82, 0.02)

	var m_water := StandardMaterial3D.new()
	m_water.albedo_color = Color(0.16, 0.29, 0.34, 0.72)
	m_water.roughness = 0.12
	m_water.metallic = 0.10
	m_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_water.cull_mode = BaseMaterial3D.CULL_DISABLED

	return {
		"iron": m_cast_iron,
		"steel": m_steel_box,
		"chrome": m_polished_steel,
		"walnut_a": m_walnut_a,
		"walnut_b": m_walnut_b,
		"granite": m_granite,
		"brass": m_brass,
		"porcelain": m_porcelain,
		"red": m_red_enamel,
		"oil": m_oil,
		"rubber": m_rubber,
		"water": m_water,
	}

func _make_mat(albedo: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	return m

func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, radial_segs: int = 20, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = radial_segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_torus(parent: Node3D, node_name: String, inner_r: float, outer_r: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 24
	tm.ring_segments = 12
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

# ── 1. 18m 环形液压升降圆盘（单 AnimatableBody3D + 0.85m 深桁架 + 双环梁 + 操纵台） ─

func _build_lifting_disk(mats: Dictionary) -> void:
	var body := AnimatableBody3D.new()
	body.name = "HydraulicDiskBody"
	body.sync_to_physics = true
	body.position = Vector3(0.0, _current_disk_y, 0.0)
	body.set_meta(GENERATED_META, true)
	body.set_meta(&"ab_movable_floor", true)
	add_child(body)
	_disk_body = body

	var radial_span := DISK_OUTER_R - DISK_INNER_R
	var mid_r := (DISK_INNER_R + DISK_OUTER_R) * 0.5
	var sector_ang := TAU / float(DISK_SEGMENTS)
	var r_inner_ring := 4.55
	var r_outer_ring := PISTON_RING_R

	for i in range(DISK_SEGMENTS):
		var a := sector_ang * float(i)
		var seg_root := Node3D.new()
		seg_root.name = "DiskSector_%02d" % i
		seg_root.rotation.y = a
		body.add_child(seg_root)

		var outer_chord := 2.0 * DISK_OUTER_R * tan(sector_ang * 0.5)
		var mid_chord := 2.0 * mid_r * tan(sector_ang * 0.5)
		var inner_chord := 2.0 * DISK_INNER_R * tan(sector_ang * 0.5)

		# 16 段拼接环形胡桃木拼花甲板（厚 0.30m，顶面严格齐平 y=0.0，收短端头并轻微错开纵高杜绝 Z-fighting）
		var wood_mat: Material = mats["walnut_a"] if (i % 2 == 0) else mats["walnut_b"]
		var wood_alt: Material = mats["walnut_b"] if (i % 2 == 0) else mats["walnut_a"]
		var usable_radial := radial_span - 0.88
		var r_band_in := DISK_INNER_R + 0.38 + usable_radial * 0.25
		var r_band_out := DISK_INNER_R + 0.38 + usable_radial * 0.75
		var band_w := usable_radial * 0.50 - 0.02
		var chord_in := 2.0 * r_band_in * tan(sector_ang * 0.5) - 0.03
		var chord_out := 2.0 * r_band_out * tan(sector_ang * 0.5) - 0.03
		var y_jiggle := 0.0 if (i % 2 == 0) else -0.003
		_add_box(seg_root, "ParquetInner", Vector3(band_w, 0.30, chord_in),
			Vector3(r_band_in, -0.15 + y_jiggle, 0.0), wood_mat)
		_add_box(seg_root, "ParquetOuter", Vector3(band_w, 0.30, chord_out),
			Vector3(r_band_out, -0.15 - y_jiggle, 0.0), wood_alt)

		# 底面 16 根放射状深 0.85m 工字钢桁架梁（y=-0.30..-1.15m，上翼缘+腹板+下翼缘+斜加劲肋）
		var beam_len := radial_span - 0.36
		_add_box(seg_root, "RadialIBeam_TopFlange", Vector3(beam_len, 0.09, 0.34),
			Vector3(mid_r, -0.35, 0.0), mats["steel"])
		_add_box(seg_root, "RadialIBeam_Web", Vector3(beam_len - 0.08, 0.67, 0.14),
			Vector3(mid_r, -0.73, 0.0), mats["iron"])
		_add_box(seg_root, "RadialIBeam_BotFlange", Vector3(beam_len, 0.09, 0.38),
			Vector3(mid_r, -1.11, 0.0), mats["iron"])
		_add_box(seg_root, "RadialIBeam_Gusset", Vector3(0.45, 0.55, 0.20),
			Vector3(r_outer_ring, -0.72, 0.0), mats["steel"])

		# 2 道同心钢环梁（内环梁 r=4.55m + 外承柱塞环梁 r=7.00m）
		var inner_ring_chord := 2.0 * r_inner_ring * tan(sector_ang * 0.5) - 0.06
		var outer_ring_chord := 2.0 * r_outer_ring * tan(sector_ang * 0.5) - 0.06
		_add_box(seg_root, "InnerRingBeam", Vector3(0.32, 0.62, inner_ring_chord),
			Vector3(r_inner_ring, -0.76, 0.0), mats["steel"])
		_add_box(seg_root, "OuterRingBeam", Vector3(0.42, 0.72, outer_ring_chord),
			Vector3(r_outer_ring, -0.78, 0.0), mats["steel"])

		# 收短端头绝不共面闪烁的 16 段浅灰花岗岩压边（高对比跳边）
		var coping_len := outer_chord - 0.12
		_add_box(seg_root, "GraniteCoping", Vector3(0.44, 0.22, coping_len),
			Vector3(DISK_OUTER_R - 0.24, -0.09, 0.0), mats["granite"])
		_add_box(seg_root, "GraniteBevelCap", Vector3(0.30, 0.045, coping_len - 0.04),
			Vector3(DISK_OUTER_R - 0.25, 0.022, 0.0), mats["granite"])

		# 外圈 0.50m 防夹铸铁裙边 + 橡胶缓冲唇
		var skirt_len := outer_chord - 0.08
		_add_box(seg_root, "AntiPinchSkirt", Vector3(0.14, 0.50, skirt_len),
			Vector3(DISK_OUTER_R - 0.06, -0.46, 0.0), mats["iron"])
		_add_box(seg_root, "SkirtRubberLip", Vector3(0.18, 0.09, skirt_len),
			Vector3(DISK_OUTER_R - 0.04, -0.74, 0.0), mats["rubber"])

		# 内圈铸铁收口领圈（与 4.4×4.4m 中央石墩保持 0.15m 视觉缝）
		_add_box(seg_root, "InnerPierCollar", Vector3(0.34, 0.34, inner_chord - 0.06),
			Vector3(DISK_INNER_R + 0.17, -0.17, 0.0), mats["iron"])

		# 完整环形碰撞体阵列（16 块厚实 BoxShape3D，顶面精确齐平 y=0.0，稳稳托起玩家升降）
		var col := CollisionShape3D.new()
		col.name = "ColSector_%02d" % i
		var shape := BoxShape3D.new()
		shape.size = Vector3(radial_span, 0.85, mid_chord + 0.14)
		col.shape = shape
		col.position = Vector3(cos(a) * mid_r, -0.425, -sin(a) * mid_r)
		col.rotation.y = a
		body.add_child(col)

	# 本地黄铜手轮操纵台（置于圆盘北侧 E0 边缘随盘升降）
	_build_disk_control_console(body, mats)

func _build_disk_control_console(disk_body: Node3D, mats: Dictionary) -> void:
	var console := Node3D.new()
	console.name = "LocalValveConsole"
	console.position = Vector3(0.0, 0.0, -7.85)
	disk_body.add_child(console)

	# 铸铁底座与立柱箱体
	_add_box(console, "ConsoleBase", Vector3(1.10, 0.14, 0.72), Vector3(0.0, 0.07, 0.0), mats["iron"])
	_add_box(console, "ConsolePedestal", Vector3(0.76, 0.92, 0.46), Vector3(0.0, 0.58, 0.0), mats["steel"])
	_add_box(console, "ConsoleCap", Vector3(0.88, 0.10, 0.56), Vector3(0.0, 1.08, 0.0), mats["iron"])

	# 随动旋转黄铜阀轮（TorusMesh 轮圈 + 4 辐条 + 中心轮毂）
	var wheel := Node3D.new()
	wheel.name = "BrassControlWheel"
	wheel.position = Vector3(0.0, 1.24, 0.0)
	console.add_child(wheel)
	_console_wheel = wheel

	_add_cyl(wheel, "ValveShaft", 0.045, 0.045, 0.24, Vector3(0.0, -0.08, 0.0), mats["chrome"], Vector3.ZERO, 12)
	_add_torus(wheel, "WheelRim", 0.28, 0.34, Vector3.ZERO, mats["brass"])
	_add_box(wheel, "SpokeX", Vector3(0.60, 0.038, 0.045), Vector3.ZERO, mats["brass"])
	_add_box(wheel, "SpokeZ", Vector3(0.045, 0.038, 0.60), Vector3.ZERO, mats["brass"])
	_add_cyl(wheel, "HubNut", 0.075, 0.075, 0.09, Vector3(0.0, 0.02, 0.0), mats["iron"], Vector3.ZERO, 12)

	# 双黄铜压力表盘（左：气压总线 P0-P3；右：圆盘高度 H0-H2）
	var gauge_offsets: Array[Vector3] = [Vector3(-0.34, 1.38, -0.18), Vector3(0.34, 1.38, -0.18)]
	for idx in range(2):
		var gpos := gauge_offsets[idx]
		var tag := "Left" if idx == 0 else "Right"
		_add_cyl(console, "GaugeStem_%s" % tag, 0.024, 0.024, 0.30, gpos + Vector3(0.0, -0.18, 0.0), mats["brass"], Vector3.ZERO, 8)
		_add_cyl(console, "GaugeBezel_%s" % tag, 0.17, 0.17, 0.09, gpos, mats["brass"], Vector3(90.0, 0.0, 0.0), 18)
		_add_cyl(console, "GaugeFace_%s" % tag, 0.145, 0.145, 0.025, gpos + Vector3(0.0, 0.0, 0.042), mats["porcelain"], Vector3(90.0, 0.0, 0.0), 18, false)
		var needle := _add_box(console, "GaugeNeedle_%s" % tag, Vector3(0.018, 0.11, 0.018),
			gpos + Vector3(0.0, 0.0, 0.062), mats["red"], Vector3.ZERO, false)
		if idx == 0:
			_console_needle_l = needle
		else:
			_console_needle_r = needle

	# 操纵台碰撞体
	var col := CollisionShape3D.new()
	col.name = "ConsoleCollision"
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.10, 1.35, 0.72)
	col.shape = shape
	col.position = Vector3(0.0, 0.675, 0.0)
	disk_body.add_child(col)
	col.position += console.position

# ── 2. 4 根粗壮伸缩液压柱塞（NW/NE/SW/SE 距中心 7.0m，油缸直径 0.85m） ──────────────

func _build_four_hydraulic_pistons(mats: Dictionary) -> void:
	var group := Node3D.new()
	group.name = "HydraulicPistons"
	group.set_meta(GENERATED_META, true)
	add_child(group)

	var quadrants: Array[Dictionary] = [
		{"tag": "NE", "angle": PI * 0.25},
		{"tag": "NW", "angle": PI * 0.75},
		{"tag": "SW", "angle": PI * 1.25},
		{"tag": "SE", "angle": PI * 1.75},
	]

	for q in quadrants:
		var ang: float = q["angle"]
		var px := cos(ang) * PISTON_RING_R
		var pz := sin(ang) * PISTON_RING_R
		var p_node := Node3D.new()
		p_node.name = "Piston_%s" % q["tag"]
		p_node.position = Vector3(px, 0.0, pz)
		p_node.rotation.y = atan2(-px, -pz)
		group.add_child(p_node)

		# 底部油盘 + 暗油渍 + 法兰基座
		_add_cyl(p_node, "OilPanRim", 1.02, 1.08, 0.14, Vector3(0.0, PIT_FLOOR_Y + 0.07, 0.0), mats["iron"], Vector3.ZERO, 16)
		_add_cyl(p_node, "OilSlick", 0.94, 0.94, 0.03, Vector3(0.0, PIT_FLOOR_Y + 0.13, 0.0), mats["oil"], Vector3.ZERO, 16, false)
		_add_cyl(p_node, "BaseFlange", 0.68, 0.72, 0.20, Vector3(0.0, PIT_FLOOR_Y + 0.22, 0.0), mats["iron"], Vector3.ZERO, 16)

		# 固定底坑铸铁油缸套筒（y=-4.0..0.0m，直径 0.85m 即半径 0.425m）
		var cyl_bot := PIT_FLOOR_Y + 0.26
		var cyl_top := -0.06
		var cyl_h := cyl_top - cyl_bot
		_add_cyl(p_node, "CylinderSleeve", 0.425, 0.435, cyl_h, Vector3(0.0, cyl_bot + cyl_h * 0.5, 0.0), mats["iron"], Vector3.ZERO, 20)

		# 加强箍环
		_add_cyl(p_node, "ReinforceBand_Low", 0.49, 0.49, 0.18, Vector3(0.0, -2.85, 0.0), mats["steel"], Vector3.ZERO, 20)
		_add_cyl(p_node, "ReinforceBand_Mid", 0.49, 0.49, 0.18, Vector3(0.0, -1.55, 0.0), mats["steel"], Vector3.ZERO, 20)

		# 顶部密封压盖法兰 + 8 颗黄铜螺栓
		_add_cyl(p_node, "SealFlange", 0.58, 0.58, 0.18, Vector3(0.0, cyl_top, 0.0), mats["iron"], Vector3.ZERO, 20)
		_add_cyl(p_node, "BrassGland", 0.38, 0.40, 0.18, Vector3(0.0, cyl_top + 0.14, 0.0), mats["brass"], Vector3.ZERO, 20)
		for b in range(8):
			var ba := TAU * float(b) / 8.0
			_add_cyl(p_node, "FlangeBolt_%d" % b, 0.036, 0.036, 0.11,
				Vector3(cos(ba) * 0.50, cyl_top + 0.10, sin(ba) * 0.50), mats["brass"], Vector3.ZERO, 8, false)

		# 实时伸缩抛光钢活塞杆（直径 0.62m，运行时随圆盘动态更新高度与位置）
		var rod_bot := -0.15
		var rod_top := maxf(rod_bot + 0.30, _current_disk_y - 1.05)
		var rod_h := rod_top - rod_bot
		var rod := _add_cyl(p_node, "PolishedRod", 0.31, 0.31, rod_h, Vector3(0.0, rod_bot + rod_h * 0.5, 0.0), mats["chrome"], Vector3.ZERO, 20)
		var cap := _add_cyl(p_node, "PistonHeadCap", 0.48, 0.35, 0.22, Vector3(0.0, rod_top + 0.08, 0.0), mats["steel"], Vector3.ZERO, 16)
		_piston_rods.append(rod)
		_piston_caps.append(cap)

		# 外露白瓷刻度尺（-3.4m..+8.6m，0m/+4m/+8m 红瓷主刻度）
		var scale_h := 12.0
		var scale_y := -3.4 + scale_h * 0.5
		_add_box(p_node, "ScaleBackFrame", Vector3(0.36, scale_h + 0.12, 0.08),
			Vector3(0.0, scale_y, 0.53), mats["iron"])
		_add_box(p_node, "PorcelainScaleBoard", Vector3(0.28, scale_h, 0.04),
			Vector3(0.0, scale_y, 0.57), mats["porcelain"])
		for m_tick in range(-3, 9):
			var is_major := (m_tick == 0 or m_tick == 4 or m_tick == 8)
			var tick_w := 0.26 if is_major else 0.14
			var tick_h := 0.07 if is_major else 0.03
			var tick_mat: Material = mats["red"] if is_major else mats["iron"]
			_add_box(p_node, "Tick_%d" % m_tick, Vector3(tick_w, tick_h, 0.03),
				Vector3(0.0, float(m_tick), 0.595), tick_mat, Vector3.ZERO, false)

		var pointer := _add_box(p_node, "ScalePointer", Vector3(0.34, 0.10, 0.10),
			Vector3(0.0, _current_disk_y, 0.62), mats["brass"], Vector3.ZERO, false)
		_piston_pointers.append(pointer)

# ── 3. 中央石墩北面反向铅锤标尺 ───────────────────────────────────────────────────

func _build_counter_plumb_indicator(mats: Dictionary) -> void:
	var group := Node3D.new()
	group.name = "ReversePlumbIndicator"
	group.position = Vector3(0.0, 0.0, -2.28)
	group.set_meta(GENERATED_META, true)
	add_child(group)

	_add_box(group, "GuideRailL", Vector3(0.07, 13.4, 0.08), Vector3(-0.26, 3.5, 0.0), mats["iron"])
	_add_box(group, "GuideRailR", Vector3(0.07, 13.4, 0.08), Vector3(0.26, 3.5, 0.0), mats["iron"])
	_add_box(group, "ReverseScaleBack", Vector3(0.42, 13.2, 0.04), Vector3(0.0, 3.5, 0.04), mats["porcelain"])
	_add_box(group, "PulleyBracket", Vector3(0.72, 0.45, 0.36), Vector3(0.0, 10.35, -0.06), mats["iron"])
	_add_cyl(group, "PulleyWheel", 0.28, 0.28, 0.12, Vector3(0.0, 10.35, -0.14), mats["brass"], Vector3(90.0, 0.0, 0.0), 18)

	var plumb_y := 8.0 - _current_disk_y
	var cable_h := maxf(0.4, 10.35 - plumb_y)
	_plumb_cable = _add_cyl(group, "PlumbCable", 0.018, 0.018, cable_h, Vector3(0.0, plumb_y + cable_h * 0.5, -0.14), mats["chrome"], Vector3.ZERO, 8, false)

	_plumb_group = Node3D.new()
	_plumb_group.name = "PlumbBobAssembly"
	_plumb_group.position = Vector3(0.0, plumb_y, 0.0)
	group.add_child(_plumb_group)
	_add_cyl(_plumb_group, "PlumbWeightBody", 0.20, 0.20, 0.55, Vector3(0.0, 0.18, -0.14), mats["brass"], Vector3.ZERO, 16)
	_add_cyl(_plumb_group, "PlumbConeTip", 0.20, 0.02, 0.36, Vector3(0.0, -0.27, -0.14), mats["red"], Vector3.ZERO, 16)
	_add_box(_plumb_group, "PlumbCrossBar", Vector3(0.56, 0.08, 0.08), Vector3(0.0, 0.0, -0.04), mats["red"], Vector3.ZERO, false)

# ── 4. 底坑高压集管、止回阀与泵房干管 ─────────────────────────────────────────────

func _build_sump_manifold_and_valves(mats: Dictionary) -> void:
	var group := Node3D.new()
	group.name = "SumpHighPressureManifold"
	group.set_meta(GENERATED_META, true)
	add_child(group)

	var pipe_y := PIT_FLOOR_Y + 0.55
	var ring_r := 3.70

	for i in range(8):
		var a0 := TAU * float(i) / 8.0
		var a1 := TAU * float(i + 1) / 8.0
		var p0 := Vector3(cos(a0) * ring_r, pipe_y, sin(a0) * ring_r)
		var p1 := Vector3(cos(a1) * ring_r, pipe_y, sin(a1) * ring_r)
		var seg_mid := (p0 + p1) * 0.5
		var seg_len := p0.distance_to(p1) + 0.12
		var yaw := rad_to_deg(atan2(p1.x - p0.x, p1.z - p0.z))
		_add_cyl(group, "HeaderSeg_%d" % i, 0.15, 0.15, seg_len, seg_mid, mats["steel"], Vector3(90.0, yaw, 0.0), 14)
		_add_cyl(group, "HeaderFlange_%d" % i, 0.22, 0.22, 0.10, p0, mats["brass"], Vector3(90.0, yaw, 0.0), 12)
		_add_box(group, "HeaderSaddle_%d" % i, Vector3(0.28, 0.48, 0.28), Vector3(p0.x, PIT_FLOOR_Y + 0.24, p0.z), mats["iron"])

	for q_idx in range(4):
		var ang := PI * 0.25 + float(q_idx) * PI * 0.5
		var r_start := ring_r
		var r_end := PISTON_RING_R - 0.44
		var r_mid := (r_start + r_end) * 0.5
		var br_len := r_end - r_start
		var yaw := rad_to_deg(atan2(cos(ang), sin(ang)))
		_add_cyl(group, "BranchPipe_%d" % q_idx, 0.12, 0.12, br_len,
			Vector3(cos(ang) * r_mid, pipe_y, sin(ang) * r_mid), mats["steel"], Vector3(90.0, yaw, 0.0), 12)
		var cv_r := r_start + br_len * 0.45
		_add_cyl(group, "CheckValve_%d" % q_idx, 0.20, 0.20, 0.36,
			Vector3(cos(ang) * cv_r, pipe_y, sin(ang) * cv_r), mats["brass"], Vector3(90.0, yaw, 0.0), 14)
		_add_cyl(group, "CheckValveBonnet_%d" % q_idx, 0.14, 0.16, 0.26,
			Vector3(cos(ang) * cv_r, pipe_y + 0.22, sin(ang) * cv_r), mats["iron"], Vector3.ZERO, 12)

	_add_cyl(group, "WestSupplyTrunk", 0.18, 0.18, 6.2, Vector3(-6.8, pipe_y, 0.0), mats["steel"], Vector3(0.0, 0.0, 90.0), 16)

# ── 5. 底坑水面（无阴影，随 water_tier 实时升降） ──────────────────────────────────

func _build_sump_water(mats: Dictionary) -> void:
	var group := Node3D.new()
	group.name = "SumpWater"
	group.set_meta(GENERATED_META, true)
	add_child(group)

	_water_surface = _add_cyl(group, "SumpWaterSurface", 12.0, 12.0, 0.06,
		Vector3(0.0, _current_water_y, 0.0), mats["water"], Vector3.ZERO, 32, false)
	_water_collar = _add_torus(group, "PierWaterCollar", 2.95, 3.10,
		Vector3(0.0, _current_water_y + 0.02, 0.0), mats["water"])
	_water_collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ── 6. 4 组时钟脉冲机械抱死插销（N/S/E/W） ────────────────────────────────────────

func _build_clock_lock_pins(mats: Dictionary) -> void:
	var group := Node3D.new()
	group.name = "ClockLockPins"
	group.set_meta(GENERATED_META, true)
	add_child(group)

	var lock_y := _current_disk_y - 0.40
	var dirs: Array[Dictionary] = [
		{"tag": "N", "yaw": 0.0},
		{"tag": "E", "yaw": 90.0},
		{"tag": "S", "yaw": 180.0},
		{"tag": "W", "yaw": 270.0},
	]

	for d in dirs:
		var housing := Node3D.new()
		housing.name = "LockPin_%s" % d["tag"]
		housing.rotation_degrees = Vector3(0.0, d["yaw"], 0.0)
		group.add_child(housing)

		_add_box(housing, "PinHousing", Vector3(0.68, 0.62, 0.92),
			Vector3(0.0, lock_y, -9.85), mats["iron"])
		_add_box(housing, "HousingFlange", Vector3(0.86, 0.78, 0.14),
			Vector3(0.0, lock_y, -9.38), mats["steel"])

		var bolt := _add_cyl(housing, "LockBolt", 0.16, 0.16, 1.35,
			Vector3(0.0, lock_y, -9.76), mats["chrome"], Vector3(90.0, 0.0, 0.0), 14)
		var collar := _add_cyl(housing, "BoltCollar", 0.21, 0.21, 0.16,
			Vector3(0.0, lock_y, -10.11), mats["brass"], Vector3(90.0, 0.0, 0.0), 14)
		var flag := _add_box(housing, "LockFlag", Vector3(0.08, 0.55, 0.28),
			Vector3(0.0, lock_y + 0.56, -9.70), mats["iron"], Vector3(-75.0, 0.0, 0.0), false)

		_lock_bolts.append(bolt)
		_lock_collars.append(collar)
		_lock_flags.append(flag)

# ── 7. 底坑安全腔 Area3D（SafetyPocket -> safety_pocket_entered） ─────────────────

func _build_safety_pocket_area() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket"
	area.position = Vector3(0.0, -2.50, 0.0)
	area.monitoring = true
	area.monitorable = false
	area.set_meta(GENERATED_META, true)

	var col := CollisionShape3D.new()
	col.name = "SafetyPocketShape"
	var shape := CylinderShape3D.new()
	shape.radius = 8.80
	shape.height = 2.80
	col.shape = shape
	area.add_child(col)

	area.body_entered.connect(_on_safety_pocket_body_entered)
	add_child(area)

func _on_safety_pocket_body_entered(body: Node3D) -> void:
	if body == null or body == _disk_body:
		return
	safety_pocket_entered.emit(body)
