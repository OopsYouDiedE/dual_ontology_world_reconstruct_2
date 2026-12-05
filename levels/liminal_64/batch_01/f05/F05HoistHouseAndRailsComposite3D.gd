@tool
class_name F05HoistHouseAndRailsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F05 · 矿井提升井架与科佩双笼对重井（S06-09，20×36×32m）— 后置科佩摩擦轮卷扬机房（4.8m 摩擦大轮、
## 制动闸瓦、减速箱、双轨深度指示牌）、E0 嵌入式矿车铁轨与 1900 铁斗矿车、明敷黄铜液压管、
## 以及 MultiMeshInstance3D 井架钢铆钉/罐道导轨夹具/钢梯踏棍（>= 180 实例）。

const F05Mat := preload("res://levels/liminal_64/batch_01/f05/F05Materials.gd")

@export_group("Hoist State")
## A 笼所在模数层位 0..3（B 笼严格镜像位于 3 - cage_level_index）
@export_range(0, 3, 1) var cage_level_index: int = 1:
	set(v):
		cage_level_index = clampi(v, 0, 3)
		mesh_changed()

@export var brake_engaged: bool = false:
	set(v):
		brake_engaged = v
		mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [cage_level_index, brake_engaged]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(2.0, 0.0, 0.5)),
		to_plan(Vector3(18.0, 0.0, 0.5)),
		to_plan(Vector3(18.0, 0.0, 31.2)),
		to_plan(Vector3(2.0, 0.0, 31.2)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"steel_dark": F05Mat.soot_steel_truss(),
		"steel_bright": F05Mat.bright_steel_edge(),
		"brass": F05Mat.brass_bell(),
		"porcelain": F05Mat.porcelain_sign(),
		"concrete": F05Mat.concrete_deck(),
		"pine": F05Mat.pine_plank(),
		"red": F05Mat.cable_red(),
		"white": F05Mat.cable_white(),
		"brick": F05Mat.red_brown_brick(),
	}

	_build_koepe_hoist_house(mats)
	_build_embedded_minecart_rails_and_carts(mats)
	_build_exposed_brass_hydraulic_line(mats)
	_build_multimesh_industrial_details(mats)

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

func _add_cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, radial_segs: int = 18, cast_shadow: bool = true) -> MeshInstance3D:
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
	tm.rings = 28
	tm.ring_segments = 12
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

# ── 1. Rear Koepe Friction-Wheel Hoist House (z = 24..31, y = 0..8m) ─────────

func _build_koepe_hoist_house(mats: Dictionary) -> void:
	var house := _make_group("KoepeHoistHouse")
	var wheel_center := Vector3(10.0, 3.25, 27.4)
	var wheel_r := 2.40 # 4.8m diameter Koepe friction sheave

	# 1a. Heavy concrete foundation piers & cast-iron main pillow blocks
	for sx_sign: float in [-1.0, 1.0]:
		var px := wheel_center.x + sx_sign * 1.45
		var tag := "W" if sx_sign < 0.0 else "E"
		_add_box(house, "ConcreteFoundation_%s" % tag, Vector3(1.15, 2.25, 4.6),
			Vector3(px, 1.125, wheel_center.z), mats["concrete"])
		_add_box(house, "BearingPedestal_%s" % tag, Vector3(0.82, 0.95, 1.35),
			Vector3(px, 2.72, wheel_center.z), mats["steel_dark"])
		_add_cyl(house, "BearingCap_%s" % tag, 0.36, 0.36, 0.90,
			Vector3(px, wheel_center.y, wheel_center.z), mats["brass"], Vector3(0.0, 0.0, 90.0), 16)

	# Main horizontal steel axle shaft spanning wheel + reducer coupling
	_add_cyl(house, "MainHoistAxle", 0.24, 0.24, 6.2,
		Vector3(wheel_center.x - 1.1, wheel_center.y, wheel_center.z), mats["steel_bright"], Vector3(0.0, 0.0, 90.0), 20)

	# 1b. Giant 4.8m-diameter Koepe Friction Drive Wheel (YZ plane, rotating about X)
	var wheel := _make_group("KoepeFrictionWheel_480cm", house)
	wheel.position = wheel_center
	# Twin outer steel rim flanges + central pinewood friction lagging groove
	_add_torus(wheel, "RimFlange_W", wheel_r - 0.22, wheel_r, Vector3(-0.34, 0.0, 0.0), mats["steel_bright"], Vector3(0.0, 0.0, 90.0))
	_add_torus(wheel, "RimFlange_E", wheel_r - 0.22, wheel_r, Vector3(0.34, 0.0, 0.0), mats["steel_bright"], Vector3(0.0, 0.0, 90.0))
	_add_torus(wheel, "PineFrictionGroove", wheel_r - 0.28, wheel_r - 0.06, Vector3.ZERO, mats["pine"], Vector3(0.0, 0.0, 90.0))
	# Heavy hub & 12 radial spokes
	_add_cyl(wheel, "WheelHub", 0.62, 0.62, 0.96, Vector3.ZERO, mats["steel_dark"], Vector3(0.0, 0.0, 90.0), 20)
	for s in range(12):
		var deg := float(s) * 30.0
		_add_box(wheel, "WheelSpoke_%02d" % s, Vector3(0.16, wheel_r * 1.82, 0.14),
			Vector3(-0.18, 0.0, 0.0), mats["steel_dark"], Vector3(deg, 0.0, 0.0))
		_add_box(wheel, "WheelSpokeB_%02d" % s, Vector3(0.16, wheel_r * 1.82, 0.14),
			Vector3(0.18, 0.0, 0.0), mats["steel_dark"], Vector3(deg, 0.0, 0.0))

	# 1c. Dual Opposed Post Brake Shoes clamping the Koepe wheel rim (N & S posts)
	var brake_gap := 0.03 if brake_engaged else 0.18
	for z_sign: float in [-1.0, 1.0]:
		var bz := wheel_center.z + z_sign * (wheel_r + 0.16 + brake_gap)
		var btag := "N" if z_sign < 0.0 else "S"
		_add_box(house, "BrakePost_%s" % btag, Vector3(0.95, 3.85, 0.24),
			Vector3(wheel_center.x, 2.25, bz + z_sign * 0.20), mats["steel_dark"])
		_add_box(house, "BrakeShoeWood_%s" % btag, Vector3(0.86, 1.65, 0.18),
			Vector3(wheel_center.x, wheel_center.y, bz), mats["pine"])
	# Top tie rod & hydraulic brake cylinder atop South brake post
	_add_cyl(house, "BrakeTieRod", 0.06, 0.06, 5.8,
		Vector3(wheel_center.x, wheel_center.y + 1.95, wheel_center.z), mats["steel_bright"], Vector3(90.0, 0.0, 0.0), 10)
	_add_cyl(house, "BrakeHydraulicCyl", 0.28, 0.28, 1.25,
		Vector3(wheel_center.x, 1.25, wheel_center.z + 3.15), mats["brass"], Vector3.ZERO, 16)

	# 1d. Heavy Hoist Reduction Gearbox (West of Koepe wheel, x = 6.2)
	var gbox := _make_group("HoistReductionGearbox", house)
	gbox.position = Vector3(6.2, 0.0, wheel_center.z)
	_add_box(gbox, "GearboxPlinth", Vector3(2.8, 1.4, 3.4), Vector3(0.0, 0.70, 0.0), mats["concrete"])
	_add_box(gbox, "GearboxLower", Vector3(2.4, 1.85, 2.8), Vector3(0.0, 2.32, 0.0), mats["steel_dark"])
	_add_cyl(gbox, "BullGearDome", 1.15, 1.15, 1.45, Vector3(0.0, 3.25, 0.0), mats["steel_dark"], Vector3(0.0, 0.0, 90.0), 22)
	for fi in range(6):
		var fz := -1.1 + float(fi) * 0.44
		_add_box(gbox, "CoolingRib_%d" % fi, Vector3(2.55, 1.60, 0.07), Vector3(0.0, 2.32, fz), mats["steel_dark"], Vector3.ZERO, false)
	# Flywheel motor drum attached to South side of gearbox
	_add_cyl(gbox, "DriveMotorStator", 0.92, 0.92, 1.65, Vector3(-1.85, 2.55, 0.0), mats["steel_dark"], Vector3(0.0, 0.0, 90.0), 20)
	_add_box(gbox, "GearboxPorcelainTag", Vector3(0.65, 0.28, 0.04), Vector3(0.0, 2.65, -1.42), mats["porcelain"], Vector3.ZERO, false)

	# 1e. Dual-Track Depth Indicator Board (porcelain dial + mirrored red/white pointers)
	var ind := _make_group("DualTrackDepthIndicator", house)
	ind.position = Vector3(13.8, 0.0, 25.0)
	_add_box(ind, "IndicatorCabinet", Vector3(2.15, 1.15, 0.85), Vector3(0.0, 0.575, 0.0), mats["steel_dark"])
	_add_box(ind, "IndicatorColumnFrame", Vector3(2.05, 3.85, 0.34), Vector3(0.0, 3.05, 0.0), mats["steel_dark"])
	# Twin vertical porcelain graduation boards (Left = Cage A, Right = Cage B)
	_add_box(ind, "ScaleBoard_CageA", Vector3(0.76, 3.45, 0.06), Vector3(-0.46, 3.05, -0.19), mats["porcelain"], Vector3.ZERO, false)
	_add_box(ind, "ScaleBoard_CageB", Vector3(0.76, 3.45, 0.06), Vector3(0.46, 3.05, -0.19), mats["porcelain"], Vector3.ZERO, false)
	# Brass crown & level graduation ticks (L0..L3)
	_add_box(ind, "BrassCrown", Vector3(2.22, 0.16, 0.44), Vector3(0.0, 5.02, 0.0), mats["brass"])
	for lv in range(4):
		var ly := 1.65 + float(lv) * 0.92
		_add_box(ind, "TickA_L%d" % lv, Vector3(0.64, 0.05, 0.03), Vector3(-0.46, ly, -0.22), mats["steel_dark"], Vector3.ZERO, false)
		_add_box(ind, "TickB_L%d" % lv, Vector3(0.64, 0.05, 0.03), Vector3(0.46, ly, -0.22), mats["steel_dark"], Vector3.ZERO, false)
	# Mirrored pointers (Cage A red, Cage B white)
	var ptr_a_y := 1.65 + float(cage_level_index) * 0.92
	var ptr_b_y := 1.65 + float(3 - cage_level_index) * 0.92
	_add_box(ind, "Pointer_CageA_Red", Vector3(0.84, 0.12, 0.10), Vector3(-0.46, ptr_a_y, -0.25), mats["red"], Vector3.ZERO, false)
	_add_box(ind, "Pointer_CageB_White", Vector3(0.84, 0.12, 0.10), Vector3(0.46, ptr_b_y, -0.25), mats["white"], Vector3.ZERO, false)

# ── 2. Flush Embedded Minecart Rails (Anti-Trip BoxShape3D) + 1900 Iron Carts

func _build_embedded_minecart_rails_and_carts(mats: Dictionary) -> void:
	var grp := _make_group("CollarHallRailsAndCarts")
	var track_xs: Array[float] = [8.0, 12.0]
	var gauge_half := 0.45
	var z_start := 0.6
	var z_end := 11.8
	var rail_len := z_end - z_start
	var z_mid := (z_start + z_end) * 0.5

	var rail_sb := StaticBody3D.new()
	rail_sb.name = "FlushRailBedCollider"
	grp.add_child(rail_sb)

	for ti in range(track_xs.size()):
		var tx: float = track_xs[ti]
		# Flush concrete inlay bed between rails so players never snag on grooves
		_add_box(grp, "FlushInlayBed_%d" % ti, Vector3(1.18, 0.04, rail_len),
			Vector3(tx, 0.015, z_mid), mats["concrete"], Vector3.ZERO, false)
		# Twin steel rails flush with collar floor
		_add_box(grp, "Rail_%d_W" % ti, Vector3(0.08, 0.05, rail_len),
			Vector3(tx - gauge_half, 0.025, z_mid), mats["steel_bright"], Vector3.ZERO, false)
		_add_box(grp, "Rail_%d_E" % ti, Vector3(0.08, 0.05, rail_len),
			Vector3(tx + gauge_half, 0.025, z_mid), mats["steel_bright"], Vector3.ZERO, false)
		# Timber sleeper cross-ties flush with bed
		for si in range(11):
			var sz := z_start + 0.5 + float(si) * 1.02
			_add_box(grp, "Sleeper_%d_%02d" % [ti, si], Vector3(1.32, 0.02, 0.18),
				Vector3(tx, 0.01, sz), mats["pine"], Vector3.ZERO, false)

		# Smooth flush BoxShape3D collider across each track bed (anti-trip)
		var col := CollisionShape3D.new()
		col.name = "ColTrack_%d" % ti
		var bx := BoxShape3D.new()
		bx.size = Vector3(1.36, 0.05, rail_len)
		col.shape = bx
		col.position = Vector3(tx, 0.025, z_mid)
		rail_sb.add_child(col)

	# Two parked 1900 riveted iron-hopper minecarts
	_build_1900_minecart(grp, "Minecart_TrackA", Vector3(8.0, 0.04, 4.8), mats)
	_build_1900_minecart(grp, "Minecart_TrackB", Vector3(12.0, 0.04, 8.2), mats)

func _build_1900_minecart(parent: Node3D, node_name: String, pos: Vector3, mats: Dictionary) -> void:
	var cart := _make_group(node_name, parent)
	cart.position = pos
	# Steel chassis frame & 4 flanged wheels
	_add_box(cart, "Chassis", Vector3(1.06, 0.14, 1.95), Vector3(0.0, 0.34, 0.0), mats["steel_dark"])
	for sx: float in [-0.46, 0.46]:
		for sz: float in [-0.58, 0.58]:
			_add_cyl(cart, "Wheel_%d_%d" % [int(sx * 10), int(sz * 10)], 0.22, 0.22, 0.10,
				Vector3(sx, 0.22, sz), mats["steel_bright"], Vector3(0.0, 0.0, 90.0), 14)
	# Riveted iron hopper tub (tapered side walls + reinforced bright steel top lip)
	_add_box(cart, "HopperFloor", Vector3(1.08, 0.10, 1.80), Vector3(0.0, 0.46, 0.0), mats["steel_dark"])
	_add_box(cart, "HopperSide_W", Vector3(0.08, 0.82, 1.84), Vector3(-0.56, 0.88, 0.0), mats["steel_dark"], Vector3(0.0, 0.0, 10.0))
	_add_box(cart, "HopperSide_E", Vector3(0.08, 0.82, 1.84), Vector3(0.56, 0.88, 0.0), mats["steel_dark"], Vector3(0.0, 0.0, -10.0))
	_add_box(cart, "HopperEnd_N", Vector3(1.24, 0.82, 0.08), Vector3(0.0, 0.88, -0.90), mats["steel_dark"])
	_add_box(cart, "HopperEnd_S", Vector3(1.24, 0.82, 0.08), Vector3(0.0, 0.88, 0.90), mats["steel_dark"])
	_add_box(cart, "HopperRim_N", Vector3(1.34, 0.08, 0.12), Vector3(0.0, 1.30, -0.90), mats["steel_bright"])
	_add_box(cart, "HopperRim_S", Vector3(1.34, 0.08, 0.12), Vector3(0.0, 1.30, 0.90), mats["steel_bright"])
	# Front & rear bumper couplers
	_add_cyl(cart, "Bumper_N", 0.10, 0.10, 0.22, Vector3(0.0, 0.34, -1.06), mats["brass"], Vector3(90.0, 0.0, 0.0), 10)
	_add_cyl(cart, "Bumper_S", 0.10, 0.10, 0.22, Vector3(0.0, 0.34, 1.06), mats["brass"], Vector3(90.0, 0.0, 0.0), 10)

# ── 3. Exposed Brass Hydraulic High-Pressure Line (-> F01) & Gauges ──────────

func _build_exposed_brass_hydraulic_line(mats: Dictionary) -> void:
	var grp := _make_group("BrassHydraulicLineToF01")
	var px := 15.65
	var py := 1.45

	# Long horizontal high-pressure brass pipe running from hoist brake cylinder (z=29.5) to F01 North port (z=0.6)
	_add_cyl(grp, "MainBrassLine", 0.13, 0.13, 28.9, Vector3(px, py, 15.05), mats["brass"], Vector3(90.0, 0.0, 0.0), 16)
	# Return cross branch feeding the brake hydraulic cylinder in the hoist house
	_add_cyl(grp, "BrakeFeederBranch", 0.11, 0.11, 5.65, Vector3(12.85, py, 29.5), mats["brass"], Vector3(0.0, 0.0, 90.0), 14)

	# Flanges & steel brackets every 3.5m
	for i in range(9):
		var pz := 1.2 + float(i) * 3.5
		_add_cyl(grp, "PipeFlange_%d" % i, 0.20, 0.20, 0.10, Vector3(px, py, pz), mats["steel_dark"], Vector3(90.0, 0.0, 0.0), 12)
		_add_box(grp, "PipeStanchion_%d" % i, Vector3(0.14, py, 0.14), Vector3(px, py * 0.5, pz), mats["steel_dark"], Vector3.ZERO, false)

	# Two pressure gauge & brass handwheel valve stations (at z = 6.5 and z = 24.5)
	for gi in range(2):
		var gz := 6.5 if gi == 0 else 24.5
		var st := _make_group("HydraulicGaugeStation_%d" % gi, grp)
		st.position = Vector3(px, py, gz)
		_add_cyl(st, "ValveTee", 0.18, 0.18, 0.42, Vector3.ZERO, mats["steel_dark"], Vector3(90.0, 0.0, 0.0), 14)
		_add_cyl(st, "ValveStem", 0.035, 0.035, 0.36, Vector3(-0.24, 0.0, 0.0), mats["steel_bright"], Vector3(0.0, 0.0, 90.0), 10)
		_add_torus(st, "BrassValveWheel", 0.20, 0.26, Vector3(-0.42, 0.0, 0.0), mats["brass"], Vector3(0.0, 0.0, 90.0))
		# Pressure dial gauge rising above tee
		_add_cyl(st, "GaugeStem", 0.025, 0.025, 0.42, Vector3(0.0, 0.32, 0.0), mats["brass"], Vector3.ZERO, 8)
		_add_cyl(st, "GaugeBezel", 0.18, 0.18, 0.09, Vector3(0.0, 0.58, 0.0), mats["brass"], Vector3(0.0, 0.0, 90.0), 18)
		_add_cyl(st, "GaugeFace", 0.15, 0.15, 0.03, Vector3(-0.04, 0.58, 0.0), mats["porcelain"], Vector3(0.0, 0.0, 90.0), 16, false)
		var needle_pitch := -40.0 if brake_engaged else (float(cage_level_index) * 28.0 - 30.0)
		_add_box(st, "GaugeNeedle", Vector3(0.02, 0.12, 0.02),
			Vector3(-0.06, 0.58, 0.0), mats["red"], Vector3(needle_pitch, 0.0, 0.0), false)

# ── 4. MultiMeshInstance3D: Headframe Rivets, Guide Clamps & Ladder Rungs ────

func _build_multimesh_industrial_details(mats: Dictionary) -> void:
	var grp := _make_group("BatchedIndustrialDetails")

	# 4a. 120 steel rivets along the 4 main headframe corner columns (y = 0..29m)
	var rivet_xforms: Array[Transform3D] = []
	var hf_cols: Array[Vector2] = [Vector2(4.0, 12.0), Vector2(16.0, 12.0), Vector2(16.0, 20.0), Vector2(4.0, 20.0)]
	for col_pt in hf_cols:
		for ri in range(30):
			var ry := 0.5 + float(ri) * 0.98
			rivet_xforms.append(Transform3D(Basis.IDENTITY, Vector3(col_pt.x + 0.52, ry, col_pt.y)))

	var mm_rivets := MultiMesh.new()
	mm_rivets.transform_format = MultiMesh.TRANSFORM_3D
	var r_mesh := SphereMesh.new()
	r_mesh.radius = 0.05
	r_mesh.height = 0.10
	r_mesh.radial_segments = 8
	r_mesh.rings = 4
	mm_rivets.mesh = r_mesh
	mm_rivets.instance_count = rivet_xforms.size() # 120 rivets
	for idx in range(rivet_xforms.size()):
		mm_rivets.set_instance_transform(idx, rivet_xforms[idx])

	var mmi_rivets := MultiMeshInstance3D.new()
	mmi_rivets.name = "HeadframeRivetsMultiMesh"
	mmi_rivets.multimesh = mm_rivets
	mmi_rivets.material_override = mats["steel_dark"]
	mmi_rivets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi_rivets)

	# 4b. 60 shaft cage-guide rail clamps along the 4 vertical guide tracks (y = -3.5..24.5m)
	var clamp_xforms: Array[Transform3D] = []
	var guide_xs: Array[float] = [6.2, 9.75, 10.25, 13.8]
	for gx in guide_xs:
		for ci in range(15):
			var cy := -3.2 + float(ci) * 1.95
			clamp_xforms.append(Transform3D(Basis.IDENTITY, Vector3(gx, cy, 16.0)))

	var mm_clamps := MultiMesh.new()
	mm_clamps.transform_format = MultiMesh.TRANSFORM_3D
	var c_mesh := BoxMesh.new()
	c_mesh.size = Vector3(0.24, 0.18, 0.42)
	mm_clamps.mesh = c_mesh
	mm_clamps.instance_count = clamp_xforms.size() # 60 clamps
	for idx in range(clamp_xforms.size()):
		mm_clamps.set_instance_transform(idx, clamp_xforms[idx])

	var mmi_clamps := MultiMeshInstance3D.new()
	mmi_clamps.name = "ShaftGuideClampsMultiMesh"
	mmi_clamps.multimesh = mm_clamps
	mmi_clamps.material_override = mats["steel_dark"]
	mmi_clamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi_clamps)

	# 4c. 62 steel ladder rungs ascending the headframe NW leg (y = 0.4..23.6m)
	var rung_xforms: Array[Transform3D] = []
	var rung_basis := Basis(Vector3.RIGHT, PI * 0.5)
	for li in range(62):
		var ly := 0.4 + float(li) * 0.38
		rung_xforms.append(Transform3D(rung_basis, Vector3(3.42, ly, 12.0)))

	var mm_rungs := MultiMesh.new()
	mm_rungs.transform_format = MultiMesh.TRANSFORM_3D
	var rung_mesh := CylinderMesh.new()
	rung_mesh.top_radius = 0.022
	rung_mesh.bottom_radius = 0.022
	rung_mesh.height = 0.56
	rung_mesh.radial_segments = 8
	mm_rungs.mesh = rung_mesh
	mm_rungs.instance_count = rung_xforms.size() # 62 rungs (total 242 instances >= 180)
	for idx in range(rung_xforms.size()):
		mm_rungs.set_instance_transform(idx, rung_xforms[idx])

	var mmi_rungs := MultiMeshInstance3D.new()
	mmi_rungs.name = "SteelLadderRungsMultiMesh"
	mmi_rungs.multimesh = mm_rungs
	mmi_rungs.material_override = mats["steel_bright"]
	mmi_rungs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi_rungs)
