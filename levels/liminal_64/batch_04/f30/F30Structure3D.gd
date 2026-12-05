@tool
class_name F30Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F30 · 水库沉没村镇屋顶跳岛群（S09-05，Level 7，36x16x40m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F30SunkenVillageHousesComposite3D          (HousesShell)
##   2. F30ChurchBellTowerAndDamSpillwayComposite3D(BellTowerAndDam)
##   3. F30RooftopBridgeAndWaterComposite3D        (BridgeAndWater)
##   4. F30ZeroSoftLockRampsAndCatwalksComposite3D (RampsAndCatwalks)
##   5. F30WayfindingAndMultiMeshComposite3D       (WayfindingMM)
##   6. F30LightingAndAtmosphereComposite3D        (LightingAtmosphere)
##   7. F30AcousticsAndPortsComposite3D            (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_04/f30/F30Materials.gd")

const HOUSES_SHELL_PATH := "res://levels/liminal_64/batch_04/f30/F30SunkenVillageHousesComposite3D.gd"
const BELL_TOWER_DAM_PATH := "res://levels/liminal_64/batch_04/f30/F30ChurchBellTowerAndDamSpillwayComposite3D.gd"
const BRIDGE_WATER_PATH := "res://levels/liminal_64/batch_04/f30/F30RooftopBridgeAndWaterComposite3D.gd"
const RAMPS_CATWALKS_PATH := "res://levels/liminal_64/batch_04/f30/F30ZeroSoftLockRampsAndCatwalksComposite3D.gd"
const WAYFINDING_MM_PATH := "res://levels/liminal_64/batch_04/f30/F30WayfindingAndMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_04/f30/F30LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_04/f30/F30AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "水库沉没村镇屋顶跳岛群"
@export var archetype_code: String = "S09-05"
@export var footprint_meters: Vector3 = Vector3(36.0, 16.0, 40.0)

@export_enum("A_CanonicalMoonlitFlood", "B_HighWaterW3TowerBridge", "C_DrainedVillageStreetW0") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("BridgeAndWater"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _water_tier: int = 1
var _bridge_slot: int = 0

func _init() -> void:
	name = "F30Structure3D"
	template_id = "f30"
	room_label = "水库沉没村镇屋顶跳岛群"
	structure_id = "F30"
	structure_name = "水库沉没村镇屋顶跳岛群"
	source_code = "S09-05"
	archetype_code = "S09-05"
	envelope_size = Vector3(36.0, 16.0, 40.0)
	footprint_meters = Vector3(36.0, 16.0, 40.0)
	base_elevation = -8.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus"])
	reverb_tier = "REV_0"
	rt60_seconds = 1.1
	lot_size = 40
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("BridgeAndWater") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_HighWaterW3TowerBridge
			_water_tier = 3
			_bridge_slot = 2
		2:
			# C_DrainedVillageStreetW0
			_water_tier = 0
			_bridge_slot = 0
		_:
			# A_CanonicalMoonlitFlood
			_water_tier = 1
			_bridge_slot = 0

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("BridgeAndWater"):
		# 1. 沉没村镇街道与大坝溢洪道顶逻辑 SmartFloorZone3D（赋 F30Materials.mossy_cobble_street()）
		_build_village_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var houses := _instantiate_composite(HOUSES_SHELL_PATH, "HousesShell")
		if houses != null:
			_set_if_present(houses, &"variant_mode", variant_mode)
			_call_rebuild(houses)

		var bell_dam := _instantiate_composite(BELL_TOWER_DAM_PATH, "BellTowerAndDam")
		if bell_dam != null:
			_set_if_present(bell_dam, &"variant_mode", variant_mode)
			_call_rebuild(bell_dam)

		var bridge_water := _instantiate_composite(BRIDGE_WATER_PATH, "BridgeAndWater")
		if bridge_water != null:
			_sync_bridge_water_node(bridge_water)
			_call_rebuild(bridge_water)

		var ramps := _instantiate_composite(RAMPS_CATWALKS_PATH, "RampsAndCatwalks")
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
		add_anchor("spawn_entry", Vector3(18.0, 4.0, 3.0), "entry", "F30 North Dam Spillway Crest Entry (E1)")
		add_anchor("entry_south_e0", Vector3(18.0, 0.0, 37.0), "entry", "F30 South Rooftop Pier Entry (E0)")
		add_anchor("entry_west_e0", Vector3(3.0, 0.0, 20.0), "entry", "F30 West Rooftop Hop Entry (E0)")
		add_anchor("entry_east_e1", Vector3(33.0, 4.0, 20.0), "entry", "F30 East Bell Tower Terrace (E1)")
		add_stage_socket(Vector3(18.0, 0.0, 20.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与屋顶浮桥/水位信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["HousesShell", "BellTowerAndDam", "RampsAndCatwalks", "WayfindingMM", "LightingAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var bw := _get_bridge_water()
	if bw != null:
		_sync_bridge_water_node(bw)
		_call_rebuild(bw)
	_sync_acoustics_state()

func _sync_bridge_water_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"bridge_slot", _bridge_slot)

func _build_village_logical_floors() -> void:
	var cobble := Mat.mossy_cobble_street()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E1_DamCrest_N", "x": 1.0, "y": 4.0, "z": 1.0, "w": 34.0, "d": 5.0, "room": "dam_crest_n"},
		{"name": "Floor_Em2_SunkenStreet", "x": 4.0, "y": -8.0, "z": 8.0, "w": 28.0, "d": 28.0, "room": "sunken_street_em2"},
		{"name": "Floor_E0_RooftopDeck_S", "x": 6.0, "y": 0.0, "z": 33.0, "w": 24.0, "d": 6.0, "room": "rooftop_pier_s"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", cobble)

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
			mi.material_override = Mat.wet_rubble_stone_wall()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_bridge_water() -> Node3D:
	return get_node_or_null("BridgeAndWater") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var bw := _get_bridge_water()
	if bw == null:
		return

	for sig_name in [&"bridge_phase_changed", &"water_phase_changed", &"mechanism_phase_changed", &"mechanical_state_changed"]:
		if bw.has_signal(sig_name):
			var arity := _signal_arg_count(bw, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_bw_phase_changed_3")
				if not bw.is_connected(sig_name, cb3):
					bw.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_bw_phase_changed_2")
				if not bw.is_connected(sig_name, cb2):
					bw.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_bw_phase_changed_1")
				if not bw.is_connected(sig_name, cb1):
					bw.connect(sig_name, cb1)

	if bw.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_bw_bus_output")
		if not bw.is_connected(&"bus_output_emitted", cb_bus):
			bw.connect(&"bus_output_emitted", cb_bus)

	if bw.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_bw_safety_pocket")
		if not bw.is_connected(&"safety_pocket_entered", cb_safe):
			bw.connect(&"safety_pocket_entered", cb_safe)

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

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	_water_tier = clamped
	var bw := _get_bridge_water()
	if bw != null and bw.has_method(&"apply_water_bus"):
		bw.call(&"apply_water_bus", clamped)
		_refresh_cached_bw_state()
	elif bw != null:
		_bridge_slot = 2 if clamped >= 3 else (1 if clamped == 2 else 0)
		_sync_bridge_water_node(bw)
	_sync_acoustics_state()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var bw := _get_bridge_water()
	if bw != null and bw.has_method(&"apply_pressure_bus"):
		bw.call(&"apply_pressure_bus", clamped)
		_refresh_cached_bw_state()
	elif bw != null:
		_bridge_slot = clampi(clamped, 0, 2)
		_sync_bridge_water_node(bw)
	_sync_acoustics_state()

func _refresh_cached_bw_state() -> void:
	var bw := _get_bridge_water()
	if bw == null:
		return
	var wt: Variant = bw.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var bs: Variant = bw.get(&"bridge_slot")
	if bs != null:
		_bridge_slot = int(bs)

func _on_bw_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "BridgeAndWater"
	var phase := "IDLE"
	var tier_idx := _bridge_slot
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_bw_phase(mover_id, phase, tier_idx)

func _on_bw_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_bw_phase("BridgeAndWater", str(phase), int(tier_idx))

func _on_bw_phase_changed_1(phase: Variant) -> void:
	_dispatch_bw_phase("BridgeAndWater", str(phase), _bridge_slot)

func _dispatch_bw_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_bw_state()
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
		if argc >= 2:
			result = aco.call(&"sync_ports_for_state", _water_tier, _bridge_slot)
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

func _on_bw_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_bw_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
