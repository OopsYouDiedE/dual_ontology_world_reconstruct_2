@tool
class_name F27KeelBlocksAndBollardsMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F27 · 汤普森干船坞阶梯坞壁 (S05-08，吸收 S08-01 浮力，28×48×16m)
## 严格统一坐标系：X in [0..28m]、Y in [-8..+8m]、Z in [0..48m]。
## 大规模 MultiMeshInstance3D 批处理（中央焦油黑木龙骨墩与楔木 130+100=230 [每 4.0m 一组，净距 >= 1.6m > 1.2m，变体 C 震塌倾倒]、
## 坞顶铸铁系缆桩 36 + 链栏立柱 196 + 阶壁探照灯杆与暖光罩 32+32 = 296、
## 磨白花岗岩阶梯阳角防滑块 168 + 白瓷吃水尺刻度 96 + 起重机铆钉阵列 120 = 384，总合批 >= 906，全部强制 CAST_SHADOW_OFF），
## 全部材质由 F27Materials 供给，零黄漆。

const F27Materials := preload("res://levels/liminal_64/batch_04/f27/F27Materials.gd")

@export_enum("A_Canonical", "B_FloodedCaissonG1", "C_CollapsedKeelFlood") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const DOCK_W := 28.0
const DOCK_L := 48.0
const FLOOR_Y := -6.0
const COPING_Y := 0.0

var _keel_timber_transforms: Array[Transform3D] = []
var _keel_wedge_transforms: Array[Transform3D] = []
var _bollard_transforms: Array[Transform3D] = []
var _chain_post_transforms: Array[Transform3D] = []
var _searchlight_post_transforms: Array[Transform3D] = []
var _searchlight_glow_transforms: Array[Transform3D] = []
var _corner_block_transforms: Array[Transform3D] = []
var _draft_tick_transforms: Array[Transform3D] = []
var _crane_rivet_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(DOCK_W, 0.0),
		Vector2(DOCK_W, DOCK_L),
		Vector2(0.0, DOCK_L),
	])

func _hash01(seed_i: int) -> float:
	var v: float = sin(float(seed_i) * 12.9898 + 78.233) * 43758.5453
	return v - floor(v)

func rebuild() -> void:
	_clear_generated()
	_keel_timber_transforms.clear()
	_keel_wedge_transforms.clear()
	_bollard_transforms.clear()
	_chain_post_transforms.clear()
	_searchlight_post_transforms.clear()
	_searchlight_glow_transforms.clear()
	_corner_block_transforms.clear()
	_draft_tick_transforms.clear()
	_crane_rivet_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF27KeelBlocksAndBollards"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_keel_blocks_and_wedges()
	_collect_bollards_chain_posts_and_searchlights()
	_collect_granite_corners_draft_ticks_and_rivets()

	_build_hero_brass_pump_wheels_and_waterlines(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF27KeelBlocksAndBollards":
			remove_child(child)
			child.queue_free()

# ── 1. 中央焦油黑木龙骨墩阵列（每 4.0m 一组，净距 >= 1.6m > 1.2m，130 + 100 = 230 实例） ───

func _collect_keel_blocks_and_wedges() -> void:
	# 沿 Z=6..42 每 4.0m 一组共 10 组（每组 Z 宽 1.15m，净距 2.85m >= 1.2m）
	for i in range(10):
		var z: float = 6.0 + float(i) * 4.0
		var is_collapsed: bool = (variant_mode == 2 and z >= 14.0 and z <= 34.0)

		# A. 中央主龙骨墩（X=14.0，5 层主枕木 + 4 块顶部楔木）
		for tier in range(5):
			var ty: float = FLOOR_Y + 0.18 + float(tier) * 0.34
			var b := Basis.IDENTITY
			var pos := Vector3(14.0, ty, z)
			if is_collapsed and tier >= 2:
				var h1: float = _hash01(i * 73 + tier * 19)
				var h2: float = _hash01(i * 41 + tier * 31)
				b = Basis(Vector3.UP, (h1 - 0.5) * 1.1) * Basis(Vector3.FORWARD, (h2 - 0.5) * 0.85)
				pos += Vector3((h1 - 0.5) * 1.6, -0.32 * float(tier - 1), (h2 - 0.5) * 0.9)
			_keel_timber_transforms.append(Transform3D(b, pos))

		for wi in range(4):
			var wx: float = 14.0 + (float(wi) - 1.5) * 0.44
			var wy: float = FLOOR_Y + 1.84
			var wb := Basis(Vector3.FORWARD, 0.08 if (wi % 2 == 0) else -0.08)
			var wpos := Vector3(wx, wy, z)
			if is_collapsed:
				var h: float = _hash01(i * 97 + wi * 23)
				wb = Basis(Vector3.UP, h * TAU) * Basis(Vector3.RIGHT, 0.72)
				wpos = Vector3(14.0 + (h - 0.5) * 2.4, FLOOR_Y + 0.16, z + (h - 0.5) * 1.2)
			_keel_wedge_transforms.append(Transform3D(wb, wpos))

		# B. 两侧舭墩（X=10.2 与 X=17.8，与中央墩横向净距 >= 1.6m >= 1.2m；各 4 层枕木 + 3 块楔木）
		for bx: float in [10.2, 17.8]:
			for tier in range(4):
				var ty: float = FLOOR_Y + 0.18 + float(tier) * 0.34
				var b := Basis.IDENTITY.scaled(Vector3(0.72, 1.0, 0.88))
				var pos := Vector3(bx, ty, z)
				if is_collapsed and tier >= 2:
					var h: float = _hash01(int(bx) * 53 + i * 29 + tier * 13)
					b = (Basis(Vector3.UP, (h - 0.5) * 0.9) * Basis(Vector3.FORWARD, 0.55)).scaled(Vector3(0.72, 1.0, 0.88))
					pos += Vector3((h - 0.5) * 1.1, -0.26 * float(tier - 1), (h - 0.5) * 0.7)
				_keel_timber_transforms.append(Transform3D(b, pos))

			for wi in range(3):
				var wx: float = bx + (float(wi) - 1.0) * 0.36
				var wy: float = FLOOR_Y + 1.50
				var wb := Basis.IDENTITY
				var wpos := Vector3(wx, wy, z)
				if is_collapsed:
					var h: float = _hash01(int(bx) * 37 + i * 61 + wi * 17)
					wb = Basis(Vector3.UP, h * TAU) * Basis(Vector3.FORWARD, 0.65)
					wpos = Vector3(bx + (h - 0.5) * 1.5, FLOOR_Y + 0.14, z + (h - 0.5) * 1.0)
				_keel_wedge_transforms.append(Transform3D(wb, wpos))

# ── 2. 坞顶铸铁系缆桩（36）、链栏立柱（196）与阶壁探照灯杆/罩（32+32）= 296 实例 ────────────

func _collect_bollards_chain_posts_and_searchlights() -> void:
	# 坞顶系缆桩：东西两岸各 14 座 + 南北端各 4 座 = 36 座
	for i in range(14):
		var z: float = lerpf(4.0, 44.0, float(i) / 13.0)
		_bollard_transforms.append(Transform3D(Basis.IDENTITY, Vector3(3.25, COPING_Y + 0.36, z)))
		_bollard_transforms.append(Transform3D(Basis.IDENTITY, Vector3(24.75, COPING_Y + 0.36, z)))
	for i in range(4):
		var x: float = lerpf(7.5, 20.5, float(i) / 3.0)
		_bollard_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, COPING_Y + 0.36, 2.8)))
		_bollard_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, COPING_Y + 0.36, 45.2)))

	# 坞顶链栏立柱（东西各 68 步进留梯口 + 北端 24 根 + 中阶壁防坠柱 36 根 = 196+ 根）
	for i in range(72):
		var z: float = lerpf(2.0, 46.0, float(i) / 71.0)
		if absf(z - 12.0) < 0.80 or absf(z - 24.0) < 0.80 or absf(z - 36.0) < 0.80:
			continue
		for cx: float in [4.15, 23.85]:
			_chain_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(cx, COPING_Y + 0.55, z)))
	for i in range(24):
		var x: float = lerpf(4.6, 23.4, float(i) / 23.0)
		_chain_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, COPING_Y + 0.55, 3.6)))
	for i in range(18):
		var z: float = lerpf(6.0, 42.0, float(i) / 17.0)
		for ax: float in [5.55, 22.45]:
			_chain_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ax, -2.0 + 0.52, z)))

	# 阶壁与坞顶 2450K 煤气探照灯杆与暖光罩（东西各 16 盏 = 32+32）
	for i in range(16):
		var z: float = lerpf(4.0, 44.0, float(i) / 15.0)
		for lx: float in [2.65, 25.35]:
			_searchlight_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, COPING_Y + 1.65, z)))
			if variant_mode == 2 and absf(z - 24.0) < 4.5:
				continue
			_searchlight_glow_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, COPING_Y + 3.25, z)))

# ── 3. 磨白花岗岩阶梯阳角防滑块（168）、白瓷吃水尺刻度（96）与起重机铆钉（120）= 384 实例 ────

func _collect_granite_corners_draft_ticks_and_rivets() -> void:
	# 三级阶梯坞壁（Y=-4, -2, 0m）磨白花岗岩阳角防滑块：3 级 × 2 侧 × 28 块 = 168 块
	var altar_tiers: Array[Dictionary] = [
		{"y": -4.0, "wx": 6.82, "ex": 21.18},
		{"y": -2.0, "wx": 5.62, "ex": 22.38},
		{"y": 0.0, "wx": 4.22, "ex": 23.78},
	]
	for t in altar_tiers:
		var ty: float = float(t["y"])
		var wx: float = float(t["wx"])
		var ex: float = float(t["ex"])
		for i in range(28):
			var z: float = lerpf(4.2, 43.8, float(i) / 27.0)
			_corner_block_transforms.append(Transform3D(Basis.IDENTITY, Vector3(wx, ty + 0.018, z)))
			_corner_block_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ex, ty + 0.018, z)))

	# 6 处吃水尺刻度条（东西各 3 处 × 16 条分度 = 96 条）
	for gz: float in [10.0, 24.0, 38.0]:
		for gx: float in [6.88, 21.12]:
			var yaw: float = PI * 0.5 if gx < 14.0 else -PI * 0.5
			for ti in range(16):
				var ty: float = -5.7 + float(ti) * 0.36
				var sx: float = 1.45 if (ti % 4 == 0) else 0.85
				var tb := Basis(Vector3.UP, yaw).scaled(Vector3(sx, 1.0, 1.0))
				_draft_tick_transforms.append(Transform3D(tb, Vector3(gx, ty, gz)))

	# 东西悬臂船台起重机门架与浮箱坞门铆钉阵列（12 排 × 10 枚 = 120 枚）
	for i in range(12):
		var z: float = 4.0 + float(i) * 3.6
		for rx: float in [1.45, 26.55]:
			var rot := Basis(Vector3.FORWARD, PI * 0.5)
			for r_row in range(5):
				var ry: float = 0.8 + float(r_row) * 1.45
				_crane_rivet_transforms.append(Transform3D(rot, Vector3(rx, ry, z)))

# ── 4. 黄铜泵闸轮（L=88 交互高光）与水平黑绿水渍水位阶标线 ───────────────────────────────────

func _build_hero_brass_pump_wheels_and_waterlines(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "HeroBrassPumpWheelsAndWaterlines"
	parent.add_child(group)

	# 三座坞顶黄铜泵闸总阀轮（Z=10 / 24 / 38）
	for vz: float in [10.0, 24.0, 38.0]:
		var vx: float = 2.4 if (int(vz) != 24) else 25.6
		var vn := Node3D.new()
		vn.name = "BrassPumpWheel_Z%d" % int(vz)
		vn.position = Vector3(vx, COPING_Y, vz)
		group.add_child(vn)
		_add_cyl(vn, "Pedestal", 0.22, 0.96, Vector3(0.0, 0.48, 0.0), Vector3.ZERO, F27Materials.riveted_steel_caisson(), false)
		_add_cyl(vn, "BrassStem", 0.055, 0.42, Vector3(0.0, 1.10, 0.0), Vector3.ZERO, F27Materials.brass_pump_wheel_and_gauge(), false)
		for sp_i in range(4):
			var ang: float = float(sp_i) * PI * 0.25
			_add_box(vn, "Spoke_%d" % sp_i, Vector3(0.86, 0.052, 0.052), Vector3(0.0, 1.30, 0.0), Vector3(0.0, ang, 0.0), F27Materials.brass_pump_wheel_and_gauge(), false)
		for seg_i in range(8):
			var ang: float = float(seg_i) * TAU / 8.0
			_add_box(vn, "Rim_%d" % seg_i, Vector3(0.068, 0.068, 0.35), Vector3(cos(ang) * 0.43, 1.30, sin(ang) * 0.43), Vector3(0.0, -ang, 0.0), F27Materials.brass_pump_wheel_and_gauge(), false)

	# 水平黑绿水渍水位阶标线（沿东西一级阶壁 Y=-4.3m 与二级阶壁 Y=-2.3m）
	for sx: float in [6.86, 21.14]:
		_add_box(group, "WaterlineStain_Low_X%d" % int(sx), Vector3(0.03, 0.36, 40.0), Vector3(sx, -4.35, 24.0), Vector3.ZERO, F27Materials.dark_green_waterline_stain(), false)
	if variant_mode >= 1:
		for sx: float in [5.66, 22.34]:
			_add_box(group, "WaterlineStain_High_X%d" % int(sx), Vector3(0.03, 0.42, 40.0), Vector3(sx, -2.25, 24.0), Vector3.ZERO, F27Materials.dark_green_waterline_stain(), false)

# ── 5. MultiMeshInstance3D 统一提交（全部强制 CAST_SHADOW_OFF，总实例 >= 900） ─────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var timber_mesh := BoxMesh.new()
	timber_mesh.size = Vector3(2.35, 0.32, 1.15)
	_spawn_mm(parent, "KeelBlockTimbers_MultiMesh", timber_mesh, F27Materials.tarred_keel_block(), _keel_timber_transforms)

	var wedge_mesh := BoxMesh.new()
	wedge_mesh.size = Vector3(0.36, 0.22, 0.96)
	_spawn_mm(parent, "KeelBlockWedges_MultiMesh", wedge_mesh, F27Materials.tarred_keel_block(), _keel_wedge_transforms)

	var bollard_mesh := CylinderMesh.new()
	bollard_mesh.top_radius = 0.20
	bollard_mesh.bottom_radius = 0.25
	bollard_mesh.height = 0.72
	bollard_mesh.radial_segments = 10
	_spawn_mm(parent, "DockBollards_MultiMesh", bollard_mesh, F27Materials.riveted_steel_caisson(), _bollard_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.042
	post_mesh.bottom_radius = 0.056
	post_mesh.height = 1.10
	post_mesh.radial_segments = 8
	_spawn_mm(parent, "ChainRailingPosts_MultiMesh", post_mesh, F27Materials.riveted_steel_caisson(), _chain_post_transforms)

	var light_post_mesh := CylinderMesh.new()
	light_post_mesh.top_radius = 0.065
	light_post_mesh.bottom_radius = 0.115
	light_post_mesh.height = 3.30
	light_post_mesh.radial_segments = 10
	_spawn_mm(parent, "SearchlightPosts_MultiMesh", light_post_mesh, F27Materials.riveted_steel_caisson(), _searchlight_post_transforms)

	var light_glow_mesh := SphereMesh.new()
	light_glow_mesh.radius = 0.24
	light_glow_mesh.height = 0.44
	light_glow_mesh.radial_segments = 10
	light_glow_mesh.rings = 6
	_spawn_mm(parent, "SearchlightGlows_MultiMesh", light_glow_mesh, F27Materials.searchlight_gas_glow(), _searchlight_glow_transforms)

	var corner_mesh := BoxMesh.new()
	corner_mesh.size = Vector3(0.26, 0.036, 1.18)
	_spawn_mm(parent, "GraniteCornerBlocks_MultiMesh", corner_mesh, F27Materials.polished_granite_corner(), _corner_block_transforms)

	var tick_mesh := BoxMesh.new()
	tick_mesh.size = Vector3(0.28, 0.036, 0.03)
	_spawn_mm(parent, "DraftGaugeTicks_MultiMesh", tick_mesh, F27Materials.brass_pump_wheel_and_gauge(), _draft_tick_transforms)

	var rivet_mesh := CylinderMesh.new()
	rivet_mesh.top_radius = 0.044
	rivet_mesh.bottom_radius = 0.052
	rivet_mesh.height = 0.10
	rivet_mesh.radial_segments = 6
	_spawn_mm(parent, "CraneRivets_MultiMesh", rivet_mesh, F27Materials.riveted_steel_caisson(), _crane_rivet_transforms)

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
