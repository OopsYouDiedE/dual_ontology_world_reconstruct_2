@tool
class_name F31WayfindingAndMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F31 · 多层交错地下圣堂与重力井 (S04-07，24×24×24m)
## 严格统一坐标系：X in [0..24m]、Y in [-16..+8m]、Z in [0..24m]，中央重力井严格在 X in [8..16], Z in [8..16]。
## 所有实例严格贴合井沿、4×4m 柱网、石壁壁龛与实际楼板高度（Y = -16, -12, -8, -4, 0, +4, +8m），零悬空杂件。
## 总 MultiMeshInstance3D 实例数 = 1020（严格 >= 900 且 <= 1200），全部设 material_override 并关闭阴影，零黄漆：
## 1. 24mm 45° 倒角磨白石灰岩环井压顶与悬挑阶缘 = 336 实例（6 个楼层井沿 X=8.1/15.9, Z=8.1/15.9）
## 2. 罗马风柱头装饰块 (120) + 环廊壁龛无头石像 (104) = 224 实例
## 3. 4 根垂井粗铁链链节 (192) + 1.3m 跃点白环抓环 (76) = 268 实例
## 4. 石龛煤气烛灯铁架 (64) + 2200K 暖光烛罩 (64) + V0-V3 罗马数字白瓷刻度牌 (64) = 192 实例

const F31Mats = preload("res://levels/liminal_64/batch_04/f31/F31Materials.gd")

@export_enum("A_Canonical", "B_GravityShiftV2", "C_CollapsedBridgeAbyss") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const HALL_W := 24.0
const HALL_L := 24.0
const WELL_MIN := 8.1
const WELL_MAX := 15.9

var _well_coping_transforms: Array[Transform3D] = []
var _capital_transforms: Array[Transform3D] = []
var _statue_transforms: Array[Transform3D] = []
var _chain_link_transforms: Array[Transform3D] = []
var _grab_ring_transforms: Array[Transform3D] = []
var _candle_frame_transforms: Array[Transform3D] = []
var _candle_glass_transforms: Array[Transform3D] = []
var _porcelain_dial_transforms: Array[Transform3D] = []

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
	_well_coping_transforms.clear()
	_capital_transforms.clear()
	_statue_transforms.clear()
	_chain_link_transforms.clear()
	_grab_ring_transforms.clear()
	_candle_frame_transforms.clear()
	_candle_glass_transforms.clear()
	_porcelain_dial_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF31WayfindingAndMultiMesh"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_well_rim_coping()
	_collect_romanesque_capitals_and_statues()
	_collect_corner_chains_and_grab_rings()
	_collect_niche_candles_and_roman_dials()

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF31WayfindingAndMultiMesh":
			remove_child(child)
			child.queue_free()

# ── 1. 24mm 45° 倒角磨白石灰岩环井压顶与悬挑阶缘 = 336 实例 ──────────────────────────────────

func _collect_well_rim_coping() -> void:
	# 六个环井楼层高度 Y = -12, -8, -4, 0, +4, +8m，精确沿 X=8.1/15.9, Z=8.1/15.9 四边排布
	var levels: Array[float] = [-12.0, -8.0, -4.0, 0.0, 4.0, 8.0]
	var bevel_x := Basis(Vector3.FORWARD, PI * 0.25)
	var bevel_z := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.FORWARD, PI * 0.25)

	for ly: float in levels:
		for i in range(14):
			var t: float = float(i) / 13.0
			var pz: float = lerpf(WELL_MIN + 0.25, WELL_MAX - 0.25, t)
			var px: float = lerpf(WELL_MIN + 0.25, WELL_MAX - 0.25, t)
			# 西/东井沿（X=8.1 / 15.9）
			_well_coping_transforms.append(Transform3D(bevel_x, Vector3(WELL_MIN, ly + 0.015, pz)))
			_well_coping_transforms.append(Transform3D(bevel_x, Vector3(WELL_MAX, ly + 0.015, pz)))
			# 北/南井沿（Z=8.1 / 15.9）
			_well_coping_transforms.append(Transform3D(bevel_z, Vector3(px, ly + 0.015, WELL_MIN)))
			_well_coping_transforms.append(Transform3D(bevel_z, Vector3(px, ly + 0.015, WELL_MAX)))

# ── 2. 罗马风柱头装饰块 (120) 与环廊壁龛无头石像 (104) = 224 实例 ────────────────────────────

func _collect_romanesque_capitals_and_statues() -> void:
	# 外圈 4×4m 柱网（16 柱）+ 重力井四角柱墩（4 柱）= 20 根柱 × 6 层（顶贴楼板底面 ly - 0.32m）= 120 柱头
	var col_coords: Array[Vector2] = [
		Vector2(4.0, 4.0), Vector2(8.0, 4.0), Vector2(12.0, 4.0), Vector2(16.0, 4.0), Vector2(20.0, 4.0),
		Vector2(4.0, 8.0), Vector2(8.0, 8.0), Vector2(16.0, 8.0), Vector2(20.0, 8.0),
		Vector2(4.0, 12.0), Vector2(20.0, 12.0),
		Vector2(4.0, 16.0), Vector2(8.0, 16.0), Vector2(16.0, 16.0), Vector2(20.0, 16.0),
		Vector2(4.0, 20.0), Vector2(8.0, 20.0), Vector2(12.0, 20.0), Vector2(16.0, 20.0), Vector2(20.0, 20.0),
	]
	var cap_levels: Array[float] = [-12.0, -8.0, -4.0, 0.0, 4.0, 8.0]
	for ly: float in cap_levels:
		for c in col_coords:
			_capital_transforms.append(Transform3D(Basis.IDENTITY, Vector3(c.x, ly - 0.32, c.y)))

	# 环廊四周石壁壁龛无头石像（坐落于壁龛台座 ly + 0.92m，紧贴外墙 X=0.58/23.42, Z=0.58/23.42）：
	# 6 个可走楼层（Y = -16, -12, -8, -4, 0, +4m）× 4 面墙 × 每面 4 尊 = 96 尊
	var floor_levels: Array[float] = [-16.0, -12.0, -8.0, -4.0, 0.0, 4.0]
	var niche_slots: Array[float] = [6.0, 10.0, 14.0, 18.0]
	for ly: float in floor_levels:
		for s: float in niche_slots:
			_statue_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.58, ly + 0.92, s)))
			_statue_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(23.42, ly + 0.92, s)))
			_statue_transforms.append(Transform3D(Basis.IDENTITY, Vector3(s, ly + 0.92, 0.58)))
			_statue_transforms.append(Transform3D(Basis(Vector3.UP, PI), Vector3(s, ly + 0.92, 23.42)))

	# 井底圣坛环台（Y = -16.0m）增设 8 尊贴墩无头守望石像 -> 合计 104 尊
	for sx: float in [7.2, 16.8]:
		for sz: float in [9.5, 14.5]:
			_statue_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5 if sx < 12.0 else -PI * 0.5), Vector3(sx, -16.0 + 0.92, sz)))
	for sz: float in [7.2, 16.8]:
		for sx: float in [9.5, 14.5]:
			_statue_transforms.append(Transform3D(Basis(Vector3.UP, 0.0 if sz < 12.0 else PI), Vector3(sx, -16.0 + 0.92, sz)))

# ── 3. 4 根垂井粗铁链链节 (192) 与 1.3m 跃点白环抓环 (76) = 268 实例 ─────────────────────────

func _collect_corner_chains_and_grab_rings() -> void:
	var corners: Array[Vector2] = [
		Vector2(8.4, 8.4),
		Vector2(15.6, 8.4),
		Vector2(8.4, 15.6),
		Vector2(15.6, 15.6),
	]
	for c in corners:
		# 每根铁链从 Y=-15.75 垂挂至 Y=+7.75，共 48 节交错链节（4 × 48 = 192 节）
		for i in range(48):
			var ly: float = -15.75 + float(i) * 0.50
			var yaw: float = 0.0 if (i % 2 == 0) else PI * 0.5
			_chain_link_transforms.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, ly, c.y)))

		# 严格每 1.3m 一枚白环锻铁跃点抓环（Y=-15.4..+8.0 共 19 枚 × 4 链 = 76 枚）
		for ri in range(19):
			var ry: float = -15.4 + float(ri) * 1.30
			_grab_ring_transforms.append(Transform3D(Basis.IDENTITY, Vector3(c.x, ry, c.y)))

# ── 4. 石龛煤气烛灯铁架 (64)、暖光烛罩 (64) 与 V0-V3 罗马数字白瓷刻度牌 (64) = 192 实例 ─────

func _collect_niche_candles_and_roman_dials() -> void:
	var floor_levels: Array[float] = [-16.0, -12.0, -8.0, -4.0, 0.0, 4.0]
	var candle_slots: Array[float] = [8.0, 16.0]

	# 四面石壁各层贴壁煤气烛灯：6 层 × 4 墙 × 2 盏 = 48 盏，外加 4 井角柱墩 4 层 × 4 盏 = 16 盏 -> 64 架 + 64 罩
	for ly: float in floor_levels:
		for s: float in candle_slots:
			_push_candle(0.32, ly + 2.25, s)
			_push_candle(23.68, ly + 2.25, s)
			_push_candle(s, ly + 2.25, 0.32)
			_push_candle(s, ly + 2.25, 23.68)

	var well_lamp_levels: Array[float] = [-12.0, -8.0, -4.0, 0.0]
	for ly: float in well_lamp_levels:
		_push_candle(7.68, ly + 2.25, 7.68)
		_push_candle(16.32, ly + 2.25, 7.68)
		_push_candle(7.68, ly + 2.25, 16.32)
		_push_candle(16.32, ly + 2.25, 16.32)

	# V0-V3 罗马数字白瓷刻度牌：6 层 × 8 处（4 井角柱内侧 + 4 外墙主轴）= 48 块 + 井底 -16m 环壁 16 块 = 64 块
	for ly: float in floor_levels:
		# 4 处井角柱贴面
		_porcelain_dial_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(8.04, ly + 1.80, 9.2)))
		_porcelain_dial_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(15.96, ly + 1.80, 14.8)))
		_porcelain_dial_transforms.append(Transform3D(Basis.IDENTITY, Vector3(14.8, ly + 1.80, 8.04)))
		_porcelain_dial_transforms.append(Transform3D(Basis(Vector3.UP, PI), Vector3(9.2, ly + 1.80, 15.96)))
		# 4 处外墙中轴贴面
		_porcelain_dial_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.24, ly + 1.80, 12.0)))
		_porcelain_dial_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(23.76, ly + 1.80, 12.0)))
		_porcelain_dial_transforms.append(Transform3D(Basis.IDENTITY, Vector3(12.0, ly + 1.80, 0.24)))
		_porcelain_dial_transforms.append(Transform3D(Basis(Vector3.UP, PI), Vector3(12.0, ly + 1.80, 23.76)))

	# 井底 -16m 环廊柱面 16 块罗马数字标牌
	for s: float in [6.0, 10.0, 14.0, 18.0]:
		_porcelain_dial_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.24, -14.2, s)))
		_porcelain_dial_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(23.76, -14.2, s)))
		_porcelain_dial_transforms.append(Transform3D(Basis.IDENTITY, Vector3(s, -14.2, 0.24)))
		_porcelain_dial_transforms.append(Transform3D(Basis(Vector3.UP, PI), Vector3(s, -14.2, 23.76)))

func _push_candle(cx: float, cy: float, cz: float) -> void:
	_candle_frame_transforms.append(Transform3D(Basis.IDENTITY, Vector3(cx, cy, cz)))
	_candle_glass_transforms.append(Transform3D(Basis.IDENTITY, Vector3(cx, cy + 0.16, cz)))

# ── 5. MultiMeshInstance3D 统一提交（全部设 material_override、关闭阴影，总实例 = 1020） ─────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var coping_mesh := BoxMesh.new()
	coping_mesh.size = Vector3(0.20, 0.20, 0.54)
	_spawn_mm(parent, "WellRimLimestoneCoping_MultiMesh", coping_mesh, F31Mats.pale_limestone_well_edge(), _well_coping_transforms)

	var capital_mesh := BoxMesh.new()
	capital_mesh.size = Vector3(0.96, 0.42, 0.96)
	_spawn_mm(parent, "RomanesqueCapitals_MultiMesh", capital_mesh, F31Mats.pale_limestone_well_edge(), _capital_transforms)

	var statue_mesh := CylinderMesh.new()
	statue_mesh.top_radius = 0.20
	statue_mesh.bottom_radius = 0.30
	statue_mesh.height = 1.65
	statue_mesh.radial_segments = 10
	_spawn_mm(parent, "HeadlessNicheStatues_MultiMesh", statue_mesh, F31Mats.damp_limestone_pier(), _statue_transforms)

	var link_mesh := BoxMesh.new()
	link_mesh.size = Vector3(0.18, 0.48, 0.08)
	_spawn_mm(parent, "IronChainLinks_MultiMesh", link_mesh, F31Mats.dark_wrought_iron_grille(), _chain_link_transforms)

	var grab_mesh := CylinderMesh.new()
	grab_mesh.top_radius = 0.20
	grab_mesh.bottom_radius = 0.20
	grab_mesh.height = 0.10
	grab_mesh.radial_segments = 12
	_spawn_mm(parent, "WhiteJumpGrabRings_MultiMesh", grab_mesh, F31Mats.pale_limestone_well_edge(), _grab_ring_transforms)

	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(0.22, 0.42, 0.22)
	_spawn_mm(parent, "NicheCandleFrames_MultiMesh", frame_mesh, F31Mats.dark_wrought_iron_grille(), _candle_frame_transforms)

	var glass_mesh := SphereMesh.new()
	glass_mesh.radius = 0.13
	glass_mesh.height = 0.28
	glass_mesh.radial_segments = 8
	glass_mesh.rings = 6
	_spawn_mm(parent, "NicheCandleGlass_MultiMesh", glass_mesh, F31Mats.warm_gas_candle_glass(), _candle_glass_transforms)

	var dial_mesh := BoxMesh.new()
	dial_mesh.size = Vector3(0.46, 0.34, 0.04)
	_spawn_mm(parent, "RomanNumeralDials_MultiMesh", dial_mesh, F31Mats.white_porcelain_dial(), _porcelain_dial_transforms)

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
