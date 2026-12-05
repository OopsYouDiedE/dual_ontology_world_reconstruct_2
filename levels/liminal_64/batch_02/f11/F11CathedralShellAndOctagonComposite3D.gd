@tool
class_name F11CathedralShellAndOctagonComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F11 · 克罗斯内斯蒸汽泵站“铸铁大教堂”（S05-04，24×32×24m）红砖外墙、八角彩绘铸铁柱廊与天窗穹顶复合构件：
## 1) 0.8m 厚维多利亚红砖外墙（E-1 全盲 0%，E0–E2 拱形高窗 WWR=24%，玻璃严格 CAST_SHADOW_OFF），精准留出 8 个端口：
##    N,S/E0 AP_Nave(12×8)、E,W/E1 AP_Gallery(6×4)、E,W/E-1 AP_Gallery(6×4)、N/E2 AP_Door(2.4×3.2)、UP/E3 AP_Oculus(12×8)
## 2) 中央八角彩绘铸铁花饰柱廊（中心 (12,0,16)，8 根墨绿+赭红双色铸铁柱 + 维多利亚涡卷拱肩板，雕花饰件 CAST_SHADOW_OFF）
## 3) 顶部八角采光天窗桁架屋顶（y=12..18.6m），中心留 12×8m 采光眼 AP_Oculus
## 4) OccluderInstance3D 仅锚定最外圈厚红砖墙与 E-1 泵坑砌体隔墙（镂空铸铁禁遮挡）

const F11Mats := preload("res://levels/liminal_64/batch_02/f11/F11Materials.gd")

@export_enum("A_Canonical", "B_FullPumpWaterW3", "C_CyanFlameValveBlast") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("Pump House Envelope")
@export var hall_width: float = 24.0:
	set(v):
		hall_width = maxf(18.0, v)
		shape_changed()
@export var hall_depth: float = 32.0:
	set(v):
		hall_depth = maxf(24.0, v)
		shape_changed()
@export var base_y: float = -4.0:
	set(v):
		base_y = v
		shape_changed()
@export var eave_y: float = 12.2:
	set(v):
		eave_y = maxf(8.0, v)
		shape_changed()
@export var crown_y: float = 18.6:
	set(v):
		crown_y = maxf(eave_y + 4.0, v)
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [hall_width, hall_depth, base_y, eave_y, crown_y]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(hall_width, 0.0, 0.0)),
		to_plan(Vector3(hall_width, 0.0, hall_depth)),
		to_plan(Vector3(0.0, 0.0, hall_depth)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_brick := F11Mats.red_brick_wall()
	var m_well := F11Mats.dark_brick_well()
	var m_green := F11Mats.victorian_green_iron()
	var m_ochre := F11Mats.ochre_red_iron()
	var m_steel := F11Mats.machined_bright_steel()
	var m_brass := F11Mats.brass_valve_enamel()
	var m_gauge := F11Mats.enamel_gauge()
	var m_copper := F11Mats.copper_pipe()
	var m_bronze := F11Mats.bronze_pipe()
	var m_water := F11Mats.pump_well_water()
	var m_cyan := F11Mats.cyan_flame_glow()

	var root := _make_group("F11CathedralShellAndOctagonRoot")
	_build_outer_red_brick_walls(root, m_brick, m_well, m_steel, m_green, m_water, m_gauge)
	_build_pit_masonry_partitions(root, m_well, m_water, m_cyan)
	_build_octagonal_cast_iron_colonnade(root, m_green, m_ochre, m_brass, m_copper, m_bronze, m_cyan)
	_build_skylight_truss_roof(root, m_ochre, m_green, m_steel, m_brass, m_water)

# ── 1. 0.8m Victorian Red-Brick Outer Walls + 7 Perimeter Portals ─────────────

func _build_outer_red_brick_walls(
	root: Node3D,
	m_brick: StandardMaterial3D,
	m_well: StandardMaterial3D,
	m_steel: StandardMaterial3D,
	m_green: StandardMaterial3D,
	m_glass_like: StandardMaterial3D,
	m_gauge: StandardMaterial3D
) -> void:
	var wg := Node3D.new()
	wg.name = "VictorianRedBrickWalls"
	root.add_child(wg)

	var wt := 0.8
	var w := hall_width   # 24.0m
	var d := hall_depth   # 32.0m

	# North (z=0.4) & South (z=31.6) Walls:
	# - E-1 (-4..0m): blind dark brick (WWR=0%)
	# - E0..E1 (0..8m): AP_Nave(12x8) open at x in [6..18]
	# - E2 (8..12.2m): North has AP_Door(2.4x3.2) at x in [10.8..13.2], South solid with high arched windows
	for scfg in [{"tag": "North", "zc": wt * 0.5, "has_e2_door": true}, {"tag": "South", "zc": d - wt * 0.5, "has_e2_door": false}]:
		var tag: String = scfg["tag"]
		var zc: float = scfg["zc"]
		var has_door: bool = scfg["has_e2_door"]

		# E-1 blind dark brick foundation wall
		_add_solid_box(wg, "Wall_%s_Em1" % tag, Vector3(w * 0.5, -2.0, zc), Vector3(w, 4.0, wt), m_well)
		# Flanking E0..E2 solid red-brick piers (x: 0..6 and x: 18..24, y: 0..12.2m)
		_add_solid_box(wg, "Wall_%s_PierW" % tag, Vector3(3.0, eave_y * 0.5, zc), Vector3(6.0, eave_y, wt), m_brick)
		_add_solid_box(wg, "Wall_%s_PierE" % tag, Vector3(21.0, eave_y * 0.5, zc), Vector3(6.0, eave_y, wt), m_brick)
		# Occluders on solid brick wing piers
		for ox: float in [3.0, 21.0]:
			_add_occluder(wg, "BrickOcc_%s_%d" % [tag, int(ox)], Vector3(ox, 4.0, zc), Vector3(5.6, 15.6, 0.72))

		# E2 spandrel above AP_Nave(12x8) (x: 6..18, y: 8..12.2m)
		if has_door:
			# North E2 AP_Door(2.4x3.2) at x: 10.8..13.2, y: 8.0..11.2
			_add_solid_box(wg, "Wall_N_E2_L", Vector3(8.4, 10.1, zc), Vector3(4.8, 4.2, wt), m_brick)
			_add_solid_box(wg, "Wall_N_E2_R", Vector3(15.6, 10.1, zc), Vector3(4.8, 4.2, wt), m_brick)
			_add_solid_box(wg, "Wall_N_E2_Header", Vector3(12.0, 11.7, zc), Vector3(2.4, 1.0, wt), m_brick)
			_add_mesh_box(wg, "DoorTrim_N_E2", Vector3(12.0, 11.25, zc), Vector3(2.7, 0.22, wt + 0.16), Vector3.ZERO, m_steel)
		else:
			_add_solid_box(wg, "Wall_S_E2_Spandrel", Vector3(12.0, 10.1, zc), Vector3(12.0, 4.2, wt), m_brick)
			_add_mesh_box(wg, "EnamelWaterGauge_S", Vector3(12.0, 10.2, zc - 0.45), Vector3(2.4, 1.6, 0.08), Vector3.ZERO, m_gauge)

		# Heavy steel girder spanning AP_Nave(12x8) head
		_add_mesh_box(wg, "NaveLintBeam_%s" % tag, Vector3(12.0, 8.15, zc), Vector3(12.6, 0.42, wt + 0.18), Vector3.ZERO, m_green)

	# West (x=0.4) & East (x=23.6) Walls:
	# - E-1 (-4..0m): AP_Gallery(6x4) open at z in [13..19]
	# - E0 (0..4m): solid red brick with arched windows on outer bays
	# - E1 (4..8m): AP_Gallery(6x4) open at z in [13..19]
	# - E2 (8..12.2m): arched high windows (WWR ~24%, glass strictly CAST_SHADOW_OFF)
	for ecfg in [{"tag": "West", "xc": wt * 0.5}, {"tag": "East", "xc": w - wt * 0.5}]:
		var tag: String = ecfg["tag"]
		var xc: float = ecfg["xc"]

		# E-1 (-4..0m) flanking dark brick walls around z=13..19 opening
		_add_solid_box(wg, "Wall_%s_Em1_N" % tag, Vector3(xc, -2.0, 6.9), Vector3(wt, 4.0, 12.2), m_well)
		_add_solid_box(wg, "Wall_%s_Em1_S" % tag, Vector3(xc, -2.0, 25.1), Vector3(wt, 4.0, 12.2), m_well)
		_add_occluder(wg, "PitWallOcc_%s_N" % tag, Vector3(xc, -2.0, 6.9), Vector3(0.72, 3.8, 11.8))
		_add_occluder(wg, "PitWallOcc_%s_S" % tag, Vector3(xc, -2.0, 25.1), Vector3(0.72, 3.8, 11.8))

		# E0 (0..4m) full solid red-brick wall
		_add_solid_box(wg, "Wall_%s_E0" % tag, Vector3(xc, 2.0, d * 0.5), Vector3(wt, 4.0, d - wt * 2.0), m_brick)

		# E1 (4..8m) flanking red-brick walls around z=13..19 AP_Gallery(6x4) opening
		_add_solid_box(wg, "Wall_%s_E1_N" % tag, Vector3(xc, 6.0, 6.9), Vector3(wt, 4.0, 12.2), m_brick)
		_add_solid_box(wg, "Wall_%s_E1_S" % tag, Vector3(xc, 6.0, 25.1), Vector3(wt, 4.0, 12.2), m_brick)
		_add_mesh_box(wg, "GalLint_%s_E1" % tag, Vector3(xc, 8.10, 16.0), Vector3(wt + 0.16, 0.36, 6.5), Vector3.ZERO, m_green)

		# E2 (8..12.2m) clerestory arched window bays (6 bays x 4m, glass strictly CAST_SHADOW_OFF)
		_add_solid_box(wg, "Wall_%s_E2_EndN" % tag, Vector3(xc, 10.1, 2.4), Vector3(wt, 4.2, 3.2), m_brick)
		_add_solid_box(wg, "Wall_%s_E2_EndS" % tag, Vector3(xc, 10.1, 29.6), Vector3(wt, 4.2, 3.2), m_brick)
		for bay in 6:
			var bz := 6.0 + float(bay) * 4.0
			if bay < 5:
				_add_solid_box(wg, "WinPier_%s_%d" % [tag, bay], Vector3(xc, 10.1, bz + 2.0), Vector3(wt, 4.2, 1.4), m_brick)
			_add_solid_box(wg, "WinHead_%s_%d" % [tag, bay], Vector3(xc, 11.8, bz), Vector3(wt, 0.8, 2.6), m_brick)
			_add_mesh_box(wg, "WinSill_%s_%d" % [tag, bay], Vector3(xc, 8.20, bz), Vector3(wt + 0.22, 0.22, 2.8), Vector3.ZERO, m_steel)
			var wgl := _add_mesh_box(wg, "ArchedWinGlass_%s_%d" % [tag, bay], Vector3(xc, 9.85, bz), Vector3(0.10, 3.10, 2.50), Vector3.ZERO, m_glass_like)
			wgl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Occluders on outer red-brick E0/E1 side walls
		_add_occluder(wg, "SideBrickOcc_%s_N" % tag, Vector3(xc, 4.0, 6.9), Vector3(0.72, 7.6, 11.8))
		_add_occluder(wg, "SideBrickOcc_%s_S" % tag, Vector3(xc, 4.0, 25.1), Vector3(0.72, 7.6, 11.8))

# ── 2. E-1 Pump-Pit Masonry Partition Walls & Water/Cyan-Flame Variant Layer ──

func _build_pit_masonry_partitions(
	root: Node3D,
	m_well: StandardMaterial3D,
	m_water: StandardMaterial3D,
	m_cyan: StandardMaterial3D
) -> void:
	var pit := Node3D.new()
	pit.name = "PumpPitMasonryPartitions"
	root.add_child(pit)

	# Solid E-1 (-4.0m) pump-well base floor slab (y = -4.6 .. -4.0)
	_add_solid_box(pit, "PumpPitBaseSlab", Vector3(hall_width * 0.5, base_y - 0.30, hall_depth * 0.5), Vector3(hall_width, 0.60, hall_depth), m_well)

	# 2 brick-arched wet-well partition walls in E-1 (z = 11.5 & z = 20.5) with OccluderInstance3D
	for pz: float in [11.5, 20.5]:
		var ptag := "N" if pz < 16.0 else "S"
		_add_solid_box(pit, "PitPartitionW_%s" % ptag, Vector3(5.0, -2.0, pz), Vector3(6.0, 4.0, 0.70), m_well)
		_add_solid_box(pit, "PitPartitionE_%s" % ptag, Vector3(19.0, -2.0, pz), Vector3(6.0, 4.0, 0.70), m_well)
		_add_occluder(pit, "PitPartOccW_%s" % ptag, Vector3(5.0, -2.0, pz), Vector3(5.8, 3.8, 0.62))
		_add_occluder(pit, "PitPartOccE_%s" % ptag, Vector3(19.0, -2.0, pz), Vector3(5.8, 3.8, 0.62))

	# Sump water plane (low in A/C, raised W3 flood level in Variant B; cast_shadow = OFF)
	var water_y := -1.2 if variant_mode == 1 else -3.35
	var wmi := _add_mesh_box(pit, "PumpWellWaterSurface", Vector3(12.0, water_y, 16.0), Vector3(15.6, 0.14, 15.6), Vector3.ZERO, m_water)
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Variant C: Cyan-flame blast residual scorch glow inside E-1 drainage culvert
	if variant_mode == 2:
		var cmi := _add_mesh_box(pit, "CyanFlameCulvertGlow", Vector3(16.5, -2.4, 16.0), Vector3(6.2, 0.45, 5.2), Vector3.ZERO, m_cyan)
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ── 3. Central Octagonal Polychrome Cast-Iron Filigree Colonnade ──────────────

func _build_octagonal_cast_iron_colonnade(
	root: Node3D,
	m_green: StandardMaterial3D,
	m_ochre: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_copper: StandardMaterial3D,
	m_bronze: StandardMaterial3D,
	m_cyan: StandardMaterial3D
) -> void:
	var oct := Node3D.new()
	oct.name = "OctagonalCastIronColonnade"
	oct.position = Vector3(12.0, 0.0, 16.0)
	root.add_child(oct)

	var oct_r := 6.2
	var col_h := eave_y  # 12.2m
	var chord := 2.0 * oct_r * sin(PI / 8.0)

	for i in 8:
		var ang := (float(i) + 0.5) * TAU / 8.0
		var pos := Vector3(cos(ang) * oct_r, 0.0, sin(ang) * oct_r)
		var cn := Node3D.new()
		cn.name = "OctagonColumn_%d" % i
		cn.position = pos
		cn.rotation = Vector3(0.0, -ang, 0.0)
		oct.add_child(cn)

		# Two-tone Victorian cast-iron column: green shaft + ochre base/capital/trunnion saddle + brass collars
		_add_solid_box(cn, "ColBasePlinth", Vector3(0.0, 0.55, 0.0), Vector3(0.95, 1.10, 0.95), m_ochre)
		_add_mesh_cyl(cn, "ColGreenShaft", Vector3(0.0, col_h * 0.5, 0.0), 0.36, col_h - 1.4, Vector3.ZERO, m_green, 12)
		_add_mesh_box(cn, "BeamTrunnionSaddle", Vector3(0.0, 8.2, 0.0), Vector3(1.10, 0.72, 1.10), Vector3.ZERO, m_ochre)
		_add_mesh_box(cn, "ColCapital", Vector3(0.0, col_h - 0.35, 0.0), Vector3(1.15, 0.70, 1.15), Vector3.ZERO, m_ochre)
		for by: float in [1.2, 4.0, 7.6, 11.4]:
			_add_mesh_cyl(cn, "BrassCollar_%d" % int(by), Vector3(0.0, by, 0.0), 0.42, 0.14, Vector3.ZERO, m_brass, 12)
		# Exposed copper steam pipe & bronze water riser on alternating columns
		var riser_mat := m_copper if i % 2 == 0 else m_bronze
		_add_mesh_cyl(cn, "BusRiserPipe", Vector3(0.46, col_h * 0.5, 0.0), 0.11, col_h - 0.6, Vector3.ZERO, riser_mat, 10)
		# StaticBody3D column shaft collision
		var sb := StaticBody3D.new()
		sb.name = "ColShaftCol"
		var col := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = 0.40
		cs.height = col_h
		col.shape = cs
		col.position = Vector3(0.0, col_h * 0.5, 0.0)
		sb.add_child(col)
		cn.add_child(sb)

		# Victorian scroll-filigree spandrel arch panels between adjacent columns (strictly CAST_SHADOW_OFF!)
		var mid_ang := ang + PI / 8.0
		var mid_r := oct_r * cos(PI / 8.0)
		var mpos := Vector3(cos(mid_ang) * mid_r, 0.0, sin(mid_ang) * mid_r)
		var mrot := Vector3(0.0, -mid_ang, 0.0)
		for ay: float in [3.5, 7.5, 11.5]:
			var sp_mi := _add_mesh_box(oct, "FiligreeSpandrel_%d_%d" % [i, int(ay)], mpos + Vector3(0.0, ay, 0.0), Vector3(0.18, 0.62, chord - 0.4), mrot, m_green)
			sp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sc_mi := _add_mesh_cyl(oct, "ScrollMedallion_%d_%d" % [i, int(ay)], mpos + Vector3(0.0, ay - 0.36, 0.0), 0.32, 0.14, Vector3(0.0, -mid_ang, PI * 0.5), m_ochre, 10)
			sc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Variant C: Cyan-flame scorch ring on SE octagon columns
		if variant_mode == 2 and (i == 0 or i == 1):
			var cg := _add_mesh_cyl(cn, "CyanBlastHalo", Vector3(0.0, 2.2, 0.0), 0.52, 1.4, Vector3.ZERO, m_cyan, 10)
			cg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ── 4. Top Octagonal Skylight Truss Roof (y=12.2..18.6m, 12x8m AP_Oculus) ────

func _build_skylight_truss_roof(
	root: Node3D,
	m_ochre: StandardMaterial3D,
	m_green: StandardMaterial3D,
	m_steel: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_glass_like: StandardMaterial3D
) -> void:
	var roof := Node3D.new()
	roof.name = "SkylightTrussRoof_Oculus"
	root.add_child(roof)

	# Center (12, 16); AP_Oculus open skylight well: 12.0 x 8.0m -> x in [6..18], z in [12..20] at y = crown_y (18.6m)
	var oc_x0 := 6.0
	var oc_x1 := 18.0
	var oc_z0 := 12.0
	var oc_z1 := 20.0

	# 4 heavy perimeter roof slopes rising from y=eave_y(12.2m) to y=crown_y(18.6m) around the 12x8m oculus
	# North roof truss slope (z: 0.4 -> 12.0) & South slope (z: 31.6 -> 20.0)
	for rx: float in [2.0, 6.0, 12.0, 18.0, 22.0]:
		_add_truss_between(roof, "RoofTrussN_%d" % int(rx), Vector3(rx, eave_y, 0.6), Vector3(clampf(rx, oc_x0, oc_x1), crown_y, oc_z0), 0.34, 0.44, m_ochre)
		_add_truss_between(roof, "RoofTrussS_%d" % int(rx), Vector3(rx, eave_y, hall_depth - 0.6), Vector3(clampf(rx, oc_x0, oc_x1), crown_y, oc_z1), 0.34, 0.44, m_ochre)
	# West roof truss slope (x: 0.4 -> 6.0) & East slope (x: 23.6 -> 18.0)
	for rz: float in [12.0, 16.0, 20.0]:
		_add_truss_between(roof, "RoofTrussW_%d" % int(rz), Vector3(0.6, eave_y, rz), Vector3(oc_x0, crown_y, rz), 0.34, 0.44, m_green)
		_add_truss_between(roof, "RoofTrussE_%d" % int(rz), Vector3(hall_width - 0.6, eave_y, rz), Vector3(oc_x1, crown_y, rz), 0.34, 0.44, m_green)

	# Sloped translucent skylight glazing skirts flanking the open AP_Oculus (strictly CAST_SHADOW_OFF!)
	var gl_n := _add_mesh_box(roof, "RoofGlazingN", Vector3(12.0, (eave_y + crown_y) * 0.5 + 0.15, 6.2), Vector3(22.0, 0.10, 13.0), Vector3(-0.50, 0.0, 0.0), m_glass_like)
	gl_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gl_s := _add_mesh_box(roof, "RoofGlazingS", Vector3(12.0, (eave_y + crown_y) * 0.5 + 0.15, 25.8), Vector3(22.0, 0.10, 13.0), Vector3(0.50, 0.0, 0.0), m_glass_like)
	gl_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 12.0 x 8.0m AP_Oculus open crown collar frame at y = 18.6m
	_add_mesh_box(roof, "OculusBeamN", Vector3(12.0, crown_y, oc_z0), Vector3(12.6, 0.50, 0.45), Vector3.ZERO, m_steel)
	_add_mesh_box(roof, "OculusBeamS", Vector3(12.0, crown_y, oc_z1), Vector3(12.6, 0.50, 0.45), Vector3.ZERO, m_steel)
	_add_mesh_box(roof, "OculusBeamW", Vector3(oc_x0, crown_y, 16.0), Vector3(0.45, 0.50, 8.0), Vector3.ZERO, m_steel)
	_add_mesh_box(roof, "OculusBeamE", Vector3(oc_x1, crown_y, 16.0), Vector3(0.45, 0.50, 8.0), Vector3.ZERO, m_steel)
	_add_mesh_box(roof, "OculusBrassTrimN", Vector3(12.0, crown_y - 0.28, oc_z0), Vector3(12.4, 0.10, 0.52), Vector3.ZERO, m_brass)
	_add_mesh_box(roof, "OculusBrassTrimS", Vector3(12.0, crown_y - 0.28, oc_z1), Vector3(12.4, 0.10, 0.52), Vector3.ZERO, m_brass)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _add_occluder(parent: Node3D, occ_name: String, pos: Vector3, sz: Vector3) -> void:
	var occ := OccluderInstance3D.new()
	occ.name = occ_name
	var bo := BoxOccluder3D.new()
	bo.size = sz
	occ.occluder = bo
	occ.position = pos
	parent.add_child(occ)

func _add_truss_between(parent: Node3D, node_name: String, p0: Vector3, p1: Vector3, w: float, h: float, mat_res: Material) -> MeshInstance3D:
	var delta := p1 - p0
	var length := delta.length()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = Vector3(w, h, maxf(0.1, length + 0.10))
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
