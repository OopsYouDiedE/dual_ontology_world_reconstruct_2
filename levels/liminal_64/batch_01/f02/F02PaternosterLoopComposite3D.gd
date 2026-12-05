@tool
class_name F02PaternosterLoopComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F02 · 帕特诺斯特循环电梯核心筒 (S10-08) — 6 个可踩、可运行时日内瓦棘轮步进的
## 开放式木构轿厢、45° 防站斜顶盖、剪切防夹区与四总线信号复合体。
## Local origin (0, 0, 0) maps to the F02 shaft footprint [0..12] x [-4..24] x [0..12].

const F02Mats := preload("res://levels/liminal_64/batch_01/f02/F02Materials.gd")

signal loop_phase_changed(phase: String, step_index: int, reversed: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum LoopPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]

const CAB_COUNT: int = 6
const LOOP_SLOTS: int = 12
const LEFT_SHAFT_X: float = 4.90
const RIGHT_SHAFT_X: float = 7.10
const SHAFT_CENTER_X: float = 6.00
const SHAFT_CENTER_Z: float = 6.00
const TURN_ARC_R: float = 1.10
const FLOOR_STEP_M: float = 4.00
const CAB_WIDTH: float = 1.72
const CAB_DEPTH: float = 1.80
const CAB_HEIGHT: float = 2.40

const TELEGRAPH_DURATION_S: float = 0.45
const STEP_DURATION_S: float = 2.00
const DWELL_DURATION_S: float = 2.20

@export_group("Variant State")
@export_enum("A_Canonical", "B_ClockLockedStair", "C_ReversedLiminal") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if variant_mode == 1:
				clock_locked = true
				reversed_direction = false
			elif variant_mode == 2:
				clock_locked = false
				reversed_direction = true
			mesh_changed()

@export var clock_locked: bool = false:
	set(v):
		if clock_locked != v:
			clock_locked = v
			if Engine.is_editor_hint():
				mesh_changed()

@export var reversed_direction: bool = false:
	set(v):
		if reversed_direction != v:
			reversed_direction = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时日内瓦棘轮状态机 ────────────────────────────────────────────────────────
var loop_phase: int = LoopPhase.LOCKED
var step_index: int = 0
var _loop_progress: float = 0.0
var _step_start_progress: float = 0.0
var _step_target_progress: float = 0.0
var _phase_timer: float = 0.0
var _pending_steps: int = 0

var _cabs: Array[AnimatableBody3D] = []
var _safety_area: Area3D = null

func _ready() -> void:
	if has_node("PaternosterCab_0"):
		# 打包场景重载：直接重绑定既有轿厢与防夹区引用，不重复创建子节点
		_rebind_existing_nodes()
		_sync_cabs_to_progress(_loop_progress)
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, clock_locked, reversed_direction]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(3.8, 0.0, 4.2)),
		to_plan(Vector3(8.2, 0.0, 4.2)),
		to_plan(Vector3(8.2, 0.0, 7.8)),
		to_plan(Vector3(3.8, 0.0, 7.8)),
	])

func rebuild() -> void:
	# 清理全部子节点，彻底防止打包重载重复
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_cabs.clear()
	_safety_area = null
	_loop_progress = float(step_index)

	_build_drive_chains_and_guides()
	_build_six_cabs()
	_build_safety_pinch_area()
	_sync_cabs_to_progress(_loop_progress)

func _rebind_existing_nodes() -> void:
	_cabs.clear()
	for i in range(CAB_COUNT):
		var cab := get_node_or_null("PaternosterCab_%d" % i) as AnimatableBody3D
		if cab != null:
			cab.sync_to_physics = true
			_cabs.append(cab)
	_safety_area = get_node_or_null("SafetyPocket_Pinch") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_pinch_body_entered):
		_safety_area.body_entered.connect(_on_safety_pinch_body_entered)

# ── 公开总线触发接口 ──────────────────────────────────────────────────────────────

## 时钟脉冲总线：CLK_1 步进一拍（过顶发射 CLK_4->F08）；CLK_LOCK 立即平层锁死并发射 P1->F05；CLK_IDLE 解锁
func apply_clock_pulse(pulse: String) -> void:
	match pulse:
		"CLK_1":
			if clock_locked:
				return
			if loop_phase == LoopPhase.LOCKED:
				_begin_one_step()
			else:
				_pending_steps = mini(_pending_steps + 1, 2)
		"CLK_LOCK":
			clock_locked = true
			_pending_steps = 0
			_phase_timer = 0.0
			step_index = posmod(int(round(_loop_progress)), LOOP_SLOTS)
			_loop_progress = float(step_index)
			_sync_cabs_to_progress(_loop_progress)
			_set_phase(LoopPhase.LOCKED)
			bus_output_emitted.emit("PressureBus", "P1", "F05")
		"CLK_IDLE":
			clock_locked = false
			loop_phase_changed.emit(PHASE_NAMES[loop_phase], step_index, reversed_direction)

## 气压总线：P0 离合反转循环方向（左降右升）并发射 WaterBus W1->F04
func apply_pressure_bus(tier: int) -> void:
	if tier <= 0:
		reversed_direction = true
		loop_phase_changed.emit(PHASE_NAMES[loop_phase], step_index, reversed_direction)
		bus_output_emitted.emit("WaterBus", "W1", "F04")
	else:
		reversed_direction = false
		loop_phase_changed.emit(PHASE_NAMES[loop_phase], step_index, reversed_direction)

func _begin_one_step() -> void:
	_phase_timer = 0.0
	_step_start_progress = _loop_progress
	var dir_sign := -1.0 if reversed_direction else 1.0
	_step_target_progress = _loop_progress + dir_sign
	_set_phase(LoopPhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	loop_phase = new_phase
	loop_phase_changed.emit(PHASE_NAMES[loop_phase], step_index, reversed_direction)

# ── 运行时日内瓦棘轮四态物理步进（v_peak = 2.50 m/s <= 3.0 m/s） ──────────────────

func _physics_process(delta: float) -> void:
	if clock_locked:
		return

	match loop_phase:
		LoopPhase.LOCKED:
			if _pending_steps > 0:
				_pending_steps -= 1
				_begin_one_step()
		LoopPhase.TELEGRAPH:
			_phase_timer += delta
			# 前兆微震提示（纯视觉抖动不超过 8mm，绝不旋转轿厢）
			var jitter := sin(_phase_timer * 48.0) * 0.008
			_sync_cabs_to_progress(_step_start_progress, jitter)
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(LoopPhase.STEP_TRANSIT)
		LoopPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			_loop_progress = lerpf(_step_start_progress, _step_target_progress, s)
			_sync_cabs_to_progress(_loop_progress)
			if u >= 1.0:
				var prev_step := step_index
				step_index = posmod(int(round(_step_target_progress)), LOOP_SLOTS)
				_loop_progress = float(step_index)
				_sync_cabs_to_progress(_loop_progress)
				if _did_any_cab_cross_top(prev_step, step_index, reversed_direction):
					bus_output_emitted.emit("ClockPulse", "CLK_4", "F08")
				_phase_timer = 0.0
				_set_phase(LoopPhase.DWELL_LOCK)
		LoopPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				if _pending_steps > 0:
					_pending_steps -= 1
					_begin_one_step()
				else:
					_set_phase(LoopPhase.LOCKED)

## 梯形速度曲线（20% 加速 / 60% 匀速 / 20% 减速）：4.0m / 2.0s 时 v_peak = 2.50 m/s <= 3.0 m/s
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

## 任意轿厢在步进中经过顶换向弧（5->6 或反转 6->5）即触发 CLK_4
static func _did_any_cab_cross_top(prev_step: int, next_step: int, is_rev: bool) -> bool:
	for i in range(CAB_COUNT):
		var s0 := posmod(i * 2 + prev_step, LOOP_SLOTS)
		var s1 := posmod(i * 2 + next_step, LOOP_SLOTS)
		if (not is_rev and s0 == 5 and s1 == 6) or (is_rev and s0 == 6 and s1 == 5):
			return true
	return false

## 闭环循环轨道位置采样（12 槽 4m 节距，顶底为平移圆弧，轿厢绝不旋转）
static func _sample_loop_position(slot_f: float) -> Vector3:
	var s := fposmod(slot_f, float(LOOP_SLOTS))
	if s < 5.0:
		# 左升井：y = 0.0 -> 20.0 (每 1.0 步距精确抬升 4.0m)
		return Vector3(LEFT_SHAFT_X, s * FLOOR_STEP_M, SHAFT_CENTER_Z)
	elif s < 6.0:
		# 顶部平移半圆弧换向（y=20.0 起拱，半径 1.1m，绝不旋转）
		var ang := (s - 5.0) * PI
		var x := SHAFT_CENTER_X - cos(ang) * TURN_ARC_R
		var y := 20.0 + sin(ang) * TURN_ARC_R
		return Vector3(x, y, SHAFT_CENTER_Z)
	elif s < 11.0:
		# 右降井：y = 20.0 -> 0.0 (每 1.0 步距精确下降 4.0m)
		return Vector3(RIGHT_SHAFT_X, (11.0 - s) * FLOOR_STEP_M, SHAFT_CENTER_Z)
	else:
		# 底部平移半圆弧换向（y=0.0 下弯至底坑，半径 1.1m，绝不旋转）
		var ang := (s - 11.0) * PI
		var x := SHAFT_CENTER_X + cos(ang) * TURN_ARC_R
		var y := -sin(ang) * TURN_ARC_R
		return Vector3(x, y, SHAFT_CENTER_Z)

func _sync_cabs_to_progress(progress: float, y_jitter: float = 0.0) -> void:
	for i in range(_cabs.size()):
		var cab := _cabs[i]
		if cab == null:
			continue
		var pos := _sample_loop_position(float(i * 2) + progress)
		pos.y += y_jitter
		cab.position = pos
		cab.rotation = Vector3.ZERO

# ── 1. 井道传动链条与导向轨 ───────────────────────────────────────────────────────

func _build_drive_chains_and_guides() -> void:
	var iron := F02Mats.shaft_cast_iron()
	var brass := F02Mats.brushed_brass()

	var grp := Node3D.new()
	grp.name = "PaternosterDriveHardware"
	add_child(grp)

	# 左右井道双列导向槽与竖向传动链
	for sx in [LEFT_SHAFT_X, RIGHT_SHAFT_X]:
		for side in [-1.0, 1.0]:
			var rail := _make_box("GuideRail_%.1f_%d" % [sx, int(side)], Vector3(0.08, 24.0, 0.10), iron)
			rail.position = Vector3(sx + side * (CAB_WIDTH * 0.5 + 0.07), 10.0, SHAFT_CENTER_Z)
			grp.add_child(rail)

		var chain := _make_cyl("DriveChain_%.1f" % sx, 0.032, 23.0, iron)
		chain.position = Vector3(sx, 10.5, SHAFT_CENTER_Z)
		grp.add_child(chain)

	# 顶底日内瓦棘轮大链轮（y=22.6m 与 y=-1.6m）
	for wy in [22.6, -1.6]:
		var wheel := _make_cyl("SprocketWheel_%.1f" % wy, TURN_ARC_R, 0.22, iron)
		wheel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		wheel.position = Vector3(SHAFT_CENTER_X, wy, SHAFT_CENTER_Z)
		grp.add_child(wheel)

		var hub := _make_cyl("SprocketHub_%.1f" % wy, 0.26, 0.36, brass)
		hub.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		hub.position = Vector3(SHAFT_CENTER_X, wy, SHAFT_CENTER_Z)
		grp.add_child(hub)

# ── 2. 6 个开放式多部件木构轿厢（AnimatableBody3D sync_to_physics=true） ─────────

func _build_six_cabs() -> void:
	for i in range(CAB_COUNT):
		var is_anomaly_grey := (variant_mode == 2 and i == 3)
		var cab := _create_single_cab(i, is_anomaly_grey)
		add_child(cab)
		_cabs.append(cab)

func _create_single_cab(cab_idx: int, is_anomaly: bool) -> AnimatableBody3D:
	var cab := AnimatableBody3D.new()
	cab.name = "PaternosterCab_%d" % cab_idx
	cab.sync_to_physics = true
	cab.set_meta(&"cab_index", cab_idx)
	cab.set_meta(&"is_anomaly_grey_cab", is_anomaly)

	var wood_mat: Material = F02Mats.liminal_mud_wood() if is_anomaly else F02Mats.light_oak()
	var iron_mat: Material = F02Mats.shaft_cast_iron()
	var brass_mat: Material = F02Mats.shaft_cast_iron() if is_anomaly else F02Mats.brushed_brass()
	var lens_mat: Material = F02Mats.liminal_mud_wood() if is_anomaly else F02Mats.gas_lamp_lens()

	var hw := CAB_WIDTH * 0.5
	var hd := CAB_DEPTH * 0.5

	# 1) 浅橡木地板（顶面齐平 y=0.0）+ 黄铜防滑踏缘 + 15° 门槛斜坡过渡条
	var floor_slab := _make_box("FloorDeck", Vector3(CAB_WIDTH, 0.16, CAB_DEPTH), wood_mat)
	floor_slab.position = Vector3(0.0, -0.08, 0.0)
	cab.add_child(floor_slab)

	var under_frame := _make_box("FloorIronFrame", Vector3(CAB_WIDTH + 0.04, 0.08, CAB_DEPTH + 0.02), iron_mat)
	under_frame.position = Vector3(0.0, -0.20, 0.0)
	cab.add_child(under_frame)

	for z_sign in [-1.0, 1.0]:
		var lip := _make_box("BrassThreshold_%d" % int(z_sign), Vector3(CAB_WIDTH - 0.08, 0.025, 0.09), brass_mat)
		lip.position = Vector3(0.0, 0.004, z_sign * (hd - 0.045))
		cab.add_child(lip)

		# 15° 门槛防绊斜坡踏条
		var bevel := _make_box("ThresholdSlope_%d" % int(z_sign), Vector3(CAB_WIDTH - 0.10, 0.04, 0.14), brass_mat)
		bevel.position = Vector3(0.0, -0.02, z_sign * (hd + 0.03))
		bevel.rotation_degrees = Vector3(z_sign * 15.0, 0.0, 0.0)
		cab.add_child(bevel)

	# 2) 三面镶板木壁（左右满高镶板木壁 + 顶楣/两侧门框立柱，正背敞开门洞畅通穿过）
	for x_sign in [-1.0, 1.0]:
		var tag := "L" if x_sign < 0.0 else "R"
		var panel := _make_box("SideWall_%s" % tag, Vector3(0.09, CAB_HEIGHT, CAB_DEPTH - 0.12), wood_mat)
		panel.position = Vector3(x_sign * (hw - 0.045), CAB_HEIGHT * 0.5, 0.0)
		cab.add_child(panel)

		# 镶板木装饰腰线与竖梃
		var rail_mid := _make_box("DadoRail_%s" % tag, Vector3(0.12, 0.08, CAB_DEPTH - 0.08), wood_mat)
		rail_mid.position = Vector3(x_sign * (hw - 0.05), 1.05, 0.0)
		cab.add_child(rail_mid)

		# 两侧扶手黄铜管
		var grab := _make_cyl("BrassHandrail_%s" % tag, 0.022, CAB_DEPTH - 0.40, brass_mat)
		grab.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		grab.position = Vector3(x_sign * (hw - 0.13), 1.08, 0.0)
		cab.add_child(grab)

	# 正背门洞顶楣板与四角木柱（敞开 1.44m 净宽正背门洞）
	for z_sign in [-1.0, 1.0]:
		var z_tag := "N" if z_sign < 0.0 else "S"
		var transom := _make_box("DoorHeader_%s" % z_tag, Vector3(CAB_WIDTH, 0.24, 0.09), wood_mat)
		transom.position = Vector3(0.0, CAB_HEIGHT - 0.12, z_sign * (hd - 0.045))
		cab.add_child(transom)
		for x_sign in [-1.0, 1.0]:
			var jamb := _make_box("DoorJamb_%s_%d" % [z_tag, int(x_sign)], Vector3(0.13, CAB_HEIGHT, 0.11), wood_mat)
			jamb.position = Vector3(x_sign * (hw - 0.065), CAB_HEIGHT * 0.5, z_sign * (hd - 0.055))
			cab.add_child(jamb)

	# 3) 45° 防站斜顶盖（双坡屋脊，彻底杜绝站立轿厢顶）
	var slope_len := hw * 1.44
	for x_sign in [-1.0, 1.0]:
		var roof_slope := _make_box("SlopedRoof_%d" % int(x_sign), Vector3(slope_len, 0.08, CAB_DEPTH + 0.06), iron_mat)
		roof_slope.position = Vector3(x_sign * (hw * 0.5), CAB_HEIGHT + hw * 0.5, 0.0)
		roof_slope.rotation_degrees = Vector3(0.0, 0.0, -x_sign * 45.0)
		cab.add_child(roof_slope)

	var ridge := _make_box("RoofRidgeBeam", Vector3(0.12, 0.12, CAB_DEPTH + 0.08), iron_mat)
	ridge.position = Vector3(0.0, CAB_HEIGHT + hw + 0.02, 0.0)
	cab.add_child(ridge)

	# 4) 顶部铁链挂耳组件
	for z_off in [-0.36, 0.36]:
		var lug := _make_box("ChainLug_%.2f" % z_off, Vector3(0.14, 0.24, 0.08), iron_mat)
		lug.position = Vector3(0.0, CAB_HEIGHT + hw + 0.16, z_off)
		cab.add_child(lug)
		var pin := _make_cyl("ChainPin_%.2f" % z_off, 0.032, 0.18, brass_mat)
		pin.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		pin.position = Vector3(0.0, CAB_HEIGHT + hw + 0.22, z_off)
		cab.add_child(pin)

	# 5) 内部无阴影小灯罩（严禁阴影！）
	var lamp_base := _make_cyl("CeilingLampBase", 0.11, 0.05, brass_mat)
	lamp_base.position = Vector3(0.0, CAB_HEIGHT - 0.03, 0.0)
	cab.add_child(lamp_base)

	var lamp_shade := _make_cyl("CeilingLampShade", 0.09, 0.14, lens_mat)
	lamp_shade.position = Vector3(0.0, CAB_HEIGHT - 0.12, 0.0)
	lamp_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cab.add_child(lamp_shade)

	# 6) 轿厢白瓷编号牌（变体 C 异常灰厢刻意无编号，并增铺湿泥污渍）
	if not is_anomaly:
		var plaque := _make_box("CabNumberPlaque", Vector3(0.28, 0.16, 0.02), F02Mats.porcelain_plaque())
		plaque.position = Vector3(0.0, CAB_HEIGHT - 0.12, -hd - 0.01)
		cab.add_child(plaque)

		var lbl := Label3D.new()
		lbl.name = "CabNumberLabel"
		lbl.text = "%02d" % (cab_idx + 1)
		lbl.pixel_size = 0.003
		lbl.font_size = 32
		lbl.modulate = Color(0.10, 0.16, 0.24)
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.position = Vector3(0.0, CAB_HEIGHT - 0.12, -hd - 0.025)
		lbl.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		cab.add_child(lbl)
	else:
		var mud_patch := _make_box("WetMudStain", Vector3(1.15, 0.015, 1.25), F02Mats.liminal_mud_wood())
		mud_patch.position = Vector3(0.08, 0.01, -0.05)
		cab.add_child(mud_patch)

	# 7) 4 个 BoxShape3D 碰撞体（地板 + 左壁 + 右壁 + 顶盖防站阻挡）
	_add_box_collider(cab, "Col_Floor", Vector3(CAB_WIDTH, 0.24, CAB_DEPTH + 0.10), Vector3(0.0, -0.12, 0.0))
	_add_box_collider(cab, "Col_WallL", Vector3(0.12, CAB_HEIGHT, CAB_DEPTH), Vector3(-(hw - 0.06), CAB_HEIGHT * 0.5, 0.0))
	_add_box_collider(cab, "Col_WallR", Vector3(0.12, CAB_HEIGHT, CAB_DEPTH), Vector3(hw - 0.06, CAB_HEIGHT * 0.5, 0.0))
	_add_box_collider(cab, "Col_RoofCap", Vector3(CAB_WIDTH, 0.55, CAB_DEPTH), Vector3(0.0, CAB_HEIGHT + 0.32, 0.0))

	return cab

func _add_box_collider(parent: Node3D, col_name: String, size: Vector3, pos: Vector3) -> void:
	var col := CollisionShape3D.new()
	col.name = col_name
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	parent.add_child(col)

# ── 3. 门洞上方 0.35m 剪切防夹 Area3D（SafetyPocket_Pinch） ───────────────────────

func _build_safety_pinch_area() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_Pinch"
	area.monitoring = true
	area.monitorable = false

	# 在 y = 0, 4, 8, 12, 16, 20 各层门洞过梁上方 0.35m 剪切带布置防夹检测盒
	for floor_idx in range(6):
		var fy := float(floor_idx) * FLOOR_STEP_M
		var col := CollisionShape3D.new()
		col.name = "PinchZone_F%d" % floor_idx
		var shape := BoxShape3D.new()
		shape.size = Vector3(4.20, 0.35, 2.60)
		col.shape = shape
		col.position = Vector3(SHAFT_CENTER_X, fy + CAB_HEIGHT + 0.175, SHAFT_CENTER_Z)
		area.add_child(col)

	area.body_entered.connect(_on_safety_pinch_body_entered)
	add_child(area)
	_safety_area = area

func _on_safety_pinch_body_entered(body: Node3D) -> void:
	if body == null:
		return
	if body is AnimatableBody3D and String(body.name).begins_with("PaternosterCab_"):
		return
	safety_pocket_entered.emit(body)

# ── 几何辅助（全关闭多余动态阴影，严守 Forward+ 阴影预算） ────────────────────────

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
