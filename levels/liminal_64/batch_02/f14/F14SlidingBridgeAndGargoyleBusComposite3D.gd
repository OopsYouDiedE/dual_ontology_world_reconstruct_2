@tool
class_name F14SlidingBridgeAndGargoyleBusComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F14 · 室外飞扶壁斜脊与滴水兽断桥 (S04-02，36×24×16m) — E2 双段配重滑动石桥、
## 红铜配重水斗、滴水兽青铜泄水闸与水幕、坠落捕获安全区与四总线状态机复合体。
## Local origin (0, 0, 0) maps to F14 footprint [0..36] x [-4..24] x [0..16].

const F14Mats := preload("res://levels/liminal_64/batch_02/f14/F14Materials.gd")

signal bridge_phase_changed(phase: String, slot_idx: int, spouting: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum BridgePhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const BRIDGE_SLOTS_X: Array[float] = [12.00, 16.00, 20.00] # G0 / G1(+4m) / G2(+8m)
const BUCKET_SLOTS_Y: Array[float] = [12.20, 10.40, 8.60] # 反向升降 3.6m

const BRIDGE_Y: float = 8.00
const BRIDGE_Z: float = 10.50
const BUCKET_X: float = 14.50
const BUCKET_Z: float = 13.80

const TELEGRAPH_DURATION_S: float = 0.50
const STEP_DURATION_S: float = 2.00
const DWELL_DURATION_S: float = 2.20

@export_group("Variant State")
@export_enum("A_Canonical", "B_FloodPeakBridgeG2", "C_CollapsedArchVoid") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					bridge_slot = 2
					gargoyle_spouting = true
					water_tier = 3
				elif variant_mode == 2:
					bridge_slot = 0
					gargoyle_spouting = false
					water_tier = 0
				else:
					bridge_slot = 0
					gargoyle_spouting = false
					water_tier = 0
				mesh_changed()

@export_range(0, 2) var bridge_slot: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if bridge_slot != clamped:
			bridge_slot = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var gargoyle_spouting: bool = false:
	set(v):
		if gargoyle_spouting != v:
			gargoyle_spouting = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_range(0, 3) var water_tier: int = 0:
	set(v):
		var clamped := clampi(v, 0, 3)
		if water_tier != clamped:
			water_tier = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("Runtime Bus State")
@export_range(0, 3, 1) var pressure_tier: int = 0

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var bridge_phase: int = BridgePhase.LOCKED
var _phase_timer: float = 0.0
var _target_slot: int = 0
var _emit_bus_value_on_finish: String = ""

var _start_bridge_x: float = 12.00
var _end_bridge_x: float = 12.00
var _current_bridge_x: float = 12.00
var _start_bucket_y: float = 12.20
var _end_bucket_y: float = 12.20
var _current_bucket_y: float = 12.20

var _bridge_body: AnimatableBody3D = null
var _bucket_body: AnimatableBody3D = null
var _spout_jet: MeshInstance3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("CounterweightStoneBridgeBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_target_slot = clampi(bridge_slot, 0, 2)
	_current_bridge_x = BRIDGE_SLOTS_X[_target_slot]
	_current_bucket_y = BUCKET_SLOTS_Y[_target_slot]

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, bridge_slot, gargoyle_spouting, water_tier]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(8.0, 0.0, 8.0)),
		to_plan(Vector3(26.0, 0.0, 8.0)),
		to_plan(Vector3(26.0, 0.0, 15.0)),
		to_plan(Vector3(8.0, 0.0, 15.0)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_bridge_body = null
	_bucket_body = null
	_spout_jet = null
	_safety_area = null

	_sync_state_from_exports()
	_build_bridge_rails_and_gargoyle()
	_build_counterweight_stone_bridge()
	_build_copper_water_bucket()
	_build_safety_pocket_abyss_catch()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_bridge_body = get_node_or_null("CounterweightStoneBridgeBody") as AnimatableBody3D
	_bucket_body = get_node_or_null("CopperWaterBucketBody") as AnimatableBody3D
	if _bridge_body != null:
		_bridge_body.sync_to_physics = true
	if _bucket_body != null:
		_bucket_body.sync_to_physics = true
	_spout_jet = get_node_or_null("GargoyleSpoutJet") as MeshInstance3D
	_safety_area = get_node_or_null("SafetyPocket_AbyssCatch") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_abyss_body_entered):
		_safety_area.body_entered.connect(_on_safety_abyss_body_entered)

# ── 四总线公开触发接口 ────────────────────────────────────────────────────────────

## 1. WaterBus 驱动：W2 推石桥至 G1(16m) 开喷水并发射 W2->F15；W0 退回 G0(12m) 关喷水并发射 W0->F15
func apply_water_bus(tier: int) -> void:
	water_tier = clampi(tier, 0, 3)
	if water_tier >= 2:
		gargoyle_spouting = true
		_begin_bridge_transition(1, "W2")
	elif water_tier <= 0:
		gargoyle_spouting = false
		_begin_bridge_transition(0, "")
		bus_output_emitted.emit("WaterBus", "W0", "F15")

## 2. PressureBus 驱动：记录 pressure_tier
func apply_pressure_bus(tier: int) -> void:
	pressure_tier = clampi(tier, 0, 3)

## 3. OpticPulse 驱动：F12 非空光脉冲 -> 石桥全伸 G2(20m) 开喷水，到位向 F15 发射洪峰 W3
func apply_optic_pulse(pulse: String) -> void:
	if pulse.is_empty():
		return
	if bridge_phase != BridgePhase.LOCKED:
		return
	gargoyle_spouting = true
	_begin_bridge_transition(2, "W3")

## 4. ClockPulse 驱动：F13 CLK_4 拉索脉冲 -> 石桥全伸 G2(20m) 开喷水，到位向 F15 发射洪峰 W3
func apply_clock_pulse(pulse: String) -> void:
	if pulse != "CLK_4":
		return
	if bridge_phase != BridgePhase.LOCKED:
		return
	gargoyle_spouting = true
	_begin_bridge_transition(2, "W3")

func _begin_bridge_transition(desired_slot: int, emit_water_val: String) -> void:
	_target_slot = clampi(desired_slot, 0, 2)
	_emit_bus_value_on_finish = emit_water_val
	_start_bridge_x = _current_bridge_x
	_end_bridge_x = BRIDGE_SLOTS_X[_target_slot]
	_start_bucket_y = _current_bucket_y
	_end_bucket_y = BUCKET_SLOTS_Y[_target_slot]
	_phase_timer = 0.0
	_set_phase(BridgePhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	bridge_phase = new_phase
	bridge_phase_changed.emit(PHASE_NAMES[bridge_phase], bridge_slot, gargoyle_spouting)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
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
			_current_bridge_x = lerpf(_start_bridge_x, _end_bridge_x, s)
			_current_bucket_y = lerpf(_start_bucket_y, _end_bucket_y, s)
			_apply_transforms()
			if u >= 1.0:
				bridge_slot = _target_slot
				_current_bridge_x = _end_bridge_x
				_current_bucket_y = _end_bucket_y
				_apply_transforms()
				if not _emit_bus_value_on_finish.is_empty():
					var val := _emit_bus_value_on_finish
					_emit_bus_value_on_finish = ""
					bus_output_emitted.emit("WaterBus", val, "F15")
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
	if _bridge_body == null:
		_rebind_existing_nodes()
	if _bridge_body != null:
		_bridge_body.position = Vector3(_current_bridge_x, BRIDGE_Y, BRIDGE_Z)
	if _bucket_body != null:
		_bucket_body.position = Vector3(BUCKET_X, _current_bucket_y, BUCKET_Z)
	if _spout_jet != null:
		_spout_jet.visible = gargoyle_spouting

# ── 1. 滑轨、尖塔滑轮与滴水兽青铜闸嘴 + 透明水幕 ────────────────────────────────────

func _build_bridge_rails_and_gargoyle() -> void:
	var iron := F14Mats.oxidized_lead_iron()
	var brass := F14Mats.brass_pulley_clasp()
	var bronze := F14Mats.bronze_gargoyle()
	var water := F14Mats.channel_flood_water()

	var grp := Node3D.new()
	grp.name = "GargoyleBridgeHardware"
	add_child(grp)

	# 滑动石桥底部铸铁导轨
	for z_off in [-0.68, 0.68]:
		var rail := _make_box("BridgeSlideRail_%.2f" % z_off, Vector3(14.0, 0.18, 0.16), iron)
		rail.position = Vector3(15.0, BRIDGE_Y - 0.62, BRIDGE_Z + z_off)
		grp.add_child(rail)

	# 尖塔顶部黄铜定滑轮
	var pulley := _make_cyl("BucketTopPulley", 0.42, 0.22, brass)
	pulley.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	pulley.position = Vector3(BUCKET_X, 14.8, BUCKET_Z)
	grp.add_child(pulley)

	# 青铜滴水兽闸嘴（位于断桥上方 y=11.4m）
	var snout := _make_box("BronzeGargoyleSpout", Vector3(0.65, 0.55, 1.45), bronze)
	snout.position = Vector3(18.0, 11.4, BRIDGE_Z - 1.2)
	grp.add_child(snout)

	var valve_ring := _make_cyl("GargoyleValveCollar", 0.28, 0.24, brass)
	valve_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	valve_ring.position = Vector3(18.0, 11.4, BRIDGE_Z - 0.55)
	grp.add_child(valve_ring)

	# 向下喷出的 W2/W3 透明水幕（封锁下道，cast_shadow = OFF）
	var jet := _make_cyl("GargoyleSpoutJet", 0.34, 7.2, water)
	jet.position = Vector3(18.0, 7.6, BRIDGE_Z - 0.35)
	jet.visible = gargoyle_spouting
	add_child(jet)
	_spout_jet = jet

# ── 2. CounterweightStoneBridgeBody（E2=+8m 双段配重滑动石桥 + 50mm 倒角 + Coyote Ledge） ─

func _build_counterweight_stone_bridge() -> void:
	var stone := F14Mats.warm_gray_buttress_stone()
	var slate := F14Mats.wet_slate_ridge()
	var coping := F14Mats.sun_bleached_coping()
	var iron := F14Mats.oxidized_lead_iron()

	var body := AnimatableBody3D.new()
	body.name = "CounterweightStoneBridgeBody"
	body.sync_to_physics = true
	body.position = Vector3(_current_bridge_x, BRIDGE_Y, BRIDGE_Z)

	var bl := 8.00
	var bw := 1.60

	# 双段石砌主梁 + 雨湿石板踏面（顶面齐平 y=0.0）
	var beam := _make_box("StoneBridgeBeam", Vector3(bl, 0.52, bw - 0.12), stone)
	beam.position = Vector3(0.0, -0.32, 0.0)
	body.add_child(beam)

	var tread := _make_box("WetSlateTread", Vector3(bl, 0.10, bw - 0.20), slate)
	tread.position = Vector3(0.0, -0.05, 0.0)
	body.add_child(tread)

	# 50mm 日晒泛白石沿倒角压顶（南北双侧 + 东西端头跳缘）
	for z_sign in [-1.0, 1.0]:
		var edge := _make_box("BleachedCoping_%d" % int(z_sign), Vector3(bl, 0.08, 0.16), coping)
		edge.position = Vector3(0.0, 0.01, z_sign * (bw * 0.5 - 0.08))
		body.add_child(edge)

	for x_sign in [-1.0, 1.0]:
		var end_lip := _make_box("EndCopingLip_%d" % int(x_sign), Vector3(0.18, 0.08, bw), coping)
		end_lip.position = Vector3(x_sign * (bl * 0.5 - 0.09), 0.01, 0.0)
		body.add_child(end_lip)

	var tie_bar := _make_box("IronUnderTie", Vector3(bl - 0.4, 0.12, bw - 0.36), iron)
	tie_bar.position = Vector3(0.0, -0.60, 0.0)
	body.add_child(tie_bar)

	# 含 0.25m Coyote Ledge 的宽容碰撞体（bl + 0.50m）
	var col := CollisionShape3D.new()
	col.name = "Col_StoneBridgeCoyote"
	var shape := BoxShape3D.new()
	shape.size = Vector3(bl + 0.50, 0.65, bw + 0.10)
	col.shape = shape
	col.position = Vector3(0.0, -0.325, 0.0)
	body.add_child(col)

	add_child(body)
	_bridge_body = body

# ── 3. CopperWaterBucketBody（悬吊红铜配重水斗，反向升降 3.6m） ───────────────────────

func _build_copper_water_bucket() -> void:
	var copper := F14Mats.copper_water_bucket()
	var iron := F14Mats.oxidized_lead_iron()
	var brass := F14Mats.brass_pulley_clasp()

	var body := AnimatableBody3D.new()
	body.name = "CopperWaterBucketBody"
	body.sync_to_physics = true
	body.position = Vector3(BUCKET_X, _current_bucket_y, BUCKET_Z)

	var drum := _make_cyl("CopperBucketDrum", 0.78, 1.45, copper)
	body.add_child(drum)

	for hy in [-0.45, 0.45]:
		var hoop := _make_cyl("IronHoop_%.2f" % hy, 0.82, 0.10, iron)
		hoop.position = Vector3(0.0, hy, 0.0)
		body.add_child(hoop)

	var yoke := _make_box("BrassSuspensionYoke", Vector3(1.65, 0.14, 0.18), brass)
	yoke.position = Vector3(0.0, 0.92, 0.0)
	body.add_child(yoke)

	var col := CollisionShape3D.new()
	col.name = "Col_CopperBucket"
	var shape := CylinderShape3D.new()
	shape.radius = 0.82
	shape.height = 1.55
	col.shape = shape
	body.add_child(col)

	add_child(body)
	_bucket_body = body

# ── 4. 下方坠落捕获安全区 Area3D（SafetyPocket_AbyssCatch） ─────────────────────────

func _build_safety_pocket_abyss_catch() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_AbyssCatch"
	area.monitoring = true
	area.monitorable = false

	var col := CollisionShape3D.new()
	col.name = "AbyssCatchVolume"
	var shape := BoxShape3D.new()
	shape.size = Vector3(16.0, 2.0, 8.0)
	col.shape = shape
	col.position = Vector3(18.0, 2.0, BRIDGE_Z)
	area.add_child(col)

	area.body_entered.connect(_on_safety_abyss_body_entered)
	add_child(area)
	_safety_area = area

func _on_safety_abyss_body_entered(body: Node3D) -> void:
	if body == null or body == _bridge_body or body == _bucket_body:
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
	cm.radial_segments = 16
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
