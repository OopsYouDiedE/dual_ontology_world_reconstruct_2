@tool
class_name F06Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F06 · 离岸礁石灯塔内外双螺旋（S08-06，16x36x16m，1881 阿尔芒）总装与四总线信号路由。
## 组装全部 7 个真实复合构件（零占位）：
##   1. F06ConcentricTowerComposite3D         (ConcentricTower)
##   2. F06LanternPipesAndFoghornComposite3D  (LanternPipesAndFoghorn)
##   3. F06FresnelOpticBusComposite3D         (FresnelOpticBus)
##   4. F06DualHelixStairsComposite3D         (DualHelixStairs)
##   5. F06TrimAndWayfindingComposite3D       (TrimAndWayfinding)
##   6. F06LightingAndAtmosphereComposite3D   (LightingAndAtmosphere)
##   7. F06AcousticsAndPortsComposite3D       (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_01/f06/F06Materials.gd")

const TOWER_PATH := "res://levels/liminal_64/batch_01/f06/F06ConcentricTowerComposite3D.gd"
const LANTERN_FOGHORN_PATH := "res://levels/liminal_64/batch_01/f06/F06LanternPipesAndFoghornComposite3D.gd"
const FRESNEL_OPTIC_PATH := "res://levels/liminal_64/batch_01/f06/F06FresnelOpticBusComposite3D.gd"
const DUAL_HELIX_PATH := "res://levels/liminal_64/batch_01/f06/F06DualHelixStairsComposite3D.gd"
const TRIM_WAYFINDING_PATH := "res://levels/liminal_64/batch_01/f06/F06TrimAndWayfindingComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_01/f06/F06LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_01/f06/F06AcousticsAndPortsComposite3D.gd"

@export_enum("A_Canonical", "B_ShutterTideW3", "C_FogHornLock") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			build_structure()

var _quadrant_index: int = 0
var _shutter_closed: bool = false
var _tide_gate_open: bool = false
var _foghorn_locked: bool = false
var _pressure_tier: int = 0

func _init() -> void:
	name = "F06Structure3D"
	template_id = "f06"
	room_label = "离岸礁石灯塔内外双螺旋"
	structure_id = "F06"
	source_code = "S08-06"
	envelope_size = Vector3(16.0, 36.0, 16.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["OpticPulse", "ClockPulse", "WaterBus", "PressureBus"])
	reverb_tier = "REV_0"
	rt60_seconds = 1.1
	lot_size = 16
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_ShutterTideW3: OPT_ST 遮光罩合拢 + 潮汐闸开 W3
			_quadrant_index = 0
			_shutter_closed = true
			_tide_gate_open = true
			_foghorn_locked = false
			_pressure_tier = 1
		2:
			# C_FogHornLock: P2 气笛锁定 + 厚盐霜覆叠
			_quadrant_index = 2
			_shutter_closed = false
			_tide_gate_open = false
			_foghorn_locked = true
			_pressure_tier = 2
		_:
			# A_Canonical: 正常 Q0(N) 光束
			_quadrant_index = 0
			_shutter_closed = false
			_tide_gate_open = false
			_foghorn_locked = false
			_pressure_tier = 0

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 1. 同心塔基与双螺旋连通层逻辑 SmartFloorZone3D（赋 F06Materials.wet_granite_step()）
	_build_tower_logical_floors()

	# 2. 组装 F06 全部 7 个真实复合构件
	var comp_group := _ensure_group("Composites")

	var tower := _instantiate_composite(TOWER_PATH, "ConcentricTower", comp_group)
	if tower != null:
		_set_if_present(tower, &"variant_mode", variant_mode)
		_call_rebuild(tower)

	var lantern := _instantiate_composite(LANTERN_FOGHORN_PATH, "LanternPipesAndFoghorn", comp_group)
	if lantern != null:
		_set_if_present(lantern, &"variant_mode", variant_mode)
		_set_if_present(lantern, &"foghorn_locked", _foghorn_locked)
		_call_rebuild(lantern)

	var optic := _instantiate_composite(FRESNEL_OPTIC_PATH, "FresnelOpticBus", comp_group)
	if optic != null:
		_set_if_present(optic, &"variant_mode", variant_mode)
		_set_if_present(optic, &"quadrant_index", _quadrant_index)
		_set_if_present(optic, &"shutter_closed", _shutter_closed)
		_set_if_present(optic, &"tide_gate_open", _tide_gate_open)
		_set_if_present(optic, &"foghorn_locked", _foghorn_locked)
		_call_rebuild(optic)

	var helix := _instantiate_composite(DUAL_HELIX_PATH, "DualHelixStairs", comp_group)
	if helix != null:
		_set_if_present(helix, &"variant_mode", variant_mode)
		_call_rebuild(helix)

	var trim := _instantiate_composite(TRIM_WAYFINDING_PATH, "TrimAndWayfinding", comp_group)
	if trim != null:
		_set_if_present(trim, &"variant_mode", variant_mode)
		_call_rebuild(trim)

	var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere", comp_group)
	if lighting != null:
		_set_if_present(lighting, &"variant_mode", variant_mode)
		_call_rebuild(lighting)

	var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts", comp_group)
	if acoustics != null:
		_set_if_present(acoustics, &"variant_mode", variant_mode)
		_call_rebuild(acoustics)

	# 3. 入口锚点与 StageSocket
	add_anchor("spawn_entry", Vector3(8.0, 0.0, 2.0), "entry", "F06 North Reef Jetty Entry (E0)")
	add_anchor("entry_south_reef", Vector3(8.0, 0.0, 14.0), "entry", "F06 South Breakwater Entry (E0)")
	add_anchor("entry_watch_w", Vector3(2.2, 8.0, 8.0), "entry", "F06 West Watch Gallery (E2)")
	add_anchor("entry_gallery_e", Vector3(13.8, 16.0, 8.0), "entry", "F06 East Upper Gallery (E4)")
	add_anchor("lantern_room", Vector3(8.0, 28.0, 8.0), "landmark", "F06 Fresnel Lantern Room (E7)")
	add_stage_socket(Vector3(8.0, 0.0, 8.0))

	# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
	for node in _collect(func(n): return n.has_method("rebuild") and n != self):
		if not (node.get_parent() != null and node.get_parent().name == "Composites"):
			node.rebuild()
	_enforce_zero_placeholder_materials(self)

	# 5. 连接全部四总线与菲涅耳光学总线信号
	_wire_runtime_signals()

func _build_tower_logical_floors() -> void:
	var step_mat := Mat.wet_granite_step()
	var center := Vector2(8.0, 8.0)

	# E0(0.0m) 礁石防浪基台环形走道（r=1.6m..6.0m，避开中央空心立柱耳语管）
	var sectors: Array[Dictionary] = [
		{"tag": "N", "a0": -135.0, "a1": -45.0},
		{"tag": "E", "a0": -45.0, "a1": 45.0},
		{"tag": "S", "a0": 45.0, "a1": 135.0},
		{"tag": "W", "a0": 135.0, "a1": 225.0},
	]
	for sec in sectors:
		var poly_e0 := _annular_sector_xz(
			center, 1.6, 6.0,
			deg_to_rad(float(sec["a0"])), deg_to_rad(float(sec["a1"])), 4
		)
		var fl0 := add_floor_poly("Floor_E0_ReefRing_" + String(sec["tag"]), 0.0, poly_e0, 0.6, 10, "reef_ring_e0")
		_set_if_present(fl0, &"floor_material", step_mat)

		# E2 (8.0m) ring runs outside the inner stair band (r = 1.9..3.3m) with a 0.25m open joint: the stair arrives
		# flush at +8m (east) where the walker steps onto the ring, and no slab edge clips the capsule on the last steps.
		var poly_e2 := _annular_sector_xz(
			center, 3.55, 5.2,
			deg_to_rad(float(sec["a0"])), deg_to_rad(float(sec["a1"])), 4
		)
		var fl2 := add_floor_poly("Floor_E2_HelixRing_" + String(sec["tag"]), 8.0, poly_e2, 0.6, 10, "helix_ring_e2")
		_set_if_present(fl2, &"floor_material", step_mat)

func _annular_sector_xz(center: Vector2, r_inner: float, r_outer: float, a0: float, a1: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var ang := lerpf(a0, a1, t)
		pts.append(center + Vector2(cos(ang), sin(ang)) * r_outer)
	for i in range(steps, -1, -1):
		var t := float(i) / float(steps)
		var ang := lerpf(a0, a1, t)
		pts.append(center + Vector2(cos(ang), sin(ang)) * r_inner)
	return pts

func _instantiate_composite(script_path: String, node_name: String, parent: Node3D) -> Node3D:
	if not ResourceLoader.exists(script_path):
		return null
	var scr: Resource = load(script_path)
	if scr == null or not (scr is Script):
		return null
	var inst: Variant = (scr as Script).new()
	if not (inst is Node3D):
		return null
	var node := inst as Node3D
	node.name = node_name
	parent.add_child(node)
	return node

func _set_if_present(obj: Object, prop: StringName, val: Variant) -> void:
	if obj == null:
		return
	for p in obj.get_property_list():
		if StringName(p["name"]) == prop:
			obj.set(prop, val)
			return

func _call_rebuild(node: Node) -> void:
	if node != null and node.has_method(&"rebuild"):
		node.call(&"rebuild")

func _enforce_zero_placeholder_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var has_mat := mi.material_override != null
		if not has_mat and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			has_mat = mi.mesh.surface_get_material(0) != null or mi.get_surface_override_material(0) != null
		if not has_mat:
			mi.material_override = Mat.wet_granite_step()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_fresnel_optic() -> Node3D:
	return get_node_or_null("Composites/FresnelOpticBus") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("Composites/AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var optic := _get_fresnel_optic()
	if optic == null:
		return

	if optic.has_signal(&"optic_phase_changed"):
		var arity := _signal_arg_count(optic, &"optic_phase_changed")
		if arity == 3:
			var cb3 := Callable(self, &"_on_optic_phase_changed_3")
			if not optic.is_connected(&"optic_phase_changed", cb3):
				optic.connect(&"optic_phase_changed", cb3)
		elif arity == 2:
			var cb2 := Callable(self, &"_on_optic_phase_changed_2")
			if not optic.is_connected(&"optic_phase_changed", cb2):
				optic.connect(&"optic_phase_changed", cb2)
		else:
			var cb1 := Callable(self, &"_on_optic_phase_changed_1")
			if not optic.is_connected(&"optic_phase_changed", cb1):
				optic.connect(&"optic_phase_changed", cb1)

	if optic.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_optic_bus_output")
		if not optic.is_connected(&"bus_output_emitted", cb_bus):
			optic.connect(&"bus_output_emitted", cb_bus)

	if optic.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_optic_safety_pocket")
		if not optic.is_connected(&"safety_pocket_entered", cb_safe):
			optic.connect(&"safety_pocket_entered", cb_safe)

func _signal_arg_count(obj: Object, sig_name: StringName) -> int:
	for s in obj.get_signal_list():
		if StringName(s["name"]) == sig_name:
			var args: Array = s.get("args", [])
			return args.size()
	return 0

func _method_arg_count(obj: Object, method_name: StringName) -> int:
	for m in obj.get_method_list():
		if StringName(m["name"]) == method_name:
			var args: Array = m.get("args", [])
			return args.size()
	return -1

func apply_clock_pulse(pulse: String) -> void:
	var optic := _get_fresnel_optic()
	if optic != null and optic.has_method(&"apply_clock_pulse"):
		optic.call(&"apply_clock_pulse", pulse)
		_refresh_cached_optic_state()
	elif optic != null and not _foghorn_locked:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_quadrant_index = (_quadrant_index + 1) % 4
			_set_if_present(optic, &"quadrant_index", _quadrant_index)
			_call_rebuild(optic)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var optic := _get_fresnel_optic()
	if optic != null and optic.has_method(&"apply_optic_pulse"):
		optic.call(&"apply_optic_pulse", pulse)
		_refresh_cached_optic_state()
	elif optic != null:
		if pulse == "OPT_ST":
			_shutter_closed = true
			_tide_gate_open = true
		elif pulse == "OPT_OPEN":
			_shutter_closed = false
			_tide_gate_open = false
		_set_if_present(optic, &"shutter_closed", _shutter_closed)
		_set_if_present(optic, &"tide_gate_open", _tide_gate_open)
		_call_rebuild(optic)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	_pressure_tier = clampi(tier, 0, 3)
	var optic := _get_fresnel_optic()
	if optic != null and optic.has_method(&"apply_pressure_bus"):
		optic.call(&"apply_pressure_bus", _pressure_tier)
		_refresh_cached_optic_state()
	elif optic != null:
		_foghorn_locked = (_pressure_tier >= 2)
		_set_if_present(optic, &"foghorn_locked", _foghorn_locked)
		_call_rebuild(optic)
	_sync_ports_and_emit()

func _refresh_cached_optic_state() -> void:
	var optic := _get_fresnel_optic()
	if optic == null:
		return
	var q: Variant = optic.get(&"quadrant_index")
	if q != null:
		_quadrant_index = int(q)
	var sh: Variant = optic.get(&"shutter_closed")
	if sh != null:
		_shutter_closed = bool(sh)
	var tg: Variant = optic.get(&"tide_gate_open")
	if tg != null:
		_tide_gate_open = bool(tg)
	var fh: Variant = optic.get(&"foghorn_locked")
	if fh != null:
		_foghorn_locked = bool(fh)

func _on_optic_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "FresnelOpticBus"
	var phase := "IDLE"
	var tier_idx := _quadrant_index
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_optic_phase(mover_id, phase, tier_idx)

func _on_optic_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_optic_phase("FresnelOpticBus", String(phase), int(tier_idx))

func _on_optic_phase_changed_1(phase: Variant) -> void:
	_dispatch_optic_phase("FresnelOpticBus", String(phase), _quadrant_index)

func _dispatch_optic_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_optic_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _quadrant_index, _shutter_closed, _foghorn_locked)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _shutter_closed, _foghorn_locked)
	else:
		result = aco.call(&"sync_ports_for_state", _quadrant_index)
	if result is Array:
		for item in result:
			if item is Dictionary and item.has("port_id") and item.has("conductance"):
				port_conductance_changed.emit(String(item["port_id"]), item["conductance"] as PackedFloat32Array)
	elif result is Dictionary:
		for port_id in result.keys():
			var c: Variant = result[port_id]
			if c is PackedFloat32Array:
				port_conductance_changed.emit(String(port_id), c)
			elif c is Array:
				var pf := PackedFloat32Array()
				for v in c:
					pf.append(float(v))
				port_conductance_changed.emit(String(port_id), pf)

func _on_optic_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_optic_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
