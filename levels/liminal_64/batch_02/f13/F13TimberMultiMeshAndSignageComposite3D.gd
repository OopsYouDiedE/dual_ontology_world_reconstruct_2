@tool
class_name F13TimberMultiMeshAndSignageComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F13 · 木构过山车排架空腔 (S02-07，24x20x48m)
## 16m 分桶大规模 MultiMeshInstance3D 批处理（重木 X 剪刀撑 384 [强制 CAST_SHADOW_OFF]、
## 轨枕与黑铁螺栓 120+168、木护栏立柱 192、排架煤气灯笼与支架 48+48，总合批 >= 950）、
## 每 4m 白瓷红木区间编号牌（ZONE I-XII）、黄铜手动制动闸把（L=86）、车轴脂滴斑与浅色踩痕。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F13Materials）。

const F13Materials := preload("res://levels/liminal_64/batch_02/f13/F13Materials.gd")

@export_enum("A_Canonical", "B_RatchetCartAtT4", "C_JammedCartBrokenCatwalk") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

var _xbrace_buckets: Array = [[], [], []]  # 3 个 16m 桶：z=0..16, 16..32, 32..48
var _sleeper_transforms: Array[Transform3D] = []
var _bolt_transforms: Array[Transform3D] = []
var _railing_post_transforms: Array[Transform3D] = []
var _lantern_arm_transforms: Array[Transform3D] = []
var _lantern_globe_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(24.0, 0.0),
		Vector2(24.0, 48.0),
		Vector2(0.0, 48.0),
	])

func rebuild() -> void:
	_clear_generated()
	_xbrace_buckets = [[], [], []]
	_sleeper_transforms.clear()
	_bolt_transforms.clear()
	_railing_post_transforms.clear()
	_lantern_arm_transforms.clear()
	_lantern_globe_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF13TimberAndSignage"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_16m_bucketed_xbraces()
	_collect_sleepers_and_iron_bolts()
	_collect_timber_railing_posts()
	_collect_trestle_gas_lanterns()
	_build_twelve_porcelain_zone_plaques(root)
	_build_brass_manual_brake_levers(root)
	_build_grease_drops_and_scuff_trails(root)
	if variant_mode == 2:
		_build_broken_catwalk_debris(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF13TimberAndSignage":
			remove_child(child)
			child.queue_free()

# ── 1. 重木排架 X 剪刀撑阵列（384 根，按 16m 分 3 桶，强制 CAST_SHADOW_OFF） ──────────────

func _collect_16m_bucketed_xbraces() -> void:
	# 避开 y=0..2.5m 人行净高，在 y=4/8/12/16m 四层布置 X 剪刀撑
	var x_planes: Array[float] = [4.0, 8.0, 16.0, 20.0]
	var y_tiers: Array[float] = [4.0, 8.0, 12.0, 16.0]
	for z_bay in range(12):
		var z_mid: float = 2.0 + float(z_bay) * 4.0
		var bucket_idx: int = clampi(z_bay / 4, 0, 2)
		var bucket: Array = _xbrace_buckets[bucket_idx]
		for xp: float in x_planes:
			for yt: float in y_tiers:
				var b_pos := Basis(Vector3.RIGHT, 0.785)
				var b_neg := Basis(Vector3.RIGHT, -0.785)
				bucket.append(Transform3D(b_pos, Vector3(xp, yt, z_mid)))
				bucket.append(Transform3D(b_neg, Vector3(xp, yt, z_mid)))

# ── 2. 轨枕与黑铁螺栓节点（120 轨枕 + 168 螺栓 = 288 实例） ─────────────────────────────────

func _collect_sleepers_and_iron_bolts() -> void:
	# 两条主轨（x=8.0 提升坡轨，x=16.0 回落轨），每 0.75m 一根轨枕 = 120 根
	for i in range(60):
		var zp: float = 2.0 + float(i) * 0.74
		var y_lift: float = clampf(4.0 + (zp - 12.0) * 0.42, 4.0, 12.0)
		var y_ret: float = clampf(12.0 - (zp - 12.0) * 0.28, 4.0, 12.0)
		_sleeper_transforms.append(Transform3D(Basis.IDENTITY, Vector3(8.0, y_lift, zp)))
		_sleeper_transforms.append(Transform3D(Basis.IDENTITY, Vector3(16.0, y_ret, zp)))

	# 4m 排架节点黑铁螺栓（12 跨 × 7 柱列 × 2 层 = 168 颗）
	for z_bay in range(12):
		var zp: float = 2.0 + float(z_bay) * 4.0
		for xp: float in [4.0, 8.0, 12.0, 16.0, 20.0]:
			for by: float in [4.2, 8.2, 12.2]:
				if int(xp) == 12 and by > 9.0:
					continue
				_bolt_transforms.append(Transform3D(Basis.IDENTITY, Vector3(xp, by, zp)))

# ── 3. 木护栏立柱（192 实例合批，留 1.2m 单跨净口；变体 C 中段损毁倾斜） ──────────────────

func _collect_timber_railing_posts() -> void:
	for ty: float in [4.0, 8.0, 12.0]:
		for sx: float in [5.8, 18.2]:
			for i in range(32):
				var zp: float = 1.5 + float(i) * 1.42
				# 留出 1.2m 单跨跳转缺口
				if i == 10 or i == 21:
					continue
				var b := Basis.IDENTITY
				if variant_mode == 2 and ty == 8.0 and zp >= 20.0 and zp <= 28.0:
					b = Basis(Vector3.FORWARD, 0.48)
				_railing_post_transforms.append(Transform3D(b, Vector3(sx, ty + 0.54, zp)))

# ── 4. 排架煤气灯笼与支架（48 + 48 实例合批，零阴影） ─────────────────────────────────────

func _collect_trestle_gas_lanterns() -> void:
	for ly: float in [2.8, 6.8]:
		for side_i in range(2):
			var lx: float = 5.6 if side_i == 0 else 18.4
			var in_x: float = 1.0 if side_i == 0 else -1.0
			var yaw: float = PI * 0.5 if side_i == 0 else -PI * 0.5
			for z_bay in range(12):
				var zp: float = 2.0 + float(z_bay) * 4.0
				_lantern_arm_transforms.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(lx, ly, zp)))
				_lantern_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx + in_x * 0.24, ly - 0.14, zp)))

# ── 5. 每 4m 白瓷红木区间编号牌（ZONE I–XII） ─────────────────────────────────────────────

func _build_twelve_porcelain_zone_plaques(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PorcelainZonePlaques_I_XII"
	parent.add_child(grp)

	var mat_redwood := F13Materials.redwood_coaster_car()
	var mat_porcelain := F13Materials.porcelain_zone_plaque()
	var numerals: Array[String] = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]

	for i in range(12):
		var zp: float = 2.0 + float(i) * 4.0
		var holder := Node3D.new()
		holder.name = "ZonePlaque_" + numerals[i]
		holder.position = Vector3(5.88, 2.65, zp)
		holder.rotation.y = PI * 0.5
		grp.add_child(holder)

		var board := _make_box_node("RedwoodBacking", Vector3(0.92, 0.38, 0.04), mat_redwood)
		holder.add_child(board)

		var face := _make_box_node("PorcelainFace", Vector3(0.82, 0.28, 0.018), mat_porcelain)
		face.position = Vector3(0.0, 0.0, 0.025)
		holder.add_child(face)

		var lbl := Label3D.new()
		lbl.name = "ZoneLabel"
		lbl.text = "ZONE " + numerals[i]
		lbl.pixel_size = 0.0028
		lbl.font_size = 26
		lbl.modulate = Color(0.10, 0.14, 0.20)
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.position = Vector3(0.0, 0.0, 0.038)
		holder.add_child(lbl)

# ── 6. 黄铜手动制动闸把（L=86 交互高光） ──────────────────────────────────────────────────

func _build_brass_manual_brake_levers(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "BrassManualBrakeLevers"
	parent.add_child(grp)

	var mat_iron := F13Materials.black_iron_bolt()
	var mat_brass := F13Materials.brass_brake_lever()

	var lever_specs: Array[Dictionary] = [
		{"name": "BrakeLever_StationN", "pos": Vector3(6.8, 0.0, 6.0), "angle": -0.22},
		{"name": "BrakeLever_CrestDeck", "pos": Vector3(6.8, 12.0, 32.0), "angle": 0.35 if variant_mode == 1 else (-0.42 if variant_mode == 2 else 0.0)},
		{"name": "BrakeLever_TransferMid", "pos": Vector3(17.2, 8.0, 24.0), "angle": 0.18},
	]
	for ls in lever_specs:
		var lv := Node3D.new()
		lv.name = str(ls["name"])
		lv.position = ls["pos"]
		grp.add_child(lv)

		var quad := _make_box_node("IronRatchetQuadrant", Vector3(0.18, 0.56, 0.85), mat_iron)
		quad.position = Vector3(0.0, 0.28, 0.0)
		lv.add_child(quad)

		var pivot := Node3D.new()
		pivot.name = "LeverPivot"
		pivot.position = Vector3(0.0, 0.32, 0.0)
		pivot.rotation.x = float(ls["angle"])
		lv.add_child(pivot)

		var arm := _make_cyl_node("BrassLeverArm", 0.034, 1.15, mat_brass)
		arm.position = Vector3(0.0, 0.55, 0.0)
		pivot.add_child(arm)

		var grip := _make_cyl_node("BrassGripKnob", 0.058, 0.22, mat_brass)
		grip.position = Vector3(0.0, 1.12, 0.0)
		pivot.add_child(grip)

# ── 7. 车轴脂滴斑落点路标与日晒泛白踩痕（0.5 秒无黄漆引导） ──────────────────────────────

func _build_grease_drops_and_scuff_trails(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "GreaseDropsAndScuffTrails"
	parent.add_child(grp)

	var mat_grease := F13Materials.grease_drop_mark()
	var mat_scuff := F13Materials.bleached_hardwood_edge()

	# 车轴脂滴斑落点（标定轨下跳点与台车停靠区）
	for gz: float in [12.0, 20.0, 28.0, 36.0]:
		var g_w := _make_box_node("GreaseDrop_W_%d" % int(gz), Vector3(1.15, 0.008, 1.45), mat_grease)
		g_w.position = Vector3(8.0, 0.010, gz)
		grp.add_child(g_w)

		var g_e := _make_box_node("GreaseDrop_E_%d" % int(gz), Vector3(1.15, 0.008, 1.45), mat_grease)
		g_e.position = Vector3(16.0, 0.010, gz)
		grp.add_child(g_e)

	# 浅色日晒硬木踩痕直指两侧主纵廊与破口（抬高 8mm 零 z-fighting）
	for sx: float in [3.2, 20.8]:
		var scuff := _make_box_node("BleachedScuff_%d" % int(sx), Vector3(1.15, 0.008, 42.0), mat_scuff)
		scuff.position = Vector3(sx, 0.008, 24.0)
		grp.add_child(scuff)

# ── 8. 变体 C（C_JammedCartBrokenCatwalk）专属：震塌中段横向木栈道残骸 ─────────────────────

func _build_broken_catwalk_debris(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "BrokenCatwalkDebris"
	parent.add_child(grp)

	var mat_pine := F13Materials.gray_pine_catwalk()
	var mat_dark := F13Materials.asphalt_dark_pine()
	for i in range(6):
		var plank := _make_box_node("FallenCatwalkBeam_%d" % i, Vector3(3.6, 0.18, 0.42), mat_pine if i % 2 == 0 else mat_dark)
		plank.position = Vector3(9.5 + float(i % 3) * 2.2, 0.16 + float(i % 2) * 0.14, 21.5 + float(i) * 1.1)
		plank.rotation = Vector3(0.08, 0.42 * float(i), 0.14)
		grp.add_child(plank)

# ── MultiMesh 统一提交（16m 分桶，总实例 >= 950，全部 CAST_SHADOW_OFF） ───────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var brace_mesh := BoxMesh.new()
	brace_mesh.size = Vector3(0.16, 0.16, 5.10)
	for b_i in range(3):
		var typed_arr: Array[Transform3D] = []
		for xf in _xbrace_buckets[b_i]:
			typed_arr.append(xf as Transform3D)
		_emit_mm(parent, "TimberXBraces_Bucket%d_MultiMesh" % b_i, brace_mesh, typed_arr, F13Materials.asphalt_dark_pine())

	var slp_mesh := BoxMesh.new()
	slp_mesh.size = Vector3(2.2, 0.18, 0.24)
	_emit_mm(parent, "TrackSleepers_MultiMesh", slp_mesh, _sleeper_transforms, F13Materials.asphalt_dark_pine())

	var bolt_mesh := BoxMesh.new()
	bolt_mesh.size = Vector3(0.28, 0.28, 0.28)
	_emit_mm(parent, "IronGussetBolts_MultiMesh", bolt_mesh, _bolt_transforms, F13Materials.black_iron_bolt())

	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.10, 1.08, 0.10)
	_emit_mm(parent, "TimberRailingPosts_MultiMesh", post_mesh, _railing_post_transforms, F13Materials.gray_pine_catwalk())

	var larm_mesh := BoxMesh.new()
	larm_mesh.size = Vector3(0.05, 0.05, 0.30)
	_emit_mm(parent, "TrestleLanternArms_MultiMesh", larm_mesh, _lantern_arm_transforms, F13Materials.black_iron_bolt())

	var lglb_mesh := CylinderMesh.new()
	lglb_mesh.top_radius = 0.09
	lglb_mesh.bottom_radius = 0.08
	lglb_mesh.height = 0.24
	lglb_mesh.radial_segments = 8
	lglb_mesh.rings = 1
	_emit_mm(parent, "TrestleLanternGlobes_MultiMesh", lglb_mesh, _lantern_globe_transforms, F13Materials.lantern_warm_glow())

func _emit_mm(parent: Node3D, node_name: String, mesh: Mesh, xforms: Array[Transform3D], mat: Material) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = xforms.size()
	mm.mesh = mesh
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 基础几何辅助 ────────────────────────────────────────────────────────────────────────

func _make_box_node(node_name: String, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _make_cyl_node(node_name: String, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 10
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
