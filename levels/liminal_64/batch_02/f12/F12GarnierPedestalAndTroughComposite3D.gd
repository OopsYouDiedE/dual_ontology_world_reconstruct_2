@tool
class_name F12GarnierPedestalAndTroughComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F12 · 尼斯天文台浮式旋转穹顶（S10-06，28×28×24m）加尼叶方石基座与氯化镁盐水浮槽外壳复合构件：
## 1) 加尼叶式 1.2m 厚方石拱券基座（y=-4..8m，4m 距古典壁柱与方转圆双层石砌檐口），精准留出：
##    S/E0 AP_Gallery(6×4)、E,W/E1 AP_Door(2.4×3.2)、N/E2 AP_Gallery(6×4)
## 2) 中心独立 4×4m 隔震石墩（x∈[12..16], z∈[12..16], y∈[-4..10]，贯穿地下恒温钟室直承望远镜）
## 3) E1–E2(y=4..8m) 环形氯化镁盐水浮槽（中心半径 R=11.0m，宽 1.6m，壁厚 0.8m，内壁刻 2.4m 浮起线红标，
##    槽底埋防沉网格等效深 0.4m，旋转穹顶与浮槽间设 0.6m 静态环形防坠碰撞壁，每 90° 设 22° 上岸斜坡返 E1）
## 4) OccluderInstance3D 仅锚定方基座厚外墙与底层隔墙（旋穹与浮槽禁遮挡）

const F12Mats := preload("res://levels/liminal_64/batch_02/f12/F12Materials.gd")

## Trough wall segments (24 x 15 deg) opened as corner doorways: each of the four concealed corner ramps lands on the
## E1 outer walk at one of them (tier E0->E1 arrives) and leaves it again at the other (tier E1->E2 departs).
## Per corner NW / NE / SE / SW: arrival + departure segment (mirror pairs about the corner diagonal).
const CORNER_DOOR_SEGS: Array[int] = [13, 17, 19, 23, 1, 5, 7, 11]

@export_enum("A_Canonical", "B_BrineFloatOpticAlign", "C_DrySumpSaltRime") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("Pedestal & Trough Geometry")
@export var footprint_size: float = 28.0:
	set(v):
		footprint_size = maxf(24.0, v)
		shape_changed()
@export var center_xz: Vector2 = Vector2(14.0, 14.0):
	set(v):
		center_xz = v
		shape_changed()
@export var trough_center_radius: float = 11.0:
	set(v):
		trough_center_radius = clampf(v, 9.0, 12.2)
		shape_changed()
@export var base_y: float = -4.0:
	set(v):
		base_y = v
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [footprint_size, center_xz, trough_center_radius, base_y]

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

	var m_stone := F12Mats.garnier_limestone()
	var m_coping := F12Mats.pale_granite_coping()
	var m_basalt := F12Mats.basalt_floor()
	var m_steel := F12Mats.dark_steel_blue_dome()
	var m_brass := F12Mats.brass_equatorial()
	var m_azim := F12Mats.porcelain_azimuth()
	var m_red := F12Mats.red_float_line()
	var m_brine := F12Mats.brine_water()
	var m_salt := F12Mats.salt_rime_crust()

	var root := _make_group("F12GarnierPedestalAndTroughRoot")
	_build_garnier_square_pedestal(root, m_stone, m_coping, m_basalt, m_brass)
	_build_central_isolation_pier(root, m_stone, m_coping, m_brass, m_azim)
	_build_brine_float_trough(root, m_stone, m_coping, m_basalt, m_steel, m_red, m_azim, m_brine, m_salt)

# ── 1. Garnier 1.2m Thick Square Arched Pedestal (y=-4..8m) + Square-to-Circle Cornice

func _build_garnier_square_pedestal(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_basalt: StandardMaterial3D,
	m_brass: StandardMaterial3D
) -> void:
	var ped := Node3D.new()
	ped.name = "GarnierSquarePedestal"
	root.add_child(ped)

	var sz := footprint_size  # 28.0m
	var wt := 1.2

	# Solid E-1 (-4.0m) constant-temperature clock-vault floor slab
	_add_solid_box(ped, "ClockVaultFloorSlab", Vector3(sz * 0.5, base_y - 0.30, sz * 0.5), Vector3(sz, 0.60, sz), m_basalt)

	# Four E-1 lower interior masonry partition piers around central clock vault (with OccluderInstance3D)
	for px: float in [6.5, 21.5]:
		for pz: float in [6.5, 21.5]:
			_add_solid_box(ped, "VaultPier_%d_%d" % [int(px), int(pz)], Vector3(px, -2.0, pz), Vector3(2.2, 4.0, 2.2), m_stone)
			_add_occluder(ped, "VaultPierOcc_%d_%d" % [int(px), int(pz)], Vector3(px, -2.0, pz), Vector3(2.0, 3.8, 2.0))

	# South wall (z = 27.4): E0 AP_Gallery(6x4) open at x in [11..17], y in [0..3.6]
	_add_solid_box(ped, "WallS_Em1", Vector3(sz * 0.5, -2.0, sz - wt * 0.5), Vector3(sz, 4.0, wt), m_stone)
	_add_solid_box(ped, "WallS_E0_W", Vector3(5.5, 2.0, sz - wt * 0.5), Vector3(11.0, 4.0, wt), m_stone)
	_add_solid_box(ped, "WallS_E0_E", Vector3(22.5, 2.0, sz - wt * 0.5), Vector3(11.0, 4.0, wt), m_stone)
	_add_solid_box(ped, "WallS_E0_Head", Vector3(14.0, 3.8, sz - wt * 0.5), Vector3(6.0, 0.4, wt), m_stone)
	_add_solid_box(ped, "WallS_E1", Vector3(sz * 0.5, 6.0, sz - wt * 0.5), Vector3(sz, 4.0, wt), m_stone)
	_add_mesh_box(ped, "PortalArchS_E0", Vector3(14.0, 3.72, sz - wt * 0.5), Vector3(6.6, 0.36, wt + 0.24), Vector3.ZERO, m_coping)
	_add_occluder(ped, "PedOcc_S_W", Vector3(5.5, 2.0, sz - wt * 0.5), Vector3(10.6, 11.4, 1.0))
	_add_occluder(ped, "PedOcc_S_E", Vector3(22.5, 2.0, sz - wt * 0.5), Vector3(10.6, 11.4, 1.0))

	# North wall (z = 0.6): solid y=-4..8m + upper E2 parapet (y=8..12m) with AP_Gallery(6x4) open at x in [11..17]
	_add_solid_box(ped, "WallN_Main", Vector3(sz * 0.5, 2.0, wt * 0.5), Vector3(sz, 12.0, wt), m_stone)
	_add_solid_box(ped, "WallN_E2_W", Vector3(5.5, 10.0, wt * 0.5), Vector3(11.0, 4.0, wt), m_stone)
	_add_solid_box(ped, "WallN_E2_E", Vector3(22.5, 10.0, wt * 0.5), Vector3(11.0, 4.0, wt), m_stone)
	_add_mesh_box(ped, "PortalSillN_E2", Vector3(14.0, 8.10, wt * 0.5), Vector3(6.6, 0.24, wt + 0.24), Vector3.ZERO, m_coping)
	_add_occluder(ped, "PedOcc_N_Main", Vector3(sz * 0.5, 2.0, wt * 0.5), Vector3(sz - 1.2, 11.4, 1.0))

	# West (x=0.6) & East (x=27.4) walls: E1 AP_Door(2.4x3.2) open at z in [12.8..15.2], y in [4.0..7.2]
	for ecfg in [{"tag": "West", "xc": wt * 0.5}, {"tag": "East", "xc": sz - wt * 0.5}]:
		var tag: String = ecfg["tag"]
		var xc: float = ecfg["xc"]
		_add_solid_box(ped, "Wall_%s_Low" % tag, Vector3(xc, 0.0, sz * 0.5), Vector3(wt, 8.0, sz - wt * 2.0), m_stone)
		_add_solid_box(ped, "Wall_%s_E1_N" % tag, Vector3(xc, 6.0, 7.0), Vector3(wt, 4.0, 11.6), m_stone)
		_add_solid_box(ped, "Wall_%s_E1_S" % tag, Vector3(xc, 6.0, 21.0), Vector3(wt, 4.0, 11.6), m_stone)
		_add_solid_box(ped, "Wall_%s_E1_Head" % tag, Vector3(xc, 7.6, 14.0), Vector3(wt, 0.8, 2.4), m_stone)
		_add_mesh_box(ped, "DoorTrim_%s_E1" % tag, Vector3(xc, 7.26, 14.0), Vector3(wt + 0.22, 0.22, 2.8), Vector3.ZERO, m_brass)
		_add_occluder(ped, "PedOcc_%s_N" % tag, Vector3(xc, 2.0, 7.0), Vector3(1.0, 11.4, 11.2))
		_add_occluder(ped, "PedOcc_%s_S" % tag, Vector3(xc, 2.0, 21.0), Vector3(1.0, 11.4, 11.2))

	# 4m-spaced classical pilasters along all 4 exterior faces + double-tier square-to-circle stone cornice
	for k in 7:
		var u := 2.0 + float(k) * 4.0
		_add_mesh_box(ped, "PilN_%d" % k, Vector3(u, 2.0, -0.14), Vector3(0.68, 11.8, 0.28), Vector3.ZERO, m_stone)
		_add_mesh_box(ped, "PilS_%d" % k, Vector3(u, 2.0, sz + 0.14), Vector3(0.68, 11.8, 0.28), Vector3.ZERO, m_stone)
		_add_mesh_box(ped, "PilW_%d" % k, Vector3(-0.14, 2.0, u), Vector3(0.28, 11.8, 0.68), Vector3.ZERO, m_stone)
		_add_mesh_box(ped, "PilE_%d" % k, Vector3(sz + 0.14, 2.0, u), Vector3(0.28, 11.8, 0.68), Vector3.ZERO, m_stone)

	# Double-tier projecting Garnier cornice at y=4.0m & y=8.0m + 4 diagonal corner pendentives (square-to-circle)
	for cy: float in [4.0, 8.0]:
		_add_mesh_box(ped, "CorniceN_%d" % int(cy), Vector3(sz * 0.5, cy, -0.22), Vector3(sz + 0.9, 0.42, 0.48), Vector3.ZERO, m_coping)
		_add_mesh_box(ped, "CorniceS_%d" % int(cy), Vector3(sz * 0.5, cy, sz + 0.22), Vector3(sz + 0.9, 0.42, 0.48), Vector3.ZERO, m_coping)
		_add_mesh_box(ped, "CorniceW_%d" % int(cy), Vector3(-0.22, cy, sz * 0.5), Vector3(0.48, 0.42, sz + 0.9), Vector3.ZERO, m_coping)
		_add_mesh_box(ped, "CorniceE_%d" % int(cy), Vector3(sz + 0.22, cy, sz * 0.5), Vector3(0.48, 0.42, sz + 0.9), Vector3.ZERO, m_coping)

	for cs: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		# Pendentive stubs start 1.4m in from the corner so the concealed E1->E2 corner ramp (2.0m of headroom
		# under the E2 level at its landing) passes beneath with >1.5m clearance.
		var cx := center_xz.x + cs.x * 9.61
		var cz := center_xz.y + cs.y * 9.61
		_add_solid_box_rot(ped, "SquinchCorner_%d_%d" % [int(cs.x > 0), int(cs.y > 0)], Vector3(cx, 7.6, cz), Vector3(2.8, 0.85, 2.2), Vector3(0.0, atan2(cs.y, cs.x) + PI * 0.5, 0.0), m_coping)

# ── 2. Central Independent 4×4m Seismic Isolation Stone Pier (y=-4..+10m) ─────

func _build_central_isolation_pier(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_azim: StandardMaterial3D
) -> void:
	var pier := Node3D.new()
	pier.name = "CentralIsolationPier_4x4"
	pier.position = Vector3(center_xz.x, 0.0, center_xz.y)
	root.add_child(pier)

	# Decoupled 4.0x4.0m masonry shaft from y=-4.0m (clock vault) to y=+10.0m (equatorial bed)
	var pier_h := 14.0
	var pier_mid := -4.0 + pier_h * 0.5  # +3.0m
	_add_solid_box(pier, "IsolationPierCore", Vector3(0.0, pier_mid, 0.0), Vector3(4.0, pier_h, 4.0), m_stone)
	# Stepped sub-grade footing in E-1
	_add_solid_box(pier, "PierFooting", Vector3(0.0, -3.5, 0.0), Vector3(4.8, 1.0, 4.8), m_stone)
	# Dressed granite waist bands at E0, E1, E2 + heavy coping crown at y = 9.75m
	for wy: float in [0.0, 4.0, 8.0]:
		_add_mesh_box(pier, "PierWaist_%d" % int(wy), Vector3(0.0, wy, 0.0), Vector3(4.28, 0.34, 4.28), Vector3.ZERO, m_coping)
	_add_mesh_box(pier, "PierGraniteCrown", Vector3(0.0, 9.78, 0.0), Vector3(4.48, 0.46, 4.48), Vector3.ZERO, m_coping)
	# Brass azimuth ring & porcelain North-0° datum marker atop pier
	_add_mesh_cyl(pier, "PierAzimuthRing", Vector3(0.0, 10.08, 0.0), 1.65, 0.14, Vector3.ZERO, m_brass, 16)
	_add_mesh_box(pier, "PierDatumPlaque", Vector3(0.0, 8.85, -2.06), Vector3(0.85, 0.36, 0.06), Vector3.ZERO, m_azim)

# ── 3. E1–E2 (y=4..8m) Annular MgCl2 Brine Float Trough (R=11.0m, W=1.6m, T=0.8m)

func _build_brine_float_trough(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_basalt: StandardMaterial3D,
	m_steel: StandardMaterial3D,
	m_red: StandardMaterial3D,
	m_azim: StandardMaterial3D,
	m_brine: StandardMaterial3D,
	m_salt: StandardMaterial3D
) -> void:
	var tr := Node3D.new()
	tr.name = "AnnularBrineFloatTrough"
	tr.position = Vector3(center_xz.x, 0.0, center_xz.y)
	root.add_child(tr)

	var segs := 24
	var r_c := trough_center_radius  # 11.0m
	var chan_w := 1.6                # clear brine channel width (R=10.2..11.8m)
	var wall_t := 0.8                # trough wall thickness
	var r_in_wall := r_c - (chan_w * 0.5 + wall_t * 0.5)   # 9.8m
	var r_out_wall := r_c + (chan_w * 0.5 + wall_t * 0.5)  # 12.2m
	var r_guard := r_c - chan_w * 0.5 - 0.15               # 10.05m

	var ch_in := 2.0 * (r_in_wall + wall_t * 0.5) * sin(PI / float(segs)) + 0.12
	var ch_out := 2.0 * (r_out_wall + wall_t * 0.5) * sin(PI / float(segs)) + 0.14
	var ch_bed := 2.0 * (r_c + chan_w * 0.5) * sin(PI / float(segs)) + 0.12

	for i in segs:
		var ang := float(i) * TAU / float(segs)
		var rot := Vector3(0.0, -ang, 0.0)
		var is_door := i in CORNER_DOOR_SEGS

		# Inner & outer 0.8m thick granite trough walls (y = 4.0..7.6m, StaticBody3D)
		_add_solid_box_rot(tr, "TroughWallIn_%02d" % i, Vector3(cos(ang) * r_in_wall, 5.8, sin(ang) * r_in_wall), Vector3(wall_t, 3.6, ch_in), rot, m_stone)
		if not is_door:
			_add_solid_box_rot(tr, "TroughWallOut_%02d" % i, Vector3(cos(ang) * r_out_wall, 5.8, sin(ang) * r_out_wall), Vector3(wall_t, 3.6, ch_out), rot, m_stone)
		# Pale granite coping rims atop trough walls
		_add_mesh_box(tr, "TroughCopingIn_%02d" % i, Vector3(cos(ang) * r_in_wall, 7.68, sin(ang) * r_in_wall), Vector3(wall_t + 0.14, 0.18, ch_in), rot, m_coping)
		if not is_door:
			_add_mesh_box(tr, "TroughCopingOut_%02d" % i, Vector3(cos(ang) * r_out_wall, 7.68, sin(ang) * r_out_wall), Vector3(wall_t + 0.14, 0.18, ch_out), rot, m_coping)

		# 2.4m Float-Line Red Enamel Band carved on inner trough face at y = 6.4m (4.0 + 2.4m)
		var r_red := r_c - chan_w * 0.5 + 0.03
		_add_mesh_box(tr, "RedFloatLine_%02d" % i, Vector3(cos(ang) * r_red, 6.40, sin(ang) * r_red), Vector3(0.08, 0.18, ch_in * 0.96), rot, m_red)

		# Submerged anti-sink walkable mesh floor (effective depth 0.4m below E1/brine base -> y = 4.2m, StaticBody3D)
		var bed_mat := m_salt if variant_mode == 2 else m_basalt
		_add_solid_box_rot(tr, "AntiSinkMeshBed_%02d" % i, Vector3(cos(ang) * r_c, 4.20, sin(ang) * r_c), Vector3(chan_w, 0.40, ch_bed), rot, bed_mat)

		# 0.6m static annular anti-fall collision guard wall between rotating dome & brine trough (y = 7.6..8.2m)
		_add_solid_box_rot(tr, "DomeGapGuard_%02d" % i, Vector3(cos(ang) * r_guard, 7.95, sin(ang) * r_guard), Vector3(0.60, 0.65, ch_in), rot, m_steel)

		# 8 Porcelain A0-A7 Azimuth scale plaques every 45 deg
		if i % 3 == 0:
			_add_mesh_box(tr, "AzimuthPlaque_%02d" % i, Vector3(cos(ang) * (r_out_wall + 0.44), 6.2, sin(ang) * (r_out_wall + 0.44)), Vector3(0.06, 0.44, 0.72), rot, m_azim)

		# Corner doorways: 24° exit ramp rising from the E1 outer walk (y=4.0m, r=12.65m) up onto the submerged mesh bed
		# (y=4.4m, r=11.75m) through the opened outer wall segment (StaticBody3D).
		if is_door:
			var p_lo := Vector3(cos(ang) * 12.65, 4.0, sin(ang) * 12.65)
			var p_hi := Vector3(cos(ang) * 11.75, 4.4, sin(ang) * 11.75)
			_add_solid_ramp(tr, "TroughExitRamp_%02d" % i, p_lo, p_hi, 1.50, 0.30, m_coping)

		# Variant C: Heavy white crystalline salt-rime crust along trough walls & red float line
		if variant_mode == 2:
			_add_mesh_box(tr, "SaltRimeBand_%02d" % i, Vector3(cos(ang) * (r_red + 0.06), 6.10, sin(ang) * (r_red + 0.06)), Vector3(0.12, 0.65, ch_in * 0.90), rot, m_salt)

	# Annular MgCl2 Brine Water Surface (strictly cast_shadow = OFF!)
	# Variant A: y=6.2m, Variant B: y=6.65m (above 2.4m float line), Variant C: y=4.55m (drained shallow puddle)
	var brine_y := 6.20
	if variant_mode == 1:
		brine_y = 6.65
	elif variant_mode == 2:
		brine_y = 4.55
	for i in segs:
		var ang := float(i) * TAU / float(segs)
		var wmi := _add_mesh_box(tr, "BrineWaterSeg_%02d" % i, Vector3(cos(ang) * r_c, brine_y, sin(ang) * r_c), Vector3(chan_w - 0.04, 0.12, ch_bed), Vector3(0.0, -ang, 0.0), m_brine)
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ── Helpers ───────────────────────────────────────────────────────────────────

func _add_occluder(parent: Node3D, occ_name: String, pos: Vector3, sz: Vector3) -> void:
	var occ := OccluderInstance3D.new()
	occ.name = occ_name
	var bo := BoxOccluder3D.new()
	bo.size = sz
	occ.occluder = bo
	occ.position = pos
	parent.add_child(occ)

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

## Box whose TOP surface runs from p_lo to p_hi (slope along the segment), with a matching collider.
func _add_solid_ramp(parent: Node3D, node_name: String, p_lo: Vector3, p_hi: Vector3, width: float, thick: float, mat_res: Material) -> Node3D:
	var diff := p_hi - p_lo
	var length := diff.length()
	var b := Basis.looking_at(diff / length, Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = Vector3(width, thick, length + 0.10)
	mi.mesh = bm
	mi.basis = b
	mi.position = 0.5 * (p_lo + p_hi) - b.y * thick * 0.5
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	var sb := StaticBody3D.new()
	sb.name = node_name + "_Body"
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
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
