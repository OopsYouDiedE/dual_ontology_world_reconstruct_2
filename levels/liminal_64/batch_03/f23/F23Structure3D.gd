@tool
class_name F23Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F23 · 林下干涸峡谷与巨树倒木独木桥（S09-09，28x16x40m，吸收 S09-02）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F23CanyonWallsAndDryRiverbedComposite3D (CanyonWallsAndRiverbed)
##   2. F23GiantTreesAndRootHollowsComposite3D  (GiantTreesAndHollows)
##   3. F23FallenLogBridgeAndTorrentComposite3D (FallenLogAndTorrent)
##   4. F23RockStairsAndBoardwalksComposite3D   (RockStairsAndBoardwalks)
##   5. F23ForestCanopyMultiMeshComposite3D     (ForestCanopyMultiMesh)
##   6. F23LightingAndAtmosphereComposite3D     (LightingAndAtmosphere)
##   7. F23AcousticsAndPortsComposite3D         (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_03/f23/F23Materials.gd")

const CANYON_WALLS_PATH := "res://levels/liminal_64/batch_03/f23/F23CanyonWallsAndDryRiverbedComposite3D.gd"
const GIANT_TREES_PATH := "res://levels/liminal_64/batch_03/f23/F23GiantTreesAndRootHollowsComposite3D.gd"
const FALLEN_LOG_PATH := "res://levels/liminal_64/batch_03/f23/F23FallenLogBridgeAndTorrentComposite3D.gd"
const ROCK_STAIRS_PATH := "res://levels/liminal_64/batch_03/f23/F23RockStairsAndBoardwalksComposite3D.gd"
const FOREST_CANOPY_PATH := "res://levels/liminal_64/batch_03/f23/F23ForestCanopyMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_03/f23/F23LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_03/f23/F23AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "林下干涸峡谷与巨树倒木独木桥"
@export var archetype_code: String = "S09-09"
@export var footprint_meters: Vector3 = Vector3(28.0, 16.0, 40.0)

@export_enum("A_Canonical", "B_FlashFloodM2", "C_SnappedLogHollow") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("FallenLogAndTorrent"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _log_slot: int = 0
var _water_tier: int = 0

func _init() -> void:
	name = "F23Structure3D"
	template_id = "f23"
	room_label = "林下干涸峡谷与巨树倒木独木桥"
	structure_id = "F23"
	structure_name = "林下干涸峡谷与巨树倒木独木桥"
	source_code = "S09-09"
	archetype_code = "S09-09"
	envelope_size = Vector3(28.0, 16.0, 40.0)
	footprint_meters = Vector3(28.0, 16.0, 40.0)
	base_elevation = -8.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus"])
	reverb_tier = "REV_0"
	rt60_seconds = 0.8
	lot_size = 40
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("FallenLogAndTorrent") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_FlashFloodM2
			_log_slot = 2
			_water_tier = 3
		2:
			# C_SnappedLogHollow
			_log_slot = 0
			_water_tier = 0
		_:
			# A_Canonical
			_log_slot = 0
			_water_tier = 0

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("FallenLogAndTorrent"):
		# 1. 两岸林缘崖台与谷底干涸河床逻辑 SmartFloorZone3D（赋 F23Materials.cobble_riverbed()）
		_build_canyon_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var canyon := _instantiate_composite(CANYON_WALLS_PATH, "CanyonWallsAndRiverbed")
		if canyon != null:
			_set_if_present(canyon, &"variant_mode", variant_mode)
			_call_rebuild(canyon)

		var trees := _instantiate_composite(GIANT_TREES_PATH, "GiantTreesAndHollows")
		if trees != null:
			_set_if_present(trees, &"variant_mode", variant_mode)
			_call_rebuild(trees)

		var log_bus := _instantiate_composite(FALLEN_LOG_PATH, "FallenLogAndTorrent")
		if log_bus != null:
			_sync_log_node(log_bus)
			_call_rebuild(log_bus)

		var stairs := _instantiate_composite(ROCK_STAIRS_PATH, "RockStairsAndBoardwalks")
		if stairs != null:
			_set_if_present(stairs, &"variant_mode", variant_mode)
			_call_rebuild(stairs)

		var canopy := _instantiate_composite(FOREST_CANOPY_PATH, "ForestCanopyMultiMesh")
		if canopy != null:
			_set_if_present(canopy, &"variant_mode", variant_mode)
			_call_rebuild(canopy)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(2.5, 4.0, 20.0), "entry", "F23 West Forest Rim Entry (E1)")
		add_anchor("entry_rim_e", Vector3(25.5, 4.0, 20.0), "entry", "F23 East Forest Rim Entry (E1)")
		add_anchor("entry_gorge_n", Vector3(14.0, -8.0, 3.0), "entry", "F23 North Dry Gorge Culvert (E-2)")
		add_anchor("entry_gorge_s", Vector3(14.0, -8.0, 37.0), "entry", "F23 South Dry Gorge Culvert (E-2)")
		add_stage_socket(Vector3(14.0, 4.0, 20.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与倒木独木桥信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["CanyonWallsAndRiverbed", "GiantTreesAndHollows", "RockStairsAndBoardwalks", "ForestCanopyMultiMesh", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var log_bus := _get_fallen_log()
	if log_bus != null:
		_sync_log_node(log_bus)
		_call_rebuild(log_bus)

func _sync_log_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"log_slot", _log_slot)
	_set_if_present(node, &"water_tier", _water_tier)

func _build_canyon_logical_floors() -> void:
	var cobble := Mat.cobble_riverbed()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E1_ForestRim_W", "x": 0.5, "y": 4.0, "z": 1.0, "w": 6.5, "d": 38.0, "room": "forest_rim_w"},
		{"name": "Floor_E1_ForestRim_E", "x": 21.0, "y": 4.0, "z": 1.0, "w": 6.5, "d": 38.0, "room": "forest_rim_e"},
		{"name": "Floor_Em2_DryRiverbed", "x": 9.0, "y": -8.0, "z": 1.0, "w": 10.0, "d": 38.0, "room": "dry_riverbed"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", cobble)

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
			mi.material_override = Mat.wet_canyon_rock()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_fallen_log() -> Node3D:
	return get_node_or_null("FallenLogAndTorrent") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var fl := _get_fallen_log()
	if fl == null:
		return

	for sig_name in [&"log_phase_changed", &"torrent_phase_changed", &"bridge_phase_changed", &"mechanism_phase_changed"]:
		if fl.has_signal(sig_name):
			var arity := _signal_arg_count(fl, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_fl_phase_changed_3")
				if not fl.is_connected(sig_name, cb3):
					fl.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_fl_phase_changed_2")
				if not fl.is_connected(sig_name, cb2):
					fl.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_fl_phase_changed_1")
				if not fl.is_connected(sig_name, cb1):
					fl.connect(sig_name, cb1)

	if fl.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_fl_bus_output")
		if not fl.is_connected(&"bus_output_emitted", cb_bus):
			fl.connect(&"bus_output_emitted", cb_bus)

	if fl.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_fl_safety_pocket")
		if not fl.is_connected(&"safety_pocket_entered", cb_safe):
			fl.connect(&"safety_pocket_entered", cb_safe)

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
	var fl := _get_fallen_log()
	if fl != null and fl.has_method(&"apply_water_bus"):
		fl.call(&"apply_water_bus", clamped)
		_refresh_cached_fl_state()
	elif fl != null:
		_water_tier = clamped
		_log_slot = 2 if clamped >= 3 else (1 if clamped == 2 else 0)
		_sync_log_node(fl)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var fl := _get_fallen_log()
	if fl != null and fl.has_method(&"apply_pressure_bus"):
		fl.call(&"apply_pressure_bus", clamped)
		_refresh_cached_fl_state()
	elif fl != null:
		_log_slot = clampi(clamped, 0, 2)
		_sync_log_node(fl)
	_sync_ports_and_emit()

func _refresh_cached_fl_state() -> void:
	var fl := _get_fallen_log()
	if fl == null:
		return
	var ls: Variant = fl.get(&"log_slot")
	if ls != null:
		_log_slot = int(ls)
	var wt: Variant = fl.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)

func _on_fl_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "FallenLogAndTorrent"
	var phase := "IDLE"
	var tier_idx := _log_slot
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_fl_phase(mover_id, phase, tier_idx)

func _on_fl_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_fl_phase("FallenLogAndTorrent", str(phase), int(tier_idx))

func _on_fl_phase_changed_1(phase: Variant) -> void:
	_dispatch_fl_phase("FallenLogAndTorrent", str(phase), _log_slot)

func _dispatch_fl_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_fl_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 2:
		result = aco.call(&"sync_ports_for_state", _log_slot, _water_tier)
	else:
		result = aco.call(&"sync_ports_for_state", _log_slot)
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

func _on_fl_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_fl_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
