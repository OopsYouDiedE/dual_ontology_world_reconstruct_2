@tool
class_name F33Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F33 · 玛丽金街被埋地下旧街（S07-02，20x16x36m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F33BuriedTenementsAndVaultCapComposite3D (BuriedTenementsAndVault)
##   2. F33CrossStreetArchesAndCellarsComposite3D(CrossArchesAndCellars)
##   3. F33StoneDoorAndSlideBridgeComposite3D    (StoneDoorAndSlideBridge)
##   4. F33ZeroSoftLockStreetRampsComposite3D    (StreetRamps)
##   5. F33WayfindingAndMultiMeshComposite3D     (WayfindingMM)
##   6. F33LightingAndAtmosphereComposite3D      (LightingAtmosphere)
##   7. F33AcousticsAndPortsComposite3D          (AcousticsAndPorts)

const MATERIALS_PATH := "res://levels/liminal_64/batch_05/f33/F33Materials.gd"
const BURIED_TENEMENTS_PATH := "res://levels/liminal_64/batch_05/f33/F33BuriedTenementsAndVaultCapComposite3D.gd"
const CROSS_ARCHES_PATH := "res://levels/liminal_64/batch_05/f33/F33CrossStreetArchesAndCellarsComposite3D.gd"
const STONE_DOOR_BRIDGE_PATH := "res://levels/liminal_64/batch_05/f33/F33StoneDoorAndSlideBridgeComposite3D.gd"
const STREET_RAMPS_PATH := "res://levels/liminal_64/batch_05/f33/F33ZeroSoftLockStreetRampsComposite3D.gd"
const WAYFINDING_MM_PATH := "res://levels/liminal_64/batch_05/f33/F33WayfindingAndMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_05/f33/F33LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_05/f33/F33AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "玛丽金街被埋地下旧街"
@export var archetype_code: String = "S07-02"
@export var footprint_meters: Vector3 = Vector3(20.0, 16.0, 36.0)

@export_enum("A_CanonicalBuriedClose", "B_PneumaticCellarOpenP2", "C_FloodedShopBridgeW3") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("StoneDoorAndSlideBridge"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _pressure_tier: int = 0
var _water_tier: int = 0
var _bridge_slot: int = 0

func _init() -> void:
	name = "F33Structure3D"
	template_id = "f33"
	room_label = "玛丽金街被埋地下旧街"
	structure_id = "F33"
	structure_name = "玛丽金街被埋地下旧街"
	source_code = "S07-02"
	archetype_code = "S07-02"
	envelope_size = Vector3(20.0, 16.0, 36.0)
	footprint_meters = Vector3(20.0, 16.0, 36.0)
	base_elevation = -8.0
	connected_buses = PackedStringArray(["PressureBus", "WaterBus"])
	reverb_tier = "REV_1"
	rt60_seconds = 1.7
	lot_size = 36
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("StoneDoorAndSlideBridge") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_PneumaticCellarOpenP2
			_pressure_tier = 2
			_water_tier = 0
			_bridge_slot = 1
		2:
			# C_FloodedShopBridgeW3
			_pressure_tier = 1
			_water_tier = 3
			_bridge_slot = 2
		_:
			# A_CanonicalBuriedClose
			_pressure_tier = 0
			_water_tier = 0
			_bridge_slot = 0

func _resolve_floor_material() -> StandardMaterial3D:
	if ResourceLoader.exists(MATERIALS_PATH):
		var mat_res: Resource = load(MATERIALS_PATH)
		if mat_res != null:
			for fn_name in [&"worn_granite_close", &"wet_cobble_street", &"damp_sandstone_wall", &"dark_sandstone"]:
				if mat_res.has_method(fn_name):
					var m: Variant = mat_res.call(fn_name)
					if m is StandardMaterial3D:
						return m as StandardMaterial3D
	var fallback := StandardMaterial3D.new()
	fallback.resource_name = "F33_CloseGraniteFallback"
	fallback.albedo_color = Color(0.24, 0.23, 0.22, 1.0)
	fallback.roughness = 0.84
	return fallback

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("StoneDoorAndSlideBridge"):
		# 1. 被埋旧街阶梯主街与排屋二层逻辑 SmartFloorZone3D（确保 derive_lot() 返回可走格）
		_build_close_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var tenements := _instantiate_composite(BURIED_TENEMENTS_PATH, "BuriedTenementsAndVault")
		if tenements != null:
			_set_if_present(tenements, &"variant_mode", variant_mode)
			_call_rebuild(tenements)

		var arches := _instantiate_composite(CROSS_ARCHES_PATH, "CrossArchesAndCellars")
		if arches != null:
			_set_if_present(arches, &"variant_mode", variant_mode)
			_call_rebuild(arches)

		var door_bridge := _instantiate_composite(STONE_DOOR_BRIDGE_PATH, "StoneDoorAndSlideBridge")
		if door_bridge != null:
			_sync_door_bridge_node(door_bridge)
			_call_rebuild(door_bridge)

		var ramps := _instantiate_composite(STREET_RAMPS_PATH, "StreetRamps")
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
		add_anchor("spawn_entry", Vector3(10.0, -4.0, 2.5), "entry", "F33 North Buried Close Entry (E-1)")
		add_anchor("entry_south_e1", Vector3(10.0, 4.0, 33.5), "entry", "F33 South Upper Gallery Entry (E1)")
		add_anchor("entry_west_e0", Vector3(2.0, 0.0, 18.0), "entry", "F33 West Tenement Door (E0)")
		add_anchor("entry_east_e0", Vector3(18.0, 0.0, 18.0), "entry", "F33 East Tenement Door (E0)")
		add_stage_socket(Vector3(10.0, 0.0, 18.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与推拉石门/滑桥信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["BuriedTenementsAndVault", "CrossArchesAndCellars", "StreetRamps", "WayfindingMM", "LightingAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var db := _get_door_bridge()
	if db != null:
		_sync_door_bridge_node(db)
		_call_rebuild(db)
	_sync_acoustics_state()

func _sync_door_bridge_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"pressure_tier", _pressure_tier)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"bridge_slot", _bridge_slot)

func _build_close_logical_floors() -> void:
	var stone := _resolve_floor_material()
	var specs: Array[Dictionary] = [
		{"name": "Floor_Em2_NorthClose", "x": 1.0, "y": -8.0, "z": 1.0, "w": 18.0, "d": 11.0, "room": "close_lower"},
		{"name": "Floor_Em1_MidClose", "x": 1.0, "y": -4.0, "z": 12.0, "w": 18.0, "d": 12.0, "room": "close_mid"},
		{"name": "Floor_E0_SouthClose", "x": 1.0, "y": 0.0, "z": 24.0, "w": 18.0, "d": 11.0, "room": "close_upper"},
		{"name": "Floor_E1_Tenement_W", "x": 1.0, "y": 4.0, "z": 1.0, "w": 6.5, "d": 34.0, "room": "tenement_w"},
		{"name": "Floor_E1_Tenement_E", "x": 12.5, "y": 4.0, "z": 1.0, "w": 6.5, "d": 34.0, "room": "tenement_e"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", stone)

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
			mi.material_override = _resolve_floor_material()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_door_bridge() -> Node3D:
	return get_node_or_null("StoneDoorAndSlideBridge") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var db := _get_door_bridge()
	if db != null:
		for sig_name in [&"door_phase_changed", &"bridge_phase_changed", &"mechanism_phase_changed", &"mechanical_state_changed"]:
			if db.has_signal(sig_name):
				var arity := _signal_arg_count(db, sig_name)
				if arity == 3:
					var cb3 := Callable(self, &"_on_db_phase_changed_3")
					if not db.is_connected(sig_name, cb3):
						db.connect(sig_name, cb3)
				elif arity == 2:
					var cb2 := Callable(self, &"_on_db_phase_changed_2")
					if not db.is_connected(sig_name, cb2):
						db.connect(sig_name, cb2)
				else:
					var cb1 := Callable(self, &"_on_db_phase_changed_1")
					if not db.is_connected(sig_name, cb1):
						db.connect(sig_name, cb1)

		if db.has_signal(&"bus_output_emitted"):
			var cb_bus := Callable(self, &"_on_db_bus_output")
			if not db.is_connected(&"bus_output_emitted", cb_bus):
				db.connect(&"bus_output_emitted", cb_bus)

		if db.has_signal(&"safety_pocket_entered"):
			var cb_safe := Callable(self, &"_on_db_safety_pocket")
			if not db.is_connected(&"safety_pocket_entered", cb_safe):
				db.connect(&"safety_pocket_entered", cb_safe)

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
	var db := _get_door_bridge()
	if db != null and db.has_method(&"apply_pressure_bus"):
		db.call(&"apply_pressure_bus", clamped)
		_refresh_cached_db_state()
	elif db != null:
		_bridge_slot = clampi(clamped, 0, 2)
		_sync_door_bridge_node(db)
	_sync_acoustics_state()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	_water_tier = clamped
	var db := _get_door_bridge()
	if db != null and db.has_method(&"apply_water_bus"):
		db.call(&"apply_water_bus", clamped)
		_refresh_cached_db_state()
	elif db != null:
		if clamped >= 3:
			_bridge_slot = 2
		_sync_door_bridge_node(db)
	_sync_acoustics_state()

func _refresh_cached_db_state() -> void:
	var db := _get_door_bridge()
	if db == null:
		return
	var pt: Variant = db.get(&"pressure_tier")
	if pt != null:
		_pressure_tier = int(pt)
	var wt: Variant = db.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var bs: Variant = db.get(&"bridge_slot")
	if bs != null:
		_bridge_slot = int(bs)

func _on_db_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "StoneDoorAndSlideBridge"
	var phase := "IDLE"
	var tier_idx := _bridge_slot
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_db_phase(mover_id, phase, tier_idx)

func _on_db_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_db_phase("StoneDoorAndSlideBridge", str(phase), int(tier_idx))

func _on_db_phase_changed_1(phase: Variant) -> void:
	_dispatch_db_phase("StoneDoorAndSlideBridge", str(phase), _bridge_slot)

func _dispatch_db_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_db_state()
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
			result = aco.call(&"sync_ports_for_state", _pressure_tier, _water_tier, _bridge_slot)
		elif argc == 2:
			result = aco.call(&"sync_ports_for_state", _pressure_tier, _water_tier)
		else:
			result = aco.call(&"sync_ports_for_state", _bridge_slot)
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

func _on_db_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_db_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
