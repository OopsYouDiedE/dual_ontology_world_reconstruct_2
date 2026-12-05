@tool
class_name F21Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F21 · 重型铸造厂与三轴桥式行车厅（S06-05，24x20x48m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F21FoundryHallAndCastingPitComposite3D (FoundryHallAndPit)
##   2. F21PolonceauRoofAndMezzanineComposite3D(RoofAndMezzanine)
##   3. F21ThreeAxisBridgeCraneComposite3D     (ThreeAxisCraneAndBus)
##   4. F21GableBridgesAndRampsComposite3D     (GableBridgesAndRamps)
##   5. F21TrussMultiMeshAndGridComposite3D    (TrussMultiMeshAndGrid)
##   6. F21LightingAndAtmosphereComposite3D    (LightingAndAtmosphere)
##   7. F21AcousticsAndPortsComposite3D        (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_03/f21/F21Materials.gd")

const FOUNDRY_HALL_PATH := "res://levels/liminal_64/batch_03/f21/F21FoundryHallAndCastingPitComposite3D.gd"
const ROOF_MEZZANINE_PATH := "res://levels/liminal_64/batch_03/f21/F21PolonceauRoofAndMezzanineComposite3D.gd"
const THREE_AXIS_CRANE_PATH := "res://levels/liminal_64/batch_03/f21/F21ThreeAxisBridgeCraneComposite3D.gd"
const GABLE_BRIDGES_PATH := "res://levels/liminal_64/batch_03/f21/F21GableBridgesAndRampsComposite3D.gd"
const TRUSS_GRID_PATH := "res://levels/liminal_64/batch_03/f21/F21TrussMultiMeshAndGridComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_03/f21/F21LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_03/f21/F21AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "重型铸造厂与三轴桥式行车厅"
@export var archetype_code: String = "S06-05"
@export var footprint_meters: Vector3 = Vector3(24.0, 20.0, 48.0)

@export_enum("A_Canonical", "B_QuenchDropX3", "C_BlueFlameBlastJam") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("ThreeAxisCraneAndBus"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _bridge_slot: int = 0
var _hoist_slot: int = 0
var _water_tier: int = 0

func _init() -> void:
	name = "F21Structure3D"
	template_id = "f21"
	room_label = "重型铸造厂与三轴桥式行车厅"
	structure_id = "F21"
	structure_name = "重型铸造厂与三轴桥式行车厅"
	source_code = "S06-05"
	archetype_code = "S06-05"
	envelope_size = Vector3(24.0, 20.0, 48.0)
	footprint_meters = Vector3(24.0, 20.0, 48.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["PressureBus", "ClockPulse", "WaterBus"])
	reverb_tier = "REV_3"
	rt60_seconds = 4.3
	lot_size = 48
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("ThreeAxisCraneAndBus") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_QuenchDropX3
			_bridge_slot = 3
			_hoist_slot = 2
			_water_tier = 2
		2:
			# C_BlueFlameBlastJam
			_bridge_slot = 1
			_hoist_slot = 1
			_water_tier = 0
		_:
			# A_Canonical
			_bridge_slot = 0
			_hoist_slot = 0
			_water_tier = 0

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("ThreeAxisCraneAndBus"):
		# 1. 铸造主厅副跨与 E2 行车检修猫道逻辑 SmartFloorZone3D（赋 F21Materials.molding_sand_floor()）
		_build_foundry_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var hall := _instantiate_composite(FOUNDRY_HALL_PATH, "FoundryHallAndPit")
		if hall != null:
			_set_if_present(hall, &"variant_mode", variant_mode)
			_call_rebuild(hall)

		var roof := _instantiate_composite(ROOF_MEZZANINE_PATH, "RoofAndMezzanine")
		if roof != null:
			_set_if_present(roof, &"variant_mode", variant_mode)
			_call_rebuild(roof)

		var crane := _instantiate_composite(THREE_AXIS_CRANE_PATH, "ThreeAxisCraneAndBus")
		if crane != null:
			_sync_crane_node(crane)
			_call_rebuild(crane)

		var bridges := _instantiate_composite(GABLE_BRIDGES_PATH, "GableBridgesAndRamps")
		if bridges != null:
			_set_if_present(bridges, &"variant_mode", variant_mode)
			_call_rebuild(bridges)

		var grid := _instantiate_composite(TRUSS_GRID_PATH, "TrussMultiMeshAndGrid")
		if grid != null:
			_set_if_present(grid, &"variant_mode", variant_mode)
			_call_rebuild(grid)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(12.0, 0.0, 3.0), "entry", "F21 North Foundry Hall Entry (E0)")
		add_anchor("entry_south_e0", Vector3(12.0, 0.0, 45.0), "entry", "F21 South Foundry Hall Entry (E0)")
		add_anchor("entry_crane_w", Vector3(2.5, 8.0, 24.0), "entry", "F21 West Crane Gallery Entry (E2)")
		add_anchor("entry_crane_e", Vector3(21.5, 8.0, 24.0), "entry", "F21 East Crane Gallery Entry (E2)")
		add_anchor("quench_bay_w", Vector3(3.0, 0.0, 40.0), "landmark", "F21 West Quench Bay (E0)")
		add_stage_socket(Vector3(12.0, 0.0, 24.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与三轴桥式行车信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["FoundryHallAndPit", "RoofAndMezzanine", "GableBridgesAndRamps", "TrussMultiMeshAndGrid", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var crane := _get_crane_bus()
	if crane != null:
		_sync_crane_node(crane)
		_call_rebuild(crane)

func _sync_crane_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"bridge_slot", _bridge_slot)
	_set_if_present(node, &"hoist_slot", _hoist_slot)
	_set_if_present(node, &"water_tier", _water_tier)

func _build_foundry_logical_floors() -> void:
	var sand := Mat.molding_sand_floor()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_NorthBay", "x": 1.0, "y": 0.0, "z": 1.0, "w": 22.0, "d": 12.0, "room": "foundry_n"},
		{"name": "Floor_E0_SouthBay", "x": 1.0, "y": 0.0, "z": 35.0, "w": 22.0, "d": 12.0, "room": "foundry_s"},
		{"name": "Floor_E0_WestAisle", "x": 1.0, "y": 0.0, "z": 13.0, "w": 5.5, "d": 22.0, "room": "foundry_aisle_w"},
		{"name": "Floor_E0_EastAisle", "x": 17.5, "y": 0.0, "z": 13.0, "w": 5.5, "d": 22.0, "room": "foundry_aisle_e"},
		{"name": "Floor_E2_CraneCatwalk_W", "x": 1.0, "y": 8.0, "z": 4.0, "w": 3.0, "d": 40.0, "room": "crane_catwalk_w"},
		{"name": "Floor_E2_CraneCatwalk_E", "x": 20.0, "y": 8.0, "z": 4.0, "w": 3.0, "d": 40.0, "room": "crane_catwalk_e"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", sand)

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
			mi.material_override = Mat.sooty_fire_brick()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_crane_bus() -> Node3D:
	return get_node_or_null("ThreeAxisCraneAndBus") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var crane := _get_crane_bus()
	if crane == null:
		return

	for sig_name in [&"crane_phase_changed", &"mechanism_phase_changed", &"bridge_phase_changed", &"hoist_phase_changed"]:
		if crane.has_signal(sig_name):
			var arity := _signal_arg_count(crane, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_crane_phase_changed_3")
				if not crane.is_connected(sig_name, cb3):
					crane.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_crane_phase_changed_2")
				if not crane.is_connected(sig_name, cb2):
					crane.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_crane_phase_changed_1")
				if not crane.is_connected(sig_name, cb1):
					crane.connect(sig_name, cb1)

	if crane.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_crane_bus_output")
		if not crane.is_connected(&"bus_output_emitted", cb_bus):
			crane.connect(&"bus_output_emitted", cb_bus)

	if crane.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_crane_safety_pocket")
		if not crane.is_connected(&"safety_pocket_entered", cb_safe):
			crane.connect(&"safety_pocket_entered", cb_safe)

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
	var crane := _get_crane_bus()
	if crane != null and crane.has_method(&"apply_pressure_bus"):
		crane.call(&"apply_pressure_bus", clamped)
		_refresh_cached_crane_state()
	elif crane != null:
		_bridge_slot = clamped
		_sync_crane_node(crane)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var crane := _get_crane_bus()
	if crane != null and crane.has_method(&"apply_clock_pulse"):
		crane.call(&"apply_clock_pulse", pulse)
		_refresh_cached_crane_state()
	elif crane != null:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_bridge_slot = (_bridge_slot + 1) % 4
			_sync_crane_node(crane)
	_sync_ports_and_emit()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var crane := _get_crane_bus()
	if crane != null and crane.has_method(&"apply_water_bus"):
		crane.call(&"apply_water_bus", clamped)
		_refresh_cached_crane_state()
	elif crane != null:
		_water_tier = clamped
		_hoist_slot = clampi(clamped, 0, 2)
		_sync_crane_node(crane)
	_sync_ports_and_emit()

func _refresh_cached_crane_state() -> void:
	var crane := _get_crane_bus()
	if crane == null:
		return
	var bs: Variant = crane.get(&"bridge_slot")
	if bs != null:
		_bridge_slot = int(bs)
	var hs: Variant = crane.get(&"hoist_slot")
	if hs != null:
		_hoist_slot = int(hs)
	var wt: Variant = crane.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)

func _on_crane_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "ThreeAxisCraneAndBus"
	var phase := "IDLE"
	var tier_idx := _bridge_slot
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_crane_phase(mover_id, phase, tier_idx)

func _on_crane_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_crane_phase("ThreeAxisCraneAndBus", String(phase), int(tier_idx))

func _on_crane_phase_changed_1(phase: Variant) -> void:
	_dispatch_crane_phase("ThreeAxisCraneAndBus", String(phase), _bridge_slot)

func _dispatch_crane_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_crane_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _bridge_slot, _hoist_slot, _water_tier)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _bridge_slot, _hoist_slot)
	else:
		result = aco.call(&"sync_ports_for_state", _bridge_slot)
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

func _on_crane_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_crane_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
