@tool
class_name F18Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F18 · 水压重力斜坡缆道（S10-04，16x24x48m，吸收 S01-07）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F18ViaductStationsAndTankComposite3D     (ViaductAndStations)
##   2. F18InclineTracksAndBasinComposite3D      (InclineTracksAndBasin)
##   3. F18MirroredFunicularAndWaterBusComposite3D(FunicularAndBus)
##   4. F18SideStairsCatwalksAndRefugesComposite3D(SideStairsAndRefuges)
##   5. F18SleepersPulleysAndClocksComposite3D   (SleepersAndClocks)
##   6. F18LightingAndAtmosphereComposite3D      (LightingAndAtmosphere)
##   7. F18AcousticsAndPortsComposite3D          (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_03/f18/F18Materials.gd")

const VIADUCT_STATIONS_PATH := "res://levels/liminal_64/batch_03/f18/F18ViaductStationsAndTankComposite3D.gd"
const INCLINE_TRACKS_PATH := "res://levels/liminal_64/batch_03/f18/F18InclineTracksAndBasinComposite3D.gd"
const FUNICULAR_BUS_PATH := "res://levels/liminal_64/batch_03/f18/F18MirroredFunicularAndWaterBusComposite3D.gd"
const SIDE_STAIRS_PATH := "res://levels/liminal_64/batch_03/f18/F18SideStairsCatwalksAndRefugesComposite3D.gd"
const SLEEPERS_CLOCKS_PATH := "res://levels/liminal_64/batch_03/f18/F18SleepersPulleysAndClocksComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_03/f18/F18LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_03/f18/F18AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "水压重力斜坡缆道"
@export var archetype_code: String = "S10-04"
@export var footprint_meters: Vector3 = Vector3(16.0, 24.0, 48.0)

@export_enum("A_Canonical", "B_MidLoopHorizontalBridge", "C_WaterHammerSwitchJam") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("FunicularAndBus"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _car_slot: int = 0
var _mid_bridge_locked: bool = false
var _emergency_clamped: bool = false

func _init() -> void:
	name = "F18Structure3D"
	template_id = "f18"
	room_label = "水压重力斜坡缆道"
	structure_id = "F18"
	structure_name = "水压重力斜坡缆道"
	source_code = "S10-04"
	archetype_code = "S10-04"
	envelope_size = Vector3(16.0, 24.0, 48.0)
	footprint_meters = Vector3(16.0, 24.0, 48.0)
	base_elevation = 0.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus", "ClockPulse", "OpticPulse"])
	reverb_tier = "REV_1"
	rt60_seconds = 1.4
	lot_size = 48
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("FunicularAndBus") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_MidLoopHorizontalBridge
			_car_slot = 1
			_mid_bridge_locked = true
			_emergency_clamped = false
		2:
			# C_WaterHammerSwitchJam
			_car_slot = 2
			_mid_bridge_locked = false
			_emergency_clamped = true
		_:
			# A_Canonical
			_car_slot = 0
			_mid_bridge_locked = false
			_emergency_clamped = false

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("FunicularAndBus"):
		# 1. 上下站台与中段会让环台逻辑 SmartFloorZone3D（赋 F18Materials.granite_step_walk()）
		_build_funicular_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var viaduct := _instantiate_composite(VIADUCT_STATIONS_PATH, "ViaductAndStations")
		if viaduct != null:
			_set_if_present(viaduct, &"variant_mode", variant_mode)
			_call_rebuild(viaduct)

		var tracks := _instantiate_composite(INCLINE_TRACKS_PATH, "InclineTracksAndBasin")
		if tracks != null:
			_set_if_present(tracks, &"variant_mode", variant_mode)
			_call_rebuild(tracks)

		var funicular := _instantiate_composite(FUNICULAR_BUS_PATH, "FunicularAndBus")
		if funicular != null:
			_sync_funicular_node(funicular)
			_call_rebuild(funicular)

		var stairs := _instantiate_composite(SIDE_STAIRS_PATH, "SideStairsAndRefuges")
		if stairs != null:
			_set_if_present(stairs, &"variant_mode", variant_mode)
			_call_rebuild(stairs)

		var sleepers := _instantiate_composite(SLEEPERS_CLOCKS_PATH, "SleepersAndClocks")
		if sleepers != null:
			_set_if_present(sleepers, &"variant_mode", variant_mode)
			_call_rebuild(sleepers)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(8.0, 0.0, 3.0), "entry", "F18 Lower Funicular Station Entry (E0)")
		add_anchor("entry_mid_w", Vector3(2.0, 8.0, 24.0), "entry", "F18 West Mid-Loop Crossing (E2)")
		add_anchor("entry_mid_e", Vector3(14.0, 8.0, 24.0), "entry", "F18 East Mid-Loop Crossing (E2)")
		add_anchor("entry_upper_station", Vector3(8.0, 16.0, 45.0), "entry", "F18 Upper Funicular Station Entry (E4)")
		add_stage_socket(Vector3(8.0, 0.0, 24.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与水压缆车信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["ViaductAndStations", "InclineTracksAndBasin", "SideStairsAndRefuges", "SleepersAndClocks", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var funicular := _get_funicular_bus()
	if funicular != null:
		_sync_funicular_node(funicular)
		_call_rebuild(funicular)

func _sync_funicular_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"car_slot", _car_slot)
	_set_if_present(node, &"mid_bridge_locked", _mid_bridge_locked)
	_set_if_present(node, &"emergency_clamped", _emergency_clamped)

func _build_funicular_logical_floors() -> void:
	var walk := Mat.granite_step_walk()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_LowerStation", "x": 1.0, "y": 0.0, "z": 1.0, "w": 14.0, "d": 7.5, "room": "lower_station_e0"},
		# 中段会让环台（y=+8）：两条 26 度检修坡道在 z=24.4 抬升到 y=8 并与台面齐平，坡道经过的 z 20..24.4 段
		# 台面让出坡道通道（原整块矩形压在坡道上方，净空 < 1.38m，把坡道封死在 y≈6）。
		{"name": "Floor_E2_MidLoop_W", "y": 8.0, "room": "mid_loop_w", "poly": PackedVector2Array([
			Vector2(2.2, 20.0), Vector2(4.0, 20.0), Vector2(4.0, 28.0), Vector2(1.0, 28.0), Vector2(1.0, 24.4), Vector2(2.2, 24.4)])},
		{"name": "Floor_E2_MidLoop_E", "y": 8.0, "room": "mid_loop_e", "poly": PackedVector2Array([
			Vector2(12.0, 20.0), Vector2(13.8, 20.0), Vector2(13.8, 24.4), Vector2(15.0, 24.4), Vector2(15.0, 28.0), Vector2(12.0, 28.0)])},
		# 上站台（y=+16）：两条检修坡道在 z=40.8 与上站环廊平台（UpperRingDeck，y=16）齐平接入，
		# 台面 z 39.5..40.8 段在坡道通道（x 1..2.2 / 13.8..15）让出，否则 0.6m 厚台面边缘压在坡道上把它拦在 y≈15.3。
		{"name": "Floor_E4_UpperStation", "y": 16.0, "room": "upper_station_e4", "poly": PackedVector2Array([
			Vector2(2.2, 39.5), Vector2(13.8, 39.5), Vector2(13.8, 40.8), Vector2(15.0, 40.8),
			Vector2(15.0, 47.0), Vector2(1.0, 47.0), Vector2(1.0, 40.8), Vector2(2.2, 40.8)])},
	]
	for sp in specs:
		var fl: Node3D
		if sp.has("poly"):
			fl = add_floor_poly(String(sp["name"]), float(sp["y"]), sp["poly"], 0.6, 10, String(sp["room"]))
		else:
			fl = add_floor_rect(
				String(sp["name"]),
				float(sp["x"]), float(sp["y"]), float(sp["z"]),
				float(sp["w"]), float(sp["d"]),
				0.6, 10, String(sp["room"])
			)
		_set_if_present(fl, &"floor_material", walk)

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
			mi.material_override = Mat.wet_brick_viaduct()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_funicular_bus() -> Node3D:
	return get_node_or_null("FunicularAndBus") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var fb := _get_funicular_bus()
	if fb == null:
		return

	for sig_name in [&"funicular_phase_changed", &"car_phase_changed", &"cable_phase_changed", &"mechanism_phase_changed"]:
		if fb.has_signal(sig_name):
			var arity := _signal_arg_count(fb, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_fb_phase_changed_3")
				if not fb.is_connected(sig_name, cb3):
					fb.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_fb_phase_changed_2")
				if not fb.is_connected(sig_name, cb2):
					fb.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_fb_phase_changed_1")
				if not fb.is_connected(sig_name, cb1):
					fb.connect(sig_name, cb1)

	if fb.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_fb_bus_output")
		if not fb.is_connected(&"bus_output_emitted", cb_bus):
			fb.connect(&"bus_output_emitted", cb_bus)

	if fb.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_fb_safety_pocket")
		if not fb.is_connected(&"safety_pocket_entered", cb_safe):
			fb.connect(&"safety_pocket_entered", cb_safe)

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
	var fb := _get_funicular_bus()
	if fb != null and fb.has_method(&"apply_water_bus"):
		fb.call(&"apply_water_bus", clamped)
		_refresh_cached_fb_state()
	elif fb != null and not _emergency_clamped:
		_car_slot = clampi(clamped, 0, 2)
		_mid_bridge_locked = (_car_slot == 1)
		_sync_funicular_node(fb)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var fb := _get_funicular_bus()
	if fb != null and fb.has_method(&"apply_pressure_bus"):
		fb.call(&"apply_pressure_bus", clamped)
		_refresh_cached_fb_state()
	elif fb != null:
		_emergency_clamped = (clamped == 0)
		_sync_funicular_node(fb)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var fb := _get_funicular_bus()
	if fb != null and fb.has_method(&"apply_clock_pulse"):
		fb.call(&"apply_clock_pulse", pulse)
		_refresh_cached_fb_state()
	elif fb != null:
		if pulse == "CLK_LOCK":
			_mid_bridge_locked = true
		elif pulse == "CLK_UNLOCK":
			_mid_bridge_locked = false
		elif (pulse == "CLK_4" or pulse == "CLK_1") and not _emergency_clamped:
			_car_slot = (_car_slot + 1) % 3
		_sync_funicular_node(fb)
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var fb := _get_funicular_bus()
	if fb != null and fb.has_method(&"apply_optic_pulse"):
		fb.call(&"apply_optic_pulse", pulse)
		_refresh_cached_fb_state()
	_sync_ports_and_emit()

func _refresh_cached_fb_state() -> void:
	var fb := _get_funicular_bus()
	if fb == null:
		return
	var cs: Variant = fb.get(&"car_slot")
	if cs != null:
		_car_slot = int(cs)
	var mb: Variant = fb.get(&"mid_bridge_locked")
	if mb != null:
		_mid_bridge_locked = bool(mb)
	var ec: Variant = fb.get(&"emergency_clamped")
	if ec != null:
		_emergency_clamped = bool(ec)

func _on_fb_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "FunicularAndBus"
	var phase := "IDLE"
	var tier_idx := _car_slot
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_fb_phase(mover_id, phase, tier_idx)

func _on_fb_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_fb_phase("FunicularAndBus", String(phase), int(tier_idx))

func _on_fb_phase_changed_1(phase: Variant) -> void:
	_dispatch_fb_phase("FunicularAndBus", String(phase), _car_slot)

func _dispatch_fb_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_fb_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _car_slot, _mid_bridge_locked, _emergency_clamped)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _car_slot, _mid_bridge_locked)
	else:
		result = aco.call(&"sync_ports_for_state", _car_slot)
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

func _on_fb_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_fb_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
