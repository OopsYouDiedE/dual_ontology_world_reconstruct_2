@tool
class_name F14PinnaclesGargoylesAndPlumbsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F14 · 室外飞扶壁斜脊与滴水兽断桥 (S04-02，16x24x36m)
## 大规模 MultiMeshInstance3D 批处理（尖顶小塔哥特卷叶花饰 216 [CAST_SHADOW_OFF]、女儿墙镂空三叶石栏柱 168、
## 青铜滴水兽雕像与排水槽嘴 27+27 [仅视觉零碰撞 CAST_SHADOW_OFF]、防风煤气灯笼与壁架 36+36、水槽铜扣件 90，总合批 >= 580）、
## 飞扶壁跨中垂挂黄铜铅锤（公理 H1：部分斜向 18° 飘摆，变体 C 加剧至 30°）、黄铜滑轮扣（L=88）与雨水苔带/靴底白磨痕路标。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F14Materials）。

const F14Materials := preload("res://levels/liminal_64/batch_02/f14/F14Materials.gd")

@export_enum("A_Canonical", "B_FloodPeakBridgeG2", "C_CollapsedArchVoid") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const PIER_ZS: Array[float] = [2.0, 6.0, 10.0, 14.0, 18.0, 22.0, 26.0, 30.0, 34.0]

var _crocket_transforms: Array[Transform3D] = []
var _baluster_transforms: Array[Transform3D] = []
var _gargoyle_body_transforms: Array[Transform3D] = []
var _gargoyle_spout_transforms: Array[Transform3D] = []
var _lantern_bracket_transforms: Array[Transform3D] = []
var _lantern_globe_transforms: Array[Transform3D] = []
var _trough_clasp_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(16.0, 0.0),
		Vector2(16.0, 36.0),
		Vector2(0.0, 36.0),
	])

func rebuild() -> void:
	_clear_generated()
	_crocket_transforms.clear()
	_baluster_transforms.clear()
	_gargoyle_body_transforms.clear()
	_gargoyle_spout_transforms.clear()
	_lantern_bracket_transforms.clear()
	_lantern_globe_transforms.clear()
	_trough_clasp_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF14PinnaclesAndGargoyles"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_pinnacle_crockets()
	_collect_parapet_trefoil_balusters()
	_collect_bronze_gargoyles_visual_only()
	_collect_windproof_gas_lanterns()
	_collect_water_trough_copper_clasps()
	_build_h1_eccentric_brass_plumb_bobs(root)
	_build_brass_pulley_clasps_and_buckets(root)
	_build_moss_bands_and_boot_scuffs(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF14PinnaclesAndGargoyles":
			remove_child(child)
			child.queue_free()

# ── 1. 尖顶小塔哥特卷叶花饰（Crockets，9 座小塔 × 4 棱 × 6 层 = 216 实例，CAST_SHADOW_OFF） ─

func _collect_pinnacle_crockets() -> void:
	for zp: float in PIER_ZS:
		for tier_i in range(6):
			var cy: float = 14.5 + float(tier_i) * 1.25
			var r_spire: float = lerpf(0.92, 0.22, float(tier_i) / 5.0)
			for ridge_i in range(4):
				var a: float = float(ridge_i) * PI * 0.5 + PI * 0.25
				var pos := Vector3(13.5 + cos(a) * r_spire, cy, zp + sin(a) * r_spire)
				var b := Basis(Vector3.UP, a) * Basis(Vector3.FORWARD, 0.45)
				_crocket_transforms.append(Transform3D(b, pos))

# ── 2. 女儿墙镂空三叶花石栏柱（168 实例，断桥口留 1.5m 锯齿缺口） ────────────────────────

func _collect_parapet_trefoil_balusters() -> void:
	# 西侧 E3 (+12m) 檐沟女儿墙与东侧 E2 (+8m) 扶壁墩女儿墙
	for i in range(90):
		var zp: float = 1.0 + float(i) * 0.38
		# E3 西侧女儿墙（90 根，z=17..18.5 留 1.5m 检修缺口）
		if not (zp >= 17.0 and zp <= 18.5):
			_baluster_transforms.append(Transform3D(Basis.IDENTITY, Vector3(2.4, 12.52, zp)))
		# E2 东侧断桥女儿墙（正常留 1.5m 缺口；变体 C 崩塌扩大缺口至 z=14..22）
		var gap_lo: float = 14.0 if variant_mode == 2 else 17.0
		var gap_hi: float = 22.0 if variant_mode == 2 else 18.5
		if not (zp >= gap_lo and zp <= gap_hi):
			_baluster_transforms.append(Transform3D(Basis.IDENTITY, Vector3(12.2, 8.52, zp)))

# ── 3. 青铜滴水兽雕像与伸出排水槽嘴（27 + 27 = 54 实例，严格零碰撞 CAST_SHADOW_OFF） ──────

func _collect_bronze_gargoyles_visual_only() -> void:
	for zp: float in PIER_ZS:
		# 变体 C 断桥中央跨（z=18）滴水兽已随石拱崩落，跳过该跨
		if variant_mode == 2 and is_equal_approx(zp, 18.0):
			continue
		# 东侧尖塔墩外挑（E2=8.6m, E3=12.6m）+ 西侧上檐挑出（E4=16.2m）共 3 处/跨
		var spots: Array[Dictionary] = [
			{"pos": Vector3(14.55, 8.6, zp), "dir_x": 1.0},
			{"pos": Vector3(14.55, 12.6, zp), "dir_x": 1.0},
			{"pos": Vector3(3.15, 16.2, zp), "dir_x": 1.0},
		]
		for sp in spots:
			var p: Vector3 = sp["pos"]
			var dx: float = float(sp["dir_x"])
			var b := Basis(Vector3.UP, PI * 0.5 if dx > 0.0 else -PI * 0.5)
			_gargoyle_body_transforms.append(Transform3D(b, p))
			_gargoyle_spout_transforms.append(Transform3D(b, p + Vector3(dx * 0.65, -0.06, 0.0)))

# ── 4. 防风煤气灯笼壁架与灯罩（36 + 36 实例合批，零阴影） ──────────────────────────────────

func _collect_windproof_gas_lanterns() -> void:
	for ly: float in [6.2, 10.2]:
		for zp: float in PIER_ZS:
			# 西主墙内侧朝 +X，东尖塔墩内侧朝 -X
			_lantern_bracket_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.15, ly, zp)))
			_lantern_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(1.42, ly - 0.14, zp)))
			_lantern_bracket_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(12.25, ly, zp)))
			_lantern_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(11.98, ly - 0.14, zp)))

# ── 5. 飞扶壁斜脊水槽铜扣件（9 跨 × 10 扣件 = 90 实例合批） ─────────────────────────────────

func _collect_water_trough_copper_clasps() -> void:
	for zp: float in PIER_ZS:
		for k in range(10):
			var frac: float = float(k) / 9.0
			var cx: float = lerpf(2.2, 12.6, frac)
			var cy: float = lerpf(12.2, 8.6, frac)
			_trough_clasp_transforms.append(Transform3D(Basis(Vector3.FORWARD, -0.34), Vector3(cx, cy, zp)))

# ── 6. 飞扶壁跨中垂挂黄铜铅锤（公理 H1：部分斜向 18° 飘摆，变体 C 加剧至 30°） ──────────────

func _build_h1_eccentric_brass_plumb_bobs(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "H1EccentricBrassPlumbBobs"
	parent.add_child(grp)

	var mat_iron := F14Materials.oxidized_lead_iron()
	var mat_brass := F14Materials.brass_pulley_clasp()

	var plumb_specs: Array[Dictionary] = [
		{"name": "Plumb_SafeN", "z": 6.0, "eccentric": false},
		{"name": "Plumb_EccentricN", "z": 14.0, "eccentric": true},
		{"name": "Plumb_EccentricMid", "z": 18.0, "eccentric": true},
		{"name": "Plumb_EccentricS", "z": 22.0, "eccentric": true},
		{"name": "Plumb_SafeS", "z": 30.0, "eccentric": false},
	]
	var eccentric_rad: float = 0.524 if variant_mode == 2 else 0.314  # 30°（变体 C）或 18°（A/B）
	for ps in plumb_specs:
		var pivot := Node3D.new()
		pivot.name = str(ps["name"])
		pivot.position = Vector3(7.4, 11.4, float(ps["z"]))
		if bool(ps["eccentric"]):
			pivot.rotation.z = eccentric_rad
		grp.add_child(pivot)

		var cord := _make_cyl_node("PlumbCord", 0.014, 2.2, mat_iron)
		cord.position = Vector3(0.0, -1.1, 0.0)
		pivot.add_child(cord)

		var bob := _make_cyl_node("BrassPlumbBob", 0.14, 0.36, mat_brass)
		bob.position = Vector3(0.0, -2.32, 0.0)
		pivot.add_child(bob)

# ── 7. 黄铜滑轮扣（L=88）与悬吊铜水斗配重 ─────────────────────────────────────────────────

func _build_brass_pulley_clasps_and_buckets(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "BrassPulleyClaspsAndBuckets"
	parent.add_child(grp)

	var mat_brass := F14Materials.brass_pulley_clasp()
	var mat_copper := F14Materials.copper_water_bucket()
	var mat_iron := F14Materials.oxidized_lead_iron()

	var bucket_y: float = 6.2 if variant_mode == 1 else 9.2
	for bz: float in [14.0, 22.0]:
		var st := Node3D.new()
		st.name = "PulleyStation_%d" % int(bz)
		st.position = Vector3(11.6, 12.2, bz)
		grp.add_child(st)

		var pulley := _make_cyl_node("BrassPulleyWheel", 0.32, 0.09, mat_brass)
		pulley.rotation.x = PI * 0.5
		st.add_child(pulley)

		var clasp := _make_box_node("BrassPulleyClasp", Vector3(0.18, 0.42, 0.24), mat_brass)
		clasp.position = Vector3(0.0, 0.22, 0.0)
		st.add_child(clasp)

		var chain := _make_cyl_node("BucketChain", 0.024, 12.2 - bucket_y, mat_iron)
		chain.position = Vector3(0.0, -(12.2 - bucket_y) * 0.5, 0.0)
		st.add_child(chain)

		var bucket := _make_cyl_node("CopperCounterweightBucket", 0.46, 0.72, mat_copper)
		bucket.position = Vector3(0.0, -(12.2 - bucket_y) - 0.36, 0.0)
		st.add_child(bucket)

# ── 8. 雨水苔带与靴底白磨痕路标（0.5 秒无黄漆引导） ──────────────────────────────────────

func _build_moss_bands_and_boot_scuffs(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "MossBandsAndBootScuffs"
	parent.add_child(grp)

	var mat_moss := F14Materials.mossy_rain_stone()
	var mat_scuff := F14Materials.sun_bleached_coping()

	# 西侧 E1/E3 与东侧 E2 步道的深色雨水苔带反衬中央干爽靴底白磨痕（抬高 8mm 零 z-fighting）
	for sx: float in [4.2, 11.2]:
		var sy: float = 4.008 if sx < 8.0 else 8.008
		var moss := _make_box_node("RainMossMargin_%d" % int(sx), Vector3(1.65, 0.006, 30.0), mat_moss)
		moss.position = Vector3(sx, sy - 0.002, 18.0)
		grp.add_child(moss)

		var scuff := _make_box_node("WhiteBootScuff_%d" % int(sx), Vector3(0.82, 0.008, 30.0), mat_scuff)
		scuff.position = Vector3(sx, sy + 0.004, 18.0)
		grp.add_child(scuff)

# ── MultiMesh 统一提交（全部严格零碰撞、CAST_SHADOW_OFF，总实例 >= 580） ────────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var crk_mesh := BoxMesh.new()
	crk_mesh.size = Vector3(0.24, 0.34, 0.18)
	_emit_mm(parent, "PinnacleCrockets_MultiMesh", crk_mesh, _crocket_transforms, F14Materials.warm_gray_buttress_stone())

	var bal_mesh := BoxMesh.new()
	bal_mesh.size = Vector3(0.14, 0.96, 0.14)
	_emit_mm(parent, "ParapetTrefoilBalusters_MultiMesh", bal_mesh, _baluster_transforms, F14Materials.sun_bleached_coping())

	var gbody_mesh := BoxMesh.new()
	gbody_mesh.size = Vector3(0.42, 0.48, 0.92)
	_emit_mm(parent, "BronzeGargoyleBodies_MultiMesh", gbody_mesh, _gargoyle_body_transforms, F14Materials.bronze_gargoyle())

	var gspout_mesh := CylinderMesh.new()
	gspout_mesh.top_radius = 0.09
	gspout_mesh.bottom_radius = 0.12
	gspout_mesh.height = 0.85
	gspout_mesh.radial_segments = 8
	gspout_mesh.rings = 1
	# 槽嘴横向朝 Z 轴（由实例旋转至 +X）
	var rotated_spouts: Array[Transform3D] = []
	for xf in _gargoyle_spout_transforms:
		rotated_spouts.append(Transform3D(xf.basis * Basis(Vector3.RIGHT, PI * 0.5), xf.origin))
	_emit_mm(parent, "BronzeGargoyleSpouts_MultiMesh", gspout_mesh, rotated_spouts, F14Materials.bronze_gargoyle())

	var lbrk_mesh := BoxMesh.new()
	lbrk_mesh.size = Vector3(0.05, 0.05, 0.30)
	_emit_mm(parent, "WindproofLanternBrackets_MultiMesh", lbrk_mesh, _lantern_bracket_transforms, F14Materials.oxidized_lead_iron())

	var lglb_mesh := CylinderMesh.new()
	lglb_mesh.top_radius = 0.09
	lglb_mesh.bottom_radius = 0.08
	lglb_mesh.height = 0.24
	lglb_mesh.radial_segments = 8
	lglb_mesh.rings = 1
	_emit_mm(parent, "WindproofLanternGlobes_MultiMesh", lglb_mesh, _lantern_globe_transforms, F14Materials.windproof_lantern_glow())

	var clsp_mesh := BoxMesh.new()
	clsp_mesh.size = Vector3(0.14, 0.16, 0.56)
	_emit_mm(parent, "WaterTroughCopperClasps_MultiMesh", clsp_mesh, _trough_clasp_transforms, F14Materials.copper_water_bucket())

func _emit_mm(parent: Node3D, node_name: String, mesh: Mesh, xforms: Array[Transform3D], mat: Material) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = xforms.size()
	mm.mesh = mesh
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 基础几何辅助 ────────────────────────────────────────────────────────────────────────

func _make_box_node(node_name: String, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _make_cyl_node(node_name: String, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 10
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
