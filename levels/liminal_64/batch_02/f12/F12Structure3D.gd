@tool
class_name F12Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F12 · 尼斯天文台浮式旋转穹顶（S10-06，28x24x28m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F12GarnierPedestalAndTroughComposite3D  (GarnierPedestal)
##   2. F12ObservatoryBaseAndTelescopeComposite3D (BaseAndTelescope)
##   3. F12FloatingDomeAndBrineBusComposite3D   (FloatingDomeAndBus)
##   4. F12RingWalkwaysAndRampsComposite3D      (RingWalkwaysAndRamps)
##   5. F12DomeTrimSaltAndInstrumentsComposite3D (TrimAndInstruments)
##   6. F12LightingAndAtmosphereComposite3D     (LightingAndAtmosphere)
##   7. F12AcousticsAndPortsComposite3D         (AcousticsAndPorts)

const MATERIALS_PATH := "res://levels/liminal_64/batch_02/f12/F12Materials.gd"
const PEDESTAL_PATH := "res://levels/liminal_64/batch_02/f12/F12GarnierPedestalAndTroughComposite3D.gd"
const BASE_TELESCOPE_PATH := "res://levels/liminal_64/batch_02/f12/F12ObservatoryBaseAndTelescopeComposite3D.gd"
const FLOATING_DOME_PATH := "res://levels/liminal_64/batch_02/f12/F12FloatingDomeAndBrineBusComposite3D.gd"
const RING_WALKWAYS_PATH := "res://levels/liminal_64/batch_02/f12/F12RingWalkwaysAndRampsComposite3D.gd"
const TRIM_INSTRUMENTS_PATH := "res://levels/liminal_64/batch_02/f12/F12DomeTrimSaltAndInstrumentsComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_02/f12/F12LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_02/f12/F12AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "尼斯天文台浮式旋转穹顶"
@export var archetype_code: String = "S10-06"
@export var footprint_meters: Vector3 = Vector3(28.0, 24.0, 28.0)

@export_enum("A_Canonical", "B_BrineFloatOpticAlign", "C_DrySumpSaltRime") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("FloatingDomeAndBus"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _azimuth_slot: int = 0
var _water_tier: int = 2
var _optic_locked_a1: bool = false

func _init() -> void:
	name = "F12Structure3D"
	template_id = "f12"
	room_label = "尼斯天文台浮式旋转穹顶"
	structure_id = "F12"
	structure_name = "尼斯天文台浮式旋转穹顶"
	source_code = "S10-06"
	archetype_code = "S10-06"
	envelope_size = Vector3(28.0, 24.0, 28.0)
	footprint_meters = Vector3(28.0, 24.0, 28.0)
	base_elevation = 0.0
	connected_buses = PackedStringArray(["WaterBus", "ClockPulse", "OpticPulse", "PressureBus"])
	reverb_tier = "REV_3"
	rt60_seconds = 4.2
	lot_size = 28
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("FloatingDomeAndBus") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_BrineFloatOpticAlign
			_azimuth_slot = 1
			_water_tier = 3
			_optic_locked_a1 = true
		2:
			# C_DrySumpSaltRime
			_azimuth_slot = 0
			_water_tier = 0
			_optic_locked_a1 = false
		_:
			# A_Canonical
			_azimuth_slot = 0
			_water_tier = 2
			_optic_locked_a1 = false

func _resolve_floor_material() -> StandardMaterial3D:
	if ResourceLoader.exists(MATERIALS_PATH):
		var mat_res: Resource = load(MATERIALS_PATH)
		if mat_res != null:
			for fn_name in [&"garnier_ashlar", &"observatory_stone", &"limestone_floor", &"dark_stone_floor"]:
				if mat_res.has_method(fn_name):
					var m: Variant = mat_res.call(fn_name)
					if m is StandardMaterial3D:
						return m as StandardMaterial3D
	var fallback := StandardMaterial3D.new()
	fallback.resource_name = "F12_ObservatoryStoneFallback"
	fallback.albedo_color = Color(0.28, 0.27, 0.25, 1.0)
	fallback.roughness = 0.78
	return fallback

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("FloatingDomeAndBus"):
		# 1. 基座仪器廊、浮槽检修环廊逻辑 SmartFloorZone3D（确保 derive_lot() 返回可走格）
		_build_observatory_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var pedestal := _instantiate_composite(PEDESTAL_PATH, "GarnierPedestal")
		if pedestal != null:
			_set_if_present(pedestal, &"variant_mode", variant_mode)
			_call_rebuild(pedestal)

		var base_scope := _instantiate_composite(BASE_TELESCOPE_PATH, "BaseAndTelescope")
		if base_scope != null:
			_set_if_present(base_scope, &"variant_mode", variant_mode)
			_call_rebuild(base_scope)

		var dome_bus := _instantiate_composite(FLOATING_DOME_PATH, "FloatingDomeAndBus")
		if dome_bus != null:
			_sync_dome_node(dome_bus)
			_call_rebuild(dome_bus)

		var walkways := _instantiate_composite(RING_WALKWAYS_PATH, "RingWalkwaysAndRamps")
		if walkways != null:
			_set_if_present(walkways, &"variant_mode", variant_mode)
			_call_rebuild(walkways)

		var trim := _instantiate_composite(TRIM_INSTRUMENTS_PATH, "TrimAndInstruments")
		if trim != null:
			_set_if_present(trim, &"variant_mode", variant_mode)
			_call_rebuild(trim)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(14.0, 0.0, 3.0), "entry", "F12 North Garnier Base Entry (E0)")
		add_anchor("entry_south_e0", Vector3(14.0, 0.0, 25.0), "entry", "F12 South Base Entry (E0)")
		add_anchor("entry_brine_w", Vector3(2.5, 8.0, 14.0), "entry", "F12 West Brine Trough Gallery (E2)")
		add_anchor("entry_brine_e", Vector3(25.5, 8.0, 14.0), "entry", "F12 East Brine Trough Gallery (E2)")
		add_anchor("telescope_pier", Vector3(14.0, 8.0, 14.0), "landmark", "F12 Central Isolation Telescope Pier")
		add_stage_socket(Vector3(14.0, 0.0, 14.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与浮式旋转穹顶信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["GarnierPedestal", "BaseAndTelescope", "RingWalkwaysAndRamps", "TrimAndInstruments", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var dome_bus := _get_floating_dome()
	if dome_bus != null:
		_sync_dome_node(dome_bus)
		_call_rebuild(dome_bus)

func _sync_dome_node(dome_bus: Node3D) -> void:
	_set_if_present(dome_bus, &"variant_mode", variant_mode)
	_set_if_present(dome_bus, &"azimuth_slot", _azimuth_slot)
	_set_if_present(dome_bus, &"water_tier", _water_tier)
	_set_if_present(dome_bus, &"optic_locked_a1", _optic_locked_a1)

func _build_observatory_logical_floors() -> void:
	var stone := _resolve_floor_material()
	var center := Vector2(14.0, 14.0)

	# E0(0.0m) 仪器廊四向环形外框（避开中央 4x4m 隔震石墩）
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_Base_N", "x": 1.2, "y": 0.0, "z": 1.2, "w": 25.6, "d": 10.0, "room": "obs_base_n"},
		{"name": "Floor_E0_Base_S", "x": 1.2, "y": 0.0, "z": 16.8, "w": 25.6, "d": 10.0, "room": "obs_base_s"},
		{"name": "Floor_E0_Base_W", "x": 1.2, "y": 0.0, "z": 11.2, "w": 10.0, "d": 5.6, "room": "obs_base_w"},
		{"name": "Floor_E0_Base_E", "x": 16.8, "y": 0.0, "z": 11.2, "w": 10.0, "d": 5.6, "room": "obs_base_e"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", stone)

	# E2(+8.0m) 浮槽外环观测道 4 个弧形扇区（内切 r=9.5..12.4m）
	var sectors: Array[Dictionary] = [
		{"tag": "N", "a0": -135.0, "a1": -45.0},
		{"tag": "E", "a0": -45.0, "a1": 45.0},
		{"tag": "S", "a0": 45.0, "a1": 135.0},
		{"tag": "W", "a0": 135.0, "a1": 225.0},
	]
	for sec in sectors:
		var poly := _annular_sector_xz(
			center, 9.5, 12.4,
			deg_to_rad(float(sec["a0"])), deg_to_rad(float(sec["a1"])), 4
		)
		var fl := add_floor_poly("Floor_E2_BrineRing_" + String(sec["tag"]), 8.0, poly, 0.5, 10, "brine_ring_e2")
		_set_if_present(fl, &"floor_material", stone)

func _annular_sector_xz(center: Vector2, r_inner: float, r_outer: float, a0: float, a1: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var ang := lerpf(a0, a1, t)
		pts.append(center + Vector2(cos(ang), sin(ang)) * r_outer)
	for i in range(steps, -1, -1):
		var t := float(i) / float(steps)
		var ang := lerpf(a0, a1, t)
		pts.append(center + Vector2(cos(ang), sin(ang)) * r_inner)
	return pts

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

func _get_floating_dome() -> Node3D:
	return get_node_or_null("FloatingDomeAndBus") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var dome_bus := _get_floating_dome()
	if dome_bus == null:
		return

	for sig_name in [&"dome_phase_changed", &"azimuth_phase_changed", &"brine_phase_changed", &"mechanism_phase_changed"]:
		if dome_bus.has_signal(sig_name):
			var arity := _signal_arg_count(dome_bus, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_dome_phase_changed_3")
				if not dome_bus.is_connected(sig_name, cb3):
					dome_bus.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_dome_phase_changed_2")
				if not dome_bus.is_connected(sig_name, cb2):
					dome_bus.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_dome_phase_changed_1")
				if not dome_bus.is_connected(sig_name, cb1):
					dome_bus.connect(sig_name, cb1)

	if dome_bus.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_dome_bus_output")
		if not dome_bus.is_connected(&"bus_output_emitted", cb_bus):
			dome_bus.connect(&"bus_output_emitted", cb_bus)

	if dome_bus.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_dome_safety_pocket")
		if not dome_bus.is_connected(&"safety_pocket_entered", cb_safe):
			dome_bus.connect(&"safety_pocket_entered", cb_safe)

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
	var dome_bus := _get_floating_dome()
	if dome_bus != null and dome_bus.has_method(&"apply_water_bus"):
		dome_bus.call(&"apply_water_bus", clamped)
		_refresh_cached_dome_state()
	elif dome_bus != null:
		_water_tier = clamped
		_sync_dome_node(dome_bus)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var dome_bus := _get_floating_dome()
	if dome_bus != null and dome_bus.has_method(&"apply_clock_pulse"):
		dome_bus.call(&"apply_clock_pulse", pulse)
		_refresh_cached_dome_state()
	elif dome_bus != null and _water_tier >= 2 and not _optic_locked_a1:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_azimuth_slot = (_azimuth_slot + 1) % 4
			_sync_dome_node(dome_bus)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var dome_bus := _get_floating_dome()
	if dome_bus != null and dome_bus.has_method(&"apply_optic_pulse"):
		dome_bus.call(&"apply_optic_pulse", pulse)
		_refresh_cached_dome_state()
	elif dome_bus != null:
		if pulse == "OPT_A1" or pulse == "OPT_LOCK":
			_optic_locked_a1 = true
			_azimuth_slot = 1
		elif pulse == "OPT_UNLOCK":
			_optic_locked_a1 = false
		_sync_dome_node(dome_bus)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var dome_bus := _get_floating_dome()
	if dome_bus != null and dome_bus.has_method(&"apply_pressure_bus"):
		dome_bus.call(&"apply_pressure_bus", clamped)
		_refresh_cached_dome_state()
	_sync_ports_and_emit()

func _refresh_cached_dome_state() -> void:
	var dome_bus := _get_floating_dome()
	if dome_bus == null:
		return
	var az: Variant = dome_bus.get(&"azimuth_slot")
	if az != null:
		_azimuth_slot = int(az)
	var wt: Variant = dome_bus.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var ol: Variant = dome_bus.get(&"optic_locked_a1")
	if ol != null:
		_optic_locked_a1 = bool(ol)

func _on_dome_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "FloatingDomeAndBus"
	var phase := "IDLE"
	var tier_idx := _azimuth_slot
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_dome_phase(mover_id, phase, tier_idx)

func _on_dome_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_dome_phase("FloatingDomeAndBus", String(phase), int(tier_idx))

func _on_dome_phase_changed_1(phase: Variant) -> void:
	_dispatch_dome_phase("FloatingDomeAndBus", String(phase), _azimuth_slot)

func _dispatch_dome_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_dome_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _azimuth_slot, _water_tier, _optic_locked_a1)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _azimuth_slot, _water_tier)
	else:
		result = aco.call(&"sync_ports_for_state", _azimuth_slot)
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

func _on_dome_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_dome_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
