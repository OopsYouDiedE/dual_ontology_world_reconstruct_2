@tool
class_name F20Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F20 · 巴顿平旋渡槽与安德顿升船机（S05-10，28x20x44m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F20CanalBasinAndPivotIslandComposite3D   (CanalBasinAndIsland)
##   2. F20AndertonPortalAndPumpHouseComposite3D (AndertonPortalAndPump)
##   3. F20SwingAqueductAndBoatLiftComposite3D   (SwingAqueductAndLift)
##   4. F20TowpathsRampsAndFootbridgesComposite3D(TowpathsAndRamps)
##   5. F20TrussMultiMeshAndGaugesComposite3D    (TrussMultiMeshAndGauges)
##   6. F20LightingAndAtmosphereComposite3D      (LightingAndAtmosphere)
##   7. F20AcousticsAndPortsComposite3D          (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_03/f20/F20Materials.gd")

const CANAL_ISLAND_PATH := "res://levels/liminal_64/batch_03/f20/F20CanalBasinAndPivotIslandComposite3D.gd"
const ANDERTON_PORTAL_PATH := "res://levels/liminal_64/batch_03/f20/F20AndertonPortalAndPumpHouseComposite3D.gd"
const SWING_AQUEDUCT_PATH := "res://levels/liminal_64/batch_03/f20/F20SwingAqueductAndBoatLiftComposite3D.gd"
const TOWPATHS_RAMPS_PATH := "res://levels/liminal_64/batch_03/f20/F20TowpathsRampsAndFootbridgesComposite3D.gd"
const TRUSS_GAUGES_PATH := "res://levels/liminal_64/batch_03/f20/F20TrussMultiMeshAndGaugesComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_03/f20/F20LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_03/f20/F20AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "巴顿平旋渡槽与安德顿升船机"
@export var archetype_code: String = "S05-10"
@export var footprint_meters: Vector3 = Vector3(28.0, 20.0, 44.0)

@export_enum("A_Canonical", "B_SwungOpenSW1", "C_Jammed45HalfSwing") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("SwingAqueductAndLift"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _swing_state: int = 0
var _lift_slot: int = 0
var _water_tier: int = 1
var _jammed_half_swing: bool = false

func _init() -> void:
	name = "F20Structure3D"
	template_id = "f20"
	room_label = "巴顿平旋渡槽与安德顿升船机"
	structure_id = "F20"
	structure_name = "巴顿平旋渡槽与安德顿升船机"
	source_code = "S05-10"
	archetype_code = "S05-10"
	envelope_size = Vector3(28.0, 20.0, 44.0)
	footprint_meters = Vector3(28.0, 20.0, 44.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus", "ClockPulse"])
	reverb_tier = "REV_2"
	rt60_seconds = 2.4
	lot_size = 44
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("SwingAqueductAndLift") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_SwungOpenSW1: 平旋渡槽旋开 90° + 升船机高位
			_swing_state = 1
			_lift_slot = 2
			_water_tier = 2
			_jammed_half_swing = false
		2:
			# C_Jammed45HalfSwing: 卡死 45° 半旋位
			_swing_state = 0
			_lift_slot = 1
			_water_tier = 1
			_jammed_half_swing = true
		_:
			# A_Canonical: 常规闭合位
			_swing_state = 0
			_lift_slot = 0
			_water_tier = 1
			_jammed_half_swing = false

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("SwingAqueductAndLift"):
		# 1. 运河纤道、回转墩岛与高位渡槽岸台逻辑 SmartFloorZone3D（赋 F20Materials.granite_towpath()）
		_build_canal_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var basin := _instantiate_composite(CANAL_ISLAND_PATH, "CanalBasinAndIsland")
		if basin != null:
			_set_if_present(basin, &"variant_mode", variant_mode)
			_call_rebuild(basin)

		var portal := _instantiate_composite(ANDERTON_PORTAL_PATH, "AndertonPortalAndPump")
		if portal != null:
			_set_if_present(portal, &"variant_mode", variant_mode)
			_call_rebuild(portal)

		var swing_lift := _instantiate_composite(SWING_AQUEDUCT_PATH, "SwingAqueductAndLift")
		if swing_lift != null:
			_sync_swing_lift_node(swing_lift)
			_call_rebuild(swing_lift)

		var towpaths := _instantiate_composite(TOWPATHS_RAMPS_PATH, "TowpathsAndRamps")
		if towpaths != null:
			_set_if_present(towpaths, &"variant_mode", variant_mode)
			_call_rebuild(towpaths)

		var truss := _instantiate_composite(TRUSS_GAUGES_PATH, "TrussMultiMeshAndGauges")
		if truss != null:
			_set_if_present(truss, &"variant_mode", variant_mode)
			_call_rebuild(truss)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(2.5, 0.0, 22.0), "entry", "F20 West Towpath Entry (E0)")
		add_anchor("entry_aqueduct_n", Vector3(12.0, 8.0, 2.5), "entry", "F20 North Aqueduct Approach (E2)")
		add_anchor("entry_aqueduct_s", Vector3(12.0, 8.0, 41.5), "entry", "F20 South Aqueduct Approach (E2)")
		add_anchor("entry_boat_lift_e", Vector3(25.5, 0.0, 22.0), "entry", "F20 East Anderton Boat Lift Entry (E0)")
		add_anchor("pivot_island_hub", Vector3(12.0, 0.0, 22.0), "landmark", "F20 Barton Pivot Island Control House")
		add_stage_socket(Vector3(14.0, 0.0, 22.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与平旋渡槽/升船机信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["CanalBasinAndIsland", "AndertonPortalAndPump", "TowpathsAndRamps", "TrussMultiMeshAndGauges", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var swing_lift := _get_swing_lift()
	if swing_lift != null:
		_sync_swing_lift_node(swing_lift)
		_call_rebuild(swing_lift)

func _sync_swing_lift_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"swing_state", _swing_state)
	_set_if_present(node, &"lift_slot", _lift_slot)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"jammed_half_swing", _jammed_half_swing)

func _build_canal_logical_floors() -> void:
	var towpath := Mat.granite_towpath()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_WestTowpath", "x": 0.5, "y": 0.0, "z": 1.0, "w": 4.0, "d": 42.0, "room": "towpath_w"},
		{"name": "Floor_E0_EastQuay", "x": 20.5, "y": 0.0, "z": 1.0, "w": 7.0, "d": 42.0, "room": "boat_lift_quay_e"},
		{"name": "Floor_E0_PivotIsland", "x": 8.0, "y": 0.0, "z": 18.0, "w": 8.0, "d": 8.0, "room": "pivot_island"},
		{"name": "Floor_E2_AqueductApron_N", "x": 8.0, "y": 8.0, "z": 0.5, "w": 8.0, "d": 7.5, "room": "aqueduct_n"},
		{"name": "Floor_E2_AqueductApron_S", "x": 8.0, "y": 8.0, "z": 36.0, "w": 8.0, "d": 7.5, "room": "aqueduct_s"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", towpath)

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
			mi.material_override = Mat.wet_brick_pier()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_swing_lift() -> Node3D:
	return get_node_or_null("SwingAqueductAndLift") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var sal := _get_swing_lift()
	if sal == null:
		return

	for sig_name in [&"mechanism_phase_changed", &"aqueduct_phase_changed", &"swing_phase_changed", &"lift_phase_changed"]:
		if sal.has_signal(sig_name):
			var arity := _signal_arg_count(sal, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_sal_phase_changed_3")
				if not sal.is_connected(sig_name, cb3):
					sal.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_sal_phase_changed_2")
				if not sal.is_connected(sig_name, cb2):
					sal.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_sal_phase_changed_1")
				if not sal.is_connected(sig_name, cb1):
					sal.connect(sig_name, cb1)

	if sal.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_sal_bus_output")
		if not sal.is_connected(&"bus_output_emitted", cb_bus):
			sal.connect(&"bus_output_emitted", cb_bus)

	if sal.has_signal(&"safety_pocket_entered"):
		var safe_arity := _signal_arg_count(sal, &"safety_pocket_entered")
		if safe_arity >= 2:
			var cb_safe2 := Callable(self, &"_on_sal_safety_pocket_2")
			if not sal.is_connected(&"safety_pocket_entered", cb_safe2):
				sal.connect(&"safety_pocket_entered", cb_safe2)
		else:
			var cb_safe1 := Callable(self, &"_on_sal_safety_pocket_1")
			if not sal.is_connected(&"safety_pocket_entered", cb_safe1):
				sal.connect(&"safety_pocket_entered", cb_safe1)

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
	var sal := _get_swing_lift()
	if sal != null and sal.has_method(&"apply_pressure_bus"):
		sal.call(&"apply_pressure_bus", clamped)
		_refresh_cached_sal_state()
	elif sal != null and not _jammed_half_swing:
		_swing_state = 1 if clamped >= 2 else 0
		_lift_slot = clampi(clamped, 0, 2)
		_sync_swing_lift_node(sal)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var sal := _get_swing_lift()
	if sal != null and sal.has_method(&"apply_clock_pulse"):
		sal.call(&"apply_clock_pulse", pulse)
		_refresh_cached_sal_state()
	elif sal != null and not _jammed_half_swing:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_swing_state = 1 - _swing_state
			_sync_swing_lift_node(sal)
	_sync_ports_and_emit()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var sal := _get_swing_lift()
	if sal != null and sal.has_method(&"apply_water_bus"):
		sal.call(&"apply_water_bus", clamped)
		_refresh_cached_sal_state()
	elif sal != null:
		_water_tier = clamped
		_lift_slot = clampi(clamped, 0, 2)
		_sync_swing_lift_node(sal)
	_sync_ports_and_emit()

func _refresh_cached_sal_state() -> void:
	var sal := _get_swing_lift()
	if sal == null:
		return
	var sw: Variant = sal.get(&"swing_state")
	if sw != null:
		_swing_state = int(sw)
	var ls: Variant = sal.get(&"lift_slot")
	if ls != null:
		_lift_slot = int(ls)
	var wt: Variant = sal.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var jh: Variant = sal.get(&"jammed_half_swing")
	if jh != null:
		_jammed_half_swing = bool(jh)

func _on_sal_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "SwingAqueductAndLift"
	var phase := "IDLE"
	var tier_idx := _swing_state
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_sal_phase(mover_id, phase, tier_idx)

func _on_sal_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_sal_phase("SwingAqueductAndLift", String(phase), int(tier_idx))

func _on_sal_phase_changed_1(phase: Variant) -> void:
	_dispatch_sal_phase("SwingAqueductAndLift", String(phase), _swing_state)

func _dispatch_sal_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_sal_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _swing_state, _lift_slot, _water_tier)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _swing_state, _lift_slot)
	else:
		result = aco.call(&"sync_ports_for_state", _swing_state)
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

func _on_sal_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_sal_safety_pocket_2(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)

func _on_sal_safety_pocket_1(arg1: Variant) -> void:
	var pocket_id: String = str(arg1.name) if arg1 is Node else str(arg1)
	safety_pocket_triggered.emit(pocket_id, null)
