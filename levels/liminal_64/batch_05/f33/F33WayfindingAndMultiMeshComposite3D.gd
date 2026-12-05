@tool
class_name F33WayfindingAndMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F33 · 玛丽金街被埋地下旧街 (S07-02，20×36×16m，Batch 05 首个结构)
## 严格统一坐标系：X in [0..20m]、Y in [-12..+4m]、Z in [0..36m]，
## 严格贴合东西两侧排屋立面（X=8.0/12.0）与中央陡巷（X in [8..12]），零悬空杂件。
## 总 MultiMeshInstance3D 实例数 = 1020（严格 >= 900 且 <= 1200），全部设 F33Mats material_override 并关闭阴影，零黄漆：
## 1. 22mm 45° 倒角磨白砂岩窗台 (160) 与石阶缘压顶 (144) = 304 实例
## 2. 面向暗街假外窗窗框 (120) + 朽窗板 (120) + 焦油黑木撑 (88) = 328 实例
## 3. 白瓷旧门牌年份与洪水刻度牌 (120) + 黄铜门环/壁阀 (80) = 200 实例
## 4. 铸铁扶手立柱 (108，跃点留 1.1m 缺口) + 石墙煤气壁灯铁架 (40) + 2300K 暖光灯罩 (40) = 188 实例

const F33Mats = preload("res://levels/liminal_64/batch_05/f33/F33Materials.gd")

@export_enum("A_Canonical", "B_FloodedCloseW2", "C_CollapsedShoring") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const SITE_W := 20.0
const SITE_L := 36.0
const WEST_WALL_X := 8.0
const EAST_WALL_X := 12.0

var _sill_and_step_transforms: Array[Transform3D] = []
var _window_frame_transforms: Array[Transform3D] = []
var _shutter_transforms: Array[Transform3D] = []
var _timber_brace_transforms: Array[Transform3D] = []
var _porcelain_plaque_transforms: Array[Transform3D] = []
var _brass_ring_transforms: Array[Transform3D] = []
var _handrail_post_transforms: Array[Transform3D] = []
var _sconce_bracket_transforms: Array[Transform3D] = []
var _sconce_globe_transforms: Array[Transform3D] = []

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

func _close_y(z: float) -> float:
	# 中央陡巷沿 Z 从北 Z=2 (y=-4.0m) 陡降至南 Z=34 (y=-10.0m)
	var t: float = clampf((z - 2.0) / 32.0, 0.0, 1.0)
	return lerpf(-4.0, -10.0, t)

func rebuild() -> void:
	_clear_generated()
	_sill_and_step_transforms.clear()
	_window_frame_transforms.clear()
	_shutter_transforms.clear()
	_timber_brace_transforms.clear()
	_porcelain_plaque_transforms.clear()
	_brass_ring_transforms.clear()
	_handrail_post_transforms.clear()
	_sconce_bracket_transforms.clear()
	_sconce_globe_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF33WayfindingAndMultiMesh"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_sandstone_sills_and_steps()
	_collect_windows_shutters_and_braces()
	_collect_porcelain_plaques_and_brass_rings()
	_collect_handrails_and_wall_sconces()

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF33WayfindingAndMultiMesh":
			remove_child(child)
			child.queue_free()

# ── 1. 22mm 45° 倒角磨白砂岩窗台 (160) 与石阶缘压顶 (144) = 304 实例 ──────────────────────────

func _collect_sandstone_sills_and_steps() -> void:
	var bevel_x := Basis(Vector3.FORWARD, PI * 0.25)
	var bevel_z := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.FORWARD, PI * 0.25)

	# A. 中央陡巷石阶缘压顶（48 级 × 每级 3 块 = 144 块，精确贴合 _close_y(z)）
	for i in range(48):
		var pz: float = lerpf(2.2, 33.8, float(i) / 47.0)
		var sy: float = _close_y(pz) + 0.015
		for sx: float in [8.75, 10.0, 11.25]:
			_sill_and_step_transforms.append(Transform3D(bevel_z, Vector3(sx, sy, pz)))

	# B. 东西排屋假外窗窗台（10 间 × 2 墙 × 3 层 × 2 块 = 120 块，紧贴 X=8.04 / 11.96）
	var story_offsets: Array[float] = [2.2, 5.2, 8.2]
	for bay_i in range(10):
		var bz: float = lerpf(3.2, 32.8, float(bay_i) / 9.0)
		var base_y: float = _close_y(bz)
		for dy: float in story_offsets:
			var wy: float = minf(base_y + dy, 3.2)
			for dz: float in [-0.36, 0.36]:
				_sill_and_step_transforms.append(Transform3D(bevel_x, Vector3(WEST_WALL_X + 0.06, wy, bz + dz)))
				_sill_and_step_transforms.append(Transform3D(bevel_x, Vector3(EAST_WALL_X - 0.06, wy, bz + dz)))

	# C. 东西排屋腰线栈道挑檐压顶（20 × 2 = 40 块）
	for i in range(20):
		var pz: float = lerpf(2.5, 33.5, float(i) / 19.0)
		var ly: float = minf(_close_y(pz) + 4.4, 2.8)
		_sill_and_step_transforms.append(Transform3D(bevel_x, Vector3(WEST_WALL_X + 0.08, ly, pz)))
		_sill_and_step_transforms.append(Transform3D(bevel_x, Vector3(EAST_WALL_X - 0.08, ly, pz)))

# ── 2. 面向暗街假外窗窗框 (120)、朽窗板 (120) 与焦油黑木撑 (88) = 328 实例 ───────────────────

func _collect_windows_shutters_and_braces() -> void:
	var story_offsets: Array[float] = [2.2, 5.2, 8.2]

	# 假外窗竖向窗框与左右朽窗板（10 间 × 2 墙 × 3 层 × 2 = 120 框 + 120 窗板）
	for bay_i in range(10):
		var bz: float = lerpf(3.2, 32.8, float(bay_i) / 9.0)
		var base_y: float = _close_y(bz)
		for s_idx in range(3):
			var wy: float = minf(base_y + story_offsets[s_idx] + 0.72, 3.35)
			for side_sign: float in [-1.0, 1.0]:
				var wx: float = (WEST_WALL_X + 0.05) if side_sign < 0.0 else (EAST_WALL_X - 0.05)
				for dz: float in [-0.52, 0.52]:
					_window_frame_transforms.append(Transform3D(Basis.IDENTITY, Vector3(wx, wy, bz + dz)))
					var ajar: float = (0.18 if ((bay_i + s_idx) % 3 == 0) else 0.04) * (-side_sign)
					var sb := Basis(Vector3.UP, ajar)
					var sx: float = wx + (-side_sign) * 0.06
					_shutter_transforms.append(Transform3D(sb, Vector3(sx, wy, bz + dz * 1.18)))

	# 跨 4m 窄巷的焦油黑木撑（11 排 × 2 层 × 4 根 = 88 根，两端实插 X=8.0 与 X=12.0 排屋石壁）
	for i in range(11):
		var pz: float = lerpf(3.0, 33.0, float(i) / 10.0)
		var base_y: float = _close_y(pz)
		for tier_dy: float in [3.8, 7.0]:
			var by: float = minf(base_y + tier_dy, 3.2)
			var skew: float = 0.12 if (variant_mode == 2 and i >= 4 and i <= 7) else 0.0
			# 水平跨巷主撑（2 根并列）
			var horiz_b := Basis(Vector3.FORWARD, PI * 0.5 + skew)
			_timber_brace_transforms.append(Transform3D(horiz_b, Vector3(10.0, by, pz - 0.18)))
			_timber_brace_transforms.append(Transform3D(horiz_b, Vector3(10.0, by, pz + 0.18)))
			# 东西斜撑肘木（两端支承于排屋石壁与主撑间）
			_timber_brace_transforms.append(Transform3D(Basis(Vector3.FORWARD, -0.78).scaled(Vector3(0.85, 0.52, 0.85)), Vector3(8.75, by - 0.55, pz)))
			_timber_brace_transforms.append(Transform3D(Basis(Vector3.FORWARD, 0.78).scaled(Vector3(0.85, 0.52, 0.85)), Vector3(11.25, by - 0.55, pz)))

# ── 3. 白瓷旧门牌年份与洪水刻度牌 (120) + 黄铜门环/壁阀 (80) = 200 实例 ──────────────────────

func _collect_porcelain_plaques_and_brass_rings() -> void:
	var story_offsets: Array[float] = [2.2, 5.2, 8.2]

	# 白瓷旧门牌年份（10 间 × 2 墙 × 3 层 = 60）+ 底层洪水刻度牌（10 间 × 2 墙 × 3 刻度 = 60）= 120 块
	for bay_i in range(10):
		var bz: float = lerpf(3.2, 32.8, float(bay_i) / 9.0)
		var base_y: float = _close_y(bz)
		for dy: float in story_offsets:
			var py: float = minf(base_y + dy + 1.55, 3.5)
			_porcelain_plaque_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(WEST_WALL_X + 0.03, py, bz)))
			_porcelain_plaque_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(EAST_WALL_X - 0.03, py, bz)))

		for fi in range(3):
			var fy: float = base_y + 0.55 + float(fi) * 0.65
			_porcelain_plaque_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(WEST_WALL_X + 0.03, fy, bz + 1.15)))
			_porcelain_plaque_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(EAST_WALL_X - 0.03, fy, bz + 1.15)))

	# 黄铜门环与壁灯阀（10 间 × 2 墙 × 4 件 = 80 件，紧贴石壁门扇）
	for bay_i in range(10):
		var bz: float = lerpf(3.2, 32.8, float(bay_i) / 9.0)
		var base_y: float = _close_y(bz)
		var rot := Basis(Vector3.FORWARD, PI * 0.5)
		for dz: float in [-0.85, -0.25, 0.25, 0.85]:
			var ry: float = base_y + (1.25 if absf(dz) < 0.5 else 1.65)
			_brass_ring_transforms.append(Transform3D(rot, Vector3(WEST_WALL_X + 0.06, ry, bz + dz)))
			_brass_ring_transforms.append(Transform3D(rot, Vector3(EAST_WALL_X - 0.06, ry, bz + dz)))

# ── 4. 铸铁扶手立柱 (108，跃点留 1.1m 缺口) + 石墙煤气壁灯架/罩 (40+40) = 188 实例 ────────────

func _collect_handrails_and_wall_sconces() -> void:
	# 铸铁扶手立柱沿 X=8.32 / 11.68 分布，在 Z=6, 12, 18, 24, 30 门洞跃点严格留 1.1m 缺口（64 步进跳过 10 -> 54 × 2 = 108 根）
	var steps := 64
	for i in range(steps):
		var pz: float = lerpf(2.2, 33.8, float(i) / float(steps - 1))
		var in_gap := false
		for gz: float in [6.0, 12.0, 18.0, 24.0, 30.0]:
			if absf(pz - gz) < 0.55:
				in_gap = true
				break
		if in_gap:
			continue
		var sy: float = _close_y(pz) + 0.52
		_handrail_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(WEST_WALL_X + 0.32, sy, pz)))
		_handrail_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(EAST_WALL_X - 0.32, sy, pz)))

	# 石墙煤气壁灯铁架与 2300K 暖光灯罩：10 排 × 2 墙 × 2 层 = 40 架 + 40 罩
	for bay_i in range(10):
		var bz: float = lerpf(3.2, 32.8, float(bay_i) / 9.0)
		var base_y: float = _close_y(bz)
		for dy: float in [2.65, 5.85]:
			var ly: float = minf(base_y + dy, 3.1)
			_sconce_bracket_transforms.append(Transform3D(Basis.IDENTITY, Vector3(WEST_WALL_X + 0.14, ly, bz + 1.45)))
			_sconce_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(WEST_WALL_X + 0.24, ly + 0.16, bz + 1.45)))
			_sconce_bracket_transforms.append(Transform3D(Basis.IDENTITY, Vector3(EAST_WALL_X - 0.14, ly, bz + 1.45)))
			_sconce_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(EAST_WALL_X - 0.24, ly + 0.16, bz + 1.45)))

# ── 5. MultiMeshInstance3D 统一提交（全部设 material_override、关闭阴影，总实例 = 1020） ─────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var sill_mesh := BoxMesh.new()
	sill_mesh.size = Vector3(0.20, 0.20, 0.68)
	_spawn_mm(parent, "SandstoneSillsAndStepCoping_MultiMesh", sill_mesh, F33Mats.pale_sandstone_windowsill(), _sill_and_step_transforms)

	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(0.10, 1.44, 0.12)
	_spawn_mm(parent, "FalseWindowFrames_MultiMesh", frame_mesh, F33Mats.aged_oak_tenement_floor(), _window_frame_transforms)

	var shutter_mesh := BoxMesh.new()
	shutter_mesh.size = Vector3(0.06, 1.38, 0.44)
	_spawn_mm(parent, "RottedWindowShutters_MultiMesh", shutter_mesh, F33Mats.tar_black_timber_brace(), _shutter_transforms)

	var brace_mesh := BoxMesh.new()
	brace_mesh.size = Vector3(0.22, 4.04, 0.22)
	_spawn_mm(parent, "TarTimberCrossBraces_MultiMesh", brace_mesh, F33Mats.tar_black_timber_brace(), _timber_brace_transforms)

	var plaque_mesh := BoxMesh.new()
	plaque_mesh.size = Vector3(0.42, 0.26, 0.04)
	_spawn_mm(parent, "PorcelainHouseNumbers_MultiMesh", plaque_mesh, F33Mats.white_porcelain_house_number(), _porcelain_plaque_transforms)

	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 0.085
	ring_mesh.bottom_radius = 0.085
	ring_mesh.height = 0.045
	ring_mesh.radial_segments = 10
	_spawn_mm(parent, "BrassDoorKnockersAndValves_MultiMesh", ring_mesh, F33Mats.brass_wall_lamp_valve(), _brass_ring_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.036
	post_mesh.bottom_radius = 0.046
	post_mesh.height = 1.04
	post_mesh.radial_segments = 8
	_spawn_mm(parent, "CastIronHandrailPosts_MultiMesh", post_mesh, F33Mats.tar_black_timber_brace(), _handrail_post_transforms)

	var bracket_mesh := BoxMesh.new()
	bracket_mesh.size = Vector3(0.24, 0.14, 0.10)
	_spawn_mm(parent, "WallGasSconceBrackets_MultiMesh", bracket_mesh, F33Mats.brass_wall_lamp_valve(), _sconce_bracket_transforms)

	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.14
	globe_mesh.height = 0.30
	globe_mesh.radial_segments = 8
	globe_mesh.rings = 6
	_spawn_mm(parent, "WallGasSconceGlobes_MultiMesh", globe_mesh, F33Mats.warm_gas_sconce_glass(), _sconce_globe_transforms)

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
