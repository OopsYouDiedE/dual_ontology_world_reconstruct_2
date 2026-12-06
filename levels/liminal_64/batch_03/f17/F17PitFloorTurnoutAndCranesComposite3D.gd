@tool
class_name F17PitFloorTurnoutAndCranesComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F17 · 同心阶梯露天采石场（S10-03，44×44×20m）—
## 1) E-2(-8m) 采坑底石坪、铸铁排水篦子门槛、矿车转盘、水泵作业棚与 <=28° 水潭上岸防软锁斜坡
## 2) 正中 (22.0, -8.0, 22.0) 黄铜测绘标桩与拱石爆破掩体（S-03 不动点）
## 3) 8m 间距焦油黑木人字扒杆起重机架、钢索拉线、高架木溜槽与切分视距的方正荒料石块堆

const F17Mat := preload("res://levels/liminal_64/batch_03/f17/F17Materials.gd")
const CENTER := Vector3(22.0, -8.0, 22.0)

@export_group("Variant State")
@export_enum("A_Canonical", "B_FloodedPitBasketQ2", "C_AxiomRockslideChute") var variant_mode: int = 0:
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
		to_plan(Vector3(10.0, 0.0, 10.0)),
		to_plan(Vector3(34.0, 0.0, 10.0)),
		to_plan(Vector3(34.0, 0.0, 34.0)),
		to_plan(Vector3(10.0, 0.0, 34.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"timber": F17Mat.tarred_derrick_timber(),
		"slate": F17Mat.split_welsh_slate(),
		"dust": F17Mat.stone_dust_bench(),
		"chisel": F17Mat.fresh_chiseled_edge(),
		"brass": F17Mat.brass_winch_handle(),
		"porcelain": F17Mat.porcelain_bench_sign(),
		"iron": F17Mat.cast_iron_flume(),
		"water": F17Mat.quarry_pool_water(),
		"lamp": F17Mat.carbide_lamp_glow(),
		"chalk": F17Mat.chalk_wheel_rut(),
	}

	_build_pit_floor_turntable_and_pump_shed(mats)
	_build_central_survey_marker_and_blast_shelter(mats)
	_build_derrick_cranes_chute_and_quarry_blocks(mats)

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

# ── 1. E-2(-8m) Quarry Pit Floor, Drainage Grates, Turntable & Pump Shed ─────

func _build_pit_floor_turntable_and_pump_shed(mats: Dictionary) -> void:
	var grp := _make_group("Em2_PitFloorTurntableAndPump")
	var is_var_b := (variant_mode == 1)

	# E-2(-8m) Split Welsh Slate pit floor slabs flanking the NE sump pool (x=25..31, z=13..19)
	# The slabs close the E-3 sump from above, so they carry a stair hatch x 23.7..28.0, z 25.0..27.4 over the
	# sump exit ramp (>= 1.5 m headroom at the hatch's west lip). Slabs are split around the hatch, same top y=-8.0.
	_add_walkable_box(grp, "PitFloor_West", Vector3(11.7, 0.60, 20.0), Vector3(17.85, -8.30, 22.0), mats["slate"])
	_add_walkable_box(grp, "PitFloor_West_HatchN", Vector3(1.3, 0.60, 13.0), Vector3(24.35, -8.30, 18.5), mats["slate"])
	_add_walkable_box(grp, "PitFloor_West_HatchS", Vector3(1.3, 0.60, 4.6), Vector3(24.35, -8.30, 29.7), mats["slate"])
	_add_walkable_box(grp, "PitFloor_SouthEast", Vector3(7.0, 0.60, 6.0), Vector3(28.5, -8.30, 22.0), mats["slate"])
	_add_walkable_box(grp, "PitFloor_SouthEast_HatchS", Vector3(7.0, 0.60, 4.6), Vector3(28.5, -8.30, 29.7), mats["slate"])
	_add_walkable_box(grp, "PitFloor_SouthEast_HatchE", Vector3(4.0, 0.60, 2.4), Vector3(30.0, -8.30, 26.2), mats["slate"])
	# Sunken quarry sump pool floor at y = -9.2m (walkable) + 21.8-deg shore exit ramps (anti-softlock <= 28 deg)
	_add_walkable_box(grp, "SumpPoolBed", Vector3(7.0, 0.60, 7.0), Vector3(28.5, -9.50, 15.5), mats["dust"])
	var exit_deg := rad_to_deg(atan2(1.2, 3.0)) # 21.8 deg <= 28 deg
	_add_walkable_box(grp, "PoolExitRamp_W", Vector3(3.23, 0.30, 5.4),
		Vector3(26.2, -8.62, 15.5), mats["dust"], Vector3(0.0, 0.0, -exit_deg))
	_add_walkable_box(grp, "PoolExitRamp_S", Vector3(5.4, 0.30, 3.23),
		Vector3(28.5, -8.62, 17.8), mats["dust"], Vector3(-exit_deg, 0.0, 0.0))

	# Sump pool water surface (SHADOW_CASTING_SETTING_OFF): Variant B floods higher + floats a timber barge
	var water_y := -7.45 if is_var_b else -8.85
	var water_w := 19.2 if is_var_b else 6.8
	var water_d := 19.2 if is_var_b else 6.8
	var water_pos := Vector3(22.0, water_y, 22.0) if is_var_b else Vector3(28.5, water_y, 15.5)
	_add_box(grp, "QuarryPoolWater", Vector3(water_w, 0.08, water_d), water_pos, mats["water"], Vector3.ZERO, false)
	if is_var_b:
		_add_walkable_box(grp, "FloodedTimberBarge", Vector3(4.2, 0.38, 6.4), Vector3(26.0, -7.26, 18.0), mats["timber"])

	# 4 Cast-Iron Drainage Grate Thresholds around pit perimeter (walkable)
	var grate_poses: Array[Dictionary] = [
		{"n": "DrainGrate_W", "p": Vector3(12.6, -7.96, 22.0), "s": Vector3(1.2, 0.08, 3.2)},
		{"n": "DrainGrate_E", "p": Vector3(31.4, -7.96, 22.0), "s": Vector3(1.2, 0.08, 3.2)},
		{"n": "DrainGrate_N", "p": Vector3(22.0, -7.96, 12.6), "s": Vector3(3.2, 0.08, 1.2)},
		{"n": "DrainGrate_S", "p": Vector3(22.0, -7.96, 31.4), "s": Vector3(3.2, 0.08, 1.2)},
	]
	for gp in grate_poses:
		_add_walkable_box(grp, gp["n"], gp["s"], gp["p"], mats["iron"])

	# Minecart Turntable at West Pit Floor (16.5, -8.0, 22.0, diameter 3.6m, walkable)
	var tt := _make_group("MinecartTurntable", grp)
	tt.position = Vector3(16.5, -8.0, 22.0)
	var tt_sb := StaticBody3D.new()
	tt_sb.name = "TurntableBody"
	tt_sb.add_to_group(&"walkable")
	tt.add_child(tt_sb)
	_add_cyl(tt_sb, "TurntablePlate", 1.80, 1.84, 0.14, Vector3(0.0, 0.07, 0.0), mats["iron"], Vector3.ZERO, 24)
	var tcol := CollisionShape3D.new()
	tcol.name = "Col"
	var tcyl := CylinderShape3D.new()
	tcyl.radius = 1.82
	tcyl.height = 0.14
	tcol.shape = tcyl
	tcol.position = Vector3(0.0, 0.07, 0.0)
	tt_sb.add_child(tcol)
	# Orthogonal rail strips & brass pivot cap on turntable + chalk wheel ruts radiating outward
	for r_off: float in [-0.45, 0.45]:
		_add_box(tt, "RailX_%d" % int(r_off * 100), Vector3(3.5, 0.05, 0.08), Vector3(0.0, 0.16, r_off), mats["chisel"], Vector3.ZERO, false)
		_add_box(tt, "RailZ_%d" % int(r_off * 100), Vector3(0.08, 0.05, 3.5), Vector3(r_off, 0.16, 0.0), mats["chisel"], Vector3.ZERO, false)
	_add_cyl(tt, "CenterBrassCap", 0.22, 0.24, 0.10, Vector3(0.0, 0.18, 0.0), mats["brass"], Vector3.ZERO, 12, false)
	_add_box(tt, "ChalkWheelRut_E", Vector3(4.2, 0.02, 1.1), Vector3(3.8, 0.015, 0.0), mats["chalk"], Vector3.ZERO, false)
	_add_box(tt, "ChalkWheelRut_N", Vector3(1.1, 0.02, 4.2), Vector3(0.0, 0.015, -3.8), mats["chalk"], Vector3.ZERO, false)

	# Pit-Bottom Dewatering Pump Work Shed (SW quadrant: 15.2, -8.0, 28.5)
	var shed := _make_group("PitPumpWorkShed", grp)
	shed.position = Vector3(15.2, -8.0, 28.5)
	for px: float in [-2.1, 2.1]:
		for pz: float in [-1.7, 1.7]:
			_add_box(shed, "ShedPost_%d_%d" % [int(px), int(pz)], Vector3(0.24, 3.2, 0.24),
				Vector3(px, 1.6, pz), mats["timber"])
	_add_box(shed, "ShedPitchRoof", Vector3(4.8, 0.22, 4.1), Vector3(0.0, 3.35, 0.0), mats["timber"], Vector3(10.0, 0.0, 0.0))
	# Cast-iron dewatering pump & brass handwheel + warm carbide work lamp
	_add_box(shed, "PumpBase", Vector3(1.8, 0.45, 1.4), Vector3(0.0, 0.225, 0.0), mats["slate"])
	_add_cyl(shed, "PumpVolute", 0.56, 0.62, 1.35, Vector3(0.0, 1.12, 0.0), mats["iron"], Vector3.ZERO, 16)
	_add_cyl(shed, "DischargePipe", 0.14, 0.14, 4.2, Vector3(0.0, 2.4, 0.0), mats["iron"], Vector3.ZERO, 12)
	_add_cyl(shed, "BrassPumpValve", 0.24, 0.24, 0.08, Vector3(0.62, 1.25, 0.0), mats["brass"], Vector3(0.0, 0.0, 90.0), 14)
	_add_cyl(shed, "ShedCarbideLamp", 0.14, 0.12, 0.26, Vector3(0.0, 2.85, -1.35), mats["lamp"], Vector3.ZERO, 10, false)

# ── 2. Center (22, -8, 22) Brass Survey Marker & Arched Blast Shelter (S-03) ─

func _build_central_survey_marker_and_blast_shelter(mats: Dictionary) -> void:
	var grp := _make_group("CentralSurveyMarker_S03")
	grp.position = CENTER

	# Three-step chiseled stone survey plinth + polished brass survey benchmark & tripod post
	_add_box(grp, "SurveyPlinth_1", Vector3(1.8, 0.30, 1.8), Vector3(0.0, 0.15, 0.0), mats["slate"])
	_add_box(grp, "SurveyPlinth_2", Vector3(1.3, 0.30, 1.3), Vector3(0.0, 0.45, 0.0), mats["chisel"])
	_add_cyl(grp, "BrassSurveyPillar", 0.14, 0.18, 1.35, Vector3(0.0, 1.25, 0.0), mats["brass"], Vector3.ZERO, 16)
	_add_cyl(grp, "BrassTheodolitePlate", 0.36, 0.32, 0.12, Vector3(0.0, 1.98, 0.0), mats["brass"], Vector3.ZERO, 20)
	_add_box(grp, "FixedPointPorcelainPlaque", Vector3(0.46, 0.24, 0.05), Vector3(0.0, 1.05, -0.22), mats["porcelain"], Vector3.ZERO, false)

	# Arched Stone Blast Shelter (S-03 refuge immediately South of survey marker, local z = +3.6m)
	var sh := _make_group("ArchedStoneBlastShelter", grp)
	sh.position = Vector3(0.0, 0.0, 3.8)
	_add_walkable_box(sh, "ShelterFloor", Vector3(3.4, 0.24, 3.0), Vector3(0.0, 0.12, 0.0), mats["dust"])
	_add_box(sh, "ShelterWall_W", Vector3(0.80, 2.5, 3.0), Vector3(-1.85, 1.25, 0.0), mats["slate"])
	_add_box(sh, "ShelterWall_E", Vector3(0.80, 2.5, 3.0), Vector3(1.85, 1.25, 0.0), mats["slate"])
	_add_box(sh, "ShelterWall_S", Vector3(4.5, 2.5, 0.80), Vector3(0.0, 1.25, 1.45), mats["slate"])
	_add_box(sh, "ShelterVaultRoof", Vector3(4.6, 0.72, 3.4), Vector3(0.0, 2.86, 0.15), mats["slate"])
	_add_box(sh, "ShelterCopingLip", Vector3(4.7, 0.14, 0.36), Vector3(0.0, 3.24, -1.42), mats["chisel"], Vector3.ZERO, false)
	_add_cyl(sh, "ShelterCarbideLamp", 0.14, 0.12, 0.24, Vector3(0.0, 2.25, 0.0), mats["lamp"], Vector3.ZERO, 10, false)

# ── 3. 8m-Spaced Timber Derrick Cranes, Overhead Chute & Quarry Ashlar Blocks

func _build_derrick_cranes_chute_and_quarry_blocks(mats: Dictionary) -> void:
	var grp := _make_group("DerricksChuteAndQuarryBlocks")
	var is_var_c := (variant_mode == 2)

	# 4 Tarred-Timber A-Frame Derrick Cranes spaced at 8m bench modules around the pit rim
	var derrick_poses: Array[Dictionary] = [
		{"n": "Derrick_NW", "p": Vector3(14.0, -4.0, 14.0), "yaw": 45.0},
		{"n": "Derrick_NE", "p": Vector3(30.0, -4.0, 14.0), "yaw": 135.0},
		{"n": "Derrick_SE", "p": Vector3(30.0, -4.0, 30.0), "yaw": -135.0},
		{"n": "Derrick_SW", "p": Vector3(14.0, -4.0, 30.0), "yaw": -45.0},
	]
	for ds in derrick_poses:
		var dn := _make_group(ds["n"], grp)
		dn.position = ds["p"]
		dn.rotation_degrees = Vector3(0.0, ds["yaw"], 0.0)
		# Heavy tarred-timber A-frame mast legs (14m tall) + iron apex sheave head
		_add_box(dn, "MastLeg_L", Vector3(0.42, 14.2, 0.42), Vector3(-1.35, 6.8, 0.0), mats["timber"], Vector3(0.0, 0.0, -10.0))
		_add_box(dn, "MastLeg_R", Vector3(0.42, 14.2, 0.42), Vector3(1.35, 6.8, 0.0), mats["timber"], Vector3(0.0, 0.0, 10.0))
		_add_box(dn, "CrossBrace_Mid", Vector3(2.8, 0.30, 0.30), Vector3(0.0, 5.5, 0.0), mats["timber"])
		_add_cyl(dn, "ApexSheaveHead", 0.46, 0.46, 0.42, Vector3(0.0, 13.7, 0.0), mats["iron"], Vector3(0.0, 0.0, 90.0), 14)
		# Cantilevered jib boom extending 9.5m over the quarry pit
		_add_box(dn, "JibBoom", Vector3(0.36, 0.36, 9.6), Vector3(0.0, 8.2, 4.2), mats["timber"], Vector3(-28.0, 0.0, 0.0))
		# Taut steel guy-wires anchoring mast top back to rim rock
		_add_cyl(dn, "GuyWire_BackL", 0.025, 0.025, 16.0, Vector3(-3.2, 7.2, -5.2), mats["iron"], Vector3(36.0, 0.0, -18.0), 6, false)
		_add_cyl(dn, "GuyWire_BackR", 0.025, 0.025, 16.0, Vector3(3.2, 7.2, -5.2), mats["iron"], Vector3(36.0, 0.0, 18.0), 6, false)
		# Base brass hand-crank winch drum
		_add_cyl(dn, "WinchDrum", 0.34, 0.34, 1.15, Vector3(0.0, 0.85, -0.65), mats["iron"], Vector3(0.0, 0.0, 90.0), 14)
		_add_cyl(dn, "BrassWinchCrank", 0.24, 0.24, 0.08, Vector3(0.68, 0.85, -0.65), mats["brass"], Vector3(0.0, 0.0, 90.0), 12)

	# Elevated Timber Rock Chute descending from East bench (x=34, y=0) toward pit floor (x=25.5, y=-4.5)
	var chute := _make_group("ElevatedTimberChute", grp)
	chute.position = Vector3(29.8, -2.2, 22.0)
	chute.rotation_degrees = Vector3(0.0, 0.0, 22.0)
	_add_box(chute, "ChuteBed", Vector3(9.6, 0.22, 1.85), Vector3.ZERO, mats["iron"])
	_add_box(chute, "ChuteSide_N", Vector3(9.6, 0.85, 0.18), Vector3(0.0, 0.48, -0.92), mats["timber"])
	_add_box(chute, "ChuteSide_S", Vector3(9.6, 0.85, 0.18), Vector3(0.0, 0.48, 0.92), mats["timber"])

	# Variant C: Rockslide spill beneath the timber chute (leaves pit floor perimeter passable)
	if is_var_c:
		var spill_chunks: Array[Dictionary] = [
			{"s": Vector3(2.2, 1.35, 2.0), "p": Vector3(25.2, -7.35, 22.0), "r": Vector3(12.0, 20.0, -16.0)},
			{"s": Vector3(1.6, 0.95, 1.7), "p": Vector3(26.6, -7.52, 20.6), "r": Vector3(-8.0, -32.0, 14.0)},
			{"s": Vector3(1.7, 0.88, 1.5), "p": Vector3(26.4, -7.56, 23.5), "r": Vector3(15.0, 42.0, -9.0)},
		]
		for si in range(spill_chunks.size()):
			var sc: Dictionary = spill_chunks[si]
			_add_box(grp, "RockslideSpill_%d" % si, sc["s"], sc["p"], mats["slate"], sc["r"])

	# 6 Stacked Square-Cut Quarry Ashlar Block Piles breaking long quarry sightlines (<= 38m).
	# Piles 1/2/4 sit clear of the Em2->Em1 haul ramp (z 28.8..32) and the sump stair hatch (x 23.7..32, z 25..27.4).
	var block_piles: Array[Dictionary] = [
		{"p": Vector3(18.5, -8.0, 16.2), "s": Vector3(2.4, 1.65, 1.9), "y": 12.0},
		{"p": Vector3(21.0, -8.0, 19.0), "s": Vector3(2.6, 1.85, 2.1), "y": -18.0},
		{"p": Vector3(17.0, -8.0, 26.4), "s": Vector3(2.2, 1.55, 1.8), "y": 24.0},
		{"p": Vector3(13.8, -8.0, 18.4), "s": Vector3(1.9, 1.45, 2.4), "y": 6.0},
		{"p": Vector3(30.4, -8.0, 21.4), "s": Vector3(2.1, 1.75, 1.9), "y": -28.0},
		{"p": Vector3(22.4, -8.0, 14.8), "s": Vector3(2.3, 1.50, 1.7), "y": 8.0},
	]
	for bi in range(block_piles.size()):
		var bp: Dictionary = block_piles[bi]
		var sz: Vector3 = bp["s"]
		var pos: Vector3 = bp["p"] + Vector3(0.0, sz.y * 0.5, 0.0)
		var rot := Vector3(0.0, float(bp["y"]), 0.0)
		_add_box(grp, "AshlarBlock_%d" % bi, sz, pos, mats["slate"], rot)
		_add_box(grp, "AshlarChiselCap_%d" % bi, Vector3(sz.x + 0.04, 0.08, sz.z + 0.04),
			pos + Vector3(0.0, sz.y * 0.5 + 0.02, 0.0), mats["chisel"], rot, false)
		var bsb := StaticBody3D.new()
		bsb.name = "AshlarCol_%d" % bi
		bsb.position = pos
		bsb.rotation_degrees = rot
		grp.add_child(bsb)
		var bcol := CollisionShape3D.new()
		bcol.name = "Col"
		var bbx := BoxShape3D.new()
		bbx.size = sz
		bcol.shape = bbx
		bsb.add_child(bcol)
