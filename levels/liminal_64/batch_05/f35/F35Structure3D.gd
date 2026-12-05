@tool
class_name F35Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F35 · 海崖嵌壁锡矿与海底矿道（S08-09，吸收 S10-02，20x28x40m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F35CliffPumpHouseAndUnderseaDriftsComposite3D (CliffPumpHouseAndDrifts)
##   2. F35PumpBeamRailsAndCliffBridgesComposite3D    (PumpBeamAndCliffBridges)
##   3. F35OreCartAndBulkheadGateComposite3D          (OreCartAndBulkheadGate)
##   4. F35ZeroSoftLockCliffAndShaftRampsComposite3D  (CliffAndShaftRamps)
##   5. F35WayfindingAndMultiMeshComposite3D          (WayfindingMM)
##   6. F35LightingAndAtmosphereComposite3D           (LightingAtmosphere)
##   7. F35AcousticsAndPortsComposite3D               (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_05/f35/F35Materials.gd")

const CLIFF_PUMPHOUSE_PATH := "res://levels/liminal_64/batch_05/f35/F35CliffPumpHouseAndUnderseaDriftsComposite3D.gd"
const PUMP_BEAM_BRIDGES_PATH := "res://levels/liminal_64/batch_05/f35/F35PumpBeamRailsAndCliffBridgesComposite3D.gd"
const ORECART_BULKHEAD_PATH := "res://levels/liminal_64/batch_05/f35/F35OreCartAndBulkheadGateComposite3D.gd"
const CLIFF_RAMPS_PATH := "res://levels/liminal_64/batch_05/f35/F35ZeroSoftLockCliffAndShaftRampsComposite3D.gd"
const WAYFINDING_MM_PATH := "res://levels/liminal_64/batch_05/f35/F35WayfindingAndMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_05/f35/F35LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_05/f35/F35AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "海崖嵌壁锡矿与海底矿道"
@export var archetype_code: String = "S08-09"
@export var footprint_meters: Vector3 = Vector3(20.0, 28.0, 40.0)

@export_enum("A_CanonicalCliffTinMine", "B_FullPumpDrainP3W0", "C_PumpFailSeaFloodP0W3") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("OreCartAndBulkheadGate"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _pressure_tier: int = 2
var _water_tier: int = 1
var _cart_slot: int = 1
var _bulkhead_open: bool = true

func _init() -> void:
	name = "F35Structure3D"
	template_id = "f35"
	room_label = "海崖嵌壁锡矿与海底矿道"
	structure_id = "F35"
	structure_name = "海崖嵌壁锡矿与海底矿道"
	source_code = "S08-09"
	archetype_code = "S08-09"
	envelope_size = Vector3(20.0, 28.0, 40.0)
	footprint_meters = Vector3(20.0, 28.0, 40.0)
	base_elevation = -16.0
	connected_buses = PackedStringArray(["PressureBus", "WaterBus"])
	reverb_tier = "REV_2"
	rt60_seconds = 2.6
	lot_size = 40
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("OreCartAndBulkheadGate") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func build_structure() -> void:
	super.build_structure()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_FullPumpDrainP3W0: P3 满载强排海底至 W0，防水闸开启
			_pressure_tier = 3
			_water_tier = 0
			_cart_slot = 3
			_bulkhead_open = true
		2:
			# C_PumpFailSeaFloodP0W3: P0 停泵倒灌 W3，降闸闭锁
			_pressure_tier = 0
			_water_tier = 3
			_cart_slot = 0
			_bulkhead_open = false
		_:
			# A_CanonicalCliffTinMine: P2 稳压浅水 W1
			_pressure_tier = 2
			_water_tier = 1
			_cart_slot = 1
			_bulkhead_open = true

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("OreCartAndBulkheadGate"):
		# 1. 海底矿道、潮间带石码头、嵌壁泵房与崖顶分选台逻辑 SmartFloorZone3D（赋 F35Materials.light_gray_crushed_rock_ledge()）
		_build_mine_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var cliff := _instantiate_composite(CLIFF_PUMPHOUSE_PATH, "CliffPumpHouseAndDrifts")
		if cliff != null:
			_set_if_present(cliff, &"variant_mode", variant_mode)
			_call_rebuild(cliff)

		var beam := _instantiate_composite(PUMP_BEAM_BRIDGES_PATH, "PumpBeamAndCliffBridges")
		if beam != null:
			_set_if_present(beam, &"variant_mode", variant_mode)
			_call_rebuild(beam)

		var cart_gate := _instantiate_composite(ORECART_BULKHEAD_PATH, "OreCartAndBulkheadGate")
		if cart_gate != null:
			_sync_cart_gate_node(cart_gate)
			_call_rebuild(cart_gate)

		var ramps := _instantiate_composite(CLIFF_RAMPS_PATH, "CliffAndShaftRamps")
		if ramps != null:
			_set_if_present(ramps, &"variant_mode", variant_mode)
			_call_rebuild(ramps)

		var wayfinding := _instantiate_composite(WAYFINDING_MM_PATH, "WayfindingMM")
		if wayfinding != null:
			_set_if_present(wayfinding, &"variant_mode", variant_mode)
			_call_rebuild(wayfinding)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(10.0, 0.0, 37.0), "entry", "F35 South Sea Adit Quay Entry (E0)")
		add_anchor("entry_cliff_e2", Vector3(17.5, 8.0, 28.0), "entry", "F35 East Cliff Engine Gallery (E2)")
		add_anchor("entry_pumphouse_e1", Vector3(17.5, 4.0, 12.0), "entry", "F35 East Pump House Door (E1)")
		add_anchor("entry_subsea_w", Vector3(2.5, -4.0, 18.0), "entry", "F35 West Undersea Drift Entry (E-1)")
		add_stage_socket(Vector3(10.0, 0.0, 20.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与斜井矿车/防水铁闸信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["CliffPumpHouseAndDrifts", "PumpBeamAndCliffBridges", "CliffAndShaftRamps", "WayfindingMM", "LightingAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var cg := _get_cart_gate()
	if cg != null:
		_sync_cart_gate_node(cg)
		_call_rebuild(cg)
	_sync_acoustics_state()

func _sync_cart_gate_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"pressure_tier", _pressure_tier)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"cart_slot", _cart_slot)
	_set_if_present(node, &"bulkhead_open", _bulkhead_open)

func _build_mine_logical_floors() -> void:
	var rock := Mat.light_gray_crushed_rock_ledge()
	var specs: Array[Dictionary] = [
		{"name": "Floor_Em4_SubseaDrift", "x": 1.0, "y": -16.0, "z": 1.0, "w": 18.0, "d": 38.0, "room": "subsea_drift_em4"},
		{"name": "Floor_E0_SeaQuay", "x": 6.0, "y": 0.0, "z": 12.0, "w": 13.0, "d": 27.0, "room": "sea_quay_e0"},
		{"name": "Floor_E2_EngineGallery", "x": 1.0, "y": 8.0, "z": 20.0, "w": 18.0, "d": 19.0, "room": "engine_gallery_e2"},
		{"name": "Floor_E3_CliffSorting", "x": 4.0, "y": 12.0, "z": 24.0, "w": 15.0, "d": 15.0, "room": "cliff_sorting_e3"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", rock)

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
			mi.material_override = Mat.dark_hornfels_cliff_rock()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_cart_gate() -> Node3D:
	return get_node_or_null("OreCartAndBulkheadGate") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var cg := _get_cart_gate()
	if cg != null:
		for sig_name in [&"cart_phase_changed", &"bulkhead_phase_changed", &"mechanism_phase_changed", &"mechanical_state_changed"]:
			if cg.has_signal(sig_name):
				var arity := _signal_arg_count(cg, sig_name)
				if arity == 3:
					var cb3 := Callable(self, &"_on_cg_phase_changed_3")
					if not cg.is_connected(sig_name, cb3):
						cg.connect(sig_name, cb3)
				elif arity == 2:
					var cb2 := Callable(self, &"_on_cg_phase_changed_2")
					if not cg.is_connected(sig_name, cb2):
						cg.connect(sig_name, cb2)
				else:
					var cb1 := Callable(self, &"_on_cg_phase_changed_1")
					if not cg.is_connected(sig_name, cb1):
						cg.connect(sig_name, cb1)

		if cg.has_signal(&"bus_output_emitted"):
			var cb_bus := Callable(self, &"_on_cg_bus_output")
			if not cg.is_connected(&"bus_output_emitted", cb_bus):
				cg.connect(&"bus_output_emitted", cb_bus)

		if cg.has_signal(&"safety_pocket_entered"):
			var cb_safe := Callable(self, &"_on_cg_safety_pocket")
			if not cg.is_connected(&"safety_pocket_entered", cb_safe):
				cg.connect(&"safety_pocket_entered", cb_safe)

	var aco := _get_acoustics()
	if aco != null and aco.has_signal(&"port_conductance_changed"):
		var cb_port := Callable(self, &"_on_acoustics_port_changed")
		if not aco.is_connected(&"port_conductance_changed", cb_port):
			aco.connect(&"port_conductance_changed", cb_port)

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
	_pressure_tier = clamped
	var cg := _get_cart_gate()
	if cg != null and cg.has_method(&"apply_pressure_bus"):
		cg.call(&"apply_pressure_bus", clamped)
		_refresh_cached_cg_state()
	elif cg != null:
		_cart_slot = clamped
		_bulkhead_open = (clamped >= 2)
		_water_tier = 0 if clamped >= 3 else (1 if clamped == 2 else 3)
		_sync_cart_gate_node(cg)
	_sync_acoustics_state()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	_water_tier = clamped
	var cg := _get_cart_gate()
	if cg != null and cg.has_method(&"apply_water_bus"):
		cg.call(&"apply_water_bus", clamped)
		_refresh_cached_cg_state()
	elif cg != null:
		_bulkhead_open = (clamped < 3)
		_sync_cart_gate_node(cg)
	_sync_acoustics_state()

func _refresh_cached_cg_state() -> void:
	var cg := _get_cart_gate()
	if cg == null:
		return
	var pt: Variant = cg.get(&"pressure_tier")
	if pt != null:
		_pressure_tier = int(pt)
	var wt: Variant = cg.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var cs: Variant = cg.get(&"cart_slot")
	if cs != null:
		_cart_slot = int(cs)
	var bo: Variant = cg.get(&"bulkhead_open")
	if bo != null:
		_bulkhead_open = bool(bo)

func _on_cg_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "OreCartAndBulkheadGate"
	var phase := "IDLE"
	var tier_idx := _cart_slot
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_cg_phase(mover_id, phase, tier_idx)

func _on_cg_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_cg_phase("OreCartAndBulkheadGate", str(phase), int(tier_idx))

func _on_cg_phase_changed_1(phase: Variant) -> void:
	_dispatch_cg_phase("OreCartAndBulkheadGate", str(phase), _cart_slot)

func _dispatch_cg_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_cg_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_acoustics_state()

func _sync_acoustics_state() -> void:
	var aco := _get_acoustics()
	if aco == null:
		return
	var result: Variant = null
	if aco.has_method(&"set_water_state"):
		result = aco.call(&"set_water_state", _water_tier)
	elif aco.has_method(&"sync_ports_for_state"):
		var argc := _method_arg_count(aco, &"sync_ports_for_state")
		if argc >= 3:
			result = aco.call(&"sync_ports_for_state", _pressure_tier, _water_tier, _bulkhead_open)
		elif argc == 2:
			result = aco.call(&"sync_ports_for_state", _pressure_tier, _water_tier)
		else:
			result = aco.call(&"sync_ports_for_state", _water_tier)
	if result is Array:
		for item in result:
			if item is Dictionary and item.has("port_id") and item.has("conductance"):
				port_conductance_changed.emit(str(item["port_id"]), item["conductance"] as PackedFloat32Array)
	elif result is Dictionary:
		for port_id in result.keys():
			var c: Variant = result[port_id]
			if c is PackedFloat32Array:
				port_conductance_changed.emit(str(port_id), c)
			elif c is Array:
				var pf := PackedFloat32Array()
				for v in c:
					pf.append(float(v))
				port_conductance_changed.emit(str(port_id), pf)

func _on_acoustics_port_changed(port_id: Variant, conductance: Variant) -> void:
	if conductance is PackedFloat32Array:
		port_conductance_changed.emit(str(port_id), conductance as PackedFloat32Array)
	elif conductance is Array:
		var pf := PackedFloat32Array()
		for v in conductance:
			pf.append(float(v))
		port_conductance_changed.emit(str(port_id), pf)

func _on_cg_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_cg_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
