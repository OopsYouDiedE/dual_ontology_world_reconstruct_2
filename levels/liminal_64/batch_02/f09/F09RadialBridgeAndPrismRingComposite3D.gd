@tool
class_name F09RadialBridgeAndPrismRingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F09 · 穹顶同心环阅览厅 (S03-02，36×36×24m) — E1 径向伸缩天桥、E3 穹顶 8 分度分光镜环、
## E0 内环书架夹壁密道、梯底防夹区与四总线确定性状态机复合体。
## Local origin (0, 0, 0) maps to F09 footprint [0..36] x [-4..24] x [0..36], center at (18, 0, 18).

const F09Mats := preload("res://levels/liminal_64/batch_02/f09/F09Materials.gd")

signal bridge_phase_changed(phase: String, tier: int, shelf_open: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum BridgePhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]

const HALL_CENTER_X: float = 18.00
const HALL_CENTER_Z: float = 18.00
const BRIDGE_Y: float = 4.00
const BRIDGE_Z_TIERS: Array[float] = [8.00, 12.00, 16.00] # R0 / R1(+4m) / R2(+8m)

const PRISM_RING_Y: float = 14.00
const PRISM_RING_R: float = 6.20
const PRISM_STEP_RAD: float = TAU / 8.0 # 45 deg per OpticPulse

const SHELF_CLOSED_X: float = 18.00
const SHELF_OPEN_X: float = 20.40 # 侧移 2.4m
const SHELF_Z: float = 11.80

const TELEGRAPH_DURATION_S: float = 0.50
const STEP_DURATION_S: float = 2.00
const DWELL_DURATION_S: float = 2.40

@export_group("Variant State")
@export_enum("A_Canonical", "B_OpticBridgeExtended", "C_WhisperingResonanceShatter") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					bridge_tier = 1
					prism_index = 2
					secret_bookshelf_open = true
					resonance_shattered = false
				elif variant_mode == 2:
					bridge_tier = 0
					prism_index = 5
					secret_bookshelf_open = false
					resonance_shattered = true
				else:
					bridge_tier = 0
					prism_index = 0
					secret_bookshelf_open = false
					resonance_shattered = false
				mesh_changed()

@export_range(0, 2) var bridge_tier: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if bridge_tier != clamped:
			bridge_tier = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export_range(0, 7) var prism_index: int = 0:
	set(v):
		var clamped := posmod(v, 8)
		if prism_index != clamped:
			prism_index = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var secret_bookshelf_open: bool = false:
	set(v):
		if secret_bookshelf_open != v:
			secret_bookshelf_open = v
			if Engine.is_editor_hint():
				mesh_changed()

@export var resonance_shattered: bool = false:
	set(v):
		if resonance_shattered != v:
			resonance_shattered = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("Runtime Bus State")
@export_range(0, 3, 1) var pressure_tier: int = 1

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var bridge_phase: int = BridgePhase.LOCKED
var _phase_timer: float = 0.0
var _target_tier: int = 0
var _target_prism_index: int = 0
var _emit_optic_e_on_finish: bool = false

var _start_bridge_z: float = 8.00
var _end_bridge_z: float = 8.00
var _current_bridge_z: float = 8.00
var _start_prism_angle: float = 0.0
var _end_prism_angle: float = 0.0
var _current_prism_angle: float = 0.0
var _current_shelf_x: float = SHELF_CLOSED_X
var _target_shelf_x: float = SHELF_CLOSED_X

var _bridge_body: AnimatableBody3D = null
var _prism_ring: AnimatableBody3D = null
var _shelf_gate: AnimatableBody3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("RadialTelescopingBridgeBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_target_tier = clampi(bridge_tier, 0, 2)
	_target_prism_index = posmod(prism_index, 8)
	_current_bridge_z = BRIDGE_Z_TIERS[_target_tier]
	_current_prism_angle = float(_target_prism_index) * PRISM_STEP_RAD
	_current_shelf_x = SHELF_OPEN_X if secret_bookshelf_open else SHELF_CLOSED_X
	_target_shelf_x = _current_shelf_x

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, bridge_tier, prism_index, secret_bookshelf_open, resonance_shattered]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(6.0, 0.0, 6.0)),
		to_plan(Vector3(30.0, 0.0, 6.0)),
		to_plan(Vector3(30.0, 0.0, 30.0)),
		to_plan(Vector3(6.0, 0.0, 30.0)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_bridge_body = null
	_prism_ring = null
	_shelf_gate = null
	_safety_area = null

	_sync_state_from_exports()
	_build_fixed_tracks()
	_build_radial_telescoping_bridge()
	_build_dome_prism_ring()
	_build_inner_bookshelf_gate()
	_build_safety_pocket_book_ladder()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_bridge_body = get_node_or_null("RadialTelescopingBridgeBody") as AnimatableBody3D
	_prism_ring = get_node_or_null("DomePrismRingBody") as AnimatableBody3D
	_shelf_gate = get_node_or_null("InnerBookshelfGateBody") as AnimatableBody3D
	for b in [_bridge_body, _prism_ring, _shelf_gate]:
		if b != null:
			b.sync_to_physics = true
	_safety_area = get_node_or_null("SafetyPocket_BookLadder") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_ladder_body_entered):
		_safety_area.body_entered.connect(_on_safety_ladder_body_entered)

# ── 四总线公开触发接口 ────────────────────────────────────────────────────────────

## 1. OpticPulse 驱动：非空且非 P0 锁死时，天桥伸至 R1(+4m)、分光镜环步进 +45°，到位发射 OPT_E->F10
func apply_optic_pulse(pulse: String) -> void:
	if pulse.is_empty():
		return
	if pressure_tier <= 0:
		return
	if bridge_phase != BridgePhase.LOCKED:
		return
	_target_tier = 1
	_target_prism_index = posmod(prism_index + 1, 8)
	_emit_optic_e_on_finish = true
	_start_bridge_z = _current_bridge_z
	_end_bridge_z = BRIDGE_Z_TIERS[_target_tier]
	_start_prism_angle = _current_prism_angle
	_end_prism_angle = _current_prism_angle + PRISM_STEP_RAD
	_phase_timer = 0.0
	_set_phase(BridgePhase.TELEGRAPH)

## 2. ClockPulse 驱动：CLK_4 切换内环书架夹壁密道开合并向 F11 发射 PressureBus P1
func apply_clock_pulse(pulse: String) -> void:
	if pulse != "CLK_4":
		return
	secret_bookshelf_open = not secret_bookshelf_open
	_target_shelf_x = SHELF_OPEN_X if secret_bookshelf_open else SHELF_CLOSED_X
	bridge_phase_changed.emit(PHASE_NAMES[bridge_phase], bridge_tier, secret_bookshelf_open)
	bus_output_emitted.emit("PressureBus", "P1", "F11")

## 3. PressureBus 驱动：记录 pressure_tier；P0 泄压强制缩回 R0 锁死并发射 OPT_0->F10
func apply_pressure_bus(tier: int) -> void:
	pressure_tier = clampi(tier, 0, 3)
	if pressure_tier <= 0:
		_target_tier = 0
		_target_prism_index = prism_index
		_emit_optic_e_on_finish = false
		_start_bridge_z = _current_bridge_z
		_end_bridge_z = BRIDGE_Z_TIERS[0]
		_start_prism_angle = _current_prism_angle
		_end_prism_angle = _current_prism_angle
		_phase_timer = 0.0
		_set_phase(BridgePhase.TELEGRAPH)
		bus_output_emitted.emit("OpticPulse", "OPT_0", "F10")

func _set_phase(new_phase: int) -> void:
	bridge_phase = new_phase
	bridge_phase_changed.emit(PHASE_NAMES[bridge_phase], bridge_tier, secret_bookshelf_open)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	# 内环书架密道平滑侧移 2.4m
	if not is_equal_approx(_current_shelf_x, _target_shelf_x):
		_current_shelf_x = move_toward(_current_shelf_x, _target_shelf_x, 1.5 * delta)
		if _shelf_gate != null:
			_shelf_gate.position.x = _current_shelf_x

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
			_current_bridge_z = lerpf(_start_bridge_z, _end_bridge_z, s)
			_current_prism_angle = lerpf(_start_prism_angle, _end_prism_angle, s)
			_apply_transforms()
			if u >= 1.0:
				bridge_tier = _target_tier
				prism_index = _target_prism_index
				_current_bridge_z = _end_bridge_z
				_current_prism_angle = float(prism_index) * PRISM_STEP_RAD
				_apply_transforms()
				if _emit_optic_e_on_finish:
					_emit_optic_e_on_finish = false
					bus_output_emitted.emit("OpticPulse", "OPT_E", "F10")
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
	if _bridge_body != null:
		_bridge_body.position = Vector3(HALL_CENTER_X, BRIDGE_Y, _current_bridge_z)
	if _prism_ring != null:
		_prism_ring.position = Vector3(HALL_CENTER_X, PRISM_RING_Y, HALL_CENTER_Z)
		_prism_ring.rotation = Vector3(0.0, _current_prism_angle, 0.0)
	if _shelf_gate != null:
		_shelf_gate.position = Vector3(_current_shelf_x, 1.70, SHELF_Z)

# ── 1. 径向滑轨与书架气动导轨 ─────────────────────────────────────────────────────

func _build_fixed_tracks() -> void:
	var iron := F09Mats.black_cast_iron()
	var brass := F09Mats.brass_pneumatic()

	var grp := Node3D.new()
	grp.name = "ReadingHallTracks"
	add_child(grp)

	for x_off in [-1.35, 1.35]:
		var rail := _make_box("BridgeSlideRail_%.2f" % x_off, Vector3(0.18, 0.20, 14.0), iron)
		rail.position = Vector3(HALL_CENTER_X + x_off, BRIDGE_Y - 0.42, 12.0)
		grp.add_child(rail)

	var shelf_track := _make_box("BookshelfBrassTrack", Vector3(6.2, 0.08, 0.24), brass)
	shelf_track.position = Vector3(19.2, 0.04, SHELF_Z)
	grp.add_child(shelf_track)

# ── 2. RadialTelescopingBridgeBody（E1=+4m 径向伸缩天桥，R0/R1/R2 每档 4m） ─────────

func _build_radial_telescoping_bridge() -> void:
	var iron := F09Mats.black_cast_iron()
	var cork := F09Mats.cork_quiet_floor()
	var marble := F09Mats.pale_marble_coping()
	var brass := F09Mats.brass_pneumatic()

	var body := AnimatableBody3D.new()
	body.name = "RadialTelescopingBridgeBody"
	body.sync_to_physics = true
	body.position = Vector3(HALL_CENTER_X, BRIDGE_Y, _current_bridge_z)

	var bw := 2.60
	var bl := 8.00

	var girder := _make_box("RadialBoxGirder", Vector3(bw - 0.20, 0.38, bl), iron)
	girder.position = Vector3(0.0, -0.27, 0.0)
	body.add_child(girder)

	var deck := _make_box("CorkBridgeDeck", Vector3(bw, 0.12, bl), cork)
	deck.position = Vector3(0.0, -0.06, 0.0)
	body.add_child(deck)

	for x_sign in [-1.0, 1.0]:
		var edge := _make_box("MarbleEdge_%d" % int(x_sign), Vector3(0.20, 0.05, bl), marble)
		edge.position = Vector3(x_sign * (bw * 0.5 - 0.10), 0.01, 0.0)
		body.add_child(edge)

		var handrail := _make_box("BrassRail_%d" % int(x_sign), Vector3(0.06, 0.06, bl), brass)
		handrail.position = Vector3(x_sign * (bw * 0.5 - 0.06), 1.02, 0.0)
		body.add_child(handrail)

		for pz in [-3.6, -1.2, 1.2, 3.6]:
			var post := _make_box("RailPost_%d_%.1f" % [int(x_sign), pz], Vector3(0.06, 1.02, 0.06), iron)
			post.position = Vector3(x_sign * (bw * 0.5 - 0.06), 0.51, pz)
			body.add_child(post)

	_add_box_col(body, "Col_RadialDeck", Vector3(bw, 0.50, bl), Vector3(0.0, -0.25, 0.0))
	_add_box_col(body, "Col_RadialRailL", Vector3(0.12, 1.02, bl), Vector3(-(bw * 0.5 - 0.06), 0.51, 0.0))
	_add_box_col(body, "Col_RadialRailR", Vector3(0.12, 1.02, bl), Vector3(bw * 0.5 - 0.06, 0.51, 0.0))

	add_child(body)
	_bridge_body = body

# ── 3. DomePrismRingBody（E3=+14m 8 分度 M0–M7 分光镜环） ───────────────────────────

func _build_dome_prism_ring() -> void:
	var iron := F09Mats.black_cast_iron()
	var brass := F09Mats.brass_pneumatic()
	var glass := F09Mats.oculus_glass()
	var glow := F09Mats.amber_lightguide(not resonance_shattered)

	var body := AnimatableBody3D.new()
	body.name = "DomePrismRingBody"
	body.sync_to_physics = true
	body.position = Vector3(HALL_CENTER_X, PRISM_RING_Y, HALL_CENTER_Z)

	var torus := MeshInstance3D.new()
	torus.name = "PrismCarriageRing"
	var tm := TorusMesh.new()
	tm.inner_radius = PRISM_RING_R - 0.25
	tm.outer_radius = PRISM_RING_R + 0.25
	tm.rings = 32
	tm.ring_segments = 10
	torus.mesh = tm
	torus.material_override = iron
	torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(torus)

	for i in range(8):
		var a := float(i) * PRISM_STEP_RAD
		var px := sin(a) * PRISM_RING_R
		var pz := -cos(a) * PRISM_RING_R
		var mount := _make_box("PrismMount_M%d" % i, Vector3(0.55, 0.45, 0.42), brass)
		mount.position = Vector3(px, -0.35, pz)
		mount.rotation.y = a
		body.add_child(mount)

		var shattered_tilt := 24.0 if (resonance_shattered and (i == 1 or i == 5)) else 0.0
		var lens := _make_box("PrismLens_M%d" % i, Vector3(0.42, 0.72, 0.14), glow if (i % 2 == 0) else glass)
		lens.position = Vector3(px, -0.78, pz)
		lens.rotation = Vector3(deg_to_rad(shattered_tilt), a, 0.0)
		body.add_child(lens)

	var col := CollisionShape3D.new()
	col.name = "Col_PrismRing"
	var shape := CylinderShape3D.new()
	shape.radius = PRISM_RING_R + 0.25
	shape.height = 0.60
	col.shape = shape
	body.add_child(col)

	add_child(body)
	_prism_ring = body

# ── 4. InnerBookshelfGateBody（E0 内环书架夹壁密道，侧移 2.4m） ─────────────────────

func _build_inner_bookshelf_gate() -> void:
	var walnut := F09Mats.walnut_bookshelf()
	var books := F09Mats.book_spine_batch()
	var brass := F09Mats.brass_pneumatic()

	var body := AnimatableBody3D.new()
	body.name = "InnerBookshelfGateBody"
	body.sync_to_physics = true
	body.position = Vector3(_current_shelf_x, 1.70, SHELF_Z)

	var case_back := _make_box("BookshelfCase", Vector3(2.80, 3.40, 0.72), walnut)
	body.add_child(case_back)

	for row in range(5):
		var ry := -1.25 + float(row) * 0.62
		var spine_row := _make_box("BookRow_%d" % row, Vector3(2.50, 0.42, 0.78), books)
		spine_row.position = Vector3(0.0, ry, 0.0)
		body.add_child(spine_row)

	var handle := _make_cyl("BrassLatchRod", 0.035, 1.20, brass)
	handle.position = Vector3(-1.28, -0.20, -0.40)
	body.add_child(handle)

	_add_box_col(body, "Col_BookshelfGate", Vector3(2.84, 3.44, 0.78), Vector3.ZERO)

	add_child(body)
	_shelf_gate = body

# ── 5. 梯底 0.3m 防夹 Area3D（SafetyPocket_BookLadder） ────────────────────────────

func _build_safety_pocket_book_ladder() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_BookLadder"
	area.monitoring = true
	area.monitorable = false

	var col := CollisionShape3D.new()
	col.name = "BookLadderPinchStrip"
	var shape := BoxShape3D.new()
	shape.size = Vector3(6.4, 0.30, 1.2)
	col.shape = shape
	col.position = Vector3(19.2, 0.15, SHELF_Z)
	area.add_child(col)

	area.body_entered.connect(_on_safety_ladder_body_entered)
	add_child(area)
	_safety_area = area

func _on_safety_ladder_body_entered(body: Node3D) -> void:
	if body == null or body == _bridge_body or body == _prism_ring or body == _shelf_gate:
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
	cm.radial_segments = 16
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
