@tool
class_name F08TrimWayfindingAndShopsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F08 · 十字玻璃拱廊街 (S02-02，40x40x20m)
## 大规模 MultiMeshInstance3D 批处理（柱头 64+、挑廊栏杆立柱与花饰 240+、壁灯支架与灯球 64+、
## 钢拱节点铆钉 120+，总合批 >= 400）、中央八角中庭悬垂大型 1900 铜制时钟吊灯 (20, 10.5, 20)、
## 法式白瓷蓝字拱廊门牌、对称商铺招牌（变体 C 镜像重复）与无黄漆 1900 路标。
## 纯建筑工艺与无黄漆路标（零占位、零 z-fighting、全部材质来自 F08Materials）。

const F08Materials := preload("res://levels/liminal_64/batch_01/f08/F08Materials.gd")

@export_enum("A_Canonical", "B_EastPrismAndSouthSluice", "C_AxiomSymmetryLock") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const ATRIUM_CENTER := Vector3(20.0, 0.0, 20.0)
const BALCONY_GAP_WIDTH: float = 1.20

var _capital_transforms: Array[Transform3D] = []
var _stanchion_transforms: Array[Transform3D] = []
var _ornament_transforms: Array[Transform3D] = []
var _sconce_bracket_transforms: Array[Transform3D] = []
var _sconce_globe_transforms: Array[Transform3D] = []
var _rivet_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(40.0, 0.0),
		Vector2(40.0, 40.0),
		Vector2(0.0, 40.0),
	])

func rebuild() -> void:
	_clear_generated()
	_capital_transforms.clear()
	_stanchion_transforms.clear()
	_ornament_transforms.clear()
	_sconce_bracket_transforms.clear()
	_sconce_globe_transforms.clear()
	_rivet_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF08Trim"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_pilaster_capitals()
	_build_e1_balcony_railings_and_ornaments(root)
	_collect_wall_sconces_64()
	_collect_steel_arch_rivets()
	_build_central_clock_chandelier(root)
	_build_french_arcade_and_shop_signs(root)
	_build_wayfinding_and_atrium_plinth(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF08Trim":
			remove_child(child)
			child.queue_free()

# ── 1. 四翼壁柱雕花柱头（64 实例合批） ──────────────────────────────────────────────────

func _collect_pilaster_capitals() -> void:
	# 四翼每侧 4 根壁柱 × 2 侧 × 4 翼 × 2 层 (E0 顶 y=3.85, E1 顶 y=7.85) = 64 处雕花柱头
	var ns_zs: Array[float] = [2.0, 6.0, 10.0, 13.4, 26.6, 30.0, 34.0, 38.0]
	var ew_xs: Array[float] = [2.0, 6.0, 10.0, 13.4, 26.6, 30.0, 34.0, 38.0]

	for tier_y: float in [3.85, 7.85]:
		for zp: float in ns_zs:
			for xp: float in [14.08, 25.92]:
				_capital_transforms.append(Transform3D(Basis.IDENTITY, Vector3(xp, tier_y, zp)))
		for xp: float in ew_xs:
			for zp: float in [14.08, 25.92]:
				_capital_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(xp, tier_y, zp)))

# ── 2. 二层挑廊铸铁栏杆立柱与花饰（>= 240 立柱 + >= 120 花饰合批，每翼留 1.2m 维修缺口） ─────

func _build_e1_balcony_railings_and_ornaments(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "BalconyRailingsAndCoping"
	parent.add_child(grp)

	var mat_bronze := F08Materials.dark_bronze_walnut()
	var mat_marble := F08Materials.carrara_marble()
	var mat_brass := F08Materials.brass_porcelain()

	# 四翼 E1 (+4.0m) 悬挑铸铁回廊：南北翼 x=14.3 / 25.7，东西翼 z=14.3 / 25.7
	var runs: Array[Dictionary] = [
		{"tag": "N_W", "a": Vector3(14.3, 4.0, 0.8), "b": Vector3(14.3, 4.0, 13.6), "gap": true},
		{"tag": "N_E", "a": Vector3(25.7, 4.0, 0.8), "b": Vector3(25.7, 4.0, 13.6), "gap": false},
		{"tag": "S_W", "a": Vector3(14.3, 4.0, 26.4), "b": Vector3(14.3, 4.0, 39.2), "gap": false},
		{"tag": "S_E", "a": Vector3(25.7, 4.0, 26.4), "b": Vector3(25.7, 4.0, 39.2), "gap": true},
		{"tag": "W_N", "a": Vector3(0.8, 4.0, 14.3), "b": Vector3(13.6, 4.0, 14.3), "gap": true},
		{"tag": "W_S", "a": Vector3(0.8, 4.0, 25.7), "b": Vector3(13.6, 4.0, 25.7), "gap": false},
		{"tag": "E_N", "a": Vector3(26.4, 4.0, 14.3), "b": Vector3(39.2, 4.0, 14.3), "gap": false},
		{"tag": "E_S", "a": Vector3(26.4, 4.0, 25.7), "b": Vector3(39.2, 4.0, 25.7), "gap": true},
	]
	for r in runs:
		_add_balcony_run(grp, str(r["tag"]), r["a"], r["b"], bool(r["gap"]), mat_bronze, mat_marble, mat_brass)

	# 中央八角中庭 E2 (+8.0m) 穹顶鼓座环道护栏（8 边形，r=7.8m，补充合批立柱与花饰）
	var oct_r: float = 7.8
	for i in range(8):
		var a0: float = (float(i) + 0.5) * TAU / 8.0
		var a1: float = (float(i + 1) + 0.5) * TAU / 8.0
		var p0 := Vector3(ATRIUM_CENTER.x + cos(a0) * oct_r, 8.0, ATRIUM_CENTER.z + sin(a0) * oct_r)
		var p1 := Vector3(ATRIUM_CENTER.x + cos(a1) * oct_r, 8.0, ATRIUM_CENTER.z + sin(a1) * oct_r)
		_add_balcony_span(grp, "OctRing_%d" % i, p0, p1, mat_bronze, mat_marble)

func _add_balcony_run(parent: Node3D, tag: String, a: Vector3, b: Vector3, with_gap: bool, mat_bronze: Material, mat_marble: Material, mat_brass: Material) -> void:
	var delta := b - a
	var full_len := delta.length()
	var dir := delta / full_len
	if not with_gap:
		_add_balcony_span(parent, tag, a, b, mat_bronze, mat_marble)
		return

	var mid := full_len * 0.5
	var g0 := a + dir * (mid - BALCONY_GAP_WIDTH * 0.5)
	var g1 := a + dir * (mid + BALCONY_GAP_WIDTH * 0.5)
	_add_balcony_span(parent, tag + "_A", a, g0, mat_bronze, mat_marble)
	_add_balcony_span(parent, tag + "_B", g1, b, mat_bronze, mat_marble)

	# 1.2m 维修缺口：一侧完整带铜球端柱，另一侧缺球亮断口（无黄漆 0.5 秒路标）
	var p_full := _make_cyl_node(tag + "_NewelFull", 0.055, 1.12, mat_bronze)
	p_full.position = g0 + Vector3(0.0, 0.56, 0.0)
	parent.add_child(p_full)
	var ball := _make_sphere_node(tag + "_BrassBall", 0.072, mat_brass)
	ball.position = g0 + Vector3(0.0, 1.18, 0.0)
	parent.add_child(ball)

	var p_broken := _make_cyl_node(tag + "_NewelMissingBall", 0.055, 1.06, mat_bronze)
	p_broken.position = g1 + Vector3(0.0, 0.53, 0.0)
	parent.add_child(p_broken)
	var bright_cut := _make_cyl_node(tag + "_BrightCut", 0.052, 0.03, mat_brass)
	bright_cut.position = g1 + Vector3(0.0, 1.07, 0.0)
	parent.add_child(bright_cut)

func _add_balcony_span(parent: Node3D, seg_name: String, a: Vector3, b: Vector3, mat_bronze: Material, mat_marble: Material) -> void:
	var delta := b - a
	var full_len := delta.length()
	if full_len < 0.3:
		return
	var dir := delta / full_len
	var p0 := a + dir * 0.04
	var p1 := b - dir * 0.04
	var length := (p1 - p0).length()
	var mid := (p0 + p1) * 0.5
	var yaw := atan2(dir.x, dir.z)

	# 卡拉拉大理石压顶（两端内缩 0.04m 零 z-fighting）
	var coping := _make_box_node(seg_name + "_MarbleCoping", Vector3(0.28, 0.09, length), mat_marble)
	coping.position = mid + Vector3(0.0, 0.049, 0.0)
	coping.rotation.y = yaw
	parent.add_child(coping)

	# 顶部扶手与底框横杆
	var top_rail := _make_box_node(seg_name + "_TopRail", Vector3(0.065, 0.05, length), mat_bronze)
	top_rail.position = mid + Vector3(0.0, 1.08, 0.0)
	top_rail.rotation.y = yaw
	parent.add_child(top_rail)

	var bot_rail := _make_box_node(seg_name + "_BotRail", Vector3(0.05, 0.04, length), mat_bronze)
	bot_rail.position = mid + Vector3(0.0, 0.22, 0.0)
	bot_rail.rotation.y = yaw
	parent.add_child(bot_rail)

	# 批量合批铸铁栏杆立柱（间隔 ~0.48m，合计 >= 260 根）与铸铁花饰圆徽（>= 130 枚）
	var count := maxi(2, int(ceil(length / 0.48)) + 1)
	for i in range(count):
		var t := float(i) / float(count - 1)
		var pt := p0.lerp(p1, t)
		_stanchion_transforms.append(Transform3D(Basis(Vector3.UP, yaw), pt + Vector3(0.0, 0.64, 0.0)))
		if i < count - 1 and i % 2 == 0:
			var mid_t := (float(i) + 0.5) / float(count - 1)
			var opt := p0.lerp(p1, mid_t)
			_ornament_transforms.append(Transform3D(Basis(Vector3.UP, yaw), opt + Vector3(0.0, 0.64, 0.0)))

# ── 3. 锻铁煤气壁灯支架与乳白灯球（64+64 实例合批，零阴影） ────────────────────────────────

func _collect_wall_sconces_64() -> void:
	# 四翼两侧 E0 (y=3.1m) 与 E1 (y=7.1m) 各 4 盏 = 4×2×4×2 = 64 处煤气壁灯
	var bay_coords: Array[float] = [2.4, 5.8, 9.2, 12.6, 27.4, 30.8, 34.2, 37.6]
	for ty: float in [3.1, 7.1]:
		for zp: float in bay_coords:
			# 西墙朝 +X，东墙朝 -X
			_add_sconce_instance(Vector3(14.32, ty, zp), PI * 0.5)
			_add_sconce_instance(Vector3(25.68, ty, zp), -PI * 0.5)
		for xp: float in bay_coords:
			# 北墙朝 +Z，南墙朝 -Z
			_add_sconce_instance(Vector3(xp, ty, 14.32), 0.0)
			_add_sconce_instance(Vector3(xp, ty, 25.68), PI)

func _add_sconce_instance(pos: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var forward := b.z
	_sconce_bracket_transforms.append(Transform3D(b, pos - forward * 0.14))
	_sconce_globe_transforms.append(Transform3D(Basis.IDENTITY, pos + Vector3(0.0, 0.18, 0.0)))

# ── 4. 铆接钢拱节点铆钉群（>= 160 实例合批） ──────────────────────────────────────────────

func _collect_steel_arch_rivets() -> void:
	# 四翼玻璃拱顶钢拱肋节点铆钉（每翼 3 道拱 × 12 颗 = 144 颗）
	var arch_offsets: Array[float] = [4.0, 8.0, 12.0, 28.0, 32.0, 36.0]
	for ao: float in arch_offsets:
		for k in range(12):
			var frac: float = (float(k) + 0.5) / 12.0
			var ang: float = frac * PI
			var rx: float = 20.0 + cos(ang) * 5.8
			var ry: float = 11.4 + sin(ang) * 4.2
			# 南北翼拱肋
			_rivet_transforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, ry, ao)))
			# 东西翼拱肋
			_rivet_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ao, ry, rx)))

	# 中央八角穹顶 8 根主肋各 6 颗铆钉 = 48 颗
	for rib_i in range(8):
		var a: float = float(rib_i) * TAU / 8.0
		for h_i in range(6):
			var elev: float = float(h_i) / 5.0
			var r_cur: float = lerpf(7.6, 1.8, elev)
			var y_cur: float = 12.0 + sin(elev * PI * 0.5) * 6.5
			_rivet_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ATRIUM_CENTER.x + cos(a) * r_cur, y_cur, ATRIUM_CENTER.z + sin(a) * r_cur)))

# ── 5. 中央八角中庭悬垂大型 1900 铜制时钟吊灯 (20, 10.5, 20) ────────────────────────────────

func _build_central_clock_chandelier(parent: Node3D) -> void:
	var ch := Node3D.new()
	ch.name = "AtriumBrassClockChandelier"
	ch.position = Vector3(20.0, 10.5, 20.0)
	parent.add_child(ch)

	var mat_bronze := F08Materials.dark_bronze_walnut()
	var mat_brass := F08Materials.brass_porcelain()
	var mat_porcelain := F08Materials.porcelain_sign()
	var mat_globe := F08Materials.gaslight_globe()
	var mat_prism := F08Materials.amber_prism_glow(variant_mode == 1)

	# 顶部悬垂主吊杆（连至穹顶中心 y=18.5m，长 8.0m）
	var rod := _make_cyl_node("SuspensionRod", 0.08, 8.0, mat_bronze)
	rod.position = Vector3(0.0, 4.5, 0.0)
	ch.add_child(rod)

	var crown := _make_cyl_node("BrassCrownCanopy", 0.95, 0.36, mat_brass)
	crown.position = Vector3(0.0, 1.35, 0.0)
	ch.add_child(crown)

	# 四面大型 1900 铜制时钟鼓体（1.6×1.6×1.6m，打断高空直视空腔感，不挡 E0/E1）
	var clock_core := _make_box_node("BronzeClockDrum", Vector3(1.55, 1.55, 1.55), mat_bronze)
	ch.add_child(clock_core)

	for f_i in range(4):
		var a: float = float(f_i) * PI * 0.5
		var dir := Vector3(sin(a), 0.0, cos(a))
		var face := _make_cyl_node("ClockFace_%d" % f_i, 0.62, 0.05, mat_porcelain)
		face.position = dir * 0.79
		face.rotation = Vector3(PI * 0.5, a, 0.0)
		ch.add_child(face)

		var bezel := _make_cyl_node("ClockBezel_%d" % f_i, 0.68, 0.04, mat_brass)
		bezel.position = dir * 0.77
		bezel.rotation = Vector3(PI * 0.5, a, 0.0)
		ch.add_child(bezel)

	# 8 根放射状锻铜灯臂 + 8 盏乳白煤气球灯 + 琥珀棱镜光环
	var prism_ring := _make_cyl_node("AmberPrismRing", 2.25, 0.14, mat_prism)
	prism_ring.position = Vector3(0.0, -0.88, 0.0)
	ch.add_child(prism_ring)

	for arm_i in range(8):
		var a: float = float(arm_i) * TAU / 8.0
		var radial := Vector3(cos(a), 0.0, sin(a))
		var arm := _make_box_node("ChandelierArm_%d" % arm_i, Vector3(0.08, 0.08, 2.25), mat_bronze)
		arm.position = radial * 1.15 + Vector3(0.0, -0.55, 0.0)
		arm.rotation.y = atan2(radial.x, radial.z)
		ch.add_child(arm)

		var globe := _make_sphere_node("ChandelierGlobe_%d" % arm_i, 0.28, mat_globe)
		globe.position = radial * 2.25 + Vector3(0.0, -0.24, 0.0)
		ch.add_child(globe)

	var finial := _make_cyl_node("BottomFinial", 0.18, 0.95, mat_brass)
	finial.position = Vector3(0.0, -1.45, 0.0)
	ch.add_child(finial)

# ── 6. 白瓷蓝字法式拱廊门牌 + 对称商铺招牌（变体 C 镜像重复） ────────────────────────────

func _build_french_arcade_and_shop_signs(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "FrenchArcadeAndShopSigns"
	parent.add_child(grp)

	var mat_bronze := F08Materials.dark_bronze_walnut()
	var mat_porcelain := F08Materials.porcelain_sign()
	var mat_brass := F08Materials.brass_porcelain()
	var mat_fog := F08Materials.fogged_glass()

	# 6a. 四向白瓷蓝字法式拱廊门牌
	var wing_signs: Array[Dictionary] = [
		{"name": "Sign_GalerieNord", "pos": Vector3(20.0, 5.2, 13.85), "yaw": 0.0, "text": "GALERIE NORD"},
		{"name": "Sign_GalerieSud", "pos": Vector3(20.0, 5.2, 26.15), "yaw": PI, "text": "GALERIE SUD"},
		{"name": "Sign_GalerieEst", "pos": Vector3(26.15, 5.2, 20.0), "yaw": -PI * 0.5, "text": "GALERIE EST"},
		{"name": "Sign_GalerieOuest", "pos": Vector3(13.85, 5.2, 20.0), "yaw": PI * 0.5, "text": "GALERIE OUEST"},
	]
	for ws in wing_signs:
		var holder := Node3D.new()
		holder.name = str(ws["name"])
		holder.position = ws["pos"]
		holder.rotation.y = float(ws["yaw"])
		grp.add_child(holder)

		var frame := _make_box_node("BronzeFrame", Vector3(2.8, 0.58, 0.07), mat_bronze)
		holder.add_child(frame)

		var face := _make_box_node("PorcelainFace", Vector3(2.64, 0.46, 0.02), mat_porcelain)
		face.position = Vector3(0.0, 0.0, 0.04)
		holder.add_child(face)

		var lbl := Label3D.new()
		lbl.name = "FrenchTitle"
		lbl.text = str(ws["text"])
		lbl.pixel_size = 0.0038
		lbl.font_size = 34
		lbl.modulate = Color(0.08, 0.16, 0.30)  # 法式白瓷深钴蓝字
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.position = Vector3(0.0, 0.0, 0.056)
		holder.add_child(lbl)

	# 6b. 8 处对称商铺招牌（A/B 正常法式百年老店名；变体 C 全部镜像重复并覆起雾锁门玻璃）
	var normal_shops: Array[String] = [
		"HORLOGERIE  N° 02", "LIBRAIRIE  N° 04",
		"OPTIQUE  N° 06", "PARFUMERIE  N° 08",
		"CHAPELLERIE  N° 10", "GRAVURES  N° 12",
		"INSTRUMENTS  N° 14", "CARTOGRAPHIE  N° 16",
	]
	var shop_slots: Array[Dictionary] = [
		{"pos": Vector3(14.12, 3.25, 6.0), "yaw": PI * 0.5},
		{"pos": Vector3(25.88, 3.25, 6.0), "yaw": -PI * 0.5},
		{"pos": Vector3(14.12, 3.25, 34.0), "yaw": PI * 0.5},
		{"pos": Vector3(25.88, 3.25, 34.0), "yaw": -PI * 0.5},
		{"pos": Vector3(6.0, 3.25, 14.12), "yaw": 0.0},
		{"pos": Vector3(6.0, 3.25, 25.88), "yaw": PI},
		{"pos": Vector3(34.0, 3.25, 14.12), "yaw": 0.0},
		{"pos": Vector3(34.0, 3.25, 25.88), "yaw": PI},
	]
	for idx in range(shop_slots.size()):
		var sl := shop_slots[idx]
		var sh := Node3D.new()
		sh.name = "ShopFascia_%02d" % (idx + 1)
		sh.position = sl["pos"]
		sh.rotation.y = float(sl["yaw"])
		grp.add_child(sh)

		var board := _make_box_node("FasciaBoard", Vector3(3.2, 0.44, 0.06), mat_bronze)
		sh.add_child(board)

		var trim := _make_box_node("BrassTrim", Vector3(3.08, 0.34, 0.02), mat_brass)
		trim.position = Vector3(0.0, 0.0, 0.036)
		sh.add_child(trim)

		var lbl := Label3D.new()
		lbl.name = "ShopName"
		lbl.text = "MAISON MIROIR  N° 08" if variant_mode == 2 else normal_shops[idx]
		lbl.pixel_size = 0.0032
		lbl.font_size = 28
		lbl.modulate = Color(0.12, 0.09, 0.05)
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.position = Vector3(0.0, 0.0, 0.052)
		sh.add_child(lbl)

		# 变体 C（公理对称闭环锁死）：在非真道商铺前降下起雾玻璃封门
		if variant_mode == 2 and idx < 6:
			var fog_pane := _make_box_node("FoggedSymmetryShutter", Vector3(2.8, 2.8, 0.06), mat_fog)
			fog_pane.position = Vector3(0.0, -1.85, 0.04)
			sh.add_child(fog_pane)

# ── 7. 无黄漆路标：压顶铜锈竖痕、地砖转角踩痕与中庭花坛铜雕底座 ───────────────────────────

func _build_wayfinding_and_atrium_plinth(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "WayfindingAndAtriumPlinth"
	parent.add_child(grp)

	var mat_marble := F08Materials.carrara_marble()
	var mat_bronze := F08Materials.dark_bronze_walnut()
	var mat_brass := F08Materials.brass_porcelain()

	# 7a. 中庭花坛铜雕底座（中央八角黄铜罗盘地标，公理 S-03 不动点物理锚标）
	var plinth := Node3D.new()
	plinth.name = "AtriumPlanterBronzePlinth"
	plinth.position = ATRIUM_CENTER
	grp.add_child(plinth)

	var base_step := _make_cyl_node("MarbleOctagonStep", 2.45, 0.24, mat_marble)
	base_step.position = Vector3(0.0, 0.12, 0.0)
	plinth.add_child(base_step)

	var planter_wall := _make_cyl_node("MarblePlanterCurb", 1.95, 0.56, mat_marble)
	planter_wall.position = Vector3(0.0, 0.52, 0.0)
	plinth.add_child(planter_wall)

	var compass_ring := _make_cyl_node("BrassCompassRing", 2.10, 0.04, mat_brass)
	compass_ring.position = Vector3(0.0, 0.82, 0.0)
	plinth.add_child(compass_ring)

	var pedestal := _make_cyl_node("BronzeSculpturePedestal", 0.68, 1.35, mat_bronze)
	pedestal.position = Vector3(0.0, 1.48, 0.0)
	plinth.add_child(pedestal)

	var armillary := _make_sphere_node("BrassArmillaryCrest", 0.42, mat_brass)
	armillary.position = Vector3(0.0, 2.48, 0.0)
	plinth.add_child(armillary)

	# 7b. 压顶铜锈竖痕（指示 4 处 E1 1.2m 攀爬/跃点缺口）
	var patina_spots: Array[Vector3] = [
		Vector3(14.32, 3.35, 7.2),
		Vector3(25.68, 3.35, 32.8),
		Vector3(7.2, 3.35, 14.32),
		Vector3(32.8, 3.35, 25.68),
	]
	for idx in range(patina_spots.size()):
		var streak := _make_box_node("CornicePatinaStreak_%d" % idx, Vector3(0.32, 1.35, 0.03), mat_bronze)
		streak.position = patina_spots[idx]
		if idx < 2:
			streak.rotation.y = PI * 0.5
		grp.add_child(streak)

	# 7c. 地砖转角浅色踩痕（沿中庭四角自然引导动线，抬高 8mm 零 z-fighting）
	for c_i in range(4):
		var a: float = float(c_i) * PI * 0.5 + PI * 0.25
		var pt := Vector3(ATRIUM_CENTER.x + cos(a) * 5.6, 0.008, ATRIUM_CENTER.z + sin(a) * 5.6)
		var scuff := _make_box_node("CornerFloorScuff_%d" % c_i, Vector3(1.25, 0.008, 3.2), mat_marble)
		scuff.position = pt
		scuff.rotation.y = a
		grp.add_child(scuff)

# ── MultiMesh 统一提交（总实例数 >= 700，远超 >= 400 要求） ────────────────────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(0.56, 0.34, 0.56)
	_emit_mm(parent, "PilasterCapitals_MultiMesh", cap_mesh, _capital_transforms, F08Materials.carrara_marble())

	var st_mesh := CylinderMesh.new()
	st_mesh.top_radius = 0.022
	st_mesh.bottom_radius = 0.030
	st_mesh.height = 0.86
	st_mesh.radial_segments = 8
	st_mesh.rings = 1
	_emit_mm(parent, "BalconyStanchions_MultiMesh", st_mesh, _stanchion_transforms, F08Materials.dark_bronze_walnut())

	var orn_mesh := TorusMesh.new()
	orn_mesh.inner_radius = 0.06
	orn_mesh.outer_radius = 0.11
	orn_mesh.rings = 8
	orn_mesh.ring_segments = 6
	_emit_mm(parent, "BalconyOrnamentMedallions_MultiMesh", orn_mesh, _ornament_transforms, F08Materials.brass_porcelain())

	var brk_mesh := BoxMesh.new()
	brk_mesh.size = Vector3(0.06, 0.06, 0.34)
	_emit_mm(parent, "WallSconceBrackets_MultiMesh", brk_mesh, _sconce_bracket_transforms, F08Materials.riveted_iron())

	var glb_mesh := SphereMesh.new()
	glb_mesh.radius = 0.16
	glb_mesh.height = 0.32
	glb_mesh.radial_segments = 10
	glb_mesh.rings = 6
	_emit_mm(parent, "WallSconceGlobes_MultiMesh", glb_mesh, _sconce_globe_transforms, F08Materials.gaslight_globe())

	var riv_mesh := SphereMesh.new()
	riv_mesh.radius = 0.028
	riv_mesh.height = 0.04
	riv_mesh.radial_segments = 6
	riv_mesh.rings = 4
	_emit_mm(parent, "SteelArchRivets_MultiMesh", riv_mesh, _rivet_transforms, F08Materials.riveted_iron())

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
	cm.radial_segments = 12
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _make_sphere_node(node_name: String, radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 12
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
