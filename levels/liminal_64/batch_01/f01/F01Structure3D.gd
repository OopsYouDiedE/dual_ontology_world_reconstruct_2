@tool
class_name F01Structure3D
extends "res://levels/liminal_64/LiminalStructure3D.gd"
## F01 · 叶凯士整层液压升降大厅（S10-07）v3 圆厅总装与四总线信号路由。
## 完全由 7 个真实圆厅复合构件组装（零方形停车场外壳、零占位材质）：
##   1. F01RotundaDrumComposite3D         (16 边形砖石圆柱鼓筒)
##   2. F01DomeAndPierComposite3D         (16 瓣铆接钢肋穹顶 + 1900 折射望远镜与隔震石墩)
##   3. F01HydraulicSystemComposite3D     (可运行 AnimatableBody3D 液压圆盘 + 四态状态机 + 4 伸缩柱塞 + 阀轮操纵台)
##   4. F01GalleriesAndStairsComposite3D  (弧形环廊 + 带斜撑桁架悬臂桥 + 贴壁螺旋钢梯)
##   5. F01GalleryAndWayfindingComposite3D(圆厅护栏 + 无闪烁压边 + 煤气壁灯 + 白瓷铭牌)
##   6. F01LightingAndAtmosphereComposite3D(<=2 阴影主光 + 雾池 + ReflectionProbe)
##   7. F01AcousticsAndPortsComposite3D   (5 端口 + 过渡件 + REV_3 混响区 + 波导锚点)

const Mat := preload("res://levels/liminal_64/batch_01/f01/F01Materials.gd")

const DRUM_SCRIPT_PATH := "res://levels/liminal_64/batch_01/f01/F01RotundaDrumComposite3D.gd"
const DOME_SCRIPT_PATH := "res://levels/liminal_64/batch_01/f01/F01DomeAndPierComposite3D.gd"
const HYDRAULIC_SCRIPT_PATH := "res://levels/liminal_64/batch_01/f01/F01HydraulicSystemComposite3D.gd"
const GALLERIES_STAIRS_SCRIPT_PATH := "res://levels/liminal_64/batch_01/f01/F01GalleriesAndStairsComposite3D.gd"
const WAYFINDING_SCRIPT_PATH := "res://levels/liminal_64/batch_01/f01/F01GalleryAndWayfindingComposite3D.gd"
const LIGHTING_SCRIPT_PATH := "res://levels/liminal_64/batch_01/f01/F01LightingAndAtmosphereComposite3D.gd"
const GalleriesStairs := preload("res://levels/liminal_64/batch_01/f01/F01GalleriesAndStairsComposite3D.gd")
const ACOUSTICS_SCRIPT_PATH := "res://levels/liminal_64/batch_01/f01/F01AcousticsAndPortsComposite3D.gd"

@export_enum("A_Canonical", "B_Elevated", "C_Flooded") var variant_mode: int = 0:
	set(v):
		var clamped := clampi(v, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_state_vars()
		if is_inside_tree() and Engine.is_editor_hint():
			build_structure()

var _pressure_tier: int = 0
var _water_tier: int = 0
var _clock_locked: bool = false
var _current_disk_height_m: float = 0.0

func _init() -> void:
	name = "F01Structure3D"
	template_id = "f01"
	room_label = "叶凯士整层液压升降大厅"
	structure_id = "F01"
	source_code = "S10-07"
	envelope_size = Vector3(28.0, 24.0, 28.0)
	base_elevation = -4.0
	connected_buses = PackedStringArray(["WaterBus", "PressureBus", "ClockPulse"])
	reverb_tier = "REV_3"
	rt60_seconds = 4.4
	lot_size = 28
	_apply_variant_state_vars()

func _ready() -> void:
	super._ready()
	_wire_runtime_signals()

func _apply_variant_state_vars() -> void:
	match variant_mode:
		1:
			# B_Elevated: H2=+8m, oculus=0.75, water=-3.6
			_pressure_tier = 3
			_water_tier = 0
			_clock_locked = false
			_current_disk_height_m = 8.0
		2:
			# C_Flooded: H0=0m, locked=true, oculus=0.15, water=-1.6
			_pressure_tier = 0
			_water_tier = 2
			_clock_locked = true
			_current_disk_height_m = 0.0
		_:
			# A_Canonical: H0=0m, oculus=0.35, water=-3.8
			_pressure_tier = 0
			_water_tier = 0
			_clock_locked = false
			_current_disk_height_m = 0.0

func _variant_config() -> Dictionary:
	match variant_mode:
		1:
			return {
				"disk_height_m": 8.0,
				"locked_by_clock_pin": false,
				"oculus_open_ratio": 0.75,
				"sump_water_level_m": -3.6,
				"pressure_tier": 3,
				"water_tier": 0,
			}
		2:
			return {
				"disk_height_m": 0.0,
				"locked_by_clock_pin": true,
				"oculus_open_ratio": 0.15,
				"sump_water_level_m": -1.6,
				"pressure_tier": 0,
				"water_tier": 2,
			}
		_:
			return {
				"disk_height_m": 0.0,
				"locked_by_clock_pin": false,
				"oculus_open_ratio": 0.35,
				"sump_water_level_m": -3.8,
				"pressure_tier": 0,
				"water_tier": 0,
			}

func _populate_architecture() -> void:
	_apply_variant_state_vars()
	var cfg := _variant_config()

	# 1. 保留少量 16 边形环形逻辑 SmartFloorZone3D（严格位于圆柱鼓筒内），保证 derive_lot() 返回有效可走格
	_build_rotunda_logical_floors()

	# 2. 组装 7 个真实圆厅复合构件
	var comp_group := _ensure_group("Composites")

	var drum := _instantiate_composite(DRUM_SCRIPT_PATH, "RotundaDrum", comp_group)
	if drum != null:
		_set_if_present(drum, &"variant_mode", variant_mode)
		_call_rebuild(drum)

	var dome := _instantiate_composite(DOME_SCRIPT_PATH, "DomeAndPier", comp_group)
	if dome != null:
		_set_if_present(dome, &"dome_center", Vector3(14.0, 12.0, 14.0))
		_set_if_present(dome, &"dome_radius", 13.2)
		_set_if_present(dome, &"dome_height", 8.0)
		_set_if_present(dome, &"oculus_open_ratio", float(cfg["oculus_open_ratio"]))
		_set_if_present(dome, &"pier_base_pos", Vector3(14.0, -4.0, 14.0))
		_call_rebuild(dome)

	var hyd := _instantiate_composite(HYDRAULIC_SCRIPT_PATH, "HydraulicSystem", comp_group)
	if hyd != null:
		_set_if_present(hyd, &"variant_mode", variant_mode)
		_set_if_present(hyd, &"disk_height_m", float(cfg["disk_height_m"]))
		_set_if_present(hyd, &"locked_by_clock_pin", bool(cfg["locked_by_clock_pin"]))
		_set_if_present(hyd, &"sump_water_level_m", float(cfg["sump_water_level_m"]))
		_call_rebuild(hyd)

	var gal_stairs := _instantiate_composite(GALLERIES_STAIRS_SCRIPT_PATH, "GalleriesAndStairs", comp_group)
	if gal_stairs != null:
		_set_if_present(gal_stairs, &"variant_mode", variant_mode)
		_call_rebuild(gal_stairs)

	var wayfinding := _instantiate_composite(WAYFINDING_SCRIPT_PATH, "GalleryAndWayfinding", comp_group)
	if wayfinding != null:
		_set_if_present(wayfinding, &"variant_mode", variant_mode)
		_call_rebuild(wayfinding)

	var lighting := _instantiate_composite(LIGHTING_SCRIPT_PATH, "LightingAndAtmosphere", comp_group)
	if lighting != null:
		_set_if_present(lighting, &"variant_mode", variant_mode)
		_call_rebuild(lighting)

	var acoustics := _instantiate_composite(ACOUSTICS_SCRIPT_PATH, "AcousticsAndPorts", comp_group)
	if acoustics != null:
		_set_if_present(acoustics, &"variant_mode", variant_mode)
		_call_rebuild(acoustics)

	# 3. 入口锚点与 StageSocket
	add_anchor("spawn_entry", Vector3(14.0, 0.0, 2.0), "entry", "F01 North Entry (E0)")
	add_anchor("entry_south_observatory", Vector3(14.0, 4.0, 26.0), "entry", "F01 South Gallery Entry (E1)")
	add_anchor("entry_east_dock", Vector3(26.0, 8.0, 14.0), "entry", "F01 East Dock Entry (E2)")
	add_anchor("entry_sump_pump", Vector3(2.0, -4.0, 14.0), "entry", "F01 West Sump Pump Entry (E-1)")
	add_stage_socket(Vector3(14.0, 0.0, 14.0))

	# 4. 重建逻辑 SmartFloorZone3D 并确保零默认白模材质
	for node in _collect(func(n): return n.has_method("rebuild") and n != self):
		if not (node.get_parent() != null and node.get_parent().name == "Composites"):
			node.rebuild()
	_enforce_zero_placeholder_materials(self)

	# 5. 连接全部四总线与机械信号
	_wire_runtime_signals()

func _build_rotunda_logical_floors() -> void:
	# 16 边形底坑实心基盘（严格内切 r=13.0m 圆鼓，零方形穿出）
	var pit_poly := _regular_ngon_xz(Vector2(14.0, 14.0), 13.0, 16)
	var fl_pit := add_floor_poly("Floor_Em1_RotundaPit", -4.0, pit_poly, 0.8, 10, "pit_sump")
	_set_if_present(fl_pit, &"floor_material", Mat.dark_brick())

	# E0(0.0m) 环形观测廊 4 个弧形扇区逻辑地板（r=10.2m..13.0m），确保 derive_lot() 可走格覆盖四向通道
	var sectors: Array[Dictionary] = [
		{"name": "Floor_E0_ObsArc_N", "a0": -135.0, "a1": -45.0, "room": "e0_obs_n"},
		{"name": "Floor_E0_ObsArc_E", "a0": -45.0, "a1": 45.0, "room": "e0_obs_e"},
		{"name": "Floor_E0_ObsArc_S", "a0": 45.0, "a1": 135.0, "room": "e0_obs_s"},
		{"name": "Floor_E0_ObsArc_W", "a0": 135.0, "a1": 225.0, "room": "e0_obs_w"},
	]
	# 螺旋钢梯第 1 段（E-1 -> E0）在 E0 环廊下方穿出，E0 逻辑地板在梯井角度区间内让位（与 E0 环廊梯井同一区间）
	var well := GalleriesStairs.stair_well_arc(0)
	var well_a0_deg := rad_to_deg(well.x)
	var well_a1_deg := rad_to_deg(well.y)
	for sec in sectors:
		if float(sec["a0"]) < well_a0_deg and float(sec["a1"]) > well_a0_deg:
			sec["a1"] = well_a0_deg
		elif float(sec["a0"]) < well_a1_deg and float(sec["a1"]) > well_a1_deg:
			sec["a0"] = well_a1_deg
	for sec in sectors:
		var arc_poly := _annular_sector_xz(
			Vector2(14.0, 14.0), 10.2, 13.0,
			deg_to_rad(float(sec["a0"])), deg_to_rad(float(sec["a1"])), 4
		)
		var fl := add_floor_poly(String(sec["name"]), 0.0, arc_poly, 0.6, 10, String(sec["room"]))
		_set_if_present(fl, &"floor_material", Mat.walnut_parquet())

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
			mi.material_override = Mat.dark_brick()
	for c in node.get_children():
		_enforce_zero_placeholder_materials(c)

# ── 四总线运行时入口与信号路由 ─────────────────────────────────────────────────

func _get_hydraulic() -> Node3D:
	return get_node_or_null("Composites/HydraulicSystem") as Node3D

func _get_acoustics() -> Node3D:
	return get_node_or_null("Composites/AcousticsAndPorts") as Node3D

func _wire_runtime_signals() -> void:
	var hyd := _get_hydraulic()
	if hyd == null:
		return

	if hyd.has_signal(&"lift_phase_changed"):
		var arity := _signal_arg_count(hyd, &"lift_phase_changed")
		if arity == 3:
			var cb3 := Callable(self, &"_on_lift_phase_changed_3")
			if not hyd.is_connected(&"lift_phase_changed", cb3):
				hyd.connect(&"lift_phase_changed", cb3)
		elif arity == 2:
			var cb2 := Callable(self, &"_on_lift_phase_changed_2")
			if not hyd.is_connected(&"lift_phase_changed", cb2):
				hyd.connect(&"lift_phase_changed", cb2)
		else:
			var cb1 := Callable(self, &"_on_lift_phase_changed_1")
			if not hyd.is_connected(&"lift_phase_changed", cb1):
				hyd.connect(&"lift_phase_changed", cb1)

	if hyd.has_signal(&"bus_output_emitted"):
		var cb_bus := Callable(self, &"_on_hydraulic_bus_output")
		if not hyd.is_connected(&"bus_output_emitted", cb_bus):
			hyd.connect(&"bus_output_emitted", cb_bus)

	if hyd.has_signal(&"safety_pocket_entered"):
		var cb_safe := Callable(self, &"_on_hydraulic_safety_pocket")
		if not hyd.is_connected(&"safety_pocket_entered", cb_safe):
			hyd.connect(&"safety_pocket_entered", cb_safe)

func _signal_arg_count(obj: Object, sig_name: StringName) -> int:
	for s in obj.get_signal_list():
		if StringName(s["name"]) == sig_name:
			var args: Array = s.get("args", [])
			return args.size()
	return 0

func apply_pressure_bus(tier: int) -> void:
	_pressure_tier = clampi(tier, 0, 3)
	var hyd := _get_hydraulic()
	if hyd != null and hyd.has_method(&"set_pressure_tier"):
		hyd.call(&"set_pressure_tier", _pressure_tier)
	elif hyd != null and hyd.has_method(&"apply_pressure_bus"):
		hyd.call(&"apply_pressure_bus", _pressure_tier)
	_sync_ports_and_emit()

func apply_water_bus(tier: int) -> void:
	_water_tier = clampi(tier, 0, 3)
	var hyd := _get_hydraulic()
	if hyd != null and hyd.has_method(&"set_water_tier"):
		hyd.call(&"set_water_tier", _water_tier)
	elif hyd != null and hyd.has_method(&"apply_water_bus"):
		hyd.call(&"apply_water_bus", _water_tier)
	_sync_ports_and_emit()

func apply_clock_pulse(pulse: String) -> void:
	var hyd := _get_hydraulic()
	if pulse == "CLK_LOCK":
		_clock_locked = true
	elif pulse == "CLK_UNLOCK" or pulse == "CLK_IDLE" or pulse == "CLK_1" or pulse == "CLK_4":
		_clock_locked = false
	if hyd != null and hyd.has_method(&"set_clock_lock"):
		hyd.call(&"set_clock_lock", _clock_locked)
	elif hyd != null and hyd.has_method(&"apply_clock_pulse"):
		hyd.call(&"apply_clock_pulse", pulse)
	_sync_ports_and_emit()

func operate_valve(delta_tier: int) -> bool:
	var hyd := _get_hydraulic()
	if hyd != null and hyd.has_method(&"operate_valve"):
		return bool(hyd.call(&"operate_valve", delta_tier))
	return false

func _on_lift_phase_changed_3(arg0: Variant, arg1: Variant, arg2: Variant) -> void:
	var mover_id := "HydraulicDisk"
	var phase := "IDLE"
	var tier_idx := 0
	if arg0 is String and arg1 is String:
		mover_id = String(arg0)
		phase = String(arg1)
		tier_idx = int(arg2)
	else:
		phase = String(arg0)
		tier_idx = int(arg1)
		_current_disk_height_m = float(arg2)
	_dispatch_lift_phase(mover_id, phase, tier_idx)

func _on_lift_phase_changed_2(phase: Variant, tier_idx: Variant) -> void:
	_dispatch_lift_phase("HydraulicDisk", String(phase), int(tier_idx))

func _on_lift_phase_changed_1(phase: Variant) -> void:
	_dispatch_lift_phase("HydraulicDisk", String(phase), clampi(roundi(_current_disk_height_m / 4.0), 0, 2))

func _dispatch_lift_phase(mover_id: String, phase: String, tier_idx: int) -> void:
	_current_disk_height_m = float(clampi(tier_idx, 0, 2)) * 4.0
	mechanical_state_changed.emit(mover_id, phase, tier_idx)
	_sync_ports_and_emit()

func _sync_ports_and_emit() -> void:
	var aco := _get_acoustics()
	if aco == null:
		return
	if aco.has_method(&"sync_ports_for_state"):
		var disk_tier: int = clampi(roundi(_current_disk_height_m / 4.0), 0, 2)
		var updates: Variant = aco.call(&"sync_ports_for_state", disk_tier, _water_tier)
		if updates is Array:
			for item in updates:
				if item is Dictionary and item.has("port_id") and item.has("conductance"):
					port_conductance_changed.emit(String(item["port_id"]), item["conductance"] as PackedFloat32Array)

func _on_hydraulic_bus_output(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)

func _on_hydraulic_safety_pocket(body: Node3D) -> void:
	safety_pocket_triggered.emit("SafetyPocket", body)
