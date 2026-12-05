@tool
class_name F27Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F27 · 汤普森干船坞阶梯坞壁（S05-08，28x16x48m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F27SteppedAltarWallsAndDockFloorComposite3D (AltarWallsAndFloor)
##   2. F27CantileverCraneAndPumpHouseComposite3D   (CraneAndPumpHouse)
##   3. F27CaissonGateAndBuoyancyGantryComposite3D  (CaissonGateAndGantry)
##   4. F27TimberChutesAndDockStairsComposite3D     (TimberChutesAndStairs)
##   5. F27KeelBlocksAndBollardsMultiMeshComposite3D(KeelBlocksMultiMesh)
##   6. F27LightingAndAtmosphereComposite3D         (LightingAndAtmosphere)
##   7. F27AcousticsAndPortsComposite3D             (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_04/f27/F27Materials.gd")

const ALTAR_WALLS_PATH := "res://levels/liminal_64/batch_04/f27/F27SteppedAltarWallsAndDockFloorComposite3D.gd"
const CRANE_PUMP_PATH := "res://levels/liminal_64/batch_04/f27/F27CantileverCraneAndPumpHouseComposite3D.gd"
const CAISSON_GANTRY_PATH := "res://levels/liminal_64/batch_04/f27/F27CaissonGateAndBuoyancyGantryComposite3D.gd"
const TIMBER_CHUTES_PATH := "res://levels/liminal_64/batch_04/f27/F27TimberChutesAndDockStairsComposite3D.gd"
const KEEL_BLOCKS_PATH := "res://levels/liminal_64/batch_04/f27/F27KeelBlocksAndBollardsMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_04/f27/F27LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_04/f27/F27AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "汤普森干船坞阶梯坞壁"
@export var archetype_code: String = "S05-08"
@export var footprint_meters: Vector3 = Vector3(28.0, 16.0, 48.0)

@export_enum("A_Canonical", "B_FloodedCaissonG1", "C_CollapsedKeelFlood") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("CaissonGateAndGantry"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _water_tier: int = 0
var _gate_slot: int = 0

func _init() -> void:
	name = "F27Structure3D"
	template_id = "f27"
	room_label = "汤普森干船坞阶梯坞壁"
	structure_id = "F27"
	structure_name = "汤普森干船坞阶梯坞壁"
	source_code = "S05-08"
	archetype_code = "S05-08"
	envelope_size = Vector3(28.0, 16.0, 48.0)
	footprint_meters = Vector3(28.0, 16.0, 48.0)
	base_elevation = -8.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus"])
	reverb_tier = "REV_2"
	rt60_seconds = 3.2
	lot_size = 48
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("CaissonGateAndGantry") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_FloodedCaissonG1
			_water_tier = 3
			_gate_slot = 1
		2:
			# C_CollapsedKeelFlood
			_water_tier = 1
			_gate_slot = 0
		_:
			# A_Canonical
			_water_tier = 0
			_gate_slot = 0

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("CaissonGateAndGantry"):
		# 1. 干船坞坞顶 coping 环道与坞底龙骨墩坪逻辑 SmartFloorZone3D（赋 F27Materials.dry_pale_granite_floor()）
		_build_drydock_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var walls := _instantiate_composite(ALTAR_WALLS_PATH, "AltarWallsAndFloor")
		if walls != null:
			_set_if_present(walls, &"variant_mode", variant_mode)
			_call_rebuild(walls)

		var crane := _instantiate_composite(CRANE_PUMP_PATH, "CraneAndPumpHouse")
		if crane != null:
			_set_if_present(crane, &"variant_mode", variant_mode)
			_call_rebuild(crane)

		var caisson := _instantiate_composite(CAISSON_GANTRY_PATH, "CaissonGateAndGantry")
		if caisson != null:
			_sync_caisson_node(caisson)
			_call_rebuild(caisson)

		var chutes := _instantiate_composite(TIMBER_CHUTES_PATH, "TimberChutesAndStairs")
		if chutes != null:
			_set_if_present(chutes, &"variant_mode", variant_mode)
			_call_rebuild(chutes)

		var keels := _instantiate_composite(KEEL_BLOCKS_PATH, "KeelBlocksMultiMesh")
		if keels != null:
			_set_if_present(keels, &"variant_mode", variant_mode)
			_call_rebuild(keels)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(14.0, 4.0, 3.0), "entry", "F27 North Drydock Head Coping Entry (E1)")
		add_anchor("entry_quay_w", Vector3(2.5, 4.0, 24.0), "entry", "F27 West Dock Coping Walk (E1)")
		add_anchor("entry_quay_e", Vector3(25.5, 4.0, 24.0), "entry", "F27 East Dock Coping Walk (E1)")
		add_anchor("entry_caisson_s", Vector3(14.0, 0.0, 45.0), "entry", "F27 South Caisson Gate Approach (E0)")
		add_anchor("keel_floor", Vector3(14.0, -8.0, 24.0), "landmark", "F27 Drydock Keel Block Floor (E-2)")
		add_stage_socket(Vector3(14.0, 0.0, 24.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与浮箱闸门/门架信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["AltarWallsAndFloor", "CraneAndPumpHouse", "TimberChutesAndStairs", "KeelBlocksMultiMesh", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var cg := _get_caisson_gantry()
	if cg != null:
		_sync_caisson_node(cg)
		_call_rebuild(cg)

func _sync_caisson_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"gate_slot", _gate_slot)

func _build_drydock_logical_floors() -> void:
	var granite := Mat.dry_pale_granite_floor()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E1_HeadCoping_N", "x": 1.0, "y": 4.0, "z": 1.0, "w": 26.0, "d": 6.0, "room": "dock_head_n"},
		{"name": "Floor_E1_CopingWalk_W", "x": 1.0, "y": 4.0, "z": 7.0, "w": 4.5, "d": 40.0, "room": "dock_coping_w"},
		{"name": "Floor_E1_CopingWalk_E", "x": 22.5, "y": 4.0, "z": 7.0, "w": 4.5, "d": 40.0, "room": "dock_coping_e"},
		{"name": "Floor_Em2_DockFloor", "x": 8.0, "y": -8.0, "z": 8.0, "w": 12.0, "d": 36.0, "room": "dock_keel_floor"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.8, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", granite)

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
			mi.material_override = Mat.wet_dark_granite()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_caisson_gantry() -> Node3D:
	return get_node_or_null("CaissonGateAndGantry") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var cg := _get_caisson_gantry()
	if cg == null:
		return

	for sig_name in [&"caisson_phase_changed", &"gate_phase_changed", &"gantry_phase_changed", &"mechanism_phase_changed"]:
		if cg.has_signal(sig_name):
			var arity := _signal_arg_count(cg, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_cg_phase_changed_3")
				if not cg.is_connected(sig_name, cb3):
					cg.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_cg_phase_changed_2")
				if not cg.is_connected(sig_name, cb2):
					cg.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_cg_phase_changed_1")
				if not cg.is_connected(sig_name, cb1):
					cg.connect(sig_name, cb1)

	if cg.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_cg_bus_output")
		if not cg.is_connected(&"bus_output_emitted", cb_bus):
			cg.connect(&"bus_output_emitted", cb_bus)

	if cg.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_cg_safety_pocket")
		if not cg.is_connected(&"safety_pocket_entered", cb_safe):
			cg.connect(&"safety_pocket_entered", cb_safe)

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
	var cg := _get_caisson_gantry()
	if cg != null and cg.has_method(&"apply_water_bus"):
		cg.call(&"apply_water_bus", clamped)
		_refresh_cached_cg_state()
	elif cg != null:
		_water_tier = clamped
		_gate_slot = 1 if clamped >= 3 else 0
		_sync_caisson_node(cg)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var cg := _get_caisson_gantry()
	if cg != null and cg.has_method(&"apply_pressure_bus"):
		cg.call(&"apply_pressure_bus", clamped)
		_refresh_cached_cg_state()
	elif cg != null:
		_gate_slot = clampi(clamped, 0, 1)
		_sync_caisson_node(cg)
	_sync_ports_and_emit()

func _refresh_cached_cg_state() -> void:
	var cg := _get_caisson_gantry()
	if cg == null:
		return
	var wt: Variant = cg.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var gs: Variant = cg.get(&"gate_slot")
	if gs != null:
		_gate_slot = int(gs)

func _on_cg_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "CaissonGateAndGantry"
	var phase := "IDLE"
	var tier_idx := _gate_slot
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_cg_phase(mover_id, phase, tier_idx)

func _on_cg_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_cg_phase("CaissonGateAndGantry", str(phase), int(tier_idx))

func _on_cg_phase_changed_1(phase: Variant) -> void:
	_dispatch_cg_phase("CaissonGateAndGantry", str(phase), _gate_slot)

func _dispatch_cg_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_cg_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 2:
		result = aco.call(&"sync_ports_for_state", _water_tier, _gate_slot)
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

func _on_cg_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_cg_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
