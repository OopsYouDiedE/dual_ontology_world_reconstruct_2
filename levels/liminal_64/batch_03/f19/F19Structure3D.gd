@tool
class_name F19Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F19 · 双层抛物线铁拱桥（S01-06，48x24x16m，波尔图路易一世式）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F19ArchRibsAndAbutmentsComposite3D     (ArchRibsAndAbutments)
##   2. F19RiverGorgeAndTollBoothsComposite3D  (RiverGorgeAndBooths)
##   3. F19LiftSpanAndSignalBusComposite3D     (LiftSpanAndBus)
##   4. F19CatwalksWindBracingAndStairsComposite3D (CatwalksAndStairs)
##   5. F19TrussMultiMeshAndLampsComposite3D   (TrussMultiMeshAndLamps)
##   6. F19LightingAndAtmosphereComposite3D    (LightingAndAtmosphere)
##   7. F19AcousticsAndPortsComposite3D        (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_03/f19/F19Materials.gd")

const ARCH_RIBS_PATH := "res://levels/liminal_64/batch_03/f19/F19ArchRibsAndAbutmentsComposite3D.gd"
const RIVER_GORGE_PATH := "res://levels/liminal_64/batch_03/f19/F19RiverGorgeAndTollBoothsComposite3D.gd"
const LIFT_SPAN_PATH := "res://levels/liminal_64/batch_03/f19/F19LiftSpanAndSignalBusComposite3D.gd"
const CATWALKS_STAIRS_PATH := "res://levels/liminal_64/batch_03/f19/F19CatwalksWindBracingAndStairsComposite3D.gd"
const TRUSS_LAMPS_PATH := "res://levels/liminal_64/batch_03/f19/F19TrussMultiMeshAndLampsComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_03/f19/F19LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_03/f19/F19AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "双层抛物线铁拱桥"
@export var archetype_code: String = "S01-06"
@export var footprint_meters: Vector3 = Vector3(48.0, 24.0, 16.0)

@export_enum("A_Canonical", "B_MidSpanLiftedD2", "C_ResonanceSnappedHangers") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("LiftSpanAndBus"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _deck_slot: int = 0
var _signal_gate_open: bool = true

func _init() -> void:
	name = "F19Structure3D"
	template_id = "f19"
	room_label = "双层抛物线铁拱桥"
	structure_id = "F19"
	structure_name = "双层抛物线铁拱桥"
	source_code = "S01-06"
	archetype_code = "S01-06"
	envelope_size = Vector3(48.0, 24.0, 16.0)
	footprint_meters = Vector3(48.0, 24.0, 16.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["PressureBus", "ClockPulse", "WaterBus", "OpticPulse"])
	reverb_tier = "REV_1"
	rt60_seconds = 1.7
	lot_size = 48
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("LiftSpanAndBus") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_MidSpanLiftedD2
			_deck_slot = 2
			_signal_gate_open = false
		2:
			# C_ResonanceSnappedHangers
			_deck_slot = 0
			_signal_gate_open = false
		_:
			# A_Canonical
			_deck_slot = 0
			_signal_gate_open = true

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("LiftSpanAndBus"):
		# 1. 上下双层桥面与两端石桥台逻辑 SmartFloorZone3D（赋 F19Materials.flagstone_deck()）
		_build_bridge_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var ribs := _instantiate_composite(ARCH_RIBS_PATH, "ArchRibsAndAbutments")
		if ribs != null:
			_set_if_present(ribs, &"variant_mode", variant_mode)
			_call_rebuild(ribs)

		var gorge := _instantiate_composite(RIVER_GORGE_PATH, "RiverGorgeAndBooths")
		if gorge != null:
			_set_if_present(gorge, &"variant_mode", variant_mode)
			_call_rebuild(gorge)

		var lift_span := _instantiate_composite(LIFT_SPAN_PATH, "LiftSpanAndBus")
		if lift_span != null:
			_sync_lift_span_node(lift_span)
			_call_rebuild(lift_span)

		var catwalks := _instantiate_composite(CATWALKS_STAIRS_PATH, "CatwalksAndStairs")
		if catwalks != null:
			_set_if_present(catwalks, &"variant_mode", variant_mode)
			_call_rebuild(catwalks)

		var truss := _instantiate_composite(TRUSS_LAMPS_PATH, "TrussMultiMeshAndLamps")
		if truss != null:
			_set_if_present(truss, &"variant_mode", variant_mode)
			_call_rebuild(truss)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(3.0, 0.0, 8.0), "entry", "F19 West Lower Deck Entry (E0)")
		add_anchor("entry_lower_e", Vector3(45.0, 0.0, 8.0), "entry", "F19 East Lower Deck Entry (E0)")
		add_anchor("entry_upper_w", Vector3(3.0, 12.0, 8.0), "entry", "F19 West Upper Deck Entry (E3)")
		add_anchor("entry_upper_e", Vector3(45.0, 12.0, 8.0), "entry", "F19 East Upper Deck Entry (E3)")
		add_stage_socket(Vector3(24.0, 0.0, 8.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与中跨升降桥面信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["ArchRibsAndAbutments", "RiverGorgeAndBooths", "CatwalksAndStairs", "TrussMultiMeshAndLamps", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var lift_span := _get_lift_span()
	if lift_span != null:
		_sync_lift_span_node(lift_span)
		_call_rebuild(lift_span)

func _sync_lift_span_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"deck_slot", _deck_slot)
	_set_if_present(node, &"signal_gate_open", _signal_gate_open)

func _build_bridge_logical_floors() -> void:
	var deck := Mat.flagstone_deck()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_LowerDeck", "x": 1.0, "y": 0.0, "z": 3.0, "w": 46.0, "d": 10.0, "room": "lower_deck_e0"},
		{"name": "Floor_E3_UpperDeck", "x": 1.0, "y": 12.0, "z": 3.0, "w": 46.0, "d": 10.0, "room": "upper_deck_e3"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.8, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", deck)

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
			mi.material_override = Mat.dark_wrought_iron()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_lift_span() -> Node3D:
	return get_node_or_null("LiftSpanAndBus") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var ls := _get_lift_span()
	if ls == null:
		return

	for sig_name in [&"span_phase_changed", &"deck_phase_changed", &"lift_phase_changed", &"mechanism_phase_changed"]:
		if ls.has_signal(sig_name):
			var arity := _signal_arg_count(ls, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_ls_phase_changed_3")
				if not ls.is_connected(sig_name, cb3):
					ls.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_ls_phase_changed_2")
				if not ls.is_connected(sig_name, cb2):
					ls.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_ls_phase_changed_1")
				if not ls.is_connected(sig_name, cb1):
					ls.connect(sig_name, cb1)

	if ls.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_ls_bus_output")
		if not ls.is_connected(&"bus_output_emitted", cb_bus):
			ls.connect(&"bus_output_emitted", cb_bus)

	if ls.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_ls_safety_pocket")
		if not ls.is_connected(&"safety_pocket_entered", cb_safe):
			ls.connect(&"safety_pocket_entered", cb_safe)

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
	var ls := _get_lift_span()
	if ls != null and ls.has_method(&"apply_pressure_bus"):
		ls.call(&"apply_pressure_bus", clamped)
		_refresh_cached_ls_state()
	elif ls != null:
		_deck_slot = clampi(clamped, 0, 2)
		_signal_gate_open = (_deck_slot == 0)
		_sync_lift_span_node(ls)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var ls := _get_lift_span()
	if ls != null and ls.has_method(&"apply_clock_pulse"):
		ls.call(&"apply_clock_pulse", pulse)
		_refresh_cached_ls_state()
	elif ls != null:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_deck_slot = (_deck_slot + 1) % 3
			_signal_gate_open = (_deck_slot == 0)
			_sync_lift_span_node(ls)
	_sync_ports_and_emit()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var ls := _get_lift_span()
	if ls != null and ls.has_method(&"apply_water_bus"):
		ls.call(&"apply_water_bus", clamped)
		_refresh_cached_ls_state()
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var ls := _get_lift_span()
	if ls != null and ls.has_method(&"apply_optic_pulse"):
		ls.call(&"apply_optic_pulse", pulse)
		_refresh_cached_ls_state()
	_sync_ports_and_emit()

func _refresh_cached_ls_state() -> void:
	var ls := _get_lift_span()
	if ls == null:
		return
	var ds: Variant = ls.get(&"deck_slot")
	if ds != null:
		_deck_slot = int(ds)
	var sg: Variant = ls.get(&"signal_gate_open")
	if sg != null:
		_signal_gate_open = bool(sg)

func _on_ls_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "LiftSpanAndBus"
	var phase := "IDLE"
	var tier_idx := _deck_slot
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_ls_phase(mover_id, phase, tier_idx)

func _on_ls_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_ls_phase("LiftSpanAndBus", String(phase), int(tier_idx))

func _on_ls_phase_changed_1(phase: Variant) -> void:
	_dispatch_ls_phase("LiftSpanAndBus", String(phase), _deck_slot)

func _dispatch_ls_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_ls_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 2:
		result = aco.call(&"sync_ports_for_state", _deck_slot, _signal_gate_open)
	else:
		result = aco.call(&"sync_ports_for_state", _deck_slot)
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

func _on_ls_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_ls_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id: String = str(arg1) if arg2 != null else "SafetyPocket_LiftSpan"
	var body: Node3D = (arg2 as Node3D) if arg2 != null else (arg1 as Node3D)
	safety_pocket_triggered.emit(pocket_id, body)
