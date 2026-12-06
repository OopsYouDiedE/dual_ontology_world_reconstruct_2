@tool
class_name F14Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F14 · 室外飞扶壁斜脊与滴水兽断桥（S04-02，36x24x16m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F14ButtressPiersAndArchesComposite3D     (ButtressPiersAndArches)
##   2. F14MoatPlazaAndLeadRoofComposite3D       (MoatAndLeadRoof)
##   3. F14SlidingBridgeAndGargoyleBusComposite3D(SlidingBridgeAndBus)
##   4. F14ParapetWalksAndSafeCorridorComposite3D(ParapetWalksAndCorridor)
##   5. F14PinnaclesGargoylesAndPlumbsComposite3D(PinnaclesAndGargoyles)
##   6. F14LightingAndAtmosphereComposite3D      (LightingAndAtmosphere)
##   7. F14AcousticsAndPortsComposite3D          (AcousticsAndPorts)

const MATERIALS_PATH := "res://levels/liminal_64/batch_02/f14/F14Materials.gd"
const BUTTRESS_PIERS_PATH := "res://levels/liminal_64/batch_02/f14/F14ButtressPiersAndArchesComposite3D.gd"
const MOAT_ROOF_PATH := "res://levels/liminal_64/batch_02/f14/F14MoatPlazaAndLeadRoofComposite3D.gd"
const SLIDING_BRIDGE_PATH := "res://levels/liminal_64/batch_02/f14/F14SlidingBridgeAndGargoyleBusComposite3D.gd"
const PARAPET_WALKS_PATH := "res://levels/liminal_64/batch_02/f14/F14ParapetWalksAndSafeCorridorComposite3D.gd"
const PINNACLES_GARGOYLES_PATH := "res://levels/liminal_64/batch_02/f14/F14PinnaclesGargoylesAndPlumbsComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_02/f14/F14LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_02/f14/F14AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "室外飞扶壁斜脊与滴水兽断桥"
@export var archetype_code: String = "S04-02"
@export var footprint_meters: Vector3 = Vector3(36.0, 24.0, 16.0)

@export_enum("A_Canonical", "B_FloodPeakBridgeG2", "C_CollapsedArchVoid") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("SlidingBridgeAndBus"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _bridge_slot: int = 0
var _gargoyle_spouting: bool = false
var _water_tier: int = 0

func _init() -> void:
	name = "F14Structure3D"
	template_id = "f14"
	room_label = "室外飞扶壁斜脊与滴水兽断桥"
	structure_id = "F14"
	structure_name = "室外飞扶壁斜脊与滴水兽断桥"
	source_code = "S04-02"
	archetype_code = "S04-02"
	envelope_size = Vector3(36.0, 24.0, 16.0)
	footprint_meters = Vector3(36.0, 24.0, 16.0)
	base_elevation = 0.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus", "OpticPulse", "ClockPulse"])
	reverb_tier = "REV_0"
	rt60_seconds = 0.9
	lot_size = 36
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("SlidingBridgeAndBus") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_FloodPeakBridgeG2
			_bridge_slot = 2
			_gargoyle_spouting = true
			_water_tier = 3
		2:
			# C_CollapsedArchVoid
			_bridge_slot = 0
			_gargoyle_spouting = false
			_water_tier = 0
		_:
			# A_Canonical
			_bridge_slot = 0
			_gargoyle_spouting = false
			_water_tier = 0

func _resolve_stone_material() -> StandardMaterial3D:
	if ResourceLoader.exists(MATERIALS_PATH):
		var mat_res: Resource = load(MATERIALS_PATH)
		if mat_res != null:
			for fn_name in [&"weathered_limestone", &"parapet_flagstone", &"stone_walkway", &"buttress_ashlar"]:
				if mat_res.has_method(fn_name):
					var m: Variant = mat_res.call(fn_name)
					if m is StandardMaterial3D:
						return m as StandardMaterial3D
	var fallback := StandardMaterial3D.new()
	fallback.resource_name = "F14_ButtressStoneFallback"
	fallback.albedo_color = Color(0.28, 0.27, 0.25, 1.0)
	fallback.roughness = 0.84
	return fallback

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("SlidingBridgeAndBus"):
		# 1. 底层回廊与 E2 檐口步道逻辑 SmartFloorZone3D（确保 derive_lot() 返回可走格）
		_build_buttress_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var piers := _instantiate_composite(BUTTRESS_PIERS_PATH, "ButtressPiersAndArches")
		if piers != null:
			_set_if_present(piers, &"variant_mode", variant_mode)
			_call_rebuild(piers)

		var moat := _instantiate_composite(MOAT_ROOF_PATH, "MoatAndLeadRoof")
		if moat != null:
			_set_if_present(moat, &"variant_mode", variant_mode)
			_call_rebuild(moat)

		var bridge := _instantiate_composite(SLIDING_BRIDGE_PATH, "SlidingBridgeAndBus")
		if bridge != null:
			_sync_bridge_node(bridge)
			_call_rebuild(bridge)

		var parapet := _instantiate_composite(PARAPET_WALKS_PATH, "ParapetWalksAndCorridor")
		if parapet != null:
			_set_if_present(parapet, &"variant_mode", variant_mode)
			_call_rebuild(parapet)

		var pinnacles := _instantiate_composite(PINNACLES_GARGOYLES_PATH, "PinnaclesAndGargoyles")
		if pinnacles != null:
			_set_if_present(pinnacles, &"variant_mode", variant_mode)
			_call_rebuild(pinnacles)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(3.0, 0.0, 8.0), "entry", "F14 West Cloister Walk Entry (E0)")
		add_anchor("entry_east_e0", Vector3(33.0, 0.0, 8.0), "entry", "F14 East Cloister Walk Entry (E0)")
		add_anchor("entry_gargoyle_w", Vector3(3.0, 8.0, 4.0), "entry", "F14 West Gargoyle Parapet Entry (E2)")
		add_anchor("entry_gargoyle_e", Vector3(33.0, 8.0, 4.0), "entry", "F14 East Gargoyle Parapet Entry (E2)")
		add_anchor("parapet_door_s", Vector3(18.0, 16.0, 2.0), "landmark", "F14 High Clerestory Parapet Door (E4)")
		add_stage_socket(Vector3(18.0, 0.0, 8.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与滴水兽滑桥信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["ButtressPiersAndArches", "MoatAndLeadRoof", "ParapetWalksAndCorridor", "PinnaclesAndGargoyles", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var bridge := _get_sliding_bridge()
	if bridge != null:
		_sync_bridge_node(bridge)
		_call_rebuild(bridge)

func _sync_bridge_node(bridge: Node3D) -> void:
	_set_if_present(bridge, &"variant_mode", variant_mode)
	_set_if_present(bridge, &"bridge_slot", _bridge_slot)
	_set_if_present(bridge, &"gargoyle_spouting", _gargoyle_spouting)
	_set_if_present(bridge, &"water_tier", _water_tier)

func _build_buttress_logical_floors() -> void:
	var stone := _resolve_stone_material()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_CloisterWalk", "x": 1.0, "y": 0.0, "z": 1.0, "w": 34.0, "d": 14.0, "room": "cloister_walk_e0"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", stone)
	# E2 parapet walk: notched around the E1->E2 safe-corridor stairwell (x 19.5..25, z 1..2.7) so the flight keeps headroom.
	var e2 := add_floor_poly("Floor_E2_ParapetWalk", 8.0, PackedVector2Array([
		Vector2(1.0, 1.0), Vector2(19.5, 1.0), Vector2(19.5, 2.7), Vector2(25.0, 2.7),
		Vector2(25.0, 1.0), Vector2(35.0, 1.0), Vector2(35.0, 4.0), Vector2(1.0, 4.0),
	]), 0.6, 10, "parapet_walk_e2")
	_set_if_present(e2, &"floor_material", stone)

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
			mi.material_override = _resolve_stone_material()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_sliding_bridge() -> Node3D:
	return get_node_or_null("SlidingBridgeAndBus") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var bridge := _get_sliding_bridge()
	if bridge == null:
		return

	for sig_name in [&"bridge_phase_changed", &"gargoyle_phase_changed", &"sluice_phase_changed", &"mechanism_phase_changed"]:
		if bridge.has_signal(sig_name):
			var arity := _signal_arg_count(bridge, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_bridge_phase_changed_3")
				if not bridge.is_connected(sig_name, cb3):
					bridge.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_bridge_phase_changed_2")
				if not bridge.is_connected(sig_name, cb2):
					bridge.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_bridge_phase_changed_1")
				if not bridge.is_connected(sig_name, cb1):
					bridge.connect(sig_name, cb1)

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
	var clamped := clampi(tier, 0, 3)
	var bridge := _get_sliding_bridge()
	if bridge != null and bridge.has_method(&"apply_water_bus"):
		bridge.call(&"apply_water_bus", clamped)
		_refresh_cached_bridge_state()
	elif bridge != null:
		_water_tier = clamped
		_gargoyle_spouting = (clamped >= 2)
		_bridge_slot = 2 if clamped >= 3 else (1 if clamped == 2 else 0)
		_sync_bridge_node(bridge)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var bridge := _get_sliding_bridge()
	if bridge != null and bridge.has_method(&"apply_pressure_bus"):
		bridge.call(&"apply_pressure_bus", clamped)
		_refresh_cached_bridge_state()
	elif bridge != null:
		_bridge_slot = clampi(clamped, 0, 2)
		_sync_bridge_node(bridge)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var bridge := _get_sliding_bridge()
	if bridge != null and bridge.has_method(&"apply_optic_pulse"):
		bridge.call(&"apply_optic_pulse", pulse)
		_refresh_cached_bridge_state()
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var bridge := _get_sliding_bridge()
	if bridge != null and bridge.has_method(&"apply_clock_pulse"):
		bridge.call(&"apply_clock_pulse", pulse)
		_refresh_cached_bridge_state()
	elif bridge != null:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_bridge_slot = (_bridge_slot + 1) % 3
			_sync_bridge_node(bridge)
	_sync_ports_and_emit()

func _refresh_cached_bridge_state() -> void:
	var bridge := _get_sliding_bridge()
	if bridge == null:
		return
	var bs: Variant = bridge.get(&"bridge_slot")
	if bs != null:
		_bridge_slot = int(bs)
	var gs: Variant = bridge.get(&"gargoyle_spouting")
	if gs != null:
		_gargoyle_spouting = bool(gs)
	var wt: Variant = bridge.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)

func _on_bridge_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "SlidingBridgeAndBus"
	var phase := "IDLE"
	var tier_idx := _bridge_slot
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_bridge_phase(mover_id, phase, tier_idx)

func _on_bridge_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_bridge_phase("SlidingBridgeAndBus", String(phase), int(tier_idx))

func _on_bridge_phase_changed_1(phase: Variant) -> void:
	_dispatch_bridge_phase("SlidingBridgeAndBus", String(phase), _bridge_slot)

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
		result = aco.call(&"sync_ports_for_state", _bridge_slot, _gargoyle_spouting, _water_tier)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _bridge_slot, _water_tier)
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

func _on_bridge_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_bridge_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
