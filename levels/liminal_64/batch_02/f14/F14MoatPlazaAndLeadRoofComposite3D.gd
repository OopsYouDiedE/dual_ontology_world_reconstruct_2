@tool
class_name F14MoatPlazaAndLeadRoofComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F14 · 室外飞扶壁斜脊与滴水兽断桥（S04-02，36×24×16m）—
## 1) E-1(-4m) 干护城沟、暗渠石盖板与扶壁基座间下层悬崖暗道（衔接 F14_DN_E0）
## 2) E0(0m) 外围广场与 8 跨墩间石拱廊
## 3) E1(+4m) 连续氧化铅皮侧廊平道（立缝压条 + 防软锁跌落承接层）与 8 座下层起拱台（衔接 F14_E/W_E1）
## 4) H4 缺位楔石壁龛 + 变体 C 坠落于 E0/E1 的残石断拱碎块

const F14Mat := preload("res://levels/liminal_64/batch_02/f14/F14Materials.gd")

@export_group("Variant State")
@export_enum("A_Canonical", "B_FloodPeakBridgeG2", "C_CollapsedArchVoid") var variant_mode: int = 0:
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
		to_plan(Vector3(36.0, 0.0, 16.0)),
		to_plan(Vector3(0.0, 0.0, 16.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"lead": F14Mat.oxidized_lead_iron(),
		"slate": F14Mat.wet_slate_ridge(),
		"stone": F14Mat.warm_gray_buttress_stone(),
		"coping": F14Mat.sun_bleached_coping(),
		"brass": F14Mat.brass_pulley_clasp(),
		"copper": F14Mat.copper_water_bucket(),
		"moss": F14Mat.mossy_rain_stone(),
		"water": F14Mat.channel_flood_water(),
		"lantern": F14Mat.windproof_lantern_glow(),
	}

	_build_em1_moat_and_cliff_passage(mats)
	_build_e0_plaza_and_pier_arcade(mats)
	_build_e1_lead_roof_and_springing_plinths(mats)
	_build_h4_keystone_niche_and_variant_c_rubble(mats)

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

# ── 1. E-1(-4m) Dry Moat, Culvert Capstones & Lower Cliffside Passage ────────

func _build_em1_moat_and_cliff_passage(mats: Dictionary) -> void:
	var grp := _make_group("Em1_MoatAndCliffPassage")
	var is_var_b := (variant_mode == 1)

	# Full-length E-1 dry moat & lower cliffside passage beneath buttress piers (walkable)
	_add_walkable_box(grp, "Em1_CliffPassageBed", Vector3(36.0, 0.60, 5.2), Vector3(18.0, -4.30, 3.0), mats["slate"])
	_add_walkable_box(grp, "Em1_DryMoatFloor", Vector3(36.0, 0.60, 10.4), Vector3(18.0, -4.30, 10.8), mats["slate"])
	# Outer south moat retaining wall framing F14_DN_E0 shaft drop
	_add_box(grp, "MoatRetainingWall_S", Vector3(36.0, 3.8, 0.75), Vector3(18.0, -2.1, 15.62), mats["moss"])

	# Continuous stone culvert capstones along moat trench (z = 11.4, walkable)
	for ci in range(9):
		var cx := 2.0 + float(ci) * 4.0
		_add_walkable_box(grp, "CulvertCapstone_%02d" % ci, Vector3(3.82, 0.34, 2.6),
			Vector3(cx, -3.83, 11.4), mats["moss"])
		_add_box(grp, "CapstoneCopingEdge_%02d" % ci, Vector3(3.82, 0.06, 0.24),
			Vector3(cx, -3.64, 10.18), mats["coping"], Vector3.ZERO, false)

	# Variant B flood peak sheet flowing in moat gutter (SHADOW_CASTING_SETTING_OFF)
	if is_var_b:
		_add_box(grp, "MoatFloodWaterSheet", Vector3(35.6, 0.08, 4.6),
			Vector3(18.0, -3.52, 8.2), mats["water"], Vector3.ZERO, false)

	# Gentle 21.8-deg stone return ramp at West end connecting E-1 cliff passage back up to E0 plaza
	var ramp_deg := rad_to_deg(atan2(4.0, 10.0))
	_add_walkable_box(grp, "MoatReturnRamp_W", Vector3(10.77, 0.38, 2.2),
		Vector3(6.8, -2.20, 2.2), mats["stone"], Vector3(0.0, 0.0, ramp_deg))

# ── 2. E0(0m) Outer Plaza & 8-Bay Buttress Pier Stone Arcade ─────────────────

func _build_e0_plaza_and_pier_arcade(mats: Dictionary) -> void:
	var grp := _make_group("E0_OuterPlazaAndPierArcade")

	# E0 Outer plaza & inter-pier stone arcade slab (z = 0..10.4, leaving south moat drop visible, walkable)
	_add_walkable_box(grp, "E0_OuterPlazaSlab", Vector3(36.0, 0.56, 10.4), Vector3(18.0, -0.28, 5.2), mats["slate"])
	# Sun-bleached parapet curb overlooking the south dry moat
	_add_box(grp, "PlazaSouthParapet", Vector3(36.0, 0.85, 0.48), Vector3(18.0, 0.425, 10.16), mats["stone"])
	_add_box(grp, "PlazaSouthCoping", Vector3(36.0, 0.14, 0.58), Vector3(18.0, 0.90, 10.16), mats["coping"])

	# 8 Massive Buttress Pier Foundations (x = 4..32, z = 6.2, y = -4..+4m) + 7 Stone Arcade Arches
	for bay in range(1, 9):
		var px := float(bay) * 4.0
		var pier := _make_group("ButtressPierBase_%02d" % bay, grp)
		pier.position = Vector3(px, 0.0, 6.2)
		_add_box(pier, "SubBaseEm1", Vector3(2.4, 4.0, 2.6), Vector3(0.0, -2.0, 0.0), mats["moss"])
		_add_box(pier, "PierBodyE0", Vector3(2.0, 4.0, 2.2), Vector3(0.0, 2.0, 0.0), mats["stone"])
		_add_box(pier, "PierBaseTrim", Vector3(2.22, 0.28, 2.42), Vector3(0.0, 0.14, 0.0), mats["coping"])

		var psb := StaticBody3D.new()
		psb.name = "PierCol"
		pier.add_child(psb)
		var pcol := CollisionShape3D.new()
		pcol.name = "Col"
		var pbx := BoxShape3D.new()
		pbx.size = Vector3(2.1, 8.0, 2.3)
		pcol.shape = pbx
		pcol.position = Vector3(0.0, 0.0, 0.0)
		psb.add_child(pcol)

		if bay < 8:
			# Inter-pier Gothic stone arch spandrel lintel at y = +3.55m
			_add_box(grp, "ArcadeArchLintel_%02d" % bay, Vector3(2.2, 0.85, 1.4),
				Vector3(px + 2.0, 3.55, 6.2), mats["stone"])
			if bay % 2 == 0:
				_add_cyl(grp, "ArcadeLantern_%02d" % bay, 0.14, 0.12, 0.30,
					Vector3(px + 2.0, 2.95, 6.2), mats["lantern"], Vector3.ZERO, 10, false)

# ── 3. E1(+4m) Continuous Oxidized Lead Roof Walk & Springing Plinths ────────

func _build_e1_lead_roof_and_springing_plinths(mats: Dictionary) -> void:
	var grp := _make_group("E1_OxidizedLeadRoofAndSpringing")

	# Continuous 8.0m-wide oxidized-lead aisle roof walk (anti-softlock catch deck for E2/E3 falls, walkable)
	# The deck is cut around the E0->E1 safe-corridor stairwell (x 7..13, z 0.2..2.7) so the flight keeps >= 1.5 m headroom.
	_add_walkable_box(grp, "E1_LeadRoofDeckSlab_W", Vector3(7.0, 0.56, 8.4), Vector3(3.5, 3.72, 4.4), mats["lead"])
	_add_walkable_box(grp, "E1_LeadRoofDeckSlab_StairSide", Vector3(6.0, 0.56, 5.9), Vector3(10.0, 3.72, 5.65), mats["lead"])
	_add_walkable_box(grp, "E1_LeadRoofDeckSlab_E", Vector3(23.0, 0.56, 8.4), Vector3(24.5, 3.72, 4.4), mats["lead"])
	# Sun-bleached coping rim along south drop & East/West F14_E/W_E1 AP_Chasm thresholds
	_add_box(grp, "LeadRoofSouthCoping", Vector3(36.0, 0.18, 0.44), Vector3(18.0, 4.06, 8.42), mats["coping"])
	_add_box(grp, "PortThreshold_W_E1", Vector3(1.2, 0.08, 8.2), Vector3(0.6, 4.02, 4.4), mats["coping"], Vector3.ZERO, false)
	_add_box(grp, "PortThreshold_E_E1", Vector3(1.2, 0.08, 8.2), Vector3(35.4, 4.02, 4.4), mats["coping"], Vector3.ZERO, false)

	# 36 standing-seam lead ribs batched via MultiMeshInstance3D across the lead roof deck
	var seam_xforms: Array[Transform3D] = []
	for si in range(36):
		var sx := 0.5 + float(si) * 1.0
		seam_xforms.append(Transform3D(Basis.IDENTITY, Vector3(sx, 4.03, 4.2)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sm := BoxMesh.new()
	sm.size = Vector3(0.06, 0.05, 7.6)
	mm.mesh = sm
	mm.instance_count = seam_xforms.size()
	for idx in range(seam_xforms.size()):
		mm.set_instance_transform(idx, seam_xforms[idx])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "LeadStandingSeamsMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = mats["lead"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi)

	# 8 Lower Buttress Springing Plinths along south edge of E1 lead roof (x = 4..32, z = 7.4)
	for bay in range(1, 9):
		var px := float(bay) * 4.0
		_add_box(grp, "SpringingPlinth_%02d" % bay, Vector3(1.75, 1.35, 1.75), Vector3(px, 4.68, 7.4), mats["stone"])
		_add_box(grp, "SpringingCap_%02d" % bay, Vector3(1.92, 0.22, 1.92), Vector3(px, 5.42, 7.4), mats["coping"])

# ── 4. H4 Missing-Keystone Niche & Variant C Fallen Arch Rubble ──────────────

func _build_h4_keystone_niche_and_variant_c_rubble(mats: Dictionary) -> void:
	var grp := _make_group("H4_KeystoneNicheAndVariantCRubble")

	# H4 Equal-Volume Replacement Visual Anchor: Missing Keystone Niche on E1 North wall (x = 18.0, y = 4.0, z = 0.85)
	var niche := _make_group("H4_MissingKeystoneNiche", grp)
	niche.position = Vector3(18.0, 4.0, 0.85)
	_add_box(niche, "NicheSurround_W", Vector3(0.45, 2.4, 0.65), Vector3(-0.95, 1.2, 0.0), mats["stone"])
	_add_box(niche, "NicheSurround_E", Vector3(0.45, 2.4, 0.65), Vector3(0.95, 1.2, 0.0), mats["stone"])
	_add_box(niche, "NicheLintel", Vector3(2.35, 0.42, 0.72), Vector3(0.0, 2.55, 0.0), mats["coping"])
	_add_box(niche, "NicheSill", Vector3(2.35, 0.28, 0.72), Vector3(0.0, 0.14, 0.0), mats["coping"])
	# Recessed trapezoidal keystone socket frame (sun-bleached highlight + brass anchor clasps)
	_add_box(niche, "KeystoneSocketRecess", Vector3(0.76, 0.82, 0.22), Vector3(0.0, 1.35, -0.18), mats["slate"], Vector3.ZERO, false)
	_add_box(niche, "SocketBrassClasp_W", Vector3(0.10, 0.26, 0.14), Vector3(-0.44, 1.35, 0.08), mats["brass"], Vector3.ZERO, false)
	_add_box(niche, "SocketBrassClasp_E", Vector3(0.10, 0.26, 0.14), Vector3(0.44, 1.35, 0.08), mats["brass"], Vector3.ZERO, false)
	_add_cyl(niche, "NicheLantern", 0.12, 0.12, 0.22, Vector3(0.0, 2.18, 0.12), mats["lantern"], Vector3.ZERO, 10, false)

	# Variant C (C_CollapsedArchVoid): Fallen broken-arch masonry chunks on E1 lead roof & E0 plaza + displaced keystone
	if variant_mode == 2:
		# Fallen chunks on E1 (+4m) leaving north walking lane clear
		var e1_chunks: Array[Dictionary] = [
			{"s": Vector3(2.2, 1.05, 1.6), "p": Vector3(17.5, 4.48, 5.8), "r": Vector3(8.0, 22.0, -14.0), "m": "stone"},
			{"s": Vector3(1.5, 0.82, 1.3), "p": Vector3(19.6, 4.38, 6.2), "r": Vector3(-12.0, -34.0, 10.0), "m": "coping"},
			{"s": Vector3(0.74, 0.78, 0.56), "p": Vector3(18.0, 4.38, 2.35), "r": Vector3(18.0, 15.0, -28.0), "m": "coping"},
			{"s": Vector3(0.66, 0.68, 0.66), "p": Vector3(19.1, 4.34, 2.15), "r": Vector3(0.0, 12.0, 0.0), "m": "copper"},
		]
		for ci in range(e1_chunks.size()):
			var c: Dictionary = e1_chunks[ci]
			_add_box(grp, "FallenArchE1_%d" % ci, c["s"], c["p"], mats[c["m"]], c["r"])

		# Fallen broken-arch masonry blocks on E0 (0m) plaza
		var e0_chunks: Array[Dictionary] = [
			{"s": Vector3(2.4, 1.15, 1.8), "p": Vector3(18.2, 0.52, 8.4), "r": Vector3(-6.0, 28.0, 12.0), "m": "stone"},
			{"s": Vector3(1.6, 0.88, 1.4), "p": Vector3(20.5, 0.42, 7.9), "r": Vector3(10.0, -18.0, -9.0), "m": "moss"},
			{"s": Vector3(1.3, 0.65, 1.2), "p": Vector3(16.1, 0.32, 8.8), "r": Vector3(4.0, 44.0, -6.0), "m": "coping"},
		]
		for ci in range(e0_chunks.size()):
			var c: Dictionary = e0_chunks[ci]
			_add_box(grp, "FallenArchE0_%d" % ci, c["s"], c["p"], mats[c["m"]], c["r"])
