@tool
class_name F28Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F28 · 五级阶梯船闸（S05-09，20x24x48m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F28FiveChamberMasonryLocksComposite3D     (FiveChamberLocks)
##   2. F28WatchtowerAndFixedBridgesComposite3D   (WatchtowerAndBridges)
##   3. F28SteppedLockGatesAndWavefrontComposite3D(LockGatesAndWavefront)
##   4. F28ContinuousTowpathsAndCapstansComposite3D(TowpathsAndCapstans)
##   5. F28BollardsAndRailingsMultiMeshComposite3D(BollardsMultiMesh)
##   6. F28LightingAndAtmosphereComposite3D       (LightingAndAtmosphere)
##   7. F28AcousticsAndPortsComposite3D           (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_04/f28/F28Materials.gd")

const FIVE_LOCKS_PATH := "res://levels/liminal_64/batch_04/f28/F28FiveChamberMasonryLocksComposite3D.gd"
const WATCHTOWER_PATH := "res://levels/liminal_64/batch_04/f28/F28WatchtowerAndFixedBridgesComposite3D.gd"
const LOCK_GATES_PATH := "res://levels/liminal_64/batch_04/f28/F28SteppedLockGatesAndWavefrontComposite3D.gd"
const TOWPATHS_CAPSTANS_PATH := "res://levels/liminal_64/batch_04/f28/F28ContinuousTowpathsAndCapstansComposite3D.gd"
const BOLLARDS_PATH := "res://levels/liminal_64/batch_04/f28/F28BollardsAndRailingsMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_04/f28/F28LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_04/f28/F28AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "五级阶梯船闸"
@export var archetype_code: String = "S05-09"
@export var footprint_meters: Vector3 = Vector3(20.0, 24.0, 48.0)

@export_enum("A_Canonical", "B_WavefrontSurgeLK4", "C_WaterHammerBreach") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("LockGatesAndWavefront"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _water_tier: int = 1
var _wavefront_slot: int = 1
var _bridge_open: int = 0

func _init() -> void:
	name = "F28Structure3D"
	template_id = "f28"
	room_label = "五级阶梯船闸"
	structure_id = "F28"
	structure_name = "五级阶梯船闸"
	source_code = "S05-09"
	archetype_code = "S05-09"
	envelope_size = Vector3(20.0, 24.0, 48.0)
	footprint_meters = Vector3(20.0, 24.0, 48.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["WaterBus", "ClockPulse", "PressureBus"])
	reverb_tier = "REV_1"
	rt60_seconds = 1.8
	lot_size = 48
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("LockGatesAndWavefront") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_WavefrontSurgeLK4
			_water_tier = 3
			_wavefront_slot = 4
			_bridge_open = 1
		2:
			# C_WaterHammerBreach
			_water_tier = 0
			_wavefront_slot = 0
			_bridge_open = 0
		_:
			# A_Canonical
			_water_tier = 1
			_wavefront_slot = 1
			_bridge_open = 0

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("LockGatesAndWavefront"):
		# 1. 五级船闸两岸连续纤道与上下闸首平台逻辑 SmartFloorZone3D（赋 F28Materials.granite_towpath()）
		_build_locks_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var locks := _instantiate_composite(FIVE_LOCKS_PATH, "FiveChamberLocks")
		if locks != null:
			_set_if_present(locks, &"variant_mode", variant_mode)
			_call_rebuild(locks)

		var watchtower := _instantiate_composite(WATCHTOWER_PATH, "WatchtowerAndBridges")
		if watchtower != null:
			_set_if_present(watchtower, &"variant_mode", variant_mode)
			_call_rebuild(watchtower)

		var gates := _instantiate_composite(LOCK_GATES_PATH, "LockGatesAndWavefront")
		if gates != null:
			_sync_gates_node(gates)
			_call_rebuild(gates)

		var towpaths := _instantiate_composite(TOWPATHS_CAPSTANS_PATH, "TowpathsAndCapstans")
		if towpaths != null:
			_set_if_present(towpaths, &"variant_mode", variant_mode)
			_call_rebuild(towpaths)

		var bollards := _instantiate_composite(BOLLARDS_PATH, "BollardsMultiMesh")
		if bollards != null:
			_set_if_present(bollards, &"variant_mode", variant_mode)
			_call_rebuild(bollards)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(3.0, 0.0, 3.0), "entry", "F28 Lower Lock Head Towpath Entry (E0)")
		add_anchor("entry_lower_e", Vector3(17.0, 0.0, 3.0), "entry", "F28 Lower Lock East Towpath (E0)")
		add_anchor("entry_upper_w", Vector3(3.0, 16.0, 45.0), "entry", "F28 Upper Lock Head Towpath Entry (E4)")
		add_anchor("entry_upper_e", Vector3(17.0, 16.0, 45.0), "entry", "F28 Upper Lock East Towpath (E4)")
		add_stage_socket(Vector3(10.0, 8.0, 24.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与阶梯船闸闸门/波前信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["FiveChamberLocks", "WatchtowerAndBridges", "TowpathsAndCapstans", "BollardsMultiMesh", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var gates := _get_lock_gates()
	if gates != null:
		_sync_gates_node(gates)
		_call_rebuild(gates)

func _sync_gates_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"wavefront_slot", _wavefront_slot)
	_set_if_present(node, &"bridge_open", _bridge_open)

func _build_locks_logical_floors() -> void:
	var towpath := Mat.granite_towpath()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_Towpath_W_0", "x": 1.0, "y": 0.0, "z": 1.0, "w": 4.2, "d": 10.0, "room": "lock_towpath_w0"},
		{"name": "Floor_E0_Towpath_E_0", "x": 14.8, "y": 0.0, "z": 1.0, "w": 4.2, "d": 10.0, "room": "lock_towpath_e0"},
		{"name": "Floor_E2_Towpath_W_2", "x": 1.0, "y": 8.0, "z": 19.0, "w": 4.2, "d": 10.0, "room": "lock_towpath_w2"},
		{"name": "Floor_E2_Towpath_E_2", "x": 14.8, "y": 8.0, "z": 19.0, "w": 4.2, "d": 10.0, "room": "lock_towpath_e2"},
		{"name": "Floor_E4_Towpath_W_4", "x": 1.0, "y": 16.0, "z": 37.0, "w": 4.2, "d": 10.0, "room": "lock_towpath_w4"},
		{"name": "Floor_E4_Towpath_E_4", "x": 14.8, "y": 16.0, "z": 37.0, "w": 4.2, "d": 10.0, "room": "lock_towpath_e4"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", towpath)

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
			mi.material_override = Mat.wet_dark_masonry_wall()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_lock_gates() -> Node3D:
	return get_node_or_null("LockGatesAndWavefront") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var lg := _get_lock_gates()
	if lg == null:
		return

	for sig_name in [&"lock_phase_changed", &"wavefront_phase_changed", &"gate_phase_changed", &"mechanism_phase_changed"]:
		if lg.has_signal(sig_name):
			var arity := _signal_arg_count(lg, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_lg_phase_changed_3")
				if not lg.is_connected(sig_name, cb3):
					lg.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_lg_phase_changed_2")
				if not lg.is_connected(sig_name, cb2):
					lg.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_lg_phase_changed_1")
				if not lg.is_connected(sig_name, cb1):
					lg.connect(sig_name, cb1)

	if lg.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_lg_bus_output")
		if not lg.is_connected(&"bus_output_emitted", cb_bus):
			lg.connect(&"bus_output_emitted", cb_bus)

	if lg.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_lg_safety_pocket")
		if not lg.is_connected(&"safety_pocket_entered", cb_safe):
			lg.connect(&"safety_pocket_entered", cb_safe)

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
	var lg := _get_lock_gates()
	if lg != null and lg.has_method(&"apply_water_bus"):
		lg.call(&"apply_water_bus", clamped)
		_refresh_cached_lg_state()
	elif lg != null:
		_water_tier = clamped
		_wavefront_slot = clampi(clamped + 1, 0, 4) if clamped > 0 else 0
		_sync_gates_node(lg)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var lg := _get_lock_gates()
	if lg != null and lg.has_method(&"apply_clock_pulse"):
		lg.call(&"apply_clock_pulse", pulse)
		_refresh_cached_lg_state()
	elif lg != null:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_wavefront_slot = (_wavefront_slot + 1) % 5
			_sync_gates_node(lg)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var lg := _get_lock_gates()
	if lg != null and lg.has_method(&"apply_pressure_bus"):
		lg.call(&"apply_pressure_bus", clamped)
		_refresh_cached_lg_state()
	elif lg != null:
		_bridge_open = 1 if clamped >= 2 else 0
		_sync_gates_node(lg)
	_sync_ports_and_emit()

func _refresh_cached_lg_state() -> void:
	var lg := _get_lock_gates()
	if lg == null:
		return
	var wt: Variant = lg.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var wf: Variant = lg.get(&"wavefront_slot")
	if wf != null:
		_wavefront_slot = int(wf)
	var bo: Variant = lg.get(&"bridge_open")
	if bo != null:
		_bridge_open = int(bo)

func _on_lg_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "LockGatesAndWavefront"
	var phase := "IDLE"
	var tier_idx := _wavefront_slot
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_lg_phase(mover_id, phase, tier_idx)

func _on_lg_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_lg_phase("LockGatesAndWavefront", str(phase), int(tier_idx))

func _on_lg_phase_changed_1(phase: Variant) -> void:
	_dispatch_lg_phase("LockGatesAndWavefront", str(phase), _wavefront_slot)

func _dispatch_lg_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_lg_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _water_tier, _wavefront_slot, _bridge_open)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _water_tier, _wavefront_slot)
	else:
		result = aco.call(&"sync_ports_for_state", _wavefront_slot)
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

func _on_lg_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_lg_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
