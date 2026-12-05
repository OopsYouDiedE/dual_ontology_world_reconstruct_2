@tool
class_name F15TenementShellAndVaultsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F15 · 爱丁堡叠层坡地石屋（S07-01，24×28×24m）叠层砂岩石屋群、山体挡土背墙与砖石筒拱外壳复合构件：
## 1) 东西两侧 0.8m 厚煤烟熏黑苏格兰砂岩叠层排屋（4m 山墙开间，实心箱体内核挂 OccluderInstance3D，
##    粗石墙凸起包络为平整 BoxShape3D 防刮停）+ 顶部陡石板斜屋面与老虎窗
## 2) 南高北低 1.0m 山体挡土背墙 + 连续砖石筒拱托举 E2(+8m) Royal Mile 高架主街（按 4m 模数实心封底防漏光）
## 3) 精准留出全部 6 个端口：S/E2 AP_Nave(12×8)（变体 C 砖墙封死上街亮口）、N/E0 AP_Nave(12×8)、
##    E,W/E1 AP_Gallery(6×4)、N/E-1 AP_Door(2.4×3.2)、UP/E3 AP_Shaft(12×8)

const F15Mats := preload("res://levels/liminal_64/batch_02/f15/F15Materials.gd")

@export_enum("A_Canonical", "B_FloodPeakFloatingBridge", "C_DoubleLoopCellarCut") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("Tenement Hillside Envelope")
@export var lot_width: float = 24.0:
	set(v):
		lot_width = maxf(18.0, v)
		shape_changed()
@export var lot_depth: float = 28.0:
	set(v):
		lot_depth = maxf(20.0, v)
		shape_changed()
@export var base_y: float = -8.0:
	set(v):
		base_y = v
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [lot_width, lot_depth, base_y]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(lot_width, 0.0, 0.0)),
		to_plan(Vector3(lot_width, 0.0, lot_depth)),
		to_plan(Vector3(0.0, 0.0, lot_depth)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_stone := F15Mats.soot_sandstone()
	var m_cobble := F15Mats.rain_granite_cobble()
	var m_coping := F15Mats.honed_sandstone_coping()
	var m_slate := F15Mats.slate_pitched_roof()
	var m_iron := F15Mats.black_cast_iron_stair()
	var m_sign := F15Mats.porcelain_close_sign()
	var m_bronze := F15Mats.bronze_culvert()
	var m_water := F15Mats.close_flood_water()

	var root := _make_group("F15TenementShellAndVaultsRoot")
	_build_tenement_blocks_and_roofs(root, m_stone, m_coping, m_slate, m_iron, m_sign, m_bronze)
	_build_hillside_retaining_and_vaults(root, m_stone, m_cobble, m_coping, m_water)
	_build_north_south_portal_walls(root, m_stone, m_coping, m_iron)

# ── 1. West (x:0..10.5) & East (x:13.5..24) Stacked Sandstone Tenement Blocks ─

func _build_tenement_blocks_and_roofs(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_slate: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_sign: StandardMaterial3D,
	m_bronze: StandardMaterial3D
) -> void:
	var tg := Node3D.new()
	tg.name = "StackedSandstoneTenements"
	root.add_child(tg)

	# Central Close x in [10.5..13.5] (3.0m wide).
	# Tenement cores split around z in [11.0..17.0] at E1 (y=4..8m) to keep E,W/E1 AP_Gallery(6x4) open!
	for scfg in [
		{"tag": "West", "x0": 0.0, "x1": 10.5, "face_x": 10.5, "in_x": 1.0},
		{"tag": "East", "x0": 13.5, "x1": 24.0, "face_x": 13.5, "in_x": -1.0},
	]:
		var tag: String = scfg["tag"]
		var x0: float = scfg["x0"]
		var x1: float = scfg["x1"]
		var fx: float = scfg["face_x"]
		var in_x: float = scfg["in_x"]
		var cx := (x0 + x1) * 0.5
		var bw := x1 - x0  # 10.5m

		# North wing block (z: 0.8..11.0, y: -8..12m) — solid core with flat BoxShape3D & OccluderInstance3D
		_add_solid_box(tg, "TenementCoreN_%s" % tag, Vector3(cx, 2.0, 5.9), Vector3(bw - 0.4, 20.0, 10.2), m_stone)
		_add_occluder(tg, "TenementOccN_%s" % tag, Vector3(cx, 2.0, 5.9), Vector3(bw - 1.2, 19.2, 9.6))

		# South wing block (z: 17.0..27.2, y: -8..12m) — solid core with flat BoxShape3D & OccluderInstance3D
		_add_solid_box(tg, "TenementCoreS_%s" % tag, Vector3(cx, 2.0, 22.1), Vector3(bw - 0.4, 20.0, 10.2), m_stone)
		_add_occluder(tg, "TenementOccS_%s" % tag, Vector3(cx, 2.0, 22.1), Vector3(bw - 1.2, 19.2, 9.6))

		# Mid gallery bridge zone (z: 11.0..17.0): solid below E1 (y=-8..4m) and above E1 (y=8..12m),
		# leaving E,W/E1 AP_Gallery(6x4) completely open at y=4..8m!
		_add_solid_box(tg, "TenementMidLow_%s" % tag, Vector3(cx, -2.0, 14.0), Vector3(bw - 0.4, 12.0, 6.0), m_stone)
		_add_solid_box(tg, "TenementMidHi_%s" % tag, Vector3(cx, 10.0, 14.0), Vector3(bw - 0.4, 4.0, 6.0), m_stone)
		_add_mesh_box(tg, "GalleryLintel_%s" % tag, Vector3(cx, 8.15, 14.0), Vector3(bw, 0.34, 6.4), Vector3.ZERO, m_coping)

		# 4m Gable Bay Architectural Detailing along the Close facade (visual trim outside flat collision box)
		for bay in 7:
			var bz := 2.0 + float(bay) * 4.0
			# Vertical stone bay pilaster & bronze downpipe
			_add_mesh_box(tg, "BayQuoin_%s_%d" % [tag, bay], Vector3(fx - in_x * 0.14, 6.0, bz - 1.9), Vector3(0.28, 12.0, 0.42), Vector3.ZERO, m_coping)
			if bay % 2 == 0:
				_add_mesh_cyl(tg, "BronzePipe_%s_%d" % [tag, bay], Vector3(fx - in_x * 0.10, 6.0, bz + 1.6), 0.08, 12.0, Vector3.ZERO, m_bronze, 8)
			# Honed sandstone window sills & lintels on upper stories
			for wy: float in [2.0, 6.0, 10.0]:
				if wy == 6.0 and bz > 10.5 and bz < 17.5:
					continue
				_add_mesh_box(tg, "WinSill_%s_%d_%d" % [tag, bay, int(wy)], Vector3(fx - in_x * 0.12, wy - 0.85, bz), Vector3(0.28, 0.18, 1.50), Vector3.ZERO, m_coping)
				_add_mesh_box(tg, "WinFrame_%s_%d_%d" % [tag, bay, int(wy)], Vector3(fx - in_x * 0.16, wy, bz), Vector3(0.18, 1.55, 1.35), Vector3.ZERO, m_iron)
			if bay == 1 or bay == 5:
				_add_mesh_box(tg, "CloseSign_%s_%d" % [tag, bay], Vector3(fx - in_x * 0.08, 3.2, bz), Vector3(0.06, 0.34, 0.95), Vector3.ZERO, m_sign)

		# Steep Slate Pitched Roofs (y=12.0..15.8m) flanking UP/E3 AP_Shaft(12x8) open center (x:6..18, z:10..18)
		var roof_cx := 3.0 if tag == "West" else 21.0
		var tilt := -0.68 if tag == "West" else 0.68
		_add_mesh_box(tg, "SlatePitchedRoof_%s" % tag, Vector3(roof_cx, 13.9, 14.0), Vector3(6.8, 0.32, 26.8), Vector3(0.0, 0.0, tilt), m_slate)
		# Dormer gables & chimney stacks riding along the pitched roofs (skipping z=10..18 shaft zone)
		for dz: float in [4.0, 8.0, 20.0, 24.0]:
			_add_mesh_box(tg, "DormerBox_%s_%d" % [tag, int(dz)], Vector3(fx - in_x * 2.2, 13.4, dz), Vector3(1.8, 2.0, 1.8), Vector3.ZERO, m_stone)
			_add_mesh_box(tg, "DormerCap_%s_%d" % [tag, int(dz)], Vector3(fx - in_x * 2.2, 14.5, dz), Vector3(2.0, 0.28, 2.0), Vector3.ZERO, m_slate)
		_add_mesh_box(tg, "ChimneyStack_%s_N" % tag, Vector3(roof_cx - in_x * 1.6, 15.8, 5.0), Vector3(1.2, 3.2, 1.6), Vector3.ZERO, m_stone)
		_add_mesh_box(tg, "ChimneyStack_%s_S" % tag, Vector3(roof_cx - in_x * 1.6, 15.8, 23.0), Vector3(1.2, 3.2, 1.6), Vector3.ZERO, m_stone)

# ── 2. Hillside 4m-Module Bedrock Seal + Masonry Barrel Vaults under Royal Mile

func _build_hillside_retaining_and_vaults(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_cobble: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_water: StandardMaterial3D
) -> void:
	var vg := Node3D.new()
	vg.name = "HillsideVaultsAndRoyalMile"
	root.add_child(vg)

	# 4m-module solid sub-grade stepped floor sealing hillside seams against light leaks
	_add_solid_box(vg, "CloseBed_Em2_N", Vector3(12.0, -8.35, 14.0), Vector3(24.0, 0.70, 28.0), m_cobble)
	_add_solid_box(vg, "CloseBed_Em1_Mid", Vector3(12.0, -4.35, 18.0), Vector3(5.0, 0.70, 20.0), m_cobble)
	_add_solid_box(vg, "CloseBed_E0_Valley", Vector3(12.0, -0.35, 6.0), Vector3(5.0, 0.70, 12.0), m_cobble)

	# Continuous Masonry Barrel Vaults (z = 16.0..28.0, y = 4.2..7.2m) supporting E2(+8m) Royal Mile street
	for vz: float in [17.0, 20.5, 24.0, 27.0]:
		_add_mesh_box(vg, "BarrelVaultArchL_%d" % int(vz), Vector3(11.1, 6.2, vz), Vector3(1.8, 0.75, 2.2), Vector3(0.0, 0.0, 0.52), m_stone)
		_add_mesh_box(vg, "BarrelVaultArchR_%d" % int(vz), Vector3(12.9, 6.2, vz), Vector3(1.8, 0.75, 2.2), Vector3(0.0, 0.0, -0.52), m_stone)
		_add_mesh_box(vg, "BarrelVaultKey_%d" % int(vz), Vector3(12.0, 6.85, vz), Vector3(1.4, 0.70, 2.2), Vector3.ZERO, m_coping)

	# E2 (+8.0m) Royal Mile Elevated Cobblestone Street Deck (0.8m solid slab, z = 18.0..28.0)
	_add_solid_box(vg, "RoyalMileElevatedDeck_E2", Vector3(12.0, 7.60, 23.0), Vector3(12.0, 0.80, 10.0), m_cobble)
	_add_mesh_box(vg, "RoyalMileParapetEdge", Vector3(12.0, 8.12, 18.1), Vector3(12.0, 0.24, 0.36), Vector3.ZERO, m_coping)

	# Variant B: Flood-peak dark water filling lower covered Close (cast_shadow = OFF)
	if variant_mode == 1:
		var w_low := _add_mesh_box(vg, "CloseFloodWater_Em1", Vector3(12.0, -3.2, 14.0), Vector3(4.0, 0.14, 26.0), Vector3.ZERO, m_water)
		w_low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var w_e0 := _add_mesh_box(vg, "CloseFloodWater_E0", Vector3(12.0, 0.35, 6.0), Vector3(4.0, 0.12, 11.6), Vector3.ZERO, m_water)
		w_e0.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ── 3. North & South 1.0m Retaining & Portal Walls (Exact 6-Port Openings) ────

func _build_north_south_portal_walls(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_iron: StandardMaterial3D
) -> void:
	var pw := Node3D.new()
	pw.name = "NorthSouthPortalWalls"
	root.add_child(pw)

	var wt := 1.0
	var w := lot_width  # 24.0m

	# South 1.0m Hillside Retaining Back Wall (z = 27.5):
	# Solid below E2 (y = -8..+8m) with OccluderInstance3D
	_add_solid_box(pw, "SouthRetainWall_Low", Vector3(w * 0.5, 0.0, lot_depth - wt * 0.5), Vector3(w, 16.0, wt), m_stone)
	_add_occluder(pw, "SouthRetainOcc_Low", Vector3(w * 0.5, 0.0, lot_depth - wt * 0.5), Vector3(w - 0.8, 15.6, 0.85))
	# Upper South E2 (+8..16m): flanks S/E2 AP_Nave(12x8) (x in [6..18])
	_add_solid_box(pw, "SouthUpper_W", Vector3(3.0, 12.0, lot_depth - wt * 0.5), Vector3(6.0, 8.0, wt), m_stone)
	_add_solid_box(pw, "SouthUpper_E", Vector3(21.0, 12.0, lot_depth - wt * 0.5), Vector3(6.0, 8.0, wt), m_stone)

	# Variant C: Brick wall seals the upper Royal Mile bright portal (x in [6..18], y in [8..16])!
	if variant_mode == 2:
		_add_solid_box(pw, "SouthPortalBrickSeal_VarC", Vector3(12.0, 12.0, lot_depth - wt * 0.5), Vector3(12.0, 8.0, wt), m_stone)
		_add_occluder(pw, "SouthSealOcc_VarC", Vector3(12.0, 12.0, lot_depth - wt * 0.5), Vector3(11.6, 7.6, 0.85))
	else:
		_add_mesh_box(pw, "SouthPortalArchTop", Vector3(12.0, 15.75, lot_depth - wt * 0.5), Vector3(12.6, 0.45, wt + 0.20), Vector3.ZERO, m_coping)

	# North 1.0m Valley Portal Wall (z = 0.5):
	# - E-2 (-8..-4m): solid foundation
	# - E-1 (-4..0m): exact N/E-1 AP_Door(2.4x3.2) at x in [10.8..13.2], y in [-4.0..-0.8]
	# - E0..E1 (0..8m): exact N/E0 AP_Nave(12x8) open at x in [6..18]
	# - E2..E3 (8..16m): flanking gable walls
	_add_solid_box(pw, "NorthBase_Em2", Vector3(w * 0.5, -6.0, wt * 0.5), Vector3(w, 4.0, wt), m_stone)
	_add_solid_box(pw, "NorthEm1_W", Vector3(5.4, -2.0, wt * 0.5), Vector3(10.8, 4.0, wt), m_stone)
	_add_solid_box(pw, "NorthEm1_E", Vector3(18.6, -2.0, wt * 0.5), Vector3(10.8, 4.0, wt), m_stone)
	_add_solid_box(pw, "NorthEm1_DoorHead", Vector3(12.0, -0.4, wt * 0.5), Vector3(2.4, 0.8, wt), m_stone)
	_add_mesh_box(pw, "NorthEm1_DoorTrim", Vector3(12.0, -0.75, wt * 0.5), Vector3(2.7, 0.20, wt + 0.14), Vector3.ZERO, m_iron)
	_add_solid_box(pw, "NorthUpper_W", Vector3(3.0, 8.0, wt * 0.5), Vector3(6.0, 16.0, wt), m_stone)
	_add_solid_box(pw, "NorthUpper_E", Vector3(21.0, 8.0, wt * 0.5), Vector3(6.0, 16.0, wt), m_stone)
	_add_mesh_box(pw, "NorthNaveLintel", Vector3(12.0, 8.15, wt * 0.5), Vector3(12.6, 0.42, wt + 0.20), Vector3.ZERO, m_coping)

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

func _add_mesh_cyl(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, rot: Vector3, mat_res: Material, segs: int = 10) -> MeshInstance3D:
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
