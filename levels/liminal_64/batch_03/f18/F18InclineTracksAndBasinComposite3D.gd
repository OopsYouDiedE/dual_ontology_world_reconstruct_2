@tool
class_name F18InclineTracksAndBasinComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F18 · 水压重力斜坡缆道（S10-04，16×48×24m）—
## 1) E-1(-4m) 下站泄压池外环廊、尾轮坑与排水暗渠（衔接 F18_S_Em1）
## 2) 26.6° 双轨斜坡道床（中轴齿条步梯 + 楔形变平轨端渡板）+ 中段 z=20..28, y=8m Abt Switch 会让错车段与中央安全岛
##    （变体 C 道岔尖轨被水锤掰弯切向东侧废弃采石支线木台）
## 3) 背坡青铜压载泄水管路与水箱溢流深色水渍带路标

const F18Mat := preload("res://levels/liminal_64/batch_03/f18/F18Materials.gd")
const SLOPE_RUN := 32.0
const SLOPE_RISE := 16.0

@export_group("Variant State")
@export_enum("A_Canonical", "B_MidLoopHorizontalBridge", "C_WaterHammerSwitchJam") var variant_mode: int = 0:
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
		to_plan(Vector3(16.0, 0.0, 0.0)),
		to_plan(Vector3(16.0, 0.0, 48.0)),
		to_plan(Vector3(0.0, 0.0, 48.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"rail": F18Mat.black_sleeper_rail(),
		"brick": F18Mat.wet_brick_viaduct(),
		"granite": F18Mat.granite_step_walk(),
		"brass_coping": F18Mat.honed_brass_coping(),
		"brass_valve": F18Mat.brass_water_valve(),
		"iron": F18Mat.cast_iron_tank(),
		"teak": F18Mat.teak_funicular_car(),
		"water": F18Mat.discharge_water(),
		"lamp": F18Mat.station_gaslamp_glow(),
	}

	_build_em1_discharge_basin_and_tail_sheave(mats)
	_build_incline_trackbed_abt_loop_and_island(mats)
	_build_backslope_ballast_pipes_and_water_stains(mats)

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

func _add_torus(parent: Node3D, node_name: String, inner_r: float, outer_r: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 24
	tm.ring_segments = 10
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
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

# ── 1. E-1(-4m) Lower Discharge Basin, Tail-Sheave Pit & Drainage Culvert ───

func _build_em1_discharge_basin_and_tail_sheave(mats: Dictionary) -> void:
	var grp := _make_group("Em1_DischargeBasinAndTailPit")

	# Perimeter granite walkways around the lower discharge basin & tail-sheave pit (connects F18_S_Em1)
	_add_walkable_box(grp, "BasinWalk_W", Vector3(4.6, 0.60, 12.0), Vector3(2.3, -4.30, 42.0), mats["granite"])
	_add_walkable_box(grp, "BasinWalk_E", Vector3(4.6, 0.60, 12.0), Vector3(13.7, -4.30, 42.0), mats["granite"])
	_add_walkable_box(grp, "BasinWalk_S_Port", Vector3(16.0, 0.60, 3.0), Vector3(8.0, -4.30, 46.5), mats["granite"])
	_add_box(grp, "SouthPortCoping", Vector3(12.0, 0.08, 0.45), Vector3(8.0, -3.96, 47.7), mats["brass_coping"], Vector3.ZERO, false)

	# Sunken Tail-Sheave Pit (x = 4.6..11.4, z = 39.0..45.0, bed at y = -4.9m)
	_add_walkable_box(grp, "TailPitBed", Vector3(6.8, 0.50, 6.2), Vector3(8.0, -5.15, 42.0), mats["brick"])
	# Giant 3.2m-diameter cast-iron horizontal tension tail-sheave wheel
	var sheave := _make_group("TensionTailSheave", grp)
	sheave.position = Vector3(8.0, -4.35, 42.2)
	_add_torus(sheave, "SheaveRim", 1.38, 1.62, Vector3.ZERO, mats["rail"])
	_add_cyl(sheave, "SheaveHub", 0.36, 0.36, 0.55, Vector3.ZERO, mats["iron"], Vector3.ZERO, 16)
	for si in range(8):
		_add_box(sheave, "Spoke_%d" % si, Vector3(2.8, 0.14, 0.14), Vector3.ZERO, mats["iron"], Vector3(0.0, float(si) * 45.0, 0.0))
	_add_box(sheave, "TensionCarriage", Vector3(1.1, 0.65, 1.4), Vector3(0.0, -0.35, 1.55), mats["iron"])

	# Drainage culvert trough & non-shadow-casting discharge water surface
	var water_y := -4.22 if variant_mode != 0 else -4.55
	_add_box(grp, "BasinDischargeWater", Vector3(6.6, 0.08, 5.8), Vector3(8.0, water_y, 42.0), mats["water"], Vector3.ZERO, false)
	_add_walkable_box(grp, "CulvertCover_E", Vector3(1.8, 0.14, 8.0), Vector3(13.2, -3.93, 42.0), mats["iron"])

	# West 21.8-deg granite return ramp ascending from E-1(-4.0m) up to E0(0.0m) lower station deck
	var rdeg := rad_to_deg(atan2(4.0, 10.0))
	_add_walkable_box(grp, "BasinReturnRamp_W", Vector3(2.0, 0.36, 10.77),
		Vector3(2.2, -2.18, 36.5), mats["granite"], Vector3(-rdeg, 0.0, 0.0))

# ── 2. 26.6-deg Dual-Track Incline, Rack Stair, Abt Loop & Center Island ─────

func _build_incline_trackbed_abt_loop_and_island(mats: Dictionary) -> void:
	var grp := _make_group("InclineTracksAndAbtLoop")
	var slope_deg := rad_to_deg(atan2(SLOPE_RISE, SLOPE_RUN)) # 26.565 deg <= 28 deg
	var slope_len := sqrt(SLOPE_RUN * SLOPE_RUN + SLOPE_RISE * SLOPE_RISE) # 35.777m
	var is_var_b := (variant_mode == 1)
	var is_var_c := (variant_mode == 2)

	# 2a. Wedge-Flattened Track-End Transition Aprons at E0(z=40.0, y=0.0) and E4(z=8.0, y=16.0)
	_add_walkable_box(grp, "LowerStationWedgeApron", Vector3(11.6, 0.45, 3.2), Vector3(8.0, -0.225, 41.2), mats["granite"])
	_add_box(grp, "LowerApronBrassLip", Vector3(11.6, 0.08, 0.28), Vector3(8.0, 0.02, 39.7), mats["brass_coping"], Vector3.ZERO, false)
	_add_walkable_box(grp, "UpperStationWedgeApron", Vector3(11.6, 0.45, 3.2), Vector3(8.0, 15.775, 6.8), mats["granite"])
	_add_box(grp, "UpperApronBrassLip", Vector3(11.6, 0.08, 0.28), Vector3(8.0, 16.02, 8.3), mats["brass_coping"], Vector3.ZERO, false)

	# 2b. Continuous 26.565-deg Dual-Track Viaduct Roadbed (z = 8..40, y = 0..16, walkable)
	_add_walkable_box(grp, "InclineViaductRoadbed", Vector3(10.8, 0.72, slope_len),
		Vector3(8.0, 7.64, 24.0), mats["brick"], Vector3(slope_deg, 0.0, 0.0))

	# Central Abt Rack-Gear Step Walkway (width 1.8m along x=8.0, walkable smooth 26.6-deg clip)
	_add_walkable_box(grp, "CentralRackStairDeck", Vector3(1.85, 0.14, slope_len),
		Vector3(8.0, 8.07, 24.0), mats["granite"], Vector3(slope_deg, 0.0, 0.0))

	# MultiMesh batch of 64 Abt rack-gear teeth along the central incline spine
	var rack_xforms: Array[Transform3D] = []
	var rack_basis := Basis(Vector3.RIGHT, deg_to_rad(slope_deg))
	for ri in range(64):
		var t := (float(ri) + 0.5) / 64.0
		var rz := lerpf(39.6, 8.4, t)
		var ry := lerpf(0.24, 15.84, t)
		rack_xforms.append(Transform3D(rack_basis, Vector3(8.0, ry, rz)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var rm := BoxMesh.new()
	rm.size = Vector3(0.32, 0.12, 0.26)
	mm.mesh = rm
	mm.instance_count = rack_xforms.size()
	for idx in range(rack_xforms.size()):
		mm.set_instance_transform(idx, rack_xforms[idx])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "AbtRackTeethMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = mats["rail"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi)

	# Dual incline running rails (lower z=28..40, upper z=8..20, and wide Abt passing tracks z=20..28)
	var seg_len := sqrt(12.0 * 12.0 + 6.0 * 6.0)
	for rx: float in [6.3, 7.3, 8.7, 9.7]:
		_add_box(grp, "LowerRail_%d" % int(rx * 10), Vector3(0.09, 0.12, seg_len),
			Vector3(rx, 3.06, 34.0), mats["rail"], Vector3(slope_deg, 0.0, 0.0), false)
		_add_box(grp, "UpperRail_%d" % int(rx * 10), Vector3(0.09, 0.12, seg_len),
			Vector3(rx, 13.06, 14.0), mats["rail"], Vector3(slope_deg, 0.0, 0.0), false)

	# 2c. Mid-Incline Abt Switch Passing Loop (z = 20..28, y = 8m) & Central Safety Island
	var loop_len := sqrt(8.0 * 8.0 + 4.0 * 4.0)
	for rx: float in [4.3, 5.7, 10.3, 11.7]:
		_add_box(grp, "AbtLoopRail_%d" % int(rx * 10), Vector3(0.09, 0.12, loop_len),
			Vector3(rx, 8.06, 24.0), mats["rail"], Vector3(slope_deg, 0.0, 0.0), false)

	# Central Abt Safety Island (x = 6.8..9.2, z = 21.0..27.0, y = 8.0m -> max jump across track <= 2.2m)
	var isl := _make_group("AbtCentralSafetyIsland", grp)
	isl.position = Vector3(8.0, 8.0, 24.0)
	_add_walkable_box(isl, "IslandGraniteDeck", Vector3(2.4, 0.55, 6.0), Vector3(0.0, -0.275, 0.0), mats["granite"])
	_add_box(isl, "IslandBrassCoping_W", Vector3(0.18, 0.10, 6.0), Vector3(-1.14, 0.05, 0.0), mats["brass_coping"], Vector3.ZERO, false)
	_add_box(isl, "IslandBrassCoping_E", Vector3(0.18, 0.10, 6.0), Vector3(1.14, 0.05, 0.0), mats["brass_coping"], Vector3.ZERO, false)
	_add_cyl(isl, "IslandLamp_N", 0.14, 0.12, 0.30, Vector3(0.0, 1.95, -2.6), mats["lamp"], Vector3.ZERO, 10, false)
	_add_cyl(isl, "IslandLamp_S", 0.14, 0.12, 0.30, Vector3(0.0, 1.95, 2.6), mats["lamp"], Vector3.ZERO, 10, false)
	_add_cyl(isl, "LampPost_N", 0.05, 0.07, 1.85, Vector3(0.0, 0.92, -2.6), mats["iron"], Vector3.ZERO, 10)
	_add_cyl(isl, "LampPost_S", 0.05, 0.07, 1.85, Vector3(0.0, 0.92, 2.6), mats["iron"], Vector3.ZERO, 10)

	# Variant B: Horizontal cross-walkway flush with parallel locked funicular cars at z = 24.0, y = 8.0m
	if is_var_b:
		_add_walkable_box(isl, "MidLoopHorizontalCrossBridge", Vector3(10.6, 0.24, 2.2), Vector3(0.0, 0.12, 0.0), mats["brass_coping"])

	# Variant C: Water-hammer jammed & bent Abt switch blades diverting East onto abandoned quarry timber spur
	if is_var_c:
		_add_box(grp, "BentSwitchBlade_S", Vector3(0.16, 0.16, 3.8),
			Vector3(10.5, 6.25, 28.4), mats["rail"], Vector3(slope_deg, 28.0, 0.0))
		_add_box(grp, "BentSwitchBlade_N", Vector3(0.16, 0.16, 3.8),
			Vector3(10.5, 10.25, 19.6), mats["rail"], Vector3(slope_deg, -28.0, 0.0))
		_add_box(grp, "SwitchBoxJammed", Vector3(0.65, 0.55, 0.65), Vector3(11.9, 6.25, 28.2), mats["iron"])
		# Abandoned East quarry spur teak timber platform (walkable)
		var spur := _make_group("AbandonedQuarrySpurDeck", grp)
		spur.position = Vector3(13.8, 8.0, 24.5)
		_add_walkable_box(spur, "SpurTeakDeck", Vector3(3.8, 0.34, 4.8), Vector3(0.0, -0.17, 0.0), mats["teak"])
		_add_box(spur, "SpurEndStopBeam", Vector3(0.28, 0.55, 3.8), Vector3(1.75, 0.28, 0.0), mats["rail"])

# ── 3. Backslope Bronze Ballast Discharge Pipes & Overflow Stain Strips ──────

func _build_backslope_ballast_pipes_and_water_stains(mats: Dictionary) -> void:
	var grp := _make_group("BackslopePipesAndOverflowStains")
	var slope_deg := rad_to_deg(atan2(SLOPE_RISE, SLOPE_RUN))
	var pipe_len := sqrt(SLOPE_RUN * SLOPE_RUN + SLOPE_RISE * SLOPE_RISE) + 2.0

	# Twin exposed bronze/brass ballast discharge pipes running down East & West flanks of the viaduct
	for sx: float in [2.6, 13.4]:
		var tag := "W" if sx < 8.0 else "E"
		_add_cyl(grp, "BallastDischargePipe_%s" % tag, 0.22, 0.22, pipe_len,
			Vector3(sx, 7.6, 24.0), mats["brass_valve"], Vector3(90.0 + slope_deg, 0.0, 0.0), 16)
		for fi in range(5):
			var t := 0.12 + float(fi) * 0.19
			var fz := lerpf(39.0, 9.0, t)
			var fy := lerpf(0.2, 15.2, t)
			_add_cyl(grp, "PipeFlange_%s_%d" % [tag, fi], 0.30, 0.30, 0.12,
				Vector3(sx, fy, fz), mats["iron"], Vector3(90.0 + slope_deg, 0.0, 0.0), 14)
		# Relief handwheel valve station near lower station
		_add_torus(grp, "DischargeHandwheel_%s" % tag, 0.22, 0.29,
			Vector3(sx, 1.35, 38.6), mats["brass_valve"], Vector3(0.0, 0.0, 90.0))

	# Dark overflow water-stain guidance strips along track edges (zero-yellow-paint wayfinding)
	for wx: float in [5.5, 10.5]:
		_add_box(grp, "OverflowWaterStain_%d" % int(wx * 10), Vector3(0.55, 0.02, pipe_len - 3.0),
			Vector3(wx, 8.02, 24.0), mats["brick"], Vector3(slope_deg, 0.0, 0.0), false)
