@tool
class_name F22Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F22 · 可沉降模块化浮桥与木桩码头网（S09-07，32x12x40m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F22HarborBasinAndFixedPiersComposite3D    (HarborBasinAndPiers)
##   2. F22WarehousesAndGantryComposite3D         (WarehousesAndGantry)
##   3. F22SubmersiblePontoonsAndGangwayComposite3D (PontoonsAndGangway)
##   4. F22HingedRampsAndSuspensionBridgeComposite3D (RampsAndSuspensionBridge)
##   5. F22TimberPilesMultiMeshComposite3D        (TimberPilesMultiMesh)
##   6. F22LightingAndAtmosphereComposite3D       (LightingAndAtmosphere)
##   7. F22AcousticsAndPortsComposite3D           (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_03/f22/F22Materials.gd")

const HARBOR_PIERS_PATH := "res://levels/liminal_64/batch_03/f22/F22HarborBasinAndFixedPiersComposite3D.gd"
const WAREHOUSES_PATH := "res://levels/liminal_64/batch_03/f22/F22WarehousesAndGantryComposite3D.gd"
const PONTOONS_GANGWAY_PATH := "res://levels/liminal_64/batch_03/f22/F22SubmersiblePontoonsAndGangwayComposite3D.gd"
const RAMPS_BRIDGE_PATH := "res://levels/liminal_64/batch_03/f22/F22HingedRampsAndSuspensionBridgeComposite3D.gd"
const TIMBER_PILES_PATH := "res://levels/liminal_64/batch_03/f22/F22TimberPilesMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_03/f22/F22LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_03/f22/F22AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "可沉降模块化浮桥与木桩码头网"
@export var archetype_code: String = "S09-07"
@export var footprint_meters: Vector3 = Vector3(32.0, 12.0, 40.0)

@export_enum("A_Canonical", "B_HighTideW3", "C_HalfSunkBypass") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("PontoonsAndGangway"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _water_tier: int = 1
var _gangway_slot: int = 0

func _init() -> void:
	name = "F22Structure3D"
	template_id = "f22"
	room_label = "可沉降模块化浮桥与木桩码头网"
	structure_id = "F22"
	structure_name = "可沉降模块化浮桥与木桩码头网"
	source_code = "S09-07"
	archetype_code = "S09-07"
	envelope_size = Vector3(32.0, 12.0, 40.0)
	footprint_meters = Vector3(32.0, 12.0, 40.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus"])
	reverb_tier = "REV_0"
	rt60_seconds = 1.0
	lot_size = 40
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("PontoonsAndGangway") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_HighTideW3
			_water_tier = 3
			_gangway_slot = 1
		2:
			# C_HalfSunkBypass
			_water_tier = 0
			_gangway_slot = 0
		_:
			# A_Canonical
			_water_tier = 1
			_gangway_slot = 0

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("PontoonsAndGangway"):
		# 1. 固定木桩码头与东西岸台逻辑 SmartFloorZone3D（赋 F22Materials.weathered_oak_deck()）
		_build_pier_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var basin := _instantiate_composite(HARBOR_PIERS_PATH, "HarborBasinAndPiers")
		if basin != null:
			_set_if_present(basin, &"variant_mode", variant_mode)
			_call_rebuild(basin)

		var warehouses := _instantiate_composite(WAREHOUSES_PATH, "WarehousesAndGantry")
		if warehouses != null:
			_set_if_present(warehouses, &"variant_mode", variant_mode)
			_call_rebuild(warehouses)

		var pontoons := _instantiate_composite(PONTOONS_GANGWAY_PATH, "PontoonsAndGangway")
		if pontoons != null:
			_sync_pontoons_node(pontoons)
			_call_rebuild(pontoons)

		var ramps := _instantiate_composite(RAMPS_BRIDGE_PATH, "RampsAndSuspensionBridge")
		if ramps != null:
			_set_if_present(ramps, &"variant_mode", variant_mode)
			_call_rebuild(ramps)

		var piles := _instantiate_composite(TIMBER_PILES_PATH, "TimberPilesMultiMesh")
		if piles != null:
			_set_if_present(piles, &"variant_mode", variant_mode)
			_call_rebuild(piles)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(16.0, 4.0, 3.0), "entry", "F22 North Fixed Dock Quay Entry (E1)")
		add_anchor("entry_south_quay", Vector3(16.0, 4.0, 37.0), "entry", "F22 South Fixed Dock Quay Entry (E1)")
		add_anchor("entry_pontoon_w", Vector3(3.0, 0.0, 20.0), "entry", "F22 West Pontoon Approach (E0)")
		add_anchor("entry_pontoon_e", Vector3(29.0, 0.0, 20.0), "entry", "F22 East Pontoon Approach (E0)")
		add_stage_socket(Vector3(16.0, 0.0, 20.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与浮箱信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["HarborBasinAndPiers", "WarehousesAndGantry", "RampsAndSuspensionBridge", "TimberPilesMultiMesh", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var pontoons := _get_pontoons()
	if pontoons != null:
		_sync_pontoons_node(pontoons)
		_call_rebuild(pontoons)

func _sync_pontoons_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"gangway_slot", _gangway_slot)

func _build_pier_logical_floors() -> void:
	var oak := Mat.weathered_oak_deck()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E1_NorthQuay", "x": 1.0, "y": 4.0, "z": 0.5, "w": 30.0, "d": 7.5, "room": "north_quay_e1"},
		{"name": "Floor_E1_SouthQuay", "x": 1.0, "y": 4.0, "z": 32.0, "w": 30.0, "d": 7.5, "room": "south_quay_e1"},
		{"name": "Floor_E0_WestApron", "x": 0.5, "y": 0.0, "z": 8.0, "w": 5.5, "d": 24.0, "room": "west_apron_e0"},
		{"name": "Floor_E0_EastApron", "x": 26.0, "y": 0.0, "z": 8.0, "w": 5.5, "d": 24.0, "room": "east_apron_e0"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", oak)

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
			mi.material_override = Mat.tarred_oak_pile()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_pontoons() -> Node3D:
	return get_node_or_null("PontoonsAndGangway") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var pg := _get_pontoons()
	if pg == null:
		return

	for sig_name in [&"pontoon_phase_changed", &"gangway_phase_changed", &"mechanism_phase_changed", &"water_phase_changed"]:
		if pg.has_signal(sig_name):
			var arity := _signal_arg_count(pg, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_pg_phase_changed_3")
				if not pg.is_connected(sig_name, cb3):
					pg.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_pg_phase_changed_2")
				if not pg.is_connected(sig_name, cb2):
					pg.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_pg_phase_changed_1")
				if not pg.is_connected(sig_name, cb1):
					pg.connect(sig_name, cb1)

	if pg.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_pg_bus_output")
		if not pg.is_connected(&"bus_output_emitted", cb_bus):
			pg.connect(&"bus_output_emitted", cb_bus)

	if pg.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_pg_safety_pocket")
		if not pg.is_connected(&"safety_pocket_entered", cb_safe):
			pg.connect(&"safety_pocket_entered", cb_safe)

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
	var pg := _get_pontoons()
	if pg != null and pg.has_method(&"apply_water_bus"):
		pg.call(&"apply_water_bus", clamped)
		_refresh_cached_pg_state()
	elif pg != null:
		_water_tier = clamped
		_sync_pontoons_node(pg)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var pg := _get_pontoons()
	if pg != null and pg.has_method(&"apply_pressure_bus"):
		pg.call(&"apply_pressure_bus", clamped)
		_refresh_cached_pg_state()
	elif pg != null:
		_gangway_slot = 1 if clamped >= 2 else 0
		_sync_pontoons_node(pg)
	_sync_ports_and_emit()

func _refresh_cached_pg_state() -> void:
	var pg := _get_pontoons()
	if pg == null:
		return
	var wt: Variant = pg.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var gs: Variant = pg.get(&"gangway_slot")
	if gs != null:
		_gangway_slot = int(gs)

func _on_pg_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "PontoonsAndGangway"
	var phase := "IDLE"
	var tier_idx := _water_tier
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_pg_phase(mover_id, phase, tier_idx)

func _on_pg_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_pg_phase("PontoonsAndGangway", str(phase), int(tier_idx))

func _on_pg_phase_changed_1(phase: Variant) -> void:
	_dispatch_pg_phase("PontoonsAndGangway", str(phase), _water_tier)

func _dispatch_pg_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_pg_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 2:
		result = aco.call(&"sync_ports_for_state", _water_tier, _gangway_slot)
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

func _on_pg_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_pg_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
