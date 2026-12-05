@tool
class_name F16SpiralTrackBallastAndPortalComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F16 · 360° 螺旋穿山铁路隧道（S08-08，36×36×16m）—
## 1) 12 段 6° 连续盘升浅灰碎石道床（3.2m 轨区、枕木上方平整防抖螺旋 Clip）、双轨亮弧钢轨、双侧 1.4m 浅白压顶避车道（碰撞宽 1.20m + 30mm 倒角）
## 2) 排水边沟（刻发光水位线，变体 B 充水）+ 拱顶红铜气压回流管 + 白瓷里程牌
## 3) 西侧上洞口正交跨出入口正上方的高架石拱桥与下洞口明洞道砟楔块

const F16Mat := preload("res://levels/liminal_64/batch_02/f16/F16Materials.gd")
const CENTER := Vector3(18.0, 0.0, 18.0)
const SPIRAL_R := 12.0
const SPIRAL_SEGS := 12
const TOTAL_RISE := 8.0

@export_group("Variant State")
@export_enum("A_Canonical", "B_FloodGateClosedK3", "C_PhaseShiftCollapse") var variant_mode: int = 0:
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
		to_plan(Vector3(36.0, 0.0, 0.0)),
		to_plan(Vector3(36.0, 0.0, 36.0)),
		to_plan(Vector3(0.0, 0.0, 36.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"steel": F16Mat.soot_arch_steel(),
		"granite": F16Mat.wet_granite_lining(),
		"ballast": F16Mat.crushed_ballast(),
		"refuge": F16Mat.pale_refuge_coping(),
		"brass": F16Mat.brass_phone_box(),
		"porcelain": F16Mat.porcelain_km_marker(),
		"copper": F16Mat.copper_air_pipe(),
		"sleeper": F16Mat.creosote_sleeper(),
		"glow_line": F16Mat.signal_lamp_glow(),
		"red_glow": F16Mat.semaphore_red_glow(),
		"water": F16Mat.trench_water(),
		"alkali": F16Mat.white_alkali_stain(),
	}

	_build_12_segment_spiral_track_and_gutters(mats)
	_build_west_portal_viaduct_and_ballast_wedge(mats)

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

func _add_walkable_local_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, col_width_override: float = -1.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos
	sb.add_to_group(&"walkable")
	parent.add_child(sb)
	_add_box(sb, "Mesh", size, Vector3.ZERO, mat)
	var col := CollisionShape3D.new()
	col.name = "Col"
	var bx := BoxShape3D.new()
	bx.size = Vector3(col_width_override if col_width_override > 0.0 else size.x, size.y, size.z)
	col.shape = bx
	sb.add_child(col)
	return sb

# ── 1. 12-Segment 6-deg Spiral Track, Refuge Walks, Gutters & Copper Pipe ────

func _build_12_segment_spiral_track_and_gutters(mats: Dictionary) -> void:
	var grp := _make_group("SpiralTrackAndOverheadPipe")
	var is_var_b := (variant_mode == 1)
	var is_var_c := (variant_mode == 2)
	var sleeper_xforms: Array[Transform3D] = []

	for i in range(SPIRAL_SEGS):
		var a0 := PI + TAU * float(i) / float(SPIRAL_SEGS)
		var a1 := PI + TAU * float(i + 1) / float(SPIRAL_SEGS)
		var am := (a0 + a1) * 0.5
		var y0 := -4.0 + TOTAL_RISE * float(i) / float(SPIRAL_SEGS)
		var y1 := -4.0 + TOTAL_RISE * float(i + 1) / float(SPIRAL_SEGS)

		var p0 := CENTER + Vector3(cos(a0) * SPIRAL_R, y0, sin(a0) * SPIRAL_R)
		var p1 := CENTER + Vector3(cos(a1) * SPIRAL_R, y1, sin(a1) * SPIRAL_R)
		var mid := (p0 + p1) * 0.5
		var fwd := (p1 - p0).normalized()
		var radial := Vector3(cos(am), 0.0, sin(am)).normalized()
		var up := radial.cross(fwd).normalized()
		if up.y < 0.0:
			up = -up
		var right := up.cross(fwd).normalized()
		var seg_basis := Basis(right, up, fwd)
		var seg_len := p0.distance_to(p1) + 0.42

		var seg := _make_group("SpiralSeg_%02d" % i, grp)
		seg.transform = Transform3D(seg_basis, mid)

		# 1a. 3.2m Crushed Ballast Track Bed + Smooth Anti-Jitter Walkable Clip Flush over Sleepers
		_add_box(seg, "BallastBed", Vector3(3.2, 0.56, seg_len), Vector3(0.0, -0.28, 0.0), mats["ballast"])
		# Flat walkable clip flush over sleeper tops (prevents jitter when walking along spiral rails)
		var clip_sb := StaticBody3D.new()
		clip_sb.name = "SmoothTrackWalkClip"
		clip_sb.position = Vector3(0.0, 0.04, 0.0)
		clip_sb.add_to_group(&"walkable")
		seg.add_child(clip_sb)
		var clip_col := CollisionShape3D.new()
		clip_col.name = "Col"
		var clip_bx := BoxShape3D.new()
		clip_bx.size = Vector3(3.2, 0.14, seg_len)
		clip_col.shape = clip_bx
		clip_sb.add_child(clip_col)

		# Dual bright-arc steel rails (standard gauge +-0.72m)
		_add_box(seg, "SteelRail_In", Vector3(0.09, 0.13, seg_len), Vector3(-0.72, 0.08, 0.0), mats["steel"], Vector3.ZERO, false)
		_add_box(seg, "SteelRail_Out", Vector3(0.09, 0.13, seg_len), Vector3(0.72, 0.08, 0.0), mats["steel"], Vector3.ZERO, false)

		# Collect 6 creosote timber sleepers per segment (72 total batched via MultiMesh)
		for si in range(6):
			var lz := -seg_len * 0.42 + float(si) * (seg_len * 0.84 / 5.0)
			var w_pos := seg.transform * Vector3(0.0, 0.02, lz)
			sleeper_xforms.append(Transform3D(seg_basis, w_pos))

		# 1b. Dual 1.4m Pale-Coping Inspection Refuge Walkways (collider width 1.20m, 30mm chamfer lip)
		for side_x: float in [-1.0, 1.0]:
			var tag := "In" if side_x < 0.0 else "Out"
			var wx := side_x * 2.32
			_add_walkable_local_box(seg, "RefugeWalk_%s" % tag, Vector3(1.40, 0.34, seg_len),
				Vector3(wx, 0.11, 0.0), mats["refuge"], 1.20)
			# 30mm chamfered inner guide lip overlooking track
			_add_box(seg, "RefugeChamfer30mm_%s" % tag, Vector3(0.06, 0.04, seg_len),
				Vector3(side_x * 1.64, 0.29, 0.0), mats["porcelain"], Vector3(0.0, 0.0, side_x * 45.0), false)

			# 1c. Drainage Gutter between ballast & refuge walk with luminous waterline strip (Variant B fills water)
			var gx := side_x * 1.54
			_add_box(seg, "GutterLuminousLine_%s" % tag, Vector3(0.04, 0.05, seg_len - 0.1),
				Vector3(gx + side_x * 0.06, 0.08, 0.0), mats["glow_line"], Vector3.ZERO, false)
			if is_var_b:
				_add_box(seg, "GutterFloodWater_%s" % tag, Vector3(0.24, 0.06, seg_len),
					Vector3(gx, 0.04, 0.0), mats["water"], Vector3.ZERO, false)

		# 1d. Overhead Crown Copper Air-Return Pipe + Brass Flanges + Porcelain KM Marker
		_add_cyl(seg, "OverheadCopperAirPipe", 0.16, 0.16, seg_len + 0.15,
			Vector3(0.0, 5.45, 0.0), mats["copper"], Vector3(90.0, 0.0, 0.0), 14)
		_add_cyl(seg, "CopperPipeBrassFlange", 0.23, 0.23, 0.12,
			Vector3(0.0, 5.45, 0.0), mats["brass"], Vector3(90.0, 0.0, 0.0), 12)
		_add_box(seg, "CrownPipeHanger", Vector3(0.14, 0.65, 0.14), Vector3(0.0, 5.82, 0.0), mats["steel"], Vector3.ZERO, false)
		_add_box(seg, "PorcelainKmPlaque", Vector3(0.06, 0.34, 0.56), Vector3(2.96, 2.25, 0.0), mats["porcelain"], Vector3.ZERO, false)

		# Variant C: Localized phase-shift rockfall & white alkali seepage on East mid-spiral segment (i == 6)
		if is_var_c and i == 6:
			_add_box(seg, "CollapseBoulder_A", Vector3(1.15, 0.85, 1.35), Vector3(0.35, 0.42, 0.4), mats["granite"], Vector3(12.0, 24.0, -8.0))
			_add_box(seg, "AlkaliSeepageCrust", Vector3(0.18, 2.4, 2.6), Vector3(2.92, 1.35, 0.0), mats["alkali"], Vector3.ZERO, false)
			_add_cyl(seg, "CollapseWarningBeacon", 0.14, 0.14, 0.22, Vector3(2.72, 2.75, 0.0), mats["red_glow"], Vector3.ZERO, 10, false)

	# Batch all 72 creosote sleepers into one MultiMeshInstance3D
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sm := BoxMesh.new()
	sm.size = Vector3(2.25, 0.08, 0.22)
	mm.mesh = sm
	mm.instance_count = sleeper_xforms.size()
	for idx in range(sleeper_xforms.size()):
		mm.set_instance_transform(idx, sleeper_xforms[idx])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SpiralSleepersMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = mats["sleeper"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi)

# ── 2. West Stacked Portals: Upper Orthogonal Stone Arch Viaduct & Lower Wedge

func _build_west_portal_viaduct_and_ballast_wedge(mats: Dictionary) -> void:
	var grp := _make_group("WestStackedPortalsViaduct")
	var is_var_b := (variant_mode == 1)

	# 2a. Lower Portal (F16_W_Em1, y = -4.0m) Graded Ballast Wedge Transition (x = 0.0..6.5, z = 14.5..21.5)
	var wedge := _make_group("LowerPortalBallastWedge", grp)
	wedge.position = Vector3(3.25, -4.0, 18.0)
	_add_walkable_local_box(wedge, "BallastWedgeSlab", Vector3(6.5, 0.56, 6.2), Vector3(0.0, -0.28, 0.0), mats["ballast"])
	# Straight transition rails joining West port to spiral start
	_add_box(wedge, "LowerPortalRail_N", Vector3(6.5, 0.12, 0.09), Vector3(0.0, 0.06, -0.72), mats["steel"], Vector3.ZERO, false)
	_add_box(wedge, "LowerPortalRail_S", Vector3(6.5, 0.12, 0.09), Vector3(0.0, 0.06, 0.72), mats["steel"], Vector3.ZERO, false)
	_add_walkable_local_box(wedge, "LowerRefuge_N", Vector3(6.5, 0.34, 1.4), Vector3(0.0, 0.11, -2.32), mats["refuge"], 1.20)
	_add_walkable_local_box(wedge, "LowerRefuge_S", Vector3(6.5, 0.34, 1.4), Vector3(0.0, 0.11, 2.32), mats["refuge"], 1.20)
	if is_var_b:
		_add_cyl(wedge, "FloodGateRedLamp", 0.16, 0.16, 0.24, Vector3(-2.6, 3.8, -2.5), mats["red_glow"], Vector3.ZERO, 12, false)

	# 2b. Upper Portal Orthogonal Stone Arch Viaduct directly above lower portal (y = +4.0m, x = 0.0..6.5, z = 14.0..22.0)
	var viaduct := _make_group("UpperPortalStoneArchViaduct", grp)
	viaduct.position = Vector3(3.25, 0.0, 18.0)

	# Heavy rusticated wet-granite viaduct piers flanking the lower portal (clear span 6.6m, height 8.0m)
	for side_z: float in [-4.2, 4.2]:
		var tag := "N" if side_z < 0.0 else "S"
		_add_box(viaduct, "ViaductPier_%s" % tag, Vector3(6.2, 8.0, 1.8), Vector3(0.0, 0.0, side_z), mats["granite"])
		_add_box(viaduct, "PierImpost_%s" % tag, Vector3(6.5, 0.36, 2.05), Vector3(0.0, 3.25, side_z), mats["refuge"])

	# Stone arch ring spanning orthogonally over the lower portal throat (y = +2.8..+3.7m)
	_add_box(viaduct, "ArchCrownSpandrel_W", Vector3(0.95, 1.15, 7.6), Vector3(-2.65, 3.35, 0.0), mats["granite"])
	_add_box(viaduct, "ArchCrownSpandrel_E", Vector3(0.95, 1.15, 7.6), Vector3(2.65, 3.35, 0.0), mats["granite"])
	_add_box(viaduct, "ArchKeystone_W", Vector3(1.12, 1.32, 0.95), Vector3(-2.65, 3.45, 0.0), mats["refuge"])

	# Upper viaduct deck at y = +4.0m (walkable, connects F16_W_E1 AP_Nave 12x8 to spiral exit)
	_add_walkable_local_box(viaduct, "ViaductDeckSlab", Vector3(6.6, 0.56, 7.2), Vector3(0.0, 3.72, 0.0), mats["ballast"])
	_add_box(viaduct, "UpperPortalRail_N", Vector3(6.6, 0.12, 0.09), Vector3(0.0, 4.06, -0.72), mats["steel"], Vector3.ZERO, false)
	_add_box(viaduct, "UpperPortalRail_S", Vector3(6.6, 0.12, 0.09), Vector3(0.0, 4.06, 0.72), mats["steel"], Vector3.ZERO, false)
	# Viaduct granite parapets & pale coping edges
	_add_box(viaduct, "ViaductParapet_N", Vector3(6.6, 1.05, 0.45), Vector3(0.0, 4.52, -3.45), mats["granite"])
	_add_box(viaduct, "ViaductParapet_S", Vector3(6.6, 1.05, 0.45), Vector3(0.0, 4.52, 3.45), mats["granite"])
	_add_box(viaduct, "ViaductCoping_N", Vector3(6.7, 0.16, 0.56), Vector3(0.0, 5.10, -3.45), mats["refuge"])
	_add_box(viaduct, "ViaductCoping_S", Vector3(6.7, 0.16, 0.56), Vector3(0.0, 5.10, 3.45), mats["refuge"])
