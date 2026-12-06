@tool
class_name F07TracksCarriageAndClockComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F07 · 单跨拱棚站台与下沉轨槽（S01-01，巴黎奥赛，32×24×48m）—
## 1) 中央 18m 下沉三股道轨槽（3 股双轨铁轨、平整防抖道床碰撞面、3 组缓冲挡车器、1 节 1900 巴黎木构客车车厢）
## 2) 悬吊于拱棚中轴 +13m 的巴黎奥赛双面 03:38 大钟 + 顶部机械翻牌发车板
## 3) 站台黄铜扳道闸杆组 + 通往 F06 的立柱气动汽笛管

const F07Mat := preload("res://levels/liminal_64/batch_01/f07/F07Materials.gd")

## Service stair-ramp from the trackbed down to the sunken rail tunnel floor (local y = -4, ballast top of TrainShedArch).
const DESCENT_Z0: float = 36.0   # top of the ramp / open end of the slot
const DESCENT_Z1: float = 40.8   # south end of the slot in the trackbed
const DESCENT_RUN: float = 7.5   # horizontal run of the ramp (bottom lands at z = 43.5)
const DESCENT_X: float = 13.0
const TUNNEL_FLOOR_Y: float = -4.0

@export_group("Station Geometry")
@export var trench_floor_y: float = 0.0:
	set(v):
		trench_floor_y = v
		shape_changed()

@export var platform_y: float = 4.0:
	set(v):
		platform_y = v
		shape_changed()

@export var carriage_z: float = 23.0:
	set(v):
		carriage_z = clampf(v, 12.0, 36.0)
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [trench_floor_y, platform_y, carriage_z]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(5.0, 0.0, 0.5)),
		to_plan(Vector3(27.0, 0.0, 0.5)),
		to_plan(Vector3(27.0, 0.0, 47.5)),
		to_plan(Vector3(5.0, 0.0, 47.5)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"iron": F07Mat.smoked_arch_iron(),
		"basalt": F07Mat.basalt_platform(),
		"limestone": F07Mat.warm_limestone(),
		"granite": F07Mat.pale_granite_curb(),
		"brass": F07Mat.brass_lever_clock(),
		"porcelain": F07Mat.porcelain_clock_face(),
		"glass": F07Mat.skylight_glass(),
		"lamp": F07Mat.globe_lamp_lens(),
		"wood": F07Mat.carriage_wood(),
	}

	_build_three_track_trench_and_buffers(mats)
	_build_1900_wooden_passenger_carriage(mats)
	_build_orsay_suspended_clock_and_flapboard(mats)
	_build_brass_switch_levers_and_whistle_pipe(mats)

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

# ── 1. Central 18m Sunken 3-Track Trench, Smooth Trackbed & Buffer Stops ────

func _build_three_track_trench_and_buffers(mats: Dictionary) -> void:
	var grp := _make_group("SunkenThreeTrackTrench")
	var y0 := trench_floor_y
	var track_xs: Array[float] = [10.2, 16.0, 21.8]
	var gauge_half := 0.72 # 1.44m standard gauge
	var z_len := 46.0
	var z_mid := 24.0

	# Smooth basalt trackbed mat across the 18m trench (x = 7.1..24.9, z = 1..47) + anti-jitter flat collider.
	# A 2.0m service-descent slot (x = 12..14, z = 36..40.8) is left open in the bed for the stair-ramp down to
	# the sunken rail tunnel (y = -4), so the bed is laid as four abutting slabs around it.
	var bed_pieces: Array[Rect2] = [
		Rect2(7.1, 1.0, 4.9, 46.0),                  # west of the slot, full length
		Rect2(14.0, 1.0, 10.9, 46.0),                # east of the slot, full length
		Rect2(12.0, 1.0, 2.0, DESCENT_Z0 - 1.0),     # slot strip north of the descent
		Rect2(12.0, DESCENT_Z1, 2.0, 47.0 - DESCENT_Z1),  # slot strip south of the descent
	]
	var sb := StaticBody3D.new()
	sb.name = "SmoothTrackbedCollider"
	grp.add_child(sb)
	for bi in range(bed_pieces.size()):
		var r: Rect2 = bed_pieces[bi]
		var bcx := r.position.x + r.size.x * 0.5
		var bcz := r.position.y + r.size.y * 0.5
		_add_box(grp, "BasaltTrackbedSlab_%d" % bi, Vector3(r.size.x, 0.14, r.size.y),
			Vector3(bcx, y0 + 0.05, bcz), mats["basalt"], Vector3.ZERO, false)
		var col := CollisionShape3D.new()
		col.name = "ColTrackbed" if bi == 0 else "ColTrackbed_%d" % bi
		var bx := BoxShape3D.new()
		bx.size = Vector3(r.size.x, 0.16, r.size.y)
		col.shape = bx
		col.position = Vector3(bcx, y0 + 0.06, bcz)
		sb.add_child(col)
	_add_box(grp, "TrenchCurb_W", Vector3(0.36, 0.20, z_len),
		Vector3(7.25, y0 + 0.12, z_mid), mats["granite"], Vector3.ZERO, false)
	_add_box(grp, "TrenchCurb_E", Vector3(0.36, 0.20, z_len),
		Vector3(24.75, y0 + 0.12, z_mid), mats["granite"], Vector3.ZERO, false)
	_build_rail_tunnel_descent(grp, mats, y0 + 0.14)
	_build_trench_edge_bevels(grp, mats, y0)

	# 3 pairs of 1900 steel rails + end buffer stops at z = 2.6m
	var sleeper_xforms: Array[Transform3D] = []
	for ti in range(track_xs.size()):
		var tx: float = track_xs[ti]
		_add_box(grp, "Rail_%d_W" % ti, Vector3(0.09, 0.14, z_len - 1.0),
			Vector3(tx - gauge_half, y0 + 0.16, z_mid), mats["iron"], Vector3.ZERO, false)
		_add_box(grp, "Rail_%d_E" % ti, Vector3(0.09, 0.14, z_len - 1.0),
			Vector3(tx + gauge_half, y0 + 0.16, z_mid), mats["iron"], Vector3.ZERO, false)

		# 44 timber sleepers per track (3 * 44 = 132 batched instances)
		for si in range(44):
			var sz := 2.0 + float(si) * 1.02
			sleeper_xforms.append(Transform3D(Basis.IDENTITY, Vector3(tx, y0 + 0.11, sz)))

		# Heavy riveted railway buffer stop at north end (z = 2.6m)
		var buf := _make_group("BufferStop_Track%d" % ti, grp)
		buf.position = Vector3(tx, y0 + 0.12, 2.6)
		_add_box(buf, "StonePlinth", Vector3(2.3, 0.36, 1.4), Vector3(0.0, 0.18, -0.35), mats["limestone"])
		for sx: float in [-0.72, 0.72]:
			_add_box(buf, "FrontStrut_%d" % int(sx * 10), Vector3(0.14, 1.35, 0.16),
				Vector3(sx, 0.62, 0.18), mats["iron"], Vector3(-24.0, 0.0, 0.0))
			_add_box(buf, "BackStrut_%d" % int(sx * 10), Vector3(0.14, 1.45, 0.16),
				Vector3(sx, 0.62, -0.46), mats["iron"], Vector3(28.0, 0.0, 0.0))
		_add_box(buf, "BufferCrossBeam", Vector3(2.15, 0.34, 0.24), Vector3(0.0, 1.05, 0.42), mats["wood"])
		# Twin spring buffer plates
		_add_cyl(buf, "BufferDisc_W", 0.22, 0.22, 0.18, Vector3(-0.72, 1.05, 0.60), mats["brass"], Vector3(90.0, 0.0, 0.0), 14)
		_add_cyl(buf, "BufferDisc_E", 0.22, 0.22, 0.18, Vector3(0.72, 1.05, 0.60), mats["brass"], Vector3(90.0, 0.0, 0.0), 14)
		_add_cyl(buf, "StopLantern", 0.12, 0.12, 0.22, Vector3(0.0, 1.38, 0.42), mats["lamp"], Vector3.ZERO, 12, false)

	# MultiMesh batch for all 132 timber sleepers
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sl_mesh := BoxMesh.new()
	sl_mesh.size = Vector3(2.25, 0.06, 0.22)
	mm.mesh = sl_mesh
	mm.instance_count = sleeper_xforms.size()
	for idx in range(sleeper_xforms.size()):
		mm.set_instance_transform(idx, sleeper_xforms[idx])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "TrackSleepersMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = mats["wood"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi)

## The trackbed stands 0.14m proud of the E0 floors (y = 0) on both trench edges. The player capsule cannot step up a
## ledge, so anything that stepped down off the bed into the refuge niche / under-gallery doorway could not return.
## A 0.4m-wide bevel along each trench edge turns the ledge into a ~19 degree ramp (collision matches the mesh).
func _build_trench_edge_bevels(grp: Node3D, mats: Dictionary, y0: float) -> void:
	var bevel_w := 0.4
	var bevel_h := 0.14
	var z0 := 1.0
	var z1 := 47.0
	for is_west in [true, false]:
		var pm := PrismMesh.new()
		pm.size = Vector3(bevel_w, bevel_h, z1 - z0)
		pm.left_to_right = 1.0 if is_west else 0.0
		var x_c: float = (7.1 - bevel_w * 0.5) if is_west else (24.9 + bevel_w * 0.5)
		var bpos := Vector3(x_c, y0 + bevel_h * 0.5, 0.5 * (z0 + z1))
		var tag := "W" if is_west else "E"
		var mi := MeshInstance3D.new()
		mi.name = "TrenchEdgeBevel_%s" % tag
		mi.mesh = pm
		mi.material_override = mats["granite"]
		mi.position = bpos
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grp.add_child(mi)
		var sb := StaticBody3D.new()
		sb.name = "Col_TrenchEdgeBevel_%s" % tag
		sb.position = bpos
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		cs.shape = pm.create_convex_shape()
		sb.add_child(cs)
		grp.add_child(sb)

## Slot in the trackbed with a 29-degree non-slip service ramp (1.8m wide) down to the rail-tunnel ballast bed,
## parapet cheeks on both sides and a stone cap at the south end of the slot.
func _build_rail_tunnel_descent(grp: Node3D, mats: Dictionary, bed_top_y: float) -> void:
	var desc := _make_group("RailTunnelDescent", grp)
	var top := Vector3(DESCENT_X, bed_top_y, DESCENT_Z0)
	var bot := Vector3(DESCENT_X, TUNNEL_FLOOR_Y, DESCENT_Z0 + DESCENT_RUN)
	var dvec := bot - top
	var rlen := dvec.length()
	var pitch := atan2(-dvec.y, dvec.z)
	var rbasis := Basis(Vector3.RIGHT, pitch)
	var normal := rbasis * Vector3.UP
	var thick := 0.2
	var center := top.lerp(bot, 0.5) - normal * (thick * 0.5)
	var rw := 1.8

	var mi := MeshInstance3D.new()
	mi.name = "DescentRamp"
	var bm := BoxMesh.new()
	bm.size = Vector3(rw, thick, rlen)
	mi.mesh = bm
	mi.material_override = mats["iron"]
	mi.transform = Transform3D(rbasis, center)
	desc.add_child(mi)

	var rsb := StaticBody3D.new()
	rsb.name = "Col_DescentRamp"
	rsb.transform = Transform3D(rbasis, center)
	var rcs := CollisionShape3D.new()
	rcs.name = "Shape"
	var rbs := BoxShape3D.new()
	rbs.size = Vector3(rw, thick, rlen + 0.14)
	rcs.shape = rbs
	rsb.add_child(rcs)
	desc.add_child(rsb)

	# Brass non-slip cleats every 0.6m
	var n_cleats := int(rlen / 0.6)
	for ci in range(1, n_cleats):
		var cp := top.lerp(bot, float(ci) / float(n_cleats)) + normal * 0.02
		var cm := MeshInstance3D.new()
		cm.name = "DescentCleat_%02d" % ci
		var cbm := BoxMesh.new()
		cbm.size = Vector3(rw - 0.2, 0.04, 0.07)
		cm.mesh = cbm
		cm.material_override = mats["brass"]
		cm.transform = Transform3D(rbasis, cp)
		cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		desc.add_child(cm)

	# Sub-platform foundation walls closing the rail tunnel (y = -4..0) along both trench edges; without them the
	# tunnel floor (ballast x = 7..25) has open sides over the void under the platforms.
	for wx in [6.9, 25.1]:
		var wtag := "W" if wx < 16.0 else "E"
		_add_parapet(desc, "TunnelFoundationWall_%s" % wtag, Vector3(wx, TUNNEL_FLOOR_Y + 2.0, 24.0), Vector3(0.2, 4.0, 46.0), mats["limestone"])

	# Parapet cheeks (0.9m high, solid) along both slot edges and a cap at the south end
	var slot_len := DESCENT_Z1 - DESCENT_Z0
	var zc := 0.5 * (DESCENT_Z0 + DESCENT_Z1)
	for sx in [-1.0, 1.0]:
		var wx: float = DESCENT_X + sx * (1.0 + 0.1)
		_add_parapet(desc, "DescentParapet_%s" % ("W" if sx < 0.0 else "E"), Vector3(wx, bed_top_y + 0.45, zc), Vector3(0.2, 0.9, slot_len), mats["limestone"])
	_add_parapet(desc, "DescentParapet_S", Vector3(DESCENT_X, bed_top_y + 0.45, DESCENT_Z1 + 0.1), Vector3(2.4, 0.9, 0.2), mats["limestone"])

func _add_parapet(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	_add_box(parent, node_name, size, pos, mat)
	var sb := StaticBody3D.new()
	sb.name = "Col_" + node_name
	sb.position = pos
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)

# ── 2. Authentic 1900 Wooden Passenger Carriage (Breaks Long Sightline) ──────

func _build_1900_wooden_passenger_carriage(mats: Dictionary) -> void:
	var car := _make_group("PassengerCarriage_1900")
	car.position = Vector3(16.0, trench_floor_y + 0.22, carriage_z)

	var body_len := 14.4
	var body_w := 3.00

	# 2a. Steel underframe & twin 4-wheel bogies (front z=-4.8, rear z=+4.8)
	_add_box(car, "SteelUnderframe", Vector3(2.65, 0.28, body_len + 1.4), Vector3(0.0, 1.02, 0.0), mats["iron"])
	for bz: float in [-4.8, 4.8]:
		var bogie := _make_group("Bogie_%d" % int(bz * 10), car)
		bogie.position = Vector3(0.0, 0.52, bz)
		_add_box(bogie, "BogieFrame_W", Vector3(0.16, 0.34, 2.5), Vector3(-0.88, 0.14, 0.0), mats["iron"])
		_add_box(bogie, "BogieFrame_E", Vector3(0.16, 0.34, 2.5), Vector3(0.88, 0.14, 0.0), mats["iron"])
		_add_box(bogie, "BogieBolster", Vector3(1.92, 0.28, 0.48), Vector3(0.0, 0.22, 0.0), mats["iron"])
		for az: float in [-0.88, 0.88]:
			_add_cyl(bogie, "Axle_%d" % int(az * 10), 0.09, 0.09, 1.80, Vector3(0.0, 0.0, az), mats["iron"], Vector3(0.0, 0.0, 90.0), 12)
			for wx: float in [-0.72, 0.72]:
				_add_cyl(bogie, "Wheel_%d_%d" % [int(wx * 10), int(az * 10)], 0.48, 0.48, 0.12,
					Vector3(wx, 0.0, az), mats["iron"], Vector3(0.0, 0.0, 90.0), 18)

	# End couplers, buffers & open boarding vestibules (z = +-7.5)
	for ez: float in [-1.0, 1.0]:
		var end_z := ez * (body_len * 0.5 + 0.52)
		_add_box(car, "VestibuleDeck_%d" % int(ez), Vector3(2.75, 0.14, 0.95), Vector3(0.0, 1.18, end_z), mats["wood"])
		_add_box(car, "EndRailing_%d" % int(ez), Vector3(2.55, 0.92, 0.08), Vector3(0.0, 1.70, end_z + ez * 0.42), mats["iron"])
		_add_box(car, "BrassHandrail_%d" % int(ez), Vector3(2.60, 0.06, 0.08), Vector3(0.0, 2.18, end_z + ez * 0.42), mats["brass"])
		_add_cyl(car, "CarBufferW_%d" % int(ez), 0.18, 0.18, 0.34, Vector3(-0.72, 1.02, end_z + ez * 0.58), mats["iron"], Vector3(90.0, 0.0, 0.0), 12)
		_add_cyl(car, "CarBufferE_%d" % int(ez), 0.18, 0.18, 0.34, Vector3(0.72, 1.02, end_z + ez * 0.58), mats["iron"], Vector3(90.0, 0.0, 0.0), 12)

	# 2b. Dark mahogany wooden coach body + 7 arched side windows per side
	_add_box(car, "LowerCoachSkirt", Vector3(body_w, 1.02, body_len), Vector3(0.0, 1.66, 0.0), mats["wood"])
	_add_box(car, "UpperWindowHeader", Vector3(body_w + 0.06, 0.42, body_len + 0.1), Vector3(0.0, 3.38, 0.0), mats["wood"])
	_add_box(car, "BrassWaistTrim_W", Vector3(0.05, 0.08, body_len), Vector3(-body_w * 0.5 - 0.02, 2.16, 0.0), mats["brass"], Vector3.ZERO, false)
	_add_box(car, "BrassWaistTrim_E", Vector3(0.05, 0.08, body_len), Vector3(body_w * 0.5 + 0.02, 2.16, 0.0), mats["brass"], Vector3.ZERO, false)
	# End bulkheads
	_add_box(car, "EndBulkhead_N", Vector3(body_w, 2.25, 0.22), Vector3(0.0, 2.35, -body_len * 0.5 + 0.11), mats["wood"])
	_add_box(car, "EndBulkhead_S", Vector3(body_w, 2.25, 0.22), Vector3(0.0, 2.35, body_len * 0.5 - 0.11), mats["wood"])

	# Window mullions, arched brass trim headers, and skylight_glass panes (7 windows per side)
	var win_count := 7
	var bay_z := (body_len - 0.8) / float(win_count)
	for side_x: float in [-1.0, 1.0]:
		var wx := side_x * (body_w * 0.5 - 0.08)
		for wi in range(win_count + 1):
			var pz := -body_len * 0.5 + 0.4 + float(wi) * bay_z
			_add_box(car, "WindowPillar_%d_%d" % [int(side_x), wi],
				Vector3(0.18, 1.08, 0.34), Vector3(wx, 2.68, pz), mats["wood"])
			if wi < win_count:
				var wz := pz + bay_z * 0.5
				_add_box(car, "WindowGlass_%d_%d" % [int(side_x), wi],
					Vector3(0.06, 0.96, bay_z - 0.34), Vector3(wx, 2.68, wz), mats["glass"], Vector3.ZERO, false)
				_add_box(car, "WindowArchHeader_%d_%d" % [int(side_x), wi],
					Vector3(0.22, 0.10, bay_z - 0.28), Vector3(wx, 3.16, wz), mats["brass"], Vector3.ZERO, false)

	# Warm interior coach glow lamps visible through windows
	for li in range(3):
		_add_cyl(car, "InteriorGlobe_%d" % li, 0.16, 0.16, 0.22,
			Vector3(0.0, 3.15, -4.0 + float(li) * 4.0), mats["lamp"], Vector3.ZERO, 10, false)

	# 2c. Arched roof & raised clerestory ventilation roof lantern
	_add_box(car, "MainRoofDeck", Vector3(body_w + 0.24, 0.24, body_len + 1.8), Vector3(0.0, 3.68, 0.0), mats["iron"])
	_add_box(car, "ClerestoryBase", Vector3(1.55, 0.42, body_len - 0.4), Vector3(0.0, 3.98, 0.0), mats["wood"])
	_add_box(car, "ClerestoryCap", Vector3(1.78, 0.16, body_len - 0.1), Vector3(0.0, 4.24, 0.0), mats["iron"])
	for vi in range(6):
		var vz := -5.2 + float(vi) * 2.08
		_add_box(car, "ClerestoryVentW_%d" % vi, Vector3(0.05, 0.26, 1.45), Vector3(-0.79, 3.98, vz), mats["glass"], Vector3.ZERO, false)
		_add_box(car, "ClerestoryVentE_%d" % vi, Vector3(0.05, 0.26, 1.45), Vector3(0.79, 3.98, vz), mats["glass"], Vector3.ZERO, false)
		_add_cyl(car, "RoofVentCap_%d" % vi, 0.16, 0.12, 0.24, Vector3(0.0, 4.42, vz), mats["iron"], Vector3.ZERO, 10)

	# Simplified static collider for carriage hull
	var csb := StaticBody3D.new()
	csb.name = "CarriageCollider"
	car.add_child(csb)
	var ccol := CollisionShape3D.new()
	ccol.name = "ColCarriageHull"
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(body_w + 0.1, 4.1, body_len + 1.6)
	ccol.shape = cbox
	ccol.position = Vector3(0.0, 2.25, 0.0)
	csb.add_child(ccol)

# ── 3. Gare d'Orsay Suspended Double-Sided 03:38 Clock & Mechanical Flapboard

func _build_orsay_suspended_clock_and_flapboard(mats: Dictionary) -> void:
	var grp := _make_group("OrsaySuspendedClockAndFlapboard")
	var clock_pos := Vector3(16.0, 13.0, 14.0)
	grp.position = clock_pos

	# 4 heavy wrought-iron suspension tie rods descending from the +19.5m arch crown
	for sx: float in [-3.4, 3.4]:
		for sz: float in [-0.35, 0.35]:
			_add_cyl(grp, "SuspendRod_%d_%d" % [int(sx * 10), int(sz * 10)], 0.06, 0.06, 6.8,
				Vector3(sx, 3.4, sz), mats["iron"], Vector3.ZERO, 10)
	_add_box(grp, "SuspensionCrossBeam", Vector3(7.8, 0.34, 0.92), Vector3(0.0, 2.55, 0.0), mats["iron"])

	# 3a. Iconic 4.4m-diameter double-sided Gare d'Orsay brass clock frozen at 03:38
	var clk := _make_group("OrsayGrandClock_0338", grp)
	_add_cyl(clk, "ClockDrumCasing", 2.18, 2.18, 0.68, Vector3.ZERO, mats["iron"], Vector3(90.0, 0.0, 0.0), 32)
	_add_torus(clk, "BrassBezel_N", 1.98, 2.34, Vector3(0.0, 0.0, -0.34), mats["brass"], Vector3(90.0, 0.0, 0.0))
	_add_torus(clk, "BrassBezel_S", 1.98, 2.34, Vector3(0.0, 0.0, 0.34), mats["brass"], Vector3(90.0, 0.0, 0.0))
	# Ornate brass crown crest atop clock bezel
	_add_box(clk, "ClockCrownPediment", Vector3(1.65, 0.55, 0.56), Vector3(0.0, 2.42, 0.0), mats["brass"])
	_add_cyl(clk, "ClockFinial", 0.08, 0.24, 0.65, Vector3(0.0, 2.95, 0.0), mats["brass"], Vector3.ZERO, 12)

	# Both faces (North face z=-0.36, South face z=+0.36) with 12 brass hour ticks & frozen 03:38 hands
	for z_sign: float in [-1.0, 1.0]:
		var fz := z_sign * 0.36
		var face := _make_group("ClockFace_%s" % ("N" if z_sign < 0.0 else "S"), clk)
		face.position = Vector3(0.0, 0.0, fz)
		_add_cyl(face, "PorcelainDial", 1.98, 1.98, 0.05, Vector3.ZERO, mats["porcelain"], Vector3(90.0, 0.0, 0.0), 32, false)
		for hi in range(12):
			var a := TAU * float(hi) / 12.0
			var is_q := (hi % 3 == 0)
			_add_box(face, "HourTick_%02d" % hi,
				Vector3(0.14 if is_q else 0.08, 0.36 if is_q else 0.24, 0.04),
				Vector3(sin(a) * 1.66, cos(a) * 1.66, z_sign * 0.03),
				mats["brass"], Vector3(0.0, 0.0, -rad_to_deg(a)), false)

		# Hands frozen at 03:38:
		# Hour hand = 109 deg clockwise from 12 o'clock; Minute hand = 228 deg clockwise from 12 o'clock.
		# Facing viewer from +Z (South): clockwise is -Z rotation; from -Z (North): clockwise is +Z rotation.
		var cw_sign := -z_sign
		var h_pivot := _make_group("HourHand_03", face)
		h_pivot.position = Vector3(0.0, 0.0, z_sign * 0.07)
		h_pivot.rotation_degrees = Vector3(0.0, 0.0, cw_sign * 109.0)
		_add_box(h_pivot, "HourBlade", Vector3(0.16, 1.18, 0.04), Vector3(0.0, 0.48, 0.0), mats["iron"], Vector3.ZERO, false)

		var m_pivot := _make_group("MinuteHand_38", face)
		m_pivot.position = Vector3(0.0, 0.0, z_sign * 0.11)
		m_pivot.rotation_degrees = Vector3(0.0, 0.0, cw_sign * 228.0)
		_add_box(m_pivot, "MinuteBlade", Vector3(0.11, 1.68, 0.04), Vector3(0.0, 0.72, 0.0), mats["iron"], Vector3.ZERO, false)

		_add_cyl(face, "CenterHandCap", 0.15, 0.15, 0.12, Vector3(0.0, 0.0, z_sign * 0.12), mats["brass"], Vector3(90.0, 0.0, 0.0), 14, false)

	# 3b. Suspended Mechanical Split-Flap Departure Board directly beneath the clock (local y = -3.8m -> world y = 9.2m)
	var board := _make_group("MechanicalSplitFlapBoard", grp)
	board.position = Vector3(0.0, -3.75, 0.0)
	_add_box(board, "BoardFrame", Vector3(7.6, 2.35, 0.44), Vector3.ZERO, mats["iron"])
	_add_box(board, "BoardBrassTrimTop", Vector3(7.76, 0.12, 0.50), Vector3(0.0, 1.20, 0.0), mats["brass"])
	_add_box(board, "BoardBrassTrimBot", Vector3(7.76, 0.12, 0.50), Vector3(0.0, -1.20, 0.0), mats["brass"])
	# Suspension struts linking clock frame to departure board
	_add_cyl(board, "BoardHanger_W", 0.07, 0.07, 1.85, Vector3(-3.4, 2.0, 0.0), mats["iron"], Vector3.ZERO, 10)
	_add_cyl(board, "BoardHanger_E", 0.07, 0.07, 1.85, Vector3(3.4, 2.0, 0.0), mats["iron"], Vector3.ZERO, 10)

	# 4 rows x 6 split-flap cells on both N & S sides + 3 bridge/water status lamps on East end
	for row in range(4):
		var ry := 0.72 - float(row) * 0.48
		for col_i in range(6):
			var rx := -2.85 + float(col_i) * 1.02
			var flap_w := 0.86
			for z_sign: float in [-1.0, 1.0]:
				_add_box(board, "Flap_%d_%d_%d" % [row, col_i, int(z_sign)],
					Vector3(flap_w, 0.34, 0.04), Vector3(rx, ry, z_sign * 0.24),
					mats["porcelain"] if ((row + col_i) % 3 == 0) else mats["basalt"], Vector3.ZERO, false)
	for li in range(3):
		var ly := 0.55 - float(li) * 0.55
		_add_cyl(board, "StatusLamp_%d" % li, 0.14, 0.14, 0.52,
			Vector3(3.32, ly, 0.0), mats["lamp"], Vector3(90.0, 0.0, 0.0), 12, false)

# ── 4. Platform Brass Switch Lever Bank & Pneumatic Whistle Pipe (-> F06) ────

func _build_brass_switch_levers_and_whistle_pipe(mats: Dictionary) -> void:
	# 4a. 6-lever interlocking brass signal/switch frame on West platform edge (x=5.6, y=platform_y, z=18.0)
	var bank := _make_group("BrassSwitchLeverBank")
	bank.position = Vector3(5.6, platform_y, 18.0)
	_add_box(bank, "InterlockBaseBox", Vector3(0.92, 0.65, 3.4), Vector3(0.0, 0.325, 0.0), mats["iron"])
	_add_box(bank, "QuadrantSlotDeck", Vector3(0.76, 0.12, 3.25), Vector3(0.0, 0.70, 0.0), mats["brass"])
	for li in range(6):
		var lz := -1.25 + float(li) * 0.50
		var tilt := -22.0 if (li % 2 == 0) else 20.0
		var piv := _make_group("SwitchLever_%d" % li, bank)
		piv.position = Vector3(0.0, 0.65, lz)
		piv.rotation_degrees = Vector3(0.0, 0.0, tilt)
		_add_cyl(piv, "LeverShaft", 0.032, 0.038, 1.35, Vector3(0.0, 0.68, 0.0), mats["brass"], Vector3.ZERO, 10)
		_add_cyl(piv, "LeverHandle", 0.048, 0.042, 0.28, Vector3(0.0, 1.38, 0.0), mats["iron"], Vector3.ZERO, 10)
		_add_box(piv, "CatchLatch", Vector3(0.08, 0.22, 0.04), Vector3(0.06, 1.24, 0.0), mats["brass"], Vector3.ZERO, false)

	# 4b. Column-mounted Pneumatic Whistle Pipe running to F06 (East platform pier x=25.8, z=12.0)
	var pipe := _make_group("PneumaticWhistlePipeToF06")
	pipe.position = Vector3(25.8, trench_floor_y, 12.0)
	_add_cyl(pipe, "MainBrassWhistleRiser", 0.12, 0.12, 13.8, Vector3(0.0, 6.9, 0.0), mats["brass"], Vector3.ZERO, 16)
	for fi in range(5):
		var fy := 1.5 + float(fi) * 2.8
		_add_cyl(pipe, "PipeCollar_%d" % fi, 0.19, 0.19, 0.10, Vector3(0.0, fy, 0.0), mats["iron"], Vector3.ZERO, 12)
	# Mid-height pneumatic surge drum & pull-valve lever at platform level
	_add_cyl(pipe, "SurgeDrum", 0.34, 0.34, 1.25, Vector3(0.45, platform_y + 1.4, 0.0), mats["iron"], Vector3.ZERO, 16)
	_add_cyl(pipe, "SurgeBridgePipe", 0.08, 0.08, 0.55, Vector3(0.22, platform_y + 1.4, 0.0), mats["brass"], Vector3(0.0, 0.0, 90.0), 10)
	# Tri-chime brass steam/pneumatic whistle bells at top (y = 13.8m)
	for wi in range(3):
		var a := TAU * float(wi) / 3.0
		var wh := 0.85 + float(wi) * 0.24
		_add_cyl(pipe, "WhistleBell_%d" % wi, 0.13, 0.11, wh,
			Vector3(cos(a) * 0.16, 13.8 + wh * 0.5, sin(a) * 0.16), mats["brass"], Vector3.ZERO, 14)
	_add_cyl(pipe, "WhistleManifoldBase", 0.26, 0.20, 0.24, Vector3(0.0, 13.75, 0.0), mats["brass"], Vector3.ZERO, 16)
