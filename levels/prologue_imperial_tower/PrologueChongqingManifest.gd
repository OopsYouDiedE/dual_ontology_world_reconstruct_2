class_name PrologueChongqingManifest
extends RefCounted
## Declarative Godot 4.8 assembly manifest for the 10-Segment Chongqing 3D Folded
## Vertical City in PrologueImperialTower.
##
## Supplies:
##   1. Primary structural kit placements (13 GLBs, verified against local origins)
##   2. Curated hillside flanking context buildings (TimberInn & RedBrickTeal)
##   3. Procedural S10 dressed-granite ceremonial forecourt + smooth colliders
##   4. Chongqing 10-segment anisotropic 3D-SDF uniform applicator for MemoryFadeBoundary

const ARCH_DIR := "res://assets/architecture/prologue/"

const CHONGQING_SPINE_PTS: PackedVector3Array = [
	Vector3(0.0, 0.0, -2.0),
	Vector3(0.0, 3.0, -26.0),
	Vector3(-14.0, 6.6, -8.0),
	Vector3(16.0, 7.2, -8.0),
	Vector3(16.0, 12.0, -44.0),
	Vector3(36.0, 12.0, -24.0),
	Vector3(54.0, 16.8, -56.0),
	Vector3(82.0, 18.0, -36.0),
	Vector3(120.0, 18.0, -36.0),
	Vector3(172.0, 20.0, -36.0),
	Vector3(232.0, 21.2, -36.0),
]

const CHONGQING_SEG_RADII: PackedFloat32Array = [
	12.0, 14.5, 9.5, 11.0, 17.5, 18.5, 19.0, 16.0, 16.5, 29.0,
]

const ANISO_Y_WEIGHT: float = 0.45
const FADE_BAND_WIDTH: float = 14.0
const FOG_BAND_WIDTH: float = 34.0


static func _kit_entry(
	node_name: String,
	filename: String,
	pos: Vector3,
	rot_deg: Vector3 = Vector3.ZERO,
	scale_vec: Vector3 = Vector3.ONE,
) -> Dictionary:
	return {
		"name": node_name,
		"file": ARCH_DIR + filename,
		"pos": pos,
		"rot_deg": rot_deg,
		"scale": scale_vec,
	}


static func get_primary_kits() -> Array[Dictionary]:
	var kits: Array[Dictionary] = [
		# S1 Rear Closure — Chongqing Shibati Ashlar Retaining Wall (covers Z=+0.5..+14.0)
		_kit_entry("BackAlleyBaokan", "BackAlleyBaokan.glb", Vector3(0.0, 0.0, 0.0)),
		# S1 — Mist-Valley Stepped Alley (world-baked: (0,0,-2) -> (0,3,-26))
		_kit_entry("SteppedAlleyKit", "SteppedAlleyKit.glb", Vector3(0.0, 0.0, 0.0)),
		# S2 — Tea-House Switchback Stairs ((0,3,-26) -> (-14,6.6,-8))
		_kit_entry("S2SwitchbackStairs", "S2SwitchbackStairs.glb", Vector3(0.0, 3.0, -26.0)),
		# S3 — Overhanging Cross-Alley Covered Bridge ((-14,6.6,-8) -> (+16,7.2,-8))
		_kit_entry("OverpassBridge", "OverpassBridge.glb", Vector3(1.0, 6.9, -8.0)),
		# S4 — Cliffside Diaojiaolou Boardwalk (world-baked: (+16,7.2,-8) -> (+16,12.0,-44))
		_kit_entry("CliffBoardwalk", "CliffBoardwalk.glb", Vector3(0.0, 0.0, 0.0)),
		# S5 — Kuixing Through-Building Hall & Dual-Ground Plaza (world-baked: (+16,12,-44) -> (+36,12,-24))
		_kit_entry("KuixingPlaza", "KuixingPlaza.glb", Vector3(0.0, 0.0, 0.0)),
		# S6 — Cliff Stair & Baixiang Elevated Skybridge (world-baked: (+36,12,-24) -> (+54,16.8,-56))
		_kit_entry("BaixiangSkybridge", "BaixiangSkybridge.glb", Vector3(0.0, 0.0, 0.0)),
		# S7 — Skybridge Ramp & Corner Tea Plaza ((+54,16.8,-56) -> (+82,18.0,-36))
		_kit_entry("S7CornerTeaPlaza", "S7CornerTeaPlaza.glb", Vector3(54.0, 16.8, -56.0)),
		# S7 -> S8 Transition — Treaty-Port Ceremonial Archway Gate (flat Y=18.0m apron, yaw 0.0)
		_kit_entry("ArchwayGate", "ArchwayGate.glb", Vector3(82.0, 18.0, -44.0), Vector3.ZERO),
		# S8 — Upper Imperial Avenue ((+82,18,-36) -> (+120,18,-36))
		_kit_entry("ImperialAvenueKit", "ImperialAvenueKit.glb", Vector3(82.0, 18.0, -36.0)),
		# S8 North Pocket — Street-Side Press Pavilion
		_kit_entry("PressPavilion", "PressPavilion.glb", Vector3(101.0, 18.0, -44.0)),
		# S9 — Mist-Sea Ceremonial Stone Viaduct ((+120,18,-36) -> (+172,20,-36))
		_kit_entry("CeremonialBridge", "CeremonialBridge.glb", Vector3(120.0, 18.0, -36.0)),
		# S10 — Monumental 100m Imperial Tower (spire -> Y=+121.2m)
		_kit_entry("ImperialTower", "ImperialTower.glb", Vector3(232.0, 21.2, -36.0)),
	]
	return kits


static func fit_joints(architecture: Node3D) -> void:
	# The S7 east return and two bollards would cross the tram tracks. S8
	# owns the east half of the apron; recess only the shared paving 6 mm.
	var apron := func(p: Vector3) -> Vector3:
		if p.x >= 28.0 and p.z >= 6.99 and absf(p.y - 1.20) < 0.001:
			p.y -= 0.006
		return p
	# The north-west arcade was authored for a single arch. Keep the three
	# bays but fit their front and rear to the full triple gate (local X 7.60).
	var arcade := func(p: Vector3) -> Vector3:
		if p.x >= 2.95 and p.x < 12.8 and p.z < -6.58 and p.y > 0.175:
			p.x = 12.8 + (p.x - 12.8) * (12.8 - 7.9) / (12.8 - 3.2)
		return p
	# Stone surrounds sit in front of the render; the timber frame is inset.
	var render := func(p: Vector3) -> Vector3:
		p = arcade.call(p)
		if absf(absf(p.z) - 7.2) < 0.001:
			p.z += signf(p.z) * 0.012
		return p
	var timber := func(p: Vector3) -> Vector3:
		return arcade.call(p) + Vector3.RIGHT * 0.006
	var lintel := func(p: Vector3) -> Vector3:
		if absf(absf(p.x) - 2.20) < 0.001:
			p.x -= signf(p.x) * 0.015
		return p
	var cliff := func(p: Vector3) -> Vector3:
		# The last 3 m slice of the cliff continued into the hall despite
		# the physics wall stopping at the threshold. Retract the rock face.
		if p.x > 18.4 and p.z < -40.5 and p.y > 9.0:
			p.z = -40.5 + (p.z + 40.5) * 0.052
		return p
	var ledge := func(p: Vector3) -> Vector3:
		p = cliff.call(p)
		if absf(p.x - 12.7) < 0.001 and p.y < 6.0:
			p.x -= 0.035
		return p
	var profiles := {
		"SteppedAlleyKit_Visual": {"Mat_DarkCedar": lintel},
		"CliffBoardwalk_Visual": {"Mat_SandstoneStrataA": cliff, "Mat_SandstoneStrataB": ledge, "Mat_MortarDarkStone": cliff},
		"S2SwitchbackStairs_Visual": {}, "OverpassBridge_Visual": {}, "KuixingPlaza": {},
		"ImperialAvenue_Visual": {"Mat_AgedPlaster": render, "Mat_DarkTimber": timber},
		"S7CornerTeaPlaza_Visual": {"Mat_GraniteWarm": apron, "Mat_GraniteBluestone": apron},
	}
	for node: MeshInstance3D in architecture.find_children("*", "MeshInstance3D", true, false):
		if not profiles.has(node.name) or not node.mesh is ArrayMesh:
			continue
		if node.name == &"ImperialAvenue_Visual":
			for key in ["Mat_GraniteCurbLight", "Mat_CastIron", "Mat_LampGlowWarm", "Mat_BrassTrim", "Mat_TatsunoRedBrick", "Mat_OxidizedTealRoof"]:
				profiles[node.name][key] = arcade
		# Apertures are in each source mesh's own coordinates, not world space.
		var cut := AABB()
		if node.name == &"S2SwitchbackStairs_Visual":
			cut = AABB(Vector3(-1.47, -0.1, 1.39), Vector3(1.85, 4.7, 0.53))
		if node.name == &"OverpassBridge_Visual":
			cut = AABB(Vector3(-15.14, -0.225, -1.80), Vector3(3.06, 3.01, 0.31))
		if node.name == &"KuixingPlaza":
			# Two lamp piers and the old south return stood inside S6's steps.
			cut = AABB(Vector3(38.85, 11.996, -26.15), Vector3(5.3, 3.9, 4.4))
		if node.name == &"S7CornerTeaPlaza_Visual":
			if not architecture.has_node("ImperialAvenueKit"):
				continue
			cut = AABB(Vector3(31.90, 1.19, 6.99), Vector3(0.60, 0.60, 13.1))
		node.mesh = preload("res://world/structure/StreetJoint.gd").fit(node.mesh, profiles[node.name], cut)


static func get_context_buildings() -> Array[Dictionary]:
	# 6 highest-impact hero hillside buildings (3x TimberInn + 3x RedBrickTeal = 69 DC,
	# keeping total scene draw calls at 249 DC <= 260 budget).
	# - S1 flanks strictly at |X| >= 8.2m so S1 spawn -> airship P0 sky LOS stays unobstructed.
	# - Zero footprints enter S2 switchback corridor X[-16.5, 0.5], Z[-28.5, -6.0] or S1..S10 paths.
	var buildings: Array[Dictionary] = [
		# S1 flanking mist-valley walls (|X| = 8.4m >= 8.2m, clear of S2 corridor & S3/S4)
		_kit_entry("TimberInn_S1_West", "TimberInn.glb", Vector3(-12.8, 0.0, -0.5), Vector3(0.0, 90.0, 0.0)),
		_kit_entry("RedBrickTeal_S1_East", "RedBrickTeal.glb", Vector3(8.4, 0.0, -17.5), Vector3(0.0, 0.0, 0.0)),
		# S2/S4 terraced hillside framing (strictly west/north of S2 corridor X[-16.5,0.5], Z[-28.5,-6.0])
		_kit_entry("TimberInn_S2_WestTerrace", "TimberInn.glb", Vector3(-21.5, 4.8, -17.5), Vector3(0.0, 90.0, 0.0)),
		_kit_entry("RedBrickTeal_S2_NorthHill", "RedBrickTeal.glb", Vector3(-8.0, 3.6, -35.5), Vector3(0.0, 0.0, 0.0)),
		# S5 KuixingPlaza north hillside backdrop
		_kit_entry("RedBrickTeal_S5_NorthBackdrop", "RedBrickTeal.glb", Vector3(26.0, 12.0, -54.2), Vector3(0.0, 0.0, 0.0)),
		# S7 corner tea plaza north hillside framing
		_kit_entry("TimberInn_S7_NorthHill", "TimberInn.glb", Vector3(68.0, 17.2, -65.5), Vector3(0.0, 0.0, 0.0)),
	]
	return buildings


static func _make_granite_mat(hex_str: String, roughness: float = 0.84) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.html(hex_str)
	mat.roughness = roughness
	mat.metallic = 0.0
	return mat


static func _add_mesh_box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	rot_z: float = 0.0,
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if absf(rot_z) > 1e-6:
		mi.rotation = Vector3(0.0, 0.0, rot_z)
	parent.add_child(mi)
	return mi


static func _add_col_box(
	body: StaticBody3D,
	col_name: String,
	size: Vector3,
	pos: Vector3,
	rot_z: float = 0.0,
) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	if absf(rot_z) > 1e-6:
		cs.rotation = Vector3(0.0, 0.0, rot_z)
	body.add_child(cs)
	return cs


static func build_s10_forecourt(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "S10_CeremonialForecourt"
	if parent != null:
		parent.add_child(root)

	var mat_granite := _make_granite_mat("#A39C90", 0.84)
	var mat_runner := _make_granite_mat("#C9BFA9", 0.78)
	var mat_podium := _make_granite_mat("#777168", 0.90)
	var mat_balustrade := _make_granite_mat("#BEB5A5", 0.80)

	# -------------------------------------------------------------------------
	# Part A: Smooth Ceremonial Ramp X = +172.0 -> +204.0 (Y = 20.0 -> 21.2m)
	#         Gentle 3.75% grade (2.148 deg), width 22.0m (Z in [-47.0, -25.0])
	# -------------------------------------------------------------------------
	var ramp_dx: float = 32.0
	var ramp_dy: float = 1.2
	var ramp_len: float = sqrt(ramp_dx * ramp_dx + ramp_dy * ramp_dy)
	var ramp_ang: float = atan2(ramp_dy, ramp_dx)
	var deck_h: float = 0.40
	var half_deck_cos: float = 0.5 * deck_h * cos(ramp_ang)
	var ramp_cx: float = 188.0
	var ramp_cy: float = 20.6 - half_deck_cos
	var center_z: float = -36.0

	_add_mesh_box(
		root,
		"S10_RampDeck",
		Vector3(ramp_len + 0.30, deck_h, 22.0),
		Vector3(ramp_cx, ramp_cy, center_z),
		mat_granite,
		ramp_ang,
	)
	# Central dressed-sandstone ceremonial runner strip (+18mm proud, zero Z-fighting)
	_add_mesh_box(
		root,
		"S10_RampRunner",
		Vector3(ramp_len, 0.018, 2.30),
		Vector3(ramp_cx, 20.6 + 0.009, center_z),
		mat_runner,
		ramp_ang,
	)
	# Subterranean granite podium skirt down to Y = +6.0m (zero floating underside)
	_add_mesh_box(
		root,
		"S10_RampPodiumSkirt",
		Vector3(ramp_len, 14.4, 21.6),
		Vector3(188.0, 13.1, center_z),
		mat_podium,
		ramp_ang,
	)

	# North & South stone balustrades + rhythmic piers along the ramp
	for sz in [-1.0, 1.0]:
		var bz: float = center_z + sz * 10.65
		var edge_z: float = center_z + sz * 1.265
		_add_mesh_box(root, "RampBorder", Vector3(ramp_len, 0.022, 0.23), Vector3(188,20.611,edge_z), mat_balustrade, ramp_ang)
		_add_mesh_box(root, "ApronBorder", Vector3(14, 0.022, 0.23), Vector3(211,21.211,edge_z), mat_balustrade)
		var side_tag := "North" if sz < 0.0 else "South"
		_add_mesh_box(
			root,
			"S10_RampBalustrade_" + side_tag,
			Vector3(ramp_len, 1.08, 0.55),
			Vector3(ramp_cx, 20.6 + 0.54, bz),
			mat_balustrade,
			ramp_ang,
		)
		for pi in range(5):
			var px: float = 172.0 + float(pi) * 8.0
			var py_base: float = 20.0 + (float(pi) / 4.0) * 1.2
			_add_mesh_box(
				root,
				"S10_RampPier_%s_%d" % [side_tag, pi],
				Vector3(0.86, 1.38, 0.86),
				Vector3(px, py_base + 0.69, bz),
				mat_runner,
			)

	# -------------------------------------------------------------------------
	# Part B: Flat Ceremonial Forecourt & Portico Apron X = +204.0 -> +218.0
	#         Top surface dead-flat at Y = 21.200m, connecting to Tower portico (+214)
	# -------------------------------------------------------------------------
	_add_mesh_box(
		root,
		"S10_ForecourtDeck",
		Vector3(14.0, 0.40, 28.0),
		Vector3(211.0, 21.0, center_z),
		mat_granite,
	)
	_add_mesh_box(
		root,
		"S10_ForecourtRunner",
		Vector3(14.0, 0.018, 2.30),
		Vector3(211.0, 21.209, center_z),
		mat_runner,
	)
	_add_mesh_box(
		root,
		"S10_ForecourtPodiumSkirt",
		Vector3(14.0, 15.0, 27.6),
		Vector3(211.0, 13.5, center_z),
		mat_podium,
	)
	for sz in [-1.0, 1.0]:
		var bz_f: float = center_z + sz * 13.65
		var side_tag := "North" if sz < 0.0 else "South"
		_add_mesh_box(
			root,
			"S10_ForecourtBalustrade_" + side_tag,
			Vector3(14.0, 1.12, 0.60),
			Vector3(211.0, 21.76, bz_f),
			mat_balustrade,
		)
		# Wing return connecting ramp balustrade (Z = ±10.65) to forecourt (Z = ±13.65)
		_add_mesh_box(
			root,
			"S10_WingBalustrade_" + side_tag,
			Vector3(0.60, 1.12, 3.30),
			Vector3(204.0, 21.76, center_z + sz * 12.15),
			mat_balustrade,
		)

	# -------------------------------------------------------------------------
	# Continuous Smooth Floor & Balustrade Colliders (StaticBody3D)
	# -------------------------------------------------------------------------
	var col_body := StaticBody3D.new()
	col_body.name = "S10_ForecourtCollision-colonly"
	root.add_child(col_body)

	# Smooth ramp floor collider (overlaps S9 bridgehead by 0.4m for zero snag)
	_add_col_box(
		col_body,
		"Col_S10_RampFloor",
		Vector3(ramp_len + 0.80, deck_h, 22.0),
		Vector3(ramp_cx, ramp_cy, center_z),
		ramp_ang,
	)
	# Smooth flat forecourt floor collider (overlaps ramp crest by 0.4m)
	_add_col_box(
		col_body,
		"Col_S10_ForecourtFloor",
		Vector3(14.4, 0.40, 28.0),
		Vector3(211.0, 21.0, center_z),
	)
	# North & south safety rail colliders
	for sz in [-1.0, 1.0]:
		var side_tag := "North" if sz < 0.0 else "South"
		_add_col_box(
			col_body,
			"Col_S10_RampGuard_" + side_tag,
			Vector3(ramp_len, 1.40, 0.70),
			Vector3(ramp_cx, 20.6 + 0.70, center_z + sz * 10.65),
			ramp_ang,
		)
		_add_col_box(
			col_body,
			"Col_S10_ForecourtGuard_" + side_tag,
			Vector3(14.0, 1.40, 0.70),
			Vector3(211.0, 21.90, center_z + sz * 13.65),
		)

	return root


static func apply_chongqing_sdf_uniforms(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("spine_pts", CHONGQING_SPINE_PTS)
	mat.set_shader_parameter("seg_radii", CHONGQING_SEG_RADII)
	mat.set_shader_parameter("aniso_y_weight", ANISO_Y_WEIGHT)
	mat.set_shader_parameter("fade_band_width", FADE_BAND_WIDTH)
	mat.set_shader_parameter("fog_band_width", FOG_BAND_WIDTH)


static func run_self_check() -> Dictionary:
	var kits := get_primary_kits()
	var context_bldgs := get_context_buildings()
	var missing_files: Array[String] = []
	for entry in kits:
		var path: String = entry["file"]
		if not FileAccess.file_exists(path):
			missing_files.append(path)
	for entry in context_bldgs:
		var path: String = entry["file"]
		if not FileAccess.file_exists(path):
			missing_files.append(path)

	# Verify S1 context buildings stay strictly outside |X| >= 8.2m
	var s1_violations: Array[String] = []
	# Verify ZERO context buildings encroach on S2 switchback corridor X[-16.5, 0.5], Z[-28.5, -6.0]
	var s2_violations: Array[String] = []
	for entry in context_bldgs:
		var p: Vector3 = entry["pos"]
		if p.z >= -28.0 and p.z <= 2.0 and p.y < 6.0 and absf(p.x) < 8.2:
			s1_violations.append("%s at %s" % [entry["name"], str(p)])
		if p.x >= -16.5 and p.x <= 0.5 and p.z >= -28.5 and p.z <= -6.0:
			s2_violations.append("%s at %s" % [entry["name"], str(p)])

	# Verify S10 forecourt builds cleanly
	var dummy_parent := Node3D.new()
	var forecourt := build_s10_forecourt(dummy_parent)
	var mesh_count: int = 0
	var col_count: int = 0
	for child in forecourt.get_children():
		if child is MeshInstance3D:
			mesh_count += 1
		elif child is StaticBody3D:
			col_count += child.get_child_count()
	dummy_parent.free()

	# Verify 3D-SDF uniform applicator
	var smat := ShaderMaterial.new()
	var shader_res := load("res://levels/prologue_imperial_tower/MemoryFadeBoundary.gdshader")
	if shader_res != null:
		smat.shader = shader_res
	apply_chongqing_sdf_uniforms(smat)
	var pts_out: PackedVector3Array = smat.get_shader_parameter("spine_pts")
	var rad_out: PackedFloat32Array = smat.get_shader_parameter("seg_radii")
	var sdf_ok := (
		pts_out.size() == 11
		and rad_out.size() == 10
		and is_equal_approx(float(smat.get_shader_parameter("aniso_y_weight")), 0.45)
		and is_equal_approx(float(smat.get_shader_parameter("fade_band_width")), 14.0)
		and is_equal_approx(float(smat.get_shader_parameter("fog_band_width")), 34.0)
	)

	var context_count_ok := context_bldgs.size() == 6
	return {
		"primary_kits": kits.size(),
		"context_buildings": context_bldgs.size(),
		"context_count_ok": context_count_ok,
		"missing_files": missing_files,
		"s1_violations": s1_violations,
		"s2_violations": s2_violations,
		"s10_meshes": mesh_count,
		"s10_colliders": col_count,
		"sdf_ok": sdf_ok,
		"all_pass": (
			context_count_ok
			and missing_files.is_empty()
			and s1_violations.is_empty()
			and s2_violations.is_empty()
			and mesh_count > 0
			and col_count >= 6
			and sdf_ok
		),
	}
