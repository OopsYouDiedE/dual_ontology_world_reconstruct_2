@tool
class_name F28BollardsAndRailingsMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F28 · 五级阶梯船闸 (S05-09，吸收 S05-02 连通器，20×48×20m)
## 严格统一坐标系：X in [0..20m]、Y in [-4..+16m]、Z in [0..48m]，北高南低：
## y(z) = clampf((44.0 - z) * 0.2, 0.0, 8.0)（Z=44 南端 y=0.0 -> Z=4 北端 y=8.0，坡度约 11.31°）。
## 大规模 MultiMeshInstance3D 批处理（两岸 11° 纤道铁栏立柱 200 + 扶手件 160 = 360、
## 每 4.0m 铸铁系船柱 44 + 绞盘齿条 132 + 防风煤气灯杆/罩 44+44 = 264、
## 五级闸壁白碱水位标条 160 + 黄铜摇柄 72 + 白瓷 1-5 级刻度牌 60 = 292，总合批 >= 910，全部强制 CAST_SHADOW_OFF），
## 全部材质由 F28Materials 供给，零黄漆。

const F28Materials := preload("res://levels/liminal_64/batch_04/f28/F28Materials.gd")

@export_enum("A_Canonical", "B_WavefrontSurgeLK4", "C_WaterHammerBreach") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const LOCK_W := 20.0
const LOCK_L := 48.0
const SLOPE_PITCH := 0.19739555984988078 # atan2(0.2, 1.0) ≈ 11.31°（北高南低，绕 +X 正旋）

var _rail_post_transforms: Array[Transform3D] = []
var _handrail_transforms: Array[Transform3D] = []
var _bollard_transforms: Array[Transform3D] = []
var _capstan_rack_transforms: Array[Transform3D] = []
var _lamp_post_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []
var _alkali_strip_transforms: Array[Transform3D] = []
var _brass_crank_transforms: Array[Transform3D] = []
var _level_plaque_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(LOCK_W, 0.0),
		Vector2(LOCK_W, LOCK_L),
		Vector2(0.0, LOCK_L),
	])

func _towpath_y(z: float) -> float:
	return clampf((44.0 - z) * 0.2, 0.0, 8.0)

func rebuild() -> void:
	_clear_generated()
	_rail_post_transforms.clear()
	_handrail_transforms.clear()
	_bollard_transforms.clear()
	_capstan_rack_transforms.clear()
	_lamp_post_transforms.clear()
	_lamp_globe_transforms.clear()
	_alkali_strip_transforms.clear()
	_brass_crank_transforms.clear()
	_level_plaque_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF28BollardsAndRailings"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_towpath_railings()
	_collect_bollards_capstans_and_lamps()
	_collect_waterlines_cranks_and_plaques()

	_build_miter_gate_signal_beacons(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF28BollardsAndRailings":
			remove_child(child)
			child.queue_free()

# ── 1. 两岸连续 11° 纤道铁栏立柱（200）与扶手件（160）= 360 实例 ────────────────────────────

func _collect_towpath_railings() -> void:
	# 56 步进沿 Z=2..46：外栏 X=1.0/19.0 连续，内栏 X=5.3/14.7 在 6 道人字门步桥（Z=4,12,20,28,36,44）留 1.6m 开口
	var steps := 56
	for i in range(steps):
		var z: float = lerpf(2.0, 46.0, float(i) / float(steps - 1))
		var ty: float = _towpath_y(z)
		for ox: float in [1.0, 19.0]:
			_rail_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ox, ty + 0.54, z)))
		var at_gate_gap := false
		for gz: float in [4.0, 12.0, 20.0, 28.0, 36.0, 44.0]:
			if absf(z - gz) < 0.80:
				at_gate_gap = true
				break
		if not at_gate_gap:
			for ix: float in [5.3, 14.7]:
				_rail_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ix, ty + 0.54, z)))

	# 沿 Z=4..44 分 20 段 × 4 列栏杆 × 2 层扶手（顶扶手 + 中横杆）= 160 段，严格贴合 +11.31° 北高南低斜坡
	var slope_basis := Basis(Vector3.RIGHT, SLOPE_PITCH)
	for i in range(20):
		var zm: float = 5.0 + float(i) * 2.0
		var ty: float = _towpath_y(zm)
		for rx: float in [1.0, 5.3, 14.7, 19.0]:
			_handrail_transforms.append(Transform3D(slope_basis, Vector3(rx, ty + 1.05, zm)))
			_handrail_transforms.append(Transform3D(slope_basis, Vector3(rx, ty + 0.58, zm)))

# ── 2. 每 4.0m 铸铁系船柱（44）、绞盘齿条（132）与防风煤气灯杆/罩（44+44）= 264 实例 ─────────

func _collect_bollards_capstans_and_lamps() -> void:
	# 每 4.0m 一组（Z=4..44 共 11 组 × 两岸）
	for i in range(11):
		var z: float = 4.0 + float(i) * 4.0
		var ty: float = _towpath_y(z)
		for side_sign: float in [-1.0, 1.0]:
			var bx: float = 10.0 + side_sign * 5.45
			# 双联铸铁系船柱（11 × 2 × 2 = 44 座）
			_bollard_transforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, ty + 0.34, z - 0.55)))
			_bollard_transforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, ty + 0.34, z + 0.55)))

			# 绞盘齿条与闸门启闭齿杆（每组 6 件 × 22 站 = 132 件；变体 C 中段水锤破口处歪斜卡滞）
			for ri in range(6):
				var rz: float = z + (float(ri) - 2.5) * 0.24
				var rx: float = 10.0 + side_sign * 6.35
				var rb := Basis.IDENTITY
				if variant_mode == 2 and z >= 20.0 and z <= 28.0:
					rb = Basis(Vector3.FORWARD, side_sign * 0.28) * Basis(Vector3.RIGHT, 0.14)
				_capstan_rack_transforms.append(Transform3D(rb, Vector3(rx, ty + 0.62, rz)))

			# 主防风煤气灯（11 × 2 = 22 盏）
			var lx: float = 10.0 + side_sign * 8.45
			_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, ty + 1.48, z)))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, ty + 2.98, z)))

	# 增设外纤道与闸头补光煤气灯（11 × 2 = 22 盏 -> 合计 44 杆 + 44 罩）
	for i in range(11):
		var z: float = 2.0 + float(i) * 4.4
		var ty: float = _towpath_y(z)
		for side_sign: float in [-1.0, 1.0]:
			var lx: float = 10.0 + side_sign * 6.95
			_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, ty + 1.38, z)))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, ty + 2.86, z)))

# ── 3. 五级闸壁白碱水位标条（160）、黄铜摇柄（72）与白瓷 1-5 级刻度牌（60）= 292 实例 ─────────

func _collect_waterlines_cranks_and_plaques() -> void:
	# 五级闸室（第 1 级 Z=36..44 最低 -> 第 5 级 Z=4..12 最高）
	for lock_idx in range(5):
		var z_north: float = 4.0 + float(4 - lock_idx) * 8.0
		var z_south: float = z_north + 8.0
		var chamber_water_y: float = float(lock_idx) * 1.6 - 0.35
		if variant_mode == 1 and lock_idx == 3:
			chamber_water_y += 0.55 # 变体 B：LK4 涌浪抬高水位标条

		# 白碱水位标条：每级 × 2 壁 × 16 段 = 160 条
		for si in range(16):
			var sz: float = lerpf(z_north + 0.3, z_south - 0.3, float(si) / 15.0)
			_alkali_strip_transforms.append(Transform3D(Basis.IDENTITY, Vector3(5.54, chamber_water_y, sz)))
			_alkali_strip_transforms.append(Transform3D(Basis.IDENTITY, Vector3(14.46, chamber_water_y, sz)))

		# 白瓷 1-5 级刻度牌：每级 × 2 壁 × 6 块 = 60 块
		for pi in range(6):
			var pz: float = lerpf(z_north + 0.8, z_south - 0.8, float(pi) / 5.0)
			var py: float = _towpath_y(pz) - 0.55
			_level_plaque_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(5.56, py, pz)))
			_level_plaque_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(14.44, py, pz)))

	# 黄铜摇柄与闸门齿轮曲柄（6 道闸门 × 2 侧 × 6 件 = 72 件，L=86 交互高光）
	for gz: float in [4.0, 12.0, 20.0, 28.0, 36.0, 44.0]:
		var ty: float = _towpath_y(gz)
		for side_sign: float in [-1.0, 1.0]:
			var cx: float = 10.0 + side_sign * 5.95
			for ci in range(6):
				var cz: float = gz + (float(ci) - 2.5) * 0.32
				var ang: float = float(ci) * 0.45 + float(variant_mode) * 0.55
				var cb := Basis(Vector3.FORWARD, ang)
				_brass_crank_transforms.append(Transform3D(cb, Vector3(cx, ty + 1.02, cz)))

# ── 4. 六道人字闸门绿闭/红开信号灯柱（直观指示门顶步桥通行态） ───────────────────────────────

func _build_miter_gate_signal_beacons(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "MiterGateSignalBeacons"
	parent.add_child(group)

	var gate_zs: Array[float] = [44.0, 36.0, 28.0, 20.0, 12.0, 4.0]
	for idx in range(gate_zs.size()):
		var gz: float = gate_zs[idx]
		var ty: float = _towpath_y(gz)
		var is_green: bool = (idx % 2 == 0)
		if variant_mode == 1:
			is_green = (idx == 3 or idx == 4)
		elif variant_mode == 2:
			is_green = (idx < 2)
		var b_mat: Material = F28Materials.gate_beacon_green() if is_green else F28Materials.gate_beacon_red()

		for side_sign: float in [-1.0, 1.0]:
			var bx: float = 10.0 + side_sign * 5.15
			var bn := Node3D.new()
			bn.name = "GateBeacon_G%d_%s" % [idx + 1, "E" if side_sign > 0.0 else "W"]
			bn.position = Vector3(bx, ty, gz)
			group.add_child(bn)
			_add_cyl(bn, "BeaconPost", 0.065, 1.85, Vector3(0.0, 0.925, 0.0), Vector3.ZERO, F28Materials.black_oak_miter_gate(), false)
			_add_cyl(bn, "BrassCollar", 0.095, 0.10, Vector3(0.0, 1.72, 0.0), Vector3.ZERO, F28Materials.brass_crank_and_plate(), false)
			_add_cyl(bn, "SignalLens", 0.14, 0.26, Vector3(0.0, 1.98, 0.0), Vector3.ZERO, b_mat, false)

# ── 5. MultiMeshInstance3D 统一提交（全部强制 CAST_SHADOW_OFF，总实例 >= 910） ─────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.038
	post_mesh.bottom_radius = 0.048
	post_mesh.height = 1.08
	post_mesh.radial_segments = 8
	_spawn_mm(parent, "TowpathRailingPosts_MultiMesh", post_mesh, F28Materials.black_oak_miter_gate(), _rail_post_transforms)

	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.06, 0.06, 2.04)
	_spawn_mm(parent, "TowpathHandrailSegments_MultiMesh", rail_mesh, F28Materials.black_oak_miter_gate(), _handrail_transforms)

	var bollard_mesh := CylinderMesh.new()
	bollard_mesh.top_radius = 0.18
	bollard_mesh.bottom_radius = 0.22
	bollard_mesh.height = 0.68
	bollard_mesh.radial_segments = 10
	_spawn_mm(parent, "CastIronBollards_MultiMesh", bollard_mesh, F28Materials.black_oak_miter_gate(), _bollard_transforms)

	var rack_mesh := BoxMesh.new()
	rack_mesh.size = Vector3(0.11, 1.24, 0.11)
	_spawn_mm(parent, "CapstanRacks_MultiMesh", rack_mesh, F28Materials.black_oak_miter_gate(), _capstan_rack_transforms)

	var lamp_post_mesh := CylinderMesh.new()
	lamp_post_mesh.top_radius = 0.058
	lamp_post_mesh.bottom_radius = 0.105
	lamp_post_mesh.height = 2.92
	lamp_post_mesh.radial_segments = 10
	_spawn_mm(parent, "CapstanLampPosts_MultiMesh", lamp_post_mesh, F28Materials.black_oak_miter_gate(), _lamp_post_transforms)

	var lamp_globe_mesh := SphereMesh.new()
	lamp_globe_mesh.radius = 0.20
	lamp_globe_mesh.height = 0.42
	lamp_globe_mesh.radial_segments = 10
	lamp_globe_mesh.rings = 6
	_spawn_mm(parent, "CapstanLampGlobes_MultiMesh", lamp_globe_mesh, F28Materials.capstan_gaslamp_glow(), _lamp_globe_transforms)

	var alkali_mesh := BoxMesh.new()
	alkali_mesh.size = Vector3(0.035, 0.24, 0.46)
	_spawn_mm(parent, "AlkaliWaterlineStrips_MultiMesh", alkali_mesh, F28Materials.alkali_waterline_band(), _alkali_strip_transforms)

	var crank_mesh := BoxMesh.new()
	crank_mesh.size = Vector3(0.42, 0.06, 0.06)
	_spawn_mm(parent, "BrassWinchCranks_MultiMesh", crank_mesh, F28Materials.brass_crank_and_plate(), _brass_crank_transforms)

	var plaque_mesh := BoxMesh.new()
	plaque_mesh.size = Vector3(0.46, 0.26, 0.04)
	_spawn_mm(parent, "LockLevelPlaques_MultiMesh", plaque_mesh, F28Materials.pale_coping_and_footbridge(), _level_plaque_transforms)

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
