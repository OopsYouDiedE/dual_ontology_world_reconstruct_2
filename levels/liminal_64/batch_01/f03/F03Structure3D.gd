@tool
class_name F03Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F03 · 巨型塔钟重力擒纵齿轮室（S06-10，16x32x16m，含整点重排）总装与四总线信号路由。
## 组装全部 7 个真实复合构件（零占位）：
##   1. F03ClockTowerShellComposite3D        (ClockTowerShell)
##   2. F03EscapementFrameComposite3D        (EscapementFrame)
##   3. F03ClockworkMechanismComposite3D     (ClockworkMechanism)
##   4. F03CatwalksAndZigzagStairsComposite3D(CatwalksAndZigzagStairs)
##   5. F03TrimAndWayfindingComposite3D      (TrimAndWayfinding)
##   6. F03LightingAndAtmosphereComposite3D  (LightingAndAtmosphere)
##   7. F03AcousticsAndPortsComposite3D      (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_01/f03/F03Materials.gd")

const TOWER_SHELL_PATH := "res://levels/liminal_64/batch_01/f03/F03ClockTowerShellComposite3D.gd"
const ESCAPEMENT_FRAME_PATH := "res://levels/liminal_64/batch_01/f03/F03EscapementFrameComposite3D.gd"
const CLOCKWORK_MECH_PATH := "res://levels/liminal_64/batch_01/f03/F03ClockworkMechanismComposite3D.gd"
const CATWALKS_STAIRS_PATH := "res://levels/liminal_64/batch_01/f03/F03CatwalksAndZigzagStairsComposite3D.gd"
const TRIM_WAYFINDING_PATH := "res://levels/liminal_64/batch_01/f03/F03TrimAndWayfindingComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_01/f03/F03LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_01/f03/F03AcousticsAndPortsComposite3D.gd"

@export_enum("A_Canonical", "B_HourlyShiftOpen", "C_StalledClockLock") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			build_structure()

var _weight_tier: int = 2
var _gear_index: int = 0
var _clock_locked: bool = false
var _blackout_curtain_down: bool = false

func _init() -> void:
	name = "F03Structure3D"
	template_id = "f03"
	room_label = "巨型塔钟重力擒纵齿轮室"
	structure_id = "F03"
	source_code = "S06-10"
	envelope_size = Vector3(16.0, 32.0, 16.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["ClockPulse", "PressureBus", "OpticPulse"])
	reverb_tier = "REV_2"
	rt60_seconds = 2.8
	lot_size = 16
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_HourlyShiftOpen: 整点重排高位桥贯通 (G4, E3)
			_weight_tier = 3
			_gear_index = 4
			_clock_locked = false
			_blackout_curtain_down = false
		2:
			# C_StalledClockLock: 重锤落底 E0 自锁 CLK_LOCK + 遮光帘落下
			_weight_tier = 0
			_gear_index = 0
			_clock_locked = true
			_blackout_curtain_down = true
		_:
			# A_Canonical: 正常蓄能 (E2, G0)
			_weight_tier = 2
			_gear_index = 0
			_clock_locked = false
			_blackout_curtain_down = false

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 1. 塔筒外环走道逻辑 SmartFloorZone3D（赋 F03Materials.aged_pine()，避开中央摆锤与大齿轮空腔），确保 derive_lot() 返回可走格
	_build_tower_logical_floors()

	# 2. 组装 F03 全部 7 个真实复合构件
	var comp_group := _ensure_group("Composites")

	var shell := _instantiate_composite(TOWER_SHELL_PATH, "ClockTowerShell", comp_group)
	if shell != null:
		_set_if_present(shell, &"variant_mode", variant_mode)
		_set_if_present(shell, &"blackout_curtain_down", _blackout_curtain_down)
		_call_rebuild(shell)

	var frame := _instantiate_composite(ESCAPEMENT_FRAME_PATH, "EscapementFrame", comp_group)
	if frame != null:
		_set_if_present(frame, &"variant_mode", variant_mode)
		_call_rebuild(frame)

	var mech := _instantiate_composite(CLOCKWORK_MECH_PATH, "ClockworkMechanism", comp_group)
	if mech != null:
		_set_if_present(mech, &"variant_mode", variant_mode)
		_set_if_present(mech, &"weight_tier", _weight_tier)
		_set_if_present(mech, &"gear_index", _gear_index)
		_set_if_present(mech, &"clock_locked", _clock_locked)
		_call_rebuild(mech)

	var catwalks := _instantiate_composite(CATWALKS_STAIRS_PATH, "CatwalksAndZigzagStairs", comp_group)
	if catwalks != null:
		_set_if_present(catwalks, &"variant_mode", variant_mode)
		_call_rebuild(catwalks)

	var trim := _instantiate_composite(TRIM_WAYFINDING_PATH, "TrimAndWayfinding", comp_group)
	if trim != null:
		_set_if_present(trim, &"variant_mode", variant_mode)
		_set_if_present(trim, &"blackout_curtain_down", _blackout_curtain_down)
		_call_rebuild(trim)

	var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere", comp_group)
	if lighting != null:
		_set_if_present(lighting, &"variant_mode", variant_mode)
		_call_rebuild(lighting)

	var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts", comp_group)
	if acoustics != null:
		_set_if_present(acoustics, &"variant_mode", variant_mode)
		_call_rebuild(acoustics)

	# 3. 入口锚点与 StageSocket
	add_anchor("spawn_entry", Vector3(8.0, 0.0, 2.0), "entry", "F03 North Tower Base Entry (E0)")
	add_anchor("entry_west_e1", Vector3(2.0, 4.0, 8.0), "entry", "F03 West Nave Gallery Entry (E1)")
	add_anchor("entry_east_e2", Vector3(14.0, 8.0, 8.0), "entry", "F03 East Dial Walk Entry (E2)")
	add_anchor("pendulum_pit", Vector3(8.0, -4.0, 2.5), "landmark", "F03 Pendulum Pit Perimeter (E-1)")
	add_stage_socket(Vector3(8.0, 0.0, 8.0))

	# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
	for node in _collect(func(n): return n.has_method("rebuild") and n != self):
		if not (node.get_parent() != null and node.get_parent().name == "Composites"):
			node.rebuild()
	_enforce_zero_placeholder_materials(self)

	# 5. 连接全部四总线与擒纵机械信号
	_wire_runtime_signals()

func _build_tower_logical_floors() -> void:
	var pine := Mat.aged_pine()
	var specs: Array[Dictionary] = [
		{"name": "Floor_Em1_PitRing_N", "x": 1.0, "y": -4.0, "z": 1.0, "w": 14.0, "d": 3.0, "room": "pit_ring_n"},
		{"name": "Floor_E0_BaseWalk_N", "x": 1.0, "y": 0.0, "z": 1.0, "w": 14.0, "d": 3.0, "room": "base_e0_n"},
		# starts at z=12.5 (the Flight_01 top landing): from z=12.0 the slab edge stood 0.2 m proud of the stair surface
		{"name": "Floor_E0_BaseWalk_S", "x": 1.0, "y": 0.0, "z": 12.5, "w": 14.0, "d": 2.5, "room": "base_e0_s"},
		# W flank: x 1.0..2.7 is the Flight_01 stair well (Flight_01 rises to y=0 under this edge), so the floor is only the 1.3 m walkway beside it
		{"name": "Floor_E0_BaseWalk_W", "x": 2.7, "y": 0.0, "z": 4.0, "w": 1.3, "d": 8.5, "room": "base_e0_w"},
		{"name": "Floor_E0_BaseWalk_E", "x": 12.0, "y": 0.0, "z": 4.0, "w": 3.0, "d": 8.0, "room": "base_e0_e"},
		{"name": "Floor_E1_GearWalk_W", "x": 1.0, "y": 4.0, "z": 1.0, "w": 3.0, "d": 14.0, "room": "gear_e1_w"},
		# E flank: Flight_03 climbs x 12.1..13.6 from y=4 (z=12.5) to y=8 (z=3.5), so the full-width
		# floor is split into NE / SE corner landings and the 1.4 m east gallery outboard of the stair
		{"name": "Floor_E2_DialWalk_NE", "x": 12.0, "y": 8.0, "z": 1.0, "w": 3.0, "d": 2.5, "room": "dial_e2_e"},
		{"name": "Floor_E2_DialWalk_E", "x": 13.6, "y": 8.0, "z": 3.5, "w": 1.4, "d": 9.0, "room": "dial_e2_e"},
		{"name": "Floor_E2_DialWalk_SE", "x": 12.0, "y": 8.0, "z": 12.5, "w": 3.0, "d": 2.5, "room": "dial_e2_e"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.5, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", pine)

func _instantiate_composite(script_path: String, node_name: String, parent: Node3D) -> Node3D:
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
	parent.add_child(node)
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
			mi.material_override = Mat.aged_pine()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_clockwork() -> Node3D:
	return get_node_or_null("Composites/ClockworkMechanism") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("Composites/AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var mech := _get_clockwork()
	if mech == null:
		return

	if mech.has_signal(&"clockwork_phase_changed"):
		var arity := _signal_arg_count(mech, &"clockwork_phase_changed")
		if arity == 3:
			var cb3 := Callable(self, &"_on_clockwork_phase_changed_3")
			if not mech.is_connected(&"clockwork_phase_changed", cb3):
				mech.connect(&"clockwork_phase_changed", cb3)
		elif arity == 2:
			var cb2 := Callable(self, &"_on_clockwork_phase_changed_2")
			if not mech.is_connected(&"clockwork_phase_changed", cb2):
				mech.connect(&"clockwork_phase_changed", cb2)
		else:
			var cb1 := Callable(self, &"_on_clockwork_phase_changed_1")
			if not mech.is_connected(&"clockwork_phase_changed", cb1):
				mech.connect(&"clockwork_phase_changed", cb1)

	if mech.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_clockwork_bus_output")
		if not mech.is_connected(&"bus_output_emitted", cb_bus):
			mech.connect(&"bus_output_emitted", cb_bus)

	if mech.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_clockwork_safety_pocket")
		if not mech.is_connected(&"safety_pocket_entered", cb_safe):
			mech.connect(&"safety_pocket_entered", cb_safe)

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
	var mech := _get_clockwork()
	if mech != null and mech.has_method(&"apply_pressure_bus"):
		mech.call(&"apply_pressure_bus", clamped)
		_refresh_cached_clockwork_state()
	elif mech != null:
		if clamped >= 2:
			_weight_tier = clampi(clamped, 2, 3)
			_clock_locked = false
			_set_if_present(mech, &"weight_tier", _weight_tier)
			_set_if_present(mech, &"clock_locked", false)
			_call_rebuild(mech)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var mech := _get_clockwork()
	if mech != null and mech.has_method(&"apply_optic_pulse"):
		mech.call(&"apply_optic_pulse", pulse)
		_refresh_cached_clockwork_state()
	elif pulse == "OPT_N":
		_gear_index = 0
		if mech != null:
			_set_if_present(mech, &"gear_index", 0)
			_call_rebuild(mech)
		bus_output_emitted.emit("PressureBus", 3, "F05")
	_sync_ports_and_emit()

func trigger_step_tick() -> bool:
	var mech := _get_clockwork()
	if mech != null and mech.has_method(&"trigger_step_tick"):
		var ok := bool(mech.call(&"trigger_step_tick"))
		_refresh_cached_clockwork_state()
		_sync_ports_and_emit()
		return ok
	if _clock_locked or _weight_tier <= 0:
		return false
	_gear_index = (_gear_index + 1) % 12
	if mech != null:
		_set_if_present(mech, &"gear_index", _gear_index)
		_call_rebuild(mech)
	mechanical_state_changed.emit("ClockworkMechanism", "TICK", _gear_index)
	_sync_ports_and_emit()
	return true

func _refresh_cached_clockwork_state() -> void:
	var mech := _get_clockwork()
	if mech == null:
		return
	var g: Variant = mech.get(&"gear_index")
	if g != null:
		_gear_index = int(g)
	var w: Variant = mech.get(&"weight_tier")
	if w != null:
		_weight_tier = int(w)
	var lk: Variant = mech.get(&"clock_locked")
	if lk != null:
		_clock_locked = bool(lk)

func _on_clockwork_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "ClockworkMechanism"
	var phase := "IDLE"
	var tier_idx := _gear_index
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_clockwork_phase(mover_id, phase, tier_idx)

func _on_clockwork_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_clockwork_phase("ClockworkMechanism", String(phase), int(tier_idx))

func _on_clockwork_phase_changed_1(phase: Variant) -> void:
	_dispatch_clockwork_phase("ClockworkMechanism", String(phase), _gear_index)

func _dispatch_clockwork_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_clockwork_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _gear_index, _weight_tier, _clock_locked)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _gear_index, _clock_locked)
	else:
		result = aco.call(&"sync_ports_for_state", _clock_locked)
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

func _on_clockwork_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_clockwork_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
