@tool
class_name F01DomeAndPierComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F01 · 叶凯士整层液压升降大厅（S10-07）v3 精修复合件：
## 1) 完整封闭的 16 瓣铆接铁皮半球穹顶（15 瓣分段倾斜铁皮壳板封闭 + 正北观测狭缝 + 双叶弧形滑移铁百叶门 +
##    16 根工字钢弧形主肋 + 3 道纬向钢檩环 + 底部滚轮环梁与 16 组滚轮车架 + >=120 枚 MultiMesh 铆钉）
## 2) 中央 4.0×4.0m 望远镜隔震石墩（三阶切石底座 + 粗面石箍腰线 + 花岗岩冠檐 + S-03 贴壁铸铁爬梯 + 碰撞体）
## 3) 墩顶真实 1900 德式赤道仪与 10m 叶凯士折射望远镜（铸铁立柱架 + 倾斜极轴 + 赤纬配重锤 + 10m 分段锥形镜筒指向天窗缝 + 黄铜物镜箍/目镜座 + 侧挂寻星镜）

const F01Mat := preload("res://levels/liminal_64/batch_01/f01/F01Materials.gd")

@export_group("Dome Geometry")
@export var dome_center: Vector3 = Vector3(14.0, 12.0, 14.0):
	set(v):
		dome_center = v
		shape_changed()
@export_range(6.0, 24.0, 0.1) var dome_radius: float = 13.2:
	set(v):
		dome_radius = maxf(6.0, v)
		shape_changed()
@export_range(3.0, 16.0, 0.1) var dome_height: float = 8.5:
	set(v):
		dome_height = maxf(3.0, v)
		shape_changed()
@export_range(0.0, 1.0, 0.05) var oculus_open_ratio: float = 0.35:
	set(v):
		oculus_open_ratio = clampf(v, 0.0, 1.0)
		mesh_changed()
@export_range(8, 32, 2) var rib_count: int = 16:
	set(v):
		rib_count = maxi(8, v)
		mesh_changed()
@export_range(120, 320, 8) var rivet_count: int = 160:
	set(v):
		rivet_count = maxi(120, v)
		mesh_changed()

@export_group("Central Isolation Pier & Telescope")
@export var pier_base_pos: Vector3 = Vector3(14.0, -4.0, 14.0):
	set(v):
		pier_base_pos = v
		shape_changed()
@export_range(2.4, 6.0, 0.1) var pier_width: float = 4.0:
	set(v):
		pier_width = maxf(2.4, v)
		shape_changed()
@export_range(6.0, 20.0, 0.5) var pier_top_y: float = 10.5:
	set(v):
		pier_top_y = maxf(6.0, v)
		shape_changed()
@export_range(10.0, 70.0, 1.0) var telescope_declination_deg: float = 36.0:
	set(v):
		telescope_declination_deg = clampf(v, 10.0, 70.0)
		mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [dome_center, dome_radius, dome_height, pier_base_pos, pier_width, pier_top_y]

func plan_outline() -> PackedVector2Array:
	var r := dome_radius
	var c := dome_center
	return PackedVector2Array([
		to_plan(Vector3(c.x - r, 0.0, c.z - r)),
		to_plan(Vector3(c.x + r, 0.0, c.z - r)),
		to_plan(Vector3(c.x + r, 0.0, c.z + r)),
		to_plan(Vector3(c.x - r, 0.0, c.z + r)),
	])

func _mat_dome_iron() -> StandardMaterial3D:
	return F01Mat.dome_iron()

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"dome_iron": _mat_dome_iron(),
		"cast_iron": F01Mat.cast_iron(),
		"steel_deck": F01Mat.steel_deck(),
		"dark_brick": F01Mat.dark_brick(),
		"granite": F01Mat.granite_coping(),
		"brass": F01Mat.polished_brass(),
		"porcelain": F01Mat.porcelain_plaque(),
		"oil": F01Mat.oil_stain(),
		"lens": F01Mat.sump_water(),
	}

	_build_enclosed_riveted_dome(mats)
	_build_isolation_pier_and_telescope(mats)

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

func _dome_point(theta: float, phi: float, r_offset: float = 0.0) -> Vector3:
	var r := (dome_radius + r_offset) * cos(phi)
	var y := (dome_height + r_offset * 0.65) * sin(phi)
	return Vector3(cos(theta) * r, y, sin(theta) * r)

func _place_oriented_plate(parent: Node3D, node_name: String, p_bot: Vector3, p_top: Vector3, width: float, thickness: float, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var mid := (p_bot + p_top) * 0.5
	var up_dir := (p_top - p_bot).normalized()
	var radial_out := Vector3(mid.x, 0.0, mid.z)
	if radial_out.length_squared() < 0.0001:
		radial_out = Vector3(0.0, 0.0, -1.0)
	else:
		radial_out = radial_out.normalized()
	var tangent := up_dir.cross(radial_out).normalized()
	var normal := tangent.cross(up_dir).normalized()

	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = Vector3(width, p_bot.distance_to(p_top) + 0.08, thickness)
	mi.mesh = bm
	mi.material_override = mat
	mi.transform = Transform3D(Basis(tangent, up_dir, normal), mid)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

# ── 1. Enclosed 16-Gore Riveted Iron Hemisphere Dome ─────────────────────────

func _build_enclosed_riveted_dome(mats: Dictionary) -> void:
	var dome_root := _make_group("RivetedIronDome")
	dome_root.position = dome_center

	var sectors := maxi(16, rib_count)
	var sector_ang := TAU / float(sectors)
	# Sector 0 is centered on due North (-Z, theta = -PI/2) and left open as the observing slit
	var north_theta := -PI * 0.5
	var lat_bands := 6
	var max_phi := deg_to_rad(84.0)

	# 1a. 15 completely enclosed riveted iron dome gores (segmented inclined plates)
	var shell_grp := _make_group("DomeShellPlates", dome_root)
	for s in range(1, sectors):
		var theta_mid := north_theta + float(s) * sector_ang
		for b in range(lat_bands):
			var phi0 := max_phi * float(b) / float(lat_bands)
			var phi1 := max_phi * float(b + 1) / float(lat_bands)
			var p0 := _dome_point(theta_mid, phi0, 0.04)
			var p1 := _dome_point(theta_mid, phi1, 0.04)
			var r_mid := dome_radius * cos((phi0 + phi1) * 0.5)
			var chord_w := 2.0 * r_mid * tan(sector_ang * 0.5) * 1.12 + 0.16
			_place_oriented_plate(shell_grp, "ShellGore_%02d_Band_%d" % [s, b], p0, p1, chord_w, 0.14, mats["dome_iron"])

	# Zenith crown cap ring & closed non-slit apex cap
	var crown_r := dome_radius * cos(max_phi)
	var crown_y := dome_height * sin(max_phi)
	_add_cyl(dome_root, "ZenithCompressionRing", crown_r + 0.25, crown_r + 0.35, 0.42,
		Vector3(0.0, crown_y - 0.12, 0.0), mats["cast_iron"], Vector3.ZERO, 24)
	_add_box(dome_root, "ZenithCap_SouthCover", Vector3(crown_r * 2.1, 0.18, crown_r * 1.15),
		Vector3(0.0, dome_height - 0.05, crown_r * 0.45), mats["dome_iron"])

	# 1b. North Observing Slit Guide Rails + Twin Sliding Curved Iron Shutters
	var slit_grp := _make_group("ObservingSlitShutters", dome_root)
	var slit_half := sector_ang * 0.5
	for side_idx in range(2):
		var sign_x := -1.0 if side_idx == 0 else 1.0
		var rail_theta := north_theta + sign_x * slit_half
		for b in range(lat_bands):
			var phi0 := max_phi * float(b) / float(lat_bands)
			var phi1 := max_phi * float(b + 1) / float(lat_bands)
			var p0 := _dome_point(rail_theta, phi0, 0.12)
			var p1 := _dome_point(rail_theta, phi1, 0.12)
			_place_oriented_plate(slit_grp, "SlitRail_%d_%d" % [side_idx, b], p0, p1, 0.28, 0.34, mats["cast_iron"])

		# Twin curved sliding shutter leaves: slide left/right outward with oculus_open_ratio
		var leaf_root := _make_group("ShutterLeaf_%s" % ("W" if side_idx == 0 else "E"), slit_grp)
		var base_offset_ang := sign_x * (slit_half * 0.5)
		var slide_ang := sign_x * (oculus_open_ratio * sector_ang * 0.62)
		var leaf_theta := north_theta + base_offset_ang + slide_ang
		for b in range(lat_bands):
			var phi0 := max_phi * float(b) / float(lat_bands)
			var phi1 := max_phi * float(b + 1) / float(lat_bands)
			var p0 := _dome_point(leaf_theta, phi0, 0.24)
			var p1 := _dome_point(leaf_theta, phi1, 0.24)
			var r_mid := (dome_radius + 0.24) * cos((phi0 + phi1) * 0.5)
			var leaf_w := r_mid * slit_half * 1.12 + 0.14
			_place_oriented_plate(leaf_root, "LeafPlate_%d" % b, p0, p1, leaf_w, 0.16, mats["dome_iron"])
			# Horizontal louver stiffening rib on each shutter segment
			var mid_p := (p0 + p1) * 0.5
			var yaw := rad_to_deg(atan2(-mid_p.x, -mid_p.z))
			_add_box(leaf_root, "LeafRib_%d" % b, Vector3(leaf_w * 0.96, 0.12, 0.24),
				mid_p, mats["cast_iron"], Vector3(0.0, yaw, 0.0))

	# 1c. 16 Heavy Internal I-Beam Curved Main Ribs
	var rib_grp := _make_group("InternalIBeamRibs", dome_root)
	var rib_segs := 8
	for r_idx in range(sectors):
		var theta := north_theta - slit_half + float(r_idx) * sector_ang
		for b in range(rib_segs):
			var phi0 := max_phi * float(b) / float(rib_segs)
			var phi1 := max_phi * float(b + 1) / float(rib_segs)
			# I-beam web + inner flange + outer flange
			_place_oriented_plate(rib_grp, "Rib_%02d_Web_%d" % [r_idx, b],
				_dome_point(theta, phi0, -0.26), _dome_point(theta, phi1, -0.26), 0.16, 0.44, mats["cast_iron"])
			_place_oriented_plate(rib_grp, "Rib_%02d_InFlange_%d" % [r_idx, b],
				_dome_point(theta, phi0, -0.46), _dome_point(theta, phi1, -0.46), 0.40, 0.10, mats["cast_iron"])
			_place_oriented_plate(rib_grp, "Rib_%02d_OutFlange_%d" % [r_idx, b],
				_dome_point(theta, phi0, -0.06), _dome_point(theta, phi1, -0.06), 0.38, 0.10, mats["steel_deck"])

	# 1d. 3 Horizontal Latitudinal Steel Purlin Rings (spanning the 15 closed sectors)
	var purlin_grp := _make_group("LatitudinalPurlinRings", dome_root)
	var purlin_phis: Array[float] = [deg_to_rad(24.0), deg_to_rad(50.0), deg_to_rad(72.0)]
	for p_i in range(purlin_phis.size()):
		var phi := purlin_phis[p_i]
		var r_p := (dome_radius - 0.30) * cos(phi)
		var y_p := (dome_height - 0.18) * sin(phi)
		var chord := 2.0 * r_p * tan(sector_ang * 0.5) + 0.14
		for s in range(1, sectors):
			var theta_mid := north_theta + float(s) * sector_ang
			var pos := Vector3(cos(theta_mid) * r_p, y_p, sin(theta_mid) * r_p)
			var yaw := rad_to_deg(atan2(-pos.x, -pos.z))
			_add_box(purlin_grp, "Purlin_L%d_S%02d" % [p_i, s], Vector3(chord, 0.24, 0.28),
				pos, mats["cast_iron"], Vector3(0.0, yaw, 0.0))

	# 1e. Bottom Cast-Iron Roller Ring Beam + 16 Roller Bogie Carriages
	var ring_grp := _make_group("RollerRingBeam", dome_root)
	var ring_chord := 2.0 * dome_radius * tan(sector_ang * 0.5) + 0.18
	for s in range(sectors):
		var theta_mid := north_theta + float(s) * sector_ang
		var pos := Vector3(cos(theta_mid) * dome_radius, 0.0, sin(theta_mid) * dome_radius)
		var yaw := rad_to_deg(atan2(-pos.x, -pos.z))
		# Main ring box girder & lower running rail
		_add_box(ring_grp, "RingBeam_%02d" % s, Vector3(ring_chord, 0.72, 0.88),
			pos + Vector3(0.0, 0.18, 0.0), mats["cast_iron"], Vector3(0.0, yaw, 0.0))
		_add_box(ring_grp, "RunningRail_%02d" % s, Vector3(ring_chord, 0.14, 0.36),
			pos + Vector3(0.0, -0.52, 0.0), mats["steel_deck"], Vector3(0.0, yaw, 0.0))

		# Roller bogie carriage (side cheeks + steel wheel + brass axle cap)
		var bogie := _make_group("RollerBogie_%02d" % s, ring_grp)
		bogie.position = pos + Vector3(0.0, -0.28, 0.0)
		bogie.rotation_degrees = Vector3(0.0, yaw, 0.0)
		_add_box(bogie, "CheekIn", Vector3(0.76, 0.34, 0.10), Vector3(0.0, 0.0, 0.24), mats["cast_iron"])
		_add_box(bogie, "CheekOut", Vector3(0.76, 0.34, 0.10), Vector3(0.0, 0.0, -0.24), mats["cast_iron"])
		_add_cyl(bogie, "SteelRoller", 0.20, 0.20, 0.34, Vector3.ZERO, mats["steel_deck"], Vector3(90.0, 0.0, 0.0), 14)
		_add_cyl(bogie, "BrassAxleCap", 0.07, 0.07, 0.62, Vector3.ZERO, mats["brass"], Vector3(90.0, 0.0, 0.0), 10, false)

	# 1f. MultiMeshInstance3D Rivets (>= 120 rivets along ring beam & main ribs)
	_build_dome_rivets_multimesh(dome_root, sectors, sector_ang, north_theta, max_phi, mats["steel_deck"])

func _build_dome_rivets_multimesh(dome_root: Node3D, sectors: int, sector_ang: float, north_theta: float, max_phi: float, mat: Material) -> void:
	var transforms: Array[Transform3D] = []
	# 64 rivets along the cast-iron roller ring beam (inner & outer faces)
	for i in range(64):
		var a := TAU * float(i) / 64.0
		var p_in := Vector3(cos(a) * (dome_radius - 0.45), 0.18, sin(a) * (dome_radius - 0.45))
		transforms.append(Transform3D(Basis.IDENTITY, p_in))

	# 96+ rivets distributed up the 16 curved ribs (6 tiers per rib = 96 -> total 160)
	var tiers := maxi(6, int(ceil(float(maxi(120, rivet_count) - 64) / float(sectors))))
	for r_idx in range(sectors):
		var theta := north_theta - sector_ang * 0.5 + float(r_idx) * sector_ang
		for t in range(tiers):
			var phi := max_phi * float(t + 1) / float(tiers + 1)
			var p := _dome_point(theta, phi, -0.49)
			transforms.append(Transform3D(Basis.IDENTITY, p))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sph := SphereMesh.new()
	sph.radius = 0.055
	sph.height = 0.11
	sph.radial_segments = 8
	sph.rings = 4
	mm.mesh = sph
	mm.instance_count = transforms.size()
	for idx in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "DomeRivetsMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome_root.add_child(mmi)

# ── 2. Central 4.0×4.0m Isolation Pier + 1900 Yerkes 10m Refractor ───────────

func _build_isolation_pier_and_telescope(mats: Dictionary) -> void:
	var pier_root := _make_group("CentralIsolationPier")
	pier_root.position = pier_base_pos

	var base_y := pier_base_pos.y
	var total_h := pier_top_y - base_y
	var w := pier_width

	# 2a. Three-tier stepped cut-stone plinth base (y = -4.0 .. -1.6 -> local 0.0 .. 2.4)
	_add_box(pier_root, "PlinthStep_1", Vector3(w + 1.2, 0.80, w + 1.2), Vector3(0.0, 0.40, 0.0), mats["granite"])
	_add_box(pier_root, "PlinthStep_2", Vector3(w + 0.7, 0.80, w + 0.7), Vector3(0.0, 1.20, 0.0), mats["dark_brick"])
	_add_box(pier_root, "PlinthStep_3", Vector3(w + 0.3, 0.80, w + 0.3), Vector3(0.0, 2.00, 0.0), mats["granite"])

	# 2b. Main 4.0×4.0m masonry shaft + rusticated corner quoins
	var shaft_bot := 2.40
	var shaft_top := total_h - 0.70
	var shaft_h := maxf(2.0, shaft_top - shaft_bot)
	_add_box(pier_root, "PierShaftCore", Vector3(w, shaft_h, w),
		Vector3(0.0, shaft_bot + shaft_h * 0.5, 0.0), mats["dark_brick"])

	# Corner vertical granite quoin pilasters
	var q_off := w * 0.5 - 0.14
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_box(pier_root, "CornerQuoin_%d_%d" % [int(sx), int(sz)],
				Vector3(0.36, shaft_h, 0.36),
				Vector3(sx * q_off, shaft_bot + shaft_h * 0.5, sz * q_off), mats["granite"])

	# Rusticated stone stringcourse waist bands + cast-iron tension collars (at E0, E1, E2)
	for band_world_y: float in [0.0, 4.0, 8.0]:
		var ly: float = band_world_y - base_y
		if ly > shaft_bot + 0.3 and ly < shaft_top - 0.3:
			_add_box(pier_root, "StoneWaistBand_%d" % int(band_world_y),
				Vector3(w + 0.28, 0.34, w + 0.28), Vector3(0.0, ly, 0.0), mats["granite"])
			_add_box(pier_root, "IronTensionCollar_%d" % int(band_world_y),
				Vector3(w + 0.34, 0.10, w + 0.34), Vector3(0.0, ly - 0.22, 0.0), mats["cast_iron"])

	# 2c. Stepped granite capital cornice (local shaft_top .. total_h)
	_add_box(pier_root, "GraniteCornice_Low", Vector3(w + 0.44, 0.35, w + 0.44),
		Vector3(0.0, shaft_top + 0.175, 0.0), mats["granite"])
	_add_box(pier_root, "GraniteCornice_Top", Vector3(w + 0.76, 0.35, w + 0.76),
		Vector3(0.0, shaft_top + 0.525, 0.0), mats["granite"])

	# 2d. Wall-mounted cast-iron climbing ladder (S-03 fixed-point anchor on East face)
	var lad_grp := _make_group("FixedPointCastIronLadder", pier_root)
	var lad_x := w * 0.5 + 0.16
	var lad_h := total_h - 0.4
	_add_cyl(lad_grp, "RailN", 0.032, 0.032, lad_h, Vector3(lad_x, lad_h * 0.5 + 0.2, -0.26), mats["cast_iron"], Vector3.ZERO, 10)
	_add_cyl(lad_grp, "RailS", 0.032, 0.032, lad_h, Vector3(lad_x, lad_h * 0.5 + 0.2, 0.26), mats["cast_iron"], Vector3.ZERO, 10)
	var rung_count := int(lad_h / 0.38)
	for i in range(rung_count):
		var ry := 0.45 + float(i) * 0.38
		_add_cyl(lad_grp, "Rung_%02d" % i, 0.02, 0.02, 0.52,
			Vector3(lad_x, ry, 0.0), mats["steel_deck"], Vector3(90.0, 0.0, 0.0), 8, false)
		if i % 5 == 0:
			_add_box(lad_grp, "Bracket_%02d" % i, Vector3(0.22, 0.06, 0.58),
				Vector3(w * 0.5 + 0.05, ry, 0.0), mats["cast_iron"], Vector3.ZERO, false)

	# 2e. Pier StaticBody3D collider (shaft + stepped plinth)
	var sb := StaticBody3D.new()
	sb.name = "PierCollider"
	pier_root.add_child(sb)
	var col_shaft := CollisionShape3D.new()
	col_shaft.name = "ColShaft"
	var box_shaft := BoxShape3D.new()
	box_shaft.size = Vector3(w, total_h, w)
	col_shaft.shape = box_shaft
	col_shaft.position = Vector3(0.0, total_h * 0.5, 0.0)
	sb.add_child(col_shaft)

	var col_plinth := CollisionShape3D.new()
	col_plinth.name = "ColPlinth"
	var box_plinth := BoxShape3D.new()
	box_plinth.size = Vector3(w + 1.2, 1.6, w + 1.2)
	col_plinth.shape = box_plinth
	col_plinth.position = Vector3(0.0, 0.8, 0.0)
	sb.add_child(col_plinth)

	# 2f. 1900 German Equatorial Mount & 10m Yerkes Refractor Telescope on Pier Top
	_build_yerkes_equatorial_telescope(pier_root, total_h, mats)

func _build_yerkes_equatorial_telescope(pier_root: Node3D, mount_base_y: float, mats: Dictionary) -> void:
	var mount_root := _make_group("YerkesEquatorialMount", pier_root)
	mount_root.position = Vector3(0.0, mount_base_y, 0.0)

	# Heavy cast-iron pedestal column (2.6m tall) with riveted baseplate & clock-drive housing
	_add_box(mount_root, "CastIronBaseplate", Vector3(3.2, 0.24, 3.2), Vector3(0.0, 0.12, 0.0), mats["cast_iron"])
	_add_box(mount_root, "PedestalLower", Vector3(2.1, 1.20, 2.3), Vector3(0.0, 0.84, 0.0), mats["cast_iron"])
	_add_box(mount_root, "PedestalUpper", Vector3(1.65, 1.15, 1.85), Vector3(0.0, 1.98, 0.0), mats["cast_iron"])
	# Clockwork drive regulator box & brass inspection plaque on pedestal front
	_add_box(mount_root, "ClockDriveCabinet", Vector3(0.95, 0.90, 0.42), Vector3(0.0, 1.15, 1.24), mats["steel_deck"])
	_add_box(mount_root, "DrivePorcelainPlaque", Vector3(0.46, 0.24, 0.04), Vector3(0.0, 1.38, 1.46), mats["porcelain"], Vector3.ZERO, false)
	_add_cyl(mount_root, "BrassGovernorWheel", 0.24, 0.24, 0.08, Vector3(0.0, 0.95, 1.48), mats["brass"], Vector3(90.0, 0.0, 0.0), 16)

	# Equatorial head cradle at y = 2.85m
	var head := _make_group("EquatorialHead", mount_root)
	head.position = Vector3(0.0, 2.85, 0.0)

	# Tilted Polar Axis (42 deg latitude inclination pointing due North -Z)
	var polar := _make_group("PolarAxisAssembly", head)
	polar.rotation_degrees = Vector3(42.0, 0.0, 0.0)
	_add_cyl(polar, "PolarHousing", 0.46, 0.52, 2.40, Vector3(0.0, 0.0, 0.0), mats["cast_iron"], Vector3(90.0, 0.0, 0.0), 20)
	_add_cyl(polar, "PolarShaft", 0.22, 0.22, 2.95, Vector3(0.0, 0.0, 0.0), mats["steel_deck"], Vector3(90.0, 0.0, 0.0), 16)
	# Brass right-ascension setting circle & worm gear ring
	_add_cyl(polar, "RABrassCircle", 0.78, 0.78, 0.14, Vector3(0.0, 0.0, 0.85), mats["brass"], Vector3(90.0, 0.0, 0.0), 24)
	_add_cyl(polar, "RAWormGear", 0.66, 0.66, 0.12, Vector3(0.0, 0.0, -0.78), mats["brass"], Vector3(90.0, 0.0, 0.0), 24)

	# Declination Axis cross-arm & heavy cast-iron counterweights
	var dec_arm := _make_group("DeclinationAxisAssembly", polar)
	dec_arm.position = Vector3(0.0, 0.0, -1.05)
	_add_cyl(dec_arm, "DecHousing", 0.34, 0.38, 2.20, Vector3(0.0, 0.0, 0.0), mats["cast_iron"], Vector3(0.0, 0.0, 90.0), 18)
	_add_cyl(dec_arm, "CounterweightRod", 0.12, 0.12, 3.60, Vector3(-0.75, 0.0, 0.0), mats["steel_deck"], Vector3(0.0, 0.0, 90.0), 14)
	# 3 stacked cast-iron declination counterweights on the West side (-X)
	for cw_i in range(3):
		var cw_x := -1.45 - float(cw_i) * 0.38
		_add_cyl(dec_arm, "Counterweight_%d" % cw_i, 0.52, 0.52, 0.28,
			Vector3(cw_x, 0.0, 0.0), mats["cast_iron"], Vector3(0.0, 0.0, 90.0), 20)
	_add_cyl(dec_arm, "CounterweightBrassNut", 0.20, 0.20, 0.18,
		Vector3(-2.48, 0.0, 0.0), mats["brass"], Vector3(0.0, 0.0, 90.0), 12)
	# Brass declination setting circle
	_add_cyl(dec_arm, "DecBrassCircle", 0.62, 0.62, 0.10, Vector3(0.75, 0.0, 0.0), mats["brass"], Vector3(0.0, 0.0, 90.0), 24)

	# 10m Segmented Tapered Riveted Steel Refractor Tube aimed at the North Observing Slit (-Z, pitched up)
	var tube := _make_group("RefractorTube10m", head)
	tube.position = Vector3(1.15, 0.85, -0.35)
	# Pitch nose (-Z) upward by telescope_declination_deg toward the North dome slit
	tube.rotation_degrees = Vector3(telescope_declination_deg, 0.0, 0.0)

	# Center cradle saddle & heavy mounting rings (z = -1.1 .. +1.1, len 2.2m)
	_add_cyl(tube, "TubeCenterCradle", 0.58, 0.58, 2.20, Vector3(0.0, 0.0, 0.0), mats["cast_iron"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "CradleRing_F", 0.66, 0.66, 0.18, Vector3(0.0, 0.0, -0.95), mats["brass"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "CradleRing_B", 0.66, 0.66, 0.18, Vector3(0.0, 0.0, 0.95), mats["brass"], Vector3(90.0, 0.0, 0.0), 22)

	# Forward tapered riveted steel sections toward Objective (-Z: z = -1.1 .. -5.9, len 4.8m)
	_add_cyl(tube, "TubeFwd_1", 0.51, 0.56, 1.65, Vector3(0.0, 0.0, -1.90), mats["steel_deck"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "TubeFlange_F1", 0.56, 0.56, 0.10, Vector3(0.0, 0.0, -2.72), mats["cast_iron"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "TubeFwd_2", 0.47, 0.51, 1.65, Vector3(0.0, 0.0, -3.55), mats["dome_iron"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "TubeFlange_F2", 0.52, 0.52, 0.10, Vector3(0.0, 0.0, -4.37), mats["cast_iron"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "TubeFwd_3", 0.44, 0.47, 1.55, Vector3(0.0, 0.0, -5.15), mats["steel_deck"], Vector3(90.0, 0.0, 0.0), 22)

	# Brass Objective Cell Collar, Glass Lens & Dew Shield (z = -5.9 .. -6.7)
	_add_cyl(tube, "BrassObjectiveCell", 0.50, 0.50, 0.44, Vector3(0.0, 0.0, -6.05), mats["brass"], Vector3(90.0, 0.0, 0.0), 24)
	_add_cyl(tube, "ObjectiveLensGlass", 0.43, 0.43, 0.06, Vector3(0.0, 0.0, -6.26), mats["lens"], Vector3(90.0, 0.0, 0.0), 24, false)
	_add_cyl(tube, "DewShieldHood", 0.47, 0.48, 0.55, Vector3(0.0, 0.0, -6.50), mats["cast_iron"], Vector3(90.0, 0.0, 0.0), 24)

	# Rear tapered steel sections toward Eyepiece (+Z: z = +1.1 .. +3.3, len 2.2m -> total ~10.0m)
	_add_cyl(tube, "TubeRear_1", 0.55, 0.46, 1.45, Vector3(0.0, 0.0, 1.80), mats["dome_iron"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "TubeFlange_R1", 0.50, 0.50, 0.10, Vector3(0.0, 0.0, 2.52), mats["cast_iron"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "TubeRear_2", 0.45, 0.34, 0.90, Vector3(0.0, 0.0, 2.95), mats["steel_deck"], Vector3(90.0, 0.0, 0.0), 20)

	# Brass Eyepiece Focuser, Slow-Motion Wheels & Micrometer
	_add_cyl(tube, "BrassFocuserCollar", 0.36, 0.28, 0.42, Vector3(0.0, 0.0, 3.55), mats["brass"], Vector3(90.0, 0.0, 0.0), 20)
	_add_cyl(tube, "EyepieceDrawtube", 0.14, 0.14, 0.55, Vector3(0.0, 0.0, 3.92), mats["brass"], Vector3(90.0, 0.0, 0.0), 16)
	_add_cyl(tube, "FocusWheelL", 0.16, 0.16, 0.04, Vector3(-0.32, 0.0, 3.62), mats["brass"], Vector3(0.0, 0.0, 90.0), 16)
	_add_cyl(tube, "FocusWheelR", 0.16, 0.16, 0.04, Vector3(0.32, 0.0, 3.62), mats["brass"], Vector3(0.0, 0.0, 90.0), 16)

	# Side-mounted Brass Finder Scope (2.6m long, parallel on upper-right side)
	var finder_pos := Vector3(0.56, 0.52, 0.85)
	_add_cyl(tube, "FinderScopeTube", 0.085, 0.095, 2.60, finder_pos, mats["brass"], Vector3(90.0, 0.0, 0.0), 14)
	_add_cyl(tube, "FinderObjectiveHood", 0.11, 0.11, 0.26, finder_pos + Vector3(0.0, 0.0, -1.32), mats["cast_iron"], Vector3(90.0, 0.0, 0.0), 14)
	_add_cyl(tube, "FinderEyepiece", 0.06, 0.06, 0.28, finder_pos + Vector3(0.0, 0.0, 1.38), mats["brass"], Vector3(90.0, 0.0, 0.0), 12)
	_add_box(tube, "FinderBracket_F", Vector3(0.28, 0.28, 0.10), Vector3(0.42, 0.38, -0.10), mats["cast_iron"])
	_add_box(tube, "FinderBracket_B", Vector3(0.28, 0.28, 0.10), Vector3(0.42, 0.38, 1.75), mats["cast_iron"])
