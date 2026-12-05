@tool
class_name F08Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F08 · 十字玻璃拱廊街（S02-02，40x40x20m，含热胀天窗与钢梁网）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F08ArcadeVaultAndDomeComposite3D         (VaultAndDome)
##   2. F08FloorPlazaAndSublevelsComposite3D     (FloorAndSublevels)
##   3. F08TurntableBridgesAndShuttersComposite3D(TurntableAndShutters)
##   4. F08GalleriesCatwalksAndRampsComposite3D  (GalleriesAndRamps)
##   5. F08TrimWayfindingAndShopsComposite3D     (TrimAndShops)
##   6. F08LightingAndAtmosphereComposite3D      (LightingAndAtmosphere)
##   7. F08AcousticsAndPortsComposite3D          (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_01/f08/F08Materials.gd")

const VAULT_DOME_PATH := "res://levels/liminal_64/batch_01/f08/F08ArcadeVaultAndDomeComposite3D.gd"
const FLOOR_SUBLEVELS_PATH := "res://levels/liminal_64/batch_01/f08/F08FloorPlazaAndSublevelsComposite3D.gd"
const TURNTABLE_SHUTTERS_PATH := "res://levels/liminal_64/batch_01/f08/F08TurntableBridgesAndShuttersComposite3D.gd"
const GALLERIES_RAMPS_PATH := "res://levels/liminal_64/batch_01/f08/F08GalleriesCatwalksAndRampsComposite3D.gd"
const TRIM_SHOPS_PATH := "res://levels/liminal_64/batch_01/f08/F08TrimWayfindingAndShopsComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_01/f08/F08LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_01/f08/F08AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "十字玻璃拱廊街"
@export var archetype_code: String = "S02-02"
@export var footprint_meters: Vector3 = Vector3(40.0, 20.0, 40.0)

@export_enum("A_Canonical", "B_EastPrismAndSouthSluice", "C_AxiomSymmetryLock") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("TurntableAndShutters"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _turntable_slot: int = 0
var _east_prism_active: bool = false
var _south_gate_open: bool = false
var _symmetry_locked: bool = false

func _init() -> void:
	name = "F08Structure3D"
	template_id = "f08"
	room_label = "十字玻璃拱廊街"
	structure_id = "F08"
	structure_name = "十字玻璃拱廊街"
	source_code = "S02-02"
	archetype_code = "S02-02"
	envelope_size = Vector3(40.0, 20.0, 40.0)
	footprint_meters = Vector3(40.0, 20.0, 40.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["PressureBus", "WaterBus", "ClockPulse", "OpticPulse"])
	reverb_tier = "REV_3"
	rt60_seconds = 4.1
	lot_size = 40
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("TurntableAndShutters") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_EastPrismAndSouthSluice
			_turntable_slot = 2
			_east_prism_active = true
			_south_gate_open = true
			_symmetry_locked = false
		2:
			# C_AxiomSymmetryLock
			_turntable_slot = 0
			_east_prism_active = false
			_south_gate_open = false
			_symmetry_locked = true
		_:
			# A_Canonical
			_turntable_slot = 0
			_east_prism_active = false
			_south_gate_open = false
			_symmetry_locked = false

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("TurntableAndShutters"):
		# 1. 十字拱廊主轴与中庭逻辑 SmartFloorZone3D（赋 F08Materials.carrara_marble()）
		_build_arcade_logical_floors()

		# 2. 挂载全部 7 个真实子复合体为直接子节点
		var vault := _instantiate_composite(VAULT_DOME_PATH, "VaultAndDome")
		if vault != null:
			_set_if_present(vault, &"variant_mode", variant_mode)
			_call_rebuild(vault)

		var floor_sub := _instantiate_composite(FLOOR_SUBLEVELS_PATH, "FloorAndSublevels")
		if floor_sub != null:
			_set_if_present(floor_sub, &"variant_mode", variant_mode)
			_call_rebuild(floor_sub)

		var turntable := _instantiate_composite(TURNTABLE_SHUTTERS_PATH, "TurntableAndShutters")
		if turntable != null:
			_sync_turntable_node(turntable)
			_call_rebuild(turntable)

		var galleries := _instantiate_composite(GALLERIES_RAMPS_PATH, "GalleriesAndRamps")
		if galleries != null:
			_set_if_present(galleries, &"variant_mode", variant_mode)
			_call_rebuild(galleries)

		var trim := _instantiate_composite(TRIM_SHOPS_PATH, "TrimAndShops")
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
		add_anchor("spawn_entry", Vector3(20.0, 0.0, 3.0), "entry", "F08 North Arcade Entry (E0)")
		add_anchor("entry_arcade_s", Vector3(20.0, 0.0, 37.0), "entry", "F08 South Arcade Entry (E0)")
		add_anchor("entry_arcade_w", Vector3(3.0, 0.0, 20.0), "entry", "F08 West Arcade Entry (E0)")
		add_anchor("entry_arcade_e", Vector3(37.0, 0.0, 20.0), "entry", "F08 East Arcade Entry (E0)")
		add_anchor("atrium_hub", Vector3(20.0, 0.0, 20.0), "landmark", "F08 Octagonal Glass Atrium Hub")
		add_stage_socket(Vector3(20.0, 0.0, 20.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑全部四总线与转盘机械信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["VaultAndDome", "FloorAndSublevels", "GalleriesAndRamps", "TrimAndShops", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var turntable := _get_turntable()
	if turntable != null:
		_sync_turntable_node(turntable)
		_call_rebuild(turntable)

func _sync_turntable_node(turntable: Node3D) -> void:
	_set_if_present(turntable, &"variant_mode", variant_mode)
	_set_if_present(turntable, &"turntable_slot", _turntable_slot)
	_set_if_present(turntable, &"east_prism_active", _east_prism_active)
	_set_if_present(turntable, &"south_gate_open", _south_gate_open)
	_set_if_present(turntable, &"symmetry_locked", _symmetry_locked)

func _build_arcade_logical_floors() -> void:
	var marble := Mat.carrara_marble()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_Arcade_NS", "x": 16.0, "y": 0.0, "z": 0.5, "w": 8.0, "d": 39.0, "room": "arcade_ns"},
		{"name": "Floor_E0_Arcade_W", "x": 0.5, "y": 0.0, "z": 16.0, "w": 15.5, "d": 8.0, "room": "arcade_w"},
		{"name": "Floor_E0_Arcade_E", "x": 24.0, "y": 0.0, "z": 16.0, "w": 15.5, "d": 8.0, "room": "arcade_e"},
		{"name": "Floor_E1_Mezz_NW", "x": 2.0, "y": 4.0, "z": 2.0, "w": 12.0, "d": 12.0, "room": "mezz_nw"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", marble)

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
			mi.material_override = Mat.warm_limestone()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_turntable() -> Node3D:
	return get_node_or_null("TurntableAndShutters") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var tt := _get_turntable()
	if tt == null:
		return

	if tt.has_signal(&"turntable_phase_changed"):
		var arity := _signal_arg_count(tt, &"turntable_phase_changed")
		if arity == 3:
			var cb3 := Callable(self, &"_on_turntable_phase_changed_3")
			if not tt.is_connected(&"turntable_phase_changed", cb3):
				tt.connect(&"turntable_phase_changed", cb3)
		elif arity == 2:
			var cb2 := Callable(self, &"_on_turntable_phase_changed_2")
			if not tt.is_connected(&"turntable_phase_changed", cb2):
				tt.connect(&"turntable_phase_changed", cb2)
		else:
			var cb1 := Callable(self, &"_on_turntable_phase_changed_1")
			if not tt.is_connected(&"turntable_phase_changed", cb1):
				tt.connect(&"turntable_phase_changed", cb1)

	if tt.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_turntable_bus_output")
		if not tt.is_connected(&"bus_output_emitted", cb_bus):
			tt.connect(&"bus_output_emitted", cb_bus)

	if tt.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_turntable_safety_pocket")
		if not tt.is_connected(&"safety_pocket_entered", cb_safe):
			tt.connect(&"safety_pocket_entered", cb_safe)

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
	var tt := _get_turntable()
	if tt != null and tt.has_method(&"apply_pressure_bus"):
		tt.call(&"apply_pressure_bus", clamped)
		_refresh_cached_turntable_state()
	elif tt != null and not _symmetry_locked:
		_turntable_slot = clamped % 4
		_set_if_present(tt, &"turntable_slot", _turntable_slot)
	_sync_ports_and_emit()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var tt := _get_turntable()
	if tt != null and tt.has_method(&"apply_water_bus"):
		tt.call(&"apply_water_bus", clamped)
		_refresh_cached_turntable_state()
	elif tt != null:
		_south_gate_open = (clamped >= 2)
		_set_if_present(tt, &"south_gate_open", _south_gate_open)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var tt := _get_turntable()
	if tt != null and tt.has_method(&"apply_clock_pulse"):
		tt.call(&"apply_clock_pulse", pulse)
		_refresh_cached_turntable_state()
	elif tt != null:
		if pulse == "CLK_LOCK":
			_symmetry_locked = true
		elif pulse == "CLK_UNLOCK":
			_symmetry_locked = false
		elif (pulse == "CLK_4" or pulse == "CLK_1") and not _symmetry_locked:
			_turntable_slot = (_turntable_slot + 1) % 4
		_sync_turntable_node(tt)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var tt := _get_turntable()
	if tt != null and tt.has_method(&"apply_optic_pulse"):
		tt.call(&"apply_optic_pulse", pulse)
		_refresh_cached_turntable_state()
	elif tt != null:
		_east_prism_active = (pulse == "OPT_E" or pulse == "OPT_ON")
		_set_if_present(tt, &"east_prism_active", _east_prism_active)
	_sync_ports_and_emit()

func _refresh_cached_turntable_state() -> void:
	var tt := _get_turntable()
	if tt == null:
		return
	var sl: Variant = tt.get(&"turntable_slot")
	if sl != null:
		_turntable_slot = int(sl)
	var ep: Variant = tt.get(&"east_prism_active")
	if ep != null:
		_east_prism_active = bool(ep)
	var sg: Variant = tt.get(&"south_gate_open")
	if sg != null:
		_south_gate_open = bool(sg)
	var sy: Variant = tt.get(&"symmetry_locked")
	if sy != null:
		_symmetry_locked = bool(sy)

func _on_turntable_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "TurntableAndShutters"
	var phase := "IDLE"
	var tier_idx := _turntable_slot
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_turntable_phase(mover_id, phase, tier_idx)

func _on_turntable_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_turntable_phase("TurntableAndShutters", String(phase), int(tier_idx))

func _on_turntable_phase_changed_1(phase: Variant) -> void:
	_dispatch_turntable_phase("TurntableAndShutters", String(phase), _turntable_slot)

func _dispatch_turntable_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_turntable_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 4:
		result = aco.call(&"sync_ports_for_state", _turntable_slot, _east_prism_active, _south_gate_open, _symmetry_locked)
	elif argc == 3:
		result = aco.call(&"sync_ports_for_state", _turntable_slot, _south_gate_open, _symmetry_locked)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _turntable_slot, _symmetry_locked)
	else:
		result = aco.call(&"sync_ports_for_state", _turntable_slot)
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

func _on_turntable_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_turntable_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
