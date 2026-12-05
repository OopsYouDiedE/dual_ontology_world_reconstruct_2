@tool
class_name F32WayfindingAndMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F32 · 克利希溢流堰与分水闸巨厅 (S05-06，28×40×16m，Batch 04 收官)
## 严格统一坐标系：X in [0..28m]、Y in [-8..+8m]、Z in [0..40m]。
## 所有实例严格贴合实际墙面（X=0.45/27.55）、溢流堰弧冠（Z in [18..24], Y=0.0m）、两岸干道（X=3.8/24.2, Y=0.0m）、
## E1(+4.0m) 闸桥与渠底消能池（Y=-6.0m），严禁任何悬空杂件。
## 总 MultiMeshInstance3D 实例数 = 1032（严格 >= 900 且 <= 1200），全部设 F32Mats material_override 并关闭阴影，零黄漆：
## 1. 28mm 45° 倒角磨白花岗岩溢流堰弧冠与桥缘压顶 = 304 实例
## 2. 铸铁闸槽导轨齿条 (88) + 铁栏立柱 (164) + 踏步铁栅 (72) = 324 实例
## 3. 黄铜手轮支架 (32) + 蓝白珐琅刻度牌 (48) + 砖拱拉杆铆钉花饰 (140) = 220 实例
## 4. 渠底消能石墩 (96) + 高墙煤气灯架 (44) + 2400K 暖光灯罩 (44) = 184 实例

const F32Mats = preload("res://levels/liminal_64/batch_04/f32/F32Materials.gd")

@export_enum("A_Canonical", "B_OverflowPeakW3", "C_SluiceHammerJam") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const HALL_W := 28.0
const HALL_L := 40.0
const WALK_Y := 0.0
const BRIDGE_Y := 4.0
const BASIN_Y := -6.0

var _weir_coping_transforms: Array[Transform3D] = []
var _guide_rack_transforms: Array[Transform3D] = []
var _rail_post_transforms: Array[Transform3D] = []
var _grate_step_transforms: Array[Transform3D] = []
var _handwheel_stand_transforms: Array[Transform3D] = []
var _enamel_plaque_transforms: Array[Transform3D] = []
var _tie_rosette_transforms: Array[Transform3D] = []
var _baffle_block_transforms: Array[Transform3D] = []
var _lamp_bracket_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []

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
	_weir_coping_transforms.clear()
	_guide_rack_transforms.clear()
	_rail_post_transforms.clear()
	_grate_step_transforms.clear()
	_handwheel_stand_transforms.clear()
	_enamel_plaque_transforms.clear()
	_tie_rosette_transforms.clear()
	_baffle_block_transforms.clear()
	_lamp_bracket_transforms.clear()
	_lamp_globe_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF32WayfindingAndMultiMesh"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_weir_and_bridge_coping()
	_collect_sluice_racks_railings_and_gratings()
	_collect_handwheels_enamel_and_rosettes()
	_collect_baffle_blocks_and_wall_lamps()

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF32WayfindingAndMultiMesh":
			remove_child(child)
			child.queue_free()

# ── 1. 28mm 45° 倒角磨白花岗岩溢流堰弧冠与桥缘压顶 = 304 实例 ────────────────────────────────

func _collect_weir_and_bridge_coping() -> void:
	var bevel_x := Basis(Vector3.FORWARD, PI * 0.25)
	var bevel_z := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.FORWARD, PI * 0.25)

	# A. 溢流堰弧冠（严格位于 Z in [18..24], Y=0.0m，X in [4.0..24.0]，64 块）
	for i in range(64):
		var t: float = float(i) / 63.0
		var px: float = lerpf(4.0, 24.0, t)
		var u: float = (px - 14.0) / 10.0 # [-1..1]
		var pz: float = 23.6 - 5.2 * (u * u) # 中心 Z=23.6，两端 Z=18.4，严格在 [18..24] 内
		var slope_dz_dx: float = -1.04 * u
		var yaw: float = atan2(slope_dz_dx, 1.0)
		var b := Basis(Vector3.UP, -yaw + PI * 0.5) * bevel_x
		_weir_coping_transforms.append(Transform3D(b, Vector3(px, WALK_Y + 0.016, pz)))

	# B. 两岸干道压顶（X=3.8 / 24.2, Y=0.0m, Z in [1.5..38.5]，64 × 2 = 128 块）
	for i in range(64):
		var pz: float = lerpf(1.5, 38.5, float(i) / 63.0)
		_weir_coping_transforms.append(Transform3D(bevel_x, Vector3(3.8, WALK_Y + 0.016, pz)))
		_weir_coping_transforms.append(Transform3D(bevel_x, Vector3(24.2, WALK_Y + 0.016, pz)))

	# C. E1(+4.0m) 闸桥南北桥缘压顶（Z=16.2 / 23.8, X in [2.2..25.8]，40 × 2 = 80 块）
	for i in range(40):
		var px: float = lerpf(2.2, 25.8, float(i) / 39.0)
		_weir_coping_transforms.append(Transform3D(bevel_z, Vector3(px, BRIDGE_Y + 0.016, 16.2)))
		_weir_coping_transforms.append(Transform3D(bevel_z, Vector3(px, BRIDGE_Y + 0.016, 23.8)))

	# D. 上游分水墩冠沿（X=9.5 / 18.5, Z in [8..16], Y=0.0m，16 × 2 = 32 块）
	for i in range(16):
		var pz: float = lerpf(8.0, 16.0, float(i) / 15.0)
		_weir_coping_transforms.append(Transform3D(bevel_x, Vector3(9.5, WALK_Y + 0.016, pz)))
		_weir_coping_transforms.append(Transform3D(bevel_x, Vector3(18.5, WALK_Y + 0.016, pz)))

# ── 2. 铸铁闸槽导轨齿条 (88)、铁栏立柱 (164) 与踏步铁栅 (72) = 324 实例 ─────────────────────

func _collect_sluice_racks_railings_and_gratings() -> void:
	# 铸铁闸槽导轨齿条：4 组闸孔 × 左右双槽（X=5.5, 9.2, 10.2, 13.8, 14.2, 17.8, 18.8, 22.5）× 11 竖向齿段 = 88
	var slot_xs: Array[float] = [5.5, 9.2, 10.2, 13.8, 14.2, 17.8, 18.8, 22.5]
	for sx: float in slot_xs:
		for yi in range(11):
			var py: float = lerpf(-5.2, 3.8, float(yi) / 10.0)
			_guide_rack_transforms.append(Transform3D(Basis.IDENTITY, Vector3(sx, py, 16.35)))

	# 铁栏立柱：两岸干道（X=3.8/24.2, Y=0.0m，46 × 2 = 92 根）+ E1(+4m) 闸桥两侧（Z=16.2/23.8，36 × 2 = 72 根）= 164 根
	for i in range(46):
		var pz: float = lerpf(1.8, 38.2, float(i) / 45.0)
		_rail_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(3.8, WALK_Y + 0.55, pz)))
		_rail_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(24.2, WALK_Y + 0.55, pz)))

	for i in range(36):
		var px: float = lerpf(2.4, 25.6, float(i) / 35.0)
		_rail_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, BRIDGE_Y + 0.55, 16.2)))
		_rail_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, BRIDGE_Y + 0.55, 23.8)))

	# 踏步铁栅：E1(+4.0m) 闸桥中轴防滑铁栅板（Z=18.2 / 21.8, X in [3.2..24.8]，24 × 2 = 48 块）+ 东西登桥踏步（12 × 2 = 24 块）= 72 块
	for i in range(24):
		var px: float = lerpf(3.2, 24.8, float(i) / 23.0)
		_grate_step_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, BRIDGE_Y + 0.015, 18.2)))
		_grate_step_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, BRIDGE_Y + 0.015, 21.8)))
	for i in range(12):
		var t: float = float(i) / 11.0
		var sy: float = lerpf(WALK_Y + 0.16, BRIDGE_Y - 0.16, t)
		var sz: float = lerpf(8.5, 15.8, t)
		_grate_step_transforms.append(Transform3D(Basis.IDENTITY, Vector3(1.85, sy, sz)))
		_grate_step_transforms.append(Transform3D(Basis.IDENTITY, Vector3(26.15, sy, sz)))

# ── 3. 黄铜手轮支架 (32)、蓝白珐琅刻度牌 (48) 与砖拱拉杆铆钉花饰 (140) = 220 实例 ───────────

func _collect_handwheels_enamel_and_rosettes() -> void:
	# 黄铜手轮支架：E1 闸桥南北各 8 座（16）+ 两岸干道各 8 座（16）= 32 座
	for i in range(8):
		var px: float = lerpf(5.2, 22.8, float(i) / 7.0)
		_handwheel_stand_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, BRIDGE_Y + 0.58, 16.75)))
		_handwheel_stand_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, BRIDGE_Y + 0.58, 23.25)))
	for i in range(8):
		var pz: float = lerpf(6.0, 34.0, float(i) / 7.0)
		_handwheel_stand_transforms.append(Transform3D(Basis.IDENTITY, Vector3(3.15, WALK_Y + 0.58, pz)))
		_handwheel_stand_transforms.append(Transform3D(Basis.IDENTITY, Vector3(24.85, WALK_Y + 0.58, pz)))

	# 蓝白珐琅方向水尺刻度牌：东西高墙贴面（12 × 2 = 24）+ E1 桥身贴面（8 × 2 = 16）+ 上游分水墩（8）= 48 块
	for i in range(12):
		var pz: float = lerpf(3.0, 37.0, float(i) / 11.0)
		_enamel_plaque_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.46, 2.2, pz)))
		_enamel_plaque_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(27.54, 2.2, pz)))
	for i in range(8):
		var px: float = lerpf(4.5, 23.5, float(i) / 7.0)
		_enamel_plaque_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, BRIDGE_Y - 0.45, 16.08)))
		_enamel_plaque_transforms.append(Transform3D(Basis(Vector3.UP, PI), Vector3(px, BRIDGE_Y - 0.45, 23.92)))
	for i in range(4):
		var pz: float = lerpf(9.0, 15.0, float(i) / 3.0)
		_enamel_plaque_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(9.62, -0.45, pz)))
		_enamel_plaque_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(18.38, -0.45, pz)))

	# 砖拱拉杆铆钉花饰：紧贴东西高墙起拱线（X=0.48 / 27.52，Y=5.8 / 7.2m，每侧每层 35 枚 = 140 枚）
	for i in range(35):
		var pz: float = lerpf(2.0, 38.0, float(i) / 34.0)
		var rot := Basis(Vector3.FORWARD, PI * 0.5)
		for ry: float in [5.8, 7.2]:
			_tie_rosette_transforms.append(Transform3D(rot, Vector3(0.48, ry, pz)))
			_tie_rosette_transforms.append(Transform3D(rot, Vector3(27.52, ry, pz)))

# ── 4. 渠底消能石墩 (96) 与高墙煤气灯架 (44) + 2400K 暖光灯罩 (44) = 184 实例 ────────────────

func _collect_baffle_blocks_and_wall_lamps() -> void:
	# 下游消能池底（Y=-6.0m，Z in [25.5..37.5]，X in [5.4..22.6]）4 排错列消能石墩 × 24 座 = 96 座
	for row in range(4):
		var bz: float = 26.2 + float(row) * 3.5
		var stagger: float = 0.35 if (row % 2 == 1) else 0.0
		for col in range(24):
			var bx: float = lerpf(5.4, 22.2, float(col) / 23.0) + stagger
			_baffle_block_transforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, BASIN_Y + 0.42, bz)))

	# 东西高墙双层煤气壁灯（11 排 × 2 墙 × 2 层 Y=2.6/6.2m = 44 架 + 44 罩）
	for i in range(11):
		var pz: float = lerpf(2.5, 37.5, float(i) / 10.0)
		for ly: float in [2.6, 6.2]:
			_lamp_bracket_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.56, ly, pz)))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.68, ly + 0.18, pz)))
			_lamp_bracket_transforms.append(Transform3D(Basis.IDENTITY, Vector3(27.44, ly, pz)))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(27.32, ly + 0.18, pz)))

# ── 5. MultiMeshInstance3D 统一提交（全部设 material_override、关闭阴影，总实例 = 1032） ─────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var coping_mesh := BoxMesh.new()
	coping_mesh.size = Vector3(0.22, 0.22, 0.56)
	_spawn_mm(parent, "WeirCrestAndBridgeCoping_MultiMesh", coping_mesh, F32Mats.pale_granite_weir_crest(), _weir_coping_transforms)

	var rack_mesh := BoxMesh.new()
	rack_mesh.size = Vector3(0.18, 0.82, 0.22)
	_spawn_mm(parent, "SluiceGuideRacks_MultiMesh", rack_mesh, F32Mats.black_cast_iron_gate(), _guide_rack_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.040
	post_mesh.bottom_radius = 0.052
	post_mesh.height = 1.10
	post_mesh.radial_segments = 8
	_spawn_mm(parent, "IronRailingPosts_MultiMesh", post_mesh, F32Mats.black_cast_iron_gate(), _rail_post_transforms)

	var grate_mesh := BoxMesh.new()
	grate_mesh.size = Vector3(0.86, 0.030, 0.52)
	_spawn_mm(parent, "IronGratingSteps_MultiMesh", grate_mesh, F32Mats.black_cast_iron_gate(), _grate_step_transforms)

	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.22
	wheel_mesh.bottom_radius = 0.12
	wheel_mesh.height = 1.16
	wheel_mesh.radial_segments = 10
	_spawn_mm(parent, "BrassHandwheelStands_MultiMesh", wheel_mesh, F32Mats.brass_handwheel(), _handwheel_stand_transforms)

	var plaque_mesh := BoxMesh.new()
	plaque_mesh.size = Vector3(0.56, 0.34, 0.04)
	_spawn_mm(parent, "EnamelScalePlaques_MultiMesh", plaque_mesh, F32Mats.blue_white_enamel_sign(), _enamel_plaque_transforms)

	var rosette_mesh := CylinderMesh.new()
	rosette_mesh.top_radius = 0.14
	rosette_mesh.bottom_radius = 0.16
	rosette_mesh.height = 0.08
	rosette_mesh.radial_segments = 8
	_spawn_mm(parent, "VaultTieRodRosettes_MultiMesh", rosette_mesh, F32Mats.black_cast_iron_gate(), _tie_rosette_transforms)

	var baffle_mesh := BoxMesh.new()
	baffle_mesh.size = Vector3(0.56, 0.84, 0.72)
	_spawn_mm(parent, "StillingBaffleBlocks_MultiMesh", baffle_mesh, F32Mats.wet_chiseled_stone(), _baffle_block_transforms)

	var bracket_mesh := BoxMesh.new()
	bracket_mesh.size = Vector3(0.28, 0.14, 0.12)
	_spawn_mm(parent, "WallGasLampBrackets_MultiMesh", bracket_mesh, F32Mats.black_cast_iron_gate(), _lamp_bracket_transforms)

	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.18
	globe_mesh.height = 0.38
	globe_mesh.radial_segments = 8
	globe_mesh.rings = 6
	_spawn_mm(parent, "WallGasLampGlobes_MultiMesh", globe_mesh, F32Mats.warm_gas_lamp_glass(), _lamp_globe_transforms)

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
