@tool
class_name F23ForestCanopyMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F23 · 林下干涸峡谷与巨树倒木独木桥 (S09-09，吸收 S09-02，28×40×16m)
## 严格统一坐标系：X in [0..28m]、Y in [-8..+12m]、Z in [0..40m]。
## 大规模 MultiMeshInstance3D 批处理（深松针林冠枝叶丛 264 + 林缘伴生乔木干 72 = 336 [中央 X in [10..18] 留丁达尔透光裂隙]、
## 林下蕨类灌木 156 + 湿苔岩块 124 = 280、干涸河床浅白鹅卵石冲刷带 204 + 枯枝阵列 76 = 280、
## 林业木栏立柱 112 + 白瓷界桩 24 = 136，总合批 = 1032 实例，全部 CAST_SHADOW_OFF、零碰撞），
## 全部材质由 F23Materials 供给，零黄漆。

const F23Materials := preload("res://levels/liminal_64/batch_03/f23/F23Materials.gd")

@export_enum("A_Canonical", "B_FlashFloodM2", "C_SnappedLogHollow") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const CANYON_W := 28.0
const CANYON_L := 40.0
const RIVERBED_Y := -4.0
const TERRACE_Y := 0.0
const CLIFF_TOP_Y := 4.0

var _trunk_transforms: Array[Transform3D] = []
var _canopy_transforms: Array[Transform3D] = []
var _fern_transforms: Array[Transform3D] = []
var _moss_rock_transforms: Array[Transform3D] = []
var _cobble_transforms: Array[Transform3D] = []
var _driftwood_transforms: Array[Transform3D] = []
var _fence_post_transforms: Array[Transform3D] = []
var _boundary_stake_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(CANYON_W, 0.0),
		Vector2(CANYON_W, CANYON_L),
		Vector2(0.0, CANYON_L),
	])

func _hash01(seed_i: int) -> float:
	var v: float = sin(float(seed_i) * 12.9898 + 78.233) * 43758.5453
	return v - floor(v)

func rebuild() -> void:
	_clear_generated()
	_trunk_transforms.clear()
	_canopy_transforms.clear()
	_fern_transforms.clear()
	_moss_rock_transforms.clear()
	_cobble_transforms.clear()
	_driftwood_transforms.clear()
	_fence_post_transforms.clear()
	_boundary_stake_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF23ForestCanopy"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_canopy_and_rim_trunks()
	_collect_understory_ferns_and_mossy_rocks()
	_collect_riverbed_cobbles_and_driftwood()
	_collect_forestry_fences_and_boundary_stakes()

	_build_hero_survey_stakes_and_storm_lanterns(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF23ForestCanopy":
			remove_child(child)
			child.queue_free()

# ── 1. 深松针林冠枝叶丛与林缘伴生乔木干（东西崖顶 Y=8..14m，中央 X in [10..18] 严格留丁达尔透光裂隙，72+264=336） ──

func _collect_canopy_and_rim_trunks() -> void:
	# 东西两侧各 36 棵伴生乔木（西侧 X in [1.2..8.6]，东侧 X in [19.4..26.8]，严守中央 X in [10..18] 空隙）
	for side_idx in range(2):
		var is_west: bool = (side_idx == 0)
		for i in range(36):
			var h1: float = _hash01(side_idx * 1000 + i * 17 + 3)
			var h2: float = _hash01(side_idx * 1000 + i * 31 + 11)
			var h3: float = _hash01(side_idx * 1000 + i * 53 + 29)
			var tx: float = lerpf(1.2, 8.4, h1) if is_west else lerpf(19.6, 26.8, h1)
			var tz: float = lerpf(1.8, 38.2, (float(i) + 0.35 + h2 * 0.3) / 36.0)
			var trunk_scale_y: float = lerpf(0.88, 1.24, h3)
			var trunk_scale_xz: float = lerpf(0.82, 1.25, h2)
			var yaw: float = h1 * TAU
			var lean: float = (h3 - 0.5) * 0.08
			var tb := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, lean)
			tb = tb.scaled(Vector3(trunk_scale_xz, trunk_scale_y, trunk_scale_xz))
			_trunk_transforms.append(Transform3D(tb, Vector3(tx, CLIFF_TOP_Y + 4.0 * trunk_scale_y, tz)))

			# 每棵树生成 3~4 团松针林冠（Y=8.2..13.8m），并强制钳制 X 不侵入 [10.0..18.0] 透光裂隙
			var tiers: int = 4 if (i % 2 == 0) else 3
			for t_i in range(tiers):
				var ch1: float = _hash01(side_idx * 5000 + i * 97 + t_i * 19)
				var ch2: float = _hash01(side_idx * 5000 + i * 71 + t_i * 37)
				var cx: float = tx + (ch1 - 0.5) * 2.2
				if is_west:
					cx = minf(cx, 8.85)
				else:
					cx = maxf(cx, 19.15)
				var cz: float = clampf(tz + (ch2 - 0.5) * 2.2, 0.8, 39.2)
				var cy: float = lerpf(8.2, 13.6, (float(t_i) + 0.35 * ch1) / float(tiers))
				var s_xz: float = lerpf(1.35, 0.72, float(t_i) / float(tiers)) * lerpf(0.85, 1.18, ch2)
				var s_y: float = lerpf(0.75, 1.10, ch1)
				var cb := Basis(Vector3.UP, ch2 * TAU).scaled(Vector3(s_xz, s_y, s_xz))
				_canopy_transforms.append(Transform3D(cb, Vector3(cx, cy, cz)))

# ── 2. 林下蕨类灌木（156）与湿苔岩块（124）= 280 实例 ───────────────────────────────────────

func _collect_understory_ferns_and_mossy_rocks() -> void:
	# 蕨类灌木沿东西崖顶（Y=4.0）与中阶地（Y=0.0）分布：78 × 2 侧 = 156 实例
	for side_idx in range(2):
		var is_west: bool = (side_idx == 0)
		for i in range(78):
			var h1: float = _hash01(side_idx * 3000 + i * 23 + 7)
			var h2: float = _hash01(side_idx * 3000 + i * 41 + 13)
			var on_terrace: bool = (i % 3 == 0)
			var fx: float
			var fy: float
			if on_terrace:
				fx = lerpf(6.8, 9.2, h1) if is_west else lerpf(18.8, 21.2, h1)
				fy = TERRACE_Y + 0.32
			else:
				fx = lerpf(1.4, 8.2, h1) if is_west else lerpf(19.8, 26.6, h1)
				fy = CLIFF_TOP_Y + 0.36
			var fz: float = lerpf(1.5, 38.5, (float(i) + h2 * 0.5) / 78.0)
			var sc: float = lerpf(0.72, 1.38, h2)
			var fb := Basis(Vector3.UP, h1 * TAU).scaled(Vector3(sc, sc * 0.85, sc))
			_fern_transforms.append(Transform3D(fb, Vector3(fx, fy, fz)))

	# 湿苔岩块沿河床边缘（Y=-3.8）与阶地崖脚（Y=0.1）分布：62 × 2 侧 = 124 实例
	for side_idx in range(2):
		var is_west: bool = (side_idx == 0)
		for i in range(62):
			var h1: float = _hash01(side_idx * 4000 + i * 29 + 5)
			var h2: float = _hash01(side_idx * 4000 + i * 47 + 19)
			var at_bed: bool = (i % 2 == 0)
			var rx: float
			var ry: float
			if at_bed:
				rx = lerpf(7.6, 10.2, h1) if is_west else lerpf(17.8, 20.4, h1)
				ry = RIVERBED_Y + 0.32
			else:
				rx = lerpf(5.8, 8.8, h1) if is_west else lerpf(19.2, 22.2, h1)
				ry = TERRACE_Y + 0.34
			var rz: float = lerpf(2.0, 38.0, (float(i) + h2 * 0.5) / 62.0)
			var sx: float = lerpf(0.70, 1.55, h1)
			var sy: float = lerpf(0.55, 1.15, h2)
			var sz: float = lerpf(0.70, 1.45, _hash01(i * 61 + side_idx))
			var rb := Basis(Vector3.UP, h2 * TAU) * Basis(Vector3.RIGHT, (h1 - 0.5) * 0.35)
			rb = rb.scaled(Vector3(sx, sy, sz))
			_moss_rock_transforms.append(Transform3D(rb, Vector3(rx, ry, rz)))

# ── 3. 干涸河床浅白鹅卵石冲刷带（204）与枯枝阵列（76）= 280 实例（沿 E-1 -4m，X in [8..20], Z in [2..38]） ──

func _collect_riverbed_cobbles_and_driftwood() -> void:
	# 浅白鹅卵石冲刷带（沿河床蜿蜒中轴，形成无黄漆自然亮路径，204 块）
	for i in range(204):
		var h1: float = _hash01(7000 + i * 19 + 3)
		var h2: float = _hash01(7000 + i * 37 + 17)
		var h3: float = _hash01(7000 + i * 59 + 23)
		var cz: float = lerpf(2.0, 38.0, (float(i) + h1 * 0.4) / 204.0)
		var meander_x: float = 14.0 + sin(cz * 0.22) * 2.2
		var cx: float = clampf(meander_x + (h2 - 0.5) * 7.6, 8.2, 19.8)
		var cy: float = RIVERBED_Y + 0.08 + h3 * 0.06
		var sx: float = lerpf(0.28, 0.72, h1)
		var sy: float = lerpf(0.14, 0.30, h3)
		var sz: float = lerpf(0.26, 0.68, h2)
		var cb := Basis(Vector3.UP, h1 * TAU).scaled(Vector3(sx, sy, sz))
		_cobble_transforms.append(Transform3D(cb, Vector3(cx, cy, cz)))

	# 枯枝与倒木碎枝阵列（76 根；变体 B 山洪冲刷略抬浮于两侧；变体 C 在 Z=20 断木空洞处聚集碎木）
	for i in range(76):
		var h1: float = _hash01(8000 + i * 23 + 11)
		var h2: float = _hash01(8000 + i * 43 + 7)
		var dz: float = lerpf(2.2, 37.8, (float(i) + h1 * 0.5) / 76.0)
		if variant_mode == 2 and i < 20:
			dz = lerpf(16.0, 24.0, h1)
		var dx: float = lerpf(8.3, 19.7, h2)
		var dy: float = RIVERBED_Y + 0.14
		if variant_mode == 1:
			dy += 0.65 * (0.4 + 0.6 * h1) # 变体 B 急流漂浮碎木
		var yaw: float = (h1 - 0.5) * 1.4
		var pitch: float = PI * 0.5 + (h2 - 0.5) * 0.22
		var len_s: float = lerpf(0.75, 1.65, h2)
		var db := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		db = db.scaled(Vector3(0.8 + 0.4 * h1, len_s, 0.8 + 0.4 * h1))
		_driftwood_transforms.append(Transform3D(db, Vector3(dx, dy, dz)))

# ── 4. 林业木栏立柱（112）与白瓷界桩（24）= 136 实例 ────────────────────────────────────────

func _collect_forestry_fences_and_boundary_stakes() -> void:
	# 东西崖顶林业木栏立柱（X=8.5 与 X=19.5，Z=2..38，在 M0/M1/M2 桥头 Z=12/20/28 留 1.6m 跃口）
	var steps := 44
	for i in range(steps):
		var z: float = lerpf(2.0, 38.0, float(i) / float(steps - 1))
		if absf(z - 12.0) < 0.85 or absf(z - 20.0) < 0.85 or absf(z - 28.0) < 0.85:
			continue
		for fx: float in [8.5, 19.5]:
			_fence_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(fx, CLIFF_TOP_Y + 0.55, z)))

	# 中阶地木护栏补柱（每侧 20 根）
	for i in range(20):
		var z: float = lerpf(4.0, 36.0, float(i) / 19.0)
		if absf(z - 20.0) < 1.2:
			continue
		for tx: float in [7.2, 20.8]:
			_fence_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(tx, TERRACE_Y + 0.52, z)))

	# 白瓷林业界桩（24 根，沿东西崖顶与河床 M0–M2 刻标节点分布）
	for i in range(8):
		var z: float = 4.0 + float(i) * 4.5
		_boundary_stake_transforms.append(Transform3D(Basis.IDENTITY, Vector3(7.8, CLIFF_TOP_Y + 0.42, z)))
		_boundary_stake_transforms.append(Transform3D(Basis.IDENTITY, Vector3(20.2, CLIFF_TOP_Y + 0.42, z)))
	for i in range(4):
		var z: float = 8.0 + float(i) * 8.0
		_boundary_stake_transforms.append(Transform3D(Basis.IDENTITY, Vector3(9.4, RIVERBED_Y + 0.42, z)))
		_boundary_stake_transforms.append(Transform3D(Basis.IDENTITY, Vector3(18.6, RIVERBED_Y + 0.42, z)))

# ── 5. 桥头黄铜经纬仪基桩与 2250K 煤气风灯（交互 L=84，零黄漆） ───────────────────────────────

func _build_hero_survey_stakes_and_storm_lanterns(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "HeroSurveyStakesAndLanterns"
	parent.add_child(group)

	# M0 / M1 / M2 三处黄铜经纬仪基桩
	var survey_zs: Array[float] = [12.0, 20.0, 28.0]
	for idx in range(survey_zs.size()):
		var sz: float = survey_zs[idx]
		var sx: float = 8.1 if (idx % 2 == 0) else 19.9
		var sn := Node3D.new()
		sn.name = "BrassSurveyStake_M%d" % idx
		sn.position = Vector3(sx, CLIFF_TOP_Y, sz)
		group.add_child(sn)
		_add_cyl(sn, "StonePlinth", 0.20, 0.52, Vector3(0.0, 0.26, 0.0), Vector3.ZERO, F23Materials.porcelain_boundary_stone(), false)
		_add_cyl(sn, "BrassSurveyCap", 0.14, 0.36, Vector3(0.0, 0.68, 0.0), Vector3.ZERO, F23Materials.brass_survey_stake(), false)
		_add_box(sn, "BrassIndexSight", Vector3(0.32, 0.06, 0.06), Vector3(0.0, 0.90, 0.0), Vector3.ZERO, F23Materials.brass_survey_stake(), false)

	# 桥头四盏 2250K 煤气风灯（引导独木桥跃口）
	var lantern_z: float = 28.0 if variant_mode == 1 else 20.0
	for lx: float in [8.55, 19.45]:
		for dz: float in [-1.35, 1.35]:
			var ln := Node3D.new()
			ln.name = "BridgeheadLantern_X%d_Z%d" % [int(lx), int(lantern_z + dz)]
			ln.position = Vector3(lx, CLIFF_TOP_Y, lantern_z + dz)
			group.add_child(ln)
			_add_cyl(ln, "Post", 0.07, 1.95, Vector3(0.0, 0.975, 0.0), Vector3.ZERO, F23Materials.cast_iron_slot(), false)
			_add_cyl(ln, "BrassHood", 0.22, 0.10, Vector3(0.0, 2.08, 0.0), Vector3.ZERO, F23Materials.brass_survey_stake(), false)
			_add_cyl(ln, "LanternGlow", 0.16, 0.30, Vector3(0.0, 1.88, 0.0), Vector3.ZERO, F23Materials.storm_lantern_glow(), false)

# ── 6. MultiMeshInstance3D 统一提交（全部 CAST_SHADOW_OFF、零碰撞，总实例 >= 1000） ───────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.42
	trunk_mesh.height = 8.4
	trunk_mesh.radial_segments = 8
	_spawn_mm(parent, "RimTreeTrunks_MultiMesh", trunk_mesh, F23Materials.dark_giant_bark(), _trunk_transforms)

	var canopy_mesh := CylinderMesh.new()
	canopy_mesh.top_radius = 0.28
	canopy_mesh.bottom_radius = 1.95
	canopy_mesh.height = 2.35
	canopy_mesh.radial_segments = 8
	_spawn_mm(parent, "PineCanopyClusters_MultiMesh", canopy_mesh, F23Materials.pine_canopy_needle(), _canopy_transforms)

	var fern_mesh := SphereMesh.new()
	fern_mesh.radius = 0.65
	fern_mesh.height = 0.72
	fern_mesh.radial_segments = 8
	fern_mesh.rings = 4
	_spawn_mm(parent, "UnderstoryFerns_MultiMesh", fern_mesh, F23Materials.pine_canopy_needle(), _fern_transforms)

	var rock_mesh := BoxMesh.new()
	rock_mesh.size = Vector3(0.95, 0.65, 0.85)
	_spawn_mm(parent, "MossyBoulders_MultiMesh", rock_mesh, F23Materials.wet_green_moss(), _moss_rock_transforms)

	var cobble_mesh := SphereMesh.new()
	cobble_mesh.radius = 0.42
	cobble_mesh.height = 0.48
	cobble_mesh.radial_segments = 8
	cobble_mesh.rings = 4
	_spawn_mm(parent, "PaleRiverCobbles_MultiMesh", cobble_mesh, F23Materials.debarked_pale_ridge(), _cobble_transforms)

	var drift_mesh := CylinderMesh.new()
	drift_mesh.top_radius = 0.06
	drift_mesh.bottom_radius = 0.12
	drift_mesh.height = 1.85
	drift_mesh.radial_segments = 6
	_spawn_mm(parent, "RiverbedDriftwood_MultiMesh", drift_mesh, F23Materials.dark_giant_bark(), _driftwood_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.065
	post_mesh.bottom_radius = 0.075
	post_mesh.height = 1.12
	post_mesh.radial_segments = 8
	_spawn_mm(parent, "ForestryFencePosts_MultiMesh", post_mesh, F23Materials.dark_giant_bark(), _fence_post_transforms)

	var stake_mesh := BoxMesh.new()
	stake_mesh.size = Vector3(0.22, 0.86, 0.22)
	_spawn_mm(parent, "PorcelainBoundaryStakes_MultiMesh", stake_mesh, F23Materials.porcelain_boundary_stone(), _boundary_stake_transforms)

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
