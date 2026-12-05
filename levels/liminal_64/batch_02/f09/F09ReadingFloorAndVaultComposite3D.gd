@tool
class_name F09ReadingFloorAndVaultComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F09 · 穹顶同心环阅览厅（S03-02，36×36×24m）— E0 软木静噪圆厅与 3 圈黄铜标尺轨、
## 中央 S-03 馆员总台与黄铜气动传书总管、12 组放射状 1900 阅览长桌、
## 以及 E-1(-4m) 同心藏书密库、气动管廊与 22° 折返坡道（衔接 F09_W_Em1）。

const F09Mat := preload("res://levels/liminal_64/batch_02/f09/F09Materials.gd")
const CENTER := Vector3(18.0, 0.0, 18.0)

@export_group("Variant State")
@export_enum("A_Canonical", "B_OpticBridgeExtended", "C_WhisperingResonanceShatter") var variant_mode: int = 0:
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
	var pts := PackedVector2Array()
	for i in range(16):
		var a := TAU * float(i) / 16.0
		pts.append(to_plan(Vector3(CENTER.x + cos(a) * 16.5, 0.0, CENTER.z + sin(a) * 16.5)))
	return pts

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"walnut": F09Mat.walnut_bookshelf(),
		"iron": F09Mat.black_cast_iron(),
		"leather": F09Mat.emerald_desk_leather(),
		"cork": F09Mat.cork_quiet_floor(),
		"stone": F09Mat.polished_whisper_stone(),
		"marble": F09Mat.pale_marble_coping(),
		"brass": F09Mat.brass_pneumatic(),
		"porcelain": F09Mat.porcelain_label(),
		"glass": F09Mat.oculus_glass(),
		"lamp_green": F09Mat.green_lamp_glow(),
		"amber_on": F09Mat.amber_lightguide(true),
		"books": F09Mat.book_spine_batch(),
	}

	var book_xforms: Array[Transform3D] = []
	_build_e0_cork_floor_and_brass_tracks(mats)
	_build_central_librarian_dais(mats)
	_build_radial_reading_tables(mats, book_xforms)
	_build_em1_vault_and_switchback_ramp(mats, book_xforms)
	_build_book_spines_multimesh(mats["books"], book_xforms)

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

func _add_cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, radial_segs: int = 24, cast_shadow: bool = true) -> MeshInstance3D:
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
	tm.rings = 48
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

func _add_walkable_disc(parent: Node3D, node_name: String, radius: float, thickness: float, pos: Vector3, mat: Material) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos
	sb.add_to_group(&"walkable")
	parent.add_child(sb)
	_add_cyl(sb, "Mesh", radius, radius, thickness, Vector3.ZERO, mat, Vector3.ZERO, 40)
	var col := CollisionShape3D.new()
	col.name = "Col"
	var cy := CylinderShape3D.new()
	cy.radius = radius
	cy.height = thickness
	col.shape = cy
	sb.add_child(col)
	return sb

# ── 1. E0(0m) Cork Quiet Floor (R=16.5m), 3 Brass Tracks & Pale Tread Paths ──

func _build_e0_cork_floor_and_brass_tracks(mats: Dictionary) -> void:
	var grp := _make_group("E0_CorkReadingFloor")
	grp.position = CENTER

	# Main R=16.5m cork acoustic floor slab (walkable)
	_add_walkable_disc(grp, "CorkMainFloorDisc", 16.5, 0.56, Vector3(0.0, -0.28, 0.0), mats["cork"])
	# North & South rectangular threshold extensions connecting to F09_N_E0 and F09_S_E0 ports
	_add_walkable_box(grp, "Threshold_N", Vector3(6.4, 0.56, 2.2), Vector3(0.0, -0.28, -17.0), mats["marble"])
	_add_walkable_box(grp, "Threshold_S", Vector3(12.0, 0.56, 2.2), Vector3(0.0, -0.28, 17.0), mats["marble"])

	# 3 embedded concentric brass ruler tracks (R = 6.0 / 10.0 / 14.0m)
	var track_radii: Array[float] = [6.0, 10.0, 14.0]
	var is_var_b := (variant_mode == 1)
	for ti in range(track_radii.size()):
		var r: float = track_radii[ti]
		var tr_mat: Material = mats["amber_on"] if (is_var_b and ti == 0) else mats["brass"]
		_add_torus(grp, "BrassRulerTrack_%d" % int(r), r - 0.07, r + 0.07, Vector3(0.0, 0.015, 0.0), tr_mat)
		# 12 porcelain azimuth scale blocks embedded every 30 deg along each track
		for mi in range(12):
			var a := TAU * float(mi) / 12.0
			_add_box(grp, "TrackMarker_%d_%02d" % [int(r), mi], Vector3(0.24, 0.025, 0.14),
				Vector3(cos(a) * r, 0.012, sin(a) * r), mats["porcelain"], Vector3(0.0, -rad_to_deg(a), 0.0), false)

	# Pale marble tread path wayfinding strips (N-S main axis + inner & outer ring walkways)
	_add_box(grp, "TreadPath_NorthAxis", Vector3(2.2, 0.02, 12.6), Vector3(0.0, 0.008, -10.0), mats["marble"], Vector3.ZERO, false)
	_add_box(grp, "TreadPath_SouthAxis", Vector3(2.8, 0.02, 12.6), Vector3(0.0, 0.008, 10.0), mats["marble"], Vector3.ZERO, false)
	_add_torus(grp, "TreadRing_Inner", 4.35, 5.15, Vector3(0.0, 0.008, 0.0), mats["marble"])
	_add_torus(grp, "TreadRing_Outer", 14.45, 15.35, Vector3(0.0, 0.008, 0.0), mats["marble"])

	# Variant C: shattered oculus glass shards scattered near central ring
	if variant_mode == 2:
		for si in range(10):
			var a := TAU * float(si) / 10.0 + 0.25
			var sr := 4.8 + float(si % 3) * 0.65
			_add_box(grp, "ShatteredGlass_%02d" % si, Vector3(0.32, 0.02, 0.18),
				Vector3(cos(a) * sr, 0.02, sin(a) * sr), mats["glass"], Vector3(0.0, float(si) * 37.0, 0.0), false)

# ── 2. Central Librarian Dais (S-03 Fixed Point, R=3.2m) & Pneumatic Trunk ──

func _build_central_librarian_dais(mats: Dictionary) -> void:
	var grp := _make_group("CentralLibrarianDais_S03")
	grp.position = CENTER

	# Stepped marble dais plinth (R = 3.5m, walkable)
	_add_walkable_disc(grp, "DaisMarblePlinth", 3.50, 0.18, Vector3(0.0, 0.09, 0.0), mats["marble"])

	# 12-segment ring walnut counter (R = 2.55..3.20m), leaving N & S 1.2m entry gaps
	var segs := 12
	var seg_ang := TAU / float(segs)
	var r_mid := 2.88
	var chord := 2.0 * r_mid * tan(seg_ang * 0.5) + 0.06
	var counter_sb := StaticBody3D.new()
	counter_sb.name = "DaisCounterCollider"
	grp.add_child(counter_sb)

	for i in range(segs):
		# Skip exact North (i=9 -> -90 deg) and South (i=3 -> +90 deg) for librarian entry
		if i == 3 or i == 9:
			continue
		var a := seg_ang * float(i)
		var yaw := -rad_to_deg(a)
		var pos := Vector3(cos(a) * r_mid, 0.66, sin(a) * r_mid)
		_add_box(grp, "CounterBody_%02d" % i, Vector3(0.62, 0.96, chord), pos, mats["walnut"], Vector3(0.0, yaw, 0.0))
		_add_box(grp, "CounterLeatherTop_%02d" % i, Vector3(0.70, 0.06, chord + 0.04),
			Vector3(cos(a) * r_mid, 1.16, sin(a) * r_mid), mats["leather"], Vector3(0.0, yaw, 0.0), false)
		_add_box(grp, "CounterBrassRail_%02d" % i, Vector3(0.05, 0.05, chord),
			Vector3(cos(a) * 3.24, 1.26, sin(a) * 3.24), mats["brass"], Vector3(0.0, yaw, 0.0), false)

		var col := CollisionShape3D.new()
		col.name = "ColCounter_%02d" % i
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.70, 1.10, chord)
		col.shape = bx
		col.position = pos
		col.rotation.y = -a
		counter_sb.add_child(col)

	# 4 green-hood desk lamps on the central counter (Variant C tilts 2 hoods)
	for li in range(4):
		var a := float(li) * PI * 0.5 + PI * 0.25
		var lpos := Vector3(cos(a) * 2.95, 1.19, sin(a) * 2.95)
		var tilt := 28.0 if (variant_mode == 2 and li % 2 == 0) else 0.0
		_add_cyl(grp, "DeskLampStem_%d" % li, 0.03, 0.08, 0.42, lpos + Vector3(0.0, 0.21, 0.0), mats["brass"], Vector3(tilt, 0.0, 0.0), 10, false)
		_add_box(grp, "DeskLampHood_%d" % li, Vector3(0.28, 0.14, 0.18), lpos + Vector3(0.0, 0.44, 0.0),
			mats["iron"] if (variant_mode == 2 and li % 2 == 0) else mats["lamp_green"], Vector3(tilt, -rad_to_deg(a), 0.0), false)

	# Central Brass Pneumatic Book-Dispatch Trunk descending straight through E0 to E-1 (-4.0m .. +4.4m)
	_add_cyl(grp, "CentralPneumaticCore", 0.34, 0.38, 8.6, Vector3(0.0, 0.2, 0.0), mats["brass"], Vector3.ZERO, 20)
	_add_torus(grp, "TrunkFloorCollar", 0.38, 0.56, Vector3(0.0, 0.22, 0.0), mats["iron"])
	for ti in range(4):
		var a := float(ti) * PI * 0.5 + PI * 0.25
		var tx := cos(a) * 0.54
		var tz := sin(a) * 0.54
		_add_cyl(grp, "PneumaticTube_%d" % ti, 0.11, 0.11, 8.2, Vector3(tx, 0.0, tz), mats["brass"], Vector3.ZERO, 12)
		# Dispatch hatch flap & porcelain sector label at counter height
		_add_cyl(grp, "DispatchHatch_%d" % ti, 0.15, 0.15, 0.18, Vector3(tx, 1.48, tz), mats["iron"], Vector3.ZERO, 12)
		_add_box(grp, "SectorPlaque_%d" % ti, Vector3(0.24, 0.16, 0.04),
			Vector3(cos(a) * 0.68, 1.72, sin(a) * 0.68), mats["porcelain"], Vector3(0.0, -rad_to_deg(a) + 90.0, 0.0), false)

# ── 3. 12 Radial 1900 Reading Tables (Avoiding Due North & Due South Axes) ──

func _build_radial_reading_tables(mats: Dictionary, book_xforms: Array[Transform3D]) -> void:
	var grp := _make_group("RadialReadingTables_12")
	grp.position = CENTER

	# 12 angles arranged symmetrically in East & West hemispheres, leaving +-25 deg clear on N (-90) & S (+90)
	var angles_deg: Array[float] = [
		-58.0, -35.0, -12.0, 12.0, 35.0, 58.0,
		122.0, 145.0, 168.0, 192.0, 215.0, 238.0,
	]

	for ti in range(angles_deg.size()):
		var deg: float = angles_deg[ti]
		var rad := deg_to_rad(deg)
		var r_mid := 9.8 # spans r = 6.9 .. 12.7m (length 5.8m), keeping inner (4.5..6.8) & outer (12.8..16.2) rings open
		var tbl := _make_group("ReadingTable_%02d" % ti, grp)
		tbl.position = Vector3(cos(rad) * r_mid, 0.0, sin(rad) * r_mid)
		tbl.rotation.y = -rad

		# Walnut legs & lower stretcher beam
		for lx: float in [-2.6, 0.0, 2.6]:
			_add_box(tbl, "LegFrame_%d" % int(lx * 10), Vector3(0.14, 0.76, 1.18), Vector3(lx, 0.38, 0.0), mats["walnut"])
		_add_box(tbl, "LowerStretcher", Vector3(5.3, 0.10, 0.16), Vector3(0.0, 0.22, 0.0), mats["walnut"], Vector3.ZERO, false)

		# Walnut tabletop frame + twin emerald leather writing pads
		_add_box(tbl, "TableTopWood", Vector3(5.8, 0.08, 1.38), Vector3(0.0, 0.78, 0.0), mats["walnut"])
		_add_box(tbl, "EmeraldLeather_L", Vector3(5.5, 0.03, 0.54), Vector3(0.0, 0.83, -0.34), mats["leather"], Vector3.ZERO, false)
		_add_box(tbl, "EmeraldLeather_R", Vector3(5.5, 0.03, 0.54), Vector3(0.0, 0.83, 0.34), mats["leather"], Vector3.ZERO, false)

		# High-back walnut central divider + brass top rail + porcelain table number plaque
		_add_box(tbl, "HighBackDivider", Vector3(5.7, 0.54, 0.10), Vector3(0.0, 1.09, 0.0), mats["walnut"])
		_add_box(tbl, "DividerBrassTrim", Vector3(5.74, 0.05, 0.13), Vector3(0.0, 1.38, 0.0), mats["brass"], Vector3.ZERO, false)
		_add_box(tbl, "TableNumberPlaque", Vector3(0.06, 0.22, 0.32), Vector3(-2.88, 1.10, 0.0), mats["porcelain"], Vector3.ZERO, false)

		# Brass bookends & 2 shadowless green-hood reading lamp fixtures per table
		_add_box(tbl, "Bookend_In", Vector3(0.06, 0.22, 0.36), Vector3(-2.3, 0.94, 0.0), mats["brass"], Vector3.ZERO, false)
		_add_box(tbl, "Bookend_Out", Vector3(0.06, 0.22, 0.36), Vector3(2.3, 0.94, 0.0), mats["brass"], Vector3.ZERO, false)
		for lx: float in [-1.4, 1.4]:
			_add_cyl(tbl, "TableLampStem_%d" % int(lx * 10), 0.025, 0.06, 0.34, Vector3(lx, 1.54, 0.0), mats["brass"], Vector3.ZERO, 8, false)
			_add_box(tbl, "TableLampHood_%d" % int(lx * 10), Vector3(0.28, 0.12, 0.22), Vector3(lx, 1.72, 0.0), mats["lamp_green"], Vector3.ZERO, false)

		# Register 2 book stacks per table into global book MultiMesh
		var tbl_basis := Basis(Vector3.UP, -rad)
		var world_tbl := CENTER + Vector3(cos(rad) * r_mid, 0.96, sin(rad) * r_mid)
		book_xforms.append(Transform3D(tbl_basis, world_tbl + tbl_basis * Vector3(-1.85, 0.0, 0.26)))
		book_xforms.append(Transform3D(tbl_basis, world_tbl + tbl_basis * Vector3(1.85, 0.0, -0.26)))

		# Static collider for the reading table
		var sb := StaticBody3D.new()
		sb.name = "TableCol"
		tbl.add_child(sb)
		var col := CollisionShape3D.new()
		col.name = "Col"
		var bx := BoxShape3D.new()
		bx.size = Vector3(5.8, 1.38, 1.38)
		col.shape = bx
		col.position = Vector3(0.0, 0.69, 0.0)
		sb.add_child(col)

# ── 4. E-1(-4m) Concentric Archive Vault, Pneumatic Gallery & 22-deg Ramp ───

func _build_em1_vault_and_switchback_ramp(mats: Dictionary, book_xforms: Array[Transform3D]) -> void:
	var grp := _make_group("Em1_ConcentricArchiveVault")

	# Vault main stone floor disc at y = -4.0m (walkable) + West port apron to F09_W_Em1 (x=0, z=18)
	_add_walkable_disc(grp, "VaultStoneFloorDisc", 16.5, 0.60, Vector3(CENTER.x, -4.30, CENTER.z), mats["stone"])
	_add_walkable_box(grp, "VaultWestPortApron", Vector3(4.0, 0.60, 5.2), Vector3(2.0, -4.30, CENTER.z), mats["stone"])

	# 8 solid masonry structural piers around R = 8.6m (supporting E0 reading hall above)
	for pi in range(8):
		var a := TAU * float(pi) / 8.0 + PI / 8.0
		var ppos := Vector3(CENTER.x + cos(a) * 8.6, -2.0, CENTER.z + sin(a) * 8.6)
		var pier := _make_group("VaultPier_%d" % pi, grp)
		pier.position = ppos
		pier.rotation.y = -a
		_add_box(pier, "StoneCore", Vector3(1.45, 3.85, 1.45), Vector3.ZERO, mats["stone"])
		_add_box(pier, "IronBaseGuard", Vector3(1.56, 0.45, 1.56), Vector3(0.0, -1.72, 0.0), mats["iron"])
		var sb := StaticBody3D.new()
		sb.name = "PierCol"
		pier.add_child(sb)
		var col := CollisionShape3D.new()
		col.name = "Col"
		var bx := BoxShape3D.new()
		bx.size = Vector3(1.50, 3.9, 1.50)
		col.shape = bx
		sb.add_child(col)

	# 10 concentric walnut archive stacks at R = 12.2m (leaving West port & ramp corridor clear)
	for si in range(12):
		if si == 5 or si == 6: # Keep West corridor near x=0..6, z=14..22 open for F09_W_Em1 & switchback ramp
			continue
		var a := TAU * float(si) / 12.0
		var spos := Vector3(CENTER.x + cos(a) * 12.2, -4.0, CENTER.z + sin(a) * 12.2)
		var yaw := -a
		var stack := _make_group("VaultStack_%02d" % si, grp)
		stack.position = spos
		stack.rotation.y = yaw
		_add_box(stack, "StackFrame", Vector3(0.72, 3.30, 3.8), Vector3(0.0, 1.65, 0.0), mats["walnut"])
		_add_box(stack, "StackPorcelainTag", Vector3(0.76, 0.24, 0.45), Vector3(0.0, 3.05, 0.0), mats["porcelain"], Vector3.ZERO, false)

		# Register 4 tiers x 3 book rows per stack into MultiMesh (120 rows)
		var b_rot := Basis(Vector3.UP, yaw)
		for tier in range(4):
			var ty := -3.45 + float(tier) * 0.72
			for rz: float in [-1.15, 0.0, 1.15]:
				book_xforms.append(Transform3D(b_rot, spos + Vector3(0.0, ty + 4.0, 0.0) + b_rot * Vector3(0.0, 0.0, rz)))

	# Overhead horizontal brass pneumatic tube trunk running from central core to West port F09_W_Em1
	_add_cyl(grp, "VaultPneumaticTrunk_W", 0.16, 0.16, 17.5, Vector3(9.2, -1.15, CENTER.z), mats["brass"], Vector3(0.0, 0.0, 90.0), 14)
	_add_cyl(grp, "VaultPneumaticTrunk_E", 0.14, 0.14, 13.0, Vector3(24.5, -1.15, CENTER.z), mats["brass"], Vector3(0.0, 0.0, 90.0), 12)
	for hi in range(5):
		var hx := 3.5 + float(hi) * 3.2
		_add_box(grp, "TubeHanger_%d" % hi, Vector3(0.14, 0.95, 0.34), Vector3(hx, -0.65, CENTER.z), mats["iron"], Vector3.ZERO, false)

	# 22-degree switchback stone ramp ascending from E-1(-4.0m) to E0(0.0m) near West vault corridor
	# Lower flight: rise 2.0m over 5.0m run (atan(2/5) = 21.8 deg <= 22 deg), slope length = 5.385m
	var ramp_deg := rad_to_deg(atan2(2.0, 5.0))
	var flight_len := 5.385
	_add_walkable_box(grp, "VaultRamp_Lower_22deg", Vector3(2.0, 0.42, flight_len),
		Vector3(5.2, -3.20, 24.5), mats["stone"], Vector3(ramp_deg, 0.0, 0.0))
	# Mid switchback landing at y = -2.0m
	_add_walkable_box(grp, "VaultRamp_MidLanding", Vector3(4.6, 0.45, 2.4),
		Vector3(6.4, -2.22, 28.2), mats["marble"])
	# Upper flight: rise 2.0m over 5.0m run returning North to E0(0.0m)
	_add_walkable_box(grp, "VaultRamp_Upper_22deg", Vector3(2.0, 0.42, flight_len),
		Vector3(7.6, -1.20, 24.5), mats["stone"], Vector3(-ramp_deg, 0.0, 0.0))
	# Cast-iron safety handrails along the switchback ramp
	_add_box(grp, "RampRail_W", Vector3(0.08, 0.95, flight_len), Vector3(4.25, -2.55, 24.5), mats["iron"], Vector3(ramp_deg, 0.0, 0.0))
	_add_box(grp, "RampRail_E", Vector3(0.08, 0.95, flight_len), Vector3(8.55, -0.55, 24.5), mats["iron"], Vector3(-ramp_deg, 0.0, 0.0))

# ── 5. Batched Book Spines MultiMeshInstance3D ───────────────────────────────

func _build_book_spines_multimesh(mat: Material, book_xforms: Array[Transform3D]) -> void:
	if book_xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.78, 0.46, 0.96)
	mm.mesh = bm
	mm.instance_count = book_xforms.size()
	for i in range(book_xforms.size()):
		mm.set_instance_transform(i, book_xforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "VaultAndTableBooksMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.set_meta(GENERATED_META, true)
	add_child(mmi)
