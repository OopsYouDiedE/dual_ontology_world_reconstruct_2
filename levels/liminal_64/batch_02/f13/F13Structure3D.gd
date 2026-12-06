@tool
class_name F13Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F13 · 木构过山车排架空腔（S02-07，48x20x24m）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F13TrestleShellAndTrackComposite3D       (TrestleShellAndTrack)
##   2. F13StationFloorAndPitComposite3D         (StationFloorAndPit)
##   3. F13RatchetCartAndSpringboardComposite3D  (RatchetCartAndBus)
##   4. F13CatwalksLiftRampAndBridgesComposite3D (CatwalksAndBridges)
##   5. F13TimberMultiMeshAndSignageComposite3D  (TimberMultiMeshAndSignage)
##   6. F13LightingAndAtmosphereComposite3D      (LightingAndAtmosphere)
##   7. F13AcousticsAndPortsComposite3D          (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_02/f13/F13Materials.gd")

const TRESTLE_SHELL_PATH := "res://levels/liminal_64/batch_02/f13/F13TrestleShellAndTrackComposite3D.gd"
const STATION_FLOOR_PATH := "res://levels/liminal_64/batch_02/f13/F13StationFloorAndPitComposite3D.gd"
const RATCHET_CART_PATH := "res://levels/liminal_64/batch_02/f13/F13RatchetCartAndSpringboardComposite3D.gd"
const CATWALKS_BRIDGES_PATH := "res://levels/liminal_64/batch_02/f13/F13CatwalksLiftRampAndBridgesComposite3D.gd"
const TIMBER_MULTIMESH_PATH := "res://levels/liminal_64/batch_02/f13/F13TimberMultiMeshAndSignageComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_02/f13/F13LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_02/f13/F13AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "木构过山车排架空腔"
@export var archetype_code: String = "S02-07"
@export var footprint_meters: Vector3 = Vector3(48.0, 20.0, 24.0)

@export_enum("A_Canonical", "B_RatchetCartAtT4", "C_JammedCartBrokenCatwalk") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("RatchetCartAndBus"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _cart_slot: int = 0
var _springboard_extended: bool = false
var _cart_locked: bool = false

func _init() -> void:
	name = "F13Structure3D"
	template_id = "f13"
	room_label = "木构过山车排架空腔"
	structure_id = "F13"
	structure_name = "木构过山车排架空腔"
	source_code = "S02-07"
	archetype_code = "S02-07"
	envelope_size = Vector3(48.0, 20.0, 24.0)
	footprint_meters = Vector3(48.0, 20.0, 24.0)
	base_elevation = 0.0
	connected_buses = PackedStringArray(["ClockPulse", "PressureBus", "WaterBus", "OpticPulse"])
	reverb_tier = "REV_1"
	rt60_seconds = 1.6
	lot_size = 48
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("RatchetCartAndBus") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_RatchetCartAtT4
			_cart_slot = 4
			_springboard_extended = true
			_cart_locked = true
		2:
			# C_JammedCartBrokenCatwalk
			_cart_slot = 2
			_springboard_extended = false
			_cart_locked = true
		_:
			# A_Canonical
			_cart_slot = 0
			_springboard_extended = false
			_cart_locked = false

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("RatchetCartAndBus"):
		# 1. 排架底层主通廊与检修栈道逻辑 SmartFloorZone3D（赋 F13Materials.gray_pine_catwalk()）
		_build_trestle_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var shell := _instantiate_composite(TRESTLE_SHELL_PATH, "TrestleShellAndTrack")
		if shell != null:
			_set_if_present(shell, &"variant_mode", variant_mode)
			_call_rebuild(shell)

		var station := _instantiate_composite(STATION_FLOOR_PATH, "StationFloorAndPit")
		if station != null:
			_set_if_present(station, &"variant_mode", variant_mode)
			_call_rebuild(station)

		var cart := _instantiate_composite(RATCHET_CART_PATH, "RatchetCartAndBus")
		if cart != null:
			_sync_cart_node(cart)
			_call_rebuild(cart)

		var catwalks := _instantiate_composite(CATWALKS_BRIDGES_PATH, "CatwalksAndBridges")
		if catwalks != null:
			_set_if_present(catwalks, &"variant_mode", variant_mode)
			_call_rebuild(catwalks)

		var multimesh := _instantiate_composite(TIMBER_MULTIMESH_PATH, "TimberMultiMeshAndSignage")
		if multimesh != null:
			_set_if_present(multimesh, &"variant_mode", variant_mode)
			_call_rebuild(multimesh)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(3.0, 0.0, 12.0), "entry", "F13 West Trestle Void Entry (E0)")
		add_anchor("entry_east_e0", Vector3(45.0, 0.0, 12.0), "entry", "F13 East Trestle Void Entry (E0)")
		add_anchor("entry_coaster_dock", Vector3(4.0, 4.0, 8.0), "entry", "F13 Coaster Station Dock (E1)")
		add_anchor("entry_switchback", Vector3(24.0, 8.0, 21.5), "entry", "F13 South Switchback Gallery (E2)")
		add_anchor("crest_deck", Vector3(32.0, 12.0, 3.0), "landmark", "F13 Crest Track Deck (E3)")
		add_stage_socket(Vector3(24.0, 0.0, 12.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与棘爪轨道车信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["TrestleShellAndTrack", "StationFloorAndPit", "CatwalksAndBridges", "TimberMultiMeshAndSignage", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var cart := _get_ratchet_cart()
	if cart != null:
		_sync_cart_node(cart)
		_call_rebuild(cart)

func _sync_cart_node(cart: Node3D) -> void:
	_set_if_present(cart, &"variant_mode", variant_mode)
	_set_if_present(cart, &"cart_slot", _cart_slot)
	_set_if_present(cart, &"springboard_extended", _springboard_extended)
	_set_if_present(cart, &"cart_locked", _cart_locked)

func _build_trestle_logical_floors() -> void:
	var catwalk_mat := Mat.gray_pine_catwalk()
	var specs: Array[Dictionary] = [
		{"name": "Floor_E0_TrestleVoid_Main", "x": 1.0, "y": 0.0, "z": 1.0, "w": 46.0, "d": 22.0, "room": "trestle_void_e0"},
		{"name": "Floor_E2_SwitchbackCatwalk", "x": 8.0, "y": 8.0, "z": 18.0, "w": 32.0, "d": 4.5, "room": "switchback_e2"},
	]
	for sp in specs:
		var fl := add_floor_rect(
			String(sp["name"]),
			float(sp["x"]), float(sp["y"]), float(sp["z"]),
			float(sp["w"]), float(sp["d"]),
			0.5, 10, String(sp["room"])
		)
		_set_if_present(fl, &"floor_material", catwalk_mat)

	# E1 station dock deck (y=+4.0, x 1..17, z 2..10). The 24deg main lift-hill inspection ramp (z 6.4..8.0) climbs
	# underneath it, so the deck is notched (z 6.3..8.1, x>=9.5) where ramp headroom would drop below the 1.38m capsule,
	# and extends to x=17 so the ramp surface reaches +4.0 (x=15) beside deck level and players can step onto the dock.
	var dock := add_floor_poly(
		"Floor_E1_StationDeck_W", 4.0,
		PackedVector2Array([
			Vector2(1.0, 2.0), Vector2(17.0, 2.0), Vector2(17.0, 6.3), Vector2(9.5, 6.3),
			Vector2(9.5, 8.1), Vector2(17.0, 8.1), Vector2(17.0, 10.0), Vector2(1.0, 10.0),
		]),
		0.5, 10, "station_deck_e1"
	)
	_set_if_present(dock, &"floor_material", catwalk_mat)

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
			mi.material_override = Mat.asphalt_dark_pine()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_ratchet_cart() -> Node3D:
	return get_node_or_null("RatchetCartAndBus") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var cart := _get_ratchet_cart()
	if cart == null:
		return

	for sig_name in [&"cart_phase_changed", &"ratchet_phase_changed", &"coaster_phase_changed", &"mechanism_phase_changed"]:
		if cart.has_signal(sig_name):
			var arity := _signal_arg_count(cart, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_cart_phase_changed_3")
				if not cart.is_connected(sig_name, cb3):
					cart.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_cart_phase_changed_2")
				if not cart.is_connected(sig_name, cb2):
					cart.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_cart_phase_changed_1")
				if not cart.is_connected(sig_name, cb1):
					cart.connect(sig_name, cb1)

	if cart.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_cart_bus_output")
		if not cart.is_connected(&"bus_output_emitted", cb_bus):
			cart.connect(&"bus_output_emitted", cb_bus)

	if cart.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_cart_safety_pocket")
		if not cart.is_connected(&"safety_pocket_entered", cb_safe):
			cart.connect(&"safety_pocket_entered", cb_safe)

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

func apply_clock_pulse(pulse: String) -> void:
	var cart := _get_ratchet_cart()
	if cart != null and cart.has_method(&"apply_clock_pulse"):
		cart.call(&"apply_clock_pulse", pulse)
		_refresh_cached_cart_state()
	elif cart != null:
		if pulse == "CLK_LOCK":
			_cart_locked = true
		elif pulse == "CLK_UNLOCK":
			_cart_locked = false
		elif (pulse == "CLK_1" or pulse == "CLK_4") and not _cart_locked:
			_cart_slot = (_cart_slot + 1) % 5
			_springboard_extended = (_cart_slot >= 4)
		_sync_cart_node(cart)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var cart := _get_ratchet_cart()
	if cart != null and cart.has_method(&"apply_pressure_bus"):
		cart.call(&"apply_pressure_bus", clamped)
		_refresh_cached_cart_state()
	elif cart != null and not _cart_locked:
		_springboard_extended = (clamped >= 2)
		_sync_cart_node(cart)
	_sync_ports_and_emit()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var cart := _get_ratchet_cart()
	if cart != null and cart.has_method(&"apply_water_bus"):
		cart.call(&"apply_water_bus", clamped)
		_refresh_cached_cart_state()
	_sync_ports_and_emit()

func apply_optic_pulse(pulse: String) -> void:
	var cart := _get_ratchet_cart()
	if cart != null and cart.has_method(&"apply_optic_pulse"):
		cart.call(&"apply_optic_pulse", pulse)
		_refresh_cached_cart_state()
	_sync_ports_and_emit()

func _refresh_cached_cart_state() -> void:
	var cart := _get_ratchet_cart()
	if cart == null:
		return
	var cs: Variant = cart.get(&"cart_slot")
	if cs != null:
		_cart_slot = int(cs)
	var se: Variant = cart.get(&"springboard_extended")
	if se != null:
		_springboard_extended = bool(se)
	var cl: Variant = cart.get(&"cart_locked")
	if cl != null:
		_cart_locked = bool(cl)

func _on_cart_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "RatchetCartAndBus"
	var phase := "IDLE"
	var tier_idx := _cart_slot
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_cart_phase(mover_id, phase, tier_idx)

func _on_cart_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_cart_phase("RatchetCartAndBus", String(phase), int(tier_idx))

func _on_cart_phase_changed_1(phase: Variant) -> void:
	_dispatch_cart_phase("RatchetCartAndBus", String(phase), _cart_slot)

func _dispatch_cart_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_cart_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 3:
		result = aco.call(&"sync_ports_for_state", _cart_slot, _springboard_extended, _cart_locked)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _cart_slot, _cart_locked)
	else:
		result = aco.call(&"sync_ports_for_state", _cart_slot)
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

func _on_cart_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_cart_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
