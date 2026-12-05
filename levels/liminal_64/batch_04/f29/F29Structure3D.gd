@tool
class_name F29Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F29 · 地下氨冷库与亚稳态冰窖腔室（S06-08，24x12x28m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F29InsulatedVaultAndIceChamberComposite3D (InsulatedVaultAndChamber)
##   2. F29CompressorRoomAndCondenserCoilsComposite3D (CompressorAndCoils)
##   3. F29MetastableIceAndAirlockDoorComposite3D (MetastableIceAndDoor)
##   4. F29CorkBypassRampsAndCatwalksComposite3D  (CorkRampsAndCatwalks)
##   5. F29AmmoniaPipesAndIciclesMultiMeshComposite3D (AmmoniaPipesMultiMesh)
##   6. F29LightingAndAtmosphereComposite3D       (LightingAndAtmosphere)
##   7. F29AcousticsAndPortsComposite3D           (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_04/f29/F29Materials.gd")

const INSULATED_VAULT_PATH := "res://levels/liminal_64/batch_04/f29/F29InsulatedVaultAndIceChamberComposite3D.gd"
const COMPRESSOR_COILS_PATH := "res://levels/liminal_64/batch_04/f29/F29CompressorRoomAndCondenserCoilsComposite3D.gd"
const METASTABLE_ICE_PATH := "res://levels/liminal_64/batch_04/f29/F29MetastableIceAndAirlockDoorComposite3D.gd"
const CORK_RAMPS_PATH := "res://levels/liminal_64/batch_04/f29/F29CorkBypassRampsAndCatwalksComposite3D.gd"
const AMMONIA_PIPES_PATH := "res://levels/liminal_64/batch_04/f29/F29AmmoniaPipesAndIciclesMultiMeshComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_04/f29/F29LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_04/f29/F29AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "地下氨冷库与亚稳态冰窖腔室"
@export var archetype_code: String = "S06-08"
@export var footprint_meters: Vector3 = Vector3(24.0, 12.0, 28.0)

@export_enum("A_Canonical", "B_FlashFreezeW3P3", "C_BlueFlameShatter") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("MetastableIceAndDoor"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _water_tier: int = 1
var _ice_phase: int = 1
var _door_open: int = 1

func _init() -> void:
	name = "F29Structure3D"
	template_id = "f29"
	room_label = "地下氨冷库与亚稳态冰窖腔室"
	structure_id = "F29"
	structure_name = "地下氨冷库与亚稳态冰窖腔室"
	source_code = "S06-08"
	archetype_code = "S06-08"
	envelope_size = Vector3(24.0, 12.0, 28.0)
	footprint_meters = Vector3(24.0, 12.0, 28.0)
	base_elevation = -8.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus"])
	reverb_tier = "REV_1"
	rt60_seconds = 1.5
	lot_size = 28
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("MetastableIceAndDoor") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_FlashFreezeW3P3
			_water_tier = 3
			_ice_phase = 2
			_door_open = 0
		2:
			# C_BlueFlameShatter
			_water_tier = 0
			_ice_phase = 0
			_door_open = 1
		_:
			# A_Canonical
			_water_tier = 1
			_ice_phase = 1
			_door_open = 1

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("MetastableIceAndDoor"):
		# 1. 冰窖主厅、压缩机房与软木隔热旁路逻辑 SmartFloorZone3D（赋 F29Materials.wet_cold_basalt_floor()）
		_build_coldstore_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var vault := _instantiate_composite(INSULATED_VAULT_PATH, "InsulatedVaultAndChamber")
		if vault != null:
			_set_if_present(vault, &"variant_mode", variant_mode)
			_call_rebuild(vault)

		var compressor := _instantiate_composite(COMPRESSOR_COILS_PATH, "CompressorAndCoils")
		if compressor != null:
			_set_if_present(compressor, &"variant_mode", variant_mode)
			_call_rebuild(compressor)

		var ice_door := _instantiate_composite(METASTABLE_ICE_PATH, "MetastableIceAndDoor")
		if ice_door != null:
			_sync_ice_door_node(ice_door)
			_call_rebuild(ice_door)

		var ramps := _instantiate_composite(CORK_RAMPS_PATH, "CorkRampsAndCatwalks")
		if ramps != null:
			_set_if_present(ramps, &"variant_mode", variant_mode)
			_call_rebuild(ramps)

		var pipes := _instantiate_composite(AMMONIA_PIPES_PATH, "AmmoniaPipesMultiMesh")
		if pipes != null:
			_set_if_present(pipes, &"variant_mode", variant_mode)
			_call_rebuild(pipes)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(12.0, -4.0, 2.5), "entry", "F29 North Airlock Entry (E-1)")
		add_anchor("entry_south_em1", Vector3(12.0, -4.0, 25.5), "entry", "F29 South Cold Storage Entry (E-1)")
		add_anchor("entry_compressor_w", Vector3(2.5, -4.0, 14.0), "entry", "F29 West Ammonia Compressor Room (E-1)")
		add_anchor("entry_catwalk_e", Vector3(21.5, 0.0, 14.0), "entry", "F29 East Cork Bypass Catwalk (E0)")
		add_stage_socket(Vector3(12.0, -4.0, 14.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与亚稳态冰窖/气闸门信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["InsulatedVaultAndChamber", "CompressorAndCoils", "CorkRampsAndCatwalks", "AmmoniaPipesMultiMesh", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var ice := _get_ice_door()
	if ice != null:
		_sync_ice_door_node(ice)
		_call_rebuild(ice)

func _sync_ice_door_node(node: Node3D) -> void:
	_set_if_present(node, &"variant_mode", variant_mode)
	_set_if_present(node, &"water_tier", _water_tier)
	_set_if_present(node, &"ice_phase", _ice_phase)
	_set_if_present(node, &"door_open", _door_open)

func _build_coldstore_logical_floors() -> void:
	var basalt := Mat.wet_cold_basalt_floor()
	var specs: Array[Dictionary] = [
		{"name": "Floor_Em1_IceVaultMain", "x": 1.0, "y": -4.0, "z": 1.0, "w": 22.0, "d": 26.0, "room": "ice_vault_em1"},
		{"name": "Floor_E0_CorkBypass_E", "x": 18.0, "y": 0.0, "z": 2.0, "w": 5.0, "d": 24.0, "room": "cork_bypass_e0"},
		{"name": "Floor_E0_CondenserWalk_W", "x": 1.0, "y": 0.0, "z": 2.0, "w": 4.5, "d": 24.0, "room": "condenser_walk_e0"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.6, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", basalt)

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
			mi.material_override = Mat.frosted_plaster_wall()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_ice_door() -> Node3D:
	return get_node_or_null("MetastableIceAndDoor") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var ice := _get_ice_door()
	if ice == null:
		return

	for sig_name in [&"ice_phase_changed", &"door_phase_changed", &"freeze_phase_changed", &"mechanism_phase_changed"]:
		if ice.has_signal(sig_name):
			var arity := _signal_arg_count(ice, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_ice_phase_changed_3")
				if not ice.is_connected(sig_name, cb3):
					ice.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_ice_phase_changed_2")
				if not ice.is_connected(sig_name, cb2):
					ice.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_ice_phase_changed_1")
				if not ice.is_connected(sig_name, cb1):
					ice.connect(sig_name, cb1)

	if ice.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_ice_bus_output")
		if not ice.is_connected(&"bus_output_emitted", cb_bus):
			ice.connect(&"bus_output_emitted", cb_bus)

	if ice.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_ice_safety_pocket")
		if not ice.is_connected(&"safety_pocket_entered", cb_safe):
			ice.connect(&"safety_pocket_entered", cb_safe)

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
	var ice := _get_ice_door()
	if ice != null and ice.has_method(&"apply_water_bus"):
		ice.call(&"apply_water_bus", clamped)
		_refresh_cached_ice_state()
	elif ice != null:
		_water_tier = clamped
		_ice_phase = 2 if clamped >= 3 else (1 if clamped >= 1 else 0)
		_sync_ice_door_node(ice)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var ice := _get_ice_door()
	if ice != null and ice.has_method(&"apply_pressure_bus"):
		ice.call(&"apply_pressure_bus", clamped)
		_refresh_cached_ice_state()
	elif ice != null:
		_door_open = 0 if clamped >= 3 else 1
		_ice_phase = 2 if (clamped >= 3 and _water_tier >= 2) else _ice_phase
		_sync_ice_door_node(ice)
	_sync_ports_and_emit()

func _refresh_cached_ice_state() -> void:
	var ice := _get_ice_door()
	if ice == null:
		return
	var wt: Variant = ice.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var ip: Variant = ice.get(&"ice_phase")
	if ip != null:
		_ice_phase = int(ip)
	var dp: Variant = ice.get(&"door_open")
	if dp != null:
		_door_open = int(dp)

func _on_ice_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "MetastableIceAndDoor"
	var phase := "IDLE"
	var tier_idx := _ice_phase
	if arg0 is String and arg1 is String:
		mover_id = str(arg0)
		phase = str(arg1)
		tier_idx = int(arg2)
	else:
		phase = str(arg0)
		tier_idx = int(arg1)
	_dispatch_ice_phase(mover_id, phase, tier_idx)

func _on_ice_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_ice_phase("MetastableIceAndDoor", str(phase), int(tier_idx))

func _on_ice_phase_changed_1(phase: Variant) -> void:
	_dispatch_ice_phase("MetastableIceAndDoor", str(phase), _ice_phase)

func _dispatch_ice_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_ice_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _water_tier, _ice_phase, _door_open)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _ice_phase, _door_open)
	else:
		result = aco.call(&"sync_ports_for_state", _ice_phase)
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

func _on_ice_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_ice_safety_pocket(arg1: Variant, arg2: Variant = null) -> void:
	var pocket_id := str(arg1)
	var body := arg2 as Node3D if arg2 is Node3D else null
	safety_pocket_triggered.emit(pocket_id, body)
