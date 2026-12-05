@tool
class_name F25MarineLifeAndIronworkMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F25 · 地下玻璃水族馆 (S02-09，吸收 S08-01 割边，24×36×16m)
## 严格统一坐标系：X in [0..24m]、Y in [-8..+8m]、Z in [0..36m]。
## 大规模 MultiMeshInstance3D 批处理（双侧深水巨缸水草 208 + 珊瑚石簇 112 + 游鱼剪影 128 = 448
## [变体 C 东侧 4 号缸排空后水草倒伏、鱼群清空]、铸铁承压窗框铜栓铆钉 176 + E1/E2 铜栏立柱 148 = 324、
## 暗廊煤气壁灯架与暖光灯罩 36+36 + 铜质水尺刻度条 128 = 200，总合批 >= 950，全部强制 CAST_SHADOW_OFF），
## 全部材质由 F25Materials 供给，零黄漆。

const F25Materials := preload("res://levels/liminal_64/batch_04/f25/F25Materials.gd")

@export_enum("A_Canonical", "B_FullFloodOpticW3", "C_DrainedShatteredTank") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const HALL_W := 24.0
const HALL_L := 36.0
const E1_Y := 0.0
const E2_Y := 4.2
const TANK_BED_Y := -3.6

var _kelp_transforms: Array[Transform3D] = []
var _coral_transforms: Array[Transform3D] = []
var _fish_transforms: Array[Transform3D] = []
var _bolt_transforms: Array[Transform3D] = []
var _baluster_transforms: Array[Transform3D] = []
var _sconce_bracket_transforms: Array[Transform3D] = []
var _sconce_globe_transforms: Array[Transform3D] = []
var _gauge_tick_transforms: Array[Transform3D] = []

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
	_kelp_transforms.clear()
	_coral_transforms.clear()
	_fish_transforms.clear()
	_bolt_transforms.clear()
	_baluster_transforms.clear()
	_sconce_bracket_transforms.clear()
	_sconce_globe_transforms.clear()
	_gauge_tick_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF25MarineAndIronwork"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_tank_marine_life()
	_collect_window_bolts_and_gallery_balusters()
	_collect_sconces_and_copper_gauge_ticks()

	_build_hero_pump_valves_and_coping(root)
	if variant_mode == 2:
		_build_variant_c_salt_frost_puddles(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF25MarineAndIronwork":
			remove_child(child)
			child.queue_free()

# ── 1. 双侧深水巨缸水草（208）、珊瑚石簇（112）与游鱼剪影（128）= 448 实例 ─────────────────

func _collect_tank_marine_life() -> void:
	# 西缸 X in [2..6]、东缸 X in [18..22]，Z in [2..34]；东侧 4 号缸定义为 Z in [26..34]
	for side_idx in range(2):
		var is_east: bool = (side_idx == 1)
		var x_min: float = 18.3 if is_east else 2.3
		var x_max: float = 21.7 if is_east else 5.7

		# 水草丛：每侧 104 株 = 208 株
		for i in range(104):
			var h1: float = _hash01(side_idx * 1000 + i * 19 + 5)
			var h2: float = _hash01(side_idx * 1000 + i * 37 + 13)
			var h3: float = _hash01(side_idx * 1000 + i * 53 + 29)
			var kx: float = lerpf(x_min, x_max, h1)
			var kz: float = lerpf(2.3, 33.7, (float(i) + h2 * 0.5) / 104.0)
			var is_drained_tank4: bool = (variant_mode == 2 and is_east and kz >= 26.0)
			var sc_y: float = lerpf(0.65, 1.55, h3)
			var sc_xz: float = lerpf(0.75, 1.30, h1)
			if is_drained_tank4:
				# 变体 C：东侧 4 号缸排空，水草全部倒伏贴地
				var flat_b := Basis(Vector3.UP, h2 * TAU) * Basis(Vector3.RIGHT, deg_to_rad(82.0))
				flat_b = flat_b.scaled(Vector3(sc_xz, sc_y, sc_xz))
				_kelp_transforms.append(Transform3D(flat_b, Vector3(kx, TANK_BED_Y + 0.16, kz)))
			else:
				var sway: float = (h2 - 0.5) * 0.24
				var kb := Basis(Vector3.UP, h1 * TAU) * Basis(Vector3.FORWARD, sway)
				kb = kb.scaled(Vector3(sc_xz, sc_y, sc_xz))
				_kelp_transforms.append(Transform3D(kb, Vector3(kx, TANK_BED_Y + 1.45 * sc_y, kz)))

		# 珊瑚石簇：每侧 56 簇 = 112 簇
		for i in range(56):
			var h1: float = _hash01(side_idx * 2000 + i * 23 + 7)
			var h2: float = _hash01(side_idx * 2000 + i * 41 + 17)
			var cx: float = lerpf(x_min, x_max, h1)
			var cz: float = lerpf(2.4, 33.6, (float(i) + h2 * 0.5) / 56.0)
			var sx: float = lerpf(0.65, 1.45, h1)
			var sy: float = lerpf(0.55, 1.25, h2)
			var sz: float = lerpf(0.65, 1.40, _hash01(i * 61 + side_idx))
			var cb := Basis(Vector3.UP, h2 * TAU).scaled(Vector3(sx, sy, sz))
			_coral_transforms.append(Transform3D(cb, Vector3(cx, TANK_BED_Y + 0.35 * sy, cz)))

		# 游鱼剪影：每侧 64 尾 = 128 尾（变体 C 东侧 4 号缸排空跳过，仍保留 112 尾）
		for i in range(64):
			var h1: float = _hash01(side_idx * 3000 + i * 29 + 11)
			var h2: float = _hash01(side_idx * 3000 + i * 47 + 3)
			var h3: float = _hash01(side_idx * 3000 + i * 71 + 19)
			var fz: float = lerpf(2.8, 33.2, (float(i) + h1 * 0.4) / 64.0)
			if variant_mode == 2 and is_east and fz >= 26.0:
				continue
			var fx: float = lerpf(x_min + 0.25, x_max - 0.25, h2)
			var fy: float = lerpf(-1.2, 4.4, h3)
			if variant_mode == 1:
				fy += 0.65 # 变体 B 满水 W3 鱼群上浮
			var swim_yaw: float = (0.0 if (i % 2 == 0) else PI) + (h1 - 0.5) * 0.28
			var sc: float = lerpf(0.65, 1.45, h2)
			var fb := Basis(Vector3.UP, swim_yaw).scaled(Vector3(sc, sc, sc * 1.35))
			_fish_transforms.append(Transform3D(fb, Vector3(fx, fy, fz)))

# ── 2. 铸铁承压窗框铜栓铆钉（176）与 E1/E2 铜栏立柱（148）= 324 实例 ────────────────────────

func _collect_window_bolts_and_gallery_balusters() -> void:
	# 东西各 4 个承压观景窗框（Z=2..10, 10..18, 18..26, 26..34），每框 22 枚铜栓铆钉 = 176 枚
	for bay_i in range(4):
		var z0: float = 2.2 + float(bay_i) * 8.0
		var z1: float = z0 + 7.6
		for wx: float in [6.42, 17.58]:
			var rot := Basis(Vector3.FORWARD, PI * 0.5)
			# 上下横框各 7 枚（14 枚）
			for bi in range(7):
				var bz: float = lerpf(z0, z1, float(bi) / 6.0)
				_bolt_transforms.append(Transform3D(rot, Vector3(wx, 0.36, bz)))
				_bolt_transforms.append(Transform3D(rot, Vector3(wx, 6.84, bz)))
			# 左右竖框各 4 枚（8 枚）
			for vi in range(4):
				var by: float = lerpf(1.4, 5.8, float(vi) / 3.0)
				_bolt_transforms.append(Transform3D(rot, Vector3(wx, by, z0)))
				_bolt_transforms.append(Transform3D(rot, Vector3(wx, by, z1)))

	# E1 下层观景廊铜栏立柱（X=7.25 / 16.75，Z=2..34，留观景/闸门开口）
	var e1_steps := 42
	for i in range(e1_steps):
		var z: float = lerpf(2.0, 34.0, float(i) / float(e1_steps - 1))
		if absf(z - 10.0) < 0.75 or absf(z - 18.0) < 0.75 or absf(z - 26.0) < 0.75:
			continue
		for bx: float in [7.25, 16.75]:
			_baluster_transforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, E1_Y + 0.54, z)))

	# E2 上层检修廊铜栏立柱（X=7.85 / 16.15，Z=2..34，留梯口）
	var e2_steps := 42
	for i in range(e2_steps):
		var z: float = lerpf(2.0, 34.0, float(i) / float(e2_steps - 1))
		if absf(z - 18.0) < 0.85:
			continue
		for bx: float in [7.85, 16.15]:
			_baluster_transforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, E2_Y + 0.54, z)))

# ── 3. 暗廊煤气壁灯架（36）、暖光灯罩（36）与铜质水尺刻度条（128）= 200 实例 ─────────────────

func _collect_sconces_and_copper_gauge_ticks() -> void:
	# 9 排窗间壁柱 × 2 侧 × 2 层（E1 2.8m / E2 6.2m）= 36 架 + 36 罩
	for i in range(9):
		var z: float = 2.0 + float(i) * 4.0
		for wx: float in [6.68, 17.32]:
			var in_dir: float = 1.0 if wx < 12.0 else -1.0
			for ly: float in [2.8, 6.2]:
				_sconce_bracket_transforms.append(Transform3D(Basis.IDENTITY, Vector3(wx + in_dir * 0.18, ly, z)))
				if variant_mode == 2 and wx > 12.0 and z >= 26.0:
					continue
				_sconce_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(wx + in_dir * 0.28, ly + 0.20, z)))

	# 8 处窗墩铜质水尺刻度条（每侧 4 处 × 16 条横向分度 = 128 条）
	for pier_i in range(4):
		var pz: float = 6.0 + float(pier_i) * 8.0
		for wx: float in [6.56, 17.44]:
			var yaw: float = PI * 0.5 if wx < 12.0 else -PI * 0.5
			for ti in range(16):
				var ty: float = 0.25 + float(ti) * 0.38
				var is_major: bool = (ti % 4 == 0)
				var sx: float = 1.45 if is_major else 0.85
				var tb := Basis(Vector3.UP, yaw).scaled(Vector3(sx, 1.0, 1.0))
				_gauge_tick_transforms.append(Transform3D(tb, Vector3(wx, ty, pz)))

# ── 4. 黄铜水泵阀轮、止水槛亮带与变体 C 溢流盐霜地洼 ───────────────────────────────────────

func _build_hero_pump_valves_and_coping(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "HeroBrassValvesAndMarbleCoping"
	parent.add_child(group)

	# 4 处黄铜水泵排空阀轮（L=86 交互高光）
	for vz: float in [10.0, 26.0]:
		for vx: float in [7.0, 17.0]:
			var vn := Node3D.new()
			vn.name = "BrassTankValve_X%d_Z%d" % [int(vx), int(vz)]
			vn.position = Vector3(vx, E1_Y, vz)
			group.add_child(vn)
			_add_cyl(vn, "ValvePedestal", 0.18, 0.92, Vector3(0.0, 0.46, 0.0), Vector3.ZERO, F25Materials.blackened_cast_iron(), false)
			_add_cyl(vn, "BrassStem", 0.05, 0.36, Vector3(0.0, 1.04, 0.0), Vector3.ZERO, F25Materials.brass_pump_valve(), false)
			for sp_i in range(4):
				var ang: float = float(sp_i) * PI * 0.25
				_add_box(vn, "Spoke_%d" % sp_i, Vector3(0.76, 0.048, 0.048), Vector3(0.0, 1.22, 0.0), Vector3(0.0, ang, 0.0), F25Materials.brass_pump_valve(), false)
			for seg_i in range(8):
				var ang: float = float(seg_i) * TAU / 8.0
				_add_box(vn, "Rim_%d" % seg_i, Vector3(0.062, 0.062, 0.31), Vector3(cos(ang) * 0.38, 1.22, sin(ang) * 0.38), Vector3(0.0, -ang, 0.0), F25Materials.brass_pump_valve(), false)

	# 沿主廊东西两侧铺设 22mm 磨白大理石台沿与割边止水槛（抬升 14mm 防 z-fighting）
	for cx: float in [6.85, 17.15]:
		_add_box(group, "MarbleCopingStrip_X%d" % int(cx), Vector3(0.32, 0.022, 33.6), Vector3(cx, E1_Y + 0.014, 18.0), Vector3.ZERO, F25Materials.pale_marble_coping(), false)

func _build_variant_c_salt_frost_puddles(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "VariantC_Tank4SaltFrostOverflow"
	parent.add_child(group)
	# 东侧 4 号缸（Z=26..34）破裂溢流后的湿咸白盐霜地洼
	_add_box(group, "SaltFrostPuddle_Main", Vector3(4.6, 0.018, 7.8), Vector3(14.8, E1_Y + 0.012, 30.0), Vector3.ZERO, F25Materials.salt_frost_puddle(), false)
	_add_box(group, "SaltFrostPuddle_Spill", Vector3(2.8, 0.016, 4.2), Vector3(12.2, E1_Y + 0.011, 29.4), Vector3(0.0, 0.22, 0.0), F25Materials.salt_frost_puddle(), false)

# ── 5. MultiMeshInstance3D 统一提交（全部强制 CAST_SHADOW_OFF，总实例 >= 950） ─────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var kelp_mesh := BoxMesh.new()
	kelp_mesh.size = Vector3(0.18, 2.90, 0.06)
	_spawn_mm(parent, "KelpFronds_MultiMesh", kelp_mesh, F25Materials.verdigris_copper_trim(), _kelp_transforms)

	var coral_mesh := BoxMesh.new()
	coral_mesh.size = Vector3(0.75, 0.65, 0.72)
	_spawn_mm(parent, "CoralRockClusters_MultiMesh", coral_mesh, F25Materials.wet_basalt_grotto(), _coral_transforms)

	var fish_mesh := BoxMesh.new()
	fish_mesh.size = Vector3(0.10, 0.22, 0.58)
	_spawn_mm(parent, "FishSilhouettes_MultiMesh", fish_mesh, F25Materials.blackened_cast_iron(), _fish_transforms)

	var bolt_mesh := CylinderMesh.new()
	bolt_mesh.top_radius = 0.042
	bolt_mesh.bottom_radius = 0.048
	bolt_mesh.height = 0.09
	bolt_mesh.radial_segments = 6
	_spawn_mm(parent, "WindowFrameBrassBolts_MultiMesh", bolt_mesh, F25Materials.brass_pump_valve(), _bolt_transforms)

	var baluster_mesh := CylinderMesh.new()
	baluster_mesh.top_radius = 0.036
	baluster_mesh.bottom_radius = 0.046
	baluster_mesh.height = 1.08
	baluster_mesh.radial_segments = 8
	_spawn_mm(parent, "GalleryBrassBalusters_MultiMesh", baluster_mesh, F25Materials.verdigris_copper_trim(), _baluster_transforms)

	var bracket_mesh := BoxMesh.new()
	bracket_mesh.size = Vector3(0.26, 0.14, 0.10)
	_spawn_mm(parent, "SconceBrackets_MultiMesh", bracket_mesh, F25Materials.blackened_cast_iron(), _sconce_bracket_transforms)

	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.16
	globe_mesh.height = 0.34
	globe_mesh.radial_segments = 8
	globe_mesh.rings = 6
	_spawn_mm(parent, "SconceGlobes_MultiMesh", globe_mesh, F25Materials.gallery_gas_sconce_glow(), _sconce_globe_transforms)

	var tick_mesh := BoxMesh.new()
	tick_mesh.size = Vector3(0.24, 0.035, 0.03)
	_spawn_mm(parent, "CopperGaugeTicks_MultiMesh", tick_mesh, F25Materials.brass_pump_valve(), _gauge_tick_transforms)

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
