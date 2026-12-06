extends RefCounted
class_name CitadelV2CurveKit
## Citadel V2 Curved & Diagonal Traversal Geometry Kit (1900 Belle Epoque / Gothic Industrial).
## Exclusively uses AcademyFurnitureCatalog.material(...) presets for cohesive 1900s architecture,
## with solid Layer-1 StaticBody3D collision on every walkable or blocking structural element.

const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")

const RAILING_HEIGHT: float = 1.02
const PARAPET_HEIGHT: float = 0.95
const DECK_THICKNESS: float = 0.30

static var _glow_mat_cache: Dictionary = {}


# ---------------------------------------------------------------------------
# Material & Math Helpers
# ---------------------------------------------------------------------------

static func _mat(preset: String) -> StandardMaterial3D:
	return FurnitureCatalog.material(preset)


static func _mat_glow(key: String, color: Color, energy: float) -> StandardMaterial3D:
	if _glow_mat_cache.has(key):
		return _glow_mat_cache[key] as StandardMaterial3D
	var base_mat: StandardMaterial3D = _mat("beeswax_candle").duplicate() as StandardMaterial3D
	base_mat.albedo_color = color
	base_mat.roughness = 0.22
	base_mat.metallic = 0.0
	base_mat.emission_enabled = true
	base_mat.emission = color
	base_mat.emission_energy_multiplier = energy
	_glow_mat_cache[key] = base_mat
	return base_mat


static func _basis_from_z(forward: Vector3, up_hint: Vector3 = Vector3.UP) -> Basis:
	var z_ax: Vector3 = forward.normalized()
	if z_ax.length_squared() < 0.0001:
		return Basis.IDENTITY
	var ref_up: Vector3 = up_hint.normalized()
	if absf(z_ax.dot(ref_up)) > 0.985:
		ref_up = Vector3.FORWARD if absf(z_ax.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x_ax: Vector3 = ref_up.cross(z_ax).normalized()
	var y_ax: Vector3 = z_ax.cross(x_ax).normalized()
	return Basis(x_ax, y_ax, z_ax)


static func _basis_from_y(up_dir: Vector3) -> Basis:
	var y_ax: Vector3 = up_dir.normalized()
	if y_ax.length_squared() < 0.0001:
		return Basis.IDENTITY
	var ref_x: Vector3 = Vector3.RIGHT if absf(y_ax.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var z_ax: Vector3 = ref_x.cross(y_ax).normalized()
	var x_ax: Vector3 = y_ax.cross(z_ax).normalized()
	return Basis(x_ax, y_ax, z_ax)


static func _quad_bezier(p0: Vector3, ctrl: Vector3, p1: Vector3, t: float) -> Vector3:
	var u: float = 1.0 - t
	return (u * u) * p0 + (2.0 * u * t) * ctrl + (t * t) * p1


# ---------------------------------------------------------------------------
# Primitive Mesh, Collider & Fixture Helpers
# ---------------------------------------------------------------------------

static func _add_box_xform(
	parent: Node3D,
	size: Vector3,
	xform: Transform3D,
	mat: Material,
	node_name: String = "Box"
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xform
	parent.add_child(mi)
	return mi


static func _add_cyl_xform(
	parent: Node3D,
	top_r: float,
	bot_r: float,
	height: float,
	xform: Transform3D,
	mat: Material,
	node_name: String = "Cyl",
	radial_segments: int = 12
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = radial_segments
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xform
	parent.add_child(mi)
	return mi


static func _add_torus_xform(
	parent: Node3D,
	inner_r: float,
	outer_r: float,
	xform: Transform3D,
	mat: Material,
	node_name: String = "Torus",
	rings: int = 20,
	ring_segments: int = 10
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = rings
	mesh.ring_segments = ring_segments
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xform
	parent.add_child(mi)
	return mi


static func _add_sphere(
	parent: Node3D,
	radius: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Sphere",
	radial_segments: int = 14
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = radial_segments
	mesh.rings = maxi(6, radial_segments / 2)
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _add_beam_between(
	parent: Node3D,
	a: Vector3,
	b: Vector3,
	width_x: float,
	height_y: float,
	mat: Material,
	node_name: String = "Beam",
	up_hint: Vector3 = Vector3.UP
) -> MeshInstance3D:
	var delta: Vector3 = b - a
	var seg_len: float = delta.length()
	if seg_len < 0.005:
		return null
	var basis: Basis = _basis_from_z(delta, up_hint)
	var xform := Transform3D(basis, (a + b) * 0.5)
	return _add_box_xform(parent, Vector3(width_x, height_y, seg_len), xform, mat, node_name)


static func _add_cyl_between(
	parent: Node3D,
	a: Vector3,
	b: Vector3,
	radius: float,
	mat: Material,
	node_name: String = "Strut",
	radial_segments: int = 10
) -> MeshInstance3D:
	var delta: Vector3 = b - a
	var seg_len: float = delta.length()
	if seg_len < 0.005:
		return null
	var basis: Basis = _basis_from_y(delta)
	var xform := Transform3D(basis, (a + b) * 0.5)
	return _add_cyl_xform(parent, radius, radius, seg_len, xform, mat, node_name, radial_segments)


static func _add_box_collider(
	parent: Node3D,
	size: Vector3,
	xform: Transform3D,
	node_name: String = "Collider"
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 1
	body.transform = xform
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


static func _add_cyl_collider(
	parent: Node3D,
	radius: float,
	height: float,
	xform: Transform3D,
	node_name: String = "CylCollider"
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 1
	body.transform = xform
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


static func _add_street_lamp(
	parent: Node3D,
	base_pos: Vector3,
	post_height: float,
	glow_key: String,
	glow_color: Color,
	light_energy: float,
	light_range: float,
	node_name: String = "StreetLamp"
) -> Node3D:
	var lamp := Node3D.new()
	lamp.name = node_name
	lamp.position = base_pos
	parent.add_child(lamp)

	var iron_mat: StandardMaterial3D = _mat("iron_wrought")
	var brass_mat: StandardMaterial3D = _mat("brass_antique")
	var glow_mat: StandardMaterial3D = _mat_glow(glow_key, glow_color, 3.2)

	# Cast-iron pedestal base & tapered shaft
	_add_cyl_xform(lamp, 0.10, 0.14, 0.36, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.18, 0.0)), iron_mat, "Plinth", 8)
	_add_cyl_xform(lamp, 0.045, 0.068, post_height, Transform3D(Basis.IDENTITY, Vector3(0.0, post_height * 0.5, 0.0)), iron_mat, "Shaft", 10)
	_add_torus_xform(lamp, 0.045, 0.085, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.38, 0.0)), brass_mat, "BaseCollar", 14, 8)
	_add_torus_xform(lamp, 0.045, 0.080, Transform3D(Basis.IDENTITY, Vector3(0.0, post_height - 0.12, 0.0)), brass_mat, "NeckCollar", 14, 8)

	# Brass lantern crown & warm glowing globe
	var globe_y: float = post_height + 0.14
	_add_cyl_xform(lamp, 0.11, 0.06, 0.08, Transform3D(Basis.IDENTITY, Vector3(0.0, post_height + 0.02, 0.0)), brass_mat, "LanternCup", 8)
	_add_sphere(lamp, 0.13, Vector3(0.0, globe_y, 0.0), glow_mat, "Globe", 12)
	_add_cyl_xform(lamp, 0.03, 0.16, 0.12, Transform3D(Basis.IDENTITY, Vector3(0.0, globe_y + 0.15, 0.0)), iron_mat, "Hood", 8)
	_add_sphere(lamp, 0.038, Vector3(0.0, globe_y + 0.23, 0.0), brass_mat, "Finial", 10)

	var light := OmniLight3D.new()
	light.name = "WarmLight"
	light.position = Vector3(0.0, globe_y, 0.0)
	light.light_color = glow_color
	light.light_energy = light_energy
	light.omni_range = light_range
	light.omni_attenuation = 1.6
	light.shadow_enabled = false
	lamp.add_child(light)
	return lamp


static func _add_brass_sconce(
	parent: Node3D,
	mount_pos: Vector3,
	inward_dir: Vector3,
	glow_key: String,
	glow_color: Color,
	light_energy: float,
	light_range: float,
	node_name: String = "BrassSconce"
) -> Node3D:
	var sconce := Node3D.new()
	sconce.name = node_name
	sconce.transform = Transform3D(_basis_from_z(inward_dir, Vector3.UP), mount_pos)
	parent.add_child(sconce)

	var brass_mat: StandardMaterial3D = _mat("brass_antique")
	var iron_mat: StandardMaterial3D = _mat("iron_wrought")
	var glow_mat: StandardMaterial3D = _mat_glow(glow_key, glow_color, 3.0)

	_add_box_xform(sconce, Vector3(0.14, 0.26, 0.04), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.02)), brass_mat, "Backplate")
	_add_box_xform(sconce, Vector3(0.04, 0.04, 0.22), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.13)), iron_mat, "BracketArm")
	_add_cyl_xform(sconce, 0.075, 0.045, 0.06, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.06, 0.22)), brass_mat, "Cup", 8)
	_add_sphere(sconce, 0.085, Vector3(0.0, 0.15, 0.22), glow_mat, "Bulb", 12)
	_add_cyl_xform(sconce, 0.02, 0.11, 0.08, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.22)), brass_mat, "Cap", 8)

	var light := OmniLight3D.new()
	light.name = "SconceLight"
	light.position = Vector3(0.0, 0.15, 0.28)
	light.light_color = glow_color
	light.light_energy = light_energy
	light.omni_range = light_range
	light.omni_attenuation = 1.7
	light.shadow_enabled = false
	sconce.add_child(light)
	return sconce


static func _create_sector_tread_mesh(
	inner_r: float,
	outer_r: float,
	angle_span: float,
	thickness: float,
	arc_steps: int = 5
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_a: float = angle_span * 0.5
	var y_top: float = 0.0
	var y_bot: float = -thickness
	var steps: int = maxi(2, arc_steps)

	var inner_top: Array[Vector3] = []
	var outer_top: Array[Vector3] = []
	var inner_bot: Array[Vector3] = []
	var outer_bot: Array[Vector3] = []

	for i: int in range(steps + 1):
		var frac: float = float(i) / float(steps)
		var ang: float = lerpf(-half_a, half_a, frac)
		var ca: float = cos(ang)
		var sa: float = sin(ang)
		inner_top.append(Vector3(ca * inner_r, y_top, sa * inner_r))
		outer_top.append(Vector3(ca * outer_r, y_top, sa * outer_r))
		inner_bot.append(Vector3(ca * inner_r, y_bot, sa * inner_r))
		outer_bot.append(Vector3(ca * outer_r, y_bot, sa * outer_r))

	# Top, bottom, inner arc, outer arc quads
	for i: int in range(steps):
		# Top face (+Y)
		st.add_vertex(inner_top[i])
		st.add_vertex(outer_top[i])
		st.add_vertex(outer_top[i + 1])
		st.add_vertex(inner_top[i])
		st.add_vertex(outer_top[i + 1])
		st.add_vertex(inner_top[i + 1])

		# Bottom face (-Y)
		st.add_vertex(inner_bot[i])
		st.add_vertex(outer_bot[i + 1])
		st.add_vertex(outer_bot[i])
		st.add_vertex(inner_bot[i])
		st.add_vertex(inner_bot[i + 1])
		st.add_vertex(outer_bot[i + 1])

		# Outer arc face
		st.add_vertex(outer_top[i])
		st.add_vertex(outer_bot[i])
		st.add_vertex(outer_bot[i + 1])
		st.add_vertex(outer_top[i])
		st.add_vertex(outer_bot[i + 1])
		st.add_vertex(outer_top[i + 1])

		# Inner arc face
		st.add_vertex(inner_top[i])
		st.add_vertex(inner_bot[i + 1])
		st.add_vertex(inner_bot[i])
		st.add_vertex(inner_top[i])
		st.add_vertex(inner_top[i + 1])
		st.add_vertex(inner_bot[i + 1])

	# Front and back radial side faces
	st.add_vertex(inner_top[0])
	st.add_vertex(inner_bot[0])
	st.add_vertex(outer_bot[0])
	st.add_vertex(inner_top[0])
	st.add_vertex(outer_bot[0])
	st.add_vertex(outer_top[0])

	st.add_vertex(inner_top[steps])
	st.add_vertex(outer_bot[steps])
	st.add_vertex(inner_bot[steps])
	st.add_vertex(inner_top[steps])
	st.add_vertex(outer_top[steps])
	st.add_vertex(outer_bot[steps])

	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# 1. Curved 1900 Cast-Iron Arched Viaduct Bridge (Quadratic Bezier)
# ---------------------------------------------------------------------------

static func build_curved_arc_bridge(
	parent: Node3D,
	p0: Vector3,
	p1: Vector3,
	arc_height: float = 2.0,
	bend_offset: float = 5.5,
	width: float = 2.6,
	segments: int = 12
) -> Node3D:
	var root := Node3D.new()
	root.name = "CurvedArcBridge"
	if parent != null:
		parent.add_child(root)

	var chord_xz := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	if chord_xz.length() < 0.2:
		return root

	var side_dir: Vector3 = Vector3(-chord_xz.z, 0.0, chord_xz.x).normalized()
	var mid: Vector3 = (p0 + p1) * 0.5
	# Multiply offsets by 2.0 so midpoint (t = 0.5) reaches exact arc_height and bend_offset.
	var ctrl: Vector3 = mid + side_dir * (bend_offset * 2.0) + Vector3.UP * (arc_height * 2.0)

	var seg_count: int = maxi(4, segments)
	var half_w: float = maxf(0.8, width * 0.5)
	var slate_mat: StandardMaterial3D = _mat("slate_honed")
	var iron_mat: StandardMaterial3D = _mat("iron_wrought")
	var walnut_mat: StandardMaterial3D = _mat("walnut_varnish")
	var brass_mat: StandardMaterial3D = _mat("brass_antique")

	var pts: Array[Vector3] = []
	var rights: Array[Vector3] = []
	var lower_arch_pts: Array[Vector3] = []
	var span_len: float = p0.distance_to(p1)
	var truss_base_drop: float = clampf(span_len * 0.14 + maxf(0.4, arc_height * 0.45), 1.1, 3.6)

	for i: int in range(seg_count + 1):
		var t: float = float(i) / float(seg_count)
		var pt: Vector3 = _quad_bezier(p0, ctrl, p1, t)
		pts.append(pt)
		# Analytic derivative of quadratic Bezier
		var tang: Vector3 = (2.0 * (1.0 - t) * (ctrl - p0)) + (2.0 * t * (p1 - ctrl))
		var tang_xz := Vector3(tang.x, 0.0, tang.z)
		var r_dir: Vector3 = Vector3.UP.cross(tang_xz).normalized() if tang_xz.length_squared() > 0.0001 else side_dir
		rights.append(r_dir)
		# Arch rib deepens toward abutments (t = 0, 1) and hugs the crown (t = 0.5)
		var arch_u: float = 2.0 * t - 1.0
		var rib_drop: float = DECK_THICKNESS + 0.35 + truss_base_drop * (arch_u * arch_u)
		lower_arch_pts.append(pt - Vector3.UP * rib_drop)

	var lamp_indices: Array[int] = []
	if seg_count >= 6:
		lamp_indices.append(seg_count / 4)
		lamp_indices.append(seg_count / 2)
		lamp_indices.append((seg_count * 3) / 4)
	else:
		lamp_indices.append(seg_count / 2)

	for i: int in range(seg_count):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var delta: Vector3 = b - a
		var seg_len: float = delta.length()
		if seg_len < 0.02:
			continue

		var basis: Basis = _basis_from_z(delta, Vector3.UP)
		var seg_mid: Vector3 = (a + b) * 0.5
		var deck_center: Vector3 = seg_mid - basis.y * (DECK_THICKNESS * 0.5)
		var deck_xform := Transform3D(basis, deck_center)

		# Overlapped honed slate deck slab + Layer-1 walkable StaticBody3D
		var overlap_len: float = seg_len + 0.14
		_add_box_xform(root, Vector3(width, DECK_THICKNESS, overlap_len), deck_xform, slate_mat, "DeckSlab_%d" % i)
		_add_box_collider(root, Vector3(width, DECK_THICKNESS, overlap_len), deck_xform, "DeckCol_%d" % i)

		# Side iron fascia beams & brass curb trim
		for side_sign: float in [-1.0, 1.0]:
			var fascia_pos: Vector3 = seg_mid + basis.x * (side_sign * (half_w + 0.05)) - basis.y * (DECK_THICKNESS * 0.55)
			_add_box_xform(root, Vector3(0.12, DECK_THICKNESS + 0.10, overlap_len), Transform3D(basis, fascia_pos), iron_mat, "Fascia_%d_%s" % [i, "R" if side_sign > 0.0 else "L"])
			var curb_pos: Vector3 = seg_mid + basis.x * (side_sign * (half_w - 0.06)) + basis.y * 0.05
			_add_box_xform(root, Vector3(0.12, 0.10, overlap_len), Transform3D(basis, curb_pos), brass_mat, "CurbTrim_%d_%s" % [i, "R" if side_sign > 0.0 else "L"])

			# Continuous walnut top handrail & mid-height iron rail
			var rail_offset_a: Vector3 = rights[i] * (side_sign * (half_w - 0.06))
			var rail_offset_b: Vector3 = rights[i + 1] * (side_sign * (half_w - 0.06))
			var top_a: Vector3 = a + rail_offset_a + Vector3.UP * RAILING_HEIGHT
			var top_b: Vector3 = b + rail_offset_b + Vector3.UP * RAILING_HEIGHT
			_add_beam_between(root, top_a, top_b, 0.095, 0.07, walnut_mat, "Handrail_%d_%s" % [i, "R" if side_sign > 0.0 else "L"])
			_add_beam_between(root, a + rail_offset_a + Vector3.UP * 0.52, b + rail_offset_b + Vector3.UP * 0.52, 0.045, 0.045, iron_mat, "MidRail_%d_%s" % [i, "R" if side_sign > 0.0 else "L"])

			# Railing blocking collider (Layer-1 StaticBody3D)
			var rail_col_pos: Vector3 = seg_mid + basis.x * (side_sign * (half_w - 0.05)) + basis.y * (RAILING_HEIGHT * 0.5)
			_add_box_collider(root, Vector3(0.14, RAILING_HEIGHT, overlap_len), Transform3D(basis, rail_col_pos), "RailCol_%d_%s" % [i, "R" if side_sign > 0.0 else "L"])

			# Wrought-iron vertical balusters inside each segment
			var baluster_count: int = maxi(2, int(round(seg_len / 0.42)))
			for b_idx: int in range(1, baluster_count):
				var frac: float = float(b_idx) / float(baluster_count)
				var b_base: Vector3 = a.lerp(b, frac) + rights[i].lerp(rights[i + 1], frac).normalized() * (side_sign * (half_w - 0.06))
				_add_cyl_between(root, b_base, b_base + Vector3.UP * (RAILING_HEIGHT - 0.03), 0.022, iron_mat, "Baluster_%d_%d" % [i, b_idx], 6)

			# Under-deck arched cast-iron truss ribs & vertical/diagonal web struts
			var rib_off_a: Vector3 = rights[i] * (side_sign * (half_w - 0.24))
			var rib_off_b: Vector3 = rights[i + 1] * (side_sign * (half_w - 0.24))
			var arch_a: Vector3 = lower_arch_pts[i] + rib_off_a
			var arch_b: Vector3 = lower_arch_pts[i + 1] + rib_off_b
			var deck_a: Vector3 = a + rib_off_a - Vector3.UP * (DECK_THICKNESS * 0.8)
			var deck_b: Vector3 = b + rib_off_b - Vector3.UP * (DECK_THICKNESS * 0.8)
			_add_beam_between(root, arch_a, arch_b, 0.14, 0.16, iron_mat, "ArchRib_%d_%s" % [i, "R" if side_sign > 0.0 else "L"])
			_add_beam_between(root, arch_a, deck_a, 0.09, 0.09, iron_mat, "TrussPost_%d_%s" % [i, "R" if side_sign > 0.0 else "L"])
			_add_beam_between(root, arch_a, deck_b, 0.065, 0.065, iron_mat, "TrussDiag_%d_%s" % [i, "R" if side_sign > 0.0 else "L"])

		# Lateral cross-tie between the two arch ribs
		var cross_l: Vector3 = lower_arch_pts[i] - rights[i] * (half_w - 0.24)
		var cross_r: Vector3 = lower_arch_pts[i] + rights[i] * (half_w - 0.24)
		_add_beam_between(root, cross_l, cross_r, 0.08, 0.08, iron_mat, "ArchCrossTie_%d" % i)

	# Segment joint newel posts, brass caps & warm 1900s streetlamps
	for j: int in range(seg_count + 1):
		var is_lamp_joint: bool = lamp_indices.has(j)
		for side_sign: float in [-1.0, 1.0]:
			var post_base: Vector3 = pts[j] + rights[j] * (side_sign * (half_w - 0.06))
			_add_box_xform(root, Vector3(0.11, RAILING_HEIGHT + 0.08, 0.11), Transform3D(Basis.IDENTITY, post_base + Vector3.UP * ((RAILING_HEIGHT + 0.08) * 0.5)), iron_mat, "NewelPost_%d_%s" % [j, "R" if side_sign > 0.0 else "L"])
			_add_sphere(root, 0.065, post_base + Vector3.UP * (RAILING_HEIGHT + 0.12), brass_mat, "PostFinial_%d_%s" % [j, "R" if side_sign > 0.0 else "L"], 10)
			if is_lamp_joint:
				var place_lamp: bool = (j == seg_count / 2) or (side_sign > 0.0 and j < seg_count / 2) or (side_sign < 0.0 and j > seg_count / 2)
				if place_lamp:
					_add_street_lamp(root, post_base + Vector3.UP * RAILING_HEIGHT, 1.45, "bridge_amber", Color("ffbe6b"), 2.4, 11.0, "BridgeLamp_%d_%s" % [j, "R" if side_sign > 0.0 else "L"])

	return root


# ---------------------------------------------------------------------------
# 2. Arbitrary-Angle 1900 Diagonal Cliff / Wall Stone Stair Ramp
# ---------------------------------------------------------------------------

static func build_diagonal_cliff_ramp(
	parent: Node3D,
	p0: Vector3,
	p1: Vector3,
	width: float = 2.4
) -> Node3D:
	var root := Node3D.new()
	root.name = "DiagonalCliffRamp"
	if parent != null:
		parent.add_child(root)

	var delta: Vector3 = p1 - p0
	var total_len: float = delta.length()
	if total_len < 0.25:
		return root

	var horiz := Vector3(delta.x, 0.0, delta.z)
	var horiz_len: float = horiz.length()
	var rise: float = absf(delta.y)
	var fwd_xz: Vector3 = horiz.normalized() if horiz_len > 0.01 else Vector3.FORWARD
	var right_dir: Vector3 = Vector3.UP.cross(fwd_xz).normalized()
	var slope_basis: Basis = _basis_from_z(delta, Vector3.UP)

	var slate_mat: StandardMaterial3D = _mat("slate_honed")
	var oak_mat: StandardMaterial3D = _mat("oak_aged")
	var iron_mat: StandardMaterial3D = _mat("iron_wrought")
	var brass_mat: StandardMaterial3D = _mat("brass_antique")

	var half_w: float = maxf(0.7, width * 0.5)
	var step_count: int = maxi(4, maxi(int(ceil(rise / 0.18)), int(ceil(horiz_len / 0.48))))
	var tread_depth: float = maxf(0.26, (horiz_len / float(step_count)) + 0.06)
	var step_rise: float = maxf(0.14, rise / float(step_count))
	var step_basis: Basis = _basis_from_z(fwd_xz, Vector3.UP)

	# Individual bluestone treads + masonry under-structure
	for i: int in range(step_count):
		var frac: float = (float(i) + 0.5) / float(step_count)
		var step_top: Vector3 = p0.lerp(p1, frac)
		var tread_h: float = step_rise + 0.18
		var tread_pos: Vector3 = step_top - Vector3.UP * (tread_h * 0.5)
		_add_box_xform(root, Vector3(width, tread_h, tread_depth), Transform3D(step_basis, tread_pos), slate_mat, "SlateTread_%d" % i)

		# Subtle brass anti-slip nosing strip on every 3rd tread for visual rhythm
		if i % 3 == 0:
			var nose_pos: Vector3 = step_top - fwd_xz * (tread_depth * 0.44) + Vector3.UP * 0.01
			_add_box_xform(root, Vector3(width - 0.12, 0.025, 0.045), Transform3D(step_basis, nose_pos), brass_mat, "StepNosing_%d" % i)

	# Angled retaining stone spine under the treads
	var spine_h: float = 0.85
	var spine_center: Vector3 = (p0 + p1) * 0.5 - slope_basis.y * (spine_h * 0.5 + 0.08)
	_add_box_xform(root, Vector3(width + 0.18, spine_h, total_len + 0.16), Transform3D(slope_basis, spine_center), slate_mat, "RetainingSpine")

	# Smooth sloped walkable Layer-1 StaticBody3D collider (prevents step snagging)
	var col_h: float = 0.36
	var col_center: Vector3 = (p0 + p1) * 0.5 - slope_basis.y * (col_h * 0.5)
	_add_box_collider(root, Vector3(width, col_h, total_len + 0.12), Transform3D(slope_basis, col_center), "SmoothSlopeWalkCollider")

	# Outer 0.95m crenellated parapet wall (+right_dir side)
	var wall_t: float = 0.28
	var outer_offset: Vector3 = right_dir * (half_w + wall_t * 0.5)
	var parapet_center: Vector3 = (p0 + p1) * 0.5 + outer_offset + Vector3.UP * (PARAPET_HEIGHT * 0.5 - 0.12)
	var parapet_h: float = PARAPET_HEIGHT + 0.24
	_add_box_xform(root, Vector3(wall_t, parapet_h, total_len + 0.16), Transform3D(slope_basis, parapet_center), slate_mat, "OuterParapetWall")
	_add_box_collider(root, Vector3(wall_t + 0.04, parapet_h + 0.20, total_len + 0.16), Transform3D(slope_basis, parapet_center + Vector3.UP * 0.10), "OuterParapetCollider")

	# Parapet crenellations (merlons / 垛口) along the top of the 0.95m wall
	var merlon_spacing: float = 1.35
	var merlon_count: int = maxi(2, int(floor(total_len / merlon_spacing)))
	for m_idx: int in range(merlon_count):
		var frac: float = (float(m_idx) + 0.5) / float(merlon_count)
		var base_pt: Vector3 = p0.lerp(p1, frac) + outer_offset + Vector3.UP * PARAPET_HEIGHT
		_add_box_xform(root, Vector3(wall_t + 0.06, 0.28, 0.62), Transform3D(step_basis, base_pt + Vector3.UP * 0.14), slate_mat, "Merlon_%d" % m_idx)
		_add_box_xform(root, Vector3(wall_t + 0.10, 0.05, 0.68), Transform3D(step_basis, base_pt + Vector3.UP * 0.29), iron_mat, "MerlonCap_%d" % m_idx)

	# Inner cliff-side curb & aged-oak wall handrail with iron brackets
	var inner_offset: Vector3 = -right_dir * (half_w - 0.06)
	_add_beam_between(root, p0 + inner_offset + Vector3.UP * 0.08, p1 + inner_offset + Vector3.UP * 0.08, 0.12, 0.16, slate_mat, "InnerCurb")
	_add_beam_between(root, p0 + inner_offset + Vector3.UP * 0.92, p1 + inner_offset + Vector3.UP * 0.92, 0.08, 0.07, oak_mat, "InnerHandrail")
	var bracket_count: int = maxi(2, int(ceil(total_len / 2.2)))
	for k: int in range(bracket_count + 1):
		var frac: float = float(k) / float(bracket_count)
		var b_pt: Vector3 = p0.lerp(p1, frac) + inner_offset
		_add_cyl_between(root, b_pt, b_pt + Vector3.UP * 0.90, 0.028, iron_mat, "InnerPost_%d" % k, 8)

	# Brass wall sconces mounted on the inner face of the parapet wall
	var sconce_count: int = maxi(2, int(floor(total_len / 4.2)))
	for s_idx: int in range(sconce_count):
		var frac: float = (float(s_idx) + 0.5) / float(sconce_count)
		var mount_pt: Vector3 = p0.lerp(p1, frac) + right_dir * (half_w + 0.01) + Vector3.UP * 0.72
		_add_brass_sconce(root, mount_pt, -right_dir, "ramp_brass_amber", Color("ffba60"), 1.9, 8.5, "ParapetSconce_%d" % s_idx)

	return root


# ---------------------------------------------------------------------------
# 3. True 3D Spiral Tower Staircase
# ---------------------------------------------------------------------------

static func build_spiral_tower_stair(
	parent: Node3D,
	center: Vector3,
	y_bot: float,
	y_top: float,
	radius: float = 2.4,
	turns: float = 1.5
) -> Node3D:
	var root := Node3D.new()
	root.name = "SpiralTowerStair"
	if parent != null:
		parent.add_child(root)

	var total_rise: float = absf(y_top - y_bot)
	if total_rise < 0.3 or radius < 0.7:
		return root

	var y_low: float = minf(y_bot, y_top)
	var y_high: float = maxf(y_bot, y_top)
	var eff_turns: float = turns if absf(turns) > 0.1 else 1.0
	var total_angle: float = eff_turns * TAU

	var slate_mat: StandardMaterial3D = _mat("slate_honed")
	var iron_mat: StandardMaterial3D = _mat("iron_wrought")
	var walnut_mat: StandardMaterial3D = _mat("walnut_varnish")
	var brass_mat: StandardMaterial3D = _mat("brass_antique")

	# Central cast-iron column + Layer-1 CylinderShape3D collider
	var col_r: float = clampf(radius * 0.16, 0.22, 0.45)
	var col_h: float = total_rise + 1.30
	var col_center := Vector3(center.x, y_low + col_h * 0.5, center.z)
	_add_cyl_xform(root, col_r, col_r, col_h, Transform3D(Basis.IDENTITY, col_center), iron_mat, "CentralIronColumn", 16)
	_add_cyl_collider(root, col_r, col_h, Transform3D(Basis.IDENTITY, col_center), "CentralColumnCollider")

	# Pedestal plinth, periodic brass collars & finial cap
	_add_cyl_xform(root, col_r * 1.25, col_r * 1.55, 0.40, Transform3D(Basis.IDENTITY, Vector3(center.x, y_low + 0.20, center.z)), iron_mat, "ColumnPlinth", 12)
	var ring_count: int = maxi(2, int(floor(total_rise / 1.6)))
	for r_idx: int in range(1, ring_count + 1):
		var ry: float = y_low + (total_rise * float(r_idx) / float(ring_count))
		_add_torus_xform(root, col_r * 0.88, col_r * 1.18, Transform3D(Basis.IDENTITY, Vector3(center.x, ry, center.z)), brass_mat, "ColumnBrassRing_%d" % r_idx, 18, 8)
	_add_sphere(root, col_r * 0.92, Vector3(center.x, y_high + 1.38, center.z), brass_mat, "ColumnFinial", 12)

	# Compute step count so each tread is comfortable to climb and geometrically smooth
	var steps_by_rise: int = int(ceil(total_rise / 0.18))
	var steps_by_turn: int = int(ceil(absf(eff_turns) * 18.0))
	var step_count: int = maxi(8, maxi(steps_by_rise, steps_by_turn))
	var d_theta: float = total_angle / float(step_count)
	var step_h: float = total_rise / float(step_count)
	var tread_thick: float = maxf(0.14, step_h + 0.04)

	var inner_r: float = col_r * 0.92
	var outer_r: float = radius
	var rail_r: float = outer_r - 0.08
	var sector_mesh: ArrayMesh = _create_sector_tread_mesh(inner_r, outer_r, absf(d_theta) * 1.16, tread_thick, 4)

	var prev_rail_top: Vector3 = Vector3.ZERO
	var prev_rail_mid: Vector3 = Vector3.ZERO
	var prev_rail_base: Vector3 = Vector3.ZERO
	var radial_mid: float = (inner_r + outer_r) * 0.5
	var radial_span: float = outer_r - inner_r
	var chord_w: float = maxf(0.32, 2.0 * radial_mid * sin(absf(d_theta) * 0.58))

	for i: int in range(step_count):
		var theta: float = float(i) * d_theta
		var step_y: float = y_low + float(i + 1) * step_h

		# Sector-shaped honed slate tread
		var tread_mi := MeshInstance3D.new()
		tread_mi.name = "SpiralTread_%d" % i
		tread_mi.mesh = sector_mesh
		tread_mi.material_override = slate_mat
		tread_mi.position = Vector3(center.x, step_y, center.z)
		tread_mi.rotation.y = -theta
		root.add_child(tread_mi)

		# Solid Layer-1 StaticBody3D collider aligned with radial tread center
		var rad_dir := Vector3(cos(theta), 0.0, sin(theta))
		var tang_dir := Vector3(-sin(theta), 0.0, cos(theta))
		var col_basis := Basis(rad_dir, Vector3.UP, tang_dir)
		var col_pos := Vector3(center.x, step_y - tread_thick * 0.5, center.z) + rad_dir * radial_mid
		_add_box_collider(root, Vector3(radial_span, tread_thick, chord_w), Transform3D(col_basis, col_pos), "TreadCol_%d" % i)

		# Outer wrought-iron baluster & decorative brass collar
		var rail_base := Vector3(center.x + cos(theta) * rail_r, step_y, center.z + sin(theta) * rail_r)
		var rail_top: Vector3 = rail_base + Vector3.UP * RAILING_HEIGHT
		var rail_mid: Vector3 = rail_base + Vector3.UP * 0.52
		_add_cyl_between(root, rail_base, rail_top, 0.026, iron_mat, "SpiralBaluster_%d" % i, 6)
		if i % 4 == 0:
			_add_sphere(root, 0.044, rail_top + Vector3.UP * 0.02, brass_mat, "RailKnob_%d" % i, 8)

		# Helical walnut handrail, wrought-iron mid-rail & outer guardrail blocking collider
		if i > 0:
			_add_beam_between(root, prev_rail_top, rail_top, 0.085, 0.065, walnut_mat, "SpiralHandrail_%d" % i)
			_add_beam_between(root, prev_rail_mid, rail_mid, 0.04, 0.04, iron_mat, "SpiralMidRail_%d" % i)
			var guard_delta: Vector3 = rail_base - prev_rail_base
			var guard_len: float = guard_delta.length()
			if guard_len > 0.02:
				var guard_basis: Basis = _basis_from_z(guard_delta, Vector3.UP)
				var guard_pos: Vector3 = (prev_rail_base + rail_base) * 0.5 + Vector3.UP * (RAILING_HEIGHT * 0.5)
				_add_box_collider(root, Vector3(0.14, RAILING_HEIGHT, guard_len + 0.08), Transform3D(guard_basis, guard_pos), "SpiralGuardCol_%d" % i)

		# Periodic warm brass column sconce illuminating the spiral ascent
		if i > 0 and i % maxi(8, step_count / 3) == 0:
			var sconce_pos := Vector3(center.x, step_y + 1.45, center.z) + rad_dir * (col_r + 0.02)
			_add_brass_sconce(root, sconce_pos, rad_dir, "spiral_warm", Color("ffbe6b"), 2.0, 9.0, "ColumnSconce_%d" % i)

		prev_rail_top = rail_top
		prev_rail_mid = rail_mid
		prev_rail_base = rail_base

	return root


# ---------------------------------------------------------------------------
# 4. Jumpable Broken Bridge / Rooftop Jump Span
# ---------------------------------------------------------------------------

static func build_broken_jump_bridge(
	parent: Node3D,
	p0: Vector3,
	p1: Vector3,
	gap_len: float = 2.0,
	width: float = 2.5
) -> Node3D:
	var root := Node3D.new()
	root.name = "BrokenJumpBridge"
	if parent != null:
		parent.add_child(root)

	var delta: Vector3 = p1 - p0
	var total_len: float = delta.length()
	if total_len < 1.2:
		return root

	var eff_gap: float = clampf(gap_len, 0.4, maxf(0.4, total_len - 1.0))
	var side_len: float = (total_len - eff_gap) * 0.5
	var basis: Basis = _basis_from_z(delta, Vector3.UP)
	var fwd: Vector3 = basis.z
	var right: Vector3 = basis.x
	var up: Vector3 = basis.y
	var half_w: float = maxf(0.75, width * 0.5)

	var slate_mat: StandardMaterial3D = _mat("slate_honed")
	var iron_mat: StandardMaterial3D = _mat("iron_wrought")
	var walnut_mat: StandardMaterial3D = _mat("walnut_varnish")
	var brass_mat: StandardMaterial3D = _mat("brass_antique")
	var oxblood_mat: StandardMaterial3D = _mat("leather_oxblood")

	# Build both intact ends leaving [side_len, side_len + eff_gap] 100% collider-free
	var starts: Array[float] = [0.0, side_len + eff_gap]
	for end_idx: int in range(2):
		var s_dist: float = starts[end_idx]
		var seg_mid: Vector3 = p0 + fwd * (s_dist + side_len * 0.5)
		var deck_center: Vector3 = seg_mid - up * (DECK_THICKNESS * 0.5)
		var deck_xform := Transform3D(basis, deck_center)

		# Intact slate deck + Layer-1 walkable StaticBody3D
		_add_box_xform(root, Vector3(width, DECK_THICKNESS, side_len), deck_xform, slate_mat, "IntactDeck_%d" % end_idx)
		_add_box_collider(root, Vector3(width, DECK_THICKNESS, side_len), deck_xform, "IntactDeckCol_%d" % end_idx)

		# Under-deck cast-iron I-beam girders (top flange, web, bottom flange)
		for g_sign: float in [-1.0, 1.0]:
			var g_off: Vector3 = right * (g_sign * (half_w - 0.34))
			_add_box_xform(root, Vector3(0.24, 0.05, side_len), Transform3D(basis, seg_mid + g_off - up * (DECK_THICKNESS + 0.03)), iron_mat, "IBeamTop_%d_%s" % [end_idx, "R" if g_sign > 0.0 else "L"])
			_add_box_xform(root, Vector3(0.08, 0.34, side_len), Transform3D(basis, seg_mid + g_off - up * (DECK_THICKNESS + 0.22)), iron_mat, "IBeamWeb_%d_%s" % [end_idx, "R" if g_sign > 0.0 else "L"])
			_add_box_xform(root, Vector3(0.24, 0.05, side_len), Transform3D(basis, seg_mid + g_off - up * (DECK_THICKNESS + 0.41)), iron_mat, "IBeamBot_%d_%s" % [end_idx, "R" if g_sign > 0.0 else "L"])

		# Side railings stopping cleanly before the fracture lip
		var rail_len: float = maxf(0.3, side_len - 0.16)
		var rail_shift: float = -0.08 if end_idx == 0 else 0.08
		for s_sign: float in [-1.0, 1.0]:
			var r_center: Vector3 = seg_mid + fwd * rail_shift + right * (s_sign * (half_w - 0.07))
			_add_box_xform(root, Vector3(0.09, 0.065, rail_len), Transform3D(basis, r_center + up * RAILING_HEIGHT), walnut_mat, "BrokenHandrail_%d_%s" % [end_idx, "R" if s_sign > 0.0 else "L"])
			_add_box_xform(root, Vector3(0.045, 0.045, rail_len), Transform3D(basis, r_center + up * 0.52), iron_mat, "BrokenMidRail_%d_%s" % [end_idx, "R" if s_sign > 0.0 else "L"])
			_add_box_collider(root, Vector3(0.14, RAILING_HEIGHT, rail_len), Transform3D(basis, r_center + up * (RAILING_HEIGHT * 0.5)), "BrokenRailCol_%d_%s" % [end_idx, "R" if s_sign > 0.0 else "L"])

			var post_cnt: int = maxi(2, int(ceil(rail_len / 0.55)))
			for p_i: int in range(post_cnt + 1):
				var frac: float = float(p_i) / float(post_cnt)
				var z_local: float = lerpf(-rail_len * 0.5, rail_len * 0.5, frac)
				var post_pos: Vector3 = r_center + fwd * z_local + up * (RAILING_HEIGHT * 0.5)
				_add_cyl_xform(root, 0.024, 0.024, RAILING_HEIGHT, Transform3D(basis, post_pos), iron_mat, "RailPost_%d_%d" % [end_idx, p_i], 6)

		# Fracture edge: jagged protruding I-beam wreckage (visual only, strictly below deck, no collider)
		var edge_dist: float = side_len if end_idx == 0 else (side_len + eff_gap)
		var into_gap: Vector3 = fwd if end_idx == 0 else -fwd
		var edge_pt: Vector3 = p0 + fwd * edge_dist
		var max_protrude: float = minf(0.42, eff_gap * 0.22)

		var beam_offsets: Array[float] = [-half_w + 0.34, 0.0, half_w - 0.34]
		var beam_scales: Array[float] = [1.0, 0.68, 0.85]
		var beam_droops: Array[float] = [0.22, 0.34, 0.16]
		for b_i: int in range(beam_offsets.size()):
			var stub_len: float = max_protrude * beam_scales[b_i]
			var stub_start: Vector3 = edge_pt + right * beam_offsets[b_i] - up * (DECK_THICKNESS + 0.18)
			var stub_end: Vector3 = stub_start + into_gap * stub_len - up * (stub_len * beam_droops[b_i])
			_add_beam_between(root, stub_start, stub_end, 0.12, 0.24, iron_mat, "JaggedIBeam_%d_%d" % [end_idx, b_i])
			_add_beam_between(root, stub_start + up * 0.12, stub_end + up * 0.12, 0.22, 0.04, iron_mat, "JaggedFlange_%d_%d" % [end_idx, b_i])

		# Jagged broken stone lip shards (visual only, flush at deck edge)
		for shard_i: int in range(3):
			var lat: float = lerpf(-half_w * 0.65, half_w * 0.65, float(shard_i) / 2.0)
			var shard_len: float = minf(0.24, eff_gap * 0.12) * (1.0 if shard_i != 1 else 0.55)
			var shard_basis: Basis = basis.rotated(right, (0.14 if end_idx == 0 else -0.14) * float(shard_i + 1) * 0.5)
			var shard_pos: Vector3 = edge_pt + right * lat + into_gap * (shard_len * 0.35) - up * (DECK_THICKNESS * 0.52)
			_add_box_xform(root, Vector3(width * 0.28, DECK_THICKNESS * 0.78, shard_len), Transform3D(shard_basis, shard_pos), slate_mat, "FractureShard_%d_%d" % [end_idx, shard_i])

		# Brass warning beacon lamp right at the fracture edge signaling jumpable gap
		var lamp_side: float = 1.0 if end_idx == 0 else -1.0
		var beacon_base: Vector3 = edge_pt - into_gap * 0.22 + right * (lamp_side * (half_w - 0.14))
		var beacon: Node3D = _add_street_lamp(root, beacon_base, 1.18, "jump_warning_amber", Color("ff9e3b"), 2.8, 9.5, "GapWarningLamp_%d" % end_idx)
		# Oxblood warning collar band around the brass warning stanchion
		_add_cyl_xform(beacon, 0.088, 0.088, 0.14, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72, 0.0)), oxblood_mat, "WarningBand", 10)
		_add_torus_xform(beacon, 0.07, 0.10, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.80, 0.0)), brass_mat, "WarningTrimTop", 14, 8)
		_add_torus_xform(beacon, 0.07, 0.10, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.64, 0.0)), brass_mat, "WarningTrimBot", 14, 8)

	return root


# ---------------------------------------------------------------------------
# 5. Fallen Roman Pillar Ramp (Stormveil Claw-Talisman Style)
# ---------------------------------------------------------------------------

static func build_fallen_pillar_ramp(
	parent: Node3D,
	p0: Vector3,
	p1: Vector3,
	radius: float = 0.72
) -> Node3D:
	var root := Node3D.new()
	root.name = "FallenPillarRamp"
	if parent != null:
		parent.add_child(root)

	var delta: Vector3 = p1 - p0
	var length: float = delta.length()
	if length < 0.4 or radius < 0.2:
		return root

	var basis: Basis = _basis_from_z(delta, Vector3.UP)
	var fwd: Vector3 = basis.z
	var right: Vector3 = basis.x
	var up: Vector3 = basis.y

	var slate_mat: StandardMaterial3D = _mat("slate_honed")
	var cream_mat: StandardMaterial3D = _mat("linen_cream")
	var iron_mat: StandardMaterial3D = _mat("iron_wrought")
	var brass_mat: StandardMaterial3D = _mat("brass_antique")

	# Offset column centerline downward so the flattened top crest aligns directly with p0 -> p1
	var axis_drop: Vector3 = -up * (radius * 0.80)
	var mid_axis: Vector3 = (p0 + p1) * 0.5 + axis_drop
	var cyl_basis: Basis = _basis_from_y(delta)

	# Main stone/cast-iron Roman column core
	_add_cyl_xform(root, radius * 0.94, radius, length, Transform3D(cyl_basis, mid_axis), slate_mat, "PillarCore", 18)

	# Longitudinal Roman fluting ribs around the shaft
	var flute_count: int = 10
	for f_i: int in range(flute_count):
		var ang: float = (TAU * float(f_i)) / float(flute_count)
		# Skip the very top rib where the flattened walkable slab sits
		if sin(ang) > 0.82:
			continue
		var rib_off: Vector3 = (right * cos(ang) + up * sin(ang)) * (radius * 0.94)
		var rib_mat: StandardMaterial3D = cream_mat if (f_i % 2 == 0) else iron_mat
		_add_cyl_xform(root, radius * 0.085, radius * 0.095, length - 0.16, Transform3D(cyl_basis, mid_axis + rib_off), rib_mat, "FluteRib_%d" % f_i, 6)

	# Flattened walkable top crest slab + tilted Layer-1 flat-top walkable StaticBody3D collider
	var walk_w: float = maxf(0.76, radius * 1.18)
	var walk_h: float = 0.22
	var walk_center: Vector3 = (p0 + p1) * 0.5 - up * (walk_h * 0.5)
	_add_box_xform(root, Vector3(walk_w, walk_h, length + 0.08), Transform3D(basis, walk_center), slate_mat, "WalkableCrestSlab")
	_add_box_collider(root, Vector3(walk_w, walk_h, length + 0.10), Transform3D(basis, walk_center), "FlatTopWalkCollider")

	# Lower column body collider so pillar is solid from the sides and underneath
	_add_box_collider(root, Vector3(radius * 1.55, radius * 1.25, length - 0.10), Transform3D(basis, mid_axis - up * (radius * 0.12)), "PillarBodyCollider")

	# Brass capital rings along drum joints and crowning the upper capital (p1)
	var band_fracs: Array[float] = [0.18, 0.50, 0.82, 0.94]
	for b_idx: int in range(band_fracs.size()):
		var bf: float = band_fracs[b_idx]
		var ring_pos: Vector3 = p0.lerp(p1, bf) + axis_drop
		var ring_r: float = lerpf(radius, radius * 0.94, bf)
		_add_torus_xform(root, ring_r * 0.92, ring_r * 1.12, Transform3D(cyl_basis, ring_pos), brass_mat, "BrassCollarRing_%d" % b_idx, 22, 10)

	# Ornate Roman capital (abacus + echinus) at the high end (p1)
	var cap_pos: Vector3 = p1 + axis_drop - fwd * 0.12
	_add_cyl_xform(root, radius * 1.16, radius * 0.96, 0.26, Transform3D(cyl_basis, cap_pos), cream_mat, "CapitalEchinus", 16)
	_add_box_xform(root, Vector3(radius * 2.25, radius * 1.75, 0.22), Transform3D(basis, p1 + axis_drop + fwd * 0.06), slate_mat, "CapitalAbacus")
	_add_box_xform(root, Vector3(radius * 2.32, radius * 1.82, 0.06), Transform3D(basis, p1 + axis_drop + fwd * 0.16), brass_mat, "CapitalBrassTrim")

	# Fractured rubble & stone plinth base anchoring the lower end (p0)
	var base_pt: Vector3 = p0 + axis_drop
	_add_box_xform(root, Vector3(radius * 2.5, 0.55, radius * 2.3), Transform3D(Basis.IDENTITY, base_pt - Vector3.UP * 0.15), slate_mat, "BrokenPlinthBase")
	_add_box_collider(root, Vector3(radius * 2.5, 0.55, radius * 2.3), Transform3D(Basis.IDENTITY, base_pt - Vector3.UP * 0.15), "PlinthBaseCollider")

	var rubble_specs: Array[Dictionary] = [
		{"off": Vector3(0.95, -0.18, 0.45), "sz": Vector3(0.68, 0.44, 0.58), "rot": Vector3(0.18, 0.42, -0.22), "mat": slate_mat},
		{"off": Vector3(-0.92, -0.22, 0.30), "sz": Vector3(0.62, 0.38, 0.72), "rot": Vector3(-0.15, -0.60, 0.25), "mat": cream_mat},
		{"off": Vector3(0.40, -0.24, -0.88), "sz": Vector3(0.76, 0.36, 0.54), "rot": Vector3(0.24, 0.85, 0.12), "mat": slate_mat},
		{"off": Vector3(-0.55, -0.26, -0.78), "sz": Vector3(0.52, 0.34, 0.48), "rot": Vector3(-0.22, 1.15, -0.18), "mat": iron_mat},
		{"off": Vector3(1.18, -0.30, -0.25), "sz": Vector3(0.46, 0.28, 0.42), "rot": Vector3(0.10, -0.35, 0.32), "mat": cream_mat},
	]
	for r_i: int in range(rubble_specs.size()):
		var spec: Dictionary = rubble_specs[r_i]
		var r_off: Vector3 = spec["off"] as Vector3
		var r_sz: Vector3 = spec["sz"] as Vector3
		var r_rot: Vector3 = spec["rot"] as Vector3
		var r_mat: StandardMaterial3D = spec["mat"] as StandardMaterial3D
		var r_basis: Basis = Basis.from_euler(r_rot)
		var world_off: Vector3 = right * (r_off.x * radius) + Vector3.UP * (r_off.y * radius) + fwd * (r_off.z * radius)
		_add_box_xform(root, r_sz * maxf(0.8, radius), Transform3D(r_basis, base_pt + world_off), r_mat, "RubbleChunk_%d" % r_i)

	return root
