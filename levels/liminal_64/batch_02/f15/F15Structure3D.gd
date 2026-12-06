@tool
class_name F15Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F15 · 爱丁堡叠层坡地石屋（S07-01，24x24x28m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F15TenementShellAndVaultsComposite3D  (TenementShellAndVaults)
##   2. F15ClosesStreetsAndCellarsComposite3D (ClosesAndCellars)
##   3. F15HoistBridgeAndFloodBusComposite3D  (HoistBridgeAndBus)
##   4. F15BridgesDormersAndStairsComposite3D (BridgesAndStairs)
##   5. F15ChimneysWindowsAndSignsComposite3D (ChimneysAndSigns)
##   6. F15LightingAndAtmosphereComposite3D   (LightingAndAtmosphere)
##   7. F15AcousticsAndPortsComposite3D       (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_02/f15/F15Materials.gd")

const TENEMENT_SHELL_PATH := "res://levels/liminal_64/batch_02/f15/F15TenementShellAndVaultsComposite3D.gd"
const CLOSES_CELLARS_PATH := "res://levels/liminal_64/batch_02/f15/F15ClosesStreetsAndCellarsComposite3D.gd"
const HOIST_BRIDGE_PATH := "res://levels/liminal_64/batch_02/f15/F15HoistBridgeAndFloodBusComposite3D.gd"
const BRIDGES_STAIRS_PATH := "res://levels/liminal_64/batch_02/f15/F15BridgesDormersAndStairsComposite3D.gd"
const CHIMNEYS_SIGNS_PATH := "res://levels/liminal_64/batch_02/f15/F15ChimneysWindowsAndSignsComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_02/f15/F15LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_02/f15/F15AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "爱丁堡叠层坡地石屋"
@export var archetype_code: String = "S07-01"
@export var footprint_meters: Vector3 = Vector3(24.0, 24.0, 28.0)

@export_enum("A_Canonical", "B_FloodPeakFloatingBridge", "C_DoubleLoopCellarCut") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("HoistBridgeAndBus"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _lift_slot: int = 1
var _water_tier: int = 0
var _floodgate_open: bool = false

func _init() -> void:
	name = "F15Structure3D"
	template_id = "f15"
	room_label = "爱丁堡叠层坡地石屋"
	structure_id = "F15"
	structure_name = "爱丁堡叠层坡地石屋"
	source_code = "S07-01"
	archetype_code = "S07-01"
	envelope_size = Vector3(24.0, 24.0, 28.0)
	footprint_meters = Vector3(24.0, 24.0, 28.0)
	base_elevation = -8.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus", "ClockPulse", "OpticPulse"])
	reverb_tier = "REV_1"
	rt60_seconds = 1.9
	lot_size = 28
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("HoistBridgeAndBus") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_FloodPeakFloatingBridge
			_lift_slot = 3
			_water_tier = 3
			_floodgate_open = true
		2:
			# C_DoubleLoopCellarCut
			_lift_slot = 0
			_water_tier = 0
			_floodgate_open = false
		_:
			# A_Canonical
			_lift_slot = 1
			_water_tier = 0
			_floodgate_open = false

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("HoistBridgeAndBus"):
		# 1. 上街/中巷/底层暗街多标高逻辑 SmartFloorZone3D（赋 F15Materials.rain_granite_cobble()）
		_build_tenement_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var shell := _instantiate_composite(TENEMENT_SHELL_PATH, "TenementShellAndVaults")
		if shell != null:
			_set_if_present(shell, &"variant_mode", variant_mode)
			_call_rebuild(shell)

		var closes := _instantiate_composite(CLOSES_CELLARS_PATH, "ClosesAndCellars")
		if closes != null:
			_set_if_present(closes, &"variant_mode", variant_mode)
			_call_rebuild(closes)

		var hoist := _instantiate_composite(HOIST_BRIDGE_PATH, "HoistBridgeAndBus")
		if hoist != null:
			_sync_hoist_node(hoist)
			_call_rebuild(hoist)

		var bridges := _instantiate_composite(BRIDGES_STAIRS_PATH, "BridgesAndStairs")
		if bridges != null:
			_set_if_present(bridges, &"variant_mode", variant_mode)
			_call_rebuild(bridges)

		var chimneys := _instantiate_composite(CHIMNEYS_SIGNS_PATH, "ChimneysAndSigns")
		if chimneys != null:
			_set_if_present(chimneys, &"variant_mode", variant_mode)
			_call_rebuild(chimneys)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(8.0, 0.0, 3.0), "entry", "F15 North Lower Close Entry (E0)")
		add_anchor("entry_mid_wynd_w", Vector3(2.5, 4.0, 12.0), "entry", "F15 West Mid Wynd Entry (E1)")
		add_anchor("entry_bridge_street_e", Vector3(21.5, 8.0, 16.0), "entry", "F15 East Bridge Street Entry (E2)")
		add_anchor("entry_high_street_s", Vector3(12.0, 16.0, 25.0), "entry", "F15 South High Street Entry (E4)")
		add_stage_socket(Vector3(12.0, 0.0, 14.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与吊桥/防洪闸信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["TenementShellAndVaults", "ClosesAndCellars", "BridgesAndStairs", "ChimneysAndSigns", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var hoist := _get_hoist_bridge()
	if hoist != null:
		_sync_hoist_node(hoist)
		_call_rebuild(hoist)

func _sync_hoist_node(hoist: Node3D) -> void:
	_set_if_present(hoist, &"variant_mode", variant_mode)
	_set_if_present(hoist, &"lift_slot", _lift_slot)
	_set_if_present(hoist, &"water_tier", _water_tier)
	_set_if_present(hoist, &"floodgate_open", _floodgate_open)

func _build_tenement_logical_floors() -> void:
	var cobble := Mat.rain_granite_cobble()
	# 中央 19° 密闭石巷坡道（x 10.2..13.8）从 E0 一路穿过 E1/E2 楼板高度：E1、E2 楼板在坡道宽度处开槽，
	# 否则楼板压住坡道（净空 < 胶囊高）。E4 高街楼板在 B 梯段（x 13.6..15.6）上方开槽，并向南北延伸到 z=17 作为出口。
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_LowerClose", "x": 1.0, "y": 0.0, "z": 1.0, "w": 22.0, "d": 10.0, "room": "lower_close_e0"},
		{"name": "Floor_E1_MidWynd", "x": 1.0, "y": 4.0, "z": 9.0, "w": 9.2, "d": 8.0, "room": "mid_wynd_e1"},
		{"name": "Floor_E1_MidWynd_E", "x": 13.8, "y": 4.0, "z": 9.0, "w": 9.2, "d": 8.0, "room": "mid_wynd_e1"},
		{"name": "Floor_E2_BridgeStreet", "x": 1.0, "y": 8.0, "z": 13.0, "w": 9.2, "d": 8.0, "room": "bridge_street_e2"},
		{"name": "Floor_E2_BridgeStreet_E", "x": 13.8, "y": 8.0, "z": 13.0, "w": 9.2, "d": 8.0, "room": "bridge_street_e2"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", cobble)

	var e4_poly := PackedVector2Array([
		Vector2(1.0, 17.0), Vector2(23.0, 17.0), Vector2(23.0, 27.0),
		Vector2(15.6, 27.0), Vector2(15.6, 18.3), Vector2(13.6, 18.3), Vector2(13.6, 27.0),
		Vector2(1.0, 27.0),
	])
	var e4 := add_floor_poly("Floor_E4_HighStreet", 16.0, e4_poly, 0.6, 10, "high_street_e4")
	_set_if_present(e4, &"floor_material", cobble)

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
			mi.material_override = Mat.soot_sandstone()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_hoist_bridge() -> Node3D:
	return get_node_or_null("HoistBridgeAndBus") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var hoist := _get_hoist_bridge()
	if hoist == null:
		return

	for sig_name in [&"hoist_phase_changed", &"bridge_phase_changed", &"flood_phase_changed", &"mechanism_phase_changed"]:
		if hoist.has_signal(sig_name):
			var arity := _signal_arg_count(hoist, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_hoist_phase_changed_3")
				if not hoist.is_connected(sig_name, cb3):
					hoist.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_hoist_phase_changed_2")
				if not hoist.is_connected(sig_name, cb2):
					hoist.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_hoist_phase_changed_1")
				if not hoist.is_connected(sig_name, cb1):
					hoist.connect(sig_name, cb1)

	if hoist.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_hoist_bus_output")
		if not hoist.is_connected(&"bus_output_emitted", cb_bus):
			hoist.connect(&"bus_output_emitted", cb_bus)

	if hoist.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_hoist_safety_pocket")
		if not hoist.is_connected(&"safety_pocket_entered", cb_safe):
			hoist.connect(&"safety_pocket_entered", cb_safe)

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

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var hoist := _get_hoist_bridge()
	if hoist != null and hoist.has_method(&"apply_water_bus"):
		hoist.call(&"apply_water_bus", clamped)
		_refresh_cached_hoist_state()
	elif hoist != null:
		_water_tier = clamped
		_floodgate_open = (clamped >= 2)
		_lift_slot = clamped
		_sync_hoist_node(hoist)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var hoist := _get_hoist_bridge()
	if hoist != null and hoist.has_method(&"apply_pressure_bus"):
		hoist.call(&"apply_pressure_bus", clamped)
		_refresh_cached_hoist_state()
	elif hoist != null:
		_lift_slot = clamped
		_sync_hoist_node(hoist)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var hoist := _get_hoist_bridge()
	if hoist != null and hoist.has_method(&"apply_clock_pulse"):
		hoist.call(&"apply_clock_pulse", pulse)
		_refresh_cached_hoist_state()
	elif hoist != null:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_lift_slot = (_lift_slot + 1) % 4
			_sync_hoist_node(hoist)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var hoist := _get_hoist_bridge()
	if hoist != null and hoist.has_method(&"apply_optic_pulse"):
		hoist.call(&"apply_optic_pulse", pulse)
		_refresh_cached_hoist_state()
	_sync_ports_and_emit()

func _refresh_cached_hoist_state() -> void:
	var hoist := _get_hoist_bridge()
	if hoist == null:
		return
	var ls: Variant = hoist.get(&"lift_slot")
	if ls != null:
		_lift_slot = int(ls)
	var wt: Variant = hoist.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var fg: Variant = hoist.get(&"floodgate_open")
	if fg != null:
		_floodgate_open = bool(fg)

func _on_hoist_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "HoistBridgeAndBus"
	var phase := "IDLE"
	var tier_idx := _lift_slot
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_hoist_phase(mover_id, phase, tier_idx)

func _on_hoist_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_hoist_phase("HoistBridgeAndBus", String(phase), int(tier_idx))

func _on_hoist_phase_changed_1(phase: Variant) -> void:
	_dispatch_hoist_phase("HoistBridgeAndBus", String(phase), _lift_slot)

func _dispatch_hoist_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_hoist_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _lift_slot, _water_tier, _floodgate_open)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _lift_slot, _water_tier)
	else:
		result = aco.call(&"sync_ports_for_state", _lift_slot)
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

func _on_hoist_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_hoist_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
