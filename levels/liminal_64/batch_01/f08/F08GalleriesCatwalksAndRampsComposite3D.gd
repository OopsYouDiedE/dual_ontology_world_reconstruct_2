@tool
class_name F08GalleriesCatwalksAndRampsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F08 · 十字玻璃拱廊街（S02-02，40×40×20m）SA-05 多层挑廊、高空猫道与防软锁折坡复合构件：
## 1) E1(+4m) 连续悬挑铸铁回廊（四翼两侧挑出 1.6m + 中央八角环廊 + 四端 AP_Gallery(6×4) 衔接桥），
##    全配锚墙铸铁三角牛腿、锻铁栏杆与黄铜扶手。
## 2) E2(+8m) 橱窗上檐检修廊（宽 1.2m）+ 穹顶鼓座八角环道：四翼跨街 2.5m 可跳间隙，
##    跳边铺 22mm 卡拉拉大理石压顶，栏杆留 1.2m 维修缺口 + 缺球立柱亮断口（无黄漆路标）。
## 3) E3(+12m) 穹顶肋拱内圈检修环 + 热胀天窗清扫栈道（视觉 0.60m 窄梁，BoxShape3D 碰撞宽 1.15m）。
## 4) 四翼末端对称藏匿 4 组 23.0 deg 静态检修折坡（E0 <-> E1 <-> E2 全标高防软锁回环，平滑 Clip 碰撞）。
## 所有可走 StaticBody3D 均加入 "walkable" 组，全用 F08Materials 材质，零占位。

const F08Materials := preload("res://levels/liminal_64/batch_01/f08/F08Materials.gd")

const HALL_CENTER: Vector3 = Vector3(20.0, 0.0, 20.0)
const STREET_MIN: float = 16.0
const STREET_MAX: float = 24.0

@export_enum("A_Canonical", "B_EastPrismAndSouthSluice", "C_AxiomSymmetryLock") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(40.0, 0.0, 0.0)),
		to_plan(Vector3(40.0, 0.0, 40.0)),
		to_plan(Vector3(0.0, 0.0, 40.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F08GalleriesCatwalksAndRampsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_iron := F08Materials.riveted_iron()
	var m_terrazzo := F08Materials.dark_terrazzo()
	var m_marble := F08Materials.carrara_marble()
	var m_brass := F08Materials.brass_porcelain()
	var m_bronze := F08Materials.dark_bronze_walnut()
	var m_limestone := F08Materials.warm_limestone()
	var m_globe := F08Materials.gaslight_globe()
	var m_prism := F08Materials.amber_prism_glow(variant_mode == 1)
	var m_canal := F08Materials.canal_water()
	var m_fog_glass := F08Materials.fogged_glass()

	# ── 1. E1 (+4.0m) continuous cantilevered cast-iron galleries + octagon ring + AP_Gallery(6x4) end bridges ──
	_build_e1_cantilever_galleries(root, m_terrazzo, m_iron, m_marble, m_brass, m_bronze, m_globe)

	# ── 2. E2 (+8.0m) upper-cornice 1.2m galleries + dome drum octagon + 2.5m jump gaps & marble wayfinding ──
	_build_e2_cornice_galleries_and_jumps(root, m_iron, m_marble, m_brass, m_limestone)

	# ── 3. E3 (+12.0m) dome-rib inner ring + thermal skylight cleaning catwalks (0.60m vis / 1.15m col) ──
	_build_e3_skylight_catwalks(root, m_iron, m_marble, m_brass, m_prism)

	# ── 4. Four symmetric concealed 23.0 deg static switchback ramps (E0 <-> E1 <-> E2 anti-softlock) ──
	_build_four_wing_switchback_ramps(root, m_terrazzo, m_iron, m_marble, m_brass)

	# ── 5. Variant-specific architectural features ──
	if variant_mode == 1:
		_build_variant_b_east_prism_and_south_canal(root, m_iron, m_marble, m_brass, m_prism, m_canal)
	elif variant_mode == 2:
		_build_variant_c_symmetry_lock(root, m_iron, m_fog_glass, m_bronze)


# ==============================================================================
# 1. E1 (+4.0m) CONTINUOUS CANTILEVERED CAST-IRON GALLERIES + OCTAGON RING
# ==============================================================================
func _build_e1_cantilever_galleries(
	parent: Node3D,
	m_terrazzo: Material,
	m_iron: Material,
	m_marble: Material,
	m_brass: Material,
	m_bronze: Material,
	m_globe: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E1_CantileverCastIronGalleries"
	parent.add_child(grp)

	var y_e1: float = 4.0
	var proj_w: float = 1.6
	var slab_t: float = 0.44

	# Build 4 cruciform wings rotated by 0, 90, 180, 270 deg around (20, 0, 20)
	var wing_names: Array[String] = ["North", "East", "South", "West"]
	for wi in range(4):
		var wnode := Node3D.new()
		wnode.name = "E1_Wing_%s" % wing_names[wi]
		wnode.position = HALL_CENTER
		wnode.rotation = Vector3(0.0, float(wi) * PI * 0.5, 0.0)
		grp.add_child(wnode)

		# Wing runs along local -Z from z = -7.0 (octagon edge) to z = -19.2 (outer portal)
		var z_near: float = -7.0
		var z_far: float = -19.2
		var wing_len: float = absf(z_far - z_near)
		var z_mid: float = 0.5 * (z_near + z_far)

		for sx: float in [-1.0, 1.0]:
			var stag := "R" if sx > 0.0 else "L"
			var x_wall: float = sx * 4.0
			var x_edge: float = sx * (4.0 - proj_w)
			var xc: float = 0.5 * (x_wall + x_edge)
			var dir_in := Vector3(-sx, 0.0, 0.0)

			# Walkable deck + riveted iron under-shell + Carrara edge trim + walkable collider
			_add_box_mesh(wnode, "Deck_%s" % stag, Vector3(xc, y_e1 - 0.08, z_mid), Vector3(proj_w, 0.16, wing_len), Vector3.ZERO, m_terrazzo)
			_add_box_mesh(wnode, "IronShell_%s" % stag, Vector3(xc, y_e1 - 0.30, z_mid), Vector3(proj_w - 0.06, 0.28, wing_len), Vector3.ZERO, m_iron)
			_add_box_mesh(wnode, "MarbleTrim_%s" % stag, Vector3(x_edge + sx * 0.08, y_e1 + 0.015, z_mid), Vector3(0.16, 0.04, wing_len), Vector3.ZERO, m_marble, false)
			_add_walkable_box(wnode, "Col_E1_%s" % stag, Vector3(xc, y_e1 - slab_t * 0.5, z_mid), Vector3(proj_w, slab_t, wing_len), Vector3.ZERO)

			# Cast-iron triangular wall corbels every 4.0m (matching 4m pilaster bay spacing)
			for zb in [-8.0, -12.0, -16.0, -19.0]:
				_add_local_corbel(wnode, "Corbel_%s_%d" % [stag, abs(int(zb))], Vector3(x_wall, y_e1 - slab_t, zb), dir_in, proj_w - 0.12, 1.45, m_iron)

			# Wrought-iron balustrade + brass handrail + brass sphere finials
			_add_ornate_railing(wnode, "Rail_%s" % stag, Vector3(x_edge + sx * 0.08, y_e1, z_near), Vector3(x_edge + sx * 0.08, y_e1, z_far + 1.6), m_iron, m_brass, m_bronze, true)

		# AP_Gallery(6x4) end connector cross-bridge at wing endpoint (x: -3.0..+3.0, z: -19.4..-17.6)
		_add_box_mesh(wnode, "EndGalleryBridge_Deck", Vector3(0.0, y_e1 - 0.08, -18.5), Vector3(6.0, 0.16, 1.8), Vector3.ZERO, m_terrazzo)
		_add_box_mesh(wnode, "EndGalleryBridge_Iron", Vector3(0.0, y_e1 - 0.30, -18.5), Vector3(6.0, 0.28, 1.72), Vector3.ZERO, m_iron)
		_add_walkable_box(wnode, "Col_EndGalleryBridge", Vector3(0.0, y_e1 - slab_t * 0.5, -18.5), Vector3(6.0, slab_t, 1.8), Vector3.ZERO)
		_add_ornate_railing(wnode, "EndBridgeRail", Vector3(-2.4, y_e1, -17.66), Vector3(2.4, y_e1, -17.66), m_iron, m_brass, m_bronze, true)
		_add_box_mesh(wnode, "EndGlobeLamp", Vector3(0.0, y_e1 - 0.85, -18.5), Vector3(0.42, 0.42, 0.42), Vector3.ZERO, m_globe, false)

	# Central octagonal ring gallery around (20, 4.0, 20), r_in = 5.4m, r_out = 7.2m
	_build_octagon_ring(grp, "E1_CentralOctagonRing", y_e1, 5.4, 7.2, slab_t, true, m_terrazzo, m_iron, m_marble, m_brass, m_bronze)


# ==============================================================================
# 2. E2 (+8.0m) UPPER-CORNICE 1.2m GALLERIES + 2.5m JUMP GAPS & MARBLE WAYFINDING
# ==============================================================================
func _build_e2_cornice_galleries_and_jumps(
	parent: Node3D,
	m_iron: Material,
	m_marble: Material,
	m_brass: Material,
	m_limestone: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E2_CorniceGalleriesAndJumpSpurs"
	parent.add_child(grp)

	var y_e2: float = 8.0
	var gal_w: float = 1.2
	var slab_t: float = 0.40

	var wing_names: Array[String] = ["North", "East", "South", "West"]
	for wi in range(4):
		var wnode := Node3D.new()
		wnode.name = "E2_Wing_%s" % wing_names[wi]
		wnode.position = HALL_CENTER
		wnode.rotation = Vector3(0.0, float(wi) * PI * 0.5, 0.0)
		grp.add_child(wnode)

		var z_near: float = -7.2
		var z_far: float = -19.2
		var wing_len: float = absf(z_far - z_near)
		var z_mid: float = 0.5 * (z_near + z_far)
		var z_jump: float = -12.0  # Mid-wing cross-street 2.5m jumpable gap!

		for sx: float in [-1.0, 1.0]:
			var stag := "R" if sx > 0.0 else "L"
			var x_wall: float = sx * 4.0
			var x_edge: float = sx * (4.0 - gal_w)
			var xc: float = 0.5 * (x_wall + x_edge)
			var dir_in := Vector3(-sx, 0.0, 0.0)

			# Main 1.2m cornice inspection walkway
			_add_box_mesh(wnode, "E2Deck_%s" % stag, Vector3(xc, y_e2 - 0.20, z_mid), Vector3(gal_w, slab_t, wing_len), Vector3.ZERO, m_iron)
			_add_box_mesh(wnode, "E2MarbleLip_%s" % stag, Vector3(x_edge + sx * 0.08, y_e2 + 0.015, z_mid), Vector3(0.16, 0.04, wing_len), Vector3.ZERO, m_marble, false)
			_add_walkable_box(wnode, "Col_E2Deck_%s" % stag, Vector3(xc, y_e2 - 0.20, z_mid), Vector3(gal_w, slab_t, wing_len), Vector3.ZERO)

			# Corbels every 4m into limestone cornice
			for zb in [-8.0, -12.0, -16.0, -19.0]:
				_add_local_corbel(wnode, "E2Corbel_%s_%d" % [stag, abs(int(zb))], Vector3(x_wall, y_e2 - slab_t, zb), dir_in, gal_w - 0.10, 1.25, m_limestone)

			# Split railing leaving an exact 1.2m maintenance gap at z_jump (-12.6 .. -11.4)
			# Normal railing segments have brass sphere finials; gap-flanking posts OMIT spheres
			# and show bright Carrara marble top bevels (0.5s no-yellow-paint wayfinding!)
			_add_ornate_railing(wnode, "E2RailA_%s" % stag, Vector3(x_edge + sx * 0.08, y_e2, z_near), Vector3(x_edge + sx * 0.08, y_e2, z_jump + 0.6), m_iron, m_brass, m_iron, true)
			_add_ornate_railing(wnode, "E2RailB_%s" % stag, Vector3(x_edge + sx * 0.08, y_e2, z_jump - 0.6), Vector3(x_edge + sx * 0.08, y_e2, z_far), m_iron, m_brass, m_iron, true)

			# Ball-less bright-fractured stanchion posts flanking the 1.2m gap
			for z_post: float in [z_jump + 0.6, z_jump - 0.6]:
				var pt := Vector3(x_edge + sx * 0.08, y_e2, z_post)
				_add_box_mesh(wnode, "BrokenPost_%s_%d" % [stag, abs(int(z_post * 10))], pt + Vector3(0.0, 0.50, 0.0), Vector3(0.11, 1.00, 0.11), Vector3.ZERO, m_iron)
				_add_box_mesh(wnode, "BrokenPostCap_%s_%d" % [stag, abs(int(z_post * 10))], pt + Vector3(0.0, 1.03, 0.0), Vector3(0.14, 0.06, 0.14), Vector3.ZERO, m_marble, false)

			# Opposing cantilevered jump piers leaving exact 2.5m gap (x: -1.25 .. +1.25)
			# Each spur projects from x_edge (2.8) inward to x = 1.25 (spur length = 1.55m, width = 1.4m)
			var spur_len: float = 1.55
			var x_spur_mid: float = sx * (1.25 + spur_len * 0.5)
			_add_box_mesh(wnode, "JumpSpur_%s" % stag, Vector3(x_spur_mid, y_e2 - 0.18, z_jump), Vector3(spur_len, 0.36, 1.4), Vector3.ZERO, m_iron)
			# 22mm bright Carrara marble jump-edge coping (L=78)
			_add_box_mesh(wnode, "JumpMarbleCoping_%s" % stag, Vector3(sx * 1.36, y_e2 + 0.02, z_jump), Vector3(0.24, 0.05, 1.44), Vector3.ZERO, m_marble, false)
			_add_walkable_box(wnode, "Col_JumpSpur_%s" % stag, Vector3(x_spur_mid, y_e2 - 0.18, z_jump), Vector3(spur_len, 0.36, 1.4), Vector3.ZERO)
			# Heavy diagonal knee-brace under jump spur back to limestone wall
			_add_strut_between(wnode, "JumpBrace_%s" % stag, Vector3(x_wall, y_e2 - 1.9, z_jump), Vector3(sx * 1.45, y_e2 - 0.32, z_jump), 0.18, 0.18, m_iron)

	# Dome drum octagonal ring at E2 (+8.0m), r_in = 6.2m, r_out = 7.4m
	_build_octagon_ring(grp, "E2_DomeDrumOctagon", y_e2, 6.2, 7.4, slab_t, true, m_iron, m_iron, m_marble, m_brass, m_iron)


# ==============================================================================
# 3. E3 (+12.0m) DOME RIB RING + SKYLIGHT CLEANING CATWALKS (0.60m VIS / 1.15m COL)
# ==============================================================================
func _build_e3_skylight_catwalks(
	parent: Node3D,
	m_iron: Material,
	m_marble: Material,
	m_brass: Material,
	m_prism: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E3_DomeRingAndSkylightCatwalks"
	parent.add_child(grp)

	var y_e3: float = 12.0
	var vis_w: float = 0.60
	var col_w: float = 1.15  # Widened collision prevents falling/snagging on narrow roof beams!

	# Central octagonal dome-rib inner inspection ring (r_mid = 6.9m, 0.60m visual / 1.15m collision)
	var d_a: float = TAU / 8.0
	var r_mid: float = 6.9
	for i in range(8):
		var a0: float = float(i) * d_a + d_a * 0.5
		var a1: float = float(i + 1) * d_a + d_a * 0.5
		var am: float = 0.5 * (a0 + a1)
		var chord: float = 2.0 * r_mid * sin(d_a * 0.5) * 1.04
		var p_m := HALL_CENTER + Vector3(cos(am) * r_mid, y_e3 - 0.15, sin(am) * r_mid)
		var rot := Vector3(0.0, -am, 0.0)
		_add_box_mesh(grp, "E3OctBeam_%d" % i, p_m, Vector3(vis_w, 0.30, chord), rot, m_iron)
		_add_box_mesh(grp, "E3OctTrim_%d" % i, p_m + Vector3(0.0, 0.17, 0.0), Vector3(vis_w + 0.04, 0.04, chord), rot, m_marble, false)
		_add_walkable_box(grp, "Col_E3Oct_%d" % i, p_m, Vector3(col_w, 0.32, chord), rot)
		# Vertical hanger rod up to +16.5m dome rib + amber prism guide strip
		_add_box_mesh(grp, "E3DomeHanger_%d" % i, p_m + Vector3(0.0, 2.4, 0.0), Vector3(0.10, 4.6, 0.10), rot, m_iron)
		_add_box_mesh(grp, "E3AmberPrism_%d" % i, p_m + Vector3(0.0, 1.0, 0.0), Vector3(0.08, 0.14, chord * 0.65), rot, m_prism, false)

	# Four wing thermal-expansion skylight cleaning catwalks along cruciform centerlines
	var wing_names: Array[String] = ["North", "East", "South", "West"]
	for wi in range(4):
		var wnode := Node3D.new()
		wnode.name = "E3_SkylightCatwalk_%s" % wing_names[wi]
		wnode.position = HALL_CENTER
		wnode.rotation = Vector3(0.0, float(wi) * PI * 0.5, 0.0)
		grp.add_child(wnode)

		var z_len: float = 11.4
		var z_mid: float = -12.8
		# 0.60m narrow visual steel beam + 1.15m wide walkable BoxShape3D collision
		_add_box_mesh(wnode, "NarrowBeam", Vector3(0.0, y_e3 - 0.15, z_mid), Vector3(vis_w, 0.30, z_len), Vector3.ZERO, m_iron)
		_add_box_mesh(wnode, "BeamCap", Vector3(0.0, y_e3 + 0.02, z_mid), Vector3(vis_w + 0.04, 0.04, z_len), Vector3.ZERO, m_marble, false)
		_add_walkable_box(wnode, "Col_SkylightCatwalk", Vector3(0.0, y_e3 - 0.16, z_mid), Vector3(col_w, 0.32, z_len), Vector3.ZERO)
		# Overhead suspension hangers & sway braces to +15.5m arch crown
		for zh in [-8.0, -12.0, -16.0]:
			_add_box_mesh(wnode, "CrownHanger_%d" % abs(int(zh)), Vector3(0.0, y_e3 + 1.85, zh), Vector3(0.10, 3.6, 0.10), Vector3.ZERO, m_iron)
			_add_strut_between(wnode, "SwayBraceL_%d" % abs(int(zh)), Vector3(-3.8, y_e3 - 0.4, zh), Vector3(-0.30, y_e3 - 0.15, zh), 0.10, 0.10, m_iron)
			_add_strut_between(wnode, "SwayBraceR_%d" % abs(int(zh)), Vector3(3.8, y_e3 - 0.4, zh), Vector3(0.30, y_e3 - 0.15, zh), 0.10, 0.10, m_iron)
		# Brass safety guide wire along skylight catwalk
		_add_strut_between(wnode, "BrassSafetyRail", Vector3(0.32, y_e3 + 0.95, -7.2), Vector3(0.32, y_e3 + 0.95, -18.4), 0.04, 0.04, m_brass)


# ==============================================================================
# 4. FOUR SYMMETRIC CONCEALED 23.0 DEG SWITCHBACK RAMPS (E0 <-> E1 <-> E2)
# ==============================================================================
func _build_four_wing_switchback_ramps(
	parent: Node3D,
	m_terrazzo: Material,
	m_iron: Material,
	m_marble: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "FourWingConcealedSwitchbackRamps_23deg"
	parent.add_child(grp)

	# 4 symmetric maintenance stair-ramps tucked inside the 4 wing-end service alcoves:
	# Each flight: dy = 4.0m, horizontal run = 9.42m -> atan2(4.0, 9.42) = 23.01 deg <= 28 deg!
	var wing_names: Array[String] = ["North", "East", "South", "West"]
	for wi in range(4):
		var wnode := Node3D.new()
		wnode.name = "Switchback_%s" % wing_names[wi]
		wnode.position = HALL_CENTER
		wnode.rotation = Vector3(0.0, float(wi) * PI * 0.5, 0.0)
		grp.add_child(wnode)

		# Concealed behind West/Left triumphal arch pier (x = -4.9, z: -18.8 <-> -9.38)
		var xr: float = -4.9
		var rw: float = 1.4
		# Flight 1: E0 (0.0m) -> E1 (+4.0m)
		_build_ramp_flight(wnode, "Flight_E0_to_E1", Vector3(xr, 0.0, -18.8), Vector3(xr, 4.0, -9.38), rw, m_terrazzo, m_iron, m_marble, m_brass)
		# Mid landing connecting into E1 gallery at z = -8.6
		_add_box_mesh(wnode, "Land_E1", Vector3(-4.6, 3.82, -8.6), Vector3(2.2, 0.36, 1.8), Vector3.ZERO, m_terrazzo)
		_add_walkable_box(wnode, "Col_Land_E1", Vector3(-4.6, 3.82, -8.6), Vector3(2.2, 0.36, 1.8), Vector3.ZERO)
		# Flight 2: E1 (+4.0m) -> E2 (+8.0m) returning toward wing end
		_build_ramp_flight(wnode, "Flight_E1_to_E2", Vector3(xr, 4.0, -9.38), Vector3(xr, 8.0, -18.8), rw, m_terrazzo, m_iron, m_marble, m_brass)
		# Top landing connecting into E2 cornice gallery at z = -19.0
		_add_box_mesh(wnode, "Land_E2", Vector3(-4.6, 7.82, -19.0), Vector3(2.2, 0.36, 1.6), Vector3.ZERO, m_terrazzo)
		_add_walkable_box(wnode, "Col_Land_E2", Vector3(-4.6, 7.82, -19.0), Vector3(2.2, 0.36, 1.6), Vector3.ZERO)


func _build_ramp_flight(
	parent: Node3D,
	fname: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	m_terrazzo: Material,
	m_iron: Material,
	m_marble: Material,
	m_brass: Material
) -> void:
	var fnode := Node3D.new()
	fnode.name = fname
	parent.add_child(fnode)

	var steps: int = 20
	var dz: float = (p1.z - p0.z) / float(steps)
	for i in range(steps):
		var zt: float = p0.z + (float(i) + 0.5) * dz
		var yt: float = lerpf(p0.y, p1.y, float(i + 1) / float(steps))
		_add_box_mesh(fnode, "Tread_%02d" % i, Vector3(p0.x, yt - 0.04, zt), Vector3(width - 0.10, 0.08, absf(dz) + 0.04), Vector3.ZERO, m_terrazzo)
		_add_box_mesh(fnode, "Nose_%02d" % i, Vector3(p0.x, yt - 0.015, zt - signf(dz) * absf(dz) * 0.44), Vector3(width - 0.14, 0.03, 0.06), Vector3.ZERO, m_marble, false)

	for sx: float in [-width * 0.48, width * 0.48]:
		var stag := "R" if sx > 0.0 else "L"
		_add_strut_between(fnode, "Stringer_%s" % stag, p0 + Vector3(sx, -0.14, 0.0), p1 + Vector3(sx, -0.14, 0.0), 0.28, 0.09, m_iron)
		_add_strut_between(fnode, "Handrail_%s" % stag, p0 + Vector3(sx, 1.02, 0.0), p1 + Vector3(sx, 1.02, 0.0), 0.05, 0.06, m_brass)

	var pm := 0.5 * (p0 + p1)
	_add_box_mesh(fnode, "MidCol", Vector3(pm.x, p0.y + 0.9, pm.z), Vector3(0.18, 1.8, 0.18), Vector3.ZERO, m_iron)
	# Smooth <= 28 deg (23.01 deg) walkable ramp Clip collider
	_add_walkable_ramp_between(fnode, "Col_RampClip", p0 + Vector3(0.0, -0.14, 0.0), p1 + Vector3(0.0, -0.14, 0.0), width, 0.26)


# ==============================================================================
# 5. VARIANT B & C ARCHITECTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_east_prism_and_south_canal(
	parent: Node3D,
	m_iron: Material,
	m_marble: Material,
	m_brass: Material,
	m_prism: Material,
	m_canal: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_EastPrismAndSouthCanal"
	parent.add_child(grp)

	# East wing hidden prism alcove bridge at E1 (+4.0m)
	_add_box_mesh(grp, "EastPrismBridge_Deck", Vector3(32.0, 3.84, 20.0), Vector3(2.4, 0.32, 4.8), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "EastPrismBridge_Glow", Vector3(32.0, 4.04, 20.0), Vector3(2.44, 0.06, 0.36), Vector3.ZERO, m_prism, false)
	_add_walkable_box(grp, "Col_EastPrismBridge", Vector3(32.0, 3.84, 20.0), Vector3(2.4, 0.32, 4.8), Vector3.ZERO)
	# South wing under-glass canal walkway (y = -2.4m) + reflective canal water
	_add_box_mesh(grp, "SouthCanalWater", Vector3(20.0, -3.1, 32.0), Vector3(6.4, 0.14, 14.0), Vector3.ZERO, m_canal, false)
	_add_box_mesh(grp, "SouthCanalWalk", Vector3(17.6, -2.55, 32.0), Vector3(1.4, 0.30, 14.0), Vector3.ZERO, m_marble)
	_add_walkable_box(grp, "Col_SouthCanalWalk", Vector3(17.6, -2.55, 32.0), Vector3(1.4, 0.30, 14.0), Vector3.ZERO)
	_add_strut_between(grp, "SouthCanalRail", Vector3(18.25, -1.45, 25.2), Vector3(18.25, -1.45, 38.8), 0.05, 0.06, m_brass)


func _build_variant_c_symmetry_lock(
	parent: Node3D,
	m_iron: Material,
	m_fog_glass: Material,
	m_bronze: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_AxiomSymmetryLock"
	parent.add_child(grp)

	# Fogged shopfront anomaly glazing along North & West E1 galleries
	_add_box_mesh(grp, "AnomalyFogGlass_N", Vector3(16.08, 5.8, 8.0), Vector3(0.10, 3.4, 11.0), Vector3.ZERO, m_fog_glass, false)
	_add_box_mesh(grp, "AnomalyFogGlass_W", Vector3(8.0, 5.8, 16.08), Vector3(11.0, 3.4, 0.10), Vector3.ZERO, m_fog_glass, false)
	# Symmetric wrought-iron lock-gate grilles across North/South E2 jump gaps (concealed 23 deg ramps stay open)
	for z_g in [8.0, 32.0]:
		_add_box_mesh(grp, "SymLockGate_%d" % int(z_g), Vector3(20.0, 9.0, z_g), Vector3(2.6, 2.0, 0.14), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "SymLockFrame_%d" % int(z_g), Vector3(20.0, 10.05, z_g), Vector3(2.8, 0.16, 0.24), Vector3.ZERO, m_bronze)


# ==============================================================================
# OCTAGON RING, ORNATE RAILING & GEOMETRY HELPERS
# ==============================================================================
func _build_octagon_ring(
	parent: Node3D,
	rname: String,
	y_top: float,
	r_in: float,
	r_out: float,
	slab_t: float,
	with_rails: bool,
	m_deck: Material,
	m_iron: Material,
	m_marble: Material,
	m_brass: Material,
	m_bronze: Material
) -> void:
	var grp := Node3D.new()
	grp.name = rname
	parent.add_child(grp)

	var d_a: float = TAU / 8.0
	var r_mid: float = 0.5 * (r_in + r_out)
	var rad_w: float = r_out - r_in
	for i in range(8):
		# Diagonal corner segments connect the 4 cruciform wings into a continuous octagon
		var a0: float = float(i) * d_a + d_a * 0.5
		var a1: float = float(i + 1) * d_a + d_a * 0.5
		var am: float = 0.5 * (a0 + a1)
		var chord: float = 2.0 * r_mid * sin(d_a * 0.5) * 1.06
		var pm := HALL_CENTER + Vector3(cos(am) * r_mid, y_top - slab_t * 0.5, sin(am) * r_mid)
		var rot := Vector3(0.0, -am, 0.0)
		_add_box_mesh(grp, "OctSeg_%d" % i, pm, Vector3(rad_w, slab_t, chord), rot, m_deck)
		var p_edge := HALL_CENTER + Vector3(cos(am) * (r_in + 0.08), y_top + 0.015, sin(am) * (r_in + 0.08))
		_add_box_mesh(grp, "OctEdge_%d" % i, p_edge, Vector3(0.16, 0.04, chord), rot, m_marble, false)
		_add_walkable_box(grp, "Col_OctSeg_%d" % i, pm, Vector3(rad_w, slab_t, chord), rot)
		# Diagonal corbel under each octagon segment
		var dir_in := Vector3(-cos(am), 0.0, -sin(am))
		var p_wall := HALL_CENTER + Vector3(cos(am) * r_out, y_top - slab_t, sin(am) * r_out)
		_add_local_corbel(grp, "OctCorbel_%d" % i, p_wall, dir_in, rad_w - 0.12, 1.4, m_iron)

		if with_rails:
			var p0 := HALL_CENTER + Vector3(cos(a0) * (r_in + 0.08), y_top, sin(a0) * (r_in + 0.08))
			var p1 := HALL_CENTER + Vector3(cos(a1) * (r_in + 0.08), y_top, sin(a1) * (r_in + 0.08))
			_add_ornate_railing(grp, "OctRail_%d" % i, p0, p1, m_iron, m_brass, m_bronze, true)


func _add_ornate_railing(
	parent: Node3D,
	rname: String,
	p0: Vector3,
	p1: Vector3,
	m_iron: Material,
	m_brass: Material,
	m_finial: Material,
	with_spheres: bool
) -> void:
	var rail_h: float = 1.05
	var length: float = p0.distance_to(p1)
	if length < 0.25:
		return
	var posts: int = maxi(2, int(ceil(length / 2.2)) + 1)
	for i in range(posts):
		var pt := p0.lerp(p1, float(i) / float(posts - 1))
		_add_box_mesh(parent, "%s_P%d" % [rname, i], pt + Vector3(0.0, rail_h * 0.5, 0.0), Vector3(0.08, rail_h, 0.08), Vector3.ZERO, m_iron)
		if with_spheres:
			var sm := SphereMesh.new()
			sm.radius = 0.075
			sm.height = 0.15
			var mi := MeshInstance3D.new()
			mi.name = "%s_Ball%d" % [rname, i]
			mi.mesh = sm
			mi.position = pt + Vector3(0.0, rail_h + 0.08, 0.0)
			mi.material_override = m_finial
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
	_add_strut_between(parent, rname + "_TopBrass", p0 + Vector3(0.0, rail_h, 0.0), p1 + Vector3(0.0, rail_h, 0.0), 0.06, 0.07, m_brass)
	_add_strut_between(parent, rname + "_MidBar", p0 + Vector3(0.0, rail_h * 0.52, 0.0), p1 + Vector3(0.0, rail_h * 0.52, 0.0), 0.04, 0.04, m_iron)


func _add_local_corbel(
	parent: Node3D,
	cname: String,
	wall_origin: Vector3,
	inward_dir: Vector3,
	reach: float,
	drop_h: float,
	mat: Material
) -> void:
	var dir := inward_dir.normalized()
	var p_top := wall_origin + dir * 0.08
	var p_bot := p_top + Vector3(0.0, -drop_h, 0.0)
	var p_tip := wall_origin + dir * reach + Vector3(0.0, -0.10, 0.0)
	_add_strut_between(parent, cname + "_Plate", p_top, p_bot, 0.18, 0.24, mat)
	_add_strut_between(parent, cname + "_Diag", p_bot + Vector3(0.0, 0.14, 0.0), p_tip, 0.16, 0.18, mat)


func _add_box_mesh(
	parent: Node3D,
	bname: String,
	pos: Vector3,
	sz: Vector3,
	rot: Vector3,
	mat: Material,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = bname
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_strut_between(
	parent: Node3D,
	sname: String,
	p0: Vector3,
	p1: Vector3,
	thick_y: float,
	thick_x: float,
	mat: Material
) -> MeshInstance3D:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return null
	var mi := MeshInstance3D.new()
	mi.name = sname
	var bm := BoxMesh.new()
	bm.size = Vector3(thick_x, thick_y, length)
	mi.mesh = bm
	mi.material_override = mat
	mi.position = 0.5 * (p0 + p1)
	var dir := diff / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	mi.basis = Basis.looking_at(dir, up)
	parent.add_child(mi)
	return mi


func _add_walkable_box(
	parent: Node3D,
	cname: String,
	pos: Vector3,
	sz: Vector3,
	rot: Vector3
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = pos
	sb.rotation = rot
	sb.add_to_group(&"walkable")
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _add_walkable_ramp_between(
	parent: Node3D,
	cname: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	thickness: float
) -> StaticBody3D:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return null
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = 0.5 * (p0 + p1)
	sb.add_to_group(&"walkable")
	var dir := diff / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	sb.basis = Basis.looking_at(dir, up)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, thickness, length + 0.14)
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb
