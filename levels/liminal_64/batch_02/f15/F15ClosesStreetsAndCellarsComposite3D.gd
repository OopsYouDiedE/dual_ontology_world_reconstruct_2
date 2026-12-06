@tool
class_name F15ClosesStreetsAndCellarsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F15 · 爱丁堡叠层坡地石屋（S07-01，24×28×24m）—
## 1) E-2(-8m) / E-1(-4m) 覆顶旧城密闭石巷与酒窖通廊（衔接 F15_N_Em1；变体 B 洪水浮桥，变体 C 自开地窖门露古街暗道）
## 2) E0(0m) 北侧低谷鹅卵石主街 + 中央 19° 密闭石巷坡道（沿 Z 向南爬升至 E2，<=28° 斜坡 Clip）
## 3) E2(+8m) 南侧 Royal Mile 坡顶石板平街与观景露台
## 4) 陡坡明敷青铜暗渠、白瓷水位碑与窗洞悬吊红色平衡锤

const F15Mat := preload("res://levels/liminal_64/batch_02/f15/F15Materials.gd")

@export_group("Variant State")
@export_enum("A_Canonical", "B_FloodPeakFloatingBridge", "C_DoubleLoopCellarCut") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(24.0, 0.0, 0.0)),
		to_plan(Vector3(24.0, 0.0, 28.0)),
		to_plan(Vector3(0.0, 0.0, 28.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"iron": F15Mat.black_cast_iron_stair(),
		"sandstone": F15Mat.soot_sandstone(),
		"cobble": F15Mat.rain_granite_cobble(),
		"coping": F15Mat.honed_sandstone_coping(),
		"brass": F15Mat.brass_lamp_valve(),
		"porcelain": F15Mat.porcelain_close_sign(),
		"red_weight": F15Mat.red_counterweight(),
		"bronze": F15Mat.bronze_culvert(),
		"water": F15Mat.close_flood_water(),
		"lamp": F15Mat.gas_streetlamp_glow(),
		"moss": F15Mat.moss_drain_stain(),
	}

	_build_em2_and_em1_cellars_and_old_close(mats)
	_build_e0_lower_street_and_19deg_close_ramp(mats)
	_build_e2_royal_mile_and_overlook_terrace(mats)
	_build_bronze_culvert_steles_and_counterweights(mats)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _make_group(node_name: String, parent: Node3D = null) -> Node3D:
	var g := Node3D.new()
	g.name = node_name
	if parent == null:
		g.set_meta(GENERATED_META, true)
		add_child(g)
	else:
		parent.add_child(g)
	return g

func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, radial_segs: int = 16, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = radial_segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_walkable_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos
	sb.rotation_degrees = rot_deg
	sb.add_to_group(&"walkable")
	parent.add_child(sb)
	_add_box(sb, "Mesh", size, Vector3.ZERO, mat)
	var col := CollisionShape3D.new()
	col.name = "Col"
	var bx := BoxShape3D.new()
	bx.size = size
	col.shape = bx
	sb.add_child(col)
	return sb

# ── 1. E-2(-8m) / E-1(-4m) Covered Old-Town Closes & Vaulted Cellars ─────────

func _build_em2_and_em1_cellars_and_old_close(mats: Dictionary) -> void:
	var grp := _make_group("Em2_Em1_CellarsAndVaultedClose")
	var is_var_b := (variant_mode == 1)
	var is_var_c := (variant_mode == 2)

	# E-2(-8m) Buried Old-Town Vaulted Street (Mary King's Close style, walkable)
	_add_walkable_box(grp, "Em2_BuriedStreetFloor", Vector3(18.0, 0.60, 20.0), Vector3(12.0, -8.30, 11.0), mats["cobble"])
	_add_box(grp, "Em2_VaultWall_W", Vector3(0.85, 3.8, 20.0), Vector3(3.4, -6.1, 11.0), mats["sandstone"])
	_add_box(grp, "Em2_VaultWall_E", Vector3(0.85, 3.8, 20.0), Vector3(20.6, -6.1, 11.0), mats["sandstone"])
	for ai in range(4):
		var az := 3.5 + float(ai) * 4.8
		_add_box(grp, "Em2_VaultArchRib_%d" % ai, Vector3(16.8, 0.55, 0.72), Vector3(12.0, -4.55, az), mats["sandstone"])

	# 21.8-deg return ramp ascending from E-2(-8.0m) to E-1(-4.0m) along West cellar wall
	var sub_deg := rad_to_deg(atan2(4.0, 10.0))
	_add_walkable_box(grp, "Ramp_Em2_to_Em1_22deg", Vector3(2.2, 0.40, 10.77),
		Vector3(5.6, -6.20, 13.0), mats["cobble"], Vector3(sub_deg, 0.0, 0.0))

	# E-1(-4m) Covered Stone Close & Wine-Cellar Gallery (complete anti-softlock slab, connects F15_N_Em1)
	_add_walkable_box(grp, "Em1_CloseMainSlab", Vector3(22.0, 0.60, 24.0), Vector3(12.0, -4.30, 12.0), mats["cobble"])
	_add_box(grp, "NorthEm1PortThreshold", Vector3(3.2, 0.06, 1.4), Vector3(12.0, -3.97, 0.7), mats["coping"], Vector3.ZERO, false)

	# Side vaulted wine-cellar bays along E-1 East wall
	for ci in range(3):
		var cz := 5.5 + float(ci) * 5.0
		_add_box(grp, "CellarPier_E_%d" % ci, Vector3(1.6, 3.6, 0.85), Vector3(19.8, -2.2, cz), mats["sandstone"])
		_add_cyl(grp, "CellarCask_%d" % ci, 0.48, 0.48, 1.15, Vector3(20.4, -3.45, cz + 2.2), mats["bronze"], Vector3(0.0, 0.0, 90.0), 14)

	# Self-opening Cellar Doorway at E-1 South bulkhead (x = 12.0, z = 19.2)
	var door := _make_group("SelfOpeningCellarDoor", grp)
	door.position = Vector3(12.0, -4.0, 19.2)
	_add_box(door, "DoorJamb_W", Vector3(0.35, 3.2, 0.45), Vector3(-1.15, 1.6, 0.0), mats["sandstone"])
	_add_box(door, "DoorJamb_E", Vector3(0.35, 3.2, 0.45), Vector3(1.15, 1.6, 0.0), mats["sandstone"])
	_add_box(door, "DoorLintel", Vector3(2.8, 0.42, 0.55), Vector3(0.0, 3.25, 0.0), mats["coping"])
	var door_open := 34.0 if is_var_c else 0.0
	var leaf := _make_group("CellarDoorLeaf", door)
	leaf.position = Vector3(-0.98, 0.0, 0.0)
	leaf.rotation_degrees = Vector3(0.0, door_open, 0.0)
	_add_box(leaf, "IronDoorPanel", Vector3(1.96, 3.0, 0.14), Vector3(0.98, 1.5, 0.0), mats["iron"])
	_add_cyl(leaf, "BrassDoorRing", 0.11, 0.11, 0.08, Vector3(1.68, 1.35, -0.10), mats["brass"], Vector3(90.0, 0.0, 0.0), 12, false)
	if is_var_c:
		# Warm beacon inside the cracked-open cellar passage leading to the vaulted shortcut
		_add_cyl(door, "CellarShortcutLamp", 0.14, 0.14, 0.24, Vector3(0.4, 2.35, 1.15), mats["lamp"], Vector3.ZERO, 10, false)

	# Variant B: Flood peak fills E-1 close & lifts a walkable floating stone bridge
	if is_var_b:
		_add_box(grp, "CloseFloodWaterSurface", Vector3(21.4, 0.08, 22.8),
			Vector3(12.0, -1.80, 11.8), mats["water"], Vector3.ZERO, false)
		_add_walkable_box(grp, "FloatingStoneSlabBridge", Vector3(3.2, 0.36, 16.0),
			Vector3(12.0, -1.62, 11.5), mats["coping"])

# ── 2. E0(0m) North Lower Cobble Street & Central 19-deg Covered Close Ramp ─

func _build_e0_lower_street_and_19deg_close_ramp(mats: Dictionary) -> void:
	var grp := _make_group("E0_LowerStreetAndCloseRamp")

	# E0(0m) North valley cobblestone main street (x = 0..24, z = 0..10.2, walkable)
	_add_walkable_box(grp, "E0_NorthCobbleStreet", Vector3(24.0, 0.56, 10.2), Vector3(12.0, -0.28, 5.1), mats["cobble"])
	_add_box(grp, "NorthStreetCurb_W", Vector3(2.4, 0.14, 10.2), Vector3(1.2, 0.05, 5.1), mats["coping"], Vector3.ZERO, false)
	_add_box(grp, "NorthStreetCurb_E", Vector3(2.4, 0.14, 10.2), Vector3(22.8, 0.05, 5.1), mats["coping"], Vector3.ZERO, false)

	# Two Edinburgh cast-iron gas streetlamps flanking the lower close mouth
	for sx: float in [8.4, 15.6]:
		var lp := _make_group("LowerGasLamp_%d" % int(sx), grp)
		lp.position = Vector3(sx, 0.0, 8.8)
		_add_cyl(lp, "LampPost", 0.08, 0.14, 3.4, Vector3(0.0, 1.7, 0.0), mats["iron"], Vector3.ZERO, 12)
		_add_cyl(lp, "LampLantern", 0.20, 0.15, 0.42, Vector3(0.0, 3.58, 0.0), mats["lamp"], Vector3.ZERO, 12, false)

	# Central 19-degree Covered Stone Close Ramp ascending South from E0(0.0m, z=6.0) to E2(+8.0m, z=21.0)
	# Rise = 8.0m over Horizontal run = 23.2m (actually z=4.5 -> z=20.5 is 16m => atan(8/16)=26.57 deg;
	# to hit exact ~19 deg: rise 8.0m / run 23.2m -> 19.03 deg, or two linked spans;
	# spanning z = 3.5 -> z = 26.7 would exceed z=20.5, so let's span z = 0.8 -> z = 24.0 (run 23.2m -> 19.03 deg!)
	# Wait: let's keep z = 1.5 .. 24.7 (mid z = 13.1, run = 23.2m, rise = 8.0m -> exact 19.03 deg, ending flush at E2 Royal Mile!)
	var ramp_run := 23.2
	var ramp_rise := 8.0
	var ramp_deg := rad_to_deg(atan2(ramp_rise, ramp_run)) # 19.03 deg <= 28 deg
	var ramp_len := sqrt(ramp_run * ramp_run + ramp_rise * ramp_rise) # 24.54m
	var ramp_mid_z := 13.1

	# Smooth walkable 19-degree ramp clip & stone bed
	_add_walkable_box(grp, "CentralCloseRamp_19deg", Vector3(3.6, 0.48, ramp_len),
		Vector3(12.0, 3.76, ramp_mid_z), mats["cobble"], Vector3(-ramp_deg, 0.0, 0.0))

	# Honed sandstone coping edges flanking the 19-deg covered close ramp
	_add_box(grp, "CloseRampCurb_W", Vector3(0.28, 0.24, ramp_len),
		Vector3(10.1, 4.10, ramp_mid_z), mats["coping"], Vector3(-ramp_deg, 0.0, 0.0), false)
	_add_box(grp, "CloseRampCurb_E", Vector3(0.28, 0.24, ramp_len),
		Vector3(13.9, 4.10, ramp_mid_z), mats["coping"], Vector3(-ramp_deg, 0.0, 0.0), false)

	# Covered Close sandstone cheek walls & 5 overhead stone vault arches framing the narrow canyon
	_add_box(grp, "CloseCheekWall_W", Vector3(0.75, 4.2, 16.0), Vector3(9.75, 4.8, 13.5), mats["sandstone"], Vector3(-ramp_deg, 0.0, 0.0))
	_add_box(grp, "CloseCheekWall_E", Vector3(0.75, 4.2, 16.0), Vector3(14.25, 4.8, 13.5), mats["sandstone"], Vector3(-ramp_deg, 0.0, 0.0))
	for ai in range(5):
		var az := 6.5 + float(ai) * 3.2
		var ay := (az - 1.5) * (ramp_rise / ramp_run) + 3.45
		_add_box(grp, "CloseArchBridge_%d" % ai, Vector3(4.8, 0.58, 0.85), Vector3(12.0, ay, az), mats["sandstone"])
		if ai == 0:
			_add_box(grp, "PorcelainCloseSign", Vector3(1.6, 0.36, 0.06), Vector3(12.0, ay, az - 0.46), mats["porcelain"], Vector3.ZERO, false)

# ── 3. E2(+8m) South Royal Mile Upper Street & Overlook Terrace ──────────────

func _build_e2_royal_mile_and_overlook_terrace(mats: Dictionary) -> void:
	var grp := _make_group("E2_RoyalMileAndOverlook")

	# South ridge Royal Mile flat sandstone street (x = 0..24, z = 20.5..28.0, y = +8.0m, walkable)
	# The 19-deg Close ramp (x 10.2..13.8) emerges through the street at z=24.6 (flush with the slab top),
	# so the slab is slotted over the ramp instead of covering it.
	_add_walkable_box(grp, "E2_RoyalMileMainSlab_W", Vector3(10.2, 0.65, 7.5), Vector3(5.1, 7.675, 24.25), mats["coping"])
	_add_walkable_box(grp, "E2_RoyalMileMainSlab_E", Vector3(10.2, 0.65, 7.5), Vector3(18.9, 7.675, 24.25), mats["coping"])
	_add_walkable_box(grp, "E2_RoyalMileMainSlab_S", Vector3(3.6, 0.65, 3.4), Vector3(12.0, 7.675, 26.3), mats["coping"])

	# Twin Overlook Terraces flanking the central Close exit (z = 17.2..20.5, overlooking deep close below)
	for side_x: float in [5.8, 18.2]:
		var tag := "W" if side_x < 12.0 else "E"
		_add_walkable_box(grp, "OverlookTerrace_%s" % tag, Vector3(8.2, 0.56, 3.4),
			Vector3(side_x, 7.72, 18.85), mats["coping"])
		# Sandstone balustrade plinth + black cast-iron overlook railing
		_add_box(grp, "TerraceCurb_%s" % tag, Vector3(8.2, 0.36, 0.36), Vector3(side_x, 8.18, 17.30), mats["sandstone"])
		_add_box(grp, "TerraceIronTopRail_%s" % tag, Vector3(8.2, 0.08, 0.08), Vector3(side_x, 9.15, 17.30), mats["iron"])
		for bi in range(6):
			var bx := side_x - 3.6 + float(bi) * 1.44
			_add_cyl(grp, "TerracePost_%s_%d" % [tag, bi], 0.04, 0.04, 0.85,
				Vector3(bx, 8.75, 17.30), mats["iron"], Vector3.ZERO, 8, false)
		# Upper Royal Mile gas streetlamp
		_add_cyl(grp, "UpperLampPost_%s" % tag, 0.08, 0.14, 3.4, Vector3(side_x, 9.7, 18.2), mats["iron"], Vector3.ZERO, 12)
		_add_cyl(grp, "UpperLampGlobe_%s" % tag, 0.20, 0.16, 0.42, Vector3(side_x, 11.55, 18.2), mats["lamp"], Vector3.ZERO, 12, false)

# ── 4. Exposed Bronze Slope Culvert, Porcelain Steles & Red Counterweights ───

func _build_bronze_culvert_steles_and_counterweights(mats: Dictionary) -> void:
	var grp := _make_group("CulvertStelesAndCounterweights")

	# 4a. Steep exposed bronze drainage culvert hugging East side of the 19-deg Close ramp (x = 14.85)
	var ramp_deg := rad_to_deg(atan2(8.0, 23.2))
	_add_cyl(grp, "ExposedBronzeCulvert", 0.28, 0.28, 22.8,
		Vector3(14.85, 3.65, 13.1), mats["bronze"], Vector3(90.0 - ramp_deg, 0.0, 0.0), 16)
	for fi in range(6):
		var fz := 4.5 + float(fi) * 3.4
		var fy := (fz - 1.5) * (8.0 / 23.2) - 0.35
		_add_cyl(grp, "CulvertBrassFlange_%d" % fi, 0.36, 0.36, 0.12,
			Vector3(14.85, fy, fz), mats["brass"], Vector3(90.0 - ramp_deg, 0.0, 0.0), 14)
	_add_box(grp, "CulvertMossStain", Vector3(1.2, 0.04, 5.2), Vector3(14.85, 0.02, 4.2), mats["moss"], Vector3.ZERO, false)

	# 4b. Two White Porcelain Water-Level Steles (E0 Lower Street & E-1 Cellar)
	var stele_poses: Array[Vector3] = [Vector3(9.1, 0.0, 8.2), Vector3(9.1, -4.0, 4.6)]
	for si in range(stele_poses.size()):
		var sp: Vector3 = stele_poses[si]
		var st := _make_group("WaterLevelStele_%d" % si, grp)
		st.position = sp
		_add_box(st, "StelePlinth", Vector3(0.75, 0.45, 0.55), Vector3(0.0, 0.225, 0.0), mats["sandstone"])
		_add_box(st, "SteleBody", Vector3(0.56, 2.65, 0.32), Vector3(0.0, 1.75, 0.0), mats["sandstone"])
		_add_box(st, "PorcelainGaugeFace", Vector3(0.42, 2.35, 0.05), Vector3(0.0, 1.78, -0.18), mats["porcelain"], Vector3.ZERO, false)
		for ti in range(4):
			_add_box(st, "MarkW%d" % ti, Vector3(0.36, 0.05, 0.03),
				Vector3(0.0, 0.85 + float(ti) * 0.55, -0.21), mats["brass"], Vector3.ZERO, false)

	# 4c. Four Hanging Red Counterweights outside tenement window bays (height indicates lift tier)
	var cw_y := 5.6 if variant_mode == 1 else (2.2 if variant_mode == 2 else 3.8)
	var cw_poses: Array[Vector3] = [
		Vector3(4.2, 0.0, 11.5),
		Vector3(19.8, 0.0, 11.5),
		Vector3(4.2, 0.0, 16.0),
		Vector3(19.8, 0.0, 16.0),
	]
	for wi in range(cw_poses.size()):
		var wp: Vector3 = cw_poses[wi]
		var cw := _make_group("WindowRedCounterweight_%d" % wi, grp)
		cw.position = wp
		# Overhead iron pulley bracket at y = +11.2m
		_add_box(cw, "PulleyBracket", Vector3(0.35, 0.25, 0.95), Vector3(0.0, 11.2, 0.0), mats["iron"])
		_add_cyl(cw, "PulleySheave", 0.24, 0.24, 0.12, Vector3(0.0, 11.0, 0.0), mats["brass"], Vector3(0.0, 0.0, 90.0), 14)
		# Steel cable descending from y=11.0 down to red counterweight
		var cable_h := maxf(0.8, 11.0 - cw_y)
		_add_cyl(cw, "WeightCable", 0.024, 0.024, cable_h, Vector3(0.0, cw_y + cable_h * 0.5, 0.0), mats["iron"], Vector3.ZERO, 8, false)
		# Bright industrial red cast-iron balance counterweight cylinder
		_add_cyl(cw, "RedCounterweightBody", 0.36, 0.36, 1.35, Vector3(0.0, cw_y, 0.0), mats["red_weight"], Vector3.ZERO, 16)
		_add_cyl(cw, "WeightBrassRing", 0.39, 0.39, 0.10, Vector3(0.0, cw_y + 0.52, 0.0), mats["brass"], Vector3.ZERO, 14)
