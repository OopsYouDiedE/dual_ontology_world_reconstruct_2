@tool
class_name F30WayfindingAndMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F30 · 水库沉没村镇屋顶跳岛群 (S09-05，Level 7，36×40×16m)
## 严格统一坐标系：X in [0..36m]、Y in [-8..+12m]、Z in [0..40m]。
## 总 MultiMeshInstance3D 实例数 = 1008（严格 >= 900 且 <= 1200），全部关闭阴影、全部设置 F30Mats 材质、零黄漆：
## 1. 水库漂浮碎木 (160) + 坠落石板瓦 (160) = 320 实例（随变体水位 A:0.0m / B:+2.4m / C:-6.4m 落于干涸街面）
## 2. 30mm 45° 倒角泛白石灰岩脊瓦与跳边压顶 = 280 实例（E1/E2 屋脊 + 钟楼石栏 + 干堤压顶）
## 3. 系缆石柱 (60) + 黄铜系缆环 (60) + 白瓷水位刻度牌 (44) + 水下枯树桩 (60) = 224 实例
## 4. 屋脊烟囱浮标灯笼铁架 (40) + 暖光灯罩 (40) + 屋檐排水槽件 (104) = 184 实例

const F30Mats = preload("res://levels/liminal_64/batch_04/f30/F30Materials.gd")

@export_enum("A_CanonicalMoonlitFlood", "B_HighWaterW3TowerBridge", "C_DrainedVillageStreetW0") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const SITE_W := 36.0
const SITE_L := 40.0
const STREET_Y := -6.4

var _driftwood_transforms: Array[Transform3D] = []
var _fallen_slate_transforms: Array[Transform3D] = []
var _limestone_ridge_transforms: Array[Transform3D] = []
var _mooring_post_transforms: Array[Transform3D] = []
var _brass_ring_transforms: Array[Transform3D] = []
var _water_gauge_transforms: Array[Transform3D] = []
var _tree_stump_transforms: Array[Transform3D] = []
var _lantern_frame_transforms: Array[Transform3D] = []
var _lantern_globe_transforms: Array[Transform3D] = []
var _eave_gutter_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(SITE_W, 0.0),
		Vector2(SITE_W, SITE_L),
		Vector2(0.0, SITE_L),
	])

func _water_y() -> float:
	if variant_mode == 1:
		return 2.4
	if variant_mode == 2:
		return STREET_Y
	return 0.0

func _hash01(seed_i: int) -> float:
	var v: float = sin(float(seed_i) * 12.9898 + 78.233) * 43758.5453
	return v - floor(v)

func rebuild() -> void:
	_clear_generated()
	_driftwood_transforms.clear()
	_fallen_slate_transforms.clear()
	_limestone_ridge_transforms.clear()
	_mooring_post_transforms.clear()
	_brass_ring_transforms.clear()
	_water_gauge_transforms.clear()
	_tree_stump_transforms.clear()
	_lantern_frame_transforms.clear()
	_lantern_globe_transforms.clear()
	_eave_gutter_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF30WayfindingAndMultiMesh"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_driftwood_and_fallen_slates()
	_collect_limestone_ridges_and_coping()
	_collect_mooring_gauges_and_stumps()
	_collect_lanterns_and_eave_gutters()

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF30WayfindingAndMultiMesh":
			remove_child(child)
			child.queue_free()

# ── 1. 水库漂浮碎木 (160) 与坠落石板瓦 (160) = 320 实例 ─────────────────────────────────────

func _collect_driftwood_and_fallen_slates() -> void:
	var wy: float = _water_y()
	var is_dry: bool = (variant_mode == 2)

	# 漂浮碎木：160 根（A: y=0.0m, B: y=+2.4m 随波漂浮；C: y=-6.4m 搁浅干涸街面）
	for i in range(160):
		var h1: float = _hash01(1000 + i * 19 + 3)
		var h2: float = _hash01(1000 + i * 37 + 11)
		var h3: float = _hash01(1000 + i * 59 + 23)
		var dx: float = lerpf(2.2, 33.8, h1)
		var dz: float = lerpf(2.2, 37.8, (float(i) + h2 * 0.5) / 160.0)
		var dy: float = wy + (0.06 if is_dry else 0.03)
		var yaw: float = h2 * TAU
		var roll: float = (h3 - 0.5) * (0.06 if is_dry else 0.14)
		var sx: float = lerpf(0.75, 1.55, h3)
		var sz: float = lerpf(0.70, 1.40, h1)
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5 + roll)
		b = b.scaled(Vector3(sz, sx, sz))
		_driftwood_transforms.append(Transform3D(b, Vector3(dx, dy, dz)))

	# 坠落石板瓦：160 片（散布于屋檐下与水道/干涸街面）
	for i in range(160):
		var h1: float = _hash01(2000 + i * 23 + 7)
		var h2: float = _hash01(2000 + i * 43 + 17)
		var h3: float = _hash01(2000 + i * 67 + 29)
		var sx: float = lerpf(2.5, 33.5, h1)
		var sz: float = lerpf(2.5, 37.5, (float(i) + h2 * 0.4) / 160.0)
		var sy: float = STREET_Y + 0.035 if is_dry else (wy - 0.12 if (i % 3 != 0) else wy + 0.02)
		var yaw: float = h2 * TAU
		var tilt: float = (h3 - 0.5) * 0.18
		var sc: float = lerpf(0.75, 1.35, h3)
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, tilt)
		b = b.scaled(Vector3(sc, 1.0, sc))
		_fallen_slate_transforms.append(Transform3D(b, Vector3(sx, sy, sz)))

# ── 2. 30mm 45° 倒角泛白石灰岩脊瓦与跳边压顶 = 280 实例 ──────────────────────────────────────

func _collect_limestone_ridges_and_coping() -> void:
	# 三大实际石屋屋脊与半沉回廊压顶（SW 农舍、NW 磨坊、SE 市政厅；每段 28 块 × 6 = 168 块）
	var house_ridges: Array[Dictionary] = [
		{"x": 8.0, "y": 4.05, "z0": 26.2, "z1": 33.8},  # SW 农舍屋脊
		{"x": 8.0, "y": 4.55, "z0": 6.2, "z1": 15.8},   # NW 磨坊屋脊
		{"x": 27.0, "y": 8.05, "z0": 24.2, "z1": 33.8}, # SE 市政厅高位脊道
		{"x": 22.3, "y": 4.05, "z0": 24.2, "z1": 33.8}, # SE 市政厅二层回廊西沿
		{"x": 11.7, "y": 0.55, "z0": 26.2, "z1": 33.8}, # SW 农舍低平顶东沿
		{"x": 11.7, "y": 4.05, "z0": 6.2, "z1": 15.8},  # NW 磨坊阁楼露台东沿
	]
	var bevel_rot := Basis(Vector3.FORWARD, PI * 0.25)
	for h in house_ridges:
		var hx: float = float(h["x"])
		var hy: float = float(h["y"])
		var z0: float = float(h["z0"])
		var z1: float = float(h["z1"])
		for i in range(28):
			var pz: float = lerpf(z0, z1, float(i) / 27.0)
			_limestone_ridge_transforms.append(Transform3D(bevel_rot, Vector3(hx, hy + 0.03, pz)))

	# 东北教堂钟楼（8×8m，X in [26..34], Z in [4..12]）E2(+8.0m) 阳台与 E3(+12.0m) 钟室四边压顶 = 48 块
	for edge_i in range(12):
		var t: float = lerpf(0.0, 1.0, float(edge_i) / 11.0)
		_limestone_ridge_transforms.append(Transform3D(bevel_rot, Vector3(lerpf(26.2, 33.8, t), 12.08, 4.2)))
		_limestone_ridge_transforms.append(Transform3D(bevel_rot, Vector3(lerpf(26.2, 33.8, t), 12.08, 11.8)))
		_limestone_ridge_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5) * bevel_rot, Vector3(26.2, 12.08, lerpf(4.2, 11.8, t))))
		_limestone_ridge_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5) * bevel_rot, Vector3(33.8, 12.08, lerpf(4.2, 11.8, t))))

	# 西侧干石堤顶沿（X=3.3, Y=8.05）+ 北侧大坝溢洪道顶桥南沿（Z=3.3, Y=12.05）压顶 = 64 块
	for i in range(32):
		var pz: float = lerpf(2.0, 38.0, float(i) / 31.0)
		_limestone_ridge_transforms.append(Transform3D(bevel_rot, Vector3(3.3, 8.05, pz)))
		var px: float = lerpf(2.0, 34.0, float(i) / 31.0)
		_limestone_ridge_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5) * bevel_rot, Vector3(px, 12.05, 3.3)))

# ── 3. 系缆石柱 (60)、黄铜系缆环 (60)、白瓷水位刻度牌 (44) 与水下枯树桩 (60) = 224 实例 ─────

func _collect_mooring_gauges_and_stumps() -> void:
	# 系缆石柱与 1:1 配套黄铜系缆环：西侧干堤 32 + 半淹石桥两端 8 + 水下主街 20 = 60 + 60
	for i in range(16):
		var pz: float = lerpf(3.0, 37.0, float(i) / 15.0)
		_push_mooring_post(3.15, 0.0, pz, 1.0)
		_push_mooring_post(3.15, 8.0, pz, 1.0)
	for bz: float in [28.3, 33.7]:
		for bx: float in [13.5, 15.8, 18.2, 20.5]:
			_push_mooring_post(bx, -0.2, bz, 1.0 if bx < 17.0 else -1.0)
	for i in range(10):
		var pz: float = lerpf(4.0, 36.0, float(i) / 9.0)
		_push_mooring_post(14.5, STREET_Y, pz, 1.0)
		_push_mooring_post(19.5, STREET_Y, pz, -1.0)

	# 白瓷水位刻度牌：44 块（贴东北钟楼四壁 × 5 标高 = 20，西侧干堤 16，SE 市政厅与 NW 磨坊外墙 8）
	for ti in range(5):
		var gy: float = -4.0 + float(ti) * 2.4
		_water_gauge_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(25.92, gy, 8.0)))
		_water_gauge_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(34.08, gy, 8.0)))
		_water_gauge_transforms.append(Transform3D(Basis.IDENTITY, Vector3(30.0, gy, 12.08)))
		_water_gauge_transforms.append(Transform3D(Basis(Vector3.UP, PI), Vector3(30.0, gy, 3.92)))
	for i in range(16):
		var pz: float = lerpf(4.0, 36.0, float(i) / 15.0)
		_water_gauge_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(3.55, 0.4, pz)))
	for i in range(4):
		var pz_se: float = lerpf(25.0, 33.0, float(i) / 3.0)
		_water_gauge_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(21.92, 0.8, pz_se)))
		var pz_nw: float = lerpf(7.0, 15.0, float(i) / 3.0)
		_water_gauge_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(12.08, 0.8, pz_nw)))

	# 水下枯树桩：60 根（分布于水下主街两侧与水库泥底 y=-7.6m）
	for i in range(60):
		var h1: float = _hash01(3000 + i * 29 + 5)
		var h2: float = _hash01(3000 + i * 53 + 13)
		var h3: float = _hash01(3000 + i * 71 + 19)
		var sx: float = lerpf(4.5, 32.5, h1)
		var sz: float = lerpf(4.0, 36.5, (float(i) + h2 * 0.4) / 60.0)
		var sy_scale: float = lerpf(0.65, 1.45, h3)
		var sb := Basis(Vector3.UP, h2 * TAU) * Basis(Vector3.FORWARD, (h1 - 0.5) * 0.14)
		sb = sb.scaled(Vector3(lerpf(0.8, 1.3, h1), sy_scale, lerpf(0.8, 1.3, h2)))
		_tree_stump_transforms.append(Transform3D(sb, Vector3(sx, STREET_Y + 0.85 * sy_scale, sz)))

func _push_mooring_post(px: float, base_y: float, pz: float, face_sign: float) -> void:
	_mooring_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, base_y + 0.42, pz)))
	var ring_rot := Basis(Vector3.FORWARD, PI * 0.5)
	_brass_ring_transforms.append(Transform3D(ring_rot, Vector3(px + face_sign * 0.18, base_y + 0.62, pz)))

# ── 4. 屋脊烟囱浮标灯笼铁架 (40)、暖光灯罩 (40) 与屋檐排水槽件 (104) = 184 实例 ────────────

func _collect_lanterns_and_eave_gutters() -> void:
	var wy: float = _water_y()

	# 40 盏浮标/烟囱风灯（三大实际石屋脊 24 + 东北钟楼四角 4 + 西干堤与北坝桥 8 + 水道浮标 4）
	var house_centers: Array[Vector3] = [
		Vector3(8.0, 4.1, 30.0),  # SW 农舍
		Vector3(8.0, 4.6, 11.0),  # NW 磨坊
		Vector3(27.0, 8.1, 29.0), # SE 市政厅
	]
	for hc in house_centers:
		for dz: float in [-3.4, -1.6, 0.0, 1.6, 3.4, 2.4, -2.4, 0.8]:
			_push_lantern(hc.x, hc.y + 0.45, hc.z + dz)

	for corner: Vector2 in [Vector2(26.4, 4.4), Vector2(33.6, 4.4), Vector2(26.4, 11.6), Vector2(33.6, 11.6)]:
		_push_lantern(corner.x, 12.6, corner.y)

	for lz: float in [6.0, 16.0, 24.0, 34.0]:
		_push_lantern(3.1, 8.5, lz)
	for lx: float in [6.0, 14.0, 20.0, 25.0]:
		_push_lantern(lx, 12.5, 3.1)

	for bx: float in [15.0, 20.0]:
		for bz: float in [16.0, 23.0]:
			_push_lantern(bx, wy + 0.55, bz)

	# 屋檐排水槽件：三大石屋双檐（每屋 32 件 = 96 件）+ 东北钟楼四面 8 件 = 104 件
	for hc in house_centers:
		var half_w: float = 4.2 if hc.x > 20.0 else 3.6
		for side_dx: float in [-half_w, half_w]:
			for gi in range(16):
				var gz: float = hc.z + lerpf(-4.2, 4.2, float(gi) / 15.0)
				_eave_gutter_transforms.append(Transform3D(Basis.IDENTITY, Vector3(hc.x + side_dx, hc.y - 1.35, gz)))
	for ti in range(2):
		var off: float = -2.2 if ti == 0 else 2.2
		_eave_gutter_transforms.append(Transform3D(Basis.IDENTITY, Vector3(26.0, 8.2, 8.0 + off)))
		_eave_gutter_transforms.append(Transform3D(Basis.IDENTITY, Vector3(34.0, 8.2, 8.0 + off)))
		_eave_gutter_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(30.0 + off, 8.2, 4.0)))
		_eave_gutter_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(30.0 + off, 8.2, 12.0)))

func _push_lantern(lx: float, ly: float, lz: float) -> void:
	_lantern_frame_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, ly, lz)))
	_lantern_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, ly + 0.14, lz)))

# ── 5. MultiMeshInstance3D 统一提交（全部 CAST_SHADOW_OFF，总实例 = 1008） ──────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var drift_mesh := CylinderMesh.new()
	drift_mesh.top_radius = 0.07
	drift_mesh.bottom_radius = 0.11
	drift_mesh.height = 1.75
	drift_mesh.radial_segments = 6
	_spawn_mm(parent, "FloatingDriftwood_MultiMesh", drift_mesh, F30Mats.aged_timber_bridge(), _driftwood_transforms)

	var slate_mesh := BoxMesh.new()
	slate_mesh.size = Vector3(0.46, 0.036, 0.56)
	_spawn_mm(parent, "FallenSlateTiles_MultiMesh", slate_mesh, F30Mats.rain_slate_roof_tile(), _fallen_slate_transforms)

	var ridge_mesh := BoxMesh.new()
	ridge_mesh.size = Vector3(0.24, 0.24, 0.34)
	_spawn_mm(parent, "LimestoneRidgeTiles_MultiMesh", ridge_mesh, F30Mats.weathered_limestone_ridge(), _limestone_ridge_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.16
	post_mesh.bottom_radius = 0.20
	post_mesh.height = 0.84
	post_mesh.radial_segments = 8
	_spawn_mm(parent, "MooringStonePosts_MultiMesh", post_mesh, F30Mats.wet_rubble_stone_wall(), _mooring_post_transforms)

	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 0.11
	ring_mesh.bottom_radius = 0.11
	ring_mesh.height = 0.045
	ring_mesh.radial_segments = 10
	_spawn_mm(parent, "BrassMooringRings_MultiMesh", ring_mesh, F30Mats.brass_mooring_ring(), _brass_ring_transforms)

	var gauge_mesh := BoxMesh.new()
	gauge_mesh.size = Vector3(0.32, 0.72, 0.04)
	_spawn_mm(parent, "PorcelainWaterGauges_MultiMesh", gauge_mesh, F30Mats.white_porcelain_water_gauge(), _water_gauge_transforms)

	var stump_mesh := CylinderMesh.new()
	stump_mesh.top_radius = 0.18
	stump_mesh.bottom_radius = 0.32
	stump_mesh.height = 1.90
	stump_mesh.radial_segments = 8
	_spawn_mm(parent, "SubmergedTreeStumps_MultiMesh", stump_mesh, F30Mats.aged_timber_bridge(), _tree_stump_transforms)

	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(0.26, 0.54, 0.26)
	_spawn_mm(parent, "ChimneyLanternFrames_MultiMesh", frame_mesh, F30Mats.weathered_iron_hardware(), _lantern_frame_transforms)

	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.14
	globe_mesh.height = 0.28
	globe_mesh.radial_segments = 8
	globe_mesh.rings = 6
	_spawn_mm(parent, "ChimneyLanternGlobes_MultiMesh", globe_mesh, F30Mats.warm_lantern_glass(), _lantern_globe_transforms)

	var gutter_mesh := BoxMesh.new()
	gutter_mesh.size = Vector3(0.16, 0.14, 0.96)
	_spawn_mm(parent, "EaveGutterBrackets_MultiMesh", gutter_mesh, F30Mats.weathered_iron_hardware(), _eave_gutter_transforms)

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
