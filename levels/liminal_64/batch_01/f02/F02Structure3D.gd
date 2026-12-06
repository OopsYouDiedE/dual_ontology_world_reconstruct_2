@tool
class_name F02Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F02 · 帕特诺斯特循环电梯核心筒（S10-08，12x28x12m）总装与四总线信号路由。
## 组装全部 7 个真实复合构件（零占位）：
##   1. F02ShaftCoreComposite3D               (ShaftCore)
##   2. F02DriveMachineRoomComposite3D        (DriveMachineRoom)
##   3. F02PaternosterLoopComposite3D         (PaternosterLoop)
##   4. F02GalleriesAndFireStairsComposite3D  (GalleriesAndFireStairs)
##   5. F02TrimAndWayfindingComposite3D       (TrimAndWayfinding)
##   6. F02LightingAndAtmosphereComposite3D   (LightingAndAtmosphere)
##   7. F02AcousticsAndPortsComposite3D       (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_01/f02/F02Materials.gd")

const SHAFT_CORE_PATH := "res://levels/liminal_64/batch_01/f02/F02ShaftCoreComposite3D.gd"
const MACHINE_ROOM_PATH := "res://levels/liminal_64/batch_01/f02/F02DriveMachineRoomComposite3D.gd"
const PATERNOSTER_LOOP_PATH := "res://levels/liminal_64/batch_01/f02/F02PaternosterLoopComposite3D.gd"
const GALLERIES_STAIRS_PATH := "res://levels/liminal_64/batch_01/f02/F02GalleriesAndFireStairsComposite3D.gd"
const TRIM_WAYFINDING_PATH := "res://levels/liminal_64/batch_01/f02/F02TrimAndWayfindingComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_01/f02/F02LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_01/f02/F02AcousticsAndPortsComposite3D.gd"

@export_enum("A_Canonical", "B_ClockLockedStair", "C_ReversedLiminal") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			build_structure()

var _clock_locked: bool = false
var _reversed_direction: bool = false
var _pressure_tier: int = 1

func _init() -> void:
	name = "F02Structure3D"
	template_id = "f02"
	room_label = "帕特诺斯特循环电梯核心筒"
	structure_id = "F02"
	source_code = "S10-08"
	envelope_size = Vector3(12.0, 28.0, 12.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["ClockPulse", "PressureBus", "WaterBus"])
	reverb_tier = "REV_1"
	rt60_seconds = 1.5
	lot_size = 12
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_ClockLockedStair: CLK_LOCK 平层锁死成固定阶梯
			_clock_locked = true
			_reversed_direction = false
			_pressure_tier = 1
		2:
			# C_ReversedLiminal: P0 离合反转（左降右升）+ 3-4 层间异常湿泥灰厢
			_clock_locked = false
			_reversed_direction = true
			_pressure_tier = 0
		_:
			# A_Canonical: 正常左升右降离散步进
			_clock_locked = false
			_reversed_direction = false
			_pressure_tier = 1

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 1. 候梯厅逻辑 SmartFloorZone3D（赋 F02Materials.dark_terrazzo()，避开中央双联井道），确保 derive_lot() 返回可走格
	_build_lobby_logical_floors()

	# 2. 组装 F02 全部 7 个真实复合构件
	var comp_group := _ensure_group("Composites")

	var shaft := _instantiate_composite(SHAFT_CORE_PATH, "ShaftCore", comp_group)
	if shaft != null:
		_set_if_present(shaft, &"variant_mode", variant_mode)
		_call_rebuild(shaft)

	var machine_room := _instantiate_composite(MACHINE_ROOM_PATH, "DriveMachineRoom", comp_group)
	if machine_room != null:
		_set_if_present(machine_room, &"variant_mode", variant_mode)
		_set_if_present(machine_room, &"clock_locked", _clock_locked)
		_set_if_present(machine_room, &"reversed_direction", _reversed_direction)
		_call_rebuild(machine_room)

	var loop := _instantiate_composite(PATERNOSTER_LOOP_PATH, "PaternosterLoop", comp_group)
	if loop != null:
		_set_if_present(loop, &"variant_mode", variant_mode)
		_set_if_present(loop, &"clock_locked", _clock_locked)
		_set_if_present(loop, &"reversed_direction", _reversed_direction)
		_call_rebuild(loop)

	var galleries := _instantiate_composite(GALLERIES_STAIRS_PATH, "GalleriesAndFireStairs", comp_group)
	if galleries != null:
		_set_if_present(galleries, &"variant_mode", variant_mode)
		_call_rebuild(galleries)

	var trim := _instantiate_composite(TRIM_WAYFINDING_PATH, "TrimAndWayfinding", comp_group)
	if trim != null:
		_set_if_present(trim, &"variant_mode", variant_mode)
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
	add_anchor("spawn_entry", Vector3(6.0, 0.0, 2.0), "entry", "F02 North Lobby Entry (E0)")
	add_anchor("entry_south_e0", Vector3(6.0, 0.0, 10.0), "entry", "F02 South Lobby Entry (E0)")
	add_anchor("entry_north_e1", Vector3(6.0, 4.0, 2.0), "entry", "F02 North Gallery Entry (E1)")
	add_anchor("entry_north_e2", Vector3(6.0, 8.0, 2.0), "entry", "F02 North Office Entry (E2)")
	add_anchor("entry_pit_em1", Vector3(10.0, -4.0, 6.0), "entry", "F02 Lubrication Pit Entry (E-1)")
	add_stage_socket(Vector3(6.0, 0.0, 6.0))

	# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
	for node in _collect(func(n): return n.has_method("rebuild") and n != self):
		if not (node.get_parent() != null and node.get_parent().name == "Composites"):
			node.rebuild()
	_enforce_zero_placeholder_materials(self)

	# 5. 连接全部四总线与循环轿厢信号
	_wire_runtime_signals()

func _build_lobby_logical_floors() -> void:
	var terrazzo := Mat.dark_terrazzo()
	# 剪刀梯井口（与 F02GalleriesAndFireStairsComposite3D 的 cut_w / cut_e 一致）：
	# 西梯井 x 0.6..2.15、东梯井 x 9.85..11.4，沿 z 1.9..9.9 贯通。逻辑楼板必须避开，
	# 否则楼梯在楼板下净空 < 胶囊高度，步行被顶住。
	var west_well := Rect2(0.0, 1.9, 2.15, 8.0)
	var east_well := Rect2(9.85, 1.9, 2.0, 8.0)
	var specs: Array[Dictionary] = [
		{"name": "Floor_Em1_PitWalk_N", "x": 0.6, "y": -4.0, "z": 0.6, "w": 10.8, "d": 3.4, "room": "pit_walk_n"},
		{"name": "Floor_E0_Lobby_N", "x": 0.6, "y": 0.0, "z": 0.6, "w": 10.8, "d": 3.4, "room": "lobby_e0_n", "well": west_well},
		{"name": "Floor_E0_Lobby_S", "x": 0.6, "y": 0.0, "z": 8.0, "w": 10.8, "d": 3.4, "room": "lobby_e0_s", "well": west_well},
		{"name": "Floor_E1_Lobby_N", "x": 0.6, "y": 4.0, "z": 0.6, "w": 10.8, "d": 3.4, "room": "lobby_e1_n", "well": east_well},
		{"name": "Floor_E1_Lobby_S", "x": 0.6, "y": 4.0, "z": 8.0, "w": 10.8, "d": 3.4, "room": "lobby_e1_s", "well": east_well},
		{"name": "Floor_E2_Lobby_N", "x": 0.6, "y": 8.0, "z": 0.6, "w": 10.8, "d": 3.4, "room": "lobby_e2_n", "well": west_well},
	]
	for sp in specs:
		var x0 := float(sp["x"])
		var z0 := float(sp["z"])
		var rect := PackedVector2Array([
			Vector2(x0, z0),
			Vector2(x0 + float(sp["w"]), z0),
			Vector2(x0 + float(sp["w"]), z0 + float(sp["d"])),
			Vector2(x0, z0 + float(sp["d"])),
		])
		if sp.has("well"):
			var wr: Rect2 = sp["well"]
			var hole := PackedVector2Array([
				wr.position,
				Vector2(wr.end.x, wr.position.y),
				wr.end,
				Vector2(wr.position.x, wr.end.y),
			])
			var parts := Geometry2D.clip_polygons(rect, hole)
			if parts.size() == 1:
				# SmartFloorZone3D builds its upward top face / collision from the polygon winding; keep the
				# rectangle's winding after clipping (clip_polygons may flip it, which makes the floor one-sided).
				var clipped: PackedVector2Array = parts[0]
				if Geometry2D.is_polygon_clockwise(clipped) != Geometry2D.is_polygon_clockwise(rect):
					clipped.reverse()
				rect = clipped
		var fl := add_floor_poly(
			String(sp["name"]),
			float(sp["y"]),
			rect,
			0.5, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", terrazzo)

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
			mi.material_override = Mat.dark_terrazzo()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_paternoster_loop() -> Node3D:
	return get_node_or_null("Composites/PaternosterLoop") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("Composites/AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var loop := _get_paternoster_loop()
	if loop == null:
		return

	if loop.has_signal(&"loop_phase_changed"):
		var arity := _signal_arg_count(loop, &"loop_phase_changed")
		if arity == 3:
			var cb3 := Callable(self, &"_on_loop_phase_changed_3")
			if not loop.is_connected(&"loop_phase_changed", cb3):
				loop.connect(&"loop_phase_changed", cb3)
		elif arity == 2:
			var cb2 := Callable(self, &"_on_loop_phase_changed_2")
			if not loop.is_connected(&"loop_phase_changed", cb2):
				loop.connect(&"loop_phase_changed", cb2)
		else:
			var cb1 := Callable(self, &"_on_loop_phase_changed_1")
			if not loop.is_connected(&"loop_phase_changed", cb1):
				loop.connect(&"loop_phase_changed", cb1)

	if loop.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_loop_bus_output")
		if not loop.is_connected(&"bus_output_emitted", cb_bus):
			loop.connect(&"bus_output_emitted", cb_bus)

	if loop.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_loop_safety_pocket")
		if not loop.is_connected(&"safety_pocket_entered", cb_safe):
			loop.connect(&"safety_pocket_entered", cb_safe)

func _signal_arg_count(obj: Object, sig_name: StringName) -> int:
	for s in obj.get_signal_list():
		if StringName(s["name"]) == sig_name:
			var args: Array = s.get("args", [])
			return args.size()
	return 0

func apply_clock_pulse(pulse: String) -> void:
	if pulse == "CLK_LOCK":
		_clock_locked = true
	elif pulse == "CLK_UNLOCK":
		_clock_locked = false
	var loop := _get_paternoster_loop()
	if loop != null and loop.has_method(&"apply_clock_pulse"):
		loop.call(&"apply_clock_pulse", pulse)
	elif loop != null:
		_set_if_present(loop, &"clock_locked", _clock_locked)
		_call_rebuild(loop)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	_pressure_tier = clampi(tier, 0, 2)
	_reversed_direction = (_pressure_tier == 0)
	var loop := _get_paternoster_loop()
	if loop != null and loop.has_method(&"apply_pressure_bus"):
		loop.call(&"apply_pressure_bus", _pressure_tier)
	elif loop != null:
		_set_if_present(loop, &"reversed_direction", _reversed_direction)
		_call_rebuild(loop)
	_sync_ports_and_emit()

func _on_loop_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "PaternosterLoop"
	var phase := "IDLE"
	var step_idx := 0
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		step_idx = int(arg2)
	else:
		phase = String(arg0)
		step_idx = int(arg1)
	_dispatch_loop_phase(mover_id, phase, step_idx)

func _on_loop_phase_changed_2(phase: Variant, step_idx: Variant) -> void:
	_dispatch_loop_phase("PaternosterLoop", String(phase), int(step_idx))

func _on_loop_phase_changed_1(phase: Variant) -> void:
	_dispatch_loop_phase("PaternosterLoop", String(phase), 0)

func _dispatch_loop_phase(mover_id: String, phase: String, step_idx: int) -> void:
	var loop := _get_paternoster_loop()
	if loop != null:
		var lk: Variant = loop.get(&"clock_locked")
		if lk != null:
			_clock_locked = bool(lk)
		var rev: Variant = loop.get(&"reversed_direction")
		if rev != null:
			_reversed_direction = bool(rev)
	mechanical_state_changed.emit(mover_id, phase, step_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var result: Variant = aco.call(&"sync_ports_for_state", _clock_locked, _reversed_direction)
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

func _on_loop_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_loop_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
