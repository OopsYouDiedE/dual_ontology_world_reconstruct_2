@tool
class_name F10GothicNaveShellComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F10 · 哥特中殿三叶拱暗廊与高窗检修道（S04-01，36×24×20m）哥特主体外壳、束柱与四分尖肋拱复合构件：
## 1) 南北 1.0m 厚外承重石墙（E2 暗廊外盲墙 WWR=0%，E3 高窗大面积尖券高窗洞，彩玻与窗棂严格 CAST_SHADOW_OFF；
##    在 z=0/20, x=18 精确留出 E1/E2 AP_Door(2.4×3.2) 门洞）
## 2) 东西端 1.2m 纵深束柱尖券端墙墩（x=0/36 精准留出 E0 AP_Chasm(16×12) z∈[2..18], y∈[0..12]，上方嵌大型玫瑰窗；
##    变体 C 高窗/玫瑰窗部分非承重石棂错位形成通往钟楼阁楼的裂缝）
## 3) 两列 1.0m 复合束柱（z=6 & z=14, x=4..32）+ 侧廊尖拱（7.4m）+ 中殿四分尖肋拱（净高 22.2m）+ 屋脊透明石槽（直连 F14，变体 B 充水）
## 4) OccluderInstance3D 锚定暗廊外侧盲墙与束柱核心（镂空券与彩玻禁遮挡）

const F10Mats := preload("res://levels/liminal_64/batch_02/f10/F10Materials.gd")

@export_enum("A_Canonical", "B_OrganPressureBayAdvance", "C_HourlyTraceryRift") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("Gothic Nave Envelope")
@export var nave_length: float = 36.0:
	set(v):
		nave_length = maxf(24.0, v)
		shape_changed()
@export var nave_width: float = 20.0:
	set(v):
		nave_width = maxf(16.0, v)
		shape_changed()
@export var base_y: float = -4.0:
	set(v):
		base_y = v
		shape_changed()
@export var vault_crown_y: float = 22.2:
	set(v):
		vault_crown_y = maxf(18.0, v)
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [nave_length, nave_width, base_y, vault_crown_y]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(nave_length, 0.0, 0.0)),
		to_plan(Vector3(nave_length, 0.0, nave_width)),
		to_plan(Vector3(0.0, 0.0, nave_width)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_stone := F10Mats.warm_gray_limestone()
	var m_coping := F10Mats.honed_white_coping()
	var m_iron := F10Mats.forged_iron_rod()
	var m_glass := F10Mats.stained_glass_moon()
	var m_copper := F10Mats.red_copper_weight()
	var m_pewter := F10Mats.pewter_organ_pipe()
	var m_water := F10Mats.water_channel()
	var m_oak := F10Mats.aged_oak_tiebeam()

	var root := _make_group("F10GothicNaveShellRoot")
	_build_north_south_outer_walls(root, m_stone, m_coping, m_iron, m_glass)
	_build_east_west_end_walls_and_roses(root, m_stone, m_coping, m_iron, m_glass)
	_build_clustered_piers_and_vaults(root, m_stone, m_coping, m_pewter, m_oak)
	_build_roof_ridge_water_channel(root, m_stone, m_coping, m_copper, m_water)

# ── 1. North (z=0.5) & South (z=19.5) 1.0m Outer Load-Bearing Limestone Walls ─

func _build_north_south_outer_walls(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_glass: StandardMaterial3D
) -> void:
	var wg := Node3D.new()
	wg.name = "NorthSouthOuterWalls"
	root.add_child(wg)

	var wt := 1.0
	var l := nave_length  # 36.0m

	for scfg in [{"tag": "North", "zc": wt * 0.5, "in_z": 1.0}, {"tag": "South", "zc": nave_width - wt * 0.5, "in_z": -1.0}]:
		var tag: String = scfg["tag"]
		var zc: float = scfg["zc"]
		var in_z: float = scfg["in_z"]

		# Sub-grade crypt + E0 solid wall (y = -4.0 .. +4.0m)
		_add_solid_box(wg, "LowerWall_%s" % tag, Vector3(l * 0.5, 0.0, zc), Vector3(l, 8.0, wt), m_stone)

		# E1 (+4..8m) & E2 (+8..12m blind triforium, WWR=0%): exact AP_Door(2.4x3.2) at x=18.0 (x:16.8..19.2)
		for band_y: float in [4.0, 8.0]:
			var btag := "E1" if band_y < 6.0 else "E2"
			# Left & right of x = 16.8..19.2
			_add_solid_box(wg, "Wall_%s_%s_W" % [tag, btag], Vector3(8.4, band_y + 2.0, zc), Vector3(16.8, 4.0, wt), m_stone)
			_add_solid_box(wg, "Wall_%s_%s_E" % [tag, btag], Vector3(27.6, band_y + 2.0, zc), Vector3(16.8, 4.0, wt), m_stone)
			# Door header above 3.2m opening (y: band_y+3.2 .. band_y+4.0)
			_add_solid_box(wg, "DoorHeader_%s_%s" % [tag, btag], Vector3(18.0, band_y + 3.6, zc), Vector3(2.4, 0.8, wt), m_stone)
			_add_mesh_box(wg, "DoorTrim_%s_%s" % [tag, btag], Vector3(18.0, band_y + 3.26, zc), Vector3(2.7, 0.20, wt + 0.16), Vector3.ZERO, m_coping)

		# OccluderInstance3D anchored inside E2 blind triforium outer wall (left & right of x=18 door)
		for side_x: float in [8.4, 27.6]:
			var occ := OccluderInstance3D.new()
			occ.name = "TriforiumBlindOcc_%s_%d" % [tag, int(side_x)]
			var bo := BoxOccluder3D.new()
			bo.size = Vector3(16.0, 3.8, 0.85)
			occ.occluder = bo
			occ.position = Vector3(side_x, 10.0, zc)
			wg.add_child(occ)

		# E3 (+12..18.5m) Clerestory Pointed-Arch High Windows (8 bays x 4m: x=2..34)
		# End wall piers x=0..2 and x=34..36 + 7 inter-bay piers at x=6,10,14,18,22,26,30 (width 1.2m)
		_add_solid_box(wg, "ClerPierStart_%s" % tag, Vector3(1.0, 15.25, zc), Vector3(2.0, 6.5, wt), m_stone)
		_add_solid_box(wg, "ClerPierEnd_%s" % tag, Vector3(35.0, 15.25, zc), Vector3(2.0, 6.5, wt), m_stone)
		for bay in 8:
			var bx := 4.0 + float(bay) * 4.0  # bay center x=4,8,12,16,20,24,28,32
			if bay < 7:
				_add_solid_box(wg, "ClerPier_%s_%d" % [tag, bay], Vector3(bx + 2.0, 15.25, zc), Vector3(1.2, 6.5, wt), m_stone)
			# Pointed-arch window sill + stained glass + slender tracery mullions (ALL cast_shadow = OFF!)
			_add_mesh_box(wg, "ClerSill_%s_%d" % [tag, bay], Vector3(bx, 12.15, zc), Vector3(2.9, 0.26, wt + 0.18), Vector3.ZERO, m_coping)
			var is_rift_bay := (variant_mode == 2) and (tag == "North") and (bay == 3 or bay == 4)
			if is_rift_bay:
				# Variant C: non-load-bearing tracery displaced open forming a passable rift to belfry attic
				var disp_m := _add_mesh_box(wg, "RiftMullion_%s_%d" % [tag, bay], Vector3(bx + 0.95, 15.1, zc + in_z * 0.25), Vector3(0.16, 5.2, 0.20), Vector3(0.0, 0.0, 0.28), m_iron)
				disp_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				var gl := _add_mesh_box(wg, "ClerStainedGlass_%s_%d" % [tag, bay], Vector3(bx, 15.2, zc), Vector3(2.75, 5.8, 0.10), Vector3.ZERO, m_glass)
				gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# Glazing is a real barrier: with the E3 maintenance walks reachable, nobody may walk out through the lights
				var glaze := StaticBody3D.new()
				glaze.name = "ClerGlazing_%s_%d_Body" % [tag, bay]
				# the light spans pier to pier: x 2.0..5.4 in the first bay, 30.6..34.0 in the last, 2.8m elsewhere
				var lo_x: float = 2.0 if bay == 0 else bx - 1.4
				var hi_x: float = 34.0 if bay == 7 else bx + 1.4
				glaze.position = Vector3(0.5 * (lo_x + hi_x) - bx, 0.05, 0.0)
				var glaze_col := CollisionShape3D.new()
				var glaze_shape := BoxShape3D.new()
				glaze_shape.size = Vector3(hi_x - lo_x, 6.5, 0.14)
				glaze_col.shape = glaze_shape
				glaze.add_child(glaze_col)
				gl.add_child(glaze)
				# Twin lancet mullions + pointed trefoil transom (cast_shadow = OFF)
				for mx: float in [bx - 0.65, bx + 0.65]:
					var mul := _add_mesh_box(wg, "ClerMullion_%s_%d_%d" % [tag, bay, int(mx * 10.0)], Vector3(mx, 15.1, zc), Vector3(0.14, 5.6, 0.22), Vector3.ZERO, m_iron)
					mul.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var tr := _add_mesh_box(wg, "ClerTransom_%s_%d" % [tag, bay], Vector3(bx, 16.8, zc), Vector3(2.70, 0.16, 0.22), Vector3.ZERO, m_iron)
				tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Upper masonry parapet & honed cornice (y = 18.5..20.5m)
		_add_solid_box(wg, "UpperParapet_%s" % tag, Vector3(l * 0.5, 19.5, zc), Vector3(l, 2.0, wt), m_stone)
		_add_mesh_box(wg, "CorniceE2_%s" % tag, Vector3(l * 0.5, 12.0, zc + in_z * 0.16), Vector3(l, 0.28, wt + 0.32), Vector3.ZERO, m_coping)

# ── 2. West (x=0.6) & East (x=35.4) 1.2m-Deep End Walls + Giant Rose Windows ──

func _build_east_west_end_walls_and_roses(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_glass: StandardMaterial3D
) -> void:
	var eg := Node3D.new()
	eg.name = "EastWestEndWallsAndRoses"
	root.add_child(eg)

	var dt := 1.2
	for ecfg in [{"tag": "West", "xc": dt * 0.5}, {"tag": "East", "xc": nave_length - dt * 0.5}]:
		var tag: String = ecfg["tag"]
		var xc: float = ecfg["xc"]
		var en := Node3D.new()
		en.name = "EndWall_%s" % tag
		eg.add_child(en)

		# Crypt foundation below E0 (y = -4..0m)
		_add_solid_box(en, "EndCryptBase_%s" % tag, Vector3(xc, -2.0, nave_width * 0.5), Vector3(dt, 4.0, nave_width), m_stone)

		# Flanking 1.2m-deep compound corner piers leaving AP_Chasm(16x12) z in [2..18], y in [0..12] 100% open!
		_add_solid_box(en, "EndPierN_%s" % tag, Vector3(xc, 11.5, 1.0), Vector3(dt, 23.0, 2.0), m_stone)
		_add_solid_box(en, "EndPierS_%s" % tag, Vector3(xc, 11.5, 19.0), Vector3(dt, 23.0, 2.0), m_stone)

		# Upper end gable walls flanking the 7.2m rose window (y = 12..23m; rose center z=10, y=16.6, r=3.6m)
		_add_solid_box(en, "RoseFlankN_%s" % tag, Vector3(xc, 17.5, 4.2), Vector3(dt, 11.0, 4.4), m_stone)
		_add_solid_box(en, "RoseFlankS_%s" % tag, Vector3(xc, 17.5, 15.8), Vector3(dt, 11.0, 4.4), m_stone)
		_add_solid_box(en, "RoseTopGable_%s" % tag, Vector3(xc, 21.6, 10.0), Vector3(dt, 2.8, 7.2), m_stone)
		_add_mesh_box(en, "ChasmArchLintel_%s" % tag, Vector3(xc, 12.25, 10.0), Vector3(dt + 0.24, 0.50, 16.4), Vector3.ZERO, m_coping)

		# Giant 7.2m Diameter Gothic Rose Window (center (xc, 16.6, 10.0)) — glass & tracery strictly CAST_SHADOW_OFF!
		var rose_r := 3.55
		var rose_cy := 16.6
		var rose_gl := _add_mesh_cyl(en, "RoseStainedGlass_%s" % tag, Vector3(xc, rose_cy, 10.0), rose_r, 0.12, Vector3(0.0, 0.0, PI * 0.5), m_glass, 24)
		rose_gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# 12 Radial Stone/Iron Rose Tracery Spokes + Concentric Ring (Variant C displaces upper-right East spokes!)
		for sp in 12:
			var ang := float(sp) * TAU / 12.0
			var is_displaced := (variant_mode == 2) and (tag == "East") and (sp == 1 or sp == 2)
			var disp_off := Vector3(0.35, 0.22, 0.45) if is_displaced else Vector3.ZERO
			var sp_r := rose_r * 0.5
			var sp_mi := _add_mesh_box(en, "RoseSpoke_%s_%02d" % [tag, sp], Vector3(xc, rose_cy + cos(ang) * sp_r, 10.0 + sin(ang) * sp_r) + disp_off, Vector3(0.24, rose_r, 0.14), Vector3(ang + (0.25 if is_displaced else 0.0), 0.0, 0.0), m_iron)
			sp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for rs in 16:
			var ang := float(rs) * TAU / 16.0
			var seg_l := 2.0 * (rose_r * 0.58) * sin(PI / 16.0) + 0.06
			var ring_mi := _add_mesh_box(en, "RoseRing_%s_%02d" % [tag, rs], Vector3(xc, rose_cy + cos(ang) * (rose_r * 0.58), 10.0 + sin(ang) * (rose_r * 0.58)), Vector3(0.22, 0.14, seg_l), Vector3(ang, 0.0, 0.0), m_iron)
			ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ── 3. Two Rows of 1.0m Compound Clustered Piers + Aisle Arches + Nave Vaults ─

func _build_clustered_piers_and_vaults(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_pewter: StandardMaterial3D,
	m_oak: StandardMaterial3D
) -> void:
	var pv := Node3D.new()
	pv.name = "ClusteredPiersAndPointedVaults"
	root.add_child(pv)

	var pier_xs: Array[float] = [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0]
	var pier_zs: Array[float] = [6.0, 14.0]
	var pier_h := 18.0  # y = -4.0 .. +14.0m
	var pier_mid_y := 5.0

	for px: float in pier_xs:
		for pz: float in pier_zs:
			var ptag := "P_%d_%d" % [int(px), int(pz)]
			var pn := Node3D.new()
			pn.name = ptag
			pn.position = Vector3(px, 0.0, pz)
			pv.add_child(pn)

			# Core 1.0x1.0m clustered limestone shaft with StaticBody3D
			_add_solid_box(pn, "Core_%s" % ptag, Vector3(0.0, pier_mid_y, 0.0), Vector3(1.0, pier_h, 1.0), m_stone)
			# 4 engaged Gothic colonnettes around pier core
			for off in [Vector3(0.48, 0.0, 0.0), Vector3(-0.48, 0.0, 0.0), Vector3(0.0, 0.0, 0.48), Vector3(0.0, 0.0, -0.48)]:
				_add_mesh_cyl(pn, "Colonnette_%d_%d" % [int(off.x * 10.0), int(off.z * 10.0)], Vector3(off.x, pier_mid_y, off.z), 0.18, pier_h - 0.6, Vector3.ZERO, m_stone, 8)
			# Molded capitals at aisle springing (7.4m) & vault springing (13.8m)
			_add_mesh_box(pn, "CapAisle", Vector3(0.0, 7.3, 0.0), Vector3(1.36, 0.42, 1.36), Vector3.ZERO, m_coping)
			_add_mesh_box(pn, "CapVault", Vector3(0.0, 13.8, 0.0), Vector3(1.42, 0.48, 1.42), Vector3.ZERO, m_coping)

			# Exposed pewter organ wind-pipe mounted on nave-facing side (expanded on Variant B)
			var in_z := 1.0 if pz < 10.0 else -1.0
			var pipe_r := 0.22 if variant_mode == 1 else 0.14
			_add_mesh_cyl(pn, "OrganWindPipe", Vector3(0.0, 7.2, in_z * 0.66), pipe_r, 12.6, Vector3.ZERO, m_pewter, 10)

			# OccluderInstance3D anchored strictly inside solid clustered pier core
			var occ := OccluderInstance3D.new()
			occ.name = "PierCoreOcc_%s" % ptag
			var bo := BoxOccluder3D.new()
			bo.size = Vector3(0.92, pier_h - 0.4, 0.92)
			occ.occluder = bo
			occ.position = Vector3(0.0, pier_mid_y, 0.0)
			pn.add_child(occ)

		# Side-aisle pointed transverse arches (y = 7.4m crown) on North (z:1..6) and South (z:14..19)
		_add_pointed_arch_z(pv, "AisleArchN_%d" % int(px), px, 1.0, 6.0, 5.2, 7.4, 0.36, 0.44, m_stone)
		_add_pointed_arch_z(pv, "AisleArchS_%d" % int(px), px, 14.0, 19.0, 5.2, 7.4, 0.36, 0.44, m_stone)

		# High Nave Transverse Pointed Arch Rib (z:6..14, springing 14.0m -> crown 22.2m)
		_add_pointed_arch_z(pv, "NaveVaultArch_%d" % int(px), px, 6.0, 14.0, 14.0, vault_crown_y, 0.46, 0.52, m_stone)

	# Quadripartite Diagonal Pointed Groin Ribs + Central Bosses across each 4m bay (x=4..32)
	for b_idx in pier_xs.size() - 1:
		var x0: float = pier_xs[b_idx]
		var x1: float = pier_xs[b_idx + 1]
		var xm := (x0 + x1) * 0.5
		var boss := Vector3(xm, vault_crown_y, 10.0)
		_add_mesh_cyl(pv, "VaultBoss_%d" % b_idx, boss, 0.48, 0.36, Vector3.ZERO, m_coping, 12)
		# 4 diagonal half-ribs meeting at central boss
		_add_rib_between(pv, "DiagRib_NW_%d" % b_idx, Vector3(x0, 14.0, 6.0), boss, 0.32, 0.38, m_stone)
		_add_rib_between(pv, "DiagRib_NE_%d" % b_idx, Vector3(x1, 14.0, 6.0), boss, 0.32, 0.38, m_stone)
		_add_rib_between(pv, "DiagRib_SW_%d" % b_idx, Vector3(x0, 14.0, 14.0), boss, 0.32, 0.38, m_stone)
		_add_rib_between(pv, "DiagRib_SE_%d" % b_idx, Vector3(x1, 14.0, 14.0), boss, 0.32, 0.38, m_stone)
		# Longitudinal nave arcade pointed arches along z=6 & z=14 (y=5.6..7.6m)
		_add_mesh_box(pv, "ArcadeSpandrelN_%d" % b_idx, Vector3(xm, 7.6, 6.0), Vector3(3.2, 0.85, 0.72), Vector3.ZERO, m_stone)
		_add_mesh_box(pv, "ArcadeSpandrelS_%d" % b_idx, Vector3(xm, 7.6, 14.0), Vector3(3.2, 0.85, 0.72), Vector3.ZERO, m_stone)
		# High oak timber tiebeam spanning nave at E3 (y=12.4m) every 2nd bay
		if b_idx % 2 == 1:
			_add_mesh_box(pv, "OakTieBeam_%d" % b_idx, Vector3(xm, 12.2, 10.0), Vector3(0.42, 0.46, 8.2), Vector3.ZERO, m_oak)

	# Longitudinal vault ridge spine & high stone vault cap shell (y = 22.5m)
	_add_mesh_box(pv, "VaultRidgeRib", Vector3(nave_length * 0.5, vault_crown_y + 0.10, 10.0), Vector3(nave_length - 2.0, 0.42, 0.46), Vector3.ZERO, m_stone)
	_add_mesh_box(pv, "RoofShellSlopeN", Vector3(nave_length * 0.5, 20.6, 5.2), Vector3(nave_length - 1.0, 0.35, 10.6), Vector3(0.42, 0.0, 0.0), m_stone)
	_add_mesh_box(pv, "RoofShellSlopeS", Vector3(nave_length * 0.5, 20.6, 14.8), Vector3(nave_length - 1.0, 0.35, 10.6), Vector3(-0.42, 0.0, 0.0), m_stone)

# ── 4. Roof-Ridge Translucent Stone/Copper Water Channel (Direct to F14) ──────

func _build_roof_ridge_water_channel(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_copper: StandardMaterial3D,
	m_water: StandardMaterial3D
) -> void:
	var ch := Node3D.new()
	ch.name = "RoofRidgeWaterChannel_ToF14"
	root.add_child(ch)

	var cy := vault_crown_y + 0.65  # ~22.85m
	var cx := nave_length * 0.5
	# Stone & red-copper channel trough piercing end walls directly toward F14 flying buttress channel
	_add_mesh_box(ch, "ChannelBed", Vector3(cx, cy - 0.18, 10.0), Vector3(nave_length + 0.4, 0.24, 1.40), Vector3.ZERO, m_copper)
	_add_mesh_box(ch, "ChannelWallN", Vector3(cx, cy + 0.16, 9.25), Vector3(nave_length + 0.4, 0.56, 0.22), Vector3.ZERO, m_stone)
	_add_mesh_box(ch, "ChannelWallS", Vector3(cx, cy + 0.16, 10.75), Vector3(nave_length + 0.4, 0.56, 0.22), Vector3.ZERO, m_stone)
	_add_mesh_box(ch, "ChannelCopingN", Vector3(cx, cy + 0.48, 9.25), Vector3(nave_length + 0.4, 0.12, 0.30), Vector3.ZERO, m_coping)
	_add_mesh_box(ch, "ChannelCopingS", Vector3(cx, cy + 0.48, 10.75), Vector3(nave_length + 0.4, 0.12, 0.30), Vector3.ZERO, m_coping)

	# Variant B: Channel flooded with flowing translucent water (cast_shadow = OFF)
	if variant_mode == 1:
		var w_mi := _add_mesh_box(ch, "ChannelWaterFlow_VarB", Vector3(cx, cy + 0.18, 10.0), Vector3(nave_length + 0.3, 0.28, 1.16), Vector3.ZERO, m_water)
		w_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ── Helpers ───────────────────────────────────────────────────────────────────

func _add_pointed_arch_z(parent: Node3D, base_name: String, x: float, z0: float, z1: float, y_spring: float, y_crown: float, w: float, d: float, mat_res: Material) -> void:
	var zm := (z0 + z1) * 0.5
	var p_left := Vector3(x, y_spring, z0)
	var p_mid_l := Vector3(x, lerpf(y_spring, y_crown, 0.62), lerpf(z0, zm, 0.45))
	var p_top := Vector3(x, y_crown, zm)
	var p_mid_r := Vector3(x, lerpf(y_spring, y_crown, 0.62), lerpf(z1, zm, 0.45))
	var p_right := Vector3(x, y_spring, z1)
	_add_rib_between(parent, base_name + "_L1", p_left, p_mid_l, w, d, mat_res)
	_add_rib_between(parent, base_name + "_L2", p_mid_l, p_top, w, d, mat_res)
	_add_rib_between(parent, base_name + "_R1", p_right, p_mid_r, w, d, mat_res)
	_add_rib_between(parent, base_name + "_R2", p_mid_r, p_top, w, d, mat_res)

func _add_rib_between(parent: Node3D, node_name: String, p0: Vector3, p1: Vector3, w: float, h: float, mat_res: Material) -> MeshInstance3D:
	var delta := p1 - p0
	var length := delta.length()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = Vector3(w, h, maxf(0.1, length + 0.12))
	mi.mesh = b
	var dir := delta / maxf(0.001, length)
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	mi.transform = Transform3D(Basis.looking_at(dir, up), (p0 + p1) * 0.5)
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.set_meta(GENERATED_META, true)
	g.name = group_name
	add_child(g)
	return g

func _add_solid_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat_res: Material) -> Node3D:
	var mi := _add_mesh_box(parent, node_name, pos, sz, Vector3.ZERO, mat_res)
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
