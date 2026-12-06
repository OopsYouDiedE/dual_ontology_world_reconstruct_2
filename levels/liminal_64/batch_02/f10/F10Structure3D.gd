@tool
class_name F10Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F10 · 哥特中殿三叶拱暗廊与高窗检修道（S04-01，36x24x20m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F10GothicNaveShellComposite3D          (GothicNaveShell)
##   2. F10NaveFloorCryptAndOrganComposite3D   (NaveFloorAndCrypt)
##   3. F10ClerestoryBridgeAndSluiceComposite3D(ClerestoryBridgeAndSluice)
##   4. F10TriforiumClerestoryAndTowersComposite3D (TriforiumAndTowers)
##   5. F10TraceryCapitalsAndWayfindingComposite3D (TraceryAndWayfinding)
##   6. F10LightingAndAtmosphereComposite3D    (LightingAndAtmosphere)
##   7. F10AcousticsAndPortsComposite3D        (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_02/f10/F10Materials.gd")

const NAVE_SHELL_PATH := "res://levels/liminal_64/batch_02/f10/F10GothicNaveShellComposite3D.gd"
const NAVE_FLOOR_PATH := "res://levels/liminal_64/batch_02/f10/F10NaveFloorCryptAndOrganComposite3D.gd"
const CLERESTORY_BRIDGE_PATH := "res://levels/liminal_64/batch_02/f10/F10ClerestoryBridgeAndSluiceComposite3D.gd"
const TRIFORIUM_TOWERS_PATH := "res://levels/liminal_64/batch_02/f10/F10TriforiumClerestoryAndTowersComposite3D.gd"
const TRACERY_WAYFINDING_PATH := "res://levels/liminal_64/batch_02/f10/F10TraceryCapitalsAndWayfindingComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_02/f10/F10LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_02/f10/F10AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "哥特中殿三叶拱暗廊与高窗检修道"
@export var archetype_code: String = "S04-01"
@export var footprint_meters: Vector3 = Vector3(36.0, 24.0, 20.0)

@export_enum("A_Canonical", "B_OrganPressureBayAdvance", "C_HourlyTraceryRift") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("ClerestoryBridgeAndSluice"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _bay_index: int = 0
var _stone_sluice_open: bool = false
var _water_channel_tier: int = 0

func _init() -> void:
	name = "F10Structure3D"
	template_id = "f10"
	room_label = "哥特中殿三叶拱暗廊与高窗检修道"
	structure_id = "F10"
	structure_name = "哥特中殿三叶拱暗廊与高窗检修道"
	source_code = "S04-01"
	archetype_code = "S04-01"
	envelope_size = Vector3(36.0, 24.0, 20.0)
	footprint_meters = Vector3(36.0, 24.0, 20.0)
	base_elevation = 0.0
	connected_buses = PackedStringArray(["PressureBus", "OpticPulse", "WaterBus", "ClockPulse"])
	reverb_tier = "REV_3"
	rt60_seconds = 5.4
	lot_size = 36
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("ClerestoryBridgeAndSluice") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_OrganPressureBayAdvance
			_bay_index = 2
			_stone_sluice_open = true
			_water_channel_tier = 2
		2:
			# C_HourlyTraceryRift
			_bay_index = 1
			_stone_sluice_open = false
			_water_channel_tier = 0
		_:
			# A_Canonical
			_bay_index = 0
			_stone_sluice_open = false
			_water_channel_tier = 0

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("ClerestoryBridgeAndSluice"):
		# 1. 中殿与三叶拱暗廊逻辑 SmartFloorZone3D（赋 F10Materials.dark_flagstone()）
		_build_nave_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var shell := _instantiate_composite(NAVE_SHELL_PATH, "GothicNaveShell")
		if shell != null:
			_set_if_present(shell, &"variant_mode", variant_mode)
			_call_rebuild(shell)

		var floor_crypt := _instantiate_composite(NAVE_FLOOR_PATH, "NaveFloorAndCrypt")
		if floor_crypt != null:
			_set_if_present(floor_crypt, &"variant_mode", variant_mode)
			_call_rebuild(floor_crypt)

		var bridge_sluice := _instantiate_composite(CLERESTORY_BRIDGE_PATH, "ClerestoryBridgeAndSluice")
		if bridge_sluice != null:
			_sync_bridge_sluice_node(bridge_sluice)
			_call_rebuild(bridge_sluice)

		var triforium := _instantiate_composite(TRIFORIUM_TOWERS_PATH, "TriforiumAndTowers")
		if triforium != null:
			_set_if_present(triforium, &"variant_mode", variant_mode)
			_call_rebuild(triforium)

		var tracery := _instantiate_composite(TRACERY_WAYFINDING_PATH, "TraceryAndWayfinding")
		if tracery != null:
			_set_if_present(tracery, &"variant_mode", variant_mode)
			_call_rebuild(tracery)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(3.0, 0.0, 10.0), "entry", "F10 West Nave Portal Entry (E0)")
		add_anchor("entry_east_e0", Vector3(33.0, 0.0, 10.0), "entry", "F10 East Nave Choir Entry (E0)")
		add_anchor("entry_triforium_n", Vector3(18.0, 8.0, 2.5), "entry", "F10 North Triforium Gallery (E2)")
		add_anchor("entry_triforium_s", Vector3(18.0, 8.0, 17.5), "entry", "F10 South Triforium Gallery (E2)")
		add_anchor("clerestory_walk", Vector3(18.0, 12.0, 17.8), "landmark", "F10 Clerestory Maintenance Walk (E3)")
		add_stage_socket(Vector3(18.0, 0.0, 10.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与高窗悬桥/石闸信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["GothicNaveShell", "NaveFloorAndCrypt", "TriforiumAndTowers", "TraceryAndWayfinding", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var bridge_sluice := _get_bridge_sluice()
	if bridge_sluice != null:
		_sync_bridge_sluice_node(bridge_sluice)
		_call_rebuild(bridge_sluice)

func _sync_bridge_sluice_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"bay_index", _bay_index)
	_set_if_present(node, &"stone_sluice_open", _stone_sluice_open)
	_set_if_present(node, &"water_channel_tier", _water_channel_tier)

func _build_nave_logical_floors() -> void:
	var flagstone := Mat.dark_flagstone()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_GothicNave", "x": 1.0, "y": 0.0, "z": 1.0, "w": 34.0, "d": 18.0, "room": "gothic_nave"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", flagstone)

	# E2 triforium passages (z 1.0..3.4 north, 16.6..19.0 south). Each has a 1.4m-wide stairwell notch at both
	# ends (x 1.0..10.6 and 25.4..35.0) where the E1 -> E2 masonry flights climb through the floor level.
	for is_north in [true, false]:
		var tag := "N" if is_north else "S"
		var fl2 := add_floor_poly(
			"Floor_E2_Triforium_%s" % tag, 8.0,
			_triforium_floor_outline(is_north),
			0.6, 10, "triforium_%s" % tag.to_lower()
		)
		_set_if_present(fl2, &"floor_material", flagstone)

	# E3 clerestory maintenance walks, sitting on top of the triforium blind wall (y 11.4..12.0)
	for is_north in [true, false]:
		var tag3 := "N" if is_north else "S"
		var z0: float = 1.0 if is_north else 16.6
		var fl3 := add_floor_rect(
			"Floor_E3_Clerestory_%s" % tag3, 1.0, 12.0, z0, 34.0, 2.4,
			0.6, 10, "clerestory_%s" % tag3.to_lower()
		)
		_set_if_present(fl3, &"floor_material", flagstone)

func _triforium_floor_outline(is_north: bool) -> PackedVector2Array:
	var north := PackedVector2Array([
		Vector2(1.0, 2.4), Vector2(10.6, 2.4), Vector2(10.6, 1.0), Vector2(25.4, 1.0),
		Vector2(25.4, 2.4), Vector2(35.0, 2.4), Vector2(35.0, 3.4), Vector2(1.0, 3.4),
	])
	if is_north:
		return north
	# south flank mirrors the north one about the nave centre line z = 10 (winding reversed to stay consistent)
	var south := PackedVector2Array()
	for i in range(north.size() - 1, -1, -1):
		south.append(Vector2(north[i].x, 20.0 - north[i].y))
	return south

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
			mi.material_override = Mat.warm_gray_limestone()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_bridge_sluice() -> Node3D:
	return get_node_or_null("ClerestoryBridgeAndSluice") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var bs := _get_bridge_sluice()
	if bs == null:
		return

	for sig_name in [&"bridge_phase_changed", &"sluice_phase_changed", &"bay_phase_changed", &"mechanism_phase_changed"]:
		if bs.has_signal(sig_name):
			var arity := _signal_arg_count(bs, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_bs_phase_changed_3")
				if not bs.is_connected(sig_name, cb3):
					bs.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_bs_phase_changed_2")
				if not bs.is_connected(sig_name, cb2):
					bs.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_bs_phase_changed_1")
				if not bs.is_connected(sig_name, cb1):
					bs.connect(sig_name, cb1)

	if bs.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_bs_bus_output")
		if not bs.is_connected(&"bus_output_emitted", cb_bus):
			bs.connect(&"bus_output_emitted", cb_bus)

	if bs.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_bs_safety_pocket")
		if not bs.is_connected(&"safety_pocket_entered", cb_safe):
			bs.connect(&"safety_pocket_entered", cb_safe)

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
	var bs := _get_bridge_sluice()
	if bs != null and bs.has_method(&"apply_pressure_bus"):
		bs.call(&"apply_pressure_bus", clamped)
		_refresh_cached_bs_state()
	elif bs != null:
		_bay_index = clampi(clamped, 0, 2)
		_stone_sluice_open = (clamped >= 2)
		_sync_bridge_sluice_node(bs)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var bs := _get_bridge_sluice()
	if bs != null and bs.has_method(&"apply_optic_pulse"):
		bs.call(&"apply_optic_pulse", pulse)
		_refresh_cached_bs_state()
	_sync_ports_and_emit()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var bs := _get_bridge_sluice()
	if bs != null and bs.has_method(&"apply_water_bus"):
		bs.call(&"apply_water_bus", clamped)
		_refresh_cached_bs_state()
	elif bs != null:
		_water_channel_tier = clamped
		_stone_sluice_open = (clamped >= 2)
		_sync_bridge_sluice_node(bs)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var bs := _get_bridge_sluice()
	if bs != null and bs.has_method(&"apply_clock_pulse"):
		bs.call(&"apply_clock_pulse", pulse)
		_refresh_cached_bs_state()
	elif bs != null:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_bay_index = (_bay_index + 1) % 3
			_sync_bridge_sluice_node(bs)
	_sync_ports_and_emit()

func _refresh_cached_bs_state() -> void:
	var bs := _get_bridge_sluice()
	if bs == null:
		return
	var bi: Variant = bs.get(&"bay_index")
	if bi != null:
		_bay_index = int(bi)
	var so: Variant = bs.get(&"stone_sluice_open")
	if so != null:
		_stone_sluice_open = bool(so)
	var wt: Variant = bs.get(&"water_channel_tier")
	if wt != null:
		_water_channel_tier = int(wt)

func _on_bs_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "ClerestoryBridgeAndSluice"
	var phase := "IDLE"
	var tier_idx := _bay_index
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_bs_phase(mover_id, phase, tier_idx)

func _on_bs_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_bs_phase("ClerestoryBridgeAndSluice", String(phase), int(tier_idx))

func _on_bs_phase_changed_1(phase: Variant) -> void:
	_dispatch_bs_phase("ClerestoryBridgeAndSluice", String(phase), _bay_index)

func _dispatch_bs_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_bs_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _bay_index, _stone_sluice_open, _water_channel_tier)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _bay_index, _stone_sluice_open)
	else:
		result = aco.call(&"sync_ports_for_state", _bay_index)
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

func _on_bs_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_bs_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
