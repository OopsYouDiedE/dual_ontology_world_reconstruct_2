@tool
class_name F16Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F16 · 360° 螺旋穿山铁路隧道（S08-08，36x16x36m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F16SpiralTunnelShellComposite3D          (SpiralTunnelShell)
##   2. F16SpiralTrackBallastAndPortalComposite3D(SpiralTrackAndPortal)
##   3. F16SpiralRailcarAndFloodGateComposite3D  (RailcarAndFloodGate)
##   4. F16VentShaftAndShortcutsComposite3D      (VentShaftAndShortcuts)
##   5. F16SleepersSignalsAndMarkersComposite3D  (SleepersAndSignals)
##   6. F16LightingAndAtmosphereComposite3D      (LightingAndAtmosphere)
##   7. F16AcousticsAndPortsComposite3D          (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_02/f16/F16Materials.gd")

const TUNNEL_SHELL_PATH := "res://levels/liminal_64/batch_02/f16/F16SpiralTunnelShellComposite3D.gd"
const TRACK_PORTAL_PATH := "res://levels/liminal_64/batch_02/f16/F16SpiralTrackBallastAndPortalComposite3D.gd"
const RAILCAR_GATE_PATH := "res://levels/liminal_64/batch_02/f16/F16SpiralRailcarAndFloodGateComposite3D.gd"
const VENT_SHORTCUTS_PATH := "res://levels/liminal_64/batch_02/f16/F16VentShaftAndShortcutsComposite3D.gd"
const SLEEPERS_SIGNALS_PATH := "res://levels/liminal_64/batch_02/f16/F16SleepersSignalsAndMarkersComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_02/f16/F16LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_02/f16/F16AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "360°螺旋穿山铁路隧道"
@export var archetype_code: String = "S08-08"
@export var footprint_meters: Vector3 = Vector3(36.0, 16.0, 36.0)

@export_enum("A_Canonical", "B_FloodGateClosedK3", "C_PhaseShiftCollapse") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("RailcarAndFloodGate"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _cart_slot: int = 0
var _flood_gate_closed: bool = false
var _water_tier: int = 0

func _init() -> void:
	name = "F16Structure3D"
	template_id = "f16"
	room_label = "360°螺旋穿山铁路隧道"
	structure_id = "F16"
	structure_name = "360°螺旋穿山铁路隧道"
	source_code = "S08-08"
	archetype_code = "S08-08"
	envelope_size = Vector3(36.0, 16.0, 36.0)
	footprint_meters = Vector3(36.0, 16.0, 36.0)
	base_elevation = 0.0
	connected_buses = PackedStringArray(["PressureBus", "WaterBus", "ClockPulse", "OpticPulse"])
	reverb_tier = "REV_2"
	rt60_seconds = 3.6
	lot_size = 36
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("RailcarAndFloodGate") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_FloodGateClosedK3
			_cart_slot = 3
			_flood_gate_closed = true
			_water_tier = 3
		2:
			# C_PhaseShiftCollapse
			_cart_slot = 2
			_flood_gate_closed = false
			_water_tier = 1
		_:
			# A_Canonical
			_cart_slot = 0
			_flood_gate_closed = false
			_water_tier = 0

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("RailcarAndFloodGate"):
		# 1. 螺旋隧道环形道床逻辑 SmartFloorZone3D（赋 F16Materials.crushed_ballast()，绕中央排烟竖井）
		_build_spiral_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var shell := _instantiate_composite(TUNNEL_SHELL_PATH, "SpiralTunnelShell")
		if shell != null:
			_set_if_present(shell, &"variant_mode", variant_mode)
			_call_rebuild(shell)

		var track := _instantiate_composite(TRACK_PORTAL_PATH, "SpiralTrackAndPortal")
		if track != null:
			_set_if_present(track, &"variant_mode", variant_mode)
			_call_rebuild(track)

		var railcar := _instantiate_composite(RAILCAR_GATE_PATH, "RailcarAndFloodGate")
		if railcar != null:
			_sync_railcar_node(railcar)
			_call_rebuild(railcar)

		var vent := _instantiate_composite(VENT_SHORTCUTS_PATH, "VentShaftAndShortcuts")
		if vent != null:
			_set_if_present(vent, &"variant_mode", variant_mode)
			_call_rebuild(vent)

		var sleepers := _instantiate_composite(SLEEPERS_SIGNALS_PATH, "SleepersAndSignals")
		if sleepers != null:
			_set_if_present(sleepers, &"variant_mode", variant_mode)
			_call_rebuild(sleepers)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(16.0, 0.0, 33.0), "entry", "F16 South Spiral Tunnel Entry (E0)")
		add_anchor("entry_north_e1", Vector3(16.0, 4.0, 3.0), "entry", "F16 North Mid-Loop Gallery (E1)")
		add_anchor("entry_west_e2", Vector3(3.0, 8.0, 28.0), "entry", "F16 West Adit Entry (E2)")
		add_anchor("entry_east_e3", Vector3(33.0, 12.0, 28.0), "entry", "F16 East Upper Spiral Exit (E3)")
		add_anchor("vent_shaft_hub", Vector3(18.0, 4.0, 18.0), "landmark", "F16 Central Exhaust Vent Shaft")
		add_stage_socket(Vector3(18.0, 0.0, 18.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与轨道车/防洪闸信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["SpiralTunnelShell", "SpiralTrackAndPortal", "VentShaftAndShortcuts", "SleepersAndSignals", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var railcar := _get_railcar_gate()
	if railcar != null:
		_sync_railcar_node(railcar)
		_call_rebuild(railcar)

func _sync_railcar_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"cart_slot", _cart_slot)
	_set_if_present(node, &"flood_gate_closed", _flood_gate_closed)
	_set_if_present(node, &"water_tier", _water_tier)

func _build_spiral_logical_floors() -> void:
	var ballast := Mat.crushed_ballast()
	var center := Vector2(18.0, 18.0)

	# 绕中心线直径 24m (r=9..15m) 的四象限弧形逻辑道床，避开中央排烟竖井 (r<6m)
	var sectors: Array[Dictionary] = [
		{"tag": "S_E0", "y": 0.0, "a0": 45.0, "a1": 135.0},
		{"tag": "E_E0", "y": 2.0, "a0": -45.0, "a1": 45.0},
		{"tag": "N_E1", "y": 4.0, "a0": -135.0, "a1": -45.0},
		{"tag": "W_E2", "y": 8.0, "a0": 135.0, "a1": 225.0},
	]
	for sec in sectors:
		var poly := _annular_sector_xz(
			center, 9.0, 15.0,
			deg_to_rad(float(sec["a0"])), deg_to_rad(float(sec["a1"])), 4
		)
		var fl := add_floor_poly("Floor_SpiralBallast_" + String(sec["tag"]), float(sec["y"]), poly, 0.8, 10, "spiral_ballast")
		_set_if_present(fl, &"floor_material", ballast)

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

func _instantiate_composite(script_path: String, node_name: String) -> Node3D:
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
	add_child(node)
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
			mi.material_override = Mat.wet_granite_lining()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_railcar_gate() -> Node3D:
	return get_node_or_null("RailcarAndFloodGate") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var rg := _get_railcar_gate()
	if rg == null:
		return

	for sig_name in [&"railcar_phase_changed", &"cart_phase_changed", &"gate_phase_changed", &"mechanism_phase_changed"]:
		if rg.has_signal(sig_name):
			var arity := _signal_arg_count(rg, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_rg_phase_changed_3")
				if not rg.is_connected(sig_name, cb3):
					rg.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_rg_phase_changed_2")
				if not rg.is_connected(sig_name, cb2):
					rg.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_rg_phase_changed_1")
				if not rg.is_connected(sig_name, cb1):
					rg.connect(sig_name, cb1)

	if rg.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_rg_bus_output")
		if not rg.is_connected(&"bus_output_emitted", cb_bus):
			rg.connect(&"bus_output_emitted", cb_bus)

	if rg.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_rg_safety_pocket")
		if not rg.is_connected(&"safety_pocket_entered", cb_safe):
			rg.connect(&"safety_pocket_entered", cb_safe)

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

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var rg := _get_railcar_gate()
	if rg != null and rg.has_method(&"apply_pressure_bus"):
		rg.call(&"apply_pressure_bus", clamped)
		_refresh_cached_rg_state()
	elif rg != null:
		_cart_slot = clamped
		_sync_railcar_node(rg)
	_sync_ports_and_emit()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var rg := _get_railcar_gate()
	if rg != null and rg.has_method(&"apply_water_bus"):
		rg.call(&"apply_water_bus", clamped)
		_refresh_cached_rg_state()
	elif rg != null:
		_water_tier = clamped
		_flood_gate_closed = (clamped >= 3)
		_sync_railcar_node(rg)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var rg := _get_railcar_gate()
	if rg != null and rg.has_method(&"apply_clock_pulse"):
		rg.call(&"apply_clock_pulse", pulse)
		_refresh_cached_rg_state()
	elif rg != null:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_cart_slot = (_cart_slot + 1) % 4
			_sync_railcar_node(rg)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var rg := _get_railcar_gate()
	if rg != null and rg.has_method(&"apply_optic_pulse"):
		rg.call(&"apply_optic_pulse", pulse)
		_refresh_cached_rg_state()
	_sync_ports_and_emit()

func _refresh_cached_rg_state() -> void:
	var rg := _get_railcar_gate()
	if rg == null:
		return
	var cs: Variant = rg.get(&"cart_slot")
	if cs != null:
		_cart_slot = int(cs)
	var fg: Variant = rg.get(&"flood_gate_closed")
	if fg != null:
		_flood_gate_closed = bool(fg)
	var wt: Variant = rg.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)

func _on_rg_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "RailcarAndFloodGate"
	var phase := "IDLE"
	var tier_idx := _cart_slot
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_rg_phase(mover_id, phase, tier_idx)

func _on_rg_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_rg_phase("RailcarAndFloodGate", String(phase), int(tier_idx))

func _on_rg_phase_changed_1(phase: Variant) -> void:
	_dispatch_rg_phase("RailcarAndFloodGate", String(phase), _cart_slot)

func _dispatch_rg_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_rg_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _cart_slot, _flood_gate_closed, _water_tier)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _cart_slot, _flood_gate_closed)
	else:
		result = aco.call(&"sync_ports_for_state", _cart_slot)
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

func _on_rg_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_rg_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
