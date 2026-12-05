@tool
class_name F35WayfindingAndMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F35 · 海崖嵌壁锡矿与海底矿道 (S08-09，20×40×28m)
## 严格统一坐标系：X in [0..20m]、Y in [-16..+12m]、Z in [0..40m]。
## 所有实例严格贴合上崖台（Y=+4/+8m）、泵房立面、中段平硐（Y=-4m）与海底矿道（Y=-12m，X in [6.2..13.8]），零悬空杂件。
## 总 MultiMeshInstance3D 实例数 = 1024（严格 >= 900 且 <= 1200），全部设 F35Mats material_override 并关闭阴影，零黄漆：
## 1. 28mm 45° 倒角海盐泛白花岗岩崖台压顶 (144) + 矿道横梁 (160) = 304 实例
## 2. 重木支护斜撑 (88) + 矿轨枕木 (100) + 铁轨扣件 (140) = 328 实例
## 3. 白瓷深海标高牌 (56) + 黄铜抽水阀 (48) + 白石英脉标点 (100) = 204 实例
## 4. 崖边锈铁链栏杆立柱 (112，留 1.4m 净口) + 电石灯壁架 (38) + 2350K 暖光灯罩 (38) = 188 实例

const F35Mats = preload("res://levels/liminal_64/batch_05/f35/F35Materials.gd")

@export_enum("A_Canonical", "B_TidalSurgeAditW2", "C_PumpBeamLock") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const SITE_W := 20.0
const SITE_L := 40.0
const ADIT_FLOOR_Y := -12.0
const MID_ADIT_Y := -4.0
const CLIFF_LEDGE_Y := 4.0
const ENGINE_HOUSE_Y := 8.0

var _coping_and_beam_transforms: Array[Transform3D] = []
var _timber_brace_transforms: Array[Transform3D] = []
var _sleeper_transforms: Array[Transform3D] = []
var _rail_clip_transforms: Array[Transform3D] = []
var _depth_plaque_transforms: Array[Transform3D] = []
var _brass_valve_transforms: Array[Transform3D] = []
var _quartz_vein_transforms: Array[Transform3D] = []
var _chain_post_transforms: Array[Transform3D] = []
var _lamp_bracket_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []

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

func rebuild() -> void:
	_clear_generated()
	_coping_and_beam_transforms.clear()
	_timber_brace_transforms.clear()
	_sleeper_transforms.clear()
	_rail_clip_transforms.clear()
	_depth_plaque_transforms.clear()
	_brass_valve_transforms.clear()
	_quartz_vein_transforms.clear()
	_chain_post_transforms.clear()
	_lamp_bracket_transforms.clear()
	_lamp_globe_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF35WayfindingAndMultiMesh"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_coping_and_adit_beams()
	_collect_braces_sleepers_and_clips()
	_collect_plaques_valves_and_quartz()
	_collect_chain_posts_and_carbide_lamps()

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF35WayfindingAndMultiMesh":
			remove_child(child)
			child.queue_free()

# ── 1. 28mm 45° 倒角海盐泛白花岗岩崖台压顶 (144) 与矿道横梁 (160) = 304 实例 ─────────────────

func _collect_coping_and_adit_beams() -> void:
	var bevel_x := Basis(Vector3.FORWARD, PI * 0.25)

	# A. 崖台压顶（上崖台 X=12.0, Y=+4.0m 共 64 块；泵房台 X=10.0, Y=+8.0m 共 32 块；中平硐 X=13.8, Y=-4.0m 共 48 块 = 144 块）
	for i in range(64):
		var pz: float = lerpf(2.0, 38.0, float(i) / 63.0)
		_coping_and_beam_transforms.append(Transform3D(bevel_x, Vector3(12.0, CLIFF_LEDGE_Y + 0.016, pz)))
	for i in range(32):
		var pz: float = lerpf(12.0, 28.0, float(i) / 31.0)
		_coping_and_beam_transforms.append(Transform3D(bevel_x, Vector3(10.0, ENGINE_HOUSE_Y + 0.016, pz)))
	for i in range(48):
		var pz: float = lerpf(6.0, 34.0, float(i) / 47.0)
		_coping_and_beam_transforms.append(Transform3D(bevel_x, Vector3(13.8, MID_ADIT_Y + 0.016, pz)))

	# B. 海底矿道与中平硐顶梁（40 排 × 2 层 Y=-8.2/-0.2m × 2 段跨 X=6.2..13.8 = 160 根横梁）
	var beam_rot := Basis(Vector3.UP, PI * 0.5)
	for i in range(40):
		var pz: float = lerpf(2.2, 37.8, float(i) / 39.0)
		for by: float in [-8.2, -0.2]:
			_coping_and_beam_transforms.append(Transform3D(beam_rot.scaled(Vector3(1.0, 1.0, 6.2)), Vector3(8.1, by, pz)))
			_coping_and_beam_transforms.append(Transform3D(beam_rot.scaled(Vector3(1.0, 1.0, 6.2)), Vector3(11.9, by, pz)))

# ── 2. 重木支护斜撑 (88)、矿轨枕木 (100) 与铁轨扣件 (140) = 328 实例 ──────────────────────────

func _collect_braces_sleepers_and_clips() -> void:
	# A. 重木支护斜撑（22 排 × 2 侧 X=6.8/13.2 × 2 层 Y=-8.8/-0.8m = 88 根，实接顶梁与帮柱）
	for i in range(22):
		var pz: float = lerpf(2.5, 37.5, float(i) / 21.0)
		for by: float in [-8.8, -0.8]:
			_timber_brace_transforms.append(Transform3D(Basis(Vector3.FORWARD, -0.78), Vector3(6.85, by, pz)))
			_timber_brace_transforms.append(Transform3D(Basis(Vector3.FORWARD, 0.78), Vector3(13.15, by, pz)))

	# B. 矿轨枕木（海底矿道 X=10.0, Y=-11.92m 共 60 根 + 崖台轻轨 X=7.0, Y=+4.08m 共 40 根 = 100 根）
	for i in range(60):
		var pz: float = lerpf(2.2, 37.8, float(i) / 59.0)
		_sleeper_transforms.append(Transform3D(Basis.IDENTITY, Vector3(10.0, ADIT_FLOOR_Y + 0.08, pz)))
	for i in range(40):
		var pz: float = lerpf(2.4, 37.6, float(i) / 39.0)
		_sleeper_transforms.append(Transform3D(Basis.IDENTITY, Vector3(7.0, CLIFF_LEDGE_Y + 0.08, pz)))

	# C. 铁轨扣件（海底矿道双轨 45 × 2 = 90 + 崖台轻轨双轨 25 × 2 = 50 = 140 枚）
	for i in range(45):
		var pz: float = lerpf(2.4, 37.6, float(i) / 44.0)
		_rail_clip_transforms.append(Transform3D(Basis.IDENTITY, Vector3(9.35, ADIT_FLOOR_Y + 0.16, pz)))
		_rail_clip_transforms.append(Transform3D(Basis.IDENTITY, Vector3(10.65, ADIT_FLOOR_Y + 0.16, pz)))
	for i in range(25):
		var pz: float = lerpf(2.6, 37.4, float(i) / 24.0)
		_rail_clip_transforms.append(Transform3D(Basis.IDENTITY, Vector3(6.45, CLIFF_LEDGE_Y + 0.16, pz)))
		_rail_clip_transforms.append(Transform3D(Basis.IDENTITY, Vector3(7.55, CLIFF_LEDGE_Y + 0.16, pz)))

# ── 3. 白瓷深海标高牌 (56)、黄铜抽水阀 (48) 与白石英脉标点 (100) = 204 实例 ───────────────────

func _collect_plaques_valves_and_quartz() -> void:
	# A. 白瓷深海标高牌（海底矿道 12 × 2 = 24 + 中平硐 10 × 2 = 20 + 泵房外墙 12 = 56 块）
	for i in range(12):
		var pz: float = lerpf(3.0, 37.0, float(i) / 11.0)
		_depth_plaque_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(6.24, ADIT_FLOOR_Y + 1.85, pz)))
		_depth_plaque_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(13.76, ADIT_FLOOR_Y + 1.85, pz)))
	for i in range(10):
		var pz: float = lerpf(6.5, 33.5, float(i) / 9.0)
		_depth_plaque_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(6.24, MID_ADIT_Y + 1.85, pz)))
		_depth_plaque_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(13.76, MID_ADIT_Y + 1.85, pz)))
	for i in range(12):
		var pz: float = lerpf(12.5, 27.5, float(i) / 11.0)
		_depth_plaque_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(2.24, ENGINE_HOUSE_Y + 1.85, pz)))

	# B. 黄铜抽水阀（立井排水总管 16 + 海底矿道汇流阀 16 + 泵房 16 = 48 座）
	var valve_rot := Basis(Vector3.FORWARD, PI * 0.5)
	for i in range(16):
		var vy: float = lerpf(-11.0, 8.0, float(i) / 15.0)
		_brass_valve_transforms.append(Transform3D(valve_rot, Vector3(6.45, vy, 20.0)))
	for i in range(8):
		var pz: float = lerpf(4.0, 36.0, float(i) / 7.0)
		_brass_valve_transforms.append(Transform3D(valve_rot, Vector3(6.48, ADIT_FLOOR_Y + 1.15, pz)))
		_brass_valve_transforms.append(Transform3D(valve_rot, Vector3(13.52, ADIT_FLOOR_Y + 1.15, pz)))
	for i in range(8):
		var pz: float = lerpf(13.0, 27.0, float(i) / 7.0)
		_brass_valve_transforms.append(Transform3D(valve_rot, Vector3(3.2, ENGINE_HOUSE_Y + 1.15, pz)))
		_brass_valve_transforms.append(Transform3D(valve_rot, Vector3(9.4, CLIFF_LEDGE_Y + 1.15, pz)))

	# C. 白石英脉标点（海底矿道双壁 32 × 2 = 64 + 海崖岩壁 36 = 100 处，紧贴角页岩壁）
	for i in range(32):
		var pz: float = lerpf(2.5, 37.5, float(i) / 31.0)
		var qy: float = ADIT_FLOOR_Y + 0.9 + float((i * 5) % 7) * 0.38
		var tilt: float = 0.26 if (i % 2 == 0) else -0.22
		_quartz_vein_transforms.append(Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(6.22, qy, pz)))
		_quartz_vein_transforms.append(Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3(13.78, qy, pz)))
	for i in range(36):
		var pz: float = lerpf(2.2, 37.8, float(i) / 35.0)
		var qy: float = CLIFF_LEDGE_Y + 0.8 + float((i * 7) % 9) * 0.48
		_quartz_vein_transforms.append(Transform3D(Basis(Vector3.RIGHT, 0.30), Vector3(2.12, qy, pz)))

# ── 4. 崖边锈铁链栏杆立柱 (112，留 1.4m 净口) + 电石灯壁架 (38) + 暖光灯罩 (38) = 188 实例 ────

func _collect_chain_posts_and_carbide_lamps() -> void:
	# A. 上崖台 X=11.85, Y=+4.0m 铁链栏杆（64 步进在 Z=10/20/30 留 1.4m 净口：|z-gz| < 0.70 跳过 ~8 根 -> 56 根）
	for i in range(64):
		var pz: float = lerpf(2.0, 38.0, float(i) / 63.0)
		if absf(pz - 10.0) < 0.70 or absf(pz - 20.0) < 0.70 or absf(pz - 30.0) < 0.70:
			continue
		_chain_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(11.85, CLIFF_LEDGE_Y + 0.54, pz)))
	# 泵房台 X=9.85, Y=+8.0m（28 根）+ 中平硐 X=13.65, Y=-4.0m（28 根）
	for i in range(28):
		var pz1: float = lerpf(12.2, 27.8, float(i) / 27.0)
		_chain_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(9.85, ENGINE_HOUSE_Y + 0.54, pz1)))
		var pz2: float = lerpf(6.2, 33.8, float(i) / 27.0)
		_chain_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(13.65, MID_ADIT_Y + 0.54, pz2)))

	# B. 电石灯壁架与 2350K 暖光灯罩（海底矿道 12 × 2 = 24 + 上崖台/泵房 14 = 38 架 + 38 罩）
	for i in range(12):
		var pz: float = lerpf(3.2, 36.8, float(i) / 11.0)
		_push_carbide_lamp(6.34, ADIT_FLOOR_Y + 2.55, pz, 1.0)
		_push_carbide_lamp(13.66, ADIT_FLOOR_Y + 2.55, pz, -1.0)
	for i in range(14):
		var pz: float = lerpf(3.0, 37.0, float(i) / 13.0)
		_push_carbide_lamp(2.26, CLIFF_LEDGE_Y + 2.65, pz, 1.0)

func _push_carbide_lamp(lx: float, ly: float, lz: float, in_dir: float) -> void:
	_lamp_bracket_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, ly, lz)))
	_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx + in_dir * 0.12, ly + 0.16, lz)))

# ── 5. MultiMeshInstance3D 统一提交（全部设 material_override、关闭阴影，总实例 >= 1020） ─────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var coping_mesh := BoxMesh.new()
	coping_mesh.size = Vector3(0.22, 0.22, 0.58)
	_spawn_mm(parent, "SaltGraniteCopingAndBeams_MultiMesh", coping_mesh, F35Mats.salt_bleached_granite_coping(), _coping_and_beam_transforms)

	var brace_mesh := BoxMesh.new()
	brace_mesh.size = Vector3(0.18, 1.55, 0.18)
	_spawn_mm(parent, "MineTimberBraces_MultiMesh", brace_mesh, F35Mats.tar_black_mine_timber(), _timber_brace_transforms)

	var sleeper_mesh := BoxMesh.new()
	sleeper_mesh.size = Vector3(1.65, 0.14, 0.22)
	_spawn_mm(parent, "MineRailSleepers_MultiMesh", sleeper_mesh, F35Mats.tar_black_mine_timber(), _sleeper_transforms)

	var clip_mesh := BoxMesh.new()
	clip_mesh.size = Vector3(0.14, 0.08, 0.14)
	_spawn_mm(parent, "RailFastenerClips_MultiMesh", clip_mesh, F35Mats.cast_iron_pump_bob_and_rails(), _rail_clip_transforms)

	var plaque_mesh := BoxMesh.new()
	plaque_mesh.size = Vector3(0.46, 0.28, 0.04)
	_spawn_mm(parent, "PorcelainDepthPlaques_MultiMesh", plaque_mesh, F35Mats.brass_pump_valve_and_porcelain_depth(), _depth_plaque_transforms)

	var valve_mesh := CylinderMesh.new()
	valve_mesh.top_radius = 0.20
	valve_mesh.bottom_radius = 0.20
	valve_mesh.height = 0.08
	valve_mesh.radial_segments = 10
	_spawn_mm(parent, "BrassPumpValves_MultiMesh", valve_mesh, F35Mats.brass_pump_valve_and_porcelain_depth(), _brass_valve_transforms)

	var quartz_mesh := BoxMesh.new()
	quartz_mesh.size = Vector3(0.08, 1.10, 0.24)
	_spawn_mm(parent, "WhiteQuartzVeins_MultiMesh", quartz_mesh, F35Mats.salt_bleached_granite_coping(), _quartz_vein_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.040
	post_mesh.bottom_radius = 0.052
	post_mesh.height = 1.08
	post_mesh.radial_segments = 8
	_spawn_mm(parent, "CliffChainRailingPosts_MultiMesh", post_mesh, F35Mats.cast_iron_pump_bob_and_rails(), _chain_post_transforms)

	var bracket_mesh := BoxMesh.new()
	bracket_mesh.size = Vector3(0.24, 0.14, 0.10)
	_spawn_mm(parent, "CarbideLampBrackets_MultiMesh", bracket_mesh, F35Mats.cast_iron_pump_bob_and_rails(), _lamp_bracket_transforms)

	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.15
	globe_mesh.height = 0.32
	globe_mesh.radial_segments = 8
	globe_mesh.rings = 6
	_spawn_mm(parent, "CarbideLampGlobes_MultiMesh", globe_mesh, F35Mats.warm_carbide_lamp_glass(), _lamp_globe_transforms)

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
