@tool
class_name F32Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F32 · 克利希溢流堰与分水闸巨厅（S05-06，吸收 S05-01，28x16x40m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F32VaultedHallAndWeirDamComposite3D         (VaultedHallAndWeir)
##   2. F32SluiceBridgeAndSignageComposite3D        (SluiceBridgeAndSignage)
##   3. F32SluiceGatesAndGantryComposite3D          (SluiceGatesAndGantry)
##   4. F32ZeroSoftLockRampsAndCatwalksComposite3D  (RampsAndCatwalks)
##   5. F32WayfindingAndMultiMeshComposite3D        (WayfindingMM)
##   6. F32LightingAndAtmosphereComposite3D         (LightingAtmosphere)
##   7. F32AcousticsAndPortsComposite3D             (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_04/f32/F32Materials.gd")

const VAULTED_HALL_PATH := "res://levels/liminal_64/batch_04/f32/F32VaultedHallAndWeirDamComposite3D.gd"
const SLUICE_BRIDGE_PATH := "res://levels/liminal_64/batch_04/f32/F32SluiceBridgeAndSignageComposite3D.gd"
const SLUICE_GATES_PATH := "res://levels/liminal_64/batch_04/f32/F32SluiceGatesAndGantryComposite3D.gd"
const RAMPS_CATWALKS_PATH := "res://levels/liminal_64/batch_04/f32/F32ZeroSoftLockRampsAndCatwalksComposite3D.gd"
const WAYFINDING_MM_PATH := "res://levels/liminal_64/batch_04/f32/F32WayfindingAndMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_04/f32/F32LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_04/f32/F32AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "克利希溢流堰与分水闸巨厅"
@export var archetype_code: String = "S05-06"
@export var footprint_meters: Vector3 = Vector3(28.0, 16.0, 40.0)

@export_enum("A_CanonicalClichyWeir", "B_MasterDispatchP3Active", "C_EmergencyDrainW0Bypass") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("SluiceGatesAndGantry"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _pressure_tier: int = 1
var _water_tier: int = 2
var _gate_slot: int = 1

func _init() -> void:
	name = "F32Structure3D"
	template_id = "f32"
	room_label = "克利希溢流堰与分水闸巨厅"
	structure_id = "F32"
	structure_name = "克利希溢流堰与分水闸巨厅"
	source_code = "S05-06"
	archetype_code = "S05-06"
	envelope_size = Vector3(28.0, 16.0, 40.0)
	footprint_meters = Vector3(28.0, 16.0, 40.0)
	base_elevation = -8.0
	connected_buses = PackedStringArray(["PressureBus", "WaterBus"])
	reverb_tier = "REV_3"
	rt60_seconds = 4.5
	lot_size = 40
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("SluiceGatesAndGantry") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_MasterDispatchP3Active
			_pressure_tier = 3
			_water_tier = 3
			_gate_slot = 3
		2:
			# C_EmergencyDrainW0Bypass
			_pressure_tier = 0
			_water_tier = 0
			_gate_slot = 0
		_:
			# A_CanonicalClichyWeir
			_pressure_tier = 1
			_water_tier = 2
			_gate_slot = 1

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("SluiceGatesAndGantry"):
		# 1. 分水闸两岸堤道、溢流堰顶与跨渠检修桥逻辑 SmartFloorZone3D（赋 F32Materials.wet_chiseled_stone()）
		_build_weir_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var hall := _instantiate_composite(VAULTED_HALL_PATH, "VaultedHallAndWeir")
		if hall != null:
			_set_if_present(hall, &"variant_mode", variant_mode)
			_call_rebuild(hall)

		var bridge := _instantiate_composite(SLUICE_BRIDGE_PATH, "SluiceBridgeAndSignage")
		if bridge != null:
			_set_if_present(bridge, &"variant_mode", variant_mode)
			_call_rebuild(bridge)

		var gates := _instantiate_composite(SLUICE_GATES_PATH, "SluiceGatesAndGantry")
		if gates != null:
			_sync_gates_node(gates)
			_call_rebuild(gates)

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
		add_anchor("spawn_entry", Vector3(4.0, 0.0, 3.0), "entry", "F32 North West Canal Embankment Entry (E0)")
		add_anchor("entry_south_e0", Vector3(24.0, 0.0, 37.0), "entry", "F32 South East Spillway Entry (E0)")
		add_anchor("entry_gantry_w", Vector3(2.5, 4.0, 20.0), "entry", "F32 West Sluice Control Bridge (E1)")
		add_anchor("entry_gantry_e", Vector3(25.5, 4.0, 20.0), "entry", "F32 East Sluice Control Bridge (E1)")
		add_stage_socket(Vector3(14.0, 0.0, 20.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与分水闸门/门架信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["VaultedHallAndWeir", "SluiceBridgeAndSignage", "RampsAndCatwalks", "WayfindingMM", "LightingAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var sg := _get_sluice_gates()
	if sg != null:
		_sync_gates_node(sg)
		_call_rebuild(sg)
	_sync_acoustics_state()

func _sync_gates_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"pressure_tier", _pressure_tier)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"gate_slot", _gate_slot)

func _build_weir_logical_floors() -> void:
	var stone := Mat.wet_chiseled_stone()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_Embankment_W", "x": 1.0, "y": 0.0, "z": 1.0, "w": 6.0, "d": 38.0, "room": "weir_bank_w"},
		{"name": "Floor_E0_Embankment_E", "x": 21.0, "y": 0.0, "z": 1.0, "w": 6.0, "d": 38.0, "room": "weir_bank_e"},
		{"name": "Floor_E1_SluiceBridge", "x": 1.0, "y": 4.0, "z": 17.5, "w": 26.0, "d": 5.0, "room": "sluice_bridge_e1"},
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
			mi.material_override = Mat.glazed_brick_vault_wall()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_sluice_gates() -> Node3D:
	return get_node_or_null("SluiceGatesAndGantry") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var sg := _get_sluice_gates()
	if sg != null:
		for sig_name in [&"sluice_phase_changed", &"gate_phase_changed", &"gantry_phase_changed", &"mechanism_phase_changed", &"mechanical_state_changed"]:
			if sg.has_signal(sig_name):
				var arity := _signal_arg_count(sg, sig_name)
				if arity == 3:
					var cb3 := Callable(self, &"_on_sg_phase_changed_3")
					if not sg.is_connected(sig_name, cb3):
						sg.connect(sig_name, cb3)
				elif arity == 2:
					var cb2 := Callable(self, &"_on_sg_phase_changed_2")
					if not sg.is_connected(sig_name, cb2):
						sg.connect(sig_name, cb2)
				else:
					var cb1 := Callable(self, &"_on_sg_phase_changed_1")
					if not sg.is_connected(sig_name, cb1):
						sg.connect(sig_name, cb1)

		if sg.has_signal(&"bus_output_emitted"):
			var cb_bus := Callable(self, &"_on_sg_bus_output")
			if not sg.is_connected(&"bus_output_emitted", cb_bus):
				sg.connect(&"bus_output_emitted", cb_bus)

		if sg.has_signal(&"safety_pocket_entered"):
			var cb_safe := Callable(self, &"_on_sg_safety_pocket")
			if not sg.is_connected(&"safety_pocket_entered", cb_safe):
				sg.connect(&"safety_pocket_entered", cb_safe)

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
	var sg := _get_sluice_gates()
	if sg != null and sg.has_method(&"apply_pressure_bus"):
		sg.call(&"apply_pressure_bus", clamped)
		_refresh_cached_sg_state()
	elif sg != null:
		_gate_slot = clamped
		_sync_gates_node(sg)
	_sync_acoustics_state()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	_water_tier = clamped
	var sg := _get_sluice_gates()
	if sg != null and sg.has_method(&"apply_water_bus"):
		sg.call(&"apply_water_bus", clamped)
		_refresh_cached_sg_state()
	elif sg != null:
		_sync_gates_node(sg)
	_sync_acoustics_state()

func _refresh_cached_sg_state() -> void:
	var sg := _get_sluice_gates()
	if sg == null:
		return
	var pt: Variant = sg.get(&"pressure_tier")
	if pt != null:
		_pressure_tier = int(pt)
	var wt: Variant = sg.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var gs: Variant = sg.get(&"gate_slot")
	if gs != null:
		_gate_slot = int(gs)

func _on_sg_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "SluiceGatesAndGantry"
	var phase := "IDLE"
	var tier_idx := _gate_slot
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_sg_phase(mover_id, phase, tier_idx)

func _on_sg_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_sg_phase("SluiceGatesAndGantry", str(phase), int(tier_idx))

func _on_sg_phase_changed_1(phase: Variant) -> void:
	_dispatch_sg_phase("SluiceGatesAndGantry", str(phase), _gate_slot)

func _dispatch_sg_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_sg_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_acoustics_state()

func _sync_acoustics_state() -> void:
	var aco := _get_acoustics()
	if aco == null:
		return
	var result: Variant = null
	if aco.has_method(&"set_sluice_state"):
		result = aco.call(&"set_sluice_state", _water_tier, _pressure_tier)
	elif aco.has_method(&"set_water_state"):
		result = aco.call(&"set_water_state", _water_tier)
	elif aco.has_method(&"sync_ports_for_state"):
		var argc := _method_arg_count(aco, &"sync_ports_for_state")
		if argc >= 3:
			result = aco.call(&"sync_ports_for_state", _water_tier, _pressure_tier, _gate_slot)
		elif argc == 2:
			result = aco.call(&"sync_ports_for_state", _water_tier, _pressure_tier)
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

func _on_sg_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_sg_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
