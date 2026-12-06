@tool
class_name F17Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F17 · 同心阶梯露天采石场（S10-03，44x20x44m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F17SteppedQuarryBenchesComposite3D       (SteppedQuarryBenches)
##   2. F17PitFloorTurnoutAndCranesComposite3D   (PitFloorAndCranes)
##   3. F17DerrickBasketAndPitWaterBusComposite3D(DerrickBasketAndBus)
##   4. F17HaulRampsAndCatwalksComposite3D       (HaulRampsAndCatwalks)
##   5. F17QuarryPropsAndWayfindingComposite3D   (PropsAndWayfinding)
##   6. F17LightingAndAtmosphereComposite3D      (LightingAndAtmosphere)
##   7. F17AcousticsAndPortsComposite3D          (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_03/f17/F17Materials.gd")

const STEPPED_BENCHES_PATH := "res://levels/liminal_64/batch_03/f17/F17SteppedQuarryBenchesComposite3D.gd"
const PIT_FLOOR_CRANES_PATH := "res://levels/liminal_64/batch_03/f17/F17PitFloorTurnoutAndCranesComposite3D.gd"
const DERRICK_BASKET_PATH := "res://levels/liminal_64/batch_03/f17/F17DerrickBasketAndPitWaterBusComposite3D.gd"
const HAUL_RAMPS_PATH := "res://levels/liminal_64/batch_03/f17/F17HaulRampsAndCatwalksComposite3D.gd"
const PROPS_WAYFINDING_PATH := "res://levels/liminal_64/batch_03/f17/F17QuarryPropsAndWayfindingComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_03/f17/F17LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_03/f17/F17AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "同心阶梯露天采石场"
@export var archetype_code: String = "S10-03"
@export var footprint_meters: Vector3 = Vector3(44.0, 20.0, 44.0)

@export_enum("A_Canonical", "B_FloodedPitBasketQ2", "C_AxiomRockslideChute") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("DerrickBasketAndBus"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _basket_slot: int = 0
var _water_tier: int = 0
var _overflow_active: bool = false

func _init() -> void:
	name = "F17Structure3D"
	template_id = "f17"
	room_label = "同心阶梯露天采石场"
	structure_id = "F17"
	structure_name = "同心阶梯露天采石场"
	source_code = "S10-03"
	archetype_code = "S10-03"
	envelope_size = Vector3(44.0, 20.0, 44.0)
	footprint_meters = Vector3(44.0, 20.0, 44.0)
	base_elevation = -12.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus", "ClockPulse", "OpticPulse"])
	reverb_tier = "REV_2"
	rt60_seconds = 2.6
	lot_size = 44
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("DerrickBasketAndBus") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_FloodedPitBasketQ2
			_basket_slot = 2
			_water_tier = 3
			_overflow_active = true
		2:
			# C_AxiomRockslideChute
			_basket_slot = 0
			_water_tier = 1
			_overflow_active = false
		_:
			# A_Canonical
			_basket_slot = 0
			_water_tier = 0
			_overflow_active = false

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("DerrickBasketAndBus"):
		# 1. 同心阶梯外环采石台与坑底逻辑 SmartFloorZone3D（赋 F17Materials.stone_dust_bench()）
		_build_quarry_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var benches := _instantiate_composite(STEPPED_BENCHES_PATH, "SteppedQuarryBenches")
		if benches != null:
			_set_if_present(benches, &"variant_mode", variant_mode)
			_call_rebuild(benches)

		var pit_cranes := _instantiate_composite(PIT_FLOOR_CRANES_PATH, "PitFloorAndCranes")
		if pit_cranes != null:
			_set_if_present(pit_cranes, &"variant_mode", variant_mode)
			_call_rebuild(pit_cranes)

		var derrick := _instantiate_composite(DERRICK_BASKET_PATH, "DerrickBasketAndBus")
		if derrick != null:
			_sync_derrick_node(derrick)
			_call_rebuild(derrick)

		var haul := _instantiate_composite(HAUL_RAMPS_PATH, "HaulRampsAndCatwalks")
		if haul != null:
			_set_if_present(haul, &"variant_mode", variant_mode)
			_call_rebuild(haul)

		var props := _instantiate_composite(PROPS_WAYFINDING_PATH, "PropsAndWayfinding")
		if props != null:
			_set_if_present(props, &"variant_mode", variant_mode)
			_call_rebuild(props)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(22.0, 4.0, 2.5), "entry", "F17 North Quarry Rim Entry (E1)")
		add_anchor("entry_south_rim", Vector3(22.0, 4.0, 41.5), "entry", "F17 South Quarry Rim Entry (E1)")
		add_anchor("entry_bench_w", Vector3(2.5, 0.0, 22.0), "entry", "F17 West Bench Entry (E0)")
		add_anchor("entry_bench_e", Vector3(41.5, 0.0, 22.0), "entry", "F17 East Bench Entry (E0)")
		add_anchor("pit_sump_center", Vector3(22.0, -12.0, 22.0), "landmark", "F17 Deep Quarry Pump Sump (E-3)")
		add_stage_socket(Vector3(22.0, 0.0, 22.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与扒杆吊篮/坑水信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["SteppedQuarryBenches", "PitFloorAndCranes", "HaulRampsAndCatwalks", "PropsAndWayfinding", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var derrick := _get_derrick_bus()
	if derrick != null:
		_sync_derrick_node(derrick)
		_call_rebuild(derrick)

func _sync_derrick_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"basket_slot", _basket_slot)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"overflow_active", _overflow_active)

func _build_quarry_logical_floors() -> void:
	var bench := Mat.stone_dust_bench()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E1_RimBench_N", "x": 1.0, "y": 4.0, "z": 1.0, "w": 42.0, "d": 4.5, "room": "quarry_rim_n"},
		{"name": "Floor_E1_RimBench_S", "x": 1.0, "y": 4.0, "z": 38.5, "w": 42.0, "d": 4.5, "room": "quarry_rim_s"},
		# 西侧 E0 区只覆盖 4m 宽的 E0 环台（x 4..8）；原先外挑到 x=10 的板会压在西侧吊机检修梯 F1 上方（净空 <1.4m）
		{"name": "Floor_E0_MidBench_W", "x": 4.0, "y": 0.0, "z": 5.5, "w": 4.0, "d": 33.0, "room": "quarry_bench_w"},
		{"name": "Floor_E0_MidBench_E", "x": 34.0, "y": 0.0, "z": 5.5, "w": 4.5, "d": 33.0, "room": "quarry_bench_e"},
		{"name": "Floor_Em3_PitFloor", "x": 14.0, "y": -12.0, "z": 14.0, "w": 16.0, "d": 16.0, "room": "quarry_pit_floor"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.8, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", bench)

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
			mi.material_override = Mat.split_welsh_slate()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_derrick_bus() -> Node3D:
	return get_node_or_null("DerrickBasketAndBus") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var db := _get_derrick_bus()
	if db == null:
		return

	for sig_name in [&"derrick_phase_changed", &"basket_phase_changed", &"quarry_phase_changed", &"mechanism_phase_changed"]:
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
	var db := _get_derrick_bus()
	if db != null and db.has_method(&"apply_water_bus"):
		db.call(&"apply_water_bus", clamped)
		_refresh_cached_db_state()
	elif db != null:
		_water_tier = clamped
		_overflow_active = (clamped >= 3)
		_sync_derrick_node(db)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var db := _get_derrick_bus()
	if db != null and db.has_method(&"apply_pressure_bus"):
		db.call(&"apply_pressure_bus", clamped)
		_refresh_cached_db_state()
	elif db != null:
		_basket_slot = clampi(clamped, 0, 2)
		_sync_derrick_node(db)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var db := _get_derrick_bus()
	if db != null and db.has_method(&"apply_clock_pulse"):
		db.call(&"apply_clock_pulse", pulse)
		_refresh_cached_db_state()
	elif db != null:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_basket_slot = (_basket_slot + 1) % 3
			_sync_derrick_node(db)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var db := _get_derrick_bus()
	if db != null and db.has_method(&"apply_optic_pulse"):
		db.call(&"apply_optic_pulse", pulse)
		_refresh_cached_db_state()
	_sync_ports_and_emit()

func _refresh_cached_db_state() -> void:
	var db := _get_derrick_bus()
	if db == null:
		return
	var bs: Variant = db.get(&"basket_slot")
	if bs != null:
		_basket_slot = int(bs)
	var wt: Variant = db.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var ov: Variant = db.get(&"overflow_active")
	if ov != null:
		_overflow_active = bool(ov)

func _on_db_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "DerrickBasketAndBus"
	var phase := "IDLE"
	var tier_idx := _basket_slot
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_db_phase(mover_id, phase, tier_idx)

func _on_db_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_db_phase("DerrickBasketAndBus", String(phase), int(tier_idx))

func _on_db_phase_changed_1(phase: Variant) -> void:
	_dispatch_db_phase("DerrickBasketAndBus", String(phase), _basket_slot)

func _dispatch_db_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_db_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _basket_slot, _water_tier, _overflow_active)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _basket_slot, _water_tier)
	else:
		result = aco.call(&"sync_ports_for_state", _basket_slot)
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

func _on_db_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_db_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
