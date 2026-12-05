@tool
class_name F07Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F07 · 单跨拱棚站台与下沉轨槽（S01-01，巴黎奥赛，32x24x48m）总装与四总线信号路由。
## 组装全部 7 个真实复合构件（零占位）：
##   1. F07TrainShedArchComposite3D          (TrainShedArch)
##   2. F07TracksCarriageAndClockComposite3D (TracksCarriageAndClock)
##   3. F07TraverseBridgeAndTroughComposite3D(TraverseBridgeAndTrough)
##   4. F07PlatformsAndCatwalksComposite3D   (PlatformsAndCatwalks)
##   5. F07TrimAndWayfindingComposite3D      (TrimAndWayfinding)
##   6. F07LightingAndAtmosphereComposite3D  (LightingAndAtmosphere)
##   7. F07AcousticsAndPortsComposite3D      (AcousticsAndPorts)

const MATERIALS_PATH := "res://levels/liminal_64/batch_01/f07/F07Materials.gd"
const TRAIN_SHED_PATH := "res://levels/liminal_64/batch_01/f07/F07TrainShedArchComposite3D.gd"
const TRACKS_CLOCK_PATH := "res://levels/liminal_64/batch_01/f07/F07TracksCarriageAndClockComposite3D.gd"
const TRAVERSE_BRIDGE_PATH := "res://levels/liminal_64/batch_01/f07/F07TraverseBridgeAndTroughComposite3D.gd"
const PLATFORMS_CATWALKS_PATH := "res://levels/liminal_64/batch_01/f07/F07PlatformsAndCatwalksComposite3D.gd"
const TRIM_WAYFINDING_PATH := "res://levels/liminal_64/batch_01/f07/F07TrimAndWayfindingComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_01/f07/F07LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_01/f07/F07AcousticsAndPortsComposite3D.gd"

@export_enum("A_Canonical", "B_FloodedTroughBarge", "C_OpticLockMaintenance") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			build_structure()

var _bridge_index: int = 0
var _water_tier: int = 0
var _pressure_tier: int = 0
var _optic_locked: bool = false
var _maintenance_ladder_down: bool = false

func _init() -> void:
	name = "F07Structure3D"
	template_id = "f07"
	room_label = "单跨拱棚站台与下沉轨槽"
	structure_id = "F07"
	source_code = "S01-01"
	envelope_size = Vector3(32.0, 24.0, 48.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus", "ClockPulse", "OpticPulse"])
	reverb_tier = "REV_3"
	rt60_seconds = 4.8
	lot_size = 48
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_FloodedTroughBarge: W3 满水浮式驳船通中岛
			_bridge_index = 2
			_water_tier = 3
			_pressure_tier = 1
			_optic_locked = false
			_maintenance_ladder_down = false
		2:
			# C_OpticLockMaintenance: OPT_S 光电锁死 B1 放检修扶梯
			_bridge_index = 1
			_water_tier = 0
			_pressure_tier = 0
			_optic_locked = true
			_maintenance_ladder_down = true
		_:
			# A_Canonical: 常规 B0 干轨槽
			_bridge_index = 0
			_water_tier = 0
			_pressure_tier = 0
			_optic_locked = false
			_maintenance_ladder_down = false

func _resolve_basalt_material() -> StandardMaterial3D:
	if ResourceLoader.exists(MATERIALS_PATH):
		var mat_res: Resource = load(MATERIALS_PATH)
		if mat_res != null and mat_res.has_method(&"basalt_platform"):
			var m: Variant = mat_res.call(&"basalt_platform")
			if m is StandardMaterial3D:
				return m as StandardMaterial3D
	var fallback := StandardMaterial3D.new()
	fallback.resource_name = "F07_BasaltPlatformFallback"
	fallback.albedo_color = Color(0.24, 0.25, 0.27, 1.0)
	fallback.roughness = 0.82
	return fallback

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 1. 东西主站台、北大厅与跨轨天桥逻辑 SmartFloorZone3D（赋 F07Materials.basalt_platform()），避开中央 18m 下沉三股道轨槽
	_build_platform_logical_floors()

	# 2. 组装 F07 全部 7 个真实复合构件
	var comp_group := _ensure_group("Composites")

	var arch := _instantiate_composite(TRAIN_SHED_PATH, "TrainShedArch", comp_group)
	if arch != null:
		_set_if_present(arch, &"variant_mode", variant_mode)
		_call_rebuild(arch)

	var tracks := _instantiate_composite(TRACKS_CLOCK_PATH, "TracksCarriageAndClock", comp_group)
	if tracks != null:
		_set_if_present(tracks, &"variant_mode", variant_mode)
		_call_rebuild(tracks)

	var bridge := _instantiate_composite(TRAVERSE_BRIDGE_PATH, "TraverseBridgeAndTrough", comp_group)
	if bridge != null:
		_set_if_present(bridge, &"variant_mode", variant_mode)
		_set_if_present(bridge, &"bridge_index", _bridge_index)
		_set_if_present(bridge, &"water_tier", _water_tier)
		_set_if_present(bridge, &"optic_locked", _optic_locked)
		_set_if_present(bridge, &"maintenance_ladder_down", _maintenance_ladder_down)
		_call_rebuild(bridge)

	var platforms := _instantiate_composite(PLATFORMS_CATWALKS_PATH, "PlatformsAndCatwalks", comp_group)
	if platforms != null:
		_set_if_present(platforms, &"variant_mode", variant_mode)
		_call_rebuild(platforms)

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
	add_anchor("spawn_entry", Vector3(16.0, 0.0, 3.0), "entry", "F07 North Concourse Entry (E0)")
	add_anchor("entry_platform_w", Vector3(4.0, 0.0, 24.0), "entry", "F07 West Main Platform Entry (E0)")
	add_anchor("entry_platform_e", Vector3(28.0, 0.0, 24.0), "entry", "F07 East Main Platform Entry (E0)")
	add_anchor("entry_footbridge_w", Vector3(4.0, 4.0, 23.0), "entry", "F07 West Footbridge Entry (E1)")
	add_anchor("rail_tunnel_south", Vector3(16.0, -4.0, 45.0), "landmark", "F07 South Sunken Rail Tunnel (E-1)")
	add_stage_socket(Vector3(16.0, 0.0, 24.0))

	# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
	for node in _collect(func(n): return n.has_method("rebuild") and n != self):
		if not (node.get_parent() != null and node.get_parent().name == "Composites"):
			node.rebuild()
	_enforce_zero_placeholder_materials(self)

	# 5. 连接全部四总线与横移桥/轨槽信号
	_wire_runtime_signals()

func _build_platform_logical_floors() -> void:
	var basalt := _resolve_basalt_material()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_Concourse_N", "x": 1.0, "y": 0.0, "z": 1.0, "w": 30.0, "d": 5.5, "room": "concourse_n"},
		{"name": "Floor_E0_Platform_W", "x": 1.0, "y": 0.0, "z": 6.5, "w": 6.0, "d": 40.5, "room": "platform_w"},
		{"name": "Floor_E0_Platform_E", "x": 25.0, "y": 0.0, "z": 6.5, "w": 6.0, "d": 40.5, "room": "platform_e"},
		{"name": "Floor_E1_Footbridge", "x": 7.0, "y": 4.0, "z": 21.5, "w": 18.0, "d": 3.0, "room": "footbridge_e1"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", basalt)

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
			mi.material_override = _resolve_basalt_material()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_traverse_bridge() -> Node3D:
	return get_node_or_null("Composites/TraverseBridgeAndTrough") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("Composites/AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var bridge := _get_traverse_bridge()
	if bridge == null:
		return

	if bridge.has_signal(&"bridge_phase_changed"):
		var arity := _signal_arg_count(bridge, &"bridge_phase_changed")
		if arity == 3:
			var cb3 := Callable(self, &"_on_bridge_phase_changed_3")
			if not bridge.is_connected(&"bridge_phase_changed", cb3):
				bridge.connect(&"bridge_phase_changed", cb3)
		elif arity == 2:
			var cb2 := Callable(self, &"_on_bridge_phase_changed_2")
			if not bridge.is_connected(&"bridge_phase_changed", cb2):
				bridge.connect(&"bridge_phase_changed", cb2)
		else:
			var cb1 := Callable(self, &"_on_bridge_phase_changed_1")
			if not bridge.is_connected(&"bridge_phase_changed", cb1):
				bridge.connect(&"bridge_phase_changed", cb1)

	if bridge.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_bridge_bus_output")
		if not bridge.is_connected(&"bus_output_emitted", cb_bus):
			bridge.connect(&"bus_output_emitted", cb_bus)

	if bridge.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_bridge_safety_pocket")
		if not bridge.is_connected(&"safety_pocket_entered", cb_safe):
			bridge.connect(&"safety_pocket_entered", cb_safe)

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
	_water_tier = clampi(tier, 0, 3)
	var bridge := _get_traverse_bridge()
	if bridge != null and bridge.has_method(&"apply_water_bus"):
		bridge.call(&"apply_water_bus", _water_tier)
		_refresh_cached_bridge_state()
	elif bridge != null:
		_set_if_present(bridge, &"water_tier", _water_tier)
		_call_rebuild(bridge)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	_pressure_tier = clampi(tier, 0, 3)
	var bridge := _get_traverse_bridge()
	if bridge != null and bridge.has_method(&"apply_pressure_bus"):
		bridge.call(&"apply_pressure_bus", _pressure_tier)
		_refresh_cached_bridge_state()
	elif bridge != null and not _optic_locked:
		_bridge_index = clampi(_pressure_tier, 0, 2)
		_set_if_present(bridge, &"bridge_index", _bridge_index)
		_call_rebuild(bridge)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var bridge := _get_traverse_bridge()
	if bridge != null and bridge.has_method(&"apply_clock_pulse"):
		bridge.call(&"apply_clock_pulse", pulse)
		_refresh_cached_bridge_state()
	elif bridge != null and not _optic_locked:
		if pulse == "CLK_1" or pulse == "CLK_4":
			_bridge_index = (_bridge_index + 1) % 3
			_set_if_present(bridge, &"bridge_index", _bridge_index)
			_call_rebuild(bridge)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var bridge := _get_traverse_bridge()
	if bridge != null and bridge.has_method(&"apply_optic_pulse"):
		bridge.call(&"apply_optic_pulse", pulse)
		_refresh_cached_bridge_state()
	elif bridge != null:
		if pulse == "OPT_S":
			_optic_locked = true
			_bridge_index = 1
			_maintenance_ladder_down = true
		elif pulse == "OPT_OPEN":
			_optic_locked = false
			_maintenance_ladder_down = false
		_set_if_present(bridge, &"optic_locked", _optic_locked)
		_set_if_present(bridge, &"bridge_index", _bridge_index)
		_set_if_present(bridge, &"maintenance_ladder_down", _maintenance_ladder_down)
		_call_rebuild(bridge)
	_sync_ports_and_emit()

func _refresh_cached_bridge_state() -> void:
	var bridge := _get_traverse_bridge()
	if bridge == null:
		return
	var bi: Variant = bridge.get(&"bridge_index")
	if bi != null:
		_bridge_index = int(bi)
	var wt: Variant = bridge.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var ol: Variant = bridge.get(&"optic_locked")
	if ol != null:
		_optic_locked = bool(ol)
	var ml: Variant = bridge.get(&"maintenance_ladder_down")
	if ml != null:
		_maintenance_ladder_down = bool(ml)

func _on_bridge_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "TraverseBridgeAndTrough"
	var phase := "IDLE"
	var tier_idx := _bridge_index
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_bridge_phase(mover_id, phase, tier_idx)

func _on_bridge_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_bridge_phase("TraverseBridgeAndTrough", String(phase), int(tier_idx))

func _on_bridge_phase_changed_1(phase: Variant) -> void:
	_dispatch_bridge_phase("TraverseBridgeAndTrough", String(phase), _bridge_index)

func _dispatch_bridge_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_bridge_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _bridge_index, _water_tier, _optic_locked)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _water_tier, _optic_locked)
	else:
		result = aco.call(&"sync_ports_for_state", _bridge_index)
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

func _on_bridge_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_bridge_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
