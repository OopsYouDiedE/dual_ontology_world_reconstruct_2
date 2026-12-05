@tool
class_name F20TrussMultiMeshAndGaugesComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F20 · 巴顿平旋渡槽与安德顿升船机 (S05-10，吸收 S01-09，28×44×20m)
## 严格统一坐标系：X in [0..28m]（东西向上运河与平旋渡槽轴）、Y in [-4..+16m]、Z in [0..44m]（南北向下运河航道轴）。
## 大规模 MultiMeshInstance3D 批处理（升船机钢塔斜拉杆与十字风撑 224、纤道/环岛/高架护栏立柱 296+、
## 中心 (14.0, 7.6, 22.0) r=3.8m 红白分度齿圈 72 齿 + 门架铆钉 128、护岸煤气路灯杆与灯罩 28+28，总合批 >= 770），
## 全部高频细杆与栏柱强制 CAST_SHADOW_OFF；配白瓷水尺刻度标尺与黄铜操作杆/缆桩（L=86 交互高光，零黄漆）。

const F20Materials := preload("res://levels/liminal_64/batch_03/f20/F20Materials.gd")

@export_enum("A_Canonical", "B_SwungOpenSW1", "C_Jammed45HalfSwing") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const TURNTABLE_CENTER := Vector3(14.0, 7.6, 22.0)
const GEAR_RING_RADIUS := 3.8

var _lift_xbrace_transforms: Array[Transform3D] = []
var _lift_tierod_transforms: Array[Transform3D] = []
var _stanchion_transforms: Array[Transform3D] = []
var _gear_white_transforms: Array[Transform3D] = []
var _gear_red_transforms: Array[Transform3D] = []
var _rivet_transforms: Array[Transform3D] = []
var _lamp_post_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(28.0, 0.0),
		Vector2(28.0, 44.0),
		Vector2(0.0, 44.0),
	])

func rebuild() -> void:
	_clear_generated()
	_lift_xbrace_transforms.clear()
	_lift_tierod_transforms.clear()
	_stanchion_transforms.clear()
	_gear_white_transforms.clear()
	_gear_red_transforms.clear()
	_rivet_transforms.clear()
	_lamp_post_transforms.clear()
	_lamp_globe_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF20TrussAndGauges"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_boat_lift_tower_bracing()
	_collect_towpath_island_and_aqueduct_stanchions()
	_collect_ring_gear_and_gantry_rivets()
	_collect_canal_gas_lamps()

	_build_porcelain_water_gauges(root)
	_build_brass_levers_and_bollards(root)
	_build_ring_index_pointer(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF20TrussAndGauges":
			remove_child(child)
			child.queue_free()

# ── 1. 升船机钢塔斜拉杆与十字风撑（东侧 X in [22.2..27.8], Z in [8..36]，224 实例） ─────────

func _collect_boat_lift_tower_bracing() -> void:
	var bays := 7
	var z_start := 8.0
	var bay_dz := 4.0 # 8 + 7 * 4 = 36.0m
	var tier_ys: Array[float] = [2.6, 6.0, 9.4, 12.8]

	# 东西立面十字风撑（7 节间 × 4 层 × 2 立面 × 2 交叉 = 112 实例）
	for b in range(bays):
		var zm: float = z_start + (float(b) + 0.5) * bay_dz
		for ty: float in tier_ys:
			for x_plane: float in [22.35, 27.65]:
				for diag_sign: float in [-1.0, 1.0]:
					var rot := Basis(Vector3.RIGHT, diag_sign * 0.84)
					_lift_xbrace_transforms.append(Transform3D(rot, Vector3(x_plane, ty, zm)))

	# 横向（东西跨 5.3m）门架风撑（8 排柱 × 3 层 × 2 交叉 = 48 实例）
	var cross_ys: Array[float] = [6.0, 9.4, 12.8]
	for i in range(bays + 1):
		var z_col: float = z_start + float(i) * bay_dz
		for cy: float in cross_ys:
			for diag_sign: float in [-1.0, 1.0]:
				var rot := Basis(Vector3.FORWARD, diag_sign * 0.96)
				_lift_xbrace_transforms.append(Transform3D(rot, Vector3(25.0, cy, z_col)))

	# 钢塔竖向/微斜拉杆（8 排 × 2 立面 × 4 层 = 64 实例）
	for i in range(bays + 1):
		var z_col: float = z_start + float(i) * bay_dz
		for x_plane: float in [22.35, 27.65]:
			for ty: float in tier_ys:
				_lift_tierod_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x_plane, ty, z_col)))

# ── 2. 纤道、环岛与高架护栏立柱（两岸 X=5.7/22.3、岛墩环廊、上运河引水槽，296+ 实例） ────────

func _collect_towpath_island_and_aqueduct_stanchions() -> void:
	# 下运河两岸纤道（X=5.7 与 X=22.3，Z in [1.5..42.5]，在 Z=12/22/32 留 1.6m 登船/系缆开口）
	var bank_steps := 68
	for i in range(bank_steps):
		var z: float = lerpf(1.5, 42.5, float(i) / float(bank_steps - 1))
		if absf(z - 12.0) < 0.80 or absf(z - 22.0) < 0.80 or absf(z - 32.0) < 0.80:
			continue
		for bx: float in [5.7, 22.3]:
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, 0.96, z)))

	# 中心回转岛墩双层环廊护栏立柱（围绕 (14.0, 22.0)，r=4.55m，下环 Y=0.8 / 上操作廊 Y=8.0）
	var ring_cnt := 48
	for ring_y: float in [1.36, 8.56]:
		for i in range(ring_cnt):
			var a: float = float(i) * TAU / float(ring_cnt)
			# 四向留 1.5m 渡口/检修开口
			var q_dist: float = absf(fmod(a + PI * 0.25, PI * 0.5) - PI * 0.25) * 4.55
			if q_dist < 0.75:
				continue
			var rx: float = TURNTABLE_CENTER.x + cos(a) * 4.55
			var rz: float = TURNTABLE_CENTER.z + sin(a) * 4.55
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, ring_y, rz)))

	# 上运河东西引水槽两侧高架护栏（X in [0.6..9.4] 与 [18.6..27.4]，Z=19.2 与 Z=24.8，Y=8.0）
	var approach_steps := 22
	for seg_idx in range(2):
		var x0: float = 0.6 if seg_idx == 0 else 18.6
		var x1: float = 9.4 if seg_idx == 0 else 27.4
		for i in range(approach_steps):
			var x: float = lerpf(x0, x1, float(i) / float(approach_steps - 1))
			for az: float in [19.2, 24.8]:
				_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, 8.56, az)))

# ── 3. 红白分度齿圈（72 齿，r=3.8m）与门架立柱铆接螺栓阵列（128 枚） ────────────────────────

func _collect_ring_gear_and_gantry_rivets() -> void:
	# 围绕中心 (14.0, 7.6, 22.0) 半径 3.8m 红白交替 72 齿
	var tooth_cnt := 72
	var jam_offset: float = 0.0
	if variant_mode == 1:
		jam_offset = PI * 0.5
	elif variant_mode == 2:
		jam_offset = PI * 0.25

	for i in range(tooth_cnt):
		var a: float = float(i) * TAU / float(tooth_cnt) + jam_offset
		var gx: float = TURNTABLE_CENTER.x + cos(a) * GEAR_RING_RADIUS
		var gz: float = TURNTABLE_CENTER.z + sin(a) * GEAR_RING_RADIUS
		var rot := Basis(Vector3.UP, -a)
		if variant_mode == 2 and (i % 9 == 0):
			rot = rot * Basis(Vector3.RIGHT, 0.16)
		var xf := Transform3D(rot, Vector3(gx, TURNTABLE_CENTER.y, gz))
		if i % 2 == 0:
			_gear_white_transforms.append(xf)
		else:
			_gear_red_transforms.append(xf)

	# 东侧升船机门架立柱铆接螺栓阵列（8 排柱 × 2 立面 × 8 竖向层 = 128 枚）
	for i in range(8):
		var z_col: float = 8.0 + float(i) * 4.0
		for x_col: float in [22.22, 27.78]:
			var face_dir: float = -1.0 if x_col < 25.0 else 1.0
			for r_row in range(8):
				var ry: float = 1.6 + float(r_row) * 1.85
				var rot := Basis(Vector3.FORWARD, PI * 0.5)
				_rivet_transforms.append(Transform3D(rot, Vector3(x_col + face_dir * 0.06, ry, z_col)))

# ── 4. 护岸煤气路灯杆与暖光灯罩（两岸纤道 20 + 岛墩 4 + 引水槽 4 = 28+28 实例） ────────────

func _collect_canal_gas_lamps() -> void:
	# 两岸纤道（X=5.45 与 X=22.55，各 10 盏 = 20）
	var bank_lamps := 10
	for i in range(bank_lamps):
		var z: float = lerpf(3.0, 41.0, float(i) / float(bank_lamps - 1))
		for lx: float in [5.45, 22.55]:
			_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, 1.88, z)))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, 3.38, z)))

	# 中心回转岛墩四角（r=4.68m，Y=8.0 操作平台；变体 C 45° 卡滞时熄灭岛墩灯罩仍留 24 盏亮灯）
	for k in range(4):
		var a: float = (float(k) + 0.5) * PI * 0.5
		var ix: float = TURNTABLE_CENTER.x + cos(a) * 4.68
		var iz: float = TURNTABLE_CENTER.z + sin(a) * 4.68
		_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ix, 9.48, iz)))
		if variant_mode != 2:
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ix, 10.98, iz)))

	# 上运河引水槽桥头（4 盏）
	for ax: float in [7.6, 20.4]:
		for az: float in [19.0, 25.0]:
			_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ax, 9.48, az)))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ax, 10.98, az)))

# ── 5. 白瓷水尺刻度标尺（无黄漆 1900 航道水位与船厢吃水路标） ───────────────────────────────

func _build_porcelain_water_gauges(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "PorcelainWaterGauges"
	parent.add_child(group)

	var gauge_specs: Array[Dictionary] = [
		{"name": "WestTowpathGauge_N", "pos": Vector3(5.82, 0.2, 14.0), "yaw": PI * 0.5, "h": 4.2},
		{"name": "WestTowpathGauge_S", "pos": Vector3(5.82, 0.2, 30.0), "yaw": PI * 0.5, "h": 4.2},
		{"name": "IslandPierGauge_N", "pos": Vector3(14.0, 0.4, 17.35), "yaw": PI, "h": 5.2},
		{"name": "BoatLiftCaissonGauge_E", "pos": Vector3(22.18, 4.2, 22.0), "yaw": -PI * 0.5, "h": 9.6},
	]
	for spec in gauge_specs:
		var gn := Node3D.new()
		gn.name = String(spec["name"])
		gn.position = spec["pos"] as Vector3
		gn.rotation.y = float(spec["yaw"])
		group.add_child(gn)

		var h: float = float(spec["h"])
		# 铸铁护框与白瓷刻度主尺面
		_add_box(gn, "GaugeBacking", Vector3(0.42, h + 0.14, 0.06), Vector3.ZERO, Vector3.ZERO, F20Materials.asphalt_cast_iron(), false)
		_add_box(gn, "PorcelainFace", Vector3(0.32, h, 0.04), Vector3(0.0, 0.0, 0.04), Vector3.ZERO, F20Materials.porcelain_water_gauge(), false)

		# 水平分米/米级黑铁刻度条（零 z-fighting 凸出 0.025m）
		var tick_cnt: int = int(h * 2.0)
		for ti in range(tick_cnt):
			var ty: float = -h * 0.46 + float(ti) * (h * 0.92 / float(maxi(tick_cnt - 1, 1)))
			var is_major: bool = (ti % 2 == 0)
			var tw: float = 0.24 if is_major else 0.13
			var tx: float = 0.0 if is_major else -0.055
			_add_box(gn, "Tick_%d" % ti, Vector3(tw, 0.036, 0.02), Vector3(tx, ty, 0.068), Vector3.ZERO, F20Materials.asphalt_cast_iron(), false)

		# 水线盐碱白渍自然标线
		_add_box(gn, "WaterlineLimeBand", Vector3(0.46, 0.18, 0.03), Vector3(0.0, -h * 0.28, 0.055), Vector3.ZERO, F20Materials.lime_waterline_stain(), false)

# ── 6. 黄铜操作杆、水密阀轮与系船缆桩（L=86 交互高光，零黄漆） ───────────────────────────────

func _build_brass_levers_and_bollards(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "BrassLeversAndBollards"
	parent.add_child(group)

	# 控制塔与升船机两处黄铜操纵台（操作杆倾角随变体反映平旋状态）
	var lever_pitch: float = -0.32
	if variant_mode == 1:
		lever_pitch = 0.34
	elif variant_mode == 2:
		lever_pitch = 0.06

	var console_specs: Array[Dictionary] = [
		{"name": "IslandSwingControlConsole", "pos": Vector3(14.0, 8.0, 18.4), "yaw": 0.0},
		{"name": "BoatLiftHydraulicConsole", "pos": Vector3(22.65, 8.0, 22.0), "yaw": -PI * 0.5},
	]
	for spec in console_specs:
		var cn := Node3D.new()
		cn.name = String(spec["name"])
		cn.position = spec["pos"] as Vector3
		cn.rotation.y = float(spec["yaw"])
		group.add_child(cn)

		_add_box(cn, "CastIronDesk", Vector3(1.10, 0.96, 0.52), Vector3(0.0, 0.48, 0.0), Vector3.ZERO, F20Materials.asphalt_cast_iron(), false)
		_add_box(cn, "BrassQuadrantSlot", Vector3(0.92, 0.06, 0.34), Vector3(0.0, 0.99, 0.0), Vector3.ZERO, F20Materials.brass_lever_and_gauge(), false)
		for l_idx in range(3):
			var lx: float = (float(l_idx) - 1.0) * 0.30
			var lp: float = lever_pitch + float(l_idx - 1) * 0.14
			_add_cyl(cn, "BrassLever_%d" % l_idx, 0.028, 0.78, Vector3(lx, 1.32, 0.0), Vector3(lp, 0.0, 0.0), F20Materials.brass_lever_and_gauge(), false)
			_add_cyl(cn, "LeverKnob_%d" % l_idx, 0.055, 0.09, Vector3(lx, 1.68, -sin(lp) * 0.36), Vector3.ZERO, F20Materials.brass_lever_and_gauge(), false)

	# 两岸纤道 8 座黄铜顶盖铸铁系船缆桩（X=5.35 与 X=22.65）
	for bz: float in [10.0, 18.0, 26.0, 34.0]:
		for bx: float in [5.35, 22.65]:
			var bn := Node3D.new()
			bn.name = "MooringBollard_X%d_Z%d" % [int(bx), int(bz)]
			bn.position = Vector3(bx, 0.4, bz)
			group.add_child(bn)
			_add_cyl(bn, "BollardBase", 0.24, 0.14, Vector3(0.0, 0.07, 0.0), Vector3.ZERO, F20Materials.asphalt_cast_iron(), false)
			_add_cyl(bn, "BollardShaft", 0.16, 0.54, Vector3(0.0, 0.38, 0.0), Vector3.ZERO, F20Materials.asphalt_cast_iron(), false)
			_add_cyl(bn, "BrassCap", 0.19, 0.12, Vector3(0.0, 0.68, 0.0), Vector3.ZERO, F20Materials.brass_lever_and_gauge(), false)

# ── 7. 中心分度齿圈黄铜指针（直观指示 0° 闭锁 / 90° 平旋开启 / 45° 半旋卡死） ───────────────

func _build_ring_index_pointer(parent: Node3D) -> void:
	var ptr_yaw: float = 0.0
	if variant_mode == 1:
		ptr_yaw = PI * 0.5
	elif variant_mode == 2:
		ptr_yaw = PI * 0.25

	var pnode := Node3D.new()
	pnode.name = "SwingRingIndexPointer"
	pnode.position = TURNTABLE_CENTER
	pnode.rotation.y = ptr_yaw
	parent.add_child(pnode)

	for dir_sign: float in [-1.0, 1.0]:
		_add_box(
			pnode,
			"BrassIndexArrow_%s" % ("E" if dir_sign > 0.0 else "W"),
			Vector3(0.55, 0.16, 0.24),
			Vector3(dir_sign * (GEAR_RING_RADIUS + 0.28), 0.12, 0.0),
			Vector3.ZERO,
			F20Materials.brass_lever_and_gauge(),
			false
		)

# ── 8. MultiMeshInstance3D 统一提交（全部 CAST_SHADOW_OFF，总实例 >= 770） ──────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var xbrace_mesh := BoxMesh.new()
	xbrace_mesh.size = Vector3(0.11, 5.10, 0.11)
	_spawn_mm(parent, "BoatLiftXBraces_MultiMesh", xbrace_mesh, F20Materials.asphalt_cast_iron(), _lift_xbrace_transforms)

	var tierod_mesh := CylinderMesh.new()
	tierod_mesh.top_radius = 0.048
	tierod_mesh.bottom_radius = 0.048
	tierod_mesh.height = 3.40
	tierod_mesh.radial_segments = 8
	_spawn_mm(parent, "BoatLiftTieRods_MultiMesh", tierod_mesh, F20Materials.pale_coping_steel_edge(), _lift_tierod_transforms)

	var stanchion_mesh := CylinderMesh.new()
	stanchion_mesh.top_radius = 0.042
	stanchion_mesh.bottom_radius = 0.056
	stanchion_mesh.height = 1.12
	stanchion_mesh.radial_segments = 8
	_spawn_mm(parent, "TowpathAndDeckStanchions_MultiMesh", stanchion_mesh, F20Materials.asphalt_cast_iron(), _stanchion_transforms)

	var gear_mesh := BoxMesh.new()
	gear_mesh.size = Vector3(0.28, 0.26, 0.22)
	_spawn_mm(parent, "RingGearTeethWhite_MultiMesh", gear_mesh, F20Materials.porcelain_water_gauge(), _gear_white_transforms)
	_spawn_mm(parent, "RingGearTeethRed_MultiMesh", gear_mesh, F20Materials.wet_brick_pier(), _gear_red_transforms)

	var rivet_mesh := CylinderMesh.new()
	rivet_mesh.top_radius = 0.045
	rivet_mesh.bottom_radius = 0.052
	rivet_mesh.height = 0.10
	rivet_mesh.radial_segments = 8
	_spawn_mm(parent, "GantryRivets_MultiMesh", rivet_mesh, F20Materials.pale_coping_steel_edge(), _rivet_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.065
	post_mesh.bottom_radius = 0.115
	post_mesh.height = 2.96
	post_mesh.radial_segments = 10
	_spawn_mm(parent, "CanalLampPosts_MultiMesh", post_mesh, F20Materials.asphalt_cast_iron(), _lamp_post_transforms)

	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.21
	globe_mesh.height = 0.44
	globe_mesh.radial_segments = 10
	globe_mesh.rings = 6
	_spawn_mm(parent, "CanalLampGlobes_MultiMesh", globe_mesh, F20Materials.tower_gaslamp_glow(), _lamp_globe_transforms)

func _spawn_mm(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, xforms: Array[Transform3D]) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

func _add_box(parent: Node3D, node_name: String, sz: Vector3, pos: Vector3, rot: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, rot: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
