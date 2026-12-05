@tool
class_name F15AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F15 · 爱丁堡叠层坡地石屋（S07-01，24x28x24m）第 08/10 声学与 6 端口复合构件：
## 1) 精确挂载 6 个 LiminalPort3D（F15_S_E2, F15_N_E0, F15_E_E1, F15_W_E1, F15_N_Em1, F15_UP_E3）
##    + 阶梯式毛石挡土翼墙与 1.5m 过街楼拱券套实体几何（零无材质网格）。
## 2) 声学混响 Area3D（reverb_zone 组）：ReverbZone_EdinburghClose (REV_1, RT60=1.9s)。
## 3) 3D 声源锚点（暗渠渗水滴落 35dBA、烟囱抽风、地窖门栓 82dBA 等）。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_02/f15/F15Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_FLOOD_PEAK_FLOATING_BRIDGE = 1,
	C_DOUBLE_LOOP_CELLAR_CUT = 2,
}

@export_enum("A_Canonical", "B_FloodPeakFloatingBridge", "C_DoubleLoopCellarCut") var variant_mode: int = 0:
	set(v):
		if variant_mode == v:
			return
		variant_mode = v
		shape_changed()
		if Engine.is_editor_hint() and is_inside_tree():
			rebuild()

@export var build_collision: bool = true:
	set(v):
		if build_collision == v:
			return
		build_collision = v
		shape_changed()
		if Engine.is_editor_hint() and is_inside_tree():
			rebuild()

var _port_nodes: Dictionary = {}
var _water_tier: int = 1
var _cellar_cut: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(24.0, 0.0, 0.0)),
		to_plan(Vector3(24.0, 0.0, 28.0)),
		to_plan(Vector3(0.0, 0.0, 28.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_FLOOD_PEAK_FLOATING_BRIDGE:
			_water_tier = 3
			_cellar_cut = false
		VariantMode.C_DOUBLE_LOOP_CELLAR_CUT:
			_water_tier = 0
			_cellar_cut = true
		_:
			_water_tier = 1
			_cellar_cut = false
	_build_ports_and_close_arches()
	_build_chimney_flue_waveguide_hardware()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据暗巷水位（W0-W3）与干地窖切通状态动态刷新 6 端口导通向量
func sync_ports_for_state(water_tier: int, cellar_cut: bool = false) -> Array[Dictionary]:
	_ensure_port_cache()
	var w := clampi(water_tier, 0, 3)
	_water_tier = w
	_cellar_cut = cellar_cut

	var changed: Array[Dictionary] = []
	for pid in ["F15_S_E2", "F15_N_E0", "F15_E_E1", "F15_W_E1", "F15_N_Em1", "F15_UP_E3"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, w, cellar_cut)
		p.dynamic_note = _state_dynamic_note(pid, w, cellar_cut)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"water_tier": w,
				"cellar_cut": cellar_cut,
			})

	var flood := get_node_or_null("PortTransitions/Transition_F15_N_Em1/CellarFloodCurtain")
	if flood is Node3D:
		(flood as Node3D).visible = (w >= 2)

	return changed

func _ensure_port_cache() -> void:
	if not _port_nodes.is_empty():
		return
	var ports_group := get_node_or_null("Ports")
	if ports_group == null:
		return
	for child in ports_group.get_children():
		if child.get_script() == PortScript or "port_id" in child:
			_port_nodes[String(child.port_id)] = child

func _conductance_equal(a: PackedFloat32Array, b: PackedFloat32Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if absf(a[i] - b[i]) > 0.0005:
			return false
	return true

func _compute_conductance(port_id: String, water_tier: int, cellar_cut: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F15 第 3 节规范值 + 变体动态偏移
	match port_id:
		"F15_S_E2":
			return PackedFloat32Array([1.00, 0.90, 0.85, 0.85, 0.25])
		"F15_N_E0":
			if water_tier >= 3:
				return PackedFloat32Array([0.75, 0.85, 0.80, 0.92, 0.10])
			return PackedFloat32Array([1.00, 0.90, 0.85, 0.85, 0.10])
		"F15_E_E1", "F15_W_E1":
			if water_tier >= 3:
				return PackedFloat32Array([1.00, 0.80, 0.65, 0.84, 0.20])
			return PackedFloat32Array([0.95, 0.75, 0.60, 0.80, 0.35])
		"F15_N_Em1":
			if water_tier >= 2:
				return PackedFloat32Array([0.20, 0.25, 0.15, 0.80, 0.05])
			if cellar_cut:
				return PackedFloat32Array([1.00, 0.75, 0.45, 0.78, 0.00])
			return PackedFloat32Array([0.95, 0.65, 0.35, 0.70, 0.00])
		"F15_UP_E3":
			return PackedFloat32Array([0.00, 0.95, 0.90, 0.85, 0.95])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, water_tier: int, cellar_cut: bool) -> String:
	var tag := "W%d/%s" % [water_tier, "CELLAR_CUT_DRY" if cellar_cut else "CLOSE_STD"]
	match port_id:
		"F15_S_E2":
			return "%s | AP_Nave(12x8) 上街高架街口（阶梯毛石挡土翼墙+1.5m 过街楼拱券套）" % tag
		"F15_N_E0":
			return "%s | AP_Nave(12x8) 下街石巷主口（天然桥接 8m 坡差）" % tag
		"F15_E_E1", "F15_W_E1":
			return "%s | AP_Gallery(6x4) E1 覆顶石巷（Close）连廊口" % tag
		"F15_N_Em1":
			return "%s | AP_Door(2.4x3.2) E-1 暗街地窖门（W2+ 淹封 / W0 虹吸排空干捷径）" % tag
		"F15_UP_E3":
			return "%s | AP_Shaft(12x8) 坡屋顶天窗与烟囱抽风口" % tag
	return tag

func _clear_generated_children() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.owner == null:
			remove_child(child)
			child.queue_free()

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	g.set_meta(GENERATED_META, true)
	add_child(g)
	return g

func _add_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	with_col: bool = false,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)

	if with_col and build_collision:
		var sb := StaticBody3D.new()
		sb.name = node_name + "_Col"
		sb.set_meta(GENERATED_META, true)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

func _add_cyl(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	radial_segments: int = 14,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = radial_segments
	mi.mesh = cm
	mi.material_override = mat
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)
	return mi

func _add_liminal_port(
	parent: Node3D,
	port_id: String,
	face: String,
	elev: String,
	pos: Vector3,
	family: String,
	ap_size: Vector2,
	buses: PackedStringArray
) -> Node3D:
	var p: Node3D = PortScript.new()
	p.name = port_id
	p.port_id = port_id
	p.face = face
	p.elevation_tag = elev
	p.position = pos
	p.aperture_family = family
	p.aperture_size = ap_size
	p.conductance = _compute_conductance(port_id, _water_tier, _cellar_cut)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _water_tier, _cellar_cut)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_close_arches() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1. F15_S_E2: S / E2(+8m) / AP_Nave(12x8)
	_add_liminal_port(ports_group, "F15_S_E2", "S", "E2", Vector3(12.0, 8.0, 28.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_edinburgh_close_arch_portal(trans_group, "Transition_F15_S_E2", Vector3(12.0, 8.0, 27.25), 180.0, 12.0, 8.0, 1.50, false)

	# 2. F15_N_E0: N / E0(0m) / AP_Nave(12x8)
	_add_liminal_port(ports_group, "F15_N_E0", "N", "E0", Vector3(12.0, 0.0, 0.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_edinburgh_close_arch_portal(trans_group, "Transition_F15_N_E0", Vector3(12.0, 0.0, 0.75), 0.0, 12.0, 8.0, 1.50, false)

	# 3-4. F15_E_E1 & F15_W_E1: E,W / E1(+4m) / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F15_E_E1", "E", "E1", Vector3(24.0, 4.0, 14.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_edinburgh_close_arch_portal(trans_group, "Transition_F15_E_E1", Vector3(23.25, 4.0, 14.0), -90.0, 6.0, 4.0, 1.40, false)

	_add_liminal_port(ports_group, "F15_W_E1", "W", "E1", Vector3(0.0, 4.0, 14.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_edinburgh_close_arch_portal(trans_group, "Transition_F15_W_E1", Vector3(0.75, 4.0, 14.0), 90.0, 6.0, 4.0, 1.40, false)

	# 5. F15_N_Em1: N / E-1(-4m) / AP_Door(2.4x3.2) — 地窖暗门
	_add_liminal_port(ports_group, "F15_N_Em1", "N", "E-1", Vector3(12.0, -4.0, 0.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["WaterBus"]))
	_build_edinburgh_close_arch_portal(trans_group, "Transition_F15_N_Em1", Vector3(12.0, -4.0, 0.75), 0.0, 2.4, 3.2, 1.35, true)

	# 6. F15_UP_E3: UP / 14.5m / AP_Shaft(12x8)
	_add_liminal_port(ports_group, "F15_UP_E3", "UP", "E3", Vector3(12.0, 14.5, 14.0), "AP_Shaft", Vector2(12.0, 8.0), PackedStringArray(["PressureBus"]))
	_build_roof_chimney_shaft_curb(trans_group, "Transition_F15_UP_E3", Vector3(12.0, 14.5, 14.0), 12.0, 8.0)

## 阶梯式毛石挡土翼墙 + 1.5m 过街楼拱券套 + 爱丁堡白瓷巷牌与煤气街灯（局部 +Z 指向石巷内）
func _build_edinburgh_close_arch_portal(
	parent: Node3D,
	portal_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	is_cellar_door: bool
) -> void:
	var root := Node3D.new()
	root.name = portal_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_stone := Mats.soot_sandstone()
	var mat_coping := Mats.honed_sandstone_coping()
	var mat_cobble := Mats.rain_granite_cobble()
	var mat_iron := Mats.black_cast_iron_stair()
	var mat_brass := Mats.brass_lamp_valve()
	var mat_sign := Mats.porcelain_close_sign()
	var mat_lamp := Mats.gas_streetlamp_glow()
	var mat_moss := Mats.moss_drain_stain()

	var hw := ap_w * 0.5
	var pier_w := 0.90

	# 1) 左右砂岩主墩 + 阶梯式毛石挡土翼墙（防坡地悬空）
	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + pier_w * 0.5)
		_add_box(root, "SandstonePier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.85, depth), mat_stone, Vector3.ZERO, true)
		_add_box(root, "SteppedWingWall_%s" % sname, Vector3(px + side_s * 0.65, ap_h * 0.35, depth * 0.35), Vector3(0.75, ap_h * 0.70, 0.70), mat_stone, Vector3.ZERO, true)
		_add_box(root, "MossDrainStreak_%s" % sname, Vector3(px - side_s * 0.42, 0.65, depth * 0.45), Vector3(0.14, 1.20, 0.18), mat_moss, Vector3.ZERO, false, false)

	# 2) 1.5m 纵深过街楼拱券套 + 磨光砂岩拱心石与雨洗鹅卵石门槛
	_add_box(root, "BridgeHouseLintel", Vector3(0.0, ap_h + 0.42, 0.0), Vector3(ap_w + pier_w * 2.0, 0.84, depth + 0.14), mat_stone, Vector3.ZERO, true)
	_add_box(root, "SandstoneKeystone", Vector3(0.0, ap_h + 0.45, depth * 0.52), Vector3(0.75, 1.02, 0.28), mat_coping, Vector3.ZERO, false)
	_add_box(root, "RainCobbleThreshold", Vector3(0.0, -0.08, 0.0), Vector3(ap_w, 0.16, depth + 0.22), mat_cobble, Vector3.ZERO, true)

	# 3) 爱丁堡窄巷白瓷门牌 + 黄铜框 + 煤气街灯
	_add_box(root, "BrassCloseSignFrame", Vector3(0.0, ap_h + 0.12, depth * 0.60), Vector3(1.50, 0.36, 0.06), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "PorcelainCloseSign", Vector3(0.0, ap_h + 0.12, depth * 0.63), Vector3(1.36, 0.26, 0.04), mat_sign, Vector3.ZERO, false, false)
	_add_cyl(root, "CloseGasStreetlamp", Vector3(hw + 0.35, ap_h - 0.45, depth * 0.58), 0.15, 0.28, mat_lamp, Vector3.ZERO, 12, false)

	if is_cellar_door:
		_add_box(root, "CellarIronBoltBar", Vector3(0.0, 1.25, depth * 0.54), Vector3(ap_w - 0.2, 0.12, 0.12), mat_iron, Vector3.ZERO, false)
		var flood := _add_box(root, "CellarFloodCurtain", Vector3(0.0, 1.20, 0.15), Vector3(ap_w - 0.3, 2.30, 0.45), Mats.close_flood_water(), Vector3.ZERO, false, false)
		flood.visible = (_water_tier >= 2)

## UP / 14.5m 坡屋顶天窗与烟囱抽风口
func _build_roof_chimney_shaft_curb(parent: Node3D, curb_name: String, center: Vector3, w: float, d: float) -> void:
	var root := Node3D.new()
	root.name = curb_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_roof := Mats.slate_pitched_roof()
	var mat_stone := Mats.soot_sandstone()
	var hw := w * 0.5
	var hd := d * 0.5
	_add_box(root, "RoofCurb_N", Vector3(0.0, 0.0, -hd), Vector3(w + 0.8, 0.70, 0.55), mat_roof, Vector3.ZERO, true)
	_add_box(root, "RoofCurb_S", Vector3(0.0, 0.0, hd), Vector3(w + 0.8, 0.70, 0.55), mat_roof, Vector3.ZERO, true)
	_add_box(root, "RoofCurb_W", Vector3(-hw, 0.0, 0.0), Vector3(0.55, 0.70, d), mat_stone, Vector3.ZERO, true)
	_add_box(root, "RoofCurb_E", Vector3(hw, 0.0, 0.0), Vector3(0.55, 0.70, d), mat_stone, Vector3.ZERO, true)

## 共用壁炉烟道、陡坡青铜暗渠与窗洞红色平衡锤
func _build_chimney_flue_waveguide_hardware() -> void:
	var group := _make_group("ChimneyFlueWaveguide")
	var mat_stone := Mats.soot_sandstone()
	var mat_culvert := Mats.bronze_culvert()
	var mat_weight := Mats.red_counterweight()

	# 共用壁炉烟道竖井（x=4.2, z=14.0, y=-4..15）
	_add_box(group, "SharedChimneyFlueStack", Vector3(4.2, 5.5, 14.0), Vector3(1.10, 19.0, 1.10), mat_stone, Vector3.ZERO, false)
	# 陡坡明敷青铜暗渠与窗洞红色平衡锤
	_add_cyl(group, "SteepBronzeCulvert", Vector3(19.6, 2.0, 14.0), 0.28, 22.0, mat_culvert, Vector3(68.0, 0.0, 0.0), 12, false)
	_add_cyl(group, "RedLevelCounterweight", Vector3(12.0, 4.2, 22.0), 0.28, 0.95, mat_weight, Vector3.ZERO, 12, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_EdinburghClose"
	area.position = Vector3(12.0, 4.0, 14.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_1"
	area.reverb_bus_amount = 0.42
	area.reverb_bus_uniformity = 0.78
	area.add_to_group(&"reverb_zone")
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F15")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_1")
	area.set_meta(&"rt60_seconds", 1.9)
	area.set_meta(&"room_size", 0.58)
	area.set_meta(&"damping", 0.44)
	area.set_meta(&"wet", 0.42)
	area.set_meta(&"predelay_msec", 28.0)
	area.set_meta(&"noise_floor_dba", 35.0)

	var col := CollisionShape3D.new()
	col.name = "EdinburghCloseBox"
	var box := BoxShape3D.new()
	box.size = Vector3(22.0, 22.0, 26.0)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_culvert_drip_floor",
			"pos": Vector3(19.6, -2.5, 10.0),
			"role": "acoustic_ambient",
			"label": "Culvert Seepage Drip & Flue Draft Floor (35dBA)",
		},
		{
			"id": "aco_chimney_flue_draft",
			"pos": Vector3(4.2, 8.5, 14.0),
			"role": "acoustic_waveguide",
			"label": "Shared Fireplace Chimney Flue Cross-Floor Winch Waveguide",
		},
		{
			"id": "aco_cellar_bolt_slam",
			"pos": Vector3(12.0, -2.8, 1.5),
			"role": "acoustic_transient",
			"label": "Cellar Iron Bolt Heavy Slam (82dBA, +47dB)",
		},
		{
			"id": "aco_close_step_waveguide",
			"pos": Vector3(12.0, 4.2, 14.0),
			"role": "acoustic_waveguide",
			"label": "Narrow Close Stepped Foldback Waveguide (250-1800Hz Upward Misdirection)",
		},
		{
			"id": "aco_cobble_step_contrast",
			"pos": Vector3(12.0, 0.3, 6.0),
			"role": "acoustic_contrast",
			"label": "Steep Cobble Stair Footstep Contrast (64dBA, +29dB)",
		},
	]

	for item in anchors_data:
		var a: Node3D = AnchorScript.new()
		a.name = "Anchor_" + String(item["id"])
		a.anchor_id = String(item["id"])
		a.position = item["pos"] as Vector3
		a.role = String(item["role"])
		a.label = String(item["label"])
		a.set_meta(GENERATED_META, true)
		group.add_child(a)
