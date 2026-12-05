@tool
class_name F19RiverGorgeAndTollBoothsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F19 · 双层抛物线铁拱桥（S01-06，48×24×16m）—
## 1) E-1(-4m) 东西岸桥台拱脚检修室、防洪堤道与桥下 32m 深谷急流水面（衔接 F19_N/S_Em1 与 F19_DN_Em1）
## 2) 上下层 4 座桥头收费岗亭（H2 零阴影玻璃窗锚点；变体 C 顶盖被共振震脱露出屋顶检修口）
## 3) 桥塔外露配重链槽、翻牌状态板与 4 处铸钢梳齿伸缩缝平整 BoxShape3D 覆盖

const F19Mat := preload("res://levels/liminal_64/batch_03/f19/F19Materials.gd")

@export_group("Variant State")
@export_enum("A_Canonical", "B_MidSpanLiftedD2", "C_ResonanceSnappedHangers") var variant_mode: int = 0:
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
		to_plan(Vector3(48.0, 0.0, 0.0)),
		to_plan(Vector3(48.0, 0.0, 16.0)),
		to_plan(Vector3(0.0, 0.0, 16.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"iron": F19Mat.dark_wrought_iron(),
		"granite": F19Mat.dark_granite_abutment(),
		"deck": F19Mat.flagstone_deck(),
		"curb": F19Mat.pale_curb_steel_edge(),
		"brass": F19Mat.brass_signal_gate(),
		"comb": F19Mat.cast_steel_comb_joint(),
		"water": F19Mat.river_gorge_water(),
		"lamp": F19Mat.bridge_gaslamp_glow(),
		"rust": F19Mat.rust_drip_stain(),
	}

	_build_em1_gorge_embankments_and_hinge_rooms(mats)
	_build_four_toll_booths(mats)
	_build_counterweight_chains_flapboards_and_comb_joints(mats)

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

# ── 1. E-1(-4m) Flood Embankments, Arch-Hinge Rooms & 32m Gorge River ────────

func _build_em1_gorge_embankments_and_hinge_rooms(mats: Dictionary) -> void:
	var grp := _make_group("Em1_RiverGorgeAndHingeRooms")

	# East & West flood-control embankment walkways & arch-hinge inspection rooms (walkable)
	for side_i in range(2):
		var is_west := (side_i == 0)
		var tag := "W" if is_west else "E"
		var x_emb := 4.25 if is_west else 43.75
		var x_river_edge := 8.2 if is_west else 39.8
		var dir_in := 1.0 if is_west else -1.0

		_add_walkable_box(grp, "FloodEmbankmentDeck_%s" % tag, Vector3(8.5, 0.60, 16.0),
			Vector3(x_emb, -4.30, 8.0), mats["deck"])
		_add_box(grp, "EmbankmentCurb_%s" % tag, Vector3(0.45, 0.85, 16.0),
			Vector3(x_river_edge, -3.58, 8.0), mats["granite"])
		_add_box(grp, "EmbankmentCoping_%s" % tag, Vector3(0.54, 0.14, 16.0),
			Vector3(x_river_edge, -3.10, 8.0), mats["curb"], Vector3.ZERO, false)

		# Twin Arch-Hinge Inspection Chambers housing massive cast-steel arch shoe pins (z = 2.8 & z = 13.2)
		for hz: float in [2.8, 13.2]:
			var ztag := "N" if hz < 8.0 else "S"
			var rm := _make_group("ArchHingeRoom_%s_%s" % [tag, ztag], grp)
			rm.position = Vector3(x_river_edge - dir_in * 1.4, -4.0, hz)
			_add_box(rm, "GraniteSkewback", Vector3(2.4, 2.2, 2.2), Vector3(0.0, 1.1, 0.0), mats["granite"])
			_add_cyl(rm, "CastSteelHingePin", 0.36, 0.36, 1.85, Vector3(dir_in * 0.95, 1.85, 0.0), mats["comb"], Vector3(90.0, 0.0, 0.0), 18)
			_add_box(rm, "RustDripMark", Vector3(0.06, 1.8, 1.4), Vector3(dir_in * 1.24, 0.9, 0.0), mats["rust"], Vector3.ZERO, false)
			_add_cyl(rm, "HingeRoomLamp", 0.12, 0.12, 0.24, Vector3(-dir_in * 0.6, 2.8, 0.0), mats["lamp"], Vector3.ZERO, 10, false)

	# 32m-wide deep gorge rushing river surface (x = 8.2..39.8, z = 0..16, y = -4.65m, SHADOW_CASTING_SETTING_OFF)
	_add_box(grp, "GorgeRushingRiverWater", Vector3(31.8, 0.12, 16.0),
		Vector3(24.0, -4.65, 8.0), mats["water"], Vector3.ZERO, false)
	# Subtle whitewater foam streaks indicating fast N-S gorge current
	for fi in range(5):
		var fx := 11.0 + float(fi) * 6.5
		_add_box(grp, "RiverFoamStreak_%d" % fi, Vector3(0.45, 0.03, 14.8),
			Vector3(fx, -4.57, 8.0), mats["curb"], Vector3.ZERO, false)

# ── 2. Four Bridgehead Toll Booths (Upper & Lower Decks, H2 Glass Anchor) ────

func _build_four_toll_booths(mats: Dictionary) -> void:
	var grp := _make_group("BridgeheadTollBooths")
	var is_var_c := (variant_mode == 2)

	var booth_specs: Array[Dictionary] = [
		{"n": "TollBooth_Lower_W", "p": Vector3(5.8, 0.0, 2.4)},
		{"n": "TollBooth_Lower_E", "p": Vector3(42.2, 0.0, 13.6)},
		{"n": "TollBooth_Upper_W", "p": Vector3(5.8, 12.0, 2.4)},
		{"n": "TollBooth_Upper_E", "p": Vector3(42.2, 12.0, 13.6)},
	]

	for bs in booth_specs:
		var bt := _make_group(bs["n"], grp)
		bt.position = bs["p"]
		# Granite plinth & iron corner mullions
		_add_box(bt, "GranitePlinth", Vector3(2.6, 0.92, 2.4), Vector3(0.0, 0.46, 0.0), mats["granite"])
		for cx: float in [-1.22, 1.22]:
			for cz: float in [-1.12, 1.12]:
				_add_box(bt, "Mullion_%d_%d" % [int(cx * 10), int(cz * 10)],
					Vector3(0.14, 2.15, 0.14), Vector3(cx, 1.98, cz), mats["iron"])
		# Brass toll window sill & warm interior lamp
		_add_box(bt, "BrassWindowSill", Vector3(2.68, 0.08, 2.48), Vector3(0.0, 0.94, 0.0), mats["brass"], Vector3.ZERO, false)
		_add_cyl(bt, "BoothInteriorLamp", 0.14, 0.14, 0.24, Vector3(0.0, 2.55, 0.0), mats["lamp"], Vector3.ZERO, 10, false)

		# Shadowless Toll Booth Windows (Axiom H2 do-not-look-through-vibrating-window anchor)
		_add_box(bt, "WindowGlass_N", Vector3(2.26, 1.85, 0.04), Vector3(0.0, 1.92, -1.12), mats["water"], Vector3.ZERO, false)
		_add_box(bt, "WindowGlass_S", Vector3(2.26, 1.85, 0.04), Vector3(0.0, 1.92, 1.12), mats["water"], Vector3.ZERO, false)
		_add_box(bt, "WindowGlass_W", Vector3(0.04, 1.85, 2.06), Vector3(-1.22, 1.92, 0.0), mats["water"], Vector3.ZERO, false)
		_add_box(bt, "WindowGlass_E", Vector3(0.04, 1.85, 2.06), Vector3(1.22, 1.92, 0.0), mats["water"], Vector3.ZERO, false)

		# Roof cap: Variant C resonance dislodges the iron roof lid, revealing a roof-access hatch & rungs
		_add_box(bt, "RoofRingFrame", Vector3(2.76, 0.18, 2.56), Vector3(0.0, 3.06, 0.0), mats["iron"])
		if is_var_c:
			_add_box(bt, "DislodgedRoofCap", Vector3(2.9, 0.28, 2.7),
				Vector3(1.15, 3.42, 0.35), mats["iron"], Vector3(14.0, 18.0, -56.0))
			for ri in range(4):
				_add_cyl(bt, "HatchClimbRung_%d" % ri, 0.024, 0.024, 0.55,
					Vector3(-0.95, 1.2 + float(ri) * 0.48, 0.0), mats["brass"], Vector3(90.0, 0.0, 0.0), 8, false)
		else:
			_add_box(bt, "IntactRoofCap", Vector3(2.9, 0.28, 2.7), Vector3(0.0, 3.24, 0.0), mats["iron"])
			_add_cyl(bt, "RoofBrassFinial", 0.06, 0.14, 0.45, Vector3(0.0, 3.58, 0.0), mats["brass"], Vector3.ZERO, 10)

# ── 3. Tower Counterweight Chain Slots, Flapboards & Flush Comb Joints ───────

func _build_counterweight_chains_flapboards_and_comb_joints(mats: Dictionary) -> void:
	var grp := _make_group("TowerChainsFlapboardsAndCombJoints")
	var is_var_b := (variant_mode == 1)

	# 3a. Four Exposed Tower Counterweight Chain Slots (x = 8.15 & 39.85, z = 2.6 & 13.4, y = -3.5..14.5m)
	var link_xforms: Array[Transform3D] = []
	var cw_y := 1.2 if is_var_b else 7.6
	for tx: float in [8.15, 39.85]:
		for tz: float in [2.6, 13.4]:
			var slot_name := "ChainSlot_%d_%d" % [int(tx), int(tz)]
			_add_box(grp, slot_name + "_Guide", Vector3(0.32, 18.0, 0.54), Vector3(tx, 5.5, tz), mats["iron"])
			_add_box(grp, slot_name + "_WeightBlock", Vector3(0.42, 1.85, 0.48), Vector3(tx, cw_y, tz), mats["comb"])
			for li in range(24):
				var ly := -3.0 + float(li) * 0.72
				var rot := Basis(Vector3.UP, 0.0 if (li % 2 == 0) else PI * 0.5)
				link_xforms.append(Transform3D(rot, Vector3(tx, ly, tz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var lm := BoxMesh.new()
	lm.size = Vector3(0.18, 0.64, 0.10)
	mm.mesh = lm
	mm.instance_count = link_xforms.size() # 96 chain links
	for idx in range(link_xforms.size()):
		mm.set_instance_transform(idx, link_xforms[idx])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "TowerCounterweightChainsMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = mats["iron"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi)

	# 3b. Two Tower Portal Status Flapboards & Brass Signal Bells (x = 8.0 & x = 40.0, y = 6.2, z = 8.0)
	for tx: float in [8.0, 40.0]:
		var fb := _make_group("TowerStatusFlapboard_%d" % int(tx), grp)
		fb.position = Vector3(tx, 6.2, 8.0)
		_add_box(fb, "FlapFrame", Vector3(0.36, 1.65, 4.6), Vector3.ZERO, mats["iron"])
		_add_box(fb, "BrassTopTrim", Vector3(0.42, 0.12, 4.75), Vector3(0.0, 0.86, 0.0), mats["brass"])
		for ri in range(3):
			var rz := -1.35 + float(ri) * 1.35
			var is_active := (ri == 2 and is_var_b) or (ri == 0 and not is_var_b)
			_add_box(fb, "FlapPanel_%d" % ri, Vector3(0.42, 0.92, 1.05), Vector3(0.0, 0.0, rz),
				mats["curb"] if is_active else mats["granite"], Vector3.ZERO, false)
		# Tower brass warning bell perched above flapboard
		_add_cyl(fb, "TowerBrassBell", 0.24, 0.42, 0.62, Vector3(0.0, 1.32, 0.0), mats["brass"], Vector3.ZERO, 16)

	# 3c. Four 0.3m Cast-Steel Comb Expansion Joints with Smooth Flush BoxShape3D Walkable Colliders
	for tx: float in [8.0, 40.0]:
		for ty: float in [0.0, 12.0]:
			var jname := "CombExpansionJoint_%d_Y%d" % [int(tx), int(ty)]
			_add_walkable_box(grp, jname, Vector3(0.42, 0.12, 11.2), Vector3(tx, ty - 0.04, 8.0), mats["comb"])
			_add_box(grp, jname + "_CurbW", Vector3(0.08, 0.04, 11.2), Vector3(tx - 0.24, ty + 0.01, 8.0), mats["curb"], Vector3.ZERO, false)
			_add_box(grp, jname + "_CurbE", Vector3(0.08, 0.04, 11.2), Vector3(tx + 0.24, ty + 0.01, 8.0), mats["curb"], Vector3.ZERO, false)
