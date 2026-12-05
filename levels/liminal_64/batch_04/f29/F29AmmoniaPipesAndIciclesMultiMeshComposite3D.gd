@tool
class_name F29AmmoniaPipesAndIciclesMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F29 · 地下氨冷库与亚稳态冰窖腔室 (S06-08，24×28×16m)
## 严格统一坐标系：X in [0..24m]、Y in [-8..+8m]、Z in [0..28m]。
## 大规模 MultiMeshInstance3D 批处理（顶挂/壁挂铸铁氨冷排管 48+48 + 覆霜冷却翅片 252 = 348、
## 倒挂白霜冰柱林 216 + 冰凌簇 108 = 324 [变体 B 闪冻拉长、变体 C 中央震碎坠地]、
## 黄铜截止阀轮 64 + 护栏立柱 164 + 防爆煤气壁灯架/罩 32+32 + 白瓷冻结刻度牌/铜锈标 24+16 = 332，
## 总合批 >= 1000，全部细氨管/冰凌/护栏立柱强制 CAST_SHADOW_OFF），全部材质由 F29Materials 供给，零黄漆。

const F29Materials := preload("res://levels/liminal_64/batch_04/f29/F29Materials.gd")

@export_enum("A_Canonical", "B_FlashFreezeW3P3", "C_BlueFlameShatter") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const HALL_W := 24.0
const HALL_L := 28.0
const E1_Y := 0.0
const E2_Y := 4.2

var _ceil_pipe_transforms: Array[Transform3D] = []
var _wall_coil_transforms: Array[Transform3D] = []
var _cooling_fin_transforms: Array[Transform3D] = []
var _icicle_transforms: Array[Transform3D] = []
var _frost_cluster_transforms: Array[Transform3D] = []
var _valve_wheel_transforms: Array[Transform3D] = []
var _stanchion_transforms: Array[Transform3D] = []
var _sconce_cage_transforms: Array[Transform3D] = []
var _sconce_globe_transforms: Array[Transform3D] = []
var _freeze_plaque_transforms: Array[Transform3D] = []
var _verdigris_marker_transforms: Array[Transform3D] = []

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

func _hash01(seed_i: int) -> float:
	var v: float = sin(float(seed_i) * 12.9898 + 78.233) * 43758.5453
	return v - floor(v)

func rebuild() -> void:
	_clear_generated()
	_ceil_pipe_transforms.clear()
	_wall_coil_transforms.clear()
	_cooling_fin_transforms.clear()
	_icicle_transforms.clear()
	_frost_cluster_transforms.clear()
	_valve_wheel_transforms.clear()
	_stanchion_transforms.clear()
	_sconce_cage_transforms.clear()
	_sconce_globe_transforms.clear()
	_freeze_plaque_transforms.clear()
	_verdigris_marker_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF29AmmoniaAndIcicles"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_ammonia_pipes_and_fins()
	_collect_icicles_and_frost_clusters()
	_collect_valves_stanchions_sconces_and_plaques()

	_build_hero_manifold_valves_and_variant_fx(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF29AmmoniaAndIcicles":
			remove_child(child)
			child.queue_free()

# ── 1. 顶挂与壁挂密集铸铁翅片氨冷排管与盐水管束（48 + 48 + 252 = 348 实例） ────────────────

func _collect_ammonia_pipes_and_fins() -> void:
	var pipe_rot := Basis(Vector3.RIGHT, PI * 0.5)

	# 顶挂 12 列氨冷排管（X=2.4..21.6，Y=7.25m）× 4 段 = 48 管段，每列 12 片冷却翅片 = 144 片
	for xi in range(12):
		var px: float = lerpf(2.4, 21.6, float(xi) / 11.0)
		for seg_i in range(4):
			var pz: float = 5.0 + float(seg_i) * 6.0
			_ceil_pipe_transforms.append(Transform3D(pipe_rot, Vector3(px, 7.25, pz)))
		for fi in range(12):
			var fz: float = lerpf(2.2, 25.8, float(fi) / 11.0)
			_cooling_fin_transforms.append(Transform3D(pipe_rot, Vector3(px, 7.25, fz)))

	# 东西壁挂盐水排管束（X=1.15 / 22.85，6 层高度 Y=1.2..6.2m）× 4 段 = 48 管段，每排 9 片翅片 = 108 片
	for wx: float in [1.15, 22.85]:
		for ti in range(6):
			var py: float = 1.2 + float(ti) * 1.0
			for seg_i in range(4):
				var pz: float = 5.0 + float(seg_i) * 6.0
				_wall_coil_transforms.append(Transform3D(pipe_rot, Vector3(wx, py, pz)))
			for fi in range(9):
				var fz: float = lerpf(2.4, 25.6, float(fi) / 8.0)
				_cooling_fin_transforms.append(Transform3D(pipe_rot, Vector3(wx, py, fz)))

# ── 2. 倒挂白霜冰柱林（216）与冰凌簇（108）= 324 实例 ───────────────────────────────────────

func _collect_icicles_and_frost_clusters() -> void:
	var freeze_len_mult: float = 1.35 if variant_mode == 1 else 1.0

	# A. 顶挂排管下方冰柱林（12 列 × 12 根 = 144 根）+ E2 廊底倒挂冰柱（72 根）= 216 根
	for xi in range(12):
		var px: float = lerpf(2.4, 21.6, float(xi) / 11.0)
		for zi in range(12):
			var h1: float = _hash01(xi * 131 + zi * 29 + 7)
			var h2: float = _hash01(xi * 73 + zi * 53 + 19)
			var pz: float = lerpf(2.2, 25.8, (float(zi) + (h1 - 0.5) * 0.35) / 11.0)
			var sc_y: float = lerpf(0.65, 1.55, h2) * freeze_len_mult
			var sc_xz: float = lerpf(0.65, 1.30, h1)
			if variant_mode == 2 and pz >= 10.0 and pz <= 18.0 and px >= 5.5 and px <= 18.5:
				# 变体 C：青焰震爆将中央腔室顶挂冰柱震断坠落
				var sb := Basis(Vector3.UP, h1 * TAU) * Basis(Vector3.RIGHT, deg_to_rad(84.0))
				sb = sb.scaled(Vector3(sc_xz, sc_y * 0.65, sc_xz))
				_icicle_transforms.append(Transform3D(sb, Vector3(px, E1_Y + 0.10, pz)))
			else:
				var ib := Basis(Vector3.UP, h2 * TAU).scaled(Vector3(sc_xz, sc_y, sc_xz))
				_icicle_transforms.append(Transform3D(ib, Vector3(px, 7.05 - 0.55 * sc_y, pz)))

	# E2 二层廊底四周倒挂冰柱（东西各 24 + 南北各 12 = 72 根）
	for i in range(24):
		var h: float = _hash01(4000 + i * 37)
		var pz: float = lerpf(4.6, 23.4, float(i) / 23.0)
		var sc_y: float = lerpf(0.55, 1.20, h) * freeze_len_mult
		var ib := Basis(Vector3.UP, h * TAU).scaled(Vector3(0.85, sc_y, 0.85))
		_icicle_transforms.append(Transform3D(ib, Vector3(4.65, E2_Y - 0.18 - 0.50 * sc_y, pz)))
		_icicle_transforms.append(Transform3D(ib, Vector3(19.35, E2_Y - 0.18 - 0.50 * sc_y, pz)))
	for i in range(12):
		var h: float = _hash01(5000 + i * 43)
		var px: float = lerpf(5.2, 18.8, float(i) / 11.0)
		var sc_y: float = lerpf(0.55, 1.15, h) * freeze_len_mult
		var ib := Basis(Vector3.UP, h * TAU).scaled(Vector3(0.85, sc_y, 0.85))
		_icicle_transforms.append(Transform3D(ib, Vector3(px, E2_Y - 0.18 - 0.50 * sc_y, 4.65)))
		_icicle_transforms.append(Transform3D(ib, Vector3(px, E2_Y - 0.18 - 0.50 * sc_y, 23.35)))

	# B. 冰凌簇与白霜断棱丛（沿 E1 冰池四周与壁脚 108 簇）
	for i in range(54):
		var h1: float = _hash01(6000 + i * 23 + 3)
		var h2: float = _hash01(6000 + i * 47 + 11)
		var pz: float = lerpf(2.2, 25.8, (float(i) + h1 * 0.4) / 54.0)
		var sc: float = lerpf(0.65, 1.35, h2) * (1.20 if variant_mode == 1 else 1.0)
		var fb := Basis(Vector3.UP, h1 * TAU).scaled(Vector3(sc, sc * 0.9, sc))
		_frost_cluster_transforms.append(Transform3D(fb, Vector3(5.45, E1_Y + 0.22 * sc, pz)))
		_frost_cluster_transforms.append(Transform3D(fb, Vector3(18.55, E1_Y + 0.22 * sc, pz)))

# ── 3. 黄铜截止阀轮（64）、护栏立柱（164）、防爆煤气壁灯（32+32）与白瓷冻结刻度牌/铜锈标（24+16）= 332 实例 ──

func _collect_valves_stanchions_sconces_and_plaques() -> void:
	# 黄铜截止阀轮（东西排管汇流排：16 站 × 2 侧 × 2 层 = 64 个，L=88 高光）
	for i in range(16):
		var z: float = lerpf(2.5, 25.5, float(i) / 15.0)
		for wx: float in [1.55, 22.45]:
			var rot := Basis(Vector3.FORWARD, PI * 0.5)
			for vy: float in [1.45, 5.45]:
				_valve_wheel_transforms.append(Transform3D(rot, Vector3(wx, vy, z)))

	# E1 冰池周边护栏立柱 + E2 顶廊护栏立柱（四向留 1.6m 开口，总 164+ 根）
	for i in range(32):
		var z: float = lerpf(5.2, 22.8, float(i) / 31.0)
		if absf(z - 14.0) < 0.80:
			continue
		for ex: float in [5.25, 18.75]:
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ex, E1_Y + 0.54, z)))
		for ex2: float in [4.65, 19.35]:
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ex2, E2_Y + 0.54, z)))
	for i in range(14):
		var x: float = lerpf(5.6, 18.4, float(i) / 13.0)
		if absf(x - 12.0) < 0.80:
			continue
		for ez: float in [5.25, 22.75]:
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, E1_Y + 0.54, ez)))
		for ez2: float in [4.65, 23.35]:
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, E2_Y + 0.54, ez2)))

	# 防爆煤气壁灯架与暖光灯罩（8 排 × 2 侧 × 2 层 = 32 架 + 32 罩）
	for i in range(8):
		var z: float = lerpf(3.2, 24.8, float(i) / 7.0)
		for wx: float in [1.48, 22.52]:
			var in_dir: float = 1.0 if wx < 12.0 else -1.0
			for ly: float in [2.6, 6.2]:
				_sconce_cage_transforms.append(Transform3D(Basis.IDENTITY, Vector3(wx + in_dir * 0.16, ly, z)))
				_sconce_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(wx + in_dir * 0.24, ly + 0.18, z)))

	# 白瓷冻结刻度标牌（12 × 2 侧 = 24 块）与淡绿铜锈阀门路标（8 × 2 侧 = 16 块）
	for i in range(12):
		var z: float = lerpf(3.0, 25.0, float(i) / 11.0)
		_freeze_plaque_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.42, 2.05, z)))
		_freeze_plaque_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(22.58, 2.05, z)))
	for i in range(8):
		var z: float = lerpf(4.0, 24.0, float(i) / 7.0)
		_verdigris_marker_transforms.append(Transform3D(Basis.IDENTITY, Vector3(1.52, 0.85, z)))
		_verdigris_marker_transforms.append(Transform3D(Basis.IDENTITY, Vector3(22.48, 0.85, z)))

# ── 4. 英雄级黄铜氨冷总截止阀站与变体 C 液氨青焰震爆喷口 ─────────────────────────────────────

func _build_hero_manifold_valves_and_variant_fx(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "HeroAmmoniaManifoldValves"
	parent.add_child(group)

	for vx: float in [3.8, 20.2]:
		for vz: float in [5.5, 22.5]:
			var vn := Node3D.new()
			vn.name = "HeroCutoffValve_X%d_Z%d" % [int(vx), int(vz)]
			vn.position = Vector3(vx, E1_Y, vz)
			group.add_child(vn)
			_add_cyl(vn, "IronPedestal", 0.20, 0.94, Vector3(0.0, 0.47, 0.0), Vector3.ZERO, F29Materials.ammonia_compressor_iron(), false)
			_add_cyl(vn, "VerdigrisCollar", 0.22, 0.14, Vector3(0.0, 0.86, 0.0), Vector3.ZERO, F29Materials.verdigris_valve_marker(), false)
			_add_cyl(vn, "BrassStem", 0.052, 0.38, Vector3(0.0, 1.08, 0.0), Vector3.ZERO, F29Materials.brass_cutoff_valve(), false)
			for sp_i in range(4):
				var ang: float = float(sp_i) * PI * 0.25
				_add_box(vn, "Spoke_%d" % sp_i, Vector3(0.80, 0.05, 0.05), Vector3(0.0, 1.26, 0.0), Vector3(0.0, ang, 0.0), F29Materials.brass_cutoff_valve(), false)
			for seg_i in range(8):
				var ang: float = float(seg_i) * TAU / 8.0
				_add_box(vn, "Rim_%d" % seg_i, Vector3(0.065, 0.065, 0.32), Vector3(cos(ang) * 0.40, 1.26, sin(ang) * 0.40), Vector3(0.0, -ang, 0.0), F29Materials.brass_cutoff_valve(), false)

	if variant_mode == 2:
		# 变体 C：液氨微漏青焰喷口（东西汇流排 Z=10 / 18m）
		for fz: float in [10.0, 18.0]:
			for fx: float in [1.9, 22.1]:
				_add_cyl(group, "BlueFlameLeak_X%d_Z%d" % [int(fx), int(fz)], 0.28, 1.35, Vector3(fx, 1.65, fz), Vector3.ZERO, F29Materials.blue_flame_ammonia_glow(), false)

# ── 5. MultiMeshInstance3D 统一提交（全部强制 CAST_SHADOW_OFF，总实例 >= 1000） ────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var pipe_mesh := CylinderMesh.new()
	pipe_mesh.top_radius = 0.095
	pipe_mesh.bottom_radius = 0.095
	pipe_mesh.height = 5.96
	pipe_mesh.radial_segments = 8
	_spawn_mm(parent, "CeilingAmmoniaPipes_MultiMesh", pipe_mesh, F29Materials.ammonia_compressor_iron(), _ceil_pipe_transforms)
	_spawn_mm(parent, "WallFinnedCoils_MultiMesh", pipe_mesh, F29Materials.ammonia_compressor_iron(), _wall_coil_transforms)

	var fin_mesh := CylinderMesh.new()
	fin_mesh.top_radius = 0.22
	fin_mesh.bottom_radius = 0.22
	fin_mesh.height = 0.04
	fin_mesh.radial_segments = 8
	_spawn_mm(parent, "PipeCoolingFins_MultiMesh", fin_mesh, F29Materials.white_frost_ice_edge(), _cooling_fin_transforms)

	var icicle_mesh := CylinderMesh.new()
	icicle_mesh.top_radius = 0.14
	icicle_mesh.bottom_radius = 0.015
	icicle_mesh.height = 1.15
	icicle_mesh.radial_segments = 6
	_spawn_mm(parent, "HangingIcicles_MultiMesh", icicle_mesh, F29Materials.solid_metastable_ice(), _icicle_transforms)

	var frost_mesh := BoxMesh.new()
	frost_mesh.size = Vector3(0.45, 0.42, 0.45)
	_spawn_mm(parent, "FrostCrystalClusters_MultiMesh", frost_mesh, F29Materials.white_frost_ice_edge(), _frost_cluster_transforms)

	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.18
	wheel_mesh.bottom_radius = 0.18
	wheel_mesh.height = 0.06
	wheel_mesh.radial_segments = 10
	_spawn_mm(parent, "BrassValveWheels_MultiMesh", wheel_mesh, F29Materials.brass_cutoff_valve(), _valve_wheel_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.038
	post_mesh.bottom_radius = 0.048
	post_mesh.height = 1.08
	post_mesh.radial_segments = 8
	_spawn_mm(parent, "GalleryStanchions_MultiMesh", post_mesh, F29Materials.ammonia_compressor_iron(), _stanchion_transforms)

	var cage_mesh := BoxMesh.new()
	cage_mesh.size = Vector3(0.24, 0.16, 0.12)
	_spawn_mm(parent, "SconceCages_MultiMesh", cage_mesh, F29Materials.ammonia_compressor_iron(), _sconce_cage_transforms)

	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.16
	globe_mesh.height = 0.34
	globe_mesh.radial_segments = 8
	globe_mesh.rings = 6
	var sconce_mat: Material = F29Materials.blue_flame_ammonia_glow() if variant_mode == 2 else F29Materials.explosion_proof_sconce_glow()
	_spawn_mm(parent, "SconceGlobes_MultiMesh", globe_mesh, sconce_mat, _sconce_globe_transforms)

	var plaque_mesh := BoxMesh.new()
	plaque_mesh.size = Vector3(0.48, 0.28, 0.04)
	_spawn_mm(parent, "FreezeScalePlaques_MultiMesh", plaque_mesh, F29Materials.white_frost_ice_edge(), _freeze_plaque_transforms)

	var marker_mesh := BoxMesh.new()
	marker_mesh.size = Vector3(0.18, 0.42, 0.18)
	_spawn_mm(parent, "VerdigrisValveMarkers_MultiMesh", marker_mesh, F29Materials.verdigris_valve_marker(), _verdigris_marker_transforms)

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
