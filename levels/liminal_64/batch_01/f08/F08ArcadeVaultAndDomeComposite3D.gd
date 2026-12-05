@tool
class_name F08ArcadeVaultAndDomeComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F08 · 十字玻璃拱廊街（S02-02，40×40×20m）主体外壳与穹顶钢拱复合构件：
## 1) 四角 16×16m 砖石楼体（檐口 11.5m，4m 柱距壁柱、首层 3.5m 拱形商铺橱窗凹槽、二三层窗洞，内设 OccluderInstance3D）
## 2) 东西南北四向入口 1.6m 纵深凯旋门式双柱石墩（精准对齐 AP_Nave(12×8) 与 AP_Gallery(6×4)，绝不封堵通道）
## 3) 十字四翼 4m 距铆接钢拱（11.5m 起拱至 15.5m 顶脊）+ 2×2m 钢梁网 + 玻璃拱顶（严格 cast_shadow = OFF）+ 钢梁网底平顺隐形碰撞面
## 4) 中央八角穹顶鼓座（11.5..13.5m）+ 8 根收敛钢肋拱（至 19.0m）+ 顶部 D16 采光井 + +12m 实心檐槽热胀滑移滚轴百叶天窗

const F08Mats := preload("res://levels/liminal_64/batch_01/f08/F08Materials.gd")

@export_enum("A_Canonical", "B_EastPrismAndSouthSluice", "C_AxiomSymmetryLock") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("Arcade Envelope")
@export var footprint_size: float = 40.0:
	set(v):
		footprint_size = maxf(32.0, v)
		shape_changed()
@export var eave_y: float = 11.5:
	set(v):
		eave_y = maxf(8.0, v)
		shape_changed()
@export var ridge_y: float = 15.5:
	set(v):
		ridge_y = maxf(eave_y + 2.0, v)
		shape_changed()
@export var dome_crown_y: float = 19.0:
	set(v):
		dome_crown_y = maxf(ridge_y + 2.0, v)
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [footprint_size, eave_y, ridge_y, dome_crown_y]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(footprint_size, 0.0, 0.0)),
		to_plan(Vector3(footprint_size, 0.0, footprint_size)),
		to_plan(Vector3(0.0, 0.0, footprint_size)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_stone := F08Mats.warm_limestone()
	var m_marble := F08Mats.carrara_marble()
	var m_bronze := F08Mats.dark_bronze_walnut()
	var m_iron := F08Mats.riveted_iron()
	var m_brass := F08Mats.brass_porcelain()
	var m_sign := F08Mats.porcelain_sign()
	var m_glass := F08Mats.arcade_glass()
	var m_fog_glass := F08Mats.fogged_glass()
	var m_prism_on := F08Mats.amber_prism_glow(true)
	var m_prism_off := F08Mats.amber_prism_glow(false)

	var root := _make_group("F08ArcadeVaultAndDomeRoot")
	_build_four_corner_blocks(root, m_stone, m_marble, m_bronze, m_sign, m_glass, m_fog_glass)
	_build_four_triumphal_portals(root, m_stone, m_marble, m_iron, m_brass)
	_build_cruciform_steel_vaults(root, m_iron, m_glass, m_brass, m_prism_on)
	_build_octagonal_dome_and_louvers(root, m_stone, m_marble, m_iron, m_brass, m_glass, m_prism_on, m_prism_off)

# ── 1. Four 16×16m Corner Masonry Blocks + Shopfronts + OccluderInstance3D ───

func _build_four_corner_blocks(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_marble: StandardMaterial3D,
	m_bronze: StandardMaterial3D,
	m_sign: StandardMaterial3D,
	m_glass: StandardMaterial3D,
	m_fog_glass: StandardMaterial3D
) -> void:
	var blocks_g := Node3D.new()
	blocks_g.name = "CornerMasonryBlocks_4"
	root.add_child(blocks_g)

	# Four 16x16m corner quadrants: NW [0..16]x[0..16], NE [24..40]x[0..16], SW [0..16]x[24..40], SE [24..40]x[24..40]
	var quads := [
		{"tag": "NW", "x0": 0.0, "z0": 0.0, "street_x": 16.0, "street_z": 16.0, "in_x": 1.0, "in_z": 1.0},
		{"tag": "NE", "x0": 24.0, "z0": 0.0, "street_x": 24.0, "street_z": 16.0, "in_x": -1.0, "in_z": 1.0},
		{"tag": "SW", "x0": 0.0, "z0": 24.0, "street_x": 16.0, "street_z": 24.0, "in_x": 1.0, "in_z": -1.0},
		{"tag": "SE", "x0": 24.0, "z0": 24.0, "street_x": 24.0, "street_z": 24.0, "in_x": -1.0, "in_z": -1.0},
	]

	for q in quads:
		var tag: String = q["tag"]
		var x0: float = q["x0"]
		var z0: float = q["z0"]
		var sx: float = q["street_x"]
		var sz: float = q["street_z"]
		var in_x: float = q["in_x"]
		var in_z: float = q["in_z"]

		var qn := Node3D.new()
		qn.name = "CornerBlock_%s" % tag
		blocks_g.add_child(qn)

		# Solid interior masonry core (14.8 x 14.8m inset from street faces by 0.6m so recessed shopfronts sit cleanly)
		var core_cx := x0 + (7.4 if in_x > 0.0 else 8.6)
		var core_cz := z0 + (7.4 if in_z > 0.0 else 8.6)
		var core_h := eave_y + 4.0  # -4.0 .. +11.5 = 15.5m
		var core_cy := -4.0 + core_h * 0.5
		_add_solid_box(qn, "MasonryCore_%s" % tag, Vector3(core_cx, core_cy, core_cz), Vector3(14.8, core_h, 14.8), m_stone)
		# Carrara marble roof cornice parapet around corner block at y = 11.5m
		_add_mesh_box(qn, "CorniceCap_%s" % tag, Vector3(x0 + 8.0, eave_y + 0.22, z0 + 8.0), Vector3(16.2, 0.44, 16.2), Vector3.ZERO, m_marble)

		# OccluderInstance3D on shop rear wall & corner thick masonry pier (Forward+ occlusion culling)
		var occ := OccluderInstance3D.new()
		occ.name = "ShopRearOccluder_%s" % tag
		var box_occ := BoxOccluder3D.new()
		box_occ.size = Vector3(13.6, eave_y, 13.6)
		occ.occluder = box_occ
		occ.position = Vector3(core_cx, eave_y * 0.5, core_cz)
		qn.add_child(occ)

		# Street-facing facade along X = sx (4m bay pilasters + 3.5m ground shopfronts + E1/E2 windows)
		var use_fog_ns := (variant_mode == 2)
		var win_mat_ns := m_fog_glass if use_fog_ns else m_glass
		for bay in 3:
			var bz := z0 + (2.0 if in_z > 0.0 else 14.0) + float(bay) * (4.0 * in_z)
			_build_shopfront_bay_x(qn, "%s_X_%d" % [tag, bay], sx, bz, in_x, m_stone, m_marble, m_bronze, m_sign, win_mat_ns)
		# Pilasters at 4m intervals along X = sx
		for pi in 4:
			var pz := z0 + (0.4 if in_z > 0.0 else 15.6) + float(pi) * (4.0 * in_z)
			_add_solid_box(qn, "PilasterX_%s_%d" % [tag, pi], Vector3(sx - in_x * 0.28, eave_y * 0.5, pz), Vector3(0.56, eave_y, 0.64), m_stone)
			_add_mesh_box(qn, "PilCapX_%s_%d" % [tag, pi], Vector3(sx - in_x * 0.28, eave_y - 0.18, pz), Vector3(0.68, 0.36, 0.78), Vector3.ZERO, m_marble)

		# Street-facing facade along Z = sz (East wing remains clear in Variant C; West wing fogged)
		var use_fog_ew := (variant_mode == 2) and (x0 < 20.0)
		var win_mat_ew := m_fog_glass if use_fog_ew else m_glass
		for bay in 3:
			var bx := x0 + (2.0 if in_x > 0.0 else 14.0) + float(bay) * (4.0 * in_x)
			_build_shopfront_bay_z(qn, "%s_Z_%d" % [tag, bay], bx, sz, in_z, m_stone, m_marble, m_bronze, m_sign, win_mat_ew)
		for pi in 4:
			var px := x0 + (0.4 if in_x > 0.0 else 15.6) + float(pi) * (4.0 * in_x)
			_add_solid_box(qn, "PilasterZ_%s_%d" % [tag, pi], Vector3(px, eave_y * 0.5, sz - in_z * 0.28), Vector3(0.64, eave_y, 0.56), m_stone)
			_add_mesh_box(qn, "PilCapZ_%s_%d" % [tag, pi], Vector3(px, eave_y - 0.18, sz - in_z * 0.28), Vector3(0.78, 0.36, 0.68), Vector3.ZERO, m_marble)

func _build_shopfront_bay_x(
	parent: Node3D,
	tag: String,
	face_x: float,
	cz: float,
	in_x: float,
	m_stone: StandardMaterial3D,
	m_marble: StandardMaterial3D,
	m_bronze: StandardMaterial3D,
	m_sign: StandardMaterial3D,
	m_win: StandardMaterial3D
) -> void:
	# Ground-floor 3.5m arched shopfront display recess + bronze frame + porcelain signboard
	var fx := face_x - in_x * 0.35
	_add_mesh_box(parent, "ShopFrameTop_%s" % tag, Vector3(fx, 3.45, cz), Vector3(0.45, 0.26, 3.20), Vector3.ZERO, m_bronze)
	_add_mesh_box(parent, "ShopBasePlinth_%s" % tag, Vector3(fx, 0.25, cz), Vector3(0.48, 0.50, 3.20), Vector3.ZERO, m_marble)
	_add_mesh_box(parent, "ShopSign_%s" % tag, Vector3(face_x - in_x * 0.08, 3.82, cz), Vector3(0.10, 0.38, 2.40), Vector3.ZERO, m_sign)
	var g0 := _add_mesh_box(parent, "ShopGlass_%s" % tag, Vector3(fx - in_x * 0.14, 1.90, cz), Vector3(0.08, 2.80, 2.90), Vector3.ZERO, m_win)
	g0.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 2nd & 3rd floor recessed windows (E1 & E2) + Carrara marble sills
	for wy: float in [5.8, 9.4]:
		_add_mesh_box(parent, "WinSill_%s_%d" % [tag, int(wy)], Vector3(face_x - in_x * 0.18, wy - 1.15, cz), Vector3(0.44, 0.20, 2.50), Vector3.ZERO, m_marble)
		_add_mesh_box(parent, "WinLint_%s_%d" % [tag, int(wy)], Vector3(face_x - in_x * 0.20, wy + 1.15, cz), Vector3(0.40, 0.26, 2.50), Vector3.ZERO, m_stone)
		var gw := _add_mesh_box(parent, "UpperGlass_%s_%d" % [tag, int(wy)], Vector3(fx - in_x * 0.12, wy, cz), Vector3(0.08, 2.05, 2.10), Vector3.ZERO, m_win)
		gw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_shopfront_bay_z(
	parent: Node3D,
	tag: String,
	cx: float,
	face_z: float,
	in_z: float,
	m_stone: StandardMaterial3D,
	m_marble: StandardMaterial3D,
	m_bronze: StandardMaterial3D,
	m_sign: StandardMaterial3D,
	m_win: StandardMaterial3D
) -> void:
	var fz := face_z - in_z * 0.35
	_add_mesh_box(parent, "ShopFrameTop_%s" % tag, Vector3(cx, 3.45, fz), Vector3(3.20, 0.26, 0.45), Vector3.ZERO, m_bronze)
	_add_mesh_box(parent, "ShopBasePlinth_%s" % tag, Vector3(cx, 0.25, fz), Vector3(3.20, 0.50, 0.48), Vector3.ZERO, m_marble)
	_add_mesh_box(parent, "ShopSign_%s" % tag, Vector3(cx, 3.82, face_z - in_z * 0.08), Vector3(2.40, 0.38, 0.10), Vector3.ZERO, m_sign)
	var g0 := _add_mesh_box(parent, "ShopGlass_%s" % tag, Vector3(cx, 1.90, fz - in_z * 0.14), Vector3(2.90, 2.80, 0.08), Vector3.ZERO, m_win)
	g0.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for wy: float in [5.8, 9.4]:
		_add_mesh_box(parent, "WinSill_%s_%d" % [tag, int(wy)], Vector3(cx, wy - 1.15, face_z - in_z * 0.18), Vector3(2.50, 0.20, 0.44), Vector3.ZERO, m_marble)
		_add_mesh_box(parent, "WinLint_%s_%d" % [tag, int(wy)], Vector3(cx, wy + 1.15, face_z - in_z * 0.20), Vector3(2.50, 0.26, 0.40), Vector3.ZERO, m_stone)
		var gw := _add_mesh_box(parent, "UpperGlass_%s_%d" % [tag, int(wy)], Vector3(cx, wy, fz - in_z * 0.12), Vector3(2.10, 2.05, 0.08), Vector3.ZERO, m_win)
		gw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ── 2. Four 1.6m-Deep Triumphal-Arch Twin-Column Entry Piers (N/S/E/W) ────────

func _build_four_triumphal_portals(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_marble: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D
) -> void:
	var portals := Node3D.new()
	portals.name = "TriumphalEntryPortals_4"
	root.add_child(portals)

	# Keep x in [16..24] and z in [16..24] (8m street) + E1 gallery 100% open!
	# Twin columns sit at +/- 4.6m from street centerline (1.6m deep stone piers)
	var p_specs := [
		{"tag": "North", "pos": Vector3(20.0, 0.0, 0.8), "rot_y": 0.0},
		{"tag": "South", "pos": Vector3(20.0, 0.0, 39.2), "rot_y": PI},
		{"tag": "West", "pos": Vector3(0.8, 0.0, 20.0), "rot_y": PI * 0.5},
		{"tag": "East", "pos": Vector3(39.2, 0.0, 20.0), "rot_y": -PI * 0.5},
	]

	for ps in p_specs:
		var tag: String = ps["tag"]
		var pn := Node3D.new()
		pn.name = "TriumphalPortal_%s" % tag
		pn.position = ps["pos"]
		pn.rotation = Vector3(0.0, float(ps["rot_y"]), 0.0)
		portals.add_child(pn)

		for side: float in [-1.0, 1.0]:
			var sx := side * 4.85
			var s_tag := "L" if side < 0.0 else "R"
			# 1.6m deep stone pedestal pier (outside the 8m clear opening)
			_add_solid_box(pn, "PierBase_%s_%s" % [tag, s_tag], Vector3(sx, 0.75, 0.0), Vector3(1.50, 1.50, 1.60), m_stone)
			# Twin coupled classical columns (z = -0.42 & +0.42)
			_add_mesh_cyl(pn, "TwinColA_%s_%s" % [tag, s_tag], Vector3(sx, 6.25, -0.42), 0.36, 9.60, Vector3.ZERO, m_stone, 12)
			_add_mesh_cyl(pn, "TwinColB_%s_%s" % [tag, s_tag], Vector3(sx, 6.25, 0.42), 0.36, 9.60, Vector3.ZERO, m_stone, 12)
			_add_mesh_box(pn, "PierEntablature_%s_%s" % [tag, s_tag], Vector3(sx, eave_y - 0.25, 0.0), Vector3(1.75, 0.70, 1.80), Vector3.ZERO, m_marble)

		# High triumphal arch transom beam at y = 11.5m (clears AP_Nave 8m & AP_Gallery E1 4..8m completely!)
		_add_mesh_box(pn, "PortalTransom_%s" % tag, Vector3(0.0, eave_y + 0.10, 0.0), Vector3(11.4, 0.45, 1.60), Vector3.ZERO, m_marble)
		# Cast-iron decorative rosette lattice fill above transom inside arch curve (y = 11.8..15.2m)
		for fi in 5:
			var fx := lerpf(-3.2, 3.2, float(fi) / 4.0)
			var fh := maxf(0.8, sqrt(maxf(0.1, 16.0 - fx * fx)) - 0.3)
			_add_mesh_box(pn, "FiligreeBar_%s_%d" % [tag, fi], Vector3(fx, eave_y + 0.3 + fh * 0.5, 0.0), Vector3(0.14, fh, 0.18), Vector3.ZERO, m_iron)
		_add_mesh_cyl(pn, "PortalBrassMedallion_%s" % tag, Vector3(0.0, eave_y + 0.12, -0.82), 0.42, 0.12, Vector3(PI * 0.5, 0.0, 0.0), m_brass, 12)

# ── 3. Cruciform 4-Wing Riveted Steel Arches + 2x2m Beam Grid + Glass Vault ──

func _build_cruciform_steel_vaults(
	root: Node3D,
	m_iron: StandardMaterial3D,
	m_glass: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_prism_on: StandardMaterial3D
) -> void:
	var vaults := Node3D.new()
	vaults.name = "CruciformSteelVaults"
	root.add_child(vaults)

	# 4 wings: North (z: 0..14), South (z: 26..40), West (x: 0..14), East (x: 26..40)
	var wings := [
		{"tag": "North", "origin": Vector3(20.0, 0.0, 0.0), "rot_y": 0.0, "len": 14.0},
		{"tag": "South", "origin": Vector3(20.0, 0.0, 40.0), "rot_y": PI, "len": 14.0},
		{"tag": "West", "origin": Vector3(0.0, 0.0, 20.0), "rot_y": PI * 0.5, "len": 14.0},
		{"tag": "East", "origin": Vector3(40.0, 0.0, 20.0), "rot_y": -PI * 0.5, "len": 14.0},
	]

	var arch_r := 4.0  # 8m span -> radius 4.0m (eave 11.5m to ridge 15.5m)
	var arch_segs := 8

	for wcfg in wings:
		var tag: String = wcfg["tag"]
		var wlen: float = wcfg["len"]
		var wn := Node3D.new()
		wn.name = "VaultWing_%s" % tag
		wn.position = wcfg["origin"]
		wn.rotation = Vector3(0.0, float(wcfg["rot_y"]), 0.0)
		vaults.add_child(wn)

		# 4m-spaced riveted steel barrel arches (z = 2, 6, 10, 13.8)
		var rib_zs: Array[float] = [2.0, 6.0, 10.0, 13.8]
		for r_i in rib_zs.size():
			var rz: float = rib_zs[r_i]
			for s in arch_segs:
				var a0 := lerpf(PI, 0.0, float(s) / float(arch_segs))
				var a1 := lerpf(PI, 0.0, float(s + 1) / float(arch_segs))
				var p0 := Vector2(cos(a0) * arch_r, eave_y + sin(a0) * arch_r)
				var p1 := Vector2(cos(a1) * arch_r, eave_y + sin(a1) * arch_r)
				var mid := (p0 + p1) * 0.5
				var delta := p1 - p0
				_add_mesh_box(wn, "ArchRib_%s_%d_%d" % [tag, r_i, s], Vector3(mid.x, mid.y, rz), Vector3(delta.length() + 0.08, 0.28, 0.24), Vector3(0.0, 0.0, atan2(delta.y, delta.x)), m_iron)

		# 2x2m steel beam grid (longitudinal purlins + 2m transverse rafters) + Glass Vault Roof (cast_shadow = OFF!)
		for s in arch_segs:
			var a0 := lerpf(PI, 0.0, float(s) / float(arch_segs))
			var a1 := lerpf(PI, 0.0, float(s + 1) / float(arch_segs))
			var p0 := Vector2(cos(a0) * arch_r, eave_y + sin(a0) * arch_r)
			var p1 := Vector2(cos(a1) * arch_r, eave_y + sin(a1) * arch_r)
			var mid := (p0 + p1) * 0.5
			var delta := p1 - p0
			var rot_z := atan2(delta.y, delta.x)
			# Longitudinal purlin along vault
			_add_mesh_box(wn, "Purlin_%s_%d" % [tag, s], Vector3(p0.x, p0.y, wlen * 0.5), Vector3(0.14, 0.16, wlen), Vector3(0.0, 0.0, rot_z), m_iron)
			# Glass vault pane strictly with cast_shadow = OFF
			var gl := _add_mesh_box(wn, "VaultGlass_%s_%d" % [tag, s], Vector3(mid.x, mid.y + 0.12, wlen * 0.5), Vector3(delta.length() + 0.04, 0.08, wlen), Vector3(0.0, 0.0, rot_z), m_glass)
			gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# 2m-spaced horizontal steel tie-grid bars at eave level (y = 11.5m)
		var gz := 2.0
		var gi := 0
		while gz < wlen:
			_add_mesh_box(wn, "GridTie_%s_%d" % [tag, gi], Vector3(0.0, eave_y + 0.05, gz), Vector3(8.0, 0.12, 0.14), Vector3.ZERO, m_iron)
			gz += 2.0
			gi += 1

		# Variant B: East wing deployed amber prism reflector bar under ridge
		if variant_mode == 1 and tag == "East":
			_add_mesh_box(wn, "EastPrismRail_VarB", Vector3(0.0, ridge_y - 0.55, wlen * 0.5), Vector3(0.45, 0.35, wlen - 2.0), Vector3.ZERO, m_prism_on)
			_add_mesh_box(wn, "EastPrismMount_VarB", Vector3(0.0, ridge_y - 0.25, wlen * 0.5), Vector3(0.65, 0.18, wlen - 2.0), Vector3.ZERO, m_brass)

		# Smooth invisible StaticBody3D anti-snag collision plane below curved vault roof (y = 14.9m)
		var sb := StaticBody3D.new()
		sb.name = "VaultSmoothClip_%s" % tag
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(8.0, 0.30, wlen)
		col.shape = bs
		col.position = Vector3(0.0, ridge_y - 0.45, wlen * 0.5)
		sb.add_child(col)
		wn.add_child(sb)

# ── 4. Central Octagonal Dome Drum + 8 Steel Ribs + D16 Oculus + Thermal Louvers

func _build_octagonal_dome_and_louvers(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_marble: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_glass: StandardMaterial3D,
	m_prism_on: StandardMaterial3D,
	m_prism_off: StandardMaterial3D
) -> void:
	var dome := Node3D.new()
	dome.name = "OctagonalDomeAndLouvers"
	dome.position = Vector3(20.0, 0.0, 20.0)
	root.add_child(dome)

	var drum_r := 7.8  # ~16m octagonal diameter (D16)
	var drum_chord := 2.0 * drum_r * sin(PI / 8.0) + 0.18

	# +12.0m solid 0.8m eave trough & octagonal drum (y = 11.5..13.5m)
	for i in 8:
		var ang := (float(i) + 0.5) * TAU / 8.0
		var rot := Vector3(0.0, -ang, 0.0)
		var dpos := Vector3(cos(ang) * drum_r, 12.5, sin(ang) * drum_r)
		_add_solid_box_rot(dome, "OctagonDrum_%d" % i, dpos, Vector3(0.80, 2.0, drum_chord), rot, m_stone)
		# +12.0m solid eave trough carrying thermal-expansion roller tracks
		var tpos := Vector3(cos(ang) * (drum_r - 0.45), 12.0, sin(ang) * (drum_r - 0.45))
		_add_solid_box_rot(dome, "EaveTrough_12m_%d" % i, tpos, Vector3(0.80, 0.55, drum_chord * 0.94), rot, m_marble)
		# Brass thermal-expansion roller rail on top of +12m eave trough
		_add_mesh_box(dome, "RollerTrack_%d" % i, tpos + Vector3(0.0, 0.34, 0.0), Vector3(0.18, 0.12, drum_chord * 0.90), rot, m_brass)

		# Thermal-expansion sliding roller louvers on +12m trough (variant-driven tilt!)
		# Variant A: 38 deg open; Variant B: 62 deg wide open; Variant C: 3 wings half-closed (12 deg), East open (50 deg)
		var is_east_face := (cos(ang) > 0.5)
		var louver_deg := 38.0
		if variant_mode == 1:
			louver_deg = 62.0
		elif variant_mode == 2:
			louver_deg = 50.0 if is_east_face else 12.0
		for lv in 3:
			var l_off := lerpf(-1.6, 1.6, float(lv) / 2.0)
			var tang := Vector3(-sin(ang), 0.0, cos(ang))
			var lpos := Vector3(cos(ang) * (drum_r - 0.65), 12.85, sin(ang) * (drum_r - 0.65)) + tang * l_off
			_add_mesh_box(dome, "ThermalLouver_%d_%d" % [i, lv], lpos, Vector3(0.72, 0.10, 1.35), Vector3(0.0, -ang, deg_to_rad(louver_deg)), m_iron)

	# 8 Converging Riveted Steel Dome Rib Arches (from r=7.8, y=13.5 up to AP_Oculus collar r=3.2, y=19.0m)
	var oculus_r := 3.2
	var rib_segs := 5
	for i in 8:
		var ang := float(i) * TAU / 8.0
		var rnode := Node3D.new()
		rnode.name = "DomeSteelRib_%d" % i
		rnode.rotation = Vector3(0.0, -ang, 0.0)
		dome.add_child(rnode)

		var is_cardinal_prism := (i % 2 == 0)
		var prism_active := (variant_mode == 1) and (i == 0)
		var p_mat := m_prism_on if prism_active else m_prism_off

		for s in rib_segs:
			var t0 := float(s) / float(rib_segs)
			var t1 := float(s + 1) / float(rib_segs)
			var a0 := lerpf(0.0, PI * 0.42, t0)
			var a1 := lerpf(0.0, PI * 0.42, t1)
			var p0 := Vector2(lerpf(drum_r, oculus_r, t0), 13.5 + sin(a0) / sin(PI * 0.42) * (dome_crown_y - 13.5))
			var p1 := Vector2(lerpf(drum_r, oculus_r, t1), 13.5 + sin(a1) / sin(PI * 0.42) * (dome_crown_y - 13.5))
			var mid := (p0 + p1) * 0.5
			var delta := p1 - p0
			var pitch := atan2(delta.y, -delta.x)
			_add_mesh_box(rnode, "RibSeg_%d" % s, Vector3(mid.x, mid.y, 0.0), Vector3(delta.length() + 0.10, 0.36, 0.28), Vector3(0.0, 0.0, -pitch), m_iron)
			if is_cardinal_prism and s >= 1 and s <= 3:
				_add_mesh_box(rnode, "AmberPrismGuide_%d" % s, Vector3(mid.x - 0.24, mid.y - 0.16, 0.0), Vector3(delta.length() * 0.90, 0.16, 0.18), Vector3(0.0, 0.0, -pitch), p_mat)

		# Sloped octagonal dome glazing gore panel (cast_shadow = OFF!)
		var g_ang := ang + PI / 8.0
		var g_r := (drum_r + oculus_r) * 0.5
		var g_w := 2.0 * g_r * sin(PI / 8.0)
		var g_mi := _add_mesh_box(dome, "DomeGlassGore_%d" % i, Vector3(cos(g_ang) * g_r, 16.4, sin(g_ang) * g_r), Vector3(5.6, 0.08, g_w), Vector3(0.0, -g_ang, 0.72), m_glass)
		g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Top AP_Oculus open skylight collar ring at y = 19.0m (leaves central D16/6.4m oculus open)
	var oc_chord := 2.0 * oculus_r * sin(PI / 8.0) + 0.12
	for i in 8:
		var ang := (float(i) + 0.5) * TAU / 8.0
		_add_mesh_box(dome, "OculusRing_%d" % i, Vector3(cos(ang) * oculus_r, dome_crown_y, sin(ang) * oculus_r), Vector3(0.42, 0.38, oc_chord), Vector3(0.0, -ang, 0.0), m_iron)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.set_meta(GENERATED_META, true)
	g.name = group_name
	add_child(g)
	return g

func _add_solid_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat_res: Material) -> Node3D:
	return _add_solid_box_rot(parent, node_name, pos, sz, Vector3.ZERO, mat_res)

func _add_solid_box_rot(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, rot: Vector3, mat_res: Material) -> Node3D:
	var mi := _add_mesh_box(parent, node_name, pos, sz, rot, mat_res)
	var sb := StaticBody3D.new()
	sb.name = node_name + "_Body"
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	mi.add_child(sb)
	return mi

func _add_mesh_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, rot: Vector3, mat_res: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi

func _add_mesh_cyl(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, rot: Vector3, mat_res: Material, segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = segs
	mi.mesh = c
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi
