@tool
class_name F24Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F24 · 峡谷铁索吊桥与输水压力管（S10-05，16x24x48m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F24AnchorTowersAndGorgeComposite3D         (AnchorTowersAndGorge)
##   2. F24TwinPenstocksAndSaddlePiersComposite3D  (TwinPenstocksAndPiers)
##   3. F24SuspensionDeckAndPenstockTrolleyComposite3D (SuspensionDeckAndTrolley)
##   4. F24CliffRampsAndAuxBridgeComposite3D       (CliffRampsAndAuxBridge)
##   5. F24CablesRivetsMultiMeshComposite3D        (CablesRivetsMultiMesh)
##   6. F24LightingAndAtmosphereComposite3D        (LightingAndAtmosphere)
##   7. F24AcousticsAndPortsComposite3D            (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_03/f24/F24Materials.gd")

const ANCHOR_TOWERS_PATH := "res://levels/liminal_64/batch_03/f24/F24AnchorTowersAndGorgeComposite3D.gd"
const TWIN_PENSTOCKS_PATH := "res://levels/liminal_64/batch_03/f24/F24TwinPenstocksAndSaddlePiersComposite3D.gd"
const SUSPENSION_DECK_PATH := "res://levels/liminal_64/batch_03/f24/F24SuspensionDeckAndPenstockTrolleyComposite3D.gd"
const CLIFF_RAMPS_PATH := "res://levels/liminal_64/batch_03/f24/F24CliffRampsAndAuxBridgeComposite3D.gd"
const CABLES_RIVETS_PATH := "res://levels/liminal_64/batch_03/f24/F24CablesRivetsMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_03/f24/F24LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_03/f24/F24AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "峡谷铁索吊桥与输水压力管"
@export var archetype_code: String = "S10-05"
@export var footprint_meters: Vector3 = Vector3(16.0, 24.0, 48.0)

@export_enum("A_Canonical", "B_PressurizedH1C3", "C_RupturedWaterCurtain") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("SuspensionDeckAndTrolley"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _deck_slot: int = 0
var _trolley_slot: int = 0
var _water_tier: int = 1

func _init() -> void:
	name = "F24Structure3D"
	template_id = "f24"
	room_label = "峡谷铁索吊桥与输水压力管"
	structure_id = "F24"
	structure_name = "峡谷铁索吊桥与输水压力管"
	source_code = "S10-05"
	archetype_code = "S10-05"
	envelope_size = Vector3(16.0, 24.0, 48.0)
	footprint_meters = Vector3(16.0, 24.0, 48.0)
	base_elevation = -8.0
	connected_buses = PackedStringArray(["PressureBus", "WaterBus", "OpticPulse"])
	reverb_tier = "REV_2"
	rt60_seconds = 2.9
	lot_size = 48
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("SuspensionDeckAndTrolley") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_PressurizedH1C3
			_deck_slot = 1
			_trolley_slot = 3
			_water_tier = 2
		2:
			# C_RupturedWaterCurtain
			_deck_slot = 0
			_trolley_slot = 1
			_water_tier = 3
		_:
			# A_Canonical
			_deck_slot = 0
			_trolley_slot = 0
			_water_tier = 1

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("SuspensionDeckAndTrolley"):
		# 1. 两端方石桥塔平台与压力管顶检修道逻辑 SmartFloorZone3D（赋 F24Materials.grey_plank_and_pier()）
		_build_bridge_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var towers := _instantiate_composite(ANCHOR_TOWERS_PATH, "AnchorTowersAndGorge")
		if towers != null:
			_set_if_present(towers, &"variant_mode", variant_mode)
			_call_rebuild(towers)

		var penstocks := _instantiate_composite(TWIN_PENSTOCKS_PATH, "TwinPenstocksAndPiers")
		if penstocks != null:
			_set_if_present(penstocks, &"variant_mode", variant_mode)
			_call_rebuild(penstocks)

		var deck_trolley := _instantiate_composite(SUSPENSION_DECK_PATH, "SuspensionDeckAndTrolley")
		if deck_trolley != null:
			_sync_deck_trolley_node(deck_trolley)
			_call_rebuild(deck_trolley)

		var ramps := _instantiate_composite(CLIFF_RAMPS_PATH, "CliffRampsAndAuxBridge")
		if ramps != null:
			_set_if_present(ramps, &"variant_mode", variant_mode)
			_call_rebuild(ramps)

		var cables := _instantiate_composite(CABLES_RIVETS_PATH, "CablesRivetsMultiMesh")
		if cables != null:
			_set_if_present(cables, &"variant_mode", variant_mode)
			_call_rebuild(cables)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(8.0, 4.0, 3.0), "entry", "F24 North Suspension Tower Entry (E1)")
		add_anchor("entry_south_e1", Vector3(8.0, 4.0, 45.0), "entry", "F24 South Suspension Tower Entry (E1)")
		add_anchor("entry_penstock_n", Vector3(4.0, 0.0, 3.0), "entry", "F24 North Penstock Valve Chamber (E0)")
		add_anchor("entry_penstock_s", Vector3(4.0, 0.0, 45.0), "entry", "F24 South Penstock Valve Chamber (E0)")
		add_stage_socket(Vector3(8.0, 4.0, 24.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与吊桥/压力管台车信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["AnchorTowersAndGorge", "TwinPenstocksAndPiers", "CliffRampsAndAuxBridge", "CablesRivetsMultiMesh", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var dt := _get_deck_trolley()
	if dt != null:
		_sync_deck_trolley_node(dt)
		_call_rebuild(dt)

func _sync_deck_trolley_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"deck_slot", _deck_slot)
	_set_if_present(node, &"trolley_slot", _trolley_slot)
	_set_if_present(node, &"water_tier", _water_tier)

func _build_bridge_logical_floors() -> void:
	var pier_mat := Mat.grey_plank_and_pier()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E1_NorthTowerApron", "x": 1.0, "y": 4.0, "z": 0.5, "w": 14.0, "d": 8.0, "room": "north_tower_e1"},
		{"name": "Floor_E1_SouthTowerApron", "x": 1.0, "y": 4.0, "z": 39.5, "w": 14.0, "d": 8.0, "room": "south_tower_e1"},
		{"name": "Floor_E1_SuspensionSpan", "x": 9.5, "y": 4.0, "z": 8.5, "w": 3.2, "d": 31.0, "room": "suspension_span"},
		{"name": "Floor_E0_PenstockWalk", "x": 2.4, "y": 0.0, "z": 0.5, "w": 2.8, "d": 47.0, "room": "penstock_walk"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", pier_mat)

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
			mi.material_override = Mat.deep_blue_granite_cliff()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_deck_trolley() -> Node3D:
	return get_node_or_null("SuspensionDeckAndTrolley") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var dt := _get_deck_trolley()
	if dt == null:
		return

	for sig_name in [&"trolley_phase_changed", &"deck_phase_changed", &"penstock_phase_changed", &"mechanism_phase_changed"]:
		if dt.has_signal(sig_name):
			var arity := _signal_arg_count(dt, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_dt_phase_changed_3")
				if not dt.is_connected(sig_name, cb3):
					dt.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_dt_phase_changed_2")
				if not dt.is_connected(sig_name, cb2):
					dt.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_dt_phase_changed_1")
				if not dt.is_connected(sig_name, cb1):
					dt.connect(sig_name, cb1)

	if dt.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_dt_bus_output")
		if not dt.is_connected(&"bus_output_emitted", cb_bus):
			dt.connect(&"bus_output_emitted", cb_bus)

	if dt.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_dt_safety_pocket")
		if not dt.is_connected(&"safety_pocket_entered", cb_safe):
			dt.connect(&"safety_pocket_entered", cb_safe)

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
	var dt := _get_deck_trolley()
	if dt != null and dt.has_method(&"apply_pressure_bus"):
		dt.call(&"apply_pressure_bus", clamped)
		_refresh_cached_dt_state()
	elif dt != null:
		_deck_slot = 1 if clamped >= 2 else 0
		_trolley_slot = clamped
		_sync_deck_trolley_node(dt)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var dt := _get_deck_trolley()
	if dt != null and dt.has_method(&"apply_optic_pulse"):
		dt.call(&"apply_optic_pulse", pulse)
		_refresh_cached_dt_state()
	_sync_ports_and_emit()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var dt := _get_deck_trolley()
	if dt != null and dt.has_method(&"apply_water_bus"):
		dt.call(&"apply_water_bus", clamped)
		_refresh_cached_dt_state()
	elif dt != null:
		_water_tier = clamped
		_sync_deck_trolley_node(dt)
	_sync_ports_and_emit()

func _refresh_cached_dt_state() -> void:
	var dt := _get_deck_trolley()
	if dt == null:
		return
	var ds: Variant = dt.get(&"deck_slot")
	if ds != null:
		_deck_slot = int(ds)
	var ts: Variant = dt.get(&"trolley_slot")
	if ts != null:
		_trolley_slot = int(ts)
	var wt: Variant = dt.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)

func _on_dt_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "SuspensionDeckAndTrolley"
	var phase := "IDLE"
	var tier_idx := _trolley_slot
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_dt_phase(mover_id, phase, tier_idx)

func _on_dt_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_dt_phase("SuspensionDeckAndTrolley", str(phase), int(tier_idx))

func _on_dt_phase_changed_1(phase: Variant) -> void:
	_dispatch_dt_phase("SuspensionDeckAndTrolley", str(phase), _trolley_slot)

func _dispatch_dt_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_dt_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _deck_slot, _trolley_slot, _water_tier)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _deck_slot, _trolley_slot)
	else:
		result = aco.call(&"sync_ports_for_state", _trolley_slot)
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

func _on_dt_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_dt_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
