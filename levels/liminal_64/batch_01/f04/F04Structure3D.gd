@tool
class_name F04Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F04 · 涡流跌水竖井（S05-05，16x28x16m）总装与四总线信号路由。
## 组装全部 7 个真实复合构件（零占位）：
##   1. F04BelgrandShaftComposite3D          (BelgrandShaft)
##   2. F04ManifoldAndWeirComposite3D        (ManifoldAndWeir)
##   3. F04VortexWaterBusComposite3D         (VortexWaterBus)
##   4. F04SpiralGalleryComposite3D          (SpiralGallery)
##   5. F04TrimAndWayfindingComposite3D      (TrimAndWayfinding)
##   6. F04LightingAndAtmosphereComposite3D  (LightingAndAtmosphere)
##   7. F04AcousticsAndPortsComposite3D      (AcousticsAndPorts)

const Mat := preload("res://levels/liminal_64/batch_01/f04/F04Materials.gd")

const SHAFT_PATH := "res://levels/liminal_64/batch_01/f04/F04BelgrandShaftComposite3D.gd"
const MANIFOLD_WEIR_PATH := "res://levels/liminal_64/batch_01/f04/F04ManifoldAndWeirComposite3D.gd"
const VORTEX_WATER_PATH := "res://levels/liminal_64/batch_01/f04/F04VortexWaterBusComposite3D.gd"
const SPIRAL_GALLERY_PATH := "res://levels/liminal_64/batch_01/f04/F04SpiralGalleryComposite3D.gd"
const TRIM_WAYFINDING_PATH := "res://levels/liminal_64/batch_01/f04/F04TrimAndWayfindingComposite3D.gd"
const LIGHTING_PATH := "res://levels/liminal_64/batch_01/f04/F04LightingAndAtmosphereComposite3D.gd"
const ACOUSTICS_PATH := "res://levels/liminal_64/batch_01/f04/F04AcousticsAndPortsComposite3D.gd"

@export_enum("A_Canonical", "B_HighWaterW3", "C_DrainedSumpW0") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			build_structure()

var _water_tier: int = 1
var _valve_locked: bool = false
var _pressure_tier: int = 0

func _init() -> void:
	name = "F04Structure3D"
	template_id = "f04"
	room_label = "涡流跌水竖井"
	structure_id = "F04"
	source_code = "S05-05"
	envelope_size = Vector3(16.0, 28.0, 16.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus"])
	reverb_tier = "REV_2"
	rt60_seconds = 3.1
	lot_size = 16
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_HighWaterW3: 高水位 W3 浮桥托举通顶环廊
			_water_tier = 3
			_valve_locked = false
			_pressure_tier = 0
		2:
			# C_DrainedSumpW0: 泄水干底 W0 暴露池底锈锁暗门与浓底雾
			_water_tier = 0
			_valve_locked = false
			_pressure_tier = 0
		_:
			# A_Canonical: 正常中低水位 W1
			_water_tier = 1
			_valve_locked = false
			_pressure_tier = 0

func _populate_architecture() -> void:
	_apply_variant_state_vars()

	# 1. 环形外廊逻辑 SmartFloorZone3D（赋 F04Materials.dry_bush_stone()，内切 r=7.0m 沉井并避开中央 8m 跌水井口）
	_build_shaft_logical_floors()

	# 2. 组装 F04 全部 7 个真实复合构件
	var comp_group := _ensure_group("Composites")

	var shaft := _instantiate_composite(SHAFT_PATH, "BelgrandShaft", comp_group)
	if shaft != null:
		_set_if_present(shaft, &"variant_mode", variant_mode)
		_call_rebuild(shaft)

	var weir := _instantiate_composite(MANIFOLD_WEIR_PATH, "ManifoldAndWeir", comp_group)
	if weir != null:
		_set_if_present(weir, &"variant_mode", variant_mode)
		_set_if_present(weir, &"water_tier", _water_tier)
		_call_rebuild(weir)

	var vortex := _instantiate_composite(VORTEX_WATER_PATH, "VortexWaterBus", comp_group)
	if vortex != null:
		_set_if_present(vortex, &"variant_mode", variant_mode)
		_set_if_present(vortex, &"water_tier", _water_tier)
		_set_if_present(vortex, &"valve_locked", _valve_locked)
		_call_rebuild(vortex)

	var spiral := _instantiate_composite(SPIRAL_GALLERY_PATH, "SpiralGallery", comp_group)
	if spiral != null:
		_set_if_present(spiral, &"variant_mode", variant_mode)
		_call_rebuild(spiral)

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
	add_anchor("spawn_entry", Vector3(2.0, 0.0, 8.0), "entry", "F04 West Gate Gallery Entry (E0)")
	add_anchor("entry_east_e1", Vector3(14.0, 4.0, 8.0), "entry", "F04 East Spiral Gallery Entry (E1)")
	add_anchor("entry_south_em1", Vector3(8.0, -4.0, 14.0), "entry", "F04 South Stilling Basin Entry (E-1)")
	add_anchor("entry_north_weir", Vector3(8.0, 16.0, 2.0), "entry", "F04 North Tangential Weir Intake (E4)")
	add_stage_socket(Vector3(8.0, 0.0, 8.0))

	# 4. 重建逻辑 SmartFloorZone3D 并确保零占位材质
	for node in _collect(func(n): return n.has_method("rebuild") and n != self):
		if not (node.get_parent() != null and node.get_parent().name == "Composites"):
			node.rebuild()
	_enforce_zero_placeholder_materials(self)

	# 5. 连接全部四总线与水力状态机信号
	_wire_runtime_signals()

func _build_shaft_logical_floors() -> void:
	var stone := Mat.dry_bush_stone()
	var center := Vector2(8.0, 8.0)

	# E-1(-4.0m) 消力池外圈防滑石道（避开中央 r<4.2m 强涡流负空间）
	var sectors: Array[Dictionary] = [
		{"tag": "N", "a0": -135.0, "a1": -45.0},
		{"tag": "E", "a0": -45.0, "a1": 45.0},
		{"tag": "S", "a0": 45.0, "a1": 135.0},
		{"tag": "W", "a0": 135.0, "a1": 225.0},
	]
	for sec in sectors:
		var poly := _annular_sector_xz(
			center, 4.2, 7.0,
			deg_to_rad(float(sec["a0"])), deg_to_rad(float(sec["a1"])), 4
		)
		var fl_em1 := add_floor_poly("Floor_Em1_BasinRing_" + String(sec["tag"]), -4.0, poly, 0.6, 10, "basin_ring")
		_set_if_present(fl_em1, &"floor_material", stone)

	# E0(0.0m) 闸门环廊：南->西 90..180 deg 扇区让给 SpiralGallery 的 E0->E-1 下行坡（BasinDescent），
	# 否则整圈楼板会盖住下行坡、E-1 入口无法步行到达。
	var e0_sectors: Array[Dictionary] = [
		{"tag": "N", "a0": -135.0, "a1": -45.0},
		{"tag": "E", "a0": -45.0, "a1": 45.0},
		{"tag": "S", "a0": 45.0, "a1": 90.0},
		{"tag": "W", "a0": 180.0, "a1": 225.0},
	]
	for sec in e0_sectors:
		var poly_e0 := _annular_sector_xz(
			center, 4.2, 7.0,
			deg_to_rad(float(sec["a0"])), deg_to_rad(float(sec["a1"])), 4
		)
		var fl_e0 := add_floor_poly("Floor_E0_GateRing_" + String(sec["tag"]), 0.0, poly_e0, 0.6, 10, "gate_ring")
		_set_if_present(fl_e0, &"floor_material", stone)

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
			mi.material_override = Mat.dry_bush_stone()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_vortex_water() -> Node3D:
	return get_node_or_null("Composites/VortexWaterBus") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("Composites/AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var vortex := _get_vortex_water()
	if vortex == null:
		return

	if vortex.has_signal(&"water_phase_changed"):
		var arity := _signal_arg_count(vortex, &"water_phase_changed")
		if arity == 3:
			var cb3 := Callable(self, &"_on_water_phase_changed_3")
			if not vortex.is_connected(&"water_phase_changed", cb3):
				vortex.connect(&"water_phase_changed", cb3)
		elif arity == 2:
			var cb2 := Callable(self, &"_on_water_phase_changed_2")
			if not vortex.is_connected(&"water_phase_changed", cb2):
				vortex.connect(&"water_phase_changed", cb2)
		else:
			var cb1 := Callable(self, &"_on_water_phase_changed_1")
			if not vortex.is_connected(&"water_phase_changed", cb1):
				vortex.connect(&"water_phase_changed", cb1)

	if vortex.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_water_bus_output")
		if not vortex.is_connected(&"bus_output_emitted", cb_bus):
			vortex.connect(&"bus_output_emitted", cb_bus)

	if vortex.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_water_safety_pocket")
		if not vortex.is_connected(&"safety_pocket_entered", cb_safe):
			vortex.connect(&"safety_pocket_entered", cb_safe)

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
	var vortex := _get_vortex_water()
	if vortex != null and vortex.has_method(&"apply_water_bus"):
		vortex.call(&"apply_water_bus", clamped)
		_refresh_cached_water_state()
	elif vortex != null and not _valve_locked:
		_water_tier = clamped
		_set_if_present(vortex, &"water_tier", _water_tier)
		_call_rebuild(vortex)
	_sync_ports_and_emit()

func apply_pressure_bus(tier: int) -> void:
	_pressure_tier = clampi(tier, 0, 3)
	var vortex := _get_vortex_water()
	if vortex != null and vortex.has_method(&"apply_pressure_bus"):
		vortex.call(&"apply_pressure_bus", _pressure_tier)
		_refresh_cached_water_state()
	elif vortex != null:
		# F08 发 P2 气动关闸 -> 锁死 W1 并向 F01/F07 断水 W0
		_valve_locked = (_pressure_tier >= 2)
		if _valve_locked:
			_water_tier = 1
		_set_if_present(vortex, &"valve_locked", _valve_locked)
		_set_if_present(vortex, &"water_tier", _water_tier)
		_call_rebuild(vortex)
	_sync_ports_and_emit()

func _refresh_cached_water_state() -> void:
	var vortex := _get_vortex_water()
	if vortex == null:
		return
	var wt: Variant = vortex.get(&"water_tier")
	if wt != null:
		_water_tier = int(wt)
	var vl: Variant = vortex.get(&"valve_locked")
	if vl != null:
		_valve_locked = bool(vl)

func _on_water_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "VortexWaterBus"
	var phase := "IDLE"
	var tier_idx := _water_tier
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
	_dispatch_water_phase(mover_id, phase, tier_idx)

func _on_water_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_water_phase("VortexWaterBus", String(phase), int(tier_idx))

func _on_water_phase_changed_1(phase: Variant) -> void:
	_dispatch_water_phase("VortexWaterBus", String(phase), _water_tier)

func _dispatch_water_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_refresh_cached_water_state()
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null or not aco.has_method(&"sync_ports_for_state"):
		return
	var argc := _method_arg_count(aco, &"sync_ports_for_state")
	var result: Variant = null
	if argc >= 2:
		result = aco.call(&"sync_ports_for_state", _water_tier, _valve_locked)
	else:
		result = aco.call(&"sync_ports_for_state", _water_tier)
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

func _on_water_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_water_safety_pocket(pocket_id: String, body: Node3D) -> void:
	safety_pocket_triggered.emit(pocket_id, body)
