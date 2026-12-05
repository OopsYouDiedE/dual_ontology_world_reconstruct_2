@tool
class_name F25Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F25 · 地下玻璃水族馆（S02-09，24x12x36m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F25GrottoHallAndGlassTanksComposite3D       (GrottoHallAndTanks)
##   2. F25FeedingCatwalksAndFilterRoomComposite3D  (FeedingCatwalksAndFilter)
##   3. F25WatertightBulkheadAndOpticTankComposite3D(BulkheadAndOpticTank)
##   4. F25DryRingRampsAndStairsComposite3D         (DryRingRampsAndStairs)
##   5. F25MarineLifeAndIronworkMultiMeshComposite3D(MarineLifeMultiMesh)
##   6. F25LightingAndAtmosphereComposite3D         (LightingAndAtmosphere)
##   7. F25AcousticsAndPortsComposite3D             (AcousticsAndPorts)

const MATERIALS_PATH := "res://levels/liminal_64/batch_04/f25/F25Materials.gd"
const GROTTO_HALL_PATH := "res://levels/liminal_64/batch_04/f25/F25GrottoHallAndGlassTanksComposite3D.gd"
const FEEDING_CATWALKS_PATH := "res://levels/liminal_64/batch_04/f25/F25FeedingCatwalksAndFilterRoomComposite3D.gd"
const BULKHEAD_TANK_PATH := "res://levels/liminal_64/batch_04/f25/F25WatertightBulkheadAndOpticTankComposite3D.gd"
const DRY_RING_RAMPS_PATH := "res://levels/liminal_64/batch_04/f25/F25DryRingRampsAndStairsComposite3D.gd"
const MARINE_MULTIMESH_PATH := "res://levels/liminal_64/batch_04/f25/F25MarineLifeAndIronworkMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_04/f25/F25LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_04/f25/F25AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "地下玻璃水族馆"
@export var archetype_code: String = "S02-09"
@export var footprint_meters: Vector3 = Vector3(24.0, 12.0, 36.0)

@export_enum("A_Canonical", "B_FullFloodOpticW3", "C_DrainedShatteredTank") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("BulkheadAndOpticTank"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _water_tier: int = 1
var _door_slot: int = 1

func _init() -> void:
	name = "F25Structure3D"
	template_id = "f25"
	room_label = "地下玻璃水族馆"
	structure_id = "F25"
	structure_name = "地下玻璃水族馆"
	source_code = "S02-09"
	archetype_code = "S02-09"
	envelope_size = Vector3(24.0, 12.0, 36.0)
	footprint_meters = Vector3(24.0, 12.0, 36.0)
	base_elevation = -8.0
	connected_buses = PackedStringArray(["WaterBus", "OpticPulse", "PressureBus"])
	reverb_tier = "REV_2"
	rt60_seconds = 2.7
	lot_size = 36
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("BulkheadAndOpticTank") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_FullFloodOpticW3
			_water_tier = 3
			_door_slot = 0
		2:
			# C_DrainedShatteredTank
			_water_tier = 0
			_door_slot = 2
		_:
			# A_Canonical
			_water_tier = 1
			_door_slot = 1

func _resolve_floor_material() -> StandardMaterial3D:
	if ResourceLoader.exists(MATERIALS_PATH):
		var mat_res: Resource = load(MATERIALS_PATH)
		if mat_res != null:
			for fn_name in [&"wet_terrazzo_floor", &"grotto_floor", &"aquarium_terrazzo", &"dark_grotto_rock"]:
				if mat_res.has_method(fn_name):
					var m: Variant = mat_res.call(fn_name)
					if m is StandardMaterial3D:
						return m as StandardMaterial3D
	var fallback := StandardMaterial3D.new()
	fallback.resource_name = "F25_GrottoTerrazzoFallback"
	fallback.albedo_color = Color(0.20, 0.24, 0.25, 1.0)
	fallback.roughness = 0.62
	return fallback

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("BulkheadAndOpticTank"):
		# 1. 观景主厅、干燥环廊与上层投喂猫道逻辑 SmartFloorZone3D（确保 derive_lot() 返回可走格）
		_build_aquarium_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var grotto := _instantiate_composite(GROTTO_HALL_PATH, "GrottoHallAndTanks")
		if grotto != null:
			_set_if_present(grotto, &"variant_mode", variant_mode)
			_call_rebuild(grotto)

		var feeding := _instantiate_composite(FEEDING_CATWALKS_PATH, "FeedingCatwalksAndFilter")
		if feeding != null:
			_set_if_present(feeding, &"variant_mode", variant_mode)
			_call_rebuild(feeding)

		var bulkhead := _instantiate_composite(BULKHEAD_TANK_PATH, "BulkheadAndOpticTank")
		if bulkhead != null:
			_sync_bulkhead_node(bulkhead)
			_call_rebuild(bulkhead)

		var dry_ring := _instantiate_composite(DRY_RING_RAMPS_PATH, "DryRingRampsAndStairs")
		if dry_ring != null:
			_set_if_present(dry_ring, &"variant_mode", variant_mode)
			_call_rebuild(dry_ring)

		var marine := _instantiate_composite(MARINE_MULTIMESH_PATH, "MarineLifeMultiMesh")
		if marine != null:
			_set_if_present(marine, &"variant_mode", variant_mode)
			_call_rebuild(marine)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(12.0, -4.0, 3.0), "entry", "F25 North Grotto Hall Entry (E-1)")
		add_anchor("entry_south_em1", Vector3(12.0, -4.0, 33.0), "entry", "F25 South Grotto Hall Entry (E-1)")
		add_anchor("entry_filter_w", Vector3(2.5, 0.0, 18.0), "entry", "F25 West Filter Gallery Entry (E0)")
		add_anchor("entry_catwalk_e", Vector3(21.5, 0.0, 18.0), "entry", "F25 East Feeding Catwalk Entry (E0)")
		add_stage_socket(Vector3(12.0, -4.0, 18.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与水密闸/光学水箱信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["GrottoHallAndTanks", "FeedingCatwalksAndFilter", "DryRingRampsAndStairs", "MarineLifeMultiMesh", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var bh := _get_bulkhead_tank()
	if bh != null:
		_sync_bulkhead_node(bh)
		_call_rebuild(bh)

func _sync_bulkhead_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"door_slot", _door_slot)

func _build_aquarium_logical_floors() -> void:
	var floor_mat := _resolve_floor_material()
	var specs: Array[Dictionary] = [
		{"name": "Floor_Em1_ViewingHall", "x": 6.0, "y": -4.0, "z": 1.0, "w": 12.0, "d": 34.0, "room": "viewing_hall_em1"},
		{"name": "Floor_E0_FeedingCatwalk_W", "x": 1.0, "y": 0.0, "z": 2.0, "w": 4.0, "d": 32.0, "room": "feeding_catwalk_w"},
		{"name": "Floor_E0_FeedingCatwalk_E", "x": 19.0, "y": 0.0, "z": 2.0, "w": 4.0, "d": 32.0, "room": "feeding_catwalk_e"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", floor_mat)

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

func _get_bulkhead_tank() -> Node3D:
	return get_node_or_null("BulkheadAndOpticTank") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var bh := _get_bulkhead_tank()
	if bh == null:
		return

	for sig_name in [&"bulkhead_phase_changed", &"tank_phase_changed", &"water_phase_changed", &"mechanism_phase_changed"]:
		if bh.has_signal(sig_name):
			var arity := _signal_arg_count(bh, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_bh_phase_changed_3")
				if not bh.is_connected(sig_name, cb3):
					bh.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_bh_phase_changed_2")
				if not bh.is_connected(sig_name, cb2):
					bh.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_bh_phase_changed_1")
				if not bh.is_connected(sig_name, cb1):
					bh.connect(sig_name, cb1)

	if bh.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_bh_bus_output")
		if not bh.is_connected(&"bus_output_emitted", cb_bus):
			bh.connect(&"bus_output_emitted", cb_bus)

	if bh.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_bh_safety_pocket")
		if not bh.is_connected(&"safety_pocket_entered", cb_safe):
			bh.connect(&"safety_pocket_entered", cb_safe)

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
	var bh := _get_bulkhead_tank()
	if bh != null and bh.has_method(&"apply_water_bus"):
		bh.call(&"apply_water_bus", clamped)
		_refresh_cached_bh_state()
	elif bh != null:
		_water_tier = clamped
		_door_slot = 0 if clamped >= 3 else (2 if clamped == 0 else 1)
		_sync_bulkhead_node(bh)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var bh := _get_bulkhead_tank()
	if bh != null and bh.has_method(&"apply_optic_pulse"):
		bh.call(&"apply_optic_pulse", pulse)
		_refresh_cached_bh_state()
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var bh := _get_bulkhead_tank()
	if bh != null and bh.has_method(&"apply_pressure_bus"):
		bh.call(&"apply_pressure_bus", clamped)
		_refresh_cached_bh_state()
	elif bh != null:
		_door_slot = clampi(clamped, 0, 2)
		_sync_bulkhead_node(bh)
	_sync_ports_and_emit()

func _refresh_cached_bh_state() -> void:
	var bh := _get_bulkhead_tank()
	if bh == null:
		return
	var wt: Variant = bh.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var ds: Variant = bh.get(&"door_slot")
	if ds != null:
		_door_slot = int(ds)

func _on_bh_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "BulkheadAndOpticTank"
	var phase := "IDLE"
	var tier_idx := _door_slot
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_bh_phase(mover_id, phase, tier_idx)

func _on_bh_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_bh_phase("BulkheadAndOpticTank", str(phase), int(tier_idx))

func _on_bh_phase_changed_1(phase: Variant) -> void:
	_dispatch_bh_phase("BulkheadAndOpticTank", str(phase), _door_slot)

func _dispatch_bh_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_bh_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 2:
		result = aco.call(&"sync_ports_for_state", _water_tier, _door_slot)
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

func _on_bh_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_bh_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
