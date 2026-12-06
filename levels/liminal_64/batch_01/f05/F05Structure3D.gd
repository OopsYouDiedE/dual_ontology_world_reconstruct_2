@tool
class_name F05Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F05 · 矿井提升井架与科佩双笼对重井（S06-09，20x36x32m）总装与四总线信号路由。
## 组装全部 7 个真实复合构件（零占位）：
##   1. F05HeadframeAndShaftComposite3D          (HeadframeAndShaft)
##   2. F05HoistHouseAndRailsComposite3D         (HoistHouseAndRails)
##   3. F05KoepeDualCageComposite3D              (KoepeDualCage)
##   4. F05CatwalksAndEmergencyInclineComposite3D(CatwalksAndEmergencyIncline)
##   5. F05TrimAndWayfindingComposite3D          (TrimAndWayfinding)
##   6. F05LightingAndAtmosphereComposite3D      (LightingAndAtmosphere)
##   7. F05AcousticsAndPortsComposite3D          (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_01/f05/F05Materials.gd")

const HEADFRAME_PATH := "res://levels/liminal_64/batch_01/f05/F05HeadframeAndShaftComposite3D.gd"
const HOIST_HOUSE_PATH := "res://levels/liminal_64/batch_01/f05/F05HoistHouseAndRailsComposite3D.gd"
const KOEPE_CAGE_PATH := "res://levels/liminal_64/batch_01/f05/F05KoepeDualCageComposite3D.gd"
const CATWALKS_INCLINE_PATH := "res://levels/liminal_64/batch_01/f05/F05CatwalksAndEmergencyInclineComposite3D.gd"
const TRIM_WAYFINDING_PATH := "res://levels/liminal_64/batch_01/f05/F05TrimAndWayfindingComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_01/f05/F05LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_01/f05/F05AcousticsAndPortsComposite3D.gd"

@export_enum("A_Canonical", "B_WaterBallastL3", "C_MidShaftTransfer") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			build_structure()

var _cage_a_level: int = 0
var _cage_b_level: int = 3
var _water_tier: int = 0
var _pressure_tier: int = 1
var _mid_transfer_open: bool = false

func _init() -> void:
	name = "F05Structure3D"
	template_id = "f05"
	room_label = "矿井提升井架与科佩双笼对重井"
	structure_id = "F05"
	source_code = "S06-09"
	envelope_size = Vector3(20.0, 36.0, 32.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus", "ClockPulse"])
	reverb_tier = "REV_2"
	rt60_seconds = 2.5
	lot_size = 32
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_WaterBallastL3: W2 配重满升 A=L3 / B=L0
			_cage_a_level = 3
			_cage_b_level = 0
			_water_tier = 2
			_pressure_tier = 1
			_mid_transfer_open = false
		2:
			# C_MidShaftTransfer: P3 中层错车 L1/L2 开放井中换乘桥与副笼门解锁
			_cage_a_level = 1
			_cage_b_level = 2
			_water_tier = 0
			_pressure_tier = 3
			_mid_transfer_open = true
		_:
			# A_Canonical: 常规 L0/L3
			_cage_a_level = 0
			_cage_b_level = 3
			_water_tier = 0
			_pressure_tier = 1
			_mid_transfer_open = false

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 1. 出车厅、马头门与卷扬机房逻辑 SmartFloorZone3D（赋 F05Materials.concrete_deck()，避开双笼井筒空腔）
	_build_shaft_logical_floors()

	# 2. 组装 F05 全部 7 个真实复合构件
	var comp_group := _ensure_group("Composites")

	var headframe := _instantiate_composite(HEADFRAME_PATH, "HeadframeAndShaft", comp_group)
	if headframe != null:
		_set_if_present(headframe, &"variant_mode", variant_mode)
		_call_rebuild(headframe)

	var hoist_house := _instantiate_composite(HOIST_HOUSE_PATH, "HoistHouseAndRails", comp_group)
	if hoist_house != null:
		_set_if_present(hoist_house, &"variant_mode", variant_mode)
		_call_rebuild(hoist_house)

	var cages := _instantiate_composite(KOEPE_CAGE_PATH, "KoepeDualCage", comp_group)
	if cages != null:
		_set_if_present(cages, &"variant_mode", variant_mode)
		_set_if_present(cages, &"cage_a_level", _cage_a_level)
		_set_if_present(cages, &"cage_b_level", _cage_b_level)
		_set_if_present(cages, &"water_tier", _water_tier)
		_set_if_present(cages, &"pressure_tier", _pressure_tier)
		_set_if_present(cages, &"mid_transfer_open", _mid_transfer_open)
		_call_rebuild(cages)

	var catwalks := _instantiate_composite(CATWALKS_INCLINE_PATH, "CatwalksAndEmergencyIncline", comp_group)
	if catwalks != null:
		_set_if_present(catwalks, &"variant_mode", variant_mode)
		_set_if_present(catwalks, &"mid_transfer_open", _mid_transfer_open)
		_call_rebuild(catwalks)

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
	add_anchor("spawn_entry", Vector3(10.0, 0.0, 2.5), "entry", "F05 North Collar Haulage Entry (E0)")
	add_anchor("entry_engine_house", Vector3(10.0, 0.0, 29.5), "entry", "F05 South Koepe Engine House Entry (E0)")
	add_anchor("entry_trestle_w", Vector3(2.0, 4.0, 16.0), "entry", "F05 West Trestle Landing (E1)")
	add_anchor("entry_trestle_e", Vector3(18.0, 8.0, 16.0), "entry", "F05 East Trestle Landing (E2)")
	add_anchor("pit_bottom_station", Vector3(10.0, -4.0, 6.0), "landmark", "F05 Underground Pit-Bottom Station (E-1)")
	add_stage_socket(Vector3(10.0, 0.0, 16.0))

	# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
	for node in _collect(func(n): return n.has_method("rebuild") and n != self):
		if not (node.get_parent() != null and node.get_parent().name == "Composites"):
			node.rebuild()
	_enforce_zero_placeholder_materials(self)

	# 5. 连接全部四总线与提升罐笼信号
	_wire_runtime_signals()

func _build_shaft_logical_floors() -> void:
	var deck := Mat.concrete_deck()
	var specs: Array[Dictionary] = [
		{"name": "Floor_Em1_PitStation_N", "x": 1.0, "y": -4.0, "z": 1.0, "w": 18.0, "d": 10.5, "room": "pit_station_n"},
		{"name": "Floor_E0_CollarHall_N", "x": 1.0, "y": 0.0, "z": 1.0, "w": 18.0, "d": 10.5, "room": "collar_hall_n"},
		# 西侧应急斜井（Incline_03，x 1.4..3.0，z 19..28 自 0m 下行到 -4m）穿过 E0 楼板：
		# 楼板在 x < 3.4、z 19..27.8 处开洞（与 Surface_E0 环的 WestLand 垫板切口一致），
		# 否则斜井上方只剩 <1.38m 净空，真实玩家下不去 E-1 坑底站。
		{"name": "Floor_E0_EngineHouse_S", "x": 3.4, "y": 0.0, "z": 20.5, "w": 15.6, "d": 10.5, "room": "engine_house_s"},
		{"name": "Floor_E0_EngineHouse_SW", "x": 1.0, "y": 0.0, "z": 27.8, "w": 2.4, "d": 3.2, "room": "engine_house_sw_landing"},
		{"name": "Floor_E0_SideWalk_W", "x": 1.0, "y": 0.0, "z": 11.5, "w": 4.5, "d": 7.5, "room": "side_walk_w"},
		{"name": "Floor_E0_SideWalk_W2", "x": 3.4, "y": 0.0, "z": 19.0, "w": 2.1, "d": 1.5, "room": "side_walk_w2"},
		{"name": "Floor_E0_SideWalk_E", "x": 14.5, "y": 0.0, "z": 11.5, "w": 4.5, "d": 9.0, "room": "side_walk_e"},
		{"name": "Floor_E1_TrestleDeck_W", "x": 1.0, "y": 4.0, "z": 10.0, "w": 4.5, "d": 12.0, "room": "trestle_e1_w"},
		{"name": "Floor_E2_TrestleDeck_E", "x": 14.5, "y": 8.0, "z": 10.0, "w": 4.5, "d": 12.0, "room": "trestle_e2_e"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.5, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", deck)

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
			mi.material_override = Mat.concrete_deck()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_koepe_cages() -> Node3D:
	return get_node_or_null("Composites/KoepeDualCage") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("Composites/AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var cages := _get_koepe_cages()
	if cages == null:
		return

	if cages.has_signal(&"hoist_phase_changed"):
		var arity := _signal_arg_count(cages, &"hoist_phase_changed")
		if arity == 3:
			var cb3 := Callable(self, &"_on_hoist_phase_changed_3")
			if not cages.is_connected(&"hoist_phase_changed", cb3):
				cages.connect(&"hoist_phase_changed", cb3)
		elif arity == 2:
			var cb2 := Callable(self, &"_on_hoist_phase_changed_2")
			if not cages.is_connected(&"hoist_phase_changed", cb2):
				cages.connect(&"hoist_phase_changed", cb2)
		else:
			var cb1 := Callable(self, &"_on_hoist_phase_changed_1")
			if not cages.is_connected(&"hoist_phase_changed", cb1):
				cages.connect(&"hoist_phase_changed", cb1)

	if cages.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_hoist_bus_output")
		if not cages.is_connected(&"bus_output_emitted", cb_bus):
			cages.connect(&"bus_output_emitted", cb_bus)

	if cages.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_hoist_safety_pocket")
		if not cages.is_connected(&"safety_pocket_entered", cb_safe):
			cages.connect(&"safety_pocket_entered", cb_safe)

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
	_water_tier = clampi(tier, 0, 3)
	var cages := _get_koepe_cages()
	if cages != null and cages.has_method(&"apply_water_bus"):
		cages.call(&"apply_water_bus", _water_tier)
		_refresh_cached_hoist_state()
	elif cages != null:
		if _water_tier >= 2:
			_cage_a_level = 3
			_cage_b_level = 0
			_mid_transfer_open = false
		_set_if_present(cages, &"water_tier", _water_tier)
		_set_if_present(cages, &"cage_a_level", _cage_a_level)
		_set_if_present(cages, &"cage_b_level", _cage_b_level)
		_call_rebuild(cages)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	_pressure_tier = clampi(tier, 0, 3)
	var cages := _get_koepe_cages()
	if cages != null and cages.has_method(&"apply_pressure_bus"):
		cages.call(&"apply_pressure_bus", _pressure_tier)
		_refresh_cached_hoist_state()
	elif cages != null:
		if _pressure_tier >= 3:
			_cage_a_level = 1
			_cage_b_level = 2
			_mid_transfer_open = true
		_set_if_present(cages, &"pressure_tier", _pressure_tier)
		_set_if_present(cages, &"cage_a_level", _cage_a_level)
		_set_if_present(cages, &"cage_b_level", _cage_b_level)
		_set_if_present(cages, &"mid_transfer_open", _mid_transfer_open)
		_call_rebuild(cages)
	_sync_ports_and_emit()

func _refresh_cached_hoist_state() -> void:
	var cages := _get_koepe_cages()
	if cages == null:
		return
	var la: Variant = cages.get(&"cage_a_level")
	if la != null:
		_cage_a_level = int(la)
	var lb: Variant = cages.get(&"cage_b_level")
	if lb != null:
		_cage_b_level = int(lb)
	var mt: Variant = cages.get(&"mid_transfer_open")
	if mt != null:
		_mid_transfer_open = bool(mt)

func _on_hoist_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "KoepeDualCage"
	var phase := "IDLE"
	var tier_idx := _cage_a_level
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_hoist_phase(mover_id, phase, tier_idx)

func _on_hoist_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_hoist_phase("KoepeDualCage", String(phase), int(tier_idx))

func _on_hoist_phase_changed_1(phase: Variant) -> void:
	_dispatch_hoist_phase("KoepeDualCage", String(phase), _cage_a_level)

func _dispatch_hoist_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_hoist_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _cage_a_level, _cage_b_level, _mid_transfer_open)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _cage_a_level, _mid_transfer_open)
	else:
		result = aco.call(&"sync_ports_for_state", _cage_a_level)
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

func _on_hoist_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_hoist_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
