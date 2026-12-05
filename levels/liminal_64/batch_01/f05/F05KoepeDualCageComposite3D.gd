@tool
class_name F05KoepeDualCageComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F05 · 矿井提升井架与科佩双笼对重井 (S06-09) — 镜像同步双罐笼、红白伸缩钢索、
## 联动摇台、井底 2.8m 缓冲坑安全区与 WaterBus/PressureBus 四态状态机复合体。
## Local origin (0, 0, 0) maps to F05 footprint [0..20] x [-4..32] x [0..32].

const F05Mats := preload("res://levels/liminal_64/batch_01/f05/F05Materials.gd")

signal hoist_phase_changed(phase: String, cage_a_tier_idx: int, cage_b_tier_idx: int)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum HoistPhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]
const TIER_LEVELS: Array[float] = [-4.00, 0.00, 4.00, 8.00] # L0=-4m, L1=0m, L2=+4m, L3=+8m

const CAGE_A_X: float = 7.40
const CAGE_B_X: float = 12.60
const SHAFT_CENTER_X: float = 10.00
const SHAFT_CENTER_Z: float = 16.00
const SHEAVE_TOP_Y: float = 28.00

const CAGE_W: float = 3.20
const CAGE_D: float = 3.60
const CAGE_H: float = 3.20

const TELEGRAPH_DURATION_S: float = 0.50
const STEP_DURATION_S: float = 1.80
const DWELL_DURATION_S: float = 2.00

@export_group("Variant State")
@export_enum("A_Canonical", "B_WaterBallastL3", "C_MidShaftTransfer") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					cage_a_tier = 3
					aux_gate_unlocked = false
				elif variant_mode == 2:
					cage_a_tier = 1
					aux_gate_unlocked = true
				else:
					cage_a_tier = 0
					aux_gate_unlocked = false
				mesh_changed()

@export_range(0, 3) var cage_a_tier: int = 0:
	set(v):
		var clamped := clampi(v, 0, 3)
		if cage_a_tier != clamped:
			cage_a_tier = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var aux_gate_unlocked: bool = false:
	set(v):
		if aux_gate_unlocked != v:
			aux_gate_unlocked = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与镜像约束 hoist_t ∈ [0.0, 3.0] ───────────────────────────────────
var hoist_phase: int = HoistPhase.LOCKED
var hoist_t: float = 0.0
var _target_tier: int = 0
var _step_start_t: float = 0.0
var _step_end_t: float = 0.0
var _phase_timer: float = 0.0

var _cage_a: AnimatableBody3D = null
var _cage_b: AnimatableBody3D = null
var _cable_a: MeshInstance3D = null
var _cable_b: MeshInstance3D = null
var _aux_gate_b: Node3D = null
var _aux_gate_col_b: CollisionShape3D = null
var _mid_transfer_bridge: Node3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("CageA_Body"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_target_tier = clampi(cage_a_tier, 0, 3)
	hoist_t = float(_target_tier)

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, cage_a_tier, aux_gate_unlocked]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(5.0, 0.0, 12.0)),
		to_plan(Vector3(15.0, 0.0, 12.0)),
		to_plan(Vector3(15.0, 0.0, 20.0)),
		to_plan(Vector3(5.0, 0.0, 20.0)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_cage_a = null
	_cage_b = null
	_cable_a = null
	_cable_b = null
	_aux_gate_b = null
	_aux_gate_col_b = null
	_mid_transfer_bridge = null
	_safety_area = null

	_sync_state_from_exports()
	_build_shaft_guides_and_sheaves()
	_build_twin_cages()
	_build_segmented_cables()
	_build_mid_transfer_bridge()
	_build_safety_buffer_pit()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_cage_a = get_node_or_null("CageA_Body") as AnimatableBody3D
	_cage_b = get_node_or_null("CageB_Body") as AnimatableBody3D
	if _cage_a != null:
		_cage_a.sync_to_physics = true
	if _cage_b != null:
		_cage_b.sync_to_physics = true
		_aux_gate_b = _cage_b.get_node_or_null("SafetyGateMesh") as Node3D
		_aux_gate_col_b = _cage_b.get_node_or_null("Col_SafetyGate") as CollisionShape3D
	_cable_a = get_node_or_null("CableA_Red") as MeshInstance3D
	_cable_b = get_node_or_null("CableB_White") as MeshInstance3D
	_mid_transfer_bridge = get_node_or_null("MidShaftTransferBridge") as Node3D
	_safety_area = get_node_or_null("SafetyPocket_BufferPit") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_buffer_pit_body_entered):
		_safety_area.body_entered.connect(_on_buffer_pit_body_entered)

# ── 公开总线触发接口 ──────────────────────────────────────────────────────────────

## 1. WaterBus 驱动：W2 入配重箱 -> A 升 L3 / B 沉 L0，向 F01 发射 PressureBus P3
func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	if clamped >= 2:
		_begin_hoist_to_tier(3)
		bus_output_emitted.emit("PressureBus", "P3", "F01")
	elif clamped == 0:
		_begin_hoist_to_tier(0)

## 2. PressureBus 驱动：P3 -> 双笼中层 L1/L2 错车对齐开放井中换乘桥并发射 P2->F01 & P1->F07；P1 -> 解锁副笼安全门
func apply_pressure_bus(tier: int) -> void:
	if tier >= 3:
		_begin_hoist_to_tier(1)
		bus_output_emitted.emit("PressureBus", "P2", "F01")
		bus_output_emitted.emit("PressureBus", "P1", "F07")
	elif tier == 1:
		aux_gate_unlocked = true
		_apply_gate_visual()
		hoist_phase_changed.emit(PHASE_NAMES[hoist_phase], cage_a_tier, 3 - cage_a_tier)

func _begin_hoist_to_tier(desired_tier: int) -> void:
	_target_tier = clampi(desired_tier, 0, 3)
	if _target_tier == cage_a_tier and hoist_phase == HoistPhase.LOCKED:
		return
	_phase_timer = 0.0
	_set_phase(HoistPhase.TELEGRAPH)

func _set_phase(new_phase: int) -> void:
	hoist_phase = new_phase
	hoist_phase_changed.emit(PHASE_NAMES[hoist_phase], cage_a_tier, 3 - cage_a_tier)

# ── 四态确定性物理步进（严格镜像 hoist_t / 3.0 - hoist_t，v_peak = 2.78 m/s <= 3.0 m/s） ─

func _physics_process(delta: float) -> void:
	match hoist_phase:
		HoistPhase.LOCKED:
			pass
		HoistPhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_step_start_t = hoist_t
				var step_dir := 1.0 if float(_target_tier) > hoist_t else -1.0
				_step_end_t = clampf(round(hoist_t) + step_dir, 0.0, 3.0)
				_set_phase(HoistPhase.STEP_TRANSIT)
		HoistPhase.STEP_TRANSIT:
			_phase_timer += delta
			var u := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var s := _trapezoidal_ease(u)
			hoist_t = lerpf(_step_start_t, _step_end_t, s)
			_apply_transforms()
			if u >= 1.0:
				hoist_t = _step_end_t
				cage_a_tier = clampi(int(round(hoist_t)), 0, 3)
				_apply_transforms()
				_phase_timer = 0.0
				_set_phase(HoistPhase.DWELL_LOCK)
		HoistPhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				if cage_a_tier != _target_tier:
					_set_phase(HoistPhase.TELEGRAPH)
				else:
					_set_phase(HoistPhase.LOCKED)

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
	var y_a := -4.0 + hoist_t * 4.0
	var y_b := -4.0 + (3.0 - hoist_t) * 4.0

	if _cage_a != null:
		_cage_a.position = Vector3(CAGE_A_X, y_a, SHAFT_CENTER_Z)
	if _cage_b != null:
		_cage_b.position = Vector3(CAGE_B_X, y_b, SHAFT_CENTER_Z)

	# 红白分段主提升钢索实时伸缩（连至天轮 y=28.0m）
	if _cable_a != null and _cable_a.mesh is CylinderMesh:
		var top_a := y_a + CAGE_H + 0.35
		var len_a := maxf(0.5, SHEAVE_TOP_Y - top_a)
		(_cable_a.mesh as CylinderMesh).height = len_a
		_cable_a.position = Vector3(CAGE_A_X, top_a + len_a * 0.5, SHAFT_CENTER_Z)

	if _cable_b != null and _cable_b.mesh is CylinderMesh:
		var top_b := y_b + CAGE_H + 0.35
		var len_b := maxf(0.5, SHEAVE_TOP_Y - top_b)
		(_cable_b.mesh as CylinderMesh).height = len_b
		_cable_b.position = Vector3(CAGE_B_X, top_b + len_b * 0.5, SHAFT_CENTER_Z)

	if _mid_transfer_bridge != null:
		var aligned_mid := (absf(hoist_t - 1.0) < 0.15 or absf(hoist_t - 2.0) < 0.15)
		_mid_transfer_bridge.visible = aligned_mid

	_apply_gate_visual()

func _apply_gate_visual() -> void:
	if _aux_gate_b != null:
		_aux_gate_b.position.y = 2.65 if aux_gate_unlocked else 1.25
	if _aux_gate_col_b != null:
		_aux_gate_col_b.disabled = aux_gate_unlocked

# ── 1. 井筒罐道隔梁与顶部双天轮 ──────────────────────────────────────────────────

func _build_shaft_guides_and_sheaves() -> void:
	var truss := F05Mats.soot_steel_truss()
	var brass := F05Mats.brass_bell()

	var grp := Node3D.new()
	grp.name = "KoepeGuidesAndSheaves"
	add_child(grp)

	# 中央 0.5m 实心罐道隔梁
	var divider := _make_box("CenterShaftDivider", Vector3(0.50, 32.0, 4.0), truss)
	divider.position = Vector3(SHAFT_CENTER_X, 11.0, SHAFT_CENTER_Z)
	grp.add_child(divider)

	# 左右双天轮（y=28.0m）
	for sx in [CAGE_A_X, CAGE_B_X]:
		var wheel := _make_cyl("HeadframeSheave_%.1f" % sx, 2.20, 0.36, truss)
		wheel.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		wheel.position = Vector3(sx, SHEAVE_TOP_Y, SHAFT_CENTER_Z)
		grp.add_child(wheel)

		var hub := _make_cyl("SheaveHub_%.1f" % sx, 0.42, 0.56, brass)
		hub.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		hub.position = Vector3(sx, SHEAVE_TOP_Y, SHAFT_CENTER_Z)
		grp.add_child(hub)

# ── 2. 镜像双罐笼（CageA_Body / CageB_Body，每笼 5 面 BoxShape3D + 0.5m 箱底 + 联动摇台） ─

func _build_twin_cages() -> void:
	_cage_a = _create_single_cage("CageA_Body", "A", CAGE_A_X, false)
	_cage_b = _create_single_cage("CageB_Body", "B", CAGE_B_X, true)
	add_child(_cage_a)
	add_child(_cage_b)

func _create_single_cage(body_name: String, tag: String, x_pos: float, is_aux: bool) -> AnimatableBody3D:
	var truss := F05Mats.soot_steel_truss()
	var pine := F05Mats.pine_plank()
	var edge := F05Mats.bright_steel_edge()
	var brass := F05Mats.brass_bell()
	var porcelain := F05Mats.porcelain_sign()
	var lens := F05Mats.carbide_lamp_lens()

	var body := AnimatableBody3D.new()
	body.name = body_name
	body.sync_to_physics = true
	body.position = Vector3(x_pos, -4.0, SHAFT_CENTER_Z)

	var hw := CAGE_W * 0.5
	var hd := CAGE_D * 0.5

	# 1) 0.50m 实心钢箱底盘 + 防滑松木甲板（顶面齐平 y=0.0）
	var chassis := _make_box("SteelChassis", Vector3(CAGE_W, 0.50, CAGE_D), truss)
	chassis.position = Vector3(0.0, -0.25, 0.0)
	body.add_child(chassis)

	var deck := _make_box("TimberDeck", Vector3(CAGE_W - 0.16, 0.08, CAGE_D - 0.16), pine)
	deck.position = Vector3(0.0, 0.01, 0.0)
	body.add_child(deck)

	# 2) 前后联动摇台（RockerPlatform_N / S）
	for z_sign in [-1.0, 1.0]:
		var rocker := _make_box("RockerPlatform_%d" % int(z_sign), Vector3(CAGE_W - 0.30, 0.08, 0.42), edge)
		rocker.position = Vector3(0.0, -0.02, z_sign * (hd + 0.18))
		rocker.rotation_degrees = Vector3(z_sign * 8.0, 0.0, 0.0)
		body.add_child(rocker)

	# 3) 格构铁笼壁（四角钢柱 + 左右格构护栏 + 顶部可站钢顶板）
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var post := _make_box("CornerPost_%d_%d" % [int(sx), int(sz)], Vector3(0.14, CAGE_H, 0.14), truss)
			post.position = Vector3(sx * (hw - 0.07), CAGE_H * 0.5, sz * (hd - 0.07))
			body.add_child(post)

		# 左右格构横梁与竖肋
		for ry in [0.95, 1.95, CAGE_H - 0.12]:
			var bar := _make_box("SideBar_%d_%.2f" % [int(sx), ry], Vector3(0.10, 0.10, CAGE_D - 0.14), truss)
			bar.position = Vector3(sx * (hw - 0.07), ry, 0.0)
			body.add_child(bar)

		var side_plate := _make_box("SideKickPlate_%d" % int(sx), Vector3(0.08, 0.90, CAGE_D - 0.16), truss)
		side_plate.position = Vector3(sx * (hw - 0.07), 0.45, 0.0)
		body.add_child(side_plate)

	# 笼顶钢板 + 高对比亮钢边（允许解锁副笼安全门后跨笼顶通行）
	var roof := _make_box("CageRoofDeck", Vector3(CAGE_W, 0.18, CAGE_D), truss)
	roof.position = Vector3(0.0, CAGE_H + 0.09, 0.0)
	body.add_child(roof)

	var roof_rim := _make_box("CageRoofEdge", Vector3(CAGE_W + 0.06, 0.06, CAGE_D + 0.06), edge)
	roof_rim.position = Vector3(0.0, CAGE_H + 0.20, 0.0)
	body.add_child(roof_rim)

	# 顶部拉索吊环 + 无阴影电石顶灯罩 + 白瓷 A/B 铭牌
	var shackle := _make_cyl("HoistShackle", 0.18, 0.38, brass)
	shackle.position = Vector3(0.0, CAGE_H + 0.35, 0.0)
	body.add_child(shackle)

	var lamp := _make_cyl("CarbideRoofLamp", 0.12, 0.14, lens)
	lamp.position = Vector3(0.0, CAGE_H - 0.10, 0.0)
	body.add_child(lamp)

	var plaque := _make_box("CagePlaque", Vector3(0.42, 0.26, 0.03), porcelain)
	plaque.position = Vector3(0.0, CAGE_H - 0.28, -hd - 0.02)
	body.add_child(plaque)

	var lbl := Label3D.new()
	lbl.name = "CageLabel"
	lbl.text = "CAGE %s" % tag
	lbl.pixel_size = 0.0028
	lbl.font_size = 28
	lbl.modulate = Color(0.10, 0.14, 0.20)
	lbl.outline_size = 0
	lbl.shaded = false
	lbl.position = Vector3(0.0, CAGE_H - 0.28, -hd - 0.04)
	lbl.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	body.add_child(lbl)

	# 可动安全门（副笼 B 随 aux_gate_unlocked 升降开合）
	var gate_mesh := _make_box("SafetyGateMesh", Vector3(CAGE_W - 0.32, 2.20, 0.08), brass if is_aux else truss)
	gate_mesh.position = Vector3(0.0, 1.25, -hd + 0.06)
	body.add_child(gate_mesh)
	if is_aux:
		_aux_gate_b = gate_mesh

	# 5 面 BoxShape3D 碰撞体（底盘 + 左壁 + 右壁 + 顶板 + 安全门）
	_add_box_col(body, "Col_Floor", Vector3(CAGE_W, 0.54, CAGE_D + 0.30), Vector3(0.0, -0.27, 0.0))
	_add_box_col(body, "Col_WallL", Vector3(0.14, CAGE_H, CAGE_D), Vector3(-(hw - 0.07), CAGE_H * 0.5, 0.0))
	_add_box_col(body, "Col_WallR", Vector3(0.14, CAGE_H, CAGE_D), Vector3(hw - 0.07, CAGE_H * 0.5, 0.0))
	_add_box_col(body, "Col_Roof", Vector3(CAGE_W, 0.22, CAGE_D), Vector3(0.0, CAGE_H + 0.11, 0.0))
	var gate_col := _add_box_col(body, "Col_SafetyGate", Vector3(CAGE_W - 0.32, 2.20, 0.12), Vector3(0.0, 1.25, -hd + 0.06))
	if is_aux:
		_aux_gate_col_b = gate_col

	return body

func _add_box_col(parent: Node3D, col_name: String, size: Vector3, pos: Vector3) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	col.name = col_name
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	parent.add_child(col)
	return col

# ── 3. 红/白分段钢索（红连 A、白连 B，实时伸缩） ────────────────────────────────────

func _build_segmented_cables() -> void:
	_cable_a = _make_cyl("CableA_Red", 0.065, 20.0, F05Mats.cable_red())
	_cable_a.position = Vector3(CAGE_A_X, 14.0, SHAFT_CENTER_Z)
	add_child(_cable_a)

	_cable_b = _make_cyl("CableB_White", 0.065, 20.0, F05Mats.cable_white())
	_cable_b.position = Vector3(CAGE_B_X, 14.0, SHAFT_CENTER_Z)
	add_child(_cable_b)

# ── 4. 井中换乘桥（L1/L2 错车对齐时开放） ──────────────────────────────────────────

func _build_mid_transfer_bridge() -> void:
	var bridge := StaticBody3D.new()
	bridge.name = "MidShaftTransferBridge"
	bridge.position = Vector3(SHAFT_CENTER_X, 3.6, SHAFT_CENTER_Z)

	var deck := _make_box("TransferDeck", Vector3(2.40, 0.20, 2.20), F05Mats.bright_steel_edge())
	bridge.add_child(deck)
	_add_box_col(bridge, "Col_TransferDeck", Vector3(2.40, 0.24, 2.20), Vector3.ZERO)

	add_child(bridge)
	_mid_transfer_bridge = bridge

# ── 5. 井底 2.8m 缓冲坑逃生壁龛 Area3D（SafetyPocket_BufferPit） ────────────────────

func _build_safety_buffer_pit() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_BufferPit"
	area.position = Vector3(SHAFT_CENTER_X, -4.00, SHAFT_CENTER_Z)
	area.monitoring = true
	area.monitorable = false

	var col := CollisionShape3D.new()
	col.name = "BufferPitZone"
	var shape := BoxShape3D.new()
	shape.size = Vector3(9.20, 2.80, 4.40)
	col.shape = shape
	area.add_child(col)

	area.body_entered.connect(_on_buffer_pit_body_entered)
	add_child(area)
	_safety_area = area

func _on_buffer_pit_body_entered(body: Node3D) -> void:
	if body == null or body == _cage_a or body == _cage_b:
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
