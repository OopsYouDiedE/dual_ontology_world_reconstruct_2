@tool
class_name F09Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F09 · 穹顶同心环阅览厅（S03-02，36x36x24m，吸收 S04-05 声学回音廊）总装与四总线信号路由。
## 直接挂载全部 7 个真实子复合体（零占位）：
##   1. F09RotundaDrumAndDomeComposite3D       (RotundaAndDome)
##   2. F09ReadingFloorAndVaultComposite3D     (ReadingFloorAndVault)
##   3. F09RadialBridgeAndPrismRingComposite3D (RadialBridgeAndPrismRing)
##   4. F09BookGalleriesAndWhisperRingComposite3D (BookGalleriesAndWhisperRing)
##   5. F09BooksLampsAndWayfindingComposite3D  (BooksLampsAndWayfinding)
##   6. F09LightingAndAtmosphereComposite3D    (LightingAndAtmosphere)
##   7. F09AcousticsAndPortsComposite3D        (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_02/f09/F09Materials.gd")

const ROTUNDA_DOME_PATH := "res://levels/liminal_64/batch_02/f09/F09RotundaDrumAndDomeComposite3D.gd"
const READING_FLOOR_PATH := "res://levels/liminal_64/batch_02/f09/F09ReadingFloorAndVaultComposite3D.gd"
const RADIAL_BRIDGE_PATH := "res://levels/liminal_64/batch_02/f09/F09RadialBridgeAndPrismRingComposite3D.gd"
const BOOK_GALLERIES_PATH := "res://levels/liminal_64/batch_02/f09/F09BookGalleriesAndWhisperRingComposite3D.gd"
const BOOKS_LAMPS_PATH := "res://levels/liminal_64/batch_02/f09/F09BooksLampsAndWayfindingComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_02/f09/F09LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_02/f09/F09AcousticsAndPortsComposite3D.gd"

@export var structure_name: String = "穹顶同心环阅览厅"
@export var archetype_code: String = "S03-02"
@export var footprint_meters: Vector3 = Vector3(36.0, 24.0, 36.0)

@export_enum("A_Canonical", "B_OpticBridgeExtended", "C_WhisperingResonanceShatter") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			if has_node("RadialBridgeAndPrismRing"):
				_sync_variant_to_composites()
			else:
				build_structure()

var _bridge_tier: int = 0
var _prism_index: int = 0
var _secret_bookshelf_open: bool = false
var _resonance_shattered: bool = false

func _init() -> void:
	name = "F09Structure3D"
	template_id = "f09"
	room_label = "穹顶同心环阅览厅"
	structure_id = "F09"
	structure_name = "穹顶同心环阅览厅"
	source_code = "S03-02"
	archetype_code = "S03-02"
	envelope_size = Vector3(36.0, 24.0, 36.0)
	footprint_meters = Vector3(36.0, 24.0, 36.0)
	base_elevation = 0.0
	connected_buses = PackedStringArray(["OpticPulse", "ClockPulse", "PressureBus", "WaterBus"])
	reverb_tier = "REV_3"
	rt60_seconds = 4.6
	lot_size = 36
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_apply_variant_state_vars()
	if not has_node("RadialBridgeAndPrismRing") and Engine.is_editor_hint():
		build_structure()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_OpticBridgeExtended
			_bridge_tier = 1
			_prism_index = 2
			_secret_bookshelf_open = true
			_resonance_shattered = false
		2:
			# C_WhisperingResonanceShatter
			_bridge_tier = 0
			_prism_index = 4
			_secret_bookshelf_open = false
			_resonance_shattered = true
		_:
			# A_Canonical
			_bridge_tier = 0
			_prism_index = 0
			_secret_bookshelf_open = false
			_resonance_shattered = false

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 避免重复构建已打包的子复合体节点
	if not has_node("RadialBridgeAndPrismRing"):
		# 1. 同心圆阅览厅主层逻辑 SmartFloorZone3D（赋 F09Materials.cork_quiet_floor()，内切 D=34m 圆鼓）
		_build_rotunda_logical_floors()

		# 2. 直接挂载全部 7 个真实子复合体
		var rotunda := _instantiate_composite(ROTUNDA_DOME_PATH, "RotundaAndDome")
		if rotunda != null:
			_set_if_present(rotunda, &"variant_mode", variant_mode)
			_call_rebuild(rotunda)

		var floor_vault := _instantiate_composite(READING_FLOOR_PATH, "ReadingFloorAndVault")
		if floor_vault != null:
			_set_if_present(floor_vault, &"variant_mode", variant_mode)
			_call_rebuild(floor_vault)

		var radial := _instantiate_composite(RADIAL_BRIDGE_PATH, "RadialBridgeAndPrismRing")
		if radial != null:
			_sync_radial_node(radial)
			_call_rebuild(radial)

		var galleries := _instantiate_composite(BOOK_GALLERIES_PATH, "BookGalleriesAndWhisperRing")
		if galleries != null:
			_set_if_present(galleries, &"variant_mode", variant_mode)
			_call_rebuild(galleries)

		var books := _instantiate_composite(BOOKS_LAMPS_PATH, "BooksLampsAndWayfinding")
		if books != null:
			_set_if_present(books, &"variant_mode", variant_mode)
			_call_rebuild(books)

		var lighting := _instantiate_composite(LIGHTING_PATH, "LightingAndAtmosphere")
		if lighting != null:
			_set_if_present(lighting, &"variant_mode", variant_mode)
			_call_rebuild(lighting)

		var acoustics := _instantiate_composite(ACOUSTICS_PATH, "AcousticsAndPorts")
		if acoustics != null:
			_set_if_present(acoustics, &"variant_mode", variant_mode)
			_call_rebuild(acoustics)

		# 3. 入口锚点与 StageSocket
		add_anchor("spawn_entry", Vector3(18.0, 0.0, 3.0), "entry", "F09 North Reading Hall Entry (E0)")
		add_anchor("entry_south_e0", Vector3(18.0, 0.0, 33.0), "entry", "F09 South Reading Hall Entry (E0)")
		add_anchor("entry_gallery_w", Vector3(3.0, 8.0, 18.0), "entry", "F09 West Book Gallery Entry (E2)")
		add_anchor("entry_gallery_e", Vector3(33.0, 8.0, 18.0), "entry", "F09 East Book Gallery Entry (E2)")
		add_anchor("whisper_gallery_e3", Vector3(18.0, 12.0, 4.0), "landmark", "F09 E3 Whispering Gallery Ring")
		add_stage_socket(Vector3(18.0, 0.0, 18.0))

		# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
		for node in _collect(func(n): return n.has_method("rebuild") and n != self):
			if node.get_parent() != self:
				node.rebuild()
		_enforce_zero_placeholder_materials(self)
	else:
		_sync_variant_to_composites()

	# 5. 安全重绑四总线与径向悬桥/棱镜环信号
	_wire_runtime_signals()

func _sync_variant_to_composites() -> void:
	for child_name in ["RotundaAndDome", "ReadingFloorAndVault", "BookGalleriesAndWhisperRing", "BooksLampsAndWayfinding", "LightingAndAtmosphere", "AcousticsAndPorts"]:
		var n := get_node_or_null(child_name)
		if n != null:
			_set_if_present(n, &"variant_mode", variant_mode)
			_call_rebuild(n)
	var radial := _get_radial_bridge()
	if radial != null:
		_sync_radial_node(radial)
		_call_rebuild(radial)

func _sync_radial_node(radial: Node3D) -> void:
	_set_if_present(radial, &"variant_mode", variant_mode)
	_set_if_present(radial, &"bridge_tier", _bridge_tier)
	_set_if_present(radial, &"prism_index", _prism_index)
	_set_if_present(radial, &"secret_bookshelf_open", _secret_bookshelf_open)
	_set_if_present(radial, &"resonance_shattered", _resonance_shattered)

func _build_rotunda_logical_floors() -> void:
	var cork := Mat.cork_quiet_floor()
	var center := Vector2(18.0, 18.0)

	# E0(0.0m) 阅览大厅 16 边形实心逻辑地板（内切 r=16.5m 圆鼓）
	var main_poly := _regular_ngon_xz(center, 16.5, 16)
	var fl_main := add_floor_poly("Floor_E0_ReadingRotunda", 0.0, main_poly, 0.6, 10, "reading_rotunda")
	_set_if_present(fl_main, &"floor_material", cork)

	# E2(+8.0m) 书架环廊 4 个弧形扇区逻辑地板（r=12.5m..16.5m）
	var sectors: Array[Dictionary] = [
		{"tag": "N", "a0": -135.0, "a1": -45.0},
		{"tag": "E", "a0": -45.0, "a1": 45.0},
		{"tag": "S", "a0": 45.0, "a1": 135.0},
		{"tag": "W", "a0": 135.0, "a1": 225.0},
	]
	for sec in sectors:
		var poly := _annular_sector_xz(
			center, 12.5, 16.5,
			deg_to_rad(float(sec["a0"])), deg_to_rad(float(sec["a1"])), 4
		)
		var fl := add_floor_poly("Floor_E2_BookRing_" + String(sec["tag"]), 8.0, poly, 0.5, 10, "book_ring_e2")
		_set_if_present(fl, &"floor_material", cork)

func _regular_ngon_xz(center: Vector2, radius: float, sides: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(sides):
		var ang := TAU * float(i) / float(sides)
		pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
	return pts

func _annular_sector_xz(center: Vector2, r_inner: float, r_outer: float, a0: float, a1: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var ang := lerpf(a0, a1, t)
		pts.append(center + Vector2(cos(ang), sin(ang)) * r_outer)
	for i in range(steps, -1, -1):
		var t := float(i) / float(steps)
		var ang := lerpf(a0, a1, t)
		pts.append(center + Vector2(cos(ang), sin(ang)) * r_inner)
	return pts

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
			mi.material_override = Mat.walnut_bookshelf()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_radial_bridge() -> Node3D:
	return get_node_or_null("RadialBridgeAndPrismRing") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var radial := _get_radial_bridge()
	if radial == null:
		return

	for sig_name in [&"bridge_phase_changed", &"radial_phase_changed", &"prism_phase_changed", &"mechanism_phase_changed"]:
		if radial.has_signal(sig_name):
			var arity := _signal_arg_count(radial, sig_name)
			if arity == 3:
				var cb3 := Callable(self, &"_on_radial_phase_changed_3")
				if not radial.is_connected(sig_name, cb3):
					radial.connect(sig_name, cb3)
			elif arity == 2:
				var cb2 := Callable(self, &"_on_radial_phase_changed_2")
				if not radial.is_connected(sig_name, cb2):
					radial.connect(sig_name, cb2)
			else:
				var cb1 := Callable(self, &"_on_radial_phase_changed_1")
				if not radial.is_connected(sig_name, cb1):
					radial.connect(sig_name, cb1)

	if radial.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_radial_bus_output")
		if not radial.is_connected(&"bus_output_emitted", cb_bus):
			radial.connect(&"bus_output_emitted", cb_bus)

	if radial.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_radial_safety_pocket")
		if not radial.is_connected(&"safety_pocket_entered", cb_safe):
			radial.connect(&"safety_pocket_entered", cb_safe)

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

func apply_optic_pulse(pulse: String) -> void:
	var radial := _get_radial_bridge()
	if radial != null and radial.has_method(&"apply_optic_pulse"):
		radial.call(&"apply_optic_pulse", pulse)
		_refresh_cached_radial_state()
	elif radial != null:
		if pulse == "OPT_N" or pulse == "OPT_ON":
			_bridge_tier = 1
			_secret_bookshelf_open = true
			_prism_index = (_prism_index + 1) % 6
		elif pulse == "OPT_OFF":
			_bridge_tier = 0
			_secret_bookshelf_open = false
		_sync_radial_node(radial)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var radial := _get_radial_bridge()
	if radial != null and radial.has_method(&"apply_clock_pulse"):
		radial.call(&"apply_clock_pulse", pulse)
		_refresh_cached_radial_state()
	elif radial != null:
		if pulse == "CLK_4" or pulse == "CLK_1":
			_prism_index = (_prism_index + 1) % 6
			_sync_radial_node(radial)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var radial := _get_radial_bridge()
	if radial != null and radial.has_method(&"apply_pressure_bus"):
		radial.call(&"apply_pressure_bus", clamped)
		_refresh_cached_radial_state()
	elif radial != null:
		_bridge_tier = 1 if clamped >= 2 else 0
		_sync_radial_node(radial)
	_sync_ports_and_emit()

func apply_water_bus(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	var radial := _get_radial_bridge()
	if radial != null and radial.has_method(&"apply_water_bus"):
		radial.call(&"apply_water_bus", clamped)
		_refresh_cached_radial_state()
	_sync_ports_and_emit()

func _refresh_cached_radial_state() -> void:
	var radial := _get_radial_bridge()
	if radial == null:
		return
	var bt: Variant = radial.get(&"bridge_tier")
	if bt != null:
		_bridge_tier = int(bt)
	var pi: Variant = radial.get(&"prism_index")
	if pi != null:
		_prism_index = int(pi)
	var sb: Variant = radial.get(&"secret_bookshelf_open")
	if sb != null:
		_secret_bookshelf_open = bool(sb)
	var rs: Variant = radial.get(&"resonance_shattered")
	if rs != null:
		_resonance_shattered = bool(rs)

func _on_radial_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "RadialBridgeAndPrismRing"
	var phase := "IDLE"
	var tier_idx := _bridge_tier
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_radial_phase(mover_id, phase, tier_idx)

func _on_radial_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_radial_phase("RadialBridgeAndPrismRing", String(phase), int(tier_idx))

func _on_radial_phase_changed_1(phase: Variant) -> void:
	_dispatch_radial_phase("RadialBridgeAndPrismRing", String(phase), _bridge_tier)

func _dispatch_radial_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_radial_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 4:
		result = aco.call(&"sync_ports_for_state", _bridge_tier, _prism_index, _secret_bookshelf_open, _resonance_shattered)
	elif argc == 3:
		result = aco.call(&"sync_ports_for_state", _bridge_tier, _secret_bookshelf_open, _resonance_shattered)
	elif argc == 2:
		result = aco.call(&"sync_ports_for_state", _bridge_tier, _resonance_shattered)
	else:
		result = aco.call(&"sync_ports_for_state", _bridge_tier)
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

func _on_radial_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_radial_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
