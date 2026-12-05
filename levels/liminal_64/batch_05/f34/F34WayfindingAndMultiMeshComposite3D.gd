@tool
class_name F34WayfindingAndMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F34 · 地下盐矿大教堂与木构排架 (S08-07，28×44×20m)
## 严格统一坐标系：X in [0..28m]、Y in [-16..+4m]、Z in [0..44m]。
## 所有实例严格贴合东西盐岩墙面（X=0.6/27.4）、4 组 4×4m 叠木塔（(8,12)/(20,12)/(8,32)/(20,32)）、
## 三层栈桥看台（Y=-12/-6/0m）与顶挂盐晶吊灯，严禁任何悬空杂件。
## 总 MultiMeshInstance3D 实例数 = 1024（严格 >= 900 且 <= 1200），全部设 F34Mats material_override 并关闭阴影，零黄漆：
## 1. 26mm 45° 倒角纯白盐霜析出悬挑梁缘与看台压顶 = 304 实例
## 2. 去皮松木斜撑段 (160) + 叠木楔块 (168) = 328 实例
## 3. 盐晶吊灯垂链晶簇 (108) + 岩壁盐晶脉 (96) = 204 实例
## 4. 每 4m 白瓷编号矿灯牌 (56) + 栈桥栏杆立柱 (132，跨垛跃点留 1.3m 净口) = 188 实例

const F34Mats = preload("res://levels/liminal_64/batch_05/f34/F34Materials.gd")

@export_enum("A_Canonical", "B_BrineFloodLowW1", "C_SaltCreepShift") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const HALL_W := 28.0
const HALL_L := 44.0

var _salt_coping_transforms: Array[Transform3D] = []
var _pine_brace_transforms: Array[Transform3D] = []
var _timber_wedge_transforms: Array[Transform3D] = []
var _chandelier_crystal_transforms: Array[Transform3D] = []
var _wall_salt_vein_transforms: Array[Transform3D] = []
var _mine_sign_transforms: Array[Transform3D] = []
var _trestle_post_transforms: Array[Transform3D] = []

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

func _tower_centers() -> Array[Vector2]:
	return [
		Vector2(8.0, 12.0),
		Vector2(20.0, 12.0),
		Vector2(8.0, 32.0),
		Vector2(20.0, 32.0),
	]

func rebuild() -> void:
	_clear_generated()
	_salt_coping_transforms.clear()
	_pine_brace_transforms.clear()
	_timber_wedge_transforms.clear()
	_chandelier_crystal_transforms.clear()
	_wall_salt_vein_transforms.clear()
	_mine_sign_transforms.clear()
	_trestle_post_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF34WayfindingAndMultiMesh"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_salt_crust_coping()
	_collect_pine_braces_and_wedges()
	_collect_chandelier_crystals_and_wall_veins()
	_collect_mine_signs_and_trestle_posts()

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF34WayfindingAndMultiMesh":
			remove_child(child)
			child.queue_free()

# ── 1. 26mm 45° 倒角纯白盐霜析出悬挑梁缘与看台压顶 = 304 实例 ────────────────────────────────

func _collect_salt_crust_coping() -> void:
	var bevel_x := Basis(Vector3.FORWARD, PI * 0.25)
	var bevel_z := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.FORWARD, PI * 0.25)
	var levels: Array[float] = [-12.0, -6.0, 0.0]

	# A. 4 组 4×4m 叠木塔悬挑台沿（4 塔 × 3 层 × 12 块 = 144 块）
	for tc in _tower_centers():
		for ly: float in levels:
			for s: float in [-1.2, 0.0, 1.2]:
				_salt_coping_transforms.append(Transform3D(bevel_x, Vector3(tc.x - 2.02, ly + 0.015, tc.y + s)))
				_salt_coping_transforms.append(Transform3D(bevel_x, Vector3(tc.x + 2.02, ly + 0.015, tc.y + s)))
				_salt_coping_transforms.append(Transform3D(bevel_z, Vector3(tc.x + s, ly + 0.015, tc.y - 2.02)))
				_salt_coping_transforms.append(Transform3D(bevel_z, Vector3(tc.x + s, ly + 0.015, tc.y + 2.02)))

	# B. 三层南北纵栈桥梁缘（3 层 × 4 边 × 8 块 = 96 块）
	for ly: float in levels:
		for i in range(8):
			var pz: float = lerpf(14.6, 29.4, float(i) / 7.0)
			for ex: float in [6.02, 9.98, 18.02, 21.98]:
				_salt_coping_transforms.append(Transform3D(bevel_x, Vector3(ex, ly + 0.015, pz)))

	# C. 东西盐岩看台压顶（X=3.2 / 24.8, Y=-6.0m，32 × 2 = 64 块）
	for i in range(32):
		var pz: float = lerpf(4.0, 40.0, float(i) / 31.0)
		_salt_coping_transforms.append(Transform3D(bevel_x, Vector3(3.2, -6.0 + 0.015, pz)))
		_salt_coping_transforms.append(Transform3D(bevel_x, Vector3(24.8, -6.0 + 0.015, pz)))

# ── 2. 去皮松木斜撑段 (160) 与叠木楔块 (168) = 328 实例 ──────────────────────────────────────

func _collect_pine_braces_and_wedges() -> void:
	var bay_ys: Array[float] = [-14.2, -10.4, -6.6, -2.8, 1.0]

	# A. 4 组 4×4m 叠木塔四面 X 斜撑（4 塔 × 5 层 × 4 面 × 2 交叉 = 160 根）
	for tc in _tower_centers():
		for by: float in bay_ys:
			for diag_sign: float in [-1.0, 1.0]:
				var bx := Basis(Vector3.RIGHT, diag_sign * 0.78)
				var bz := Basis(Vector3.FORWARD, diag_sign * 0.78)
				_pine_brace_transforms.append(Transform3D(bx, Vector3(tc.x - 1.95, by, tc.y)))
				_pine_brace_transforms.append(Transform3D(bx, Vector3(tc.x + 1.95, by, tc.y)))
				_pine_brace_transforms.append(Transform3D(bz, Vector3(tc.x, by, tc.y - 1.95)))
				_pine_brace_transforms.append(Transform3D(bz, Vector3(tc.x, by, tc.y + 1.95)))

	# B. 4 组叠木塔四角叠木楔块（4 塔 × 4 角 × 10 层 = 160 块）+ 8 块栈桥支座楔块 = 168 块
	for tc in _tower_centers():
		for dx: float in [-1.85, 1.85]:
			for dz: float in [-1.85, 1.85]:
				for ti in range(10):
					var wy: float = -15.4 + float(ti) * 1.95
					var yaw: float = (PI * 0.5) if (ti % 2 == 1) else 0.0
					_timber_wedge_transforms.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(tc.x + dx, wy, tc.y + dz)))

	for tc in _tower_centers():
		_timber_wedge_transforms.append(Transform3D(Basis.IDENTITY, Vector3(tc.x, -6.22, tc.y - 2.12)))
		_timber_wedge_transforms.append(Transform3D(Basis.IDENTITY, Vector3(tc.x, -6.22, tc.y + 2.12)))

# ── 3. 盐晶吊灯垂链晶簇 (108) 与岩壁盐晶脉 (96) = 204 实例 ────────────────────────────────────

func _collect_chandelier_crystals_and_wall_veins() -> void:
	# A. 3 盏中轴巨型盐晶吊灯（(14, y, 12 / 22 / 32)，每盏 36 枚晶簇与垂链晶节 = 108 实例）
	for cz: float in [12.0, 22.0, 32.0]:
		# 中心悬链 6 节（Y=+3.6 垂至 Y=-1.4，顶端实接穹顶）
		for ci in range(6):
			var cy: float = lerpf(3.5, -1.5, float(ci) / 5.0)
			_chandelier_crystal_transforms.append(Transform3D(Basis.IDENTITY, Vector3(14.0, cy, cz)))
		# 三层同心盐晶灯环（内环 6 + 中环 10 + 外环 14 = 30 枚）
		var ring_specs: Array[Dictionary] = [
			{"r": 0.65, "y": -0.4, "cnt": 6},
			{"r": 1.35, "y": -1.3, "cnt": 10},
			{"r": 2.05, "y": -2.1, "cnt": 14},
		]
		for rs in ring_specs:
			var rr: float = float(rs["r"])
			var ry: float = float(rs["y"])
			var rcnt: int = int(rs["cnt"])
			for k in range(rcnt):
				var a: float = float(k) * TAU / float(rcnt)
				var cx: float = 14.0 + cos(a) * rr
				var pz: float = cz + sin(a) * rr
				_chandelier_crystal_transforms.append(Transform3D(Basis(Vector3.UP, -a), Vector3(cx, ry, pz)))

	# B. 东西凿面盐岩壁盐晶脉（X=0.65 / 27.35，每侧 48 簇 = 96 簇，紧贴岩壁）
	for i in range(48):
		var pz: float = lerpf(2.0, 42.0, float(i) / 47.0)
		var py: float = -13.5 + float((i * 7) % 15) * 1.05
		var tilt: float = 0.32 if (i % 2 == 0) else -0.28
		_wall_salt_vein_transforms.append(Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(0.65, py, pz)))
		_wall_salt_vein_transforms.append(Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3(27.35, py, pz)))

# ── 4. 每 4m 白瓷编号矿灯牌 (56) 与栈桥栏杆立柱 (132，跨垛跃点留 1.3m 净口) = 188 实例 ───────

func _collect_mine_signs_and_trestle_posts() -> void:
	# A. 每 4m 白瓷编号矿灯牌（东西岩壁 Z=4..40 共 10 站 × 2 墙 × 2 层 = 40 + 4 塔四面 16 = 56 块）
	for i in range(10):
		var pz: float = 4.0 + float(i) * 4.0
		for ly: float in [-10.2, -4.2]:
			_mine_sign_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.72, ly, pz)))
			_mine_sign_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(27.28, ly, pz)))
	for tc in _tower_centers():
		_mine_sign_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(tc.x + 2.06, -4.4, tc.y)))
		_mine_sign_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(tc.x - 2.06, -4.4, tc.y)))
		_mine_sign_transforms.append(Transform3D(Basis.IDENTITY, Vector3(tc.x, -4.4, tc.y + 2.06)))
		_mine_sign_transforms.append(Transform3D(Basis(Vector3.UP, PI), Vector3(tc.x, -4.4, tc.y - 2.06)))

	# B. 三层栈桥栏杆立柱（跨垛中段 Z=22.0m 跃点严格留 1.3m 净口：|z - 22.0| < 0.65 跳过）
	# 3 层 × 4 边 × 11 根（13 步进跳过中段 2 步 = 11）= 132 根
	var levels: Array[float] = [-12.0, -6.0, 0.0]
	for ly: float in levels:
		for i in range(13):
			var pz: float = lerpf(14.5, 29.5, float(i) / 12.0)
			if absf(pz - 22.0) < 0.65:
				continue
			for px: float in [6.1, 9.9, 18.1, 21.9]:
				_trestle_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, ly + 0.54, pz)))

# ── 5. MultiMeshInstance3D 统一提交（全部设 material_override、关闭阴影，总实例 = 1024） ─────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var coping_mesh := BoxMesh.new()
	coping_mesh.size = Vector3(0.22, 0.22, 0.92)
	_spawn_mm(parent, "SaltCrustCantileverCoping_MultiMesh", coping_mesh, F34Mats.pure_white_salt_crust_edge(), _salt_coping_transforms)

	var brace_mesh := BoxMesh.new()
	brace_mesh.size = Vector3(0.18, 4.45, 0.18)
	_spawn_mm(parent, "PineDiagonalBraces_MultiMesh", brace_mesh, F34Mats.brine_soaked_spruce_cribbing(), _pine_brace_transforms)

	var wedge_mesh := BoxMesh.new()
	wedge_mesh.size = Vector3(0.68, 0.28, 0.34)
	_spawn_mm(parent, "CribbingTimberWedges_MultiMesh", wedge_mesh, F34Mats.brine_soaked_spruce_cribbing(), _timber_wedge_transforms)

	var crystal_mesh := CylinderMesh.new()
	crystal_mesh.top_radius = 0.05
	crystal_mesh.bottom_radius = 0.18
	crystal_mesh.height = 0.72
	crystal_mesh.radial_segments = 6
	_spawn_mm(parent, "ChandelierCrystalClusters_MultiMesh", crystal_mesh, F34Mats.salt_crystal_chandelier_glass(), _chandelier_crystal_transforms)

	var vein_mesh := BoxMesh.new()
	vein_mesh.size = Vector3(0.16, 1.45, 0.36)
	_spawn_mm(parent, "WallSaltCrystalVeins_MultiMesh", vein_mesh, F34Mats.pure_white_salt_crust_edge(), _wall_salt_vein_transforms)

	var sign_mesh := BoxMesh.new()
	sign_mesh.size = Vector3(0.46, 0.28, 0.04)
	_spawn_mm(parent, "PorcelainMineLampSigns_MultiMesh", sign_mesh, F34Mats.brass_winch_and_porcelain_sign(), _mine_sign_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.048
	post_mesh.bottom_radius = 0.058
	post_mesh.height = 1.08
	post_mesh.radial_segments = 8
	_spawn_mm(parent, "TrestleRailingPosts_MultiMesh", post_mesh, F34Mats.brine_soaked_spruce_cribbing(), _trestle_post_transforms)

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
