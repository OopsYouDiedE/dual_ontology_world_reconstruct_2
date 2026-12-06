@tool
class_name F11Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F11 · 克罗斯内斯蒸汽泵站“铸铁大教堂”（S05-04，24x24x32m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F11CathedralShellAndOctagonComposite3D  (CathedralShell)
##   2. F11WetWellCylindersAndPipesComposite3D  (WetWellAndPipes)
##   3. F11BeamEngineAndWaterBusComposite3D     (BeamEngineAndBus)
##   4. F11IronGalleriesAndRampsComposite3D     (IronGalleriesAndRamps)
##   5. F11OrnamentValvesAndWayfindingComposite3D (OrnamentAndWayfinding)
##   6. F11LightingAndAtmosphereComposite3D     (LightingAndAtmosphere)
##   7. F11AcousticsAndPortsComposite3D         (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_02/f11/F11Materials.gd")

const CATHEDRAL_SHELL_PATH := "res://levels/liminal_64/batch_02/f11/F11CathedralShellAndOctagonComposite3D.gd"
const WET_WELL_PATH := "res://levels/liminal_64/batch_02/f11/F11WetWellCylindersAndPipesComposite3D.gd"
const BEAM_ENGINE_PATH := "res://levels/liminal_64/batch_02/f11/F11BeamEngineAndWaterBusComposite3D.gd"
const IRON_GALLERIES_PATH := "res://levels/liminal_64/batch_02/f11/F11IronGalleriesAndRampsComposite3D.gd"
const ORNAMENT_WAYFINDING_PATH := "res://levels/liminal_64/batch_02/f11/F11OrnamentValvesAndWayfindingComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_02/f11/F11LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_02/f11/F11AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "克罗斯内斯蒸汽泵站"
@export var archetype_code: String = "S05-04"
@export var footprint_meters: Vector3 = Vector3(24.0, 24.0, 32.0)

@export_enum("A_Canonical", "B_FullPumpWaterW3", "C_CyanFlameValveBlast") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("BeamEngineAndBus"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _stroke_slot: int = 1
var _water_tier: int = 1
var _pressure_tier: int = 1

func _init() -> void:
	name = "F11Structure3D"
	template_id = "f11"
	room_label = "克罗斯内斯蒸汽泵站"
	structure_id = "F11"
	structure_name = "克罗斯内斯蒸汽泵站"
	source_code = "S05-04"
	archetype_code = "S05-04"
	envelope_size = Vector3(24.0, 24.0, 32.0)
	footprint_meters = Vector3(24.0, 24.0, 32.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus", "ClockPulse", "OpticPulse"])
	reverb_tier = "REV_2"
	rt60_seconds = 3.3
	lot_size = 32
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("BeamEngineAndBus") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_FullPumpWaterW3
			_stroke_slot = 3
			_water_tier = 2
			_pressure_tier = 3
		2:
			# C_CyanFlameValveBlast
			_stroke_slot = 0
			_water_tier = 0
			_pressure_tier = 0
		_:
			# A_Canonical
			_stroke_slot = 1
			_water_tier = 1
			_pressure_tier = 1

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("BeamEngineAndBus"):
		# 1. 八角中庭与铁艺环廊逻辑 SmartFloorZone3D（赋 F11Materials.terrazzo_grating_floor()）
		_build_pump_hall_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var shell := _instantiate_composite(CATHEDRAL_SHELL_PATH, "CathedralShell")
		if shell != null:
			_set_if_present(shell, &"variant_mode", variant_mode)
			_call_rebuild(shell)

		var wet_well := _instantiate_composite(WET_WELL_PATH, "WetWellAndPipes")
		if wet_well != null:
			_set_if_present(wet_well, &"variant_mode", variant_mode)
			_call_rebuild(wet_well)

		var beam := _instantiate_composite(BEAM_ENGINE_PATH, "BeamEngineAndBus")
		if beam != null:
			_sync_beam_node(beam)
			_call_rebuild(beam)

		var galleries := _instantiate_composite(IRON_GALLERIES_PATH, "IronGalleriesAndRamps")
		if galleries != null:
			_set_if_present(galleries, &"variant_mode", variant_mode)
			_call_rebuild(galleries)

		var ornament := _instantiate_composite(ORNAMENT_WAYFINDING_PATH, "OrnamentAndWayfinding")
		if ornament != null:
			_set_if_present(ornament, &"variant_mode", variant_mode)
			_call_rebuild(ornament)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(12.0, 0.0, 3.0), "entry", "F11 North Pump Hall Entry (E0)")
		add_anchor("entry_south_e0", Vector3(12.0, 0.0, 29.0), "entry", "F11 South Pump Hall Entry (E0)")
		add_anchor("entry_iron_gallery_w", Vector3(2.5, 8.0, 16.0), "entry", "F11 West Cast-Iron Gallery (E2)")
		add_anchor("entry_beam_walk_e", Vector3(21.5, 16.0, 16.0), "entry", "F11 East Beam Walk (E4)")
		add_anchor("octagon_atrium", Vector3(12.0, 0.0, 16.0), "landmark", "F11 Octagonal Cast-Iron Cathedral Hub")
		add_stage_socket(Vector3(12.0, 0.0, 16.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与摇臂引擎信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["CathedralShell", "WetWellAndPipes", "IronGalleriesAndRamps", "OrnamentAndWayfinding", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var beam := _get_beam_engine()
	if beam != null:
		_sync_beam_node(beam)
		_call_rebuild(beam)

func _sync_beam_node(beam: Node3D) -> void:
	_set_if_present(beam, &"variant_mode", variant_mode)
	_set_if_present(beam, &"stroke_slot", _stroke_slot)
	_set_if_present(beam, &"water_tier", _water_tier)
	_set_if_present(beam, &"pressure_tier", _pressure_tier)

func _build_pump_hall_logical_floors() -> void:
	var floor_mat := Mat.terrazzo_grating_floor()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_NorthHall", "x": 1.0, "y": 0.0, "z": 1.0, "w": 22.0, "d": 8.0, "room": "pump_hall_n"},
		{"name": "Floor_E0_SouthHall", "x": 1.0, "y": 0.0, "z": 23.0, "w": 22.0, "d": 8.0, "room": "pump_hall_s"},
		{"name": "Floor_E0_SideWing_W", "x": 1.0, "y": 0.0, "z": 9.0, "w": 5.0, "d": 14.0, "room": "pump_wing_w"},
		{"name": "Floor_E0_SideWing_E", "x": 18.0, "y": 0.0, "z": 9.0, "w": 5.0, "d": 14.0, "room": "pump_wing_e"},
		# Gallery decks stop at the corner ramp bays (x 0.8..3.2 / 20.8..23.2): the bays carry the
		# switchback ramps and their E2 landings, so a floor slab there would crush the climb.
		{"name": "Floor_E2_IronGallery_W", "x": 3.2, "y": 8.0, "z": 6.0, "w": 1.3, "d": 20.0, "room": "iron_gallery_w"},
		{"name": "Floor_E2_IronGallery_E", "x": 19.5, "y": 8.0, "z": 6.0, "w": 1.3, "d": 20.0, "room": "iron_gallery_e"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.5, 10, String(sp["room"])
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
			mi.material_override = Mat.victorian_green_iron()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_beam_engine() -> Node3D:
	return get_node_or_null("BeamEngineAndBus") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var beam := _get_beam_engine()
	if beam == null:
		return

	for sig_name in [&"beam_phase_changed", &"engine_phase_changed", &"pump_phase_changed", &"mechanism_phase_changed"]:
		if beam.has_signal(sig_name):
			var arity := _signal_arg_count(beam, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_beam_phase_changed_3")
				if not beam.is_connected(sig_name, cb3):
					beam.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_beam_phase_changed_2")
				if not beam.is_connected(sig_name, cb2):
					beam.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_beam_phase_changed_1")
				if not beam.is_connected(sig_name, cb1):
					beam.connect(sig_name, cb1)

	if beam.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_beam_bus_output")
		if not beam.is_connected(&"bus_output_emitted", cb_bus):
			beam.connect(&"bus_output_emitted", cb_bus)

	if beam.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_beam_safety_pocket")
		if not beam.is_connected(&"safety_pocket_entered", cb_safe):
			beam.connect(&"safety_pocket_entered", cb_safe)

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
	var beam := _get_beam_engine()
	if beam != null and beam.has_method(&"apply_water_bus"):
		beam.call(&"apply_water_bus", clamped)
		_refresh_cached_beam_state()
	elif beam != null:
		_water_tier = clamped
		_sync_beam_node(beam)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var beam := _get_beam_engine()
	if beam != null and beam.has_method(&"apply_pressure_bus"):
		beam.call(&"apply_pressure_bus", clamped)
		_refresh_cached_beam_state()
	elif beam != null:
		_pressure_tier = clamped
		_stroke_slot = clamped
		_sync_beam_node(beam)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var beam := _get_beam_engine()
	if beam != null and beam.has_method(&"apply_clock_pulse"):
		beam.call(&"apply_clock_pulse", pulse)
		_refresh_cached_beam_state()
	elif beam != null:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_stroke_slot = (_stroke_slot + 1) % 4
			_sync_beam_node(beam)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var beam := _get_beam_engine()
	if beam != null and beam.has_method(&"apply_optic_pulse"):
		beam.call(&"apply_optic_pulse", pulse)
		_refresh_cached_beam_state()
	_sync_ports_and_emit()

func _refresh_cached_beam_state() -> void:
	var beam := _get_beam_engine()
	if beam == null:
		return
	var ss: Variant = beam.get(&"stroke_slot")
	if ss != null:
		_stroke_slot = int(ss)
	var wt: Variant = beam.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var pt: Variant = beam.get(&"pressure_tier")
	if pt != null:
		_pressure_tier = int(pt)

func _on_beam_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "BeamEngineAndBus"
	var phase := "IDLE"
	var tier_idx := _stroke_slot
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_beam_phase(mover_id, phase, tier_idx)

func _on_beam_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_beam_phase("BeamEngineAndBus", String(phase), int(tier_idx))

func _on_beam_phase_changed_1(phase: Variant) -> void:
	_dispatch_beam_phase("BeamEngineAndBus", String(phase), _stroke_slot)

func _dispatch_beam_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_beam_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _stroke_slot, _water_tier, _pressure_tier)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _water_tier, _pressure_tier)
	else:
		result = aco.call(&"sync_ports_for_state", _stroke_slot)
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

func _on_beam_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_beam_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
