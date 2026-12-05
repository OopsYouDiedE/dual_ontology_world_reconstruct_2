@tool
class_name F31Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F31 · 多层交错地下圣堂与重力井（S04-07，24x24x24m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F31SanctumShellAndStaggeredGalleriesComposite3D (SanctumShell)
##   2. F31CrossWellBridgesAndAltarComposite3D          (BridgesAndAltar)
##   3. F31GravityWellPlatformComposite3D               (GravityWellPlatform)
##   4. F31ZeroSoftLockSpiralRampsComposite3D           (SpiralRamps)
##   5. F31WayfindingAndMultiMeshComposite3D            (WayfindingMM)
##   6. F31LightingAndAtmosphereComposite3D             (LightingAtmosphere)
##   7. F31AcousticsAndPortsComposite3D                 (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_04/f31/F31Materials.gd")

const SANCTUM_SHELL_PATH := "res://levels/liminal_64/batch_04/f31/F31SanctumShellAndStaggeredGalleriesComposite3D.gd"
const BRIDGES_ALTAR_PATH := "res://levels/liminal_64/batch_04/f31/F31CrossWellBridgesAndAltarComposite3D.gd"
const GRAVITY_PLATFORM_PATH := "res://levels/liminal_64/batch_04/f31/F31GravityWellPlatformComposite3D.gd"
const SPIRAL_RAMPS_PATH := "res://levels/liminal_64/batch_04/f31/F31ZeroSoftLockSpiralRampsComposite3D.gd"
const WAYFINDING_MM_PATH := "res://levels/liminal_64/batch_04/f31/F31WayfindingAndMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_04/f31/F31LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_04/f31/F31AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "多层交错地下圣堂与重力井"
@export var archetype_code: String = "S04-07"
@export var footprint_meters: Vector3 = Vector3(24.0, 24.0, 24.0)

@export_enum("A_CanonicalGravitySanctum", "B_OpticWaterStepV3", "C_FrozenPressureLockV1") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("GravityWellPlatform"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _platform_slot: int = 0
var _water_tier: int = 0
var _pressure_locked: bool = false
var _optic_state: String = "OPT_IDLE"

func _init() -> void:
	name = "F31Structure3D"
	template_id = "f31"
	room_label = "多层交错地下圣堂与重力井"
	structure_id = "F31"
	structure_name = "多层交错地下圣堂与重力井"
	source_code = "S04-07"
	archetype_code = "S04-07"
	envelope_size = Vector3(24.0, 24.0, 24.0)
	footprint_meters = Vector3(24.0, 24.0, 24.0)
	base_elevation = -16.0
	connected_buses = PackedStringArray(["OpticPulse", "WaterBus", "PressureBus"])
	reverb_tier = "REV_3"
	rt60_seconds = 5.2
	lot_size = 24
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("GravityWellPlatform") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_OpticWaterStepV3
			_platform_slot = 3
			_water_tier = 2
			_pressure_locked = false
			_optic_state = "OPT_STEP"
		2:
			# C_FrozenPressureLockV1
			_platform_slot = 1
			_water_tier = 0
			_pressure_locked = true
			_optic_state = "OPT_LOCK"
		_:
			# A_CanonicalGravitySanctum
			_platform_slot = 0
			_water_tier = 0
			_pressure_locked = false
			_optic_state = "OPT_IDLE"

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("GravityWellPlatform"):
		# 1. 多层交错圣堂外环廊逻辑 SmartFloorZone3D（赋 F31Materials.polished_warm_gray_flagstone()，避开中央重力深井）
		_build_sanctum_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var shell := _instantiate_composite(SANCTUM_SHELL_PATH, "SanctumShell")
		if shell != null:
			_set_if_present(shell, &"variant_mode", variant_mode)
			_call_rebuild(shell)

		var bridges := _instantiate_composite(BRIDGES_ALTAR_PATH, "BridgesAndAltar")
		if bridges != null:
			_set_if_present(bridges, &"variant_mode", variant_mode)
			_call_rebuild(bridges)

		var platform := _instantiate_composite(GRAVITY_PLATFORM_PATH, "GravityWellPlatform")
		if platform != null:
			_sync_platform_node(platform)
			_call_rebuild(platform)

		var ramps := _instantiate_composite(SPIRAL_RAMPS_PATH, "SpiralRamps")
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
		add_anchor("spawn_entry", Vector3(12.0, 0.0, 2.5), "entry", "F31 North Sanctum Gallery Entry (E0)")
		add_anchor("entry_south_em2", Vector3(12.0, -8.0, 21.5), "entry", "F31 South Lower Crypt Entry (E-2)")
		add_anchor("entry_west_e1", Vector3(2.5, 4.0, 12.0), "entry", "F31 West Staggered Gallery (E1)")
		add_anchor("entry_east_e2", Vector3(21.5, 8.0, 12.0), "entry", "F31 East Upper Sanctum Gallery (E2)")
		add_stage_socket(Vector3(12.0, 0.0, 12.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与重力井平台信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["SanctumShell", "BridgesAndAltar", "SpiralRamps", "WayfindingMM", "LightingAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var gp := _get_gravity_platform()
	if gp != null:
		_sync_platform_node(gp)
		_call_rebuild(gp)
	_sync_acoustics_state()

func _sync_platform_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"platform_slot", _platform_slot)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"pressure_locked", _pressure_locked)

func _build_sanctum_logical_floors() -> void:
	var flagstone := Mat.polished_warm_gray_flagstone()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_SanctumRing_N", "x": 1.0, "y": 0.0, "z": 1.0, "w": 22.0, "d": 4.5, "room": "sanctum_e0_n"},
		{"name": "Floor_E0_SanctumRing_S", "x": 1.0, "y": 0.0, "z": 18.5, "w": 22.0, "d": 4.5, "room": "sanctum_e0_s"},
		{"name": "Floor_E0_SanctumRing_W", "x": 1.0, "y": 0.0, "z": 5.5, "w": 4.5, "d": 13.0, "room": "sanctum_e0_w"},
		{"name": "Floor_E0_SanctumRing_E", "x": 18.5, "y": 0.0, "z": 5.5, "w": 4.5, "d": 13.0, "room": "sanctum_e0_e"},
		{"name": "Floor_Em4_WellBottom", "x": 1.0, "y": -16.0, "z": 1.0, "w": 22.0, "d": 22.0, "room": "well_bottom_em4"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", flagstone)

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
			mi.material_override = Mat.damp_limestone_pier()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_gravity_platform() -> Node3D:
	return get_node_or_null("GravityWellPlatform") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var gp := _get_gravity_platform()
	if gp != null:
		for sig_name in [&"platform_phase_changed", &"gravity_phase_changed", &"mechanism_phase_changed", &"mechanical_state_changed"]:
			if gp.has_signal(sig_name):
				var arity := _signal_arg_count(gp, sig_name)
				if arity == 3:
					var cb3 := Callable(self, &"_on_gp_phase_changed_3")
					if not gp.is_connected(sig_name, cb3):
						gp.connect(sig_name, cb3)
				elif arity == 2:
					var cb2 := Callable(self, &"_on_gp_phase_changed_2")
					if not gp.is_connected(sig_name, cb2):
						gp.connect(sig_name, cb2)
				else:
					var cb1 := Callable(self, &"_on_gp_phase_changed_1")
					if not gp.is_connected(sig_name, cb1):
						gp.connect(sig_name, cb1)

		if gp.has_signal(&"bus_output_emitted"):
			var cb_bus := Callable(self, &"_on_gp_bus_output")
			if not gp.is_connected(&"bus_output_emitted", cb_bus):
				gp.connect(&"bus_output_emitted", cb_bus)

		if gp.has_signal(&"safety_pocket_entered"):
			var cb_safe := Callable(self, &"_on_gp_safety_pocket")
			if not gp.is_connected(&"safety_pocket_entered", cb_safe):
				gp.connect(&"safety_pocket_entered", cb_safe)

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

func apply_optic_pulse(state: String) -> void:
	_optic_state = state
	var gp := _get_gravity_platform()
	if gp != null and gp.has_method(&"apply_optic_pulse"):
		gp.call(&"apply_optic_pulse", state)
		_refresh_cached_gp_state()
	elif gp != null and not _pressure_locked:
		if state == "OPT_STEP" or state == "OPT_ON":
			_platform_slot = (_platform_slot + 1) % 4
		_sync_platform_node(gp)
	_sync_acoustics_state()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	_water_tier = clamped
	var gp := _get_gravity_platform()
	if gp != null and gp.has_method(&"apply_water_bus"):
		gp.call(&"apply_water_bus", clamped)
		_refresh_cached_gp_state()
	elif gp != null and not _pressure_locked:
		_platform_slot = clamped
		_sync_platform_node(gp)
	_sync_acoustics_state()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var gp := _get_gravity_platform()
	if gp != null and gp.has_method(&"apply_pressure_bus"):
		gp.call(&"apply_pressure_bus", clamped)
		_refresh_cached_gp_state()
	elif gp != null:
		_pressure_locked = (clamped == 0)
		_sync_platform_node(gp)
	_sync_acoustics_state()

func _refresh_cached_gp_state() -> void:
	var gp := _get_gravity_platform()
	if gp == null:
		return
	var ps: Variant = gp.get(&"platform_slot")
	if ps != null:
		_platform_slot = int(ps)
	var wt: Variant = gp.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var pl: Variant = gp.get(&"pressure_locked")
	if pl != null:
		_pressure_locked = bool(pl)

func _on_gp_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "GravityWellPlatform"
	var phase := "IDLE"
	var tier_idx := _platform_slot
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_gp_phase(mover_id, phase, tier_idx)

func _on_gp_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_gp_phase("GravityWellPlatform", str(phase), int(tier_idx))

func _on_gp_phase_changed_1(phase: Variant) -> void:
	_dispatch_gp_phase("GravityWellPlatform", str(phase), _platform_slot)

func _dispatch_gp_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_gp_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_acoustics_state()

func _sync_acoustics_state() -> void:
	var aco := _get_acoustics()
	if aco == null:
		return
	var result: Variant = null
	if aco.has_method(&"set_platform_state"):
		result = aco.call(&"set_platform_state", _platform_slot)
	elif aco.has_method(&"sync_ports_for_state"):
		var argc := _method_arg_count(aco, &"sync_ports_for_state")
		if argc >= 3:
			result = aco.call(&"sync_ports_for_state", _platform_slot, _water_tier, _pressure_locked)
		elif argc == 2:
			result = aco.call(&"sync_ports_for_state", _platform_slot, _pressure_locked)
		else:
			result = aco.call(&"sync_ports_for_state", _platform_slot)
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

func _on_gp_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_gp_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
