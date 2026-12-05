@tool
class_name F21TrussMultiMeshAndGridComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F21 · 重型铸造厂与三轴桥式行车厅 (S06-05，24×48×20m)
## 严格统一坐标系：X in [0..24m]、Y in [-4..+16m]、Z in [0..48m]。
## 大规模 MultiMeshInstance3D 批处理（波朗索屋架斜腹杆与檩条 176+80=256、E1/E2/E3 护栏立柱与高窗窗棂 248+100=348、
## 双肢钢柱铆钉与地坪 4m 浅白网格标条 132+74=206、排架工业壁灯罩/灯芯/砂箱铸型/吨位标牌 44+44+36+22=146，总合批 >= 940），
## 全部高频细杆、窗棂与栏柱强制 CAST_SHADOW_OFF，全部材质由 F21Materials 供给，零黄漆。

const F21Materials := preload("res://levels/liminal_64/batch_03/f21/F21Materials.gd")

@export_enum("A_Canonical", "B_QuenchDropX3", "C_BlueFlameBlastJam") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const HALL_W := 24.0
const HALL_L := 48.0
const EAVE_Y := 12.0
const RIDGE_Y := 15.5

var _web_strut_transforms: Array[Transform3D] = []
var _purlin_transforms: Array[Transform3D] = []
var _stanchion_transforms: Array[Transform3D] = []
var _mullion_transforms: Array[Transform3D] = []
var _rivet_transforms: Array[Transform3D] = []
var _grid_x_transforms: Array[Transform3D] = []
var _grid_z_transforms: Array[Transform3D] = []
var _lamp_shade_transforms: Array[Transform3D] = []
var _lamp_glow_transforms: Array[Transform3D] = []
var _sand_flask_transforms: Array[Transform3D] = []
var _plaque_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(HALL_W, 0.0),
		Vector2(HALL_W, HALL_L),
		Vector2(0.0, HALL_L),
	])

func _roof_y(x: float) -> float:
	var dx: float = absf(x - HALL_W * 0.5)
	var t: float = clampf(1.0 - dx / (HALL_W * 0.5 - 1.0), 0.0, 1.0)
	return lerpf(EAVE_Y, RIDGE_Y, t)

func rebuild() -> void:
	_clear_generated()
	_web_strut_transforms.clear()
	_purlin_transforms.clear()
	_stanchion_transforms.clear()
	_mullion_transforms.clear()
	_rivet_transforms.clear()
	_grid_x_transforms.clear()
	_grid_z_transforms.clear()
	_lamp_shade_transforms.clear()
	_lamp_glow_transforms.clear()
	_sand_flask_transforms.clear()
	_plaque_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF21TrussAndGrid"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_polonceau_truss_and_purlins()
	_collect_e1_e2_e3_stanchions_and_mullions()
	_collect_column_rivets_and_floor_grid()
	_collect_lamps_sand_flasks_and_plaques()

	_build_hero_crane_consoles_and_tonnage_signs(root)
	_build_variant_wayfinding_accents(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF21TrussAndGrid":
			remove_child(child)
			child.queue_free()

# ── 1. 波朗索屋架斜腹杆与檩条阵列（Z=4..44m，Y=12..15.5m，176 + 80 = 256 实例） ──────────────

func _collect_polonceau_truss_and_purlins() -> void:
	# 11 榀波朗索屋架（Z=4..44，每 4m 一榀），每榀双坡各 8 根斜腹杆与拉杆 = 176 实例
	for bay_i in range(11):
		var z: float = 4.0 + float(bay_i) * 4.0
		for side_sign: float in [-1.0, 1.0]:
			var xs: Array[float] = [2.6, 5.2, 7.8, 10.2]
			for idx in range(xs.size()):
				var px: float = 12.0 + side_sign * xs[idx]
				var top_y: float = _roof_y(px)
				var mid_y: float = 0.5 * (EAVE_Y + top_y)
				# 正反斜腹杆成对布置构成波朗索三角形腹杆网
				for diag_sign: float in [-1.0, 1.0]:
					var rot_z: float = side_sign * diag_sign * (0.48 + float(idx) * 0.08)
					var b := Basis(Vector3.FORWARD, rot_z)
					_web_strut_transforms.append(Transform3D(b, Vector3(px, mid_y, z)))

	# 10 个屋面节间 × 8 道纵向檩条 = 80 实例
	var purlin_xs: Array[float] = [2.4, 5.0, 7.6, 10.2, 13.8, 16.4, 19.0, 21.6]
	for bay_i in range(10):
		var zm: float = 6.0 + float(bay_i) * 4.0
		for px: float in purlin_xs:
			var py: float = _roof_y(px) + 0.14
			var pitch_z: float = -0.30 if px < 12.0 else 0.30
			var b := Basis(Vector3.FORWARD, pitch_z)
			_purlin_transforms.append(Transform3D(b, Vector3(px, py, zm)))

# ── 2. E1/E2/E3 铸铁护栏立柱与高窗铁窗棂（240+ + 100 = 340+ 实例） ─────────────────────────

func _collect_e1_e2_e3_stanchions_and_mullions() -> void:
	# E1 地坪铸坑与淬火池周边护栏（Y=0.0，X=6.2/17.8，Z=14..34，留 1.6m 吊装/下坑口）
	var e1_steps := 34
	for i in range(e1_steps):
		var z: float = lerpf(14.0, 34.0, float(i) / float(e1_steps - 1))
		if absf(z - 24.0) < 0.80:
			continue
		for ex: float in [6.2, 17.8]:
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ex, 0.56, z)))

	# E2 夹层行车操作廊护栏（Y=5.0，X=2.8/21.2，Z=2..46，在 Z=12/24/36 留 1.6m 梯口）
	var e2_steps := 52
	for i in range(e2_steps):
		var z: float = lerpf(2.0, 46.0, float(i) / float(e2_steps - 1))
		if absf(z - 12.0) < 0.80 or absf(z - 24.0) < 0.80 or absf(z - 36.0) < 0.80:
			continue
		for ex: float in [2.8, 21.2]:
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ex, 5.56, z)))

	# E3 顶部行车轨检修天桥护栏（Y=10.5，X=2.6/21.4，Z=2..46，在 Z=24 留 1.6m 登车口）
	var e3_steps := 48
	for i in range(e3_steps):
		var z: float = lerpf(2.0, 46.0, float(i) / float(e3_steps - 1))
		if absf(z - 24.0) < 0.80:
			continue
		for ex: float in [2.6, 21.4]:
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ex, 11.06, z)))

	# 东西外墙高拱工业钢窗竖向铁窗棂（10 窗间 × 2 侧 × 5 根 = 100 实例）
	for win_i in range(10):
		var zc: float = 6.0 + float(win_i) * 4.0
		for wx: float in [0.42, 23.58]:
			for m_i in range(5):
				var mz: float = zc + (float(m_i) - 2.0) * 0.52
				_mullion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(wx, 8.2, mz)))

# ── 3. 双肢钢柱铆钉阵列与地坪 4m 浅白坐标网格标条（132 + 74 = 206 实例，无黄漆） ────────────

func _collect_column_rivets_and_floor_grid() -> void:
	# 11 排双肢钢柱 × 2 侧 × 6 竖向铆钉节点 = 132 实例
	for bay_i in range(11):
		var z: float = 4.0 + float(bay_i) * 4.0
		for cx: float in [1.18, 22.82]:
			var in_dir: float = 1.0 if cx < 12.0 else -1.0
			for row in range(6):
				var ry: float = 1.4 + float(row) * 1.95
				var rot := Basis(Vector3.FORWARD, PI * 0.5)
				_rivet_transforms.append(Transform3D(rot, Vector3(cx + in_dir * 0.08, ry, z)))

	# 地坪 4m 浅白石英砂/亮钢坐标网格标条（Y=0.015m 避免 z-fighting，零黄漆）
	# 横向（沿 X）：11 条 Z=4..44 × 4 段 = 44 条
	for bay_i in range(11):
		var z: float = 4.0 + float(bay_i) * 4.0
		for seg_x: float in [4.5, 9.5, 14.5, 19.5]:
			_grid_x_transforms.append(Transform3D(Basis.IDENTITY, Vector3(seg_x, 0.015, z)))

	# 纵向（沿 Z）：5 条 X=4,8,12,16,20 × 6 段 = 30 条
	for gx: float in [4.0, 8.0, 12.0, 16.0, 20.0]:
		for seg_i in range(6):
			var gz: float = 7.2 + float(seg_i) * 6.7
			_grid_z_transforms.append(Transform3D(Basis.IDENTITY, Vector3(gx, 0.015, gz)))

# ── 4. 排架工业壁灯罩、砂箱铸型阵列与白瓷吨位/坐标标牌（44 + 44 + 36 + 22 = 146 实例） ──────

func _collect_lamps_sand_flasks_and_plaques() -> void:
	# 11 排架 × 2 侧 × 2 层（E1 4.2m / E2 9.2m）工业搪瓷壁灯罩与灯芯 = 44 + 44
	for bay_i in range(11):
		var z: float = 4.0 + float(bay_i) * 4.0
		for wx: float in [1.55, 22.45]:
			var in_dir: float = 1.0 if wx < 12.0 else -1.0
			for ly: float in [4.2, 9.2]:
				_lamp_shade_transforms.append(Transform3D(Basis.IDENTITY, Vector3(wx + in_dir * 0.25, ly, z)))
				_lamp_glow_transforms.append(Transform3D(Basis.IDENTITY, Vector3(wx + in_dir * 0.25, ly - 0.16, z)))

	# 东西铸造工位砂箱铸型阵列（18 组 × 2 侧 = 36 实例）
	for i in range(9):
		var z: float = 6.0 + float(i) * 4.4
		for fx: float in [3.8, 5.1, 18.9, 20.2]:
			var yaw: float = float((i * 17 + int(fx) * 13) % 7 - 3) * 0.04
			_sand_flask_transforms.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(fx, 0.36, z)))

	# 每 4m 柱身白瓷/黄铜吨位与网格坐标标牌（11 排 × 2 侧 = 22 实例）
	for bay_i in range(11):
		var z: float = 4.0 + float(bay_i) * 4.0
		for wx: float in [1.34, 22.66]:
			var yaw: float = PI * 0.5 if wx < 12.0 else -PI * 0.5
			_plaque_transforms.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(wx, 2.35, z)))

# ── 5. 黄铜行车操纵台与 25T 吨位主标牌（L=86 交互高光） ────────────────────────────────────

func _build_hero_crane_consoles_and_tonnage_signs(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "HeroCraneConsolesAndTonnageSigns"
	parent.add_child(group)

	var console_specs: Array[Dictionary] = [
		{"name": "E1_FloorDispatchConsole", "pos": Vector3(3.1, 0.0, 24.0), "yaw": PI * 0.5},
		{"name": "E2_GalleryCraneConsole", "pos": Vector3(2.9, 5.0, 24.0), "yaw": PI * 0.5},
		{"name": "E3_RunwayDockConsole", "pos": Vector3(2.8, 10.5, 24.0), "yaw": PI * 0.5},
	]
	for spec in console_specs:
		var cn := Node3D.new()
		cn.name = String(spec["name"])
		cn.position = spec["pos"] as Vector3
		cn.rotation.y = float(spec["yaw"])
		group.add_child(cn)

		_add_box(cn, "CastIronStand", Vector3(0.95, 0.96, 0.48), Vector3(0.0, 0.48, 0.0), Vector3.ZERO, F21Materials.soot_steel_truss(), false)
		_add_box(cn, "BrassControlPlate", Vector3(0.84, 0.05, 0.36), Vector3(0.0, 0.985, 0.0), Vector3.ZERO, F21Materials.brass_lever_and_tonnage_plate(), false)
		for li in range(3):
			var lx: float = (float(li) - 1.0) * 0.26
			var tilt: float = -0.28 + float(variant_mode) * 0.22 + float(li - 1) * 0.10
			_add_cyl(cn, "BrassAxisLever_%d" % li, 0.025, 0.72, Vector3(lx, 1.32, 0.0), Vector3(tilt, 0.0, 0.0), F21Materials.brass_lever_and_tonnage_plate(), false)

	# 顶部行车大梁黄铜吨位铭牌（Z=12 / 24 / 36）
	for tz: float in [12.0, 24.0, 36.0]:
		_add_box(group, "TonnagePlaque_Z%d" % int(tz), Vector3(2.2, 0.62, 0.08), Vector3(12.0, 11.4, tz), Vector3.ZERO, F21Materials.brass_lever_and_tonnage_plate(), false)

# ── 6. 变体专属视觉反馈（变体 B 淬火池 X3 石英砂引路 / 变体 C 石墨涂黑防倒影窗与青焰） ──────

func _build_variant_wayfinding_accents(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "VariantWayfindingAccents"
	parent.add_child(group)

	# E2 行车观察室玻璃（变体 C 涂覆石墨机油防倒影）
	var glass_mat: Material = F21Materials.graphite_smeared_glass() if variant_mode == 2 else F21Materials.cab_glass_pane()
	_add_box(group, "E2_ObservationCabGlass", Vector3(0.08, 2.2, 4.4), Vector3(3.05, 6.4, 24.0), Vector3.ZERO, glass_mat, false)

	if variant_mode == 1:
		# 变体 B：直指 X3 淬火落坑（Z=28m）的浅白石英砂撒漏引导带与亮钢坑沿
		_add_box(group, "QuenchDropSandTrail", Vector3(1.10, 0.024, 9.6), Vector3(12.0, 0.022, 28.0), Vector3.ZERO, F21Materials.quartz_sand_wayfinding(), false)
		_add_box(group, "QuenchDropCurbHighlight", Vector3(6.4, 0.05, 0.24), Vector3(12.0, 0.035, 32.8), Vector3.ZERO, F21Materials.pale_pit_curb_and_rail(), false)
	elif variant_mode == 2:
		# 变体 C：焦炉煤气青焰震爆喷口（沿东西炉壁 Z=16 / 24 / 32）
		for fz: float in [16.0, 24.0, 32.0]:
			for fx: float in [2.1, 21.9]:
				_add_cyl(group, "BlueFlameVent_X%d_Z%d" % [int(fx), int(fz)], 0.32, 1.45, Vector3(fx, 1.85, fz), Vector3.ZERO, F21Materials.blue_flame_hazard_glow(), false)

# ── 7. MultiMeshInstance3D 统一提交（全部 CAST_SHADOW_OFF，总实例 >= 940） ──────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var strut_mesh := BoxMesh.new()
	strut_mesh.size = Vector3(0.09, 2.35, 0.09)
	_spawn_mm(parent, "PolonceauWebStruts_MultiMesh", strut_mesh, F21Materials.soot_steel_truss(), _web_strut_transforms)

	var purlin_mesh := BoxMesh.new()
	purlin_mesh.size = Vector3(0.14, 0.18, 3.92)
	_spawn_mm(parent, "RoofPurlins_MultiMesh", purlin_mesh, F21Materials.soot_steel_truss(), _purlin_transforms)

	var stanchion_mesh := CylinderMesh.new()
	stanchion_mesh.top_radius = 0.042
	stanchion_mesh.bottom_radius = 0.055
	stanchion_mesh.height = 1.12
	stanchion_mesh.radial_segments = 8
	_spawn_mm(parent, "FoundryStanchions_MultiMesh", stanchion_mesh, F21Materials.soot_steel_truss(), _stanchion_transforms)

	var mullion_mesh := BoxMesh.new()
	mullion_mesh.size = Vector3(0.06, 4.40, 0.06)
	_spawn_mm(parent, "HighWindowMullions_MultiMesh", mullion_mesh, F21Materials.soot_steel_truss(), _mullion_transforms)

	var rivet_mesh := CylinderMesh.new()
	rivet_mesh.top_radius = 0.045
	rivet_mesh.bottom_radius = 0.052
	rivet_mesh.height = 0.10
	rivet_mesh.radial_segments = 8
	_spawn_mm(parent, "ColumnRivets_MultiMesh", rivet_mesh, F21Materials.pale_pit_curb_and_rail(), _rivet_transforms)

	var grid_x_mesh := BoxMesh.new()
	grid_x_mesh.size = Vector3(4.2, 0.022, 0.14)
	_spawn_mm(parent, "FloorGridStripsX_MultiMesh", grid_x_mesh, F21Materials.quartz_sand_wayfinding(), _grid_x_transforms)

	var grid_z_mesh := BoxMesh.new()
	grid_z_mesh.size = Vector3(0.14, 0.022, 6.2)
	_spawn_mm(parent, "FloorGridStripsZ_MultiMesh", grid_z_mesh, F21Materials.quartz_sand_wayfinding(), _grid_z_transforms)

	var shade_mesh := CylinderMesh.new()
	shade_mesh.top_radius = 0.12
	shade_mesh.bottom_radius = 0.34
	shade_mesh.height = 0.22
	shade_mesh.radial_segments = 10
	_spawn_mm(parent, "WallLampShades_MultiMesh", shade_mesh, F21Materials.soot_steel_truss(), _lamp_shade_transforms)

	var glow_mesh := SphereMesh.new()
	glow_mesh.radius = 0.16
	glow_mesh.height = 0.32
	glow_mesh.radial_segments = 8
	glow_mesh.rings = 6
	var lamp_glow_mat: Material = F21Materials.blue_flame_hazard_glow() if variant_mode == 2 else F21Materials.molten_ladle_glow()
	_spawn_mm(parent, "WallLampGlows_MultiMesh", glow_mesh, lamp_glow_mat, _lamp_glow_transforms)

	var flask_mesh := BoxMesh.new()
	flask_mesh.size = Vector3(0.95, 0.72, 1.15)
	_spawn_mm(parent, "SandFlaskMolds_MultiMesh", flask_mesh, F21Materials.soot_steel_truss(), _sand_flask_transforms)

	var plaque_mesh := BoxMesh.new()
	plaque_mesh.size = Vector3(0.58, 0.34, 0.04)
	_spawn_mm(parent, "CoordinatePlaques_MultiMesh", plaque_mesh, F21Materials.brass_lever_and_tonnage_plate(), _plaque_transforms)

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
