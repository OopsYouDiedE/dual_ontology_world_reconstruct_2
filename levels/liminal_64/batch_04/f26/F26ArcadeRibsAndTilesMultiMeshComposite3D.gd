@tool
class_name F26ArcadeRibsAndTilesMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F26 · 维多利亚公共浴场巨池 (S05-07，Level 37 池核，28×40×16m)
## 严格统一坐标系：X in [0..28m]、Y in [-4..+12m]、Z in [0..40m]。
## 大规模 MultiMeshInstance3D 批处理（二层/顶层暗古铜栏杆立柱 228 + 排水篦子格栅条 136 = 364、
## 桶形钢木屋架斜腹杆 180 + 拱券砖肋饰条 96 = 276、瓷砖柱廊 2550K 煤气球灯杆与暖光灯罩 48+48 = 96、
## 深蓝马赛克水位线块 200 + 白瓷水深牌 28 = 228 [变体 B 排空增 24 池底标线]，总合批 >= 960，全部强制 CAST_SHADOW_OFF），
## 全部材质由 F26Materials 供给，零黄漆。

const F26Materials := preload("res://levels/liminal_64/batch_04/f26/F26Materials.gd")

@export_enum("A_Canonical", "B_DrainedFloorW0", "C_BacksuckedMistDrop") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const HALL_W := 28.0
const HALL_L := 40.0
const E1_Y := 0.0
const E2_Y := 4.2
const E3_Y := 8.0
const POOL_FLOOR_Y := -3.4

var _baluster_transforms: Array[Transform3D] = []
var _grate_bar_transforms: Array[Transform3D] = []
var _truss_strut_transforms: Array[Transform3D] = []
var _arch_rib_transforms: Array[Transform3D] = []
var _lamp_stem_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []
var _mosaic_tile_transforms: Array[Transform3D] = []
var _depth_plate_transforms: Array[Transform3D] = []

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

func rebuild() -> void:
	_clear_generated()
	_baluster_transforms.clear()
	_grate_bar_transforms.clear()
	_truss_strut_transforms.clear()
	_arch_rib_transforms.clear()
	_lamp_stem_transforms.clear()
	_lamp_globe_transforms.clear()
	_mosaic_tile_transforms.clear()
	_depth_plate_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF26ArcadeRibsAndTiles"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_balusters_and_drain_grates()
	_collect_barrel_truss_and_arcade_ribs()
	_collect_cloister_gas_globes()
	_collect_mosaic_waterline_and_depth_plates()

	_build_hero_brass_valves_and_marble_piers(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF26ArcadeRibsAndTiles":
			remove_child(child)
			child.queue_free()

# ── 1. 二层/顶层暗古铜栏杆立柱（228）与池畔排水篦子格栅条（136）= 364 实例 ──────────────────

func _collect_balusters_and_drain_grates() -> void:
	# E2 二层环廊栏杆立柱（Y=4.2，东西各 46 根、南北各 20 根，留 1.6m 开口）
	var e2_z_steps := 48
	for i in range(e2_z_steps):
		var z: float = lerpf(4.8, 35.2, float(i) / float(e2_z_steps - 1))
		if absf(z - 20.0) < 0.80:
			continue
		for bx: float in [4.9, 23.1]:
			_baluster_transforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, E2_Y + 0.54, z)))

	var e2_x_steps := 22
	for i in range(e2_x_steps):
		var x: float = lerpf(5.4, 22.6, float(i) / float(e2_x_steps - 1))
		if absf(x - 14.0) < 0.80:
			continue
		for bz: float in [4.9, 35.1]:
			_baluster_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, E2_Y + 0.54, bz)))

	# E3 顶层天窗检修廊栏杆立柱（Y=8.0，东西各 48 根 = 96 根）
	for i in range(48):
		var z: float = lerpf(4.2, 35.8, float(i) / 47.0)
		for bx: float in [4.55, 23.45]:
			_baluster_transforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, E3_Y + 0.54, z)))

	# 池畔溢流排水篦子格栅条（东西各 44 条 + 南北各 24 条 = 136 条，抬升 10mm 防 z-fighting）
	for i in range(44):
		var z: float = lerpf(6.0, 34.0, float(i) / 43.0)
		for gx: float in [5.62, 22.38]:
			_grate_bar_transforms.append(Transform3D(Basis.IDENTITY, Vector3(gx, E1_Y + 0.010, z)))
	for i in range(24):
		var x: float = lerpf(6.4, 21.6, float(i) / 23.0)
		var rot := Basis(Vector3.UP, PI * 0.5)
		for gz: float in [5.62, 34.38]:
			_grate_bar_transforms.append(Transform3D(rot, Vector3(x, E1_Y + 0.010, gz)))

# ── 2. 桶形钢木屋架斜腹杆（180）与拱券砖肋饰条（96）= 276 实例 ───────────────────────────────

func _collect_barrel_truss_and_arcade_ribs() -> void:
	# 9 榀桶形屋架（Z=4..36，每 4m 一榀），每榀沿半圆拱（半径 9.6m，圆心 X=14, Y=8.2）排 10 节间 × 2 交叉斜腹杆 = 180
	for bay_i in range(9):
		var z: float = 4.0 + float(bay_i) * 4.0
		for seg_i in range(10):
			var a: float = lerpf(deg_to_rad(18.0), deg_to_rad(162.0), (float(seg_i) + 0.5) / 10.0)
			var rx: float = 14.0 + cos(a) * 9.5
			var ry: float = 8.2 + sin(a) * 3.4
			for diag_sign: float in [-1.0, 1.0]:
				var tangent_rot := Basis(Vector3.FORWARD, a - PI * 0.5 + diag_sign * 0.55)
				_truss_strut_transforms.append(Transform3D(tangent_rot, Vector3(rx, ry, z)))

	# 东西柱廊各 8 跨圆拱券 × 6 块釉面砖拱肋饰条 = 96 实例
	for bay_i in range(8):
		var zc: float = 6.0 + float(bay_i) * 4.0
		for ax: float in [5.15, 22.85]:
			for vi in range(6):
				var a: float = lerpf(deg_to_rad(22.0), deg_to_rad(158.0), float(vi) / 5.0)
				var vz: float = zc + cos(a) * 1.55
				var vy: float = 2.65 + sin(a) * 1.35
				var vb := Basis(Vector3.RIGHT, a - PI * 0.5)
				_arch_rib_transforms.append(Transform3D(vb, Vector3(ax, vy, vz)))

# ── 3. 瓷砖柱廊 2550K 煤气球灯杆与暖光灯罩（48 + 48 = 96 实例） ──────────────────────────────

func _collect_cloister_gas_globes() -> void:
	# E1 柱廊（Y=3.2）与 E2 柱廊（Y=7.2），每层东西各 10 盏 + 南北各 2 盏 = 24 × 2 = 48 盏
	for tier_y: float in [3.2, 7.2]:
		for i in range(10):
			var z: float = lerpf(5.0, 35.0, float(i) / 9.0)
			for lx: float in [5.35, 22.65]:
				_lamp_stem_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, tier_y + 0.34, z)))
				if variant_mode == 2 and tier_y > 5.0 and absf(z - 20.0) < 3.6:
					continue
				_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, tier_y, z)))
		for lx: float in [10.0, 18.0]:
			for lz: float in [5.35, 34.65]:
				_lamp_stem_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, tier_y + 0.34, lz)))
				_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, tier_y, lz)))

# ── 4. 深蓝马赛克水位线块（200，变体 B +24）与白瓷水深牌（28）= 228+ 实例 ────────────────────

func _collect_mosaic_waterline_and_depth_plates() -> void:
	# 池内壁深蓝马赛克水位线镶带（Y=-0.35m，东西各 64 块 + 南北各 36 块 = 200 块）
	for i in range(64):
		var z: float = lerpf(6.2, 33.8, float(i) / 63.0)
		_mosaic_tile_transforms.append(Transform3D(Basis.IDENTITY, Vector3(6.03, -0.35, z)))
		_mosaic_tile_transforms.append(Transform3D(Basis.IDENTITY, Vector3(21.97, -0.35, z)))
	for i in range(36):
		var x: float = lerpf(6.2, 21.8, float(i) / 35.0)
		var rot := Basis(Vector3.UP, PI * 0.5)
		_mosaic_tile_transforms.append(Transform3D(rot, Vector3(x, -0.35, 6.03)))
		_mosaic_tile_transforms.append(Transform3D(rot, Vector3(x, -0.35, 33.97)))

	# 变体 B（排空池底 W0）：池底外露深蓝泳道引导镶带（24 块，Y=-3.38m）
	if variant_mode == 1:
		for i in range(12):
			var z: float = lerpf(8.0, 32.0, float(i) / 11.0)
			for lx: float in [11.0, 17.0]:
				var rot := Basis(Vector3.FORWARD, PI * 0.5)
				_mosaic_tile_transforms.append(Transform3D(rot, Vector3(lx, POOL_FLOOR_Y + 0.02, z)))

	# 池沿与柱身白瓷水深牌（东西各 10 块 + 南北各 4 块 = 28 块）
	for i in range(10):
		var z: float = lerpf(6.5, 33.5, float(i) / 9.0)
		_depth_plate_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(6.06, -0.10, z)))
		_depth_plate_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(21.94, -0.10, z)))
	for i in range(4):
		var x: float = lerpf(8.5, 19.5, float(i) / 3.0)
		_depth_plate_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, -0.10, 6.06)))
		_depth_plate_transforms.append(Transform3D(Basis(Vector3.UP, PI), Vector3(x, -0.10, 33.94)))

# ── 5. 黄铜进水阀轮（L=88）与卡拉拉大理石跳墩（零黄漆） ─────────────────────────────────────

func _build_hero_brass_valves_and_marble_piers(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "HeroBrassValvesAndMarblePiers"
	parent.add_child(group)

	# 四角黄铜进水/回吸总阀轮（L=88 交互高光）
	for vx: float in [4.4, 23.6]:
		for vz: float in [6.5, 33.5]:
			var vn := Node3D.new()
			vn.name = "BrassBathValve_X%d_Z%d" % [int(vx), int(vz)]
			vn.position = Vector3(vx, E1_Y, vz)
			group.add_child(vn)
			_add_cyl(vn, "ValvePedestal", 0.20, 0.94, Vector3(0.0, 0.47, 0.0), Vector3.ZERO, F26Materials.dark_bronze_railing(), false)
			_add_cyl(vn, "BrassStem", 0.052, 0.38, Vector3(0.0, 1.06, 0.0), Vector3.ZERO, F26Materials.brass_valve_and_depth_plate(), false)
			var spin_bias: float = 0.35 if variant_mode == 2 else 0.0
			for sp_i in range(4):
				var ang: float = float(sp_i) * PI * 0.25 + spin_bias
				_add_box(vn, "Spoke_%d" % sp_i, Vector3(0.78, 0.048, 0.048), Vector3(0.0, 1.24, 0.0), Vector3(0.0, ang, 0.0), F26Materials.brass_valve_and_depth_plate(), false)
			for seg_i in range(8):
				var ang: float = float(seg_i) * TAU / 8.0 + spin_bias
				_add_box(vn, "Rim_%d" % seg_i, Vector3(0.064, 0.064, 0.32), Vector3(cos(ang) * 0.39, 1.24, sin(ang) * 0.39), Vector3(0.0, -ang, 0.0), F26Materials.brass_valve_and_depth_plate(), false)

	# 池沿卡拉拉大理石跳墩（L=80，Z=14/20/26 引导伸缩木桥对接位）
	for pz: float in [14.0, 20.0, 26.0]:
		for px: float in [5.95, 22.05]:
			_add_box(group, "MarbleJumpBlock_X%d_Z%d" % [int(px), int(pz)], Vector3(0.68, 0.26, 0.92), Vector3(px, E1_Y + 0.13, pz), Vector3.ZERO, F26Materials.carrara_marble_coping(), false)

# ── 6. MultiMeshInstance3D 统一提交（全部强制 CAST_SHADOW_OFF，总实例 >= 960） ─────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var baluster_mesh := CylinderMesh.new()
	baluster_mesh.top_radius = 0.036
	baluster_mesh.bottom_radius = 0.046
	baluster_mesh.height = 1.08
	baluster_mesh.radial_segments = 8
	_spawn_mm(parent, "BronzeBalusters_MultiMesh", baluster_mesh, F26Materials.dark_bronze_railing(), _baluster_transforms)

	var grate_mesh := BoxMesh.new()
	grate_mesh.size = Vector3(0.42, 0.020, 0.09)
	_spawn_mm(parent, "DrainGrateBars_MultiMesh", grate_mesh, F26Materials.dark_bronze_railing(), _grate_bar_transforms)

	var strut_mesh := BoxMesh.new()
	strut_mesh.size = Vector3(0.09, 1.95, 0.09)
	_spawn_mm(parent, "BarrelTrussWebStruts_MultiMesh", strut_mesh, F26Materials.dark_bronze_railing(), _truss_strut_transforms)

	var rib_mesh := BoxMesh.new()
	rib_mesh.size = Vector3(0.28, 0.22, 0.42)
	_spawn_mm(parent, "ArcadeBrickRibs_MultiMesh", rib_mesh, F26Materials.cream_glazed_tile(), _arch_rib_transforms)

	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.032
	stem_mesh.bottom_radius = 0.042
	stem_mesh.height = 0.68
	stem_mesh.radial_segments = 8
	_spawn_mm(parent, "CloisterLampStems_MultiMesh", stem_mesh, F26Materials.dark_bronze_railing(), _lamp_stem_transforms)

	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.21
	globe_mesh.height = 0.42
	globe_mesh.radial_segments = 10
	globe_mesh.rings = 6
	_spawn_mm(parent, "CloisterLampGlobes_MultiMesh", globe_mesh, F26Materials.cloister_gas_globe_glow(), _lamp_globe_transforms)

	var mosaic_mesh := BoxMesh.new()
	mosaic_mesh.size = Vector3(0.04, 0.24, 0.40)
	_spawn_mm(parent, "MosaicWaterlineTiles_MultiMesh", mosaic_mesh, F26Materials.mosaic_waterline_blue(), _mosaic_tile_transforms)

	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(0.44, 0.22, 0.04)
	_spawn_mm(parent, "PorcelainDepthPlates_MultiMesh", plate_mesh, F26Materials.carrara_marble_coping(), _depth_plate_transforms)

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
