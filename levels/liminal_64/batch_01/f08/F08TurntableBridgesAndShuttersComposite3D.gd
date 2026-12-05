@tool
class_name F08TurntableBridgesAndShuttersComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F08 · 十字玻璃拱廊街 (S02-02，40×40×20m) — 八角光机转盘、E1 南北/东西伸缩天桥、
## 南门气动闸、三翼对称卷帘铁闸、东翼琥珀棱镜组与四总线状态机复合体。
## Local origin (0, 0, 0) maps to F08 footprint [0..40] x [-4..20] x [0..40], atrium center at (20, 0, 20).

const F08Mats := preload("res://levels/liminal_64/batch_01/f08/F08Materials.gd")

signal turntable_phase_changed(phase: String, slot_idx: int, south_gate_open: bool)
signal bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String)
signal safety_pocket_entered(body: Node3D)

enum TurntablePhase {
	LOCKED,
	TELEGRAPH,
	STEP_TRANSIT,
	DWELL_LOCK,
}

const PHASE_NAMES: Array[String] = ["LOCKED", "TELEGRAPH", "STEP_TRANSIT", "DWELL_LOCK"]

const ATRIUM_X: float = 20.00
const ATRIUM_Z: float = 20.00
const TURNTABLE_R: float = 2.40
const BRIDGE_Y: float = 4.00
const BRIDGE_TRAVEL_M: float = 3.00

const SOUTH_GATE_X: float = 20.00
const SOUTH_GATE_Z: float = 38.00
const SOUTH_GATE_CLOSED_Y: float = 1.50
const SOUTH_GATE_OPEN_Y: float = 5.20

const TELEGRAPH_DURATION_S: float = 0.45
const STEP_DURATION_S: float = 1.80
const BRIDGE_SLIDE_DURATION_S: float = 1.60
const DWELL_DURATION_S: float = 2.00

@export_group("Variant State")
@export_enum("A_Canonical", "B_EastPrismAndSouthSluice", "C_AxiomSymmetryLock") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				if variant_mode == 1:
					turntable_slot = 2
					east_prism_active = true
					south_gate_open = true
					symmetry_locked = false
				elif variant_mode == 2:
					turntable_slot = 0
					east_prism_active = false
					south_gate_open = false
					symmetry_locked = true
				else:
					turntable_slot = 0
					east_prism_active = false
					south_gate_open = false
					symmetry_locked = false
				mesh_changed()

@export_range(0, 3) var turntable_slot: int = 0:
	set(v):
		var clamped := posmod(v, 4)
		if turntable_slot != clamped:
			turntable_slot = clamped
			if Engine.is_editor_hint():
				mesh_changed()

@export var east_prism_active: bool = false:
	set(v):
		if east_prism_active != v:
			east_prism_active = v
			if Engine.is_editor_hint():
				mesh_changed()

@export var south_gate_open: bool = false:
	set(v):
		if south_gate_open != v:
			south_gate_open = v
			if Engine.is_editor_hint():
				mesh_changed()

@export var symmetry_locked: bool = false:
	set(v):
		if symmetry_locked != v:
			symmetry_locked = v
			if Engine.is_editor_hint():
				mesh_changed()

@export_group("Runtime Bus State")
@export_range(0, 3, 1) var pressure_tier: int = 0
@export_range(0, 3, 1) var water_tier: int = 0

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

# ── 运行时状态机与节点引用 ────────────────────────────────────────────────────────
var turntable_phase: int = TurntablePhase.LOCKED
var _phase_timer: float = 0.0
var _pending_slot: int = 0
var _start_angle: float = 0.0
var _end_angle: float = 0.0
var _current_angle: float = 0.0
var _start_bridge_ew_t: float = 0.0
var _end_bridge_ew_t: float = 0.0
var _current_bridge_ew_t: float = 0.0
var _current_south_gate_y: float = SOUTH_GATE_CLOSED_Y
var _target_south_gate_y: float = SOUTH_GATE_CLOSED_Y

var _turntable_body: AnimatableBody3D = null
var _bridge_ns: AnimatableBody3D = null
var _bridge_ew: AnimatableBody3D = null
var _south_gate: AnimatableBody3D = null
var _east_prism_group: Node3D = null
var _east_prism_meshes: Array[MeshInstance3D] = []
var _shutters_group: Node3D = null
var _safety_area: Area3D = null

func _ready() -> void:
	_sync_state_from_exports()
	if has_node("OctagonalTurntableBody"):
		_rebind_existing_nodes()
		_apply_transforms()
	else:
		super._ready()
	set_physics_process(not Engine.is_editor_hint())

func _sync_state_from_exports() -> void:
	_pending_slot = posmod(turntable_slot, 4)
	_current_angle = -float(_pending_slot) * (PI * 0.5)
	_current_bridge_ew_t = 1.0 if (_pending_slot % 2 == 1) else 0.0
	_end_bridge_ew_t = _current_bridge_ew_t
	_current_south_gate_y = SOUTH_GATE_OPEN_Y if south_gate_open else SOUTH_GATE_CLOSED_Y
	_target_south_gate_y = _current_south_gate_y

func plan_kind() -> String:
	return "mover"

func shape_key() -> Array:
	return [variant_mode, turntable_slot, east_prism_active, south_gate_open, symmetry_locked]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(12.0, 0.0, 12.0)),
		to_plan(Vector3(28.0, 0.0, 12.0)),
		to_plan(Vector3(28.0, 0.0, 39.0)),
		to_plan(Vector3(12.0, 0.0, 39.0)),
	])

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_turntable_body = null
	_bridge_ns = null
	_bridge_ew = null
	_south_gate = null
	_east_prism_group = null
	_east_prism_meshes.clear()
	_shutters_group = null
	_safety_area = null

	_sync_state_from_exports()
	_build_fixed_atrium_rings()
	_build_octagonal_turntable_body()
	_build_telescoping_bridges()
	_build_south_pneumatic_gate()
	_build_east_prism_array()
	_build_symmetry_shutters()
	_build_safety_pocket_turntable()
	_apply_transforms()

func _rebind_existing_nodes() -> void:
	_turntable_body = get_node_or_null("OctagonalTurntableBody") as AnimatableBody3D
	_bridge_ns = get_node_or_null("TelescopingBridgeNS") as AnimatableBody3D
	_bridge_ew = get_node_or_null("TelescopingBridgeEW") as AnimatableBody3D
	_south_gate = get_node_or_null("SouthPneumaticGateBody") as AnimatableBody3D
	for b in [_turntable_body, _bridge_ns, _bridge_ew, _south_gate]:
		if b != null:
			b.sync_to_physics = true
	_east_prism_group = get_node_or_null("EastPrismArray") as Node3D
	_east_prism_meshes.clear()
	if _east_prism_group != null:
		for c in _east_prism_group.get_children():
			if c is MeshInstance3D and String(c.name).begins_with("AmberPrism_"):
				_east_prism_meshes.append(c as MeshInstance3D)
	_shutters_group = get_node_or_null("SymmetryShutters") as Node3D
	_safety_area = get_node_or_null("SafetyPocket_Turntable") as Area3D
	if _safety_area != null and not _safety_area.body_entered.is_connected(_on_safety_turntable_body_entered):
		_safety_area.body_entered.connect(_on_safety_turntable_body_entered)

# ── 四总线公开触发接口 ────────────────────────────────────────────────────────────

## 1. PressureBus 驱动：记录 pressure_tier；满足 W1+P1 升起南门气动闸并触发 turntable_phase_changed
func apply_pressure_bus(tier: int) -> void:
	pressure_tier = clampi(tier, 0, 3)
	_check_south_pneumatic_gate()

## 2. WaterBus 驱动：记录 water_tier；满足 W1+P1 升起南门气动闸
func apply_water_bus(tier: int) -> void:
	water_tier = clampi(tier, 0, 3)
	_check_south_pneumatic_gate()

func _check_south_pneumatic_gate() -> void:
	if water_tier >= 1 and pressure_tier >= 1:
		if not south_gate_open:
			south_gate_open = true
			_target_south_gate_y = SOUTH_GATE_OPEN_Y
			turntable_phase_changed.emit(PHASE_NAMES[turntable_phase], turntable_slot, south_gate_open)

## 3. ClockPulse 驱动：CLK_4 且 pressure_tier >= 2 且 LOCKED 时步进转盘 90°，到位发射 P2->F04
func apply_clock_pulse(pulse: String) -> void:
	if pulse != "CLK_4":
		return
	if pressure_tier < 2 or symmetry_locked:
		return
	if turntable_phase != TurntablePhase.LOCKED:
		return
	_pending_slot = posmod(turntable_slot + 1, 4)
	_start_angle = _current_angle
	_end_angle = _current_angle - (PI * 0.5)
	_start_bridge_ew_t = _current_bridge_ew_t
	_end_bridge_ew_t = 1.0 if (_pending_slot % 2 == 1) else 0.0
	_phase_timer = 0.0
	_set_phase(TurntablePhase.TELEGRAPH)

## 4. OpticPulse 驱动：OPT_E 展开东翼琥珀棱镜；若当前处于 D2 (slot==2) 立即反向发射 OPT_ST->F06
func apply_optic_pulse(pulse: String) -> void:
	if pulse != "OPT_E":
		return
	east_prism_active = true
	_sync_east_prism_visual()
	if turntable_slot == 2:
		bus_output_emitted.emit("OpticPulse", "OPT_ST", "F06")

func _set_phase(new_phase: int) -> void:
	turntable_phase = new_phase
	turntable_phase_changed.emit(PHASE_NAMES[turntable_phase], turntable_slot, south_gate_open)

# ── 四态确定性物理步进（_physics_process） ─────────────────────────────────────────

func _physics_process(delta: float) -> void:
	# 南门气动闸平滑升降（y=1.5 -> 5.2m）
	if not is_equal_approx(_current_south_gate_y, _target_south_gate_y):
		_current_south_gate_y = move_toward(_current_south_gate_y, _target_south_gate_y, 2.2 * delta)
		if _south_gate != null:
			_south_gate.position.y = _current_south_gate_y

	match turntable_phase:
		TurntablePhase.LOCKED:
			pass
		TurntablePhase.TELEGRAPH:
			_phase_timer += delta
			if _phase_timer >= TELEGRAPH_DURATION_S:
				_phase_timer = 0.0
				_set_phase(TurntablePhase.STEP_TRANSIT)
		TurntablePhase.STEP_TRANSIT:
			_phase_timer += delta
			var u_turn := clampf(_phase_timer / STEP_DURATION_S, 0.0, 1.0)
			var u_bridge := clampf(_phase_timer / BRIDGE_SLIDE_DURATION_S, 0.0, 1.0)
			_current_angle = lerpf(_start_angle, _end_angle, _trapezoidal_ease(u_turn))
			_current_bridge_ew_t = lerpf(_start_bridge_ew_t, _end_bridge_ew_t, _trapezoidal_ease(u_bridge))
			_apply_transforms()
			if u_turn >= 1.0:
				turntable_slot = _pending_slot
				_current_angle = -float(turntable_slot) * (PI * 0.5)
				_current_bridge_ew_t = _end_bridge_ew_t
				_apply_transforms()
				bus_output_emitted.emit("PressureBus", "P2", "F04")
				_phase_timer = 0.0
				_set_phase(TurntablePhase.DWELL_LOCK)
		TurntablePhase.DWELL_LOCK:
			_phase_timer += delta
			if _phase_timer >= DWELL_DURATION_S:
				_phase_timer = 0.0
				_set_phase(TurntablePhase.LOCKED)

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
	if _turntable_body != null:
		_turntable_body.position = Vector3(ATRIUM_X, 0.0, ATRIUM_Z)
		_turntable_body.rotation = Vector3(0.0, _current_angle, 0.0)
	if _bridge_ns != null:
		# NS 桥在偶数档位（ew_t=0）跨中庭对齐 (20, 4, 20)，奇数档位（ew_t=1）向北缩回 3.0m
		_bridge_ns.position = Vector3(ATRIUM_X, BRIDGE_Y, ATRIUM_Z - _current_bridge_ew_t * BRIDGE_TRAVEL_M)
	if _bridge_ew != null:
		# EW 桥在奇数档位（ew_t=1）跨中庭对齐 (20, 4, 20)，偶数档位（ew_t=0）向西缩回 3.0m
		_bridge_ew.position = Vector3(ATRIUM_X - (1.0 - _current_bridge_ew_t) * BRIDGE_TRAVEL_M, BRIDGE_Y, ATRIUM_Z)
	if _south_gate != null:
		_south_gate.position = Vector3(SOUTH_GATE_X, _current_south_gate_y, SOUTH_GATE_Z)
	if _shutters_group != null:
		_shutters_group.visible = symmetry_locked or (variant_mode == 2)
	_sync_east_prism_visual()

func _sync_east_prism_visual() -> void:
	var mat := F08Mats.amber_prism_glow(east_prism_active)
	for pm in _east_prism_meshes:
		if pm != null:
			pm.material_override = mat
	if _east_prism_group != null:
		_east_prism_group.scale = Vector3(1.15, 1.15, 1.15) if east_prism_active else Vector3(0.85, 0.85, 0.85)

# ── 1. 八角中庭转盘固定环座与南门闸槽 ──────────────────────────────────────────────

func _build_fixed_atrium_rings() -> void:
	var iron := F08Mats.riveted_iron()
	var brass := F08Mats.brass_porcelain()
	var porcelain := F08Mats.porcelain_sign()

	var grp := Node3D.new()
	grp.name = "AtriumTurntableFrame"
	add_child(grp)

	var ring := MeshInstance3D.new()
	ring.name = "TurntableOuterBezel"
	var tm := TorusMesh.new()
	tm.inner_radius = TURNTABLE_R + 0.04
	tm.outer_radius = TURNTABLE_R + 0.24
	tm.rings = 32
	tm.ring_segments = 10
	ring.mesh = tm
	ring.material_override = brass
	ring.position = Vector3(ATRIUM_X, -0.02, ATRIUM_Z)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(ring)

	# D0..D3 四向白瓷象限标牌
	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.02, -2.85),
		Vector3(2.85, 0.02, 0.0),
		Vector3(0.0, 0.02, 2.85),
		Vector3(-2.85, 0.02, 0.0),
	]
	for i in range(4):
		var plaque := _make_box("DialPlaque_D%d" % i, Vector3(0.42, 0.04, 0.24), porcelain)
		plaque.position = Vector3(ATRIUM_X, 0.0, ATRIUM_Z) + offsets[i]
		plaque.rotation.y = -float(i) * (PI * 0.5)
		grp.add_child(plaque)

	# 南门气动闸双侧铸铁滑槽
	for x_off in [-3.15, 3.15]:
		var guide := _make_box("SouthGateGuide_%.2f" % x_off, Vector3(0.32, 7.2, 0.48), iron)
		guide.position = Vector3(SOUTH_GATE_X + x_off, 3.6, SOUTH_GATE_Z)
		grp.add_child(guide)

# ── 2. OctagonalTurntableBody：R=2.4m 八角黄铜与大理石光机转盘 ──────────────────────

func _build_octagonal_turntable_body() -> void:
	var marble := F08Mats.carrara_marble()
	var terrazzo := F08Mats.dark_terrazzo()
	var brass := F08Mats.brass_porcelain()
	var prism_mat := F08Mats.amber_prism_glow(true)

	var body := AnimatableBody3D.new()
	body.name = "OctagonalTurntableBody"
	body.sync_to_physics = true
	body.position = Vector3(ATRIUM_X, 0.0, ATRIUM_Z)

	# 八角大理石转盘主体（8 边柱体，顶面齐平 y=0.0）
	var slab := _make_cyl("TurntableMarbleDeck", TURNTABLE_R, 0.36, marble, 8)
	slab.position = Vector3(0.0, -0.18, 0.0)
	body.add_child(slab)

	var center_medallion := _make_cyl("CenterTerrazzoMedallion", 0.95, 0.04, terrazzo, 8)
	center_medallion.position = Vector3(0.0, 0.01, 0.0)
	body.add_child(center_medallion)

	var center_boss := _make_cyl("BrassOpticalHub", 0.34, 0.45, brass, 16)
	center_boss.position = Vector3(0.0, 0.22, 0.0)
	body.add_child(center_boss)

	# 4 组放射状琥珀棱镜导轨（N/E/S/W）
	for q in range(4):
		var a := float(q) * (PI * 0.5)
		var rail := _make_box("BrassPrismRail_%d" % q, Vector3(0.22, 0.08, 1.55), brass)
		rail.position = Vector3(sin(a) * 1.35, 0.04, -cos(a) * 1.35)
		rail.rotation.y = a
		body.add_child(rail)

		var prism := _make_box("TurntablePrism_%d" % q, Vector3(0.14, 0.26, 0.32), prism_mat)
		prism.position = Vector3(sin(a) * 1.85, 0.17, -cos(a) * 1.85)
		prism.rotation.y = a
		body.add_child(prism)

	var col := CollisionShape3D.new()
	col.name = "Col_TurntableDeck"
	var shape := CylinderShape3D.new()
	shape.radius = TURNTABLE_R
	shape.height = 0.42
	col.shape = shape
	col.position = Vector3(0.0, -0.21, 0.0)
	body.add_child(col)

	add_child(body)
	_turntable_body = body

# ── 3. TelescopingBridgeNS & TelescopingBridgeEW（E1=+4m 伸缩 3.0m 天桥） ───────────

func _build_telescoping_bridges() -> void:
	_bridge_ns = _create_skybridge("TelescopingBridgeNS", true)
	_bridge_ew = _create_skybridge("TelescopingBridgeEW", false)
	add_child(_bridge_ns)
	add_child(_bridge_ew)

func _create_skybridge(bridge_name: String, along_z: bool) -> AnimatableBody3D:
	var iron := F08Mats.riveted_iron()
	var terrazzo := F08Mats.dark_terrazzo()
	var marble := F08Mats.carrara_marble()
	var bronze := F08Mats.dark_bronze_walnut()

	var body := AnimatableBody3D.new()
	body.name = bridge_name
	body.sync_to_physics = true
	body.position = Vector3(ATRIUM_X, BRIDGE_Y, ATRIUM_Z)

	var span := 10.0
	var wid := 2.4
	var sz_girder := Vector3(wid - 0.2, 0.36, span) if along_z else Vector3(span, 0.36, wid - 0.2)
	var sz_deck := Vector3(wid, 0.12, span) if along_z else Vector3(span, 0.12, wid)
	var sz_col := Vector3(wid, 0.48, span) if along_z else Vector3(span, 0.48, wid)

	var girder := _make_box("BridgeGirder", sz_girder, iron)
	girder.position = Vector3(0.0, -0.26, 0.0)
	body.add_child(girder)

	var deck := _make_box("BridgeDeck", sz_deck, terrazzo)
	deck.position = Vector3(0.0, -0.06, 0.0)
	body.add_child(deck)

	for s_sign in [-1.0, 1.0]:
		var sz_edge := Vector3(0.18, 0.05, span) if along_z else Vector3(span, 0.05, 0.18)
		var pos_edge := Vector3(s_sign * (wid * 0.5 - 0.09), 0.01, 0.0) if along_z else Vector3(0.0, 0.01, s_sign * (wid * 0.5 - 0.09))
		var edge := _make_box("MarbleEdge_%d" % int(s_sign), sz_edge, marble)
		edge.position = pos_edge
		body.add_child(edge)

		var sz_rail := Vector3(0.06, 0.06, span) if along_z else Vector3(span, 0.06, 0.06)
		var pos_rail := Vector3(s_sign * (wid * 0.5 - 0.06), 1.04, 0.0) if along_z else Vector3(0.0, 1.04, s_sign * (wid * 0.5 - 0.06))
		var rail := _make_box("BronzeHandrail_%d" % int(s_sign), sz_rail, bronze)
		rail.position = pos_rail
		body.add_child(rail)

	var col := CollisionShape3D.new()
	col.name = "Col_SkybridgeDeck"
	var shape := BoxShape3D.new()
	shape.size = sz_col
	col.shape = shape
	col.position = Vector3(0.0, -0.24, 0.0)
	body.add_child(col)

	return body

# ── 4. SouthPneumaticGateBody（南门 z=38.0, x=20.0，y=1.5m <-> 5.2m） ───────────────

func _build_south_pneumatic_gate() -> void:
	var iron := F08Mats.riveted_iron()
	var brass := F08Mats.brass_porcelain()

	var body := AnimatableBody3D.new()
	body.name = "SouthPneumaticGateBody"
	body.sync_to_physics = true
	body.position = Vector3(SOUTH_GATE_X, _current_south_gate_y, SOUTH_GATE_Z)

	var leaf := _make_box("PneumaticGateLeaf", Vector3(6.0, 3.2, 0.36), iron)
	body.add_child(leaf)

	for rx in [-2.2, 0.0, 2.2]:
		var bar := _make_box("GateRib_%.1f" % rx, Vector3(0.16, 3.24, 0.46), brass)
		bar.position = Vector3(rx, 0.0, 0.0)
		body.add_child(bar)

	var col := CollisionShape3D.new()
	col.name = "Col_SouthGate"
	var shape := BoxShape3D.new()
	shape.size = Vector3(6.04, 3.24, 0.44)
	col.shape = shape
	body.add_child(col)

	add_child(body)
	_south_gate = body

# ── 5. 东翼琥珀棱镜组与变体 C 三翼对称卷帘铁闸 ─────────────────────────────────────

func _build_east_prism_array() -> void:
	var brass := F08Mats.brass_porcelain()
	var prism_mat := F08Mats.amber_prism_glow(east_prism_active)

	var grp := Node3D.new()
	grp.name = "EastPrismArray"
	grp.position = Vector3(26.5, 4.2, ATRIUM_Z)

	var mount := _make_box("PrismMountBar", Vector3(0.32, 0.28, 3.8), brass)
	grp.add_child(mount)

	for idx in range(3):
		var z_off := (float(idx) - 1.0) * 1.25
		var pm := _make_box("AmberPrism_%d" % idx, Vector3(0.45, 0.85, 0.45), prism_mat)
		pm.position = Vector3(0.0, 0.45, z_off)
		pm.rotation_degrees = Vector3(0.0, 45.0, 0.0)
		grp.add_child(pm)
		_east_prism_meshes.append(pm)

	add_child(grp)
	_east_prism_group = grp

func _build_symmetry_shutters() -> void:
	var iron := F08Mats.riveted_iron()
	var bronze := F08Mats.dark_bronze_walnut()

	var grp := Node3D.new()
	grp.name = "SymmetryShutters"

	# 变体 C 三翼对称半降卷帘铁闸：N(z=15.5), W(x=15.5), E(x=24.5)
	var specs: Array[Dictionary] = [
		{"name": "Shutter_North", "pos": Vector3(ATRIUM_X, 2.2, 15.5), "size": Vector3(7.6, 2.6, 0.22)},
		{"name": "Shutter_West", "pos": Vector3(15.5, 2.2, ATRIUM_Z), "size": Vector3(0.22, 2.6, 7.6)},
		{"name": "Shutter_East", "pos": Vector3(24.5, 2.2, ATRIUM_Z), "size": Vector3(0.22, 2.6, 7.6)},
	]
	for sp in specs:
		var panel := _make_box(sp["name"], sp["size"], iron)
		panel.position = sp["pos"]
		grp.add_child(panel)

		var trim_sz: Vector3 = sp["size"]
		var trim := _make_box(String(sp["name"]) + "_Trim", Vector3(trim_sz.x + 0.06, 0.18, trim_sz.z + 0.06), bronze)
		trim.position = sp["pos"] + Vector3(0.0, -1.25, 0.0)
		grp.add_child(trim)

	grp.visible = symmetry_locked or (variant_mode == 2)
	add_child(grp)
	_shutters_group = grp

# ── 6. 防挤压安全区 Area3D（SafetyPocket_Turntable） ────────────────────────────────

func _build_safety_pocket_turntable() -> void:
	var area := Area3D.new()
	area.name = "SafetyPocket_Turntable"
	area.monitoring = true
	area.monitorable = false

	# 八角转盘外缘防夹区
	var col_ring := CollisionShape3D.new()
	col_ring.name = "TurntableRimZone"
	var sh_ring := CylinderShape3D.new()
	sh_ring.radius = TURNTABLE_R + 0.45
	sh_ring.height = 1.60
	col_ring.shape = sh_ring
	col_ring.position = Vector3(ATRIUM_X, 0.40, ATRIUM_Z)
	area.add_child(col_ring)

	# 南门气动闸底部防挤压区
	var col_gate := CollisionShape3D.new()
	col_gate.name = "SouthGatePinchZone"
	var sh_gate := BoxShape3D.new()
	sh_gate.size = Vector3(6.2, 2.0, 1.2)
	col_gate.shape = sh_gate
	col_gate.position = Vector3(SOUTH_GATE_X, 1.0, SOUTH_GATE_Z)
	area.add_child(col_gate)

	area.body_entered.connect(_on_safety_turntable_body_entered)
	add_child(area)
	_safety_area = area

func _on_safety_turntable_body_entered(body: Node3D) -> void:
	if body == null or body == _turntable_body or body == _bridge_ns or body == _bridge_ew or body == _south_gate:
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

func _make_cyl(node_name: String, radius: float, height: float, mat: Material, radial_segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = radial_segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
