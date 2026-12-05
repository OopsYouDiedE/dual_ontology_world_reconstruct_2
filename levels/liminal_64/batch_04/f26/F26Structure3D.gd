@tool
class_name F26Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F26 · 维多利亚公共浴场巨池（S05-07，Level 37，28x16x40m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F26GrandPoolAndTileColonnadeComposite3D       (GrandPoolAndColonnade)
##   2. F26GalleriesDivingTowerAndArchBridgeComposite3D (GalleriesAndArchBridge)
##   3. F26RetractablePoolBridgeAndWaterBusComposite3D (PoolBridgeAndWaterBus)
##   4. F26CornerRampsAndPoolStepsComposite3D         (CornerRampsAndSteps)
##   5. F26ArcadeRibsAndTilesMultiMeshComposite3D     (ArcadeRibsMultiMesh)
##   6. F26LightingAndAtmosphereComposite3D           (LightingAndAtmosphere)
##   7. F26AcousticsAndPortsComposite3D               (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_04/f26/F26Materials.gd")

const GRAND_POOL_PATH := "res://levels/liminal_64/batch_04/f26/F26GrandPoolAndTileColonnadeComposite3D.gd"
const GALLERIES_TOWER_PATH := "res://levels/liminal_64/batch_04/f26/F26GalleriesDivingTowerAndArchBridgeComposite3D.gd"
const POOL_BRIDGE_PATH := "res://levels/liminal_64/batch_04/f26/F26RetractablePoolBridgeAndWaterBusComposite3D.gd"
const CORNER_RAMPS_PATH := "res://levels/liminal_64/batch_04/f26/F26CornerRampsAndPoolStepsComposite3D.gd"
const ARCADE_RIBS_PATH := "res://levels/liminal_64/batch_04/f26/F26ArcadeRibsAndTilesMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_04/f26/F26LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_04/f26/F26AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "维多利亚公共浴场巨池"
@export var archetype_code: String = "S05-07"
@export var footprint_meters: Vector3 = Vector3(28.0, 16.0, 40.0)

@export_enum("A_Canonical", "B_DrainedFloorW0", "C_BacksuckedMistDrop") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("PoolBridgeAndWaterBus"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _water_tier: int = 2
var _bridge_slot: int = 1

func _init() -> void:
	name = "F26Structure3D"
	template_id = "f26"
	room_label = "维多利亚公共浴场巨池"
	structure_id = "F26"
	structure_name = "维多利亚公共浴场巨池"
	source_code = "S05-07"
	archetype_code = "S05-07"
	envelope_size = Vector3(28.0, 16.0, 40.0)
	footprint_meters = Vector3(28.0, 16.0, 40.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus"])
	reverb_tier = "REV_3"
	rt60_seconds = 5.6
	lot_size = 40
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("PoolBridgeAndWaterBus") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_DrainedFloorW0
			_water_tier = 0
			_bridge_slot = 0
		2:
			# C_BacksuckedMistDrop
			_water_tier = 1
			_bridge_slot = 1
		_:
			# A_Canonical
			_water_tier = 2
			_bridge_slot = 1

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("PoolBridgeAndWaterBus"):
		# 1. 巨池四向池畔回廊与二层看台逻辑 SmartFloorZone3D（赋 F26Materials.slate_poolside_tile()）
		_build_bathhouse_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var pool := _instantiate_composite(GRAND_POOL_PATH, "GrandPoolAndColonnade")
		if pool != null:
			_set_if_present(pool, &"variant_mode", variant_mode)
			_call_rebuild(pool)

		var galleries := _instantiate_composite(GALLERIES_TOWER_PATH, "GalleriesAndArchBridge")
		if galleries != null:
			_set_if_present(galleries, &"variant_mode", variant_mode)
			_call_rebuild(galleries)

		var bridge_bus := _instantiate_composite(POOL_BRIDGE_PATH, "PoolBridgeAndWaterBus")
		if bridge_bus != null:
			_sync_bridge_bus_node(bridge_bus)
			_call_rebuild(bridge_bus)

		var ramps := _instantiate_composite(CORNER_RAMPS_PATH, "CornerRampsAndSteps")
		if ramps != null:
			_set_if_present(ramps, &"variant_mode", variant_mode)
			_call_rebuild(ramps)

		var ribs := _instantiate_composite(ARCADE_RIBS_PATH, "ArcadeRibsMultiMesh")
		if ribs != null:
			_set_if_present(ribs, &"variant_mode", variant_mode)
			_call_rebuild(ribs)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(14.0, 0.0, 2.5), "entry", "F26 North Bathhouse Cloister Entry (E0)")
		add_anchor("entry_south_e0", Vector3(14.0, 0.0, 37.5), "entry", "F26 South Bathhouse Cloister Entry (E0)")
		add_anchor("entry_gallery_w", Vector3(2.5, 4.0, 20.0), "entry", "F26 West Spectator Gallery (E1)")
		add_anchor("entry_gallery_e", Vector3(25.5, 4.0, 20.0), "entry", "F26 East Spectator Gallery (E1)")
		add_stage_socket(Vector3(14.0, 0.0, 20.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与泳池伸缩桥/水位信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["GrandPoolAndColonnade", "GalleriesAndArchBridge", "CornerRampsAndSteps", "ArcadeRibsMultiMesh", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var bb := _get_pool_bridge_bus()
	if bb != null:
		_sync_bridge_bus_node(bb)
		_call_rebuild(bb)

func _sync_bridge_bus_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"bridge_slot", _bridge_slot)

func _build_bathhouse_logical_floors() -> void:
	var tile := Mat.slate_poolside_tile()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_PoolDeck_N", "x": 1.0, "y": 0.0, "z": 1.0, "w": 26.0, "d": 5.5, "room": "pool_deck_n"},
		{"name": "Floor_E0_PoolDeck_S", "x": 1.0, "y": 0.0, "z": 33.5, "w": 26.0, "d": 5.5, "room": "pool_deck_s"},
		{"name": "Floor_E0_PoolDeck_W", "x": 1.0, "y": 0.0, "z": 6.5, "w": 5.0, "d": 27.0, "room": "pool_deck_w"},
		{"name": "Floor_E0_PoolDeck_E", "x": 22.0, "y": 0.0, "z": 6.5, "w": 5.0, "d": 27.0, "room": "pool_deck_e"},
		{"name": "Floor_E1_Gallery_W", "x": 1.0, "y": 4.0, "z": 4.0, "w": 4.0, "d": 32.0, "room": "gallery_e1_w"},
		{"name": "Floor_E1_Gallery_E", "x": 23.0, "y": 4.0, "z": 4.0, "w": 4.0, "d": 32.0, "room": "gallery_e1_e"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", tile)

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
			mi.material_override = Mat.cream_glazed_tile()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_pool_bridge_bus() -> Node3D:
	return get_node_or_null("PoolBridgeAndWaterBus") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var bb := _get_pool_bridge_bus()
	if bb == null:
		return

	for sig_name in [&"pool_phase_changed", &"bridge_phase_changed", &"water_phase_changed", &"mechanism_phase_changed"]:
		if bb.has_signal(sig_name):
			var arity := _signal_arg_count(bb, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_bb_phase_changed_3")
				if not bb.is_connected(sig_name, cb3):
					bb.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_bb_phase_changed_2")
				if not bb.is_connected(sig_name, cb2):
					bb.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_bb_phase_changed_1")
				if not bb.is_connected(sig_name, cb1):
					bb.connect(sig_name, cb1)

	if bb.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_bb_bus_output")
		if not bb.is_connected(&"bus_output_emitted", cb_bus):
			bb.connect(&"bus_output_emitted", cb_bus)

	if bb.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_bb_safety_pocket")
		if not bb.is_connected(&"safety_pocket_entered", cb_safe):
			bb.connect(&"safety_pocket_entered", cb_safe)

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
	var bb := _get_pool_bridge_bus()
	if bb != null and bb.has_method(&"apply_water_bus"):
		bb.call(&"apply_water_bus", clamped)
		_refresh_cached_bb_state()
	elif bb != null:
		_water_tier = clamped
		_bridge_slot = 0 if clamped == 0 else 1
		_sync_bridge_bus_node(bb)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var bb := _get_pool_bridge_bus()
	if bb != null and bb.has_method(&"apply_pressure_bus"):
		bb.call(&"apply_pressure_bus", clamped)
		_refresh_cached_bb_state()
	elif bb != null:
		_bridge_slot = clampi(clamped, 0, 2)
		_sync_bridge_bus_node(bb)
	_sync_ports_and_emit()

func _refresh_cached_bb_state() -> void:
	var bb := _get_pool_bridge_bus()
	if bb == null:
		return
	var wt: Variant = bb.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var bs: Variant = bb.get(&"bridge_slot")
	if bs != null:
		_bridge_slot = int(bs)

func _on_bb_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "PoolBridgeAndWaterBus"
	var phase := "IDLE"
	var tier_idx := _bridge_slot
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_bb_phase(mover_id, phase, tier_idx)

func _on_bb_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_bb_phase("PoolBridgeAndWaterBus", str(phase), int(tier_idx))

func _on_bb_phase_changed_1(phase: Variant) -> void:
	_dispatch_bb_phase("PoolBridgeAndWaterBus", str(phase), _bridge_slot)

func _dispatch_bb_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_bb_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 2:
		result = aco.call(&"sync_ports_for_state", _water_tier, _bridge_slot)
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

func _on_bb_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_bb_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
