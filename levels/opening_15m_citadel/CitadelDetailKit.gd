extends RefCounted
class_name CitadelDetailKit
## Stage 3 — Museum-grade 1900 Belle Epoque & Gothic Architectural Detail Kit.
## Uses exclusively AcademyFurnitureCatalog.material(...) presets for cohesive
## 1900s manor & cathedral architecture, with solid Layer-1 StaticBody3D collision
## on every walkable or blocking structural element.

const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")

const WALL_THICKNESS := 0.34
const BASEBOARD_H := 0.22
const WAINSCOT_H := 1.35
const CORNICE_H := 0.24
const PILASTER_SPACING := 3.0
const ARCHWAY_WIDTH := 2.4
const BALCONY_H := 1.05
const BALUSTER_SPACING := 0.28
const LGAP_CURB_H := 0.35
const PIPE_RADIUS := 0.85
const PIPE_SEG_LEN := 6.0

static var _glass_mat_cache: StandardMaterial3D = null
static var _emissive_cache: Dictionary = {}
static var _custom_mat_cache: Dictionary = {}


# ---------------------------------------------------------------------------
# Material & Primitive Helpers
# ---------------------------------------------------------------------------

static func _mat(preset: String) -> StandardMaterial3D:
	return FurnitureCatalog.material(preset)


static func _mat_glass() -> StandardMaterial3D:
	if _glass_mat_cache != null:
		return _glass_mat_cache
	var m := _mat("linen_cream").duplicate() as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.80, 0.90, 0.95, 0.22)
	m.roughness = 0.08
	m.metallic = 0.14
	m.metallic_specular = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glass_mat_cache = m
	return m


static func _mat_emissive(key: String, color: Color, energy: float) -> StandardMaterial3D:
	if _emissive_cache.has(key):
		return _emissive_cache[key] as StandardMaterial3D
	var m := _mat("beeswax_candle").duplicate() as StandardMaterial3D
	m.albedo_color = color
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_emissive_cache[key] = m
	return m


static func _polarity_color(polarity: String) -> Color:
	match polarity.to_lower():
		"neutral":
			return Color("e8eff8")
		"cyan":
			return Color("28ffd0")
		_:
			return Color("ffb35c")


static func _mat_custom(key: String, base_preset: String, col: Color, rough: float = -1.0, rim: float = 0.0) -> StandardMaterial3D:
	if _custom_mat_cache.has(key):
		return _custom_mat_cache[key]
	var m := _mat(base_preset).duplicate() as StandardMaterial3D
	m.albedo_color = col
	if rough >= 0.0:
		m.roughness = rough
	if rim > 0.0:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = 0.78
	_custom_mat_cache[key] = m
	return m


static func _mat_b1_brick() -> StandardMaterial3D:
	return _mat_custom("b1_brick", "slate_honed", Color("4d3a33"), 0.85)


static func _mat_b1_stone() -> StandardMaterial3D:
	return _mat_custom("b1_stone", "slate_honed", Color("232a32"), 0.70, 0.22)


static func _mat_b1_pipe_iron() -> StandardMaterial3D:
	return _mat_custom("b1_pipe_iron", "iron_wrought", Color("2c3744"), 0.30, 0.65)


static func _upper_wall_material(polarity: String) -> StandardMaterial3D:
	match polarity.to_lower():
		"neutral":
			return _mat("oak_aged")
		"cyan":
			return _mat_custom("cyan_plaster", "linen_cream", Color("9eb2b8"), 0.84)
		"dark_stairwell":
			return _mat_custom("dark_stair_wall", "slate_honed", Color("13161b"), 0.90)
		"industrial":
			return _mat_b1_brick()
		_:
			return _mat("linen_cream")


static func _add_box(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	node_name: String = "Box",
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_cyl(
	parent: Node3D,
	radius: float,
	height: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Cyl",
	rot: Vector3 = Vector3.ZERO,
	radial_segments: int = 16
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = radial_segments
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_sphere(
	parent: Node3D,
	radius: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Sphere",
	radial_segments: int = 20
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = radial_segments
	mesh.rings = maxi(8, radial_segments / 2)
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _add_torus(
	parent: Node3D,
	inner_r: float,
	outer_r: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Torus",
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 24
	mesh.ring_segments = 12
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_collider(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	node_name: String = "Collider",
	rot: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = pos
	body.rotation = rot
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


# ---------------------------------------------------------------------------
# 1. Detailed 1900 Belle Epoque Wall Builder
# ---------------------------------------------------------------------------

static func build_detailed_wall(
	parent: Node,
	a: Vector3,
	b: Vector3,
	y_bot: float,
	y_top: float,
	opening_kind: String,
	polarity: String
) -> void:
	if parent == null:
		return
	var dx := b.x - a.x
	var dz := b.z - a.z
	var length := Vector2(dx, dz).length()
	var height := maxf(0.4, y_top - y_bot)
	if length < 0.05:
		return

	var root := Node3D.new()
	root.name = "Wall_%s" % opening_kind
	root.position = Vector3((a.x + b.x) * 0.5, y_bot, (a.z + b.z) * 0.5)
	root.rotation.y = atan2(-dz, dx)
	parent.add_child(root)

	var upper_mat := _upper_wall_material(polarity)
	var half_len := length * 0.5

	match opening_kind:
		"archway":
			_build_wall_archway(root, length, height, upper_mat, false)
		"one_way_gate":
			_build_wall_archway(root, length, height, upper_mat, true)
		"window":
			_build_wall_window(root, length, height, upper_mat)
		"balcony_rail":
			_build_balcony_rail(root, length, minf(BALCONY_H, height))
		"l_gap":
			_build_wall_l_gap(root, length, height, upper_mat)
		"parapet":
			_build_roof_parapet_span(root, length, minf(0.95, height))
		_:
			_build_solid_wall_span(root, -half_len, half_len, height, upper_mat, true)


static func _build_solid_wall_span(
	root: Node3D,
	x0: float,
	x1: float,
	height: float,
	upper_mat: StandardMaterial3D,
	with_collider: bool
) -> void:
	var seg_w := x1 - x0
	if seg_w < 0.05:
		return
	var cx := (x0 + x1) * 0.5
	var mat_slate := _mat("slate_honed")
	var mat_oak := _mat("oak_aged")
	var mat_walnut := _mat("walnut_varnish")
	var mat_brass := _mat("brass_antique")

	# Honed-slate baseboard (0.22m) + walnut plinth cap
	var bb_h := minf(BASEBOARD_H, height)
	_add_box(root, Vector3(seg_w, bb_h, WALL_THICKNESS + 0.05), Vector3(cx, bb_h * 0.5, 0.0), mat_slate, "Baseboard")
	if height > bb_h + 0.04:
		_add_box(root, Vector3(seg_w, 0.04, WALL_THICKNESS + 0.07), Vector3(cx, bb_h + 0.02, 0.0), mat_walnut, "BaseboardCap")

	# Oak wainscoting up to 1.15m with chair-rail molding
	var wain_top := minf(WAINSCOT_H, height)
	if wain_top > bb_h + 0.02:
		var wain_h := wain_top - bb_h
		_add_box(root, Vector3(seg_w, wain_h, WALL_THICKNESS + 0.02), Vector3(cx, bb_h + wain_h * 0.5, 0.0), mat_oak, "Wainscot")
		# Recessed stile framing along wainscot
		var stile_count := maxi(1, int(floor(seg_w / 1.1)))
		for i in range(stile_count + 1):
			var sx := x0 + (seg_w * float(i) / float(stile_count))
			if i > 0 and i < stile_count:
				_add_box(root, Vector3(0.08, wain_h - 0.10, WALL_THICKNESS + 0.045), Vector3(sx, bb_h + wain_h * 0.5, 0.0), mat_walnut, "WainscotStile_%d" % i)
		# Dark walnut chair-rail molding
		_add_box(root, Vector3(seg_w, 0.08, WALL_THICKNESS + 0.09), Vector3(cx, wain_top, 0.0), mat_walnut, "ChairRail")
		_add_box(root, Vector3(seg_w, 0.02, WALL_THICKNESS + 0.10), Vector3(cx, wain_top - 0.04, 0.0), mat_brass, "ChairRailFillet")

	# Upper cream/aged-oak plaster panel
	var upper_bot := wain_top
	var cornice_bot := maxf(upper_bot, height - CORNICE_H)
	if cornice_bot > upper_bot + 0.02:
		var upper_h := cornice_bot - upper_bot
		_add_box(root, Vector3(seg_w, upper_h, WALL_THICKNESS), Vector3(cx, upper_bot + upper_h * 0.5, 0.0), upper_mat, "UpperPlaster")

	# Crown cornice molding
	if height > CORNICE_H + 0.25:
		var c_h := height - cornice_bot
		_add_box(root, Vector3(seg_w, c_h * 0.55, WALL_THICKNESS + 0.09), Vector3(cx, cornice_bot + c_h * 0.275, 0.0), mat_walnut, "CorniceLower")
		_add_box(root, Vector3(seg_w, c_h * 0.45, WALL_THICKNESS + 0.15), Vector3(cx, height - c_h * 0.225, 0.0), mat_walnut, "CorniceUpper")
		_add_box(root, Vector3(seg_w, 0.025, WALL_THICKNESS + 0.11), Vector3(cx, cornice_bot + 0.015, 0.0), mat_brass, "CorniceFillet")

	# Vertical walnut pilasters every 3.0m
	var pilaster_n := int(floor(seg_w / PILASTER_SPACING))
	for i in range(pilaster_n + 1):
		var px := x0 + 0.14 + float(i) * PILASTER_SPACING
		if px > x1 - 0.12:
			break
		_add_pilaster(root, px, height)
	if seg_w >= 1.2:
		var end_x := x1 - 0.14
		if pilaster_n == 0 or absf(end_x - (x0 + 0.14 + float(pilaster_n) * PILASTER_SPACING)) > 0.7:
			_add_pilaster(root, end_x, height)

	if with_collider:
		_add_collider(root, Vector3(seg_w, height, WALL_THICKNESS), Vector3(cx, height * 0.5, 0.0), "SolidWallCol")


static func _add_pilaster(root: Node3D, x: float, height: float) -> void:
	var mat_walnut := _mat("walnut_varnish")
	var mat_slate := _mat("slate_honed")
	var mat_brass := _mat("brass_antique")
	_add_box(root, Vector3(0.22, height, WALL_THICKNESS + 0.10), Vector3(x, height * 0.5, 0.0), mat_walnut, "PilasterShaft")
	_add_box(root, Vector3(0.28, BASEBOARD_H + 0.06, WALL_THICKNESS + 0.14), Vector3(x, (BASEBOARD_H + 0.06) * 0.5, 0.0), mat_slate, "PilasterPlinth")
	if height > 0.8:
		_add_box(root, Vector3(0.28, 0.09, WALL_THICKNESS + 0.15), Vector3(x, height - CORNICE_H - 0.04, 0.0), mat_brass, "PilasterCapital")


static func _build_wall_archway(
	root: Node3D,
	length: float,
	height: float,
	upper_mat: StandardMaterial3D,
	is_one_way_gate: bool
) -> void:
	var half_len := length * 0.5
	var open_w := clampf(ARCHWAY_WIDTH, 1.2, maxf(1.2, length - 0.5))
	var half_open := open_w * 0.5
	var door_h := clampf(2.85, 2.0, maxf(2.0, height - 0.55))

	var mat_walnut := _mat("walnut_varnish")
	var mat_slate := _mat("slate_honed")
	var mat_brass := _mat("brass_antique")
	var mat_iron := _mat("iron_wrought")

	# Flanking solid wall segments
	if half_len - half_open > 0.1:
		_build_solid_wall_span(root, -half_len, -half_open, height, upper_mat, true)
		_build_solid_wall_span(root, half_open, half_len, height, upper_mat, true)

	# Projecting walnut jambs + honed-slate plinths
	for side: float in [-1.0, 1.0]:
		var jx := side * (half_open + 0.08)
		_add_box(root, Vector3(0.18, door_h, WALL_THICKNESS + 0.14), Vector3(jx, door_h * 0.5, 0.0), mat_walnut, "ArchJamb")
		_add_box(root, Vector3(0.24, BASEBOARD_H + 0.04, WALL_THICKNESS + 0.18), Vector3(jx, (BASEBOARD_H + 0.04) * 0.5, 0.0), mat_slate, "ArchJambPlinth")
		_add_box(root, Vector3(0.22, 0.08, WALL_THICKNESS + 0.18), Vector3(jx, door_h - 0.04, 0.0), mat_brass, "ArchJambCapital")

	# Brass lintel trim & threshold plate
	_add_box(root, Vector3(open_w + 0.36, 0.14, WALL_THICKNESS + 0.16), Vector3(0.0, door_h + 0.07, 0.0), mat_walnut, "ArchLintel")
	_add_box(root, Vector3(open_w + 0.40, 0.05, WALL_THICKNESS + 0.19), Vector3(0.0, door_h + 0.01, 0.0), mat_brass, "BrassLintelTrim")
	_add_box(root, Vector3(0.22, 0.24, WALL_THICKNESS + 0.22), Vector3(0.0, door_h + 0.10, 0.0), mat_brass, "LintelKeystone")
	_add_box(root, Vector3(open_w, 0.02, WALL_THICKNESS + 0.04), Vector3(0.0, 0.01, 0.0), mat_brass, "BrassThreshold")

	# Glazed transom bar & header above lintel
	var transom_bot := door_h + 0.14
	var header_h := height - transom_bot
	if header_h > 0.12:
		var glass_h := minf(0.46, maxf(0.12, header_h - CORNICE_H - 0.06))
		if glass_h >= 0.14:
			var gy := transom_bot + glass_h * 0.5
			_add_box(root, Vector3(open_w, glass_h, 0.04), Vector3(0.0, gy, 0.0), _mat_glass(), "TransomGlass")
			_add_box(root, Vector3(open_w, 0.04, WALL_THICKNESS + 0.04), Vector3(0.0, transom_bot + glass_h, 0.0), mat_brass, "TransomTopBar")
			var muntin_n := 3
			for m in range(1, muntin_n):
				var mx := -half_open + open_w * (float(m) / float(muntin_n))
				_add_box(root, Vector3(0.035, glass_h, 0.07), Vector3(mx, gy, 0.0), mat_brass, "TransomMuntin_%d" % m)
		var top_fill_bot := transom_bot + glass_h
		var top_fill_h := height - top_fill_bot
		if top_fill_h > 0.04:
			_add_box(root, Vector3(open_w + 0.2, top_fill_h, WALL_THICKNESS), Vector3(0.0, top_fill_bot + top_fill_h * 0.5, 0.0), upper_mat, "ArchHeader")
			_add_box(root, Vector3(open_w + 0.36, minf(CORNICE_H, top_fill_h), WALL_THICKNESS + 0.14), Vector3(0.0, height - minf(CORNICE_H, top_fill_h) * 0.5, 0.0), mat_walnut, "ArchHeaderCornice")
		_add_collider(root, Vector3(open_w, header_h, WALL_THICKNESS), Vector3(0.0, transom_bot + header_h * 0.5, 0.0), "ArchHeaderCol")

	if is_one_way_gate:
		var grille := Node3D.new()
		grille.name = "GateGrille"
		root.add_child(grille)
		# Horizontal wrought-iron rails
		for ry: float in [0.16, door_h * 0.48, door_h - 0.14]:
			_add_box(grille, Vector3(open_w - 0.04, 0.07, 0.08), Vector3(0.0, ry, 0.0), mat_iron, "GateCrossbar")
		# Vertical iron portcullis bars
		var bar_count := maxi(5, int(round(open_w / 0.18)))
		for bi in range(bar_count):
			var bx := -half_open + 0.10 + (open_w - 0.20) * (float(bi) / float(maxi(1, bar_count - 1)))
			_add_cyl(grille, 0.022, door_h - 0.08, Vector3(bx, door_h * 0.5, 0.0), mat_iron, "PortcullisBar_%d" % bi, Vector3.ZERO, 10)
			_add_box(grille, Vector3(0.055, 0.055, 0.10), Vector3(bx, door_h * 0.48, 0.0), mat_brass, "GateRivet_%d" % bi)
		# Brass lock housing & sliding bolt on right jamb side
		var lock_x := half_open - 0.22
		var lock_y := 1.12
		_add_box(grille, Vector3(0.24, 0.30, 0.14), Vector3(lock_x, lock_y, 0.0), mat_brass, "BrassLockHousing")
		_add_box(grille, Vector3(0.18, 0.05, 0.16), Vector3(lock_x + 0.10, lock_y, 0.0), mat_iron, "LockBolt")
		_add_cyl(grille, 0.045, 0.18, Vector3(lock_x - 0.02, lock_y - 0.04, 0.0), mat_walnut, "LockKnob", Vector3(PI * 0.5, 0.0, 0.0), 12)
		_add_collider(grille, Vector3(open_w, door_h, 0.16), Vector3(0.0, door_h * 0.5, 0.0), "GateBlocker")


static func _build_wall_window(
	root: Node3D,
	length: float,
	height: float,
	upper_mat: StandardMaterial3D
) -> void:
	var half_len := length * 0.5
	var sill_h := minf(1.0, height * 0.45)
	var header_bot := maxf(sill_h + 0.6, height - 0.58)
	var win_h := header_bot - sill_h
	var win_w := clampf(length * 0.68, minf(1.4, length - 0.2), maxf(1.4, length - 0.7))
	var half_win := win_w * 0.5

	var mat_slate := _mat("slate_honed")
	var mat_oak := _mat("oak_aged")
	var mat_walnut := _mat("walnut_varnish")
	var mat_brass := _mat("brass_antique")

	# Flanking full-height wall piers
	if half_len - half_win > 0.12:
		_build_solid_wall_span(root, -half_len, -half_win, height, upper_mat, true)
		_build_solid_wall_span(root, half_win, half_len, height, upper_mat, true)

	# Waist-high wainscot (1.0m) below window
	_add_box(root, Vector3(win_w, BASEBOARD_H, WALL_THICKNESS + 0.05), Vector3(0.0, BASEBOARD_H * 0.5, 0.0), mat_slate, "WindowBaseboard")
	var wain_h := maxf(0.1, sill_h - BASEBOARD_H)
	_add_box(root, Vector3(win_w, wain_h, WALL_THICKNESS + 0.02), Vector3(0.0, BASEBOARD_H + wain_h * 0.5, 0.0), mat_oak, "WindowWainscot")
	_add_box(root, Vector3(win_w + 0.16, 0.08, WALL_THICKNESS + 0.14), Vector3(0.0, sill_h, 0.0), mat_walnut, "WindowSill")
	_add_collider(root, Vector3(win_w, sill_h, WALL_THICKNESS), Vector3(0.0, sill_h * 0.5, 0.0), "WindowSillCol")

	# Header wall & cornice above window
	var hdr_h := height - header_bot
	if hdr_h > 0.05:
		_add_box(root, Vector3(win_w + 0.12, hdr_h, WALL_THICKNESS), Vector3(0.0, header_bot + hdr_h * 0.5, 0.0), upper_mat, "WindowHeader")
		_add_box(root, Vector3(win_w + 0.16, minf(CORNICE_H, hdr_h), WALL_THICKNESS + 0.14), Vector3(0.0, height - minf(CORNICE_H, hdr_h) * 0.5, 0.0), mat_walnut, "WindowHeaderCornice")
		_add_collider(root, Vector3(win_w, hdr_h, WALL_THICKNESS), Vector3(0.0, header_bot + hdr_h * 0.5, 0.0), "WindowHeaderCol")

	# Recessed walnut outer frame & brass inner sash
	var wy := sill_h + win_h * 0.5
	for side: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.10, win_h, WALL_THICKNESS + 0.06), Vector3(side * (half_win - 0.03), wy, 0.0), mat_walnut, "WindowJamb")
		_add_box(root, Vector3(0.045, win_h - 0.06, 0.09), Vector3(side * (half_win - 0.09), wy, 0.0), mat_brass, "BrassSashSide")
	_add_box(root, Vector3(win_w - 0.12, 0.045, 0.09), Vector3(0.0, sill_h + 0.06, 0.0), mat_brass, "BrassSashBottom")
	_add_box(root, Vector3(win_w - 0.12, 0.045, 0.09), Vector3(0.0, header_bot - 0.04, 0.0), mat_brass, "BrassSashTop")

	# 2x2 grid of thin brass muntins (1 vertical + 1 horizontal center bars)
	_add_box(root, Vector3(0.035, win_h - 0.10, 0.07), Vector3(0.0, wy, 0.0), mat_brass, "MuntinVertical")
	_add_box(root, Vector3(win_w - 0.16, 0.035, 0.07), Vector3(0.0, wy, 0.0), mat_brass, "MuntinHorizontal")
	_add_box(root, Vector3(0.07, 0.07, 0.085), Vector3(0.0, wy, 0.0), mat_brass, "MuntinCrossBoss")

	# Low-alpha reflective glass pane + Layer-1 collider
	_add_box(root, Vector3(win_w - 0.16, win_h - 0.10, 0.03), Vector3(0.0, wy, 0.0), _mat_glass(), "ObservationGlass")
	_add_collider(root, Vector3(win_w, win_h, 0.12), Vector3(0.0, wy, 0.0), "WindowGlassCol")


static func _build_balcony_rail(root: Node3D, length: float, rail_h: float) -> void:
	var half_len := length * 0.5
	var mat_slate := _mat("slate_honed")
	var mat_oak := _mat("oak_aged")
	var mat_walnut := _mat("walnut_varnish")
	var mat_iron := _mat("iron_wrought")
	var mat_brass := _mat("brass_antique")

	# Low stone/oak curb
	_add_box(root, Vector3(length, 0.10, 0.24), Vector3(0.0, 0.05, 0.0), mat_slate, "CurbStone")
	_add_box(root, Vector3(length, 0.08, 0.20), Vector3(0.0, 0.14, 0.0), mat_oak, "CurbOakCap")

	# Lower & upper wrought-iron rails
	var shoe_y := 0.23
	var sub_y := rail_h - 0.09
	_add_box(root, Vector3(length - 0.08, 0.04, 0.05), Vector3(0.0, shoe_y, 0.0), mat_iron, "IronShoeRail")
	_add_box(root, Vector3(length - 0.08, 0.04, 0.05), Vector3(0.0, sub_y, 0.0), mat_iron, "IronSubRail")

	# Wrought-iron vertical balusters every 0.28m
	var bal_h := maxf(0.2, sub_y - shoe_y)
	var bal_y := shoe_y + bal_h * 0.5
	var bal_count := maxi(2, int(floor((length - 0.20) / BALUSTER_SPACING)))
	for i in range(bal_count + 1):
		var bx := -half_len + 0.12 + (length - 0.24) * (float(i) / float(bal_count))
		_add_cyl(root, 0.018, bal_h, Vector3(bx, bal_y, 0.0), mat_iron, "Baluster_%d" % i, Vector3.ZERO, 8)
		_add_cyl(root, 0.028, 0.05, Vector3(bx, bal_y, 0.0), mat_brass, "BalusterCollar_%d" % i, Vector3.ZERO, 8)

	# Newel posts at ends and every 3m
	var post_spans := maxi(1, int(round(length / 3.0)))
	for pi in range(post_spans + 1):
		var px := -half_len + 0.08 + (length - 0.16) * (float(pi) / float(post_spans))
		_add_box(root, Vector3(0.14, rail_h + 0.04, 0.14), Vector3(px, (rail_h + 0.04) * 0.5, 0.0), mat_walnut, "RailNewel_%d" % pi)
		_add_sphere(root, 0.055, Vector3(px, rail_h + 0.09, 0.0), mat_brass, "RailFinial_%d" % pi, 12)

	# Polished walnut top handrail at 1.05m
	_add_box(root, Vector3(length + 0.04, 0.075, 0.12), Vector3(0.0, rail_h, 0.0), mat_walnut, "WalnutHandrail")
	_add_collider(root, Vector3(length, rail_h + 0.04, 0.22), Vector3(0.0, (rail_h + 0.04) * 0.5, 0.0), "BalconyRailCol")


static func _build_wall_l_gap(
	root: Node3D,
	length: float,
	height: float,
	upper_mat: StandardMaterial3D
) -> void:
	var half_len := length * 0.5
	var mat_slate := _mat("slate_honed")
	var mat_oak := _mat("oak_aged")
	var mat_walnut := _mat("walnut_varnish")
	var mat_brass := _mat("brass_antique")

	# Right 50% (0.0 -> +half_len): full-height solid occlusion wall
	_build_solid_wall_span(root, 0.0, half_len, height, upper_mat, true)

	# Asymmetric L-return occlusion wing projecting +Z at the center seam
	var wing_d := minf(1.1, maxf(0.65, half_len * 0.45))
	_add_box(root, Vector3(WALL_THICKNESS, height, wing_d), Vector3(WALL_THICKNESS * 0.5, height * 0.5, wing_d * 0.5), upper_mat, "LReturnWing")
	_add_box(root, Vector3(WALL_THICKNESS + 0.05, BASEBOARD_H, wing_d + 0.04), Vector3(WALL_THICKNESS * 0.5, BASEBOARD_H * 0.5, wing_d * 0.5), mat_slate, "LReturnBase")
	_add_box(root, Vector3(WALL_THICKNESS + 0.03, WAINSCOT_H - BASEBOARD_H, wing_d + 0.02), Vector3(WALL_THICKNESS * 0.5, BASEBOARD_H + (WAINSCOT_H - BASEBOARD_H) * 0.5, wing_d * 0.5), mat_oak, "LReturnWainscot")
	_add_box(root, Vector3(WALL_THICKNESS + 0.09, 0.08, wing_d + 0.08), Vector3(WALL_THICKNESS * 0.5, WAINSCOT_H, wing_d * 0.5), mat_walnut, "LReturnChairRail")
	_add_box(root, Vector3(0.24, height, 0.24), Vector3(WALL_THICKNESS * 0.5, height * 0.5, wing_d), mat_walnut, "LReturnEndPilaster")
	_add_collider(root, Vector3(WALL_THICKNESS, height, wing_d), Vector3(WALL_THICKNESS * 0.5, height * 0.5, wing_d * 0.5), "LReturnCol")

	# Left 50% (-half_len -> 0.0): open drop passage with 0.35m low curb
	var curb_w := half_len
	var curb_cx := -half_len * 0.5
	_add_box(root, Vector3(curb_w, BASEBOARD_H, WALL_THICKNESS + 0.04), Vector3(curb_cx, BASEBOARD_H * 0.5, 0.0), mat_slate, "DropCurbBase")
	var cap_h := maxf(0.06, LGAP_CURB_H - BASEBOARD_H)
	_add_box(root, Vector3(curb_w, cap_h, WALL_THICKNESS + 0.08), Vector3(curb_cx, BASEBOARD_H + cap_h * 0.5, 0.0), mat_oak, "DropCurbCap")
	_add_box(root, Vector3(curb_w, 0.025, WALL_THICKNESS + 0.10), Vector3(curb_cx, LGAP_CURB_H, 0.0), mat_brass, "DropCurbBrassTrim")
	_add_collider(root, Vector3(curb_w, LGAP_CURB_H, WALL_THICKNESS + 0.04), Vector3(curb_cx, LGAP_CURB_H * 0.5, 0.0), "DropCurbCol")


# ---------------------------------------------------------------------------
# 2. Coffered Ceiling Builder
# ---------------------------------------------------------------------------

static func build_coffered_ceiling(parent: Node, center: Vector3, size_xz: Vector2, y: float) -> void:
	if parent == null or size_xz.x < 0.2 or size_xz.y < 0.2:
		return
	var root := Node3D.new()
	root.name = "CofferedCeiling"
	root.position = Vector3(center.x, y, center.z)
	parent.add_child(root)

	var mat_slate := _mat("slate_honed")
	var mat_plaster := _mat("linen_cream")
	var mat_oak := _mat("oak_aged")
	var mat_walnut := _mat("walnut_varnish")
	var mat_brass := _mat("brass_antique")

	var sx := size_xz.x
	var sz := size_xz.y
	var slab_t := 0.28

	# Solid structural ceiling slab + Layer-1 collider
	_add_box(root, Vector3(sx, slab_t, sz), Vector3(0.0, slab_t * 0.5, 0.0), mat_slate, "CeilingStructuralSlab")
	_add_box(root, Vector3(sx - 0.1, 0.04, sz - 0.1), Vector3(0.0, -0.02, 0.0), mat_plaster, "CeilingPlasterSoffit")
	_add_collider(root, Vector3(sx, slab_t, sz), Vector3(0.0, slab_t * 0.5, 0.0), "CeilingSlabCol")

	var bays_x := maxi(1, int(round(sx / 3.5)))
	var bays_z := maxi(1, int(round(sz / 3.5)))
	var step_x := sx / float(bays_x)
	var step_z := sz / float(bays_z)
	var beam_w := 0.24
	var beam_d := 0.24

	# Beams running along Z (spaced along X)
	for ix in range(bays_x + 1):
		var bx := -sx * 0.5 + float(ix) * step_x
		_add_box(root, Vector3(beam_w, beam_d, sz), Vector3(bx, -beam_d * 0.5, 0.0), mat_walnut, "CofferBeamZ_%d" % ix)
		_add_box(root, Vector3(beam_w + 0.06, 0.04, sz), Vector3(bx, -beam_d + 0.02, 0.0), mat_oak, "CofferBeamZLip_%d" % ix)

	# Beams running along X (spaced along Z)
	for iz in range(bays_z + 1):
		var bz := -sz * 0.5 + float(iz) * step_z
		_add_box(root, Vector3(sx, beam_d, beam_w), Vector3(0.0, -beam_d * 0.5, bz), mat_walnut, "CofferBeamX_%d" % iz)
		_add_box(root, Vector3(sx, 0.04, beam_w + 0.06), Vector3(0.0, -beam_d + 0.02, bz), mat_oak, "CofferBeamXLip_%d" % iz)

	# Brass rosette bosses at every beam intersection
	for ix in range(bays_x + 1):
		var bx := -sx * 0.5 + float(ix) * step_x
		for iz in range(bays_z + 1):
			var bz := -sz * 0.5 + float(iz) * step_z
			_add_cyl(root, 0.14, 0.04, Vector3(bx, -beam_d - 0.02, bz), mat_brass, "RosetteRing_%d_%d" % [ix, iz], Vector3.ZERO, 12)
			_add_sphere(root, 0.065, Vector3(bx, -beam_d - 0.04, bz), mat_brass, "RosetteBoss_%d_%d" % [ix, iz], 10)

	# Recessed plaster coffer frames inside each bay
	for ix in range(bays_x):
		var cx := -sx * 0.5 + (float(ix) + 0.5) * step_x
		for iz in range(bays_z):
			var cz := -sz * 0.5 + (float(iz) + 0.5) * step_z
			var inner_w := maxf(0.3, step_x - beam_w - 0.28)
			var inner_d := maxf(0.3, step_z - beam_w - 0.28)
			_add_box(root, Vector3(inner_w, 0.07, inner_d), Vector3(cx, -0.055, cz), mat_oak, "CofferFrame_%d_%d" % [ix, iz])
			_add_box(root, Vector3(maxf(0.2, inner_w - 0.16), 0.03, maxf(0.2, inner_d - 0.16)), Vector3(cx, -0.045, cz), mat_plaster, "CofferPanel_%d_%d" % [ix, iz])


# ---------------------------------------------------------------------------
# 3. 1900 Multi-Step Split Stair Builder
# ---------------------------------------------------------------------------

static func build_split_stair(parent: Node, start_pos: Vector3, end_pos: Vector3, width: float = 2.4) -> void:
	if parent == null:
		return
	var low := start_pos if start_pos.y <= end_pos.y else end_pos
	var high := end_pos if start_pos.y <= end_pos.y else start_pos
	var dx := high.x - low.x
	var dz := high.z - low.z
	var run_len := Vector2(dx, dz).length()
	var rise := high.y - low.y
	if run_len < 0.25:
		return

	var root := Node3D.new()
	root.name = "SplitStair"
	root.position = low
	root.rotation.y = atan2(-dz, dx)
	parent.add_child(root)

	var mat_oak := _mat("oak_aged")
	var mat_walnut := _mat("walnut_varnish")
	var mat_matte := _mat("walnut_matte")
	var mat_slate := _mat("slate_honed")
	var mat_iron := _mat("iron_wrought")
	var mat_brass := _mat("brass_antique")

	var step_count := maxi(2, int(round(maxf(0.18, rise) / 0.18)))
	var riser_h := rise / float(step_count)
	var tread_d := run_len / float(step_count)
	var pitch := atan2(rise, run_len)
	var slope_len := sqrt(run_len * run_len + rise * rise)
	var half_w := width * 0.5

	# Individual oak treads, walnut risers, and brass stair nosings
	for i in range(step_count):
		var step_top := float(i + 1) * riser_h
		var step_x := (float(i) + 0.5) * tread_d
		_add_box(root, Vector3(tread_d + 0.035, 0.055, width - 0.16), Vector3(step_x - 0.01, step_top - 0.0275, 0.0), mat_oak, "Tread_%d" % i)
		_add_box(root, Vector3(0.03, 0.02, width - 0.20), Vector3(float(i) * tread_d - 0.015, step_top - 0.005, 0.0), mat_brass, "Nosing_%d" % i)
		_add_box(root, Vector3(0.04, riser_h, width - 0.18), Vector3(float(i) * tread_d + 0.02, step_top - riser_h * 0.5, 0.0), mat_matte, "Riser_%d" % i)

	# Sloped structural carriage soffit underneath steps
	var mid_pos := Vector3(run_len * 0.5, rise * 0.5, 0.0)
	var soffit_offset := Vector3(sin(pitch), -cos(pitch), 0.0) * 0.22
	_add_box(root, Vector3(slope_len + 0.1, 0.24, width - 0.14), mid_pos + soffit_offset, mat_walnut, "StairSoffit", Vector3(0.0, 0.0, pitch))

	# Smooth-ramp Layer-1 walkable collider aligned flush with tread nosings
	var ramp_t := 0.22
	var ramp_offset := Vector3(sin(pitch), -cos(pitch), 0.0) * (ramp_t * 0.5)
	_add_collider(root, Vector3(slope_len + 0.08, ramp_t, width - 0.12), mid_pos + ramp_offset, "StairSmoothRampCol", Vector3(0.0, 0.0, pitch))

	# Left and right walnut stringers, dwarf walls, wrought-iron balusters, handrails, and newels
	var guard_h := 1.1
	for side: float in [-1.0, 1.0]:
		var sz := side * (half_w - 0.07)
		# Sloped walnut stringer
		_add_box(root, Vector3(slope_len + 0.18, 0.34, 0.14), Vector3(run_len * 0.5, rise * 0.5, sz), mat_walnut, "Stringer", Vector3(0.0, 0.0, pitch))
		# Lower dwarf wall wainscot panel along stringer
		_add_box(root, Vector3(slope_len + 0.08, 0.42, 0.10), Vector3(run_len * 0.5, rise * 0.5 + 0.34, sz), mat_oak, "DwarfWall", Vector3(0.0, 0.0, pitch))
		_add_box(root, Vector3(slope_len + 0.10, 0.06, 0.13), Vector3(run_len * 0.5, rise * 0.5 + 0.56, sz), mat_walnut, "DwarfWallCap", Vector3(0.0, 0.0, pitch))
		# Sloped walnut top handrail at 1.1m
		_add_box(root, Vector3(slope_len + 0.14, 0.075, 0.12), Vector3(run_len * 0.5, rise * 0.5 + guard_h, sz), mat_walnut, "StairHandrail", Vector3(0.0, 0.0, pitch))

		# Vertical wrought-iron balusters between dwarf wall cap and top handrail
		var bal_n := maxi(2, int(floor(run_len / BALUSTER_SPACING)))
		for bi in range(1, bal_n):
			var t := float(bi) / float(bal_n)
			var bx := t * run_len
			var by_base := t * rise + 0.58
			var bh := guard_h - 0.60
			_add_cyl(root, 0.017, bh, Vector3(bx, by_base + bh * 0.5, sz), mat_iron, "StairBaluster_%d" % bi, Vector3.ZERO, 8)
			_add_cyl(root, 0.026, 0.04, Vector3(bx, by_base + bh * 0.5, sz), mat_brass, "StairBalusterRing_%d" % bi, Vector3.ZERO, 8)

		# Newel posts at bottom, top, and optional mid-flight
		var newel_fracs: Array[float] = [0.0, 1.0]
		if run_len > 4.5:
			newel_fracs.append(0.5)
		for nf: float in newel_fracs:
			var nx := float(nf) * run_len
			var ny := float(nf) * rise
			_add_box(root, Vector3(0.18, guard_h + 0.16, 0.18), Vector3(nx, ny + (guard_h + 0.16) * 0.5, sz), mat_walnut, "NewelPost")
			_add_box(root, Vector3(0.22, 0.14, 0.22), Vector3(nx, ny + 0.07, sz), mat_slate, "NewelPlinth")
			_add_sphere(root, 0.065, Vector3(nx, ny + guard_h + 0.21, sz), mat_brass, "NewelFinial", 12)

		# Solid Layer-1 side-guard balustrade collider
		_add_collider(root, Vector3(slope_len + 0.12, guard_h + 0.1, 0.16), Vector3(run_len * 0.5, rise * 0.5 + (guard_h + 0.1) * 0.5, sz), "StairGuardCol", Vector3(0.0, 0.0, pitch))


# ---------------------------------------------------------------------------
# 4. Vertical Lift Shaft Builder
# ---------------------------------------------------------------------------

static func build_vertical_lift_shaft(parent: Node, center_xz: Vector2, y_min: float, y_max: float) -> Node3D:
	var root := Node3D.new()
	root.name = "VerticalLiftShaft"
	root.position = Vector3(center_xz.x, y_min, center_xz.y)
	if parent != null:
		parent.add_child(root)

	var height := maxf(3.0, y_max - y_min)
	var radius := 1.65
	var mat_iron := _mat("iron_wrought")
	var mat_brass := _mat("brass_antique")
	var mat_oak := _mat("oak_aged")
	var mat_walnut := _mat("walnut_varnish")
	var mat_slate := _mat("slate_honed")

	# 4 corner iron guide rails (at 45, 135, 225, 315 degrees)
	for ci in range(4):
		var ang := (PI * 0.25) + float(ci) * (PI * 0.5)
		var gx := cos(ang) * radius
		var gz := sin(ang) * radius
		_add_box(root, Vector3(0.14, height, 0.14), Vector3(gx, height * 0.5, gz), mat_iron, "GuideRail_%d" % ci, Vector3(0.0, -ang, 0.0))
		_add_box(root, Vector3(0.05, height, 0.18), Vector3(cos(ang) * (radius - 0.06), height * 0.5, sin(ang) * (radius - 0.06)), mat_brass, "GuideTrack_%d" % ci, Vector3(0.0, -ang, 0.0))

	# Octagonal wrought-iron cage segments (7 closed faces; front -Z face open for boarding)
	var seg_w := 2.0 * radius * tan(PI / 8.0)
	var apothem := radius * cos(PI / 8.0)
	for si in range(8):
		var face_ang := float(si) * (PI * 0.25)
		var nx := sin(face_ang)
		var nz := -cos(face_ang)
		# Leave north (si == 0, -Z) and south (si == 4, +Z Liftside Safe Hub) open as entry portals
		if si == 0 or si == 4:
			continue
		var fx := nx * apothem
		var fz := nz * apothem
		# Vertical iron grille bars on this octagonal face
		var bars_per_face := 4
		var tx := cos(face_ang)
		var tz := sin(face_ang)
		for bi in range(bars_per_face):
			var off := -seg_w * 0.38 + seg_w * 0.76 * (float(bi) / float(bars_per_face - 1))
			_add_cyl(root, 0.018, height, Vector3(fx + tx * off, height * 0.5, fz + tz * off), mat_iron, "CageBar_%d_%d" % [si, bi], Vector3.ZERO, 8)
		# Solid Layer-1 shaft wall collider on closed sides
		_add_collider(root, Vector3(seg_w, height, 0.12), Vector3(fx, height * 0.5, fz), "ShaftWallCol_%d" % si, Vector3(0.0, -face_ang, 0.0))

	# Spiral iron grille bands wrapping helically around the shaft
	var spiral_steps := maxi(16, int(round(height * 3.0)))
	for sp in range(spiral_steps):
		var t := float(sp) / float(spiral_steps)
		var sy := t * height
		var ang := t * TAU * 2.5
		# Skip bands directly across the front entry portal below 2.6m at each floor
		var sx := sin(ang) * (radius + 0.04)
		var sz := -cos(ang) * (radius + 0.04)
		_add_box(root, Vector3(0.55, 0.06, 0.05), Vector3(sx, sy, sz), mat_iron, "SpiralBand_%d" % sp, Vector3(0.0, -ang, 0.22))

	# Brass floor-indicator rings calibrated to absolute elevations [B1=-4.5, F1=0.0, F2=+4.5]
	var floor_abs_y: Array[float] = [-4.5, 0.0, 4.5]
	var floor_labels: Array[String] = ["B1", "F1", "F2"]
	var mat_dial := _mat_emissive("lift_dial_face", Color("f6e7c1"), 0.85)
	for fi in range(3):
		var fy := clampf(floor_abs_y[fi] - y_min, 0.12, height - 0.12)
		_add_torus(root, radius - 0.04, radius + 0.10, Vector3(0.0, fy, 0.0), mat_brass, "FloorRing_%s" % floor_labels[fi])
		# Ornate 1900 semicircular brass floor indicator dial on both north (-Z) and south (+Z) portals
		var dy := minf(height - 0.35, fy + 2.65)
		for side_z: float in [-(apothem + 0.06), (apothem + 0.06)]:
			_add_box(root, Vector3(0.92, 0.28, 0.08), Vector3(0.0, dy, side_z), mat_brass, "IndicatorPlaque_%s" % floor_labels[fi])
			_add_cyl(root, 0.22, 0.06, Vector3(0.0, dy + 0.06, side_z + signf(side_z) * 0.04), mat_dial, "IndicatorDial_%s" % floor_labels[fi], Vector3(PI * 0.5, 0.0, 0.0), 16)
			_add_box(root, Vector3(0.025, 0.18, 0.03), Vector3(0.03, dy + 0.08, side_z + signf(side_z) * 0.075), mat_iron, "IndicatorHand_%s" % floor_labels[fi], Vector3(0.0, 0.0, -0.45))

	# Overhead crown ring & pulley sheave wheel
	_add_torus(root, radius - 0.06, radius + 0.12, Vector3(0.0, height, 0.0), mat_iron, "ShaftCrownRing")
	_add_box(root, Vector3(radius * 2.1, 0.18, 0.22), Vector3(0.0, height + 0.06, 0.0), mat_iron, "CrownBeam")
	_add_cyl(root, 0.42, 0.10, Vector3(0.0, height + 0.22, 0.0), mat_brass, "CrownPulley", Vector3(PI * 0.5, 0.0, 0.0), 18)

	# Wooden-decked brass lift platform (Layer-1 walkable floor)
	var platform := Node3D.new()
	platform.name = "LiftPlatform"
	platform.position = Vector3(0.0, 0.08, 0.0)
	root.add_child(platform)

	var plat_r := radius - 0.14
	_add_cyl(platform, plat_r, 0.14, Vector3(0.0, 0.0, 0.0), mat_oak, "PlatformWoodDeck", Vector3.ZERO, 8)
	_add_torus(platform, plat_r - 0.04, plat_r + 0.05, Vector3(0.0, 0.02, 0.0), mat_brass, "PlatformBrassRim")
	# 3-sided walnut waist rail on lift cage
	for ri in range(1, 8):
		var rang := float(ri) * (PI * 0.25)
		var rpx := sin(rang) * (plat_r - 0.08)
		var rpz := -cos(rang) * (plat_r - 0.08)
		_add_box(platform, Vector3(seg_w * 0.85, 0.06, 0.06), Vector3(rpx, 0.98, rpz), mat_walnut, "CageHandrail_%d" % ri, Vector3(0.0, -rang, 0.0))
	# Brass overhead suspension yoke & hoisting cable
	_add_box(platform, Vector3(plat_r * 1.9, 0.10, 0.12), Vector3(0.0, 2.55, 0.0), mat_brass, "LiftYoke")
	_add_cyl(platform, 0.025, maxf(0.5, height - 2.55), Vector3(0.0, 2.55 + (height - 2.55) * 0.5, 0.0), mat_iron, "HoistCable", Vector3.ZERO, 8)
	# Layer-1 walkable platform collider
	_add_collider(platform, Vector3(plat_r * 1.85, 0.16, plat_r * 1.85), Vector3(0.0, 0.0, 0.0), "PlatformFloorCol")

	root.set_meta("platform", platform)
	return root


# ---------------------------------------------------------------------------
# 5. B1 Boiler Pipe Primitives & Dual-Manifold Catwalks
# ---------------------------------------------------------------------------

static func build_pipe_primitive(
	parent: Node,
	kind: String,
	pos: Vector3,
	rot_y: float,
	has_catwalk_top: bool,
	opts: Dictionary = {}
) -> Node3D:
	var root := Node3D.new()
	root.name = "BoilerPipe_%s" % kind
	root.position = pos
	root.rotation.y = deg_to_rad(rot_y)
	if parent != null:
		parent.add_child(root)

	var mat_iron := _mat_b1_pipe_iron()
	var mat_brass := _mat("brass_antique")
	var mat_oxblood := _mat("leather_oxblood")

	var r: float = float(opts.get("radius", PIPE_RADIUS))
	var seg: float = float(opts.get("seg_len", PIPE_SEG_LEN))
	var half_s := seg * 0.5

	match kind.to_upper():
		"L":
			# Arm along -X to origin, elbow to +Z
			_add_cyl(root, r, half_s, Vector3(-half_s * 0.5, 0.0, 0.0), mat_iron, "PipeArmX", Vector3(0.0, 0.0, PI * 0.5), 18)
			_add_cyl(root, r, half_s, Vector3(0.0, 0.0, half_s * 0.5), mat_iron, "PipeArmZ", Vector3(PI * 0.5, 0.0, 0.0), 18)
			_add_sphere(root, r * 1.06, Vector3.ZERO, mat_iron, "ElbowCasting", 18)
			_add_pipe_flange(root, Vector3(-half_s + 0.06, 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), r)
			_add_pipe_flange(root, Vector3(0.0, 0.0, half_s - 0.06), Vector3(PI * 0.5, 0.0, 0.0), r)
			_add_pipe_flange(root, Vector3(-r * 0.9, 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), r)
			_add_valve_wheel(root, Vector3(-half_s * 0.55, 0.15, r + 0.16), Vector3(PI * 0.5, 0.0, 0.0), mat_brass, mat_oxblood)
			_add_collider(root, Vector3(half_s + r, r * 2.0, r * 2.0), Vector3(-half_s * 0.5 + r * 0.5, 0.0, 0.0), "PipeColX")
			_add_collider(root, Vector3(r * 2.0, r * 2.0, half_s + r), Vector3(0.0, 0.0, half_s * 0.5 - r * 0.5), "PipeColZ")
		"T":
			# Main run along X + perpendicular branch along +Z
			_add_cyl(root, r, seg, Vector3.ZERO, mat_iron, "PipeMainX", Vector3(0.0, 0.0, PI * 0.5), 18)
			_add_cyl(root, r * 0.94, half_s, Vector3(0.0, 0.0, half_s * 0.5), mat_iron, "PipeBranchZ", Vector3(PI * 0.5, 0.0, 0.0), 18)
			_add_pipe_flange(root, Vector3(-half_s + 0.06, 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), r)
			_add_pipe_flange(root, Vector3(half_s - 0.06, 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), r)
			_add_pipe_flange(root, Vector3(0.0, 0.0, half_s - 0.06), Vector3(PI * 0.5, 0.0, 0.0), r * 0.94)
			_add_pipe_flange(root, Vector3(0.0, 0.0, r * 0.95), Vector3(PI * 0.5, 0.0, 0.0), r * 0.98)
			_add_valve_wheel(root, Vector3(0.0, 0.12, -(r + 0.16)), Vector3(PI * 0.5, 0.0, 0.0), mat_brass, mat_oxblood)
			_add_collider(root, Vector3(seg, r * 2.0, r * 2.0), Vector3.ZERO, "PipeColMain")
			_add_collider(root, Vector3(r * 1.9, r * 1.9, half_s), Vector3(0.0, 0.0, half_s * 0.5), "PipeColBranch")
		"S":
			# Vertical boiler shaft (4m tall) with iron inspection ladder rungs
			var shaft_h := seg
			_add_cyl(root, r, shaft_h, Vector3(0.0, shaft_h * 0.5, 0.0), mat_iron, "VerticalPipeShaft", Vector3.ZERO, 18)
			for fy: float in [0.10, shaft_h * 0.5, shaft_h - 0.10]:
				_add_pipe_flange(root, Vector3(0.0, fy, 0.0), Vector3.ZERO, r)
			_add_valve_wheel(root, Vector3(r + 0.18, 1.35, 0.0), Vector3(0.0, 0.0, PI * 0.5), mat_brass, mat_oxblood)
			# Inspection ladder along +Z face
			var lad_z := r + 0.18
			for lx: float in [-0.22, 0.22]:
				_add_cyl(root, 0.024, shaft_h, Vector3(lx, shaft_h * 0.5, lad_z), mat_iron, "LadderRail", Vector3.ZERO, 8)
			var rung_n := int(floor(shaft_h / 0.32))
			for ri in range(1, rung_n):
				var ry := float(ri) * 0.32
				_add_cyl(root, 0.018, 0.44, Vector3(0.0, ry, lad_z), mat_brass, "LadderRung_%d" % ri, Vector3(0.0, 0.0, PI * 0.5), 8)
			_add_collider(root, Vector3(r * 2.0, shaft_h, r * 2.0), Vector3(0.0, shaft_h * 0.5, 0.0), "VerticalPipeCol")
			_add_collider(root, Vector3(0.50, shaft_h, 0.14), Vector3(0.0, shaft_h * 0.5, lad_z), "LadderCol")
		"H":
			# Drop-hole cutout: two flanking horizontal pipe segments around a 1.4m central drop hatch
			var hole_w := 1.4
			var side_len := (seg - hole_w) * 0.5
			for side: float in [-1.0, 1.0]:
				var sx := side * (hole_w * 0.5 + side_len * 0.5)
				_add_cyl(root, r, side_len, Vector3(sx, 0.0, 0.0), mat_iron, "PipeDropSide", Vector3(0.0, 0.0, PI * 0.5), 18)
				_add_pipe_flange(root, Vector3(side * (half_s - 0.06), 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), r)
				_add_pipe_flange(root, Vector3(side * (hole_w * 0.5 + 0.06), 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), r)
				_add_collider(root, Vector3(side_len, r * 2.0, r * 2.0), Vector3(sx, 0.0, 0.0), "PipeDropSideCol")
			# Bolted brass drop-hatch perimeter frame (open center)
			for sz: float in [-0.72, 0.72]:
				_add_box(root, Vector3(hole_w + 0.16, 0.10, 0.10), Vector3(0.0, r + 0.05, sz), mat_brass, "DropHatchSideRim")
			for sx_rim: float in [-hole_w * 0.5, hole_w * 0.5]:
				_add_box(root, Vector3(0.10, 0.10, 1.54), Vector3(sx_rim, r + 0.05, 0.0), mat_brass, "DropHatchEndRim")
			# Hinged open iron hatch lid tilted back on -Z edge
			_add_box(root, Vector3(hole_w - 0.08, 0.05, 1.25), Vector3(0.0, r + 0.65, -0.82), mat_iron, "OpenHatchLid", Vector3(-1.35, 0.0, 0.0))
		_:
			# "I" straight horizontal boiler pipe
			_add_cyl(root, r, seg, Vector3.ZERO, mat_iron, "PipeStraight", Vector3(0.0, 0.0, PI * 0.5), 18)
			_add_pipe_flange(root, Vector3(-half_s + 0.06, 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), r)
			_add_pipe_flange(root, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), r)
			_add_pipe_flange(root, Vector3(half_s - 0.06, 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), r)
			# Iron saddle cradle supports
			for cx: float in [-1.2, 1.2]:
				_add_box(root, Vector3(0.18, 0.36, r * 2.1), Vector3(cx, -r - 0.12, 0.0), mat_iron, "PipeCradle")
			_add_valve_wheel(root, Vector3(0.55, 0.12, r + 0.16), Vector3(PI * 0.5, 0.0, 0.0), mat_brass, mat_oxblood)
			_add_collider(root, Vector3(seg, r * 2.0, r * 2.0), Vector3.ZERO, "PipeColI")

	if has_catwalk_top and kind.to_upper() != "S":
		_add_pipe_catwalk(root, kind.to_upper(), seg, r)

	# Parallel twin manifold pipe (Leyndell dual-pipe drop offset)
	if bool(opts.get("parallel_twin", false)):
		var twin_r: float = float(opts.get("twin_radius", r * 0.86))
		var twin_z: float = float(opts.get("twin_z_offset", r + twin_r + 0.55))
		var twin_dy: float = float(opts.get("twin_dy", -1.15))
		var twin_root := Node3D.new()
		twin_root.name = "ParallelTwinPipe"
		twin_root.position = Vector3(0.0, twin_dy, twin_z)
		root.add_child(twin_root)
		_add_cyl(twin_root, twin_r, seg, Vector3.ZERO, mat_iron, "TwinPipeBody", Vector3(0.0, 0.0, PI * 0.5), 22)
		for fx: float in [-half_s + 0.12, 0.0, half_s - 0.12]:
			_add_pipe_flange(twin_root, Vector3(fx, 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), twin_r)
		_add_collider(twin_root, Vector3(seg, twin_r * 2.0, twin_r * 2.0), Vector3.ZERO, "TwinPipeCol")
		_add_pipe_catwalk(twin_root, "I", seg, twin_r)
		for bx: float in [-1.8, 1.8]:
			_add_box(root, Vector3(0.16, 0.16, twin_z), Vector3(bx, -r * 0.35 + twin_dy * 0.5, twin_z * 0.5), mat_iron, "TwinTieBeam")

	# Overhead / underpass cross-elbow pipe
	if opts.has("cross_elbow_dy"):
		var cdy: float = float(opts["cross_elbow_dy"])
		var cr: float = r * 0.70
		var cx: float = float(opts.get("cross_x", 0.0))
		_add_cyl(root, cr, seg, Vector3(cx, cdy, 0.0), mat_iron, "CrossPipeZ", Vector3(PI * 0.5, 0.0, 0.0), 18)
		_add_sphere(root, cr * 1.06, Vector3(cx, cdy, -half_s + 0.45), mat_iron, "CrossElbowKnee", 16)
		_add_cyl(root, cr, absf(cdy) + 2.0, Vector3(cx, cdy - (absf(cdy) + 2.0) * 0.5, -half_s + 0.45), mat_iron, "CrossDropRiser", Vector3.ZERO, 16)
		_add_pipe_flange(root, Vector3(cx, cdy, -1.2), Vector3(PI * 0.5, 0.0, 0.0), cr)
		_add_pipe_flange(root, Vector3(cx, cdy, 1.2), Vector3(PI * 0.5, 0.0, 0.0), cr)
		_add_collider(root, Vector3(cr * 2.0, cr * 2.0, seg), Vector3(cx, cdy, 0.0), "CrossPipeCol")

	# Industrial details: ceiling hanger straps, auxiliary copper steam lines, Bourdon pressure gauge
	_add_pipe_hanger_straps(root, seg, r, maxf(0.6, 2.2 - pos.y * 0.0))
	_add_aux_steam_lines(root, seg, r)
	_add_pressure_gauge(root, Vector3(-0.85, r * 0.40, r + 0.08), Vector3.ZERO)

	return root


static func _add_pipe_flange(parent: Node3D, pos: Vector3, rot: Vector3, pipe_r: float) -> void:
	var mat_brass := _mat("brass_antique")
	var mat_iron := _mat("iron_wrought")
	var flange_root := Node3D.new()
	flange_root.name = "BrassFlange"
	flange_root.position = pos
	flange_root.rotation = rot
	parent.add_child(flange_root)
	_add_cyl(flange_root, pipe_r + 0.11, 0.11, Vector3.ZERO, mat_brass, "FlangeRing", Vector3.ZERO, 16)
	# 8 radial bolts around flange rim
	var bolt_r := pipe_r + 0.065
	for bi in range(8):
		var a := float(bi) * (TAU / 8.0)
		_add_cyl(flange_root, 0.025, 0.15, Vector3(cos(a) * bolt_r, 0.0, sin(a) * bolt_r), mat_iron, "Bolt_%d" % bi, Vector3.ZERO, 6)


static func _add_valve_wheel(parent: Node3D, pos: Vector3, rot: Vector3, mat_stem: Material, mat_wheel: Material) -> void:
	var vroot := Node3D.new()
	vroot.name = "PressureValve"
	vroot.position = pos
	vroot.rotation = rot
	parent.add_child(vroot)
	_add_cyl(vroot, 0.04, 0.24, Vector3(0.0, -0.08, 0.0), mat_stem, "ValveStem", Vector3.ZERO, 10)
	_add_torus(vroot, 0.15, 0.21, Vector3(0.0, 0.06, 0.0), mat_wheel, "ValveWheel")
	for si in range(4):
		_add_box(vroot, Vector3(0.36, 0.03, 0.03), Vector3(0.0, 0.06, 0.0), mat_stem, "ValveSpoke_%d" % si, Vector3(0.0, float(si) * (PI * 0.25), 0.0))


static func _add_pipe_catwalk(root: Node3D, kind: String, seg_len: float, pipe_r: float) -> void:
	var mat_iron := _mat("iron_wrought")
	var mat_brass := _mat("brass_antique")
	var deck_y := pipe_r + 0.18
	var cw := 1.48

	if kind == "H":
		# Split catwalk deck leaving central 1.4m drop-hole passable
		var hole_w := 1.4
		var side_w := (seg_len - hole_w) * 0.5
		for side: float in [-1.0, 1.0]:
			var sx := side * (hole_w * 0.5 + side_w * 0.5)
			_add_box(root, Vector3(side_w, 0.06, cw), Vector3(sx, deck_y, 0.0), mat_iron, "CatwalkDeckSplit")
			_add_box(root, Vector3(side_w, 0.08, 0.06), Vector3(sx, deck_y + 0.04, cw * 0.5), mat_brass, "CatwalkToeFront")
			_add_box(root, Vector3(side_w, 0.08, 0.06), Vector3(sx, deck_y + 0.04, -cw * 0.5), mat_brass, "CatwalkToeBack")
			_add_collider(root, Vector3(side_w, 0.08, cw), Vector3(sx, deck_y, 0.0), "CatwalkColSplit")
	else:
		# Grated iron catwalk deck + brass toe-boards + stanchion rail + Layer-1 collider
		_add_box(root, Vector3(seg_len, 0.06, cw), Vector3(0.0, deck_y, 0.0), mat_iron, "CatwalkDeck")
		for gx in range(-6, 7):
			_add_box(root, Vector3(0.04, 0.075, cw - 0.08), Vector3(float(gx) * 0.30, deck_y, 0.0), mat_brass, "GrateRib_%d" % gx)
		for sz: float in [-cw * 0.5, cw * 0.5]:
			_add_box(root, Vector3(seg_len, 0.09, 0.05), Vector3(0.0, deck_y + 0.045, sz), mat_brass, "CatwalkToeBoard")
		# Support brackets clamping to pipe
		for bx: float in [-1.4, 0.0, 1.4]:
			_add_box(root, Vector3(0.10, 0.24, cw * 0.85), Vector3(bx, deck_y - 0.12, 0.0), mat_iron, "CatwalkBracket")
		# Back safety rail along -Z side (leaving +Z open for branching/jumping)
		for px: float in [-1.8, 0.0, 1.8]:
			_add_cyl(root, 0.022, 0.95, Vector3(px, deck_y + 0.475, -cw * 0.48), mat_iron, "CatwalkPost", Vector3.ZERO, 8)
		_add_box(root, Vector3(seg_len, 0.045, 0.045), Vector3(0.0, deck_y + 0.95, -cw * 0.48), mat_brass, "CatwalkTopRail")
		_add_collider(root, Vector3(seg_len, 0.08, cw), Vector3(0.0, deck_y, 0.0), "CatwalkDeckCol")

	if kind == "L" or kind == "T":
		var branch_len := seg_len * 0.5
		_add_box(root, Vector3(cw, 0.06, branch_len), Vector3(0.0, deck_y, branch_len * 0.5), mat_iron, "CatwalkBranchDeck")
		_add_collider(root, Vector3(cw, 0.08, branch_len), Vector3(0.0, deck_y, branch_len * 0.5), "CatwalkBranchCol")


# ---------------------------------------------------------------------------
# 6. Grand 9m Foucault Pendulum Builder
# ---------------------------------------------------------------------------

static func build_foucault_pendulum_grand(
	parent: Node,
	center_xz: Vector2,
	y_floor: float,
	y_ceil: float
) -> Dictionary:
	var root := Node3D.new()
	root.name = "FoucaultPendulumGrand"
	root.position = Vector3(center_xz.x, y_floor, center_xz.y)
	if parent != null:
		parent.add_child(root)

	var span_h := maxf(3.0, y_ceil - y_floor)
	var mat_brass := _mat("brass_antique")
	var mat_walnut := _mat("walnut_varnish")
	var mat_iron := _mat("iron_wrought")
	var mat_slate := _mat("slate_honed")
	var mat_cream := _mat("linen_cream")

	# Ornate brass ceiling oculus at y = span_h
	var oculus := Node3D.new()
	oculus.name = "CeilingOculus"
	oculus.position = Vector3(0.0, span_h, 0.0)
	root.add_child(oculus)
	_add_torus(oculus, 1.55, 1.85, Vector3(0.0, -0.08, 0.0), mat_walnut, "OculusOuterWalnut")
	_add_torus(oculus, 1.32, 1.56, Vector3(0.0, -0.14, 0.0), mat_brass, "OculusBrassRing")
	_add_cyl(oculus, 0.34, 0.22, Vector3(0.0, -0.16, 0.0), mat_brass, "OculusGimbalHub", Vector3.ZERO, 16)
	for ri in range(8):
		var a := float(ri) * (TAU / 8.0)
		_add_box(oculus, Vector3(1.25, 0.07, 0.07), Vector3(cos(a) * 0.85, -0.12, sin(a) * 0.85), mat_brass, "OculusRib_%d" % ri, Vector3(0.0, -a, 0.0))

	# Swinging pendulum pivot, tension rod, and heavy golden sphere bob
	var pivot := Node3D.new()
	pivot.name = "PendulumPivot"
	pivot.position = Vector3(0.0, span_h - 0.18, 0.0)
	root.add_child(pivot)

	var bob_clearance := 1.15
	var rod_len := maxf(1.5, (span_h - 0.18) - bob_clearance)
	_add_cyl(pivot, 0.022, rod_len, Vector3(0.0, -rod_len * 0.5, 0.0), mat_iron, "TensionRod", Vector3.ZERO, 10)
	_add_cyl(pivot, 0.055, 0.26, Vector3(0.0, -rod_len + 0.36, 0.0), mat_brass, "BobCollarFerrule", Vector3.ZERO, 14)

	var bob := Node3D.new()
	bob.name = "PendulumBob"
	bob.position = Vector3(0.0, -rod_len, 0.0)
	pivot.add_child(bob)
	_add_sphere(bob, 0.42, Vector3.ZERO, mat_brass, "GoldenSphereBob", 24)
	_add_torus(bob, 0.39, 0.46, Vector3.ZERO, mat_brass, "BobEquatorialRing")
	# Downward brass stylus tip
	var tip := MeshInstance3D.new()
	tip.name = "BobStylusTip"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.06
	cone.bottom_radius = 0.008
	cone.height = 0.34
	cone.radial_segments = 12
	tip.mesh = cone
	tip.material_override = mat_brass
	tip.position = Vector3(0.0, -0.56, 0.0)
	bob.add_child(tip)

	# Circular brass azimuth compass ring inlaid in marble floor
	var compass := Node3D.new()
	compass.name = "AzimuthCompassInlay"
	root.add_child(compass)
	_add_cyl(compass, 2.65, 0.05, Vector3(0.0, 0.025, 0.0), mat_slate, "MarbleCompassDisc", Vector3.ZERO, 32)
	_add_cyl(compass, 1.75, 0.055, Vector3(0.0, 0.028, 0.0), mat_cream, "InnerMarbleInlay", Vector3.ZERO, 32)
	_add_torus(compass, 2.42, 2.58, Vector3(0.0, 0.05, 0.0), mat_brass, "OuterAzimuthRing")
	_add_torus(compass, 1.70, 1.82, Vector3(0.0, 0.052, 0.0), mat_brass, "InnerAzimuthRing")
	_add_cyl(compass, 0.18, 0.06, Vector3(0.0, 0.035, 0.0), mat_brass, "CenterCompassMedallion", Vector3.ZERO, 16)

	# 12 azimuth degree ticks & 8 Foucault brass marker pegs
	for ti in range(12):
		var a := float(ti) * (TAU / 12.0)
		var is_cardinal := (ti % 3) == 0
		var tick_len := 0.58 if is_cardinal else 0.32
		var tick_w := 0.08 if is_cardinal else 0.045
		_add_box(compass, Vector3(tick_len, 0.025, tick_w), Vector3(cos(a) * 2.12, 0.058, sin(a) * 2.12), mat_brass, "CompassTick_%d" % ti, Vector3(0.0, -a, 0.0))
	for pi in range(8):
		var a := float(pi) * (TAU / 8.0) + (PI / 8.0)
		_add_cyl(compass, 0.028, 0.24, Vector3(cos(a) * 1.95, 0.16, sin(a) * 1.95), mat_brass, "FoucaultPeg_%d" % pi, Vector3.ZERO, 10)
	_add_collider(compass, Vector3(5.2, 0.06, 5.2), Vector3(0.0, 0.03, 0.0), "CompassPlinthCol")

	# Warm/resonance OmniLight3D illuminating bob & marble compass
	var omni := OmniLight3D.new()
	omni.name = "PendulumResonanceLight"
	omni.position = Vector3(0.0, minf(span_h - 1.2, 3.2), 0.0)
	omni.light_color = Color("ffb35c")
	omni.light_energy = 2.6
	omni.omni_range = 14.0
	omni.omni_attenuation = 1.4
	root.add_child(omni)

	return {
		"root": root,
		"pivot": pivot,
		"bob": bob,
		"oculus": oculus,
		"compass": compass,
		"light": omni,
	}


# ---------------------------------------------------------------------------
# 7. Hearth Alcove Builder (P-02 Warm Brass-Bordered Marble Hearth)
# ---------------------------------------------------------------------------

static func build_hearth_alcove(parent: Node, pos: Vector3, yaw: float) -> void:
	if parent == null:
		return
	var root := Node3D.new()
	root.name = "HearthAlcove"
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)

	var mat_slate := _mat("slate_honed")
	var mat_brass := _mat("brass_antique")
	var mat_iron := _mat("iron_wrought")
	var mat_walnut := _mat("walnut_varnish")
	var mat_ember := _mat_emissive("hearth_ember", Color("ff6b1a"), 3.2)

	# Raised marble hearth slab (2.6m x 1.4m x 0.14m) with Layer-1 collider
	var slab_w := 2.6
	var slab_d := 1.4
	var slab_h := 0.14
	_add_box(root, Vector3(slab_w, slab_h, slab_d), Vector3(0.0, slab_h * 0.5, 0.15), mat_slate, "MarbleHearthSlab")
	_add_collider(root, Vector3(slab_w, slab_h, slab_d), Vector3(0.0, slab_h * 0.5, 0.15), "HearthSlabCol")

	# Beveled brass border (P-02 safety threshold)
	var b_y := slab_h + 0.015
	_add_box(root, Vector3(slab_w + 0.10, 0.045, 0.08), Vector3(0.0, b_y, 0.15 + slab_d * 0.5), mat_brass, "BrassBorderFront")
	_add_box(root, Vector3(slab_w + 0.10, 0.045, 0.08), Vector3(0.0, b_y, 0.15 - slab_d * 0.5), mat_brass, "BrassBorderBack")
	_add_box(root, Vector3(0.08, 0.045, slab_d + 0.08), Vector3(-slab_w * 0.5, b_y, 0.15), mat_brass, "BrassBorderLeft")
	_add_box(root, Vector3(0.08, 0.045, slab_d + 0.08), Vector3(slab_w * 0.5, b_y, 0.15), mat_brass, "BrassBorderRight")

	# Walnut mantelpiece surround & honed-slate fireback
	_add_box(root, Vector3(1.85, 1.55, 0.28), Vector3(0.0, slab_h + 0.775, -0.36), mat_slate, "FirebackWall")
	for side: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.26, 1.48, 0.44), Vector3(side * 0.88, slab_h + 0.74, -0.22), mat_walnut, "MantelPier")
		_add_box(root, Vector3(0.18, 0.24, 0.24), Vector3(side * 0.88, slab_h + 1.38, -0.04), mat_brass, "MantelCorbel")
	_add_box(root, Vector3(2.26, 0.14, 0.52), Vector3(0.0, slab_h + 1.54, -0.18), mat_walnut, "MantelShelf")
	_add_box(root, Vector3(1.52, 0.06, 0.12), Vector3(0.0, slab_h + 1.24, -0.02), mat_brass, "FireboxLintel")

	# Wrought-iron stove/firebox body, grate bars, and chimney flue
	_add_box(root, Vector3(1.20, 0.12, 0.62), Vector3(0.0, slab_h + 0.06, -0.10), mat_iron, "IronStoveBase")
	_add_box(root, Vector3(1.16, 0.28, 0.56), Vector3(0.0, slab_h + 1.02, -0.12), mat_iron, "IronStoveHood")
	for gi in range(6):
		var gx := -0.45 + float(gi) * 0.18
		_add_cyl(root, 0.018, 0.44, Vector3(gx, slab_h + 0.34, 0.18), mat_iron, "GrateBar_%d" % gi, Vector3.ZERO, 8)
	_add_box(root, Vector3(1.04, 0.05, 0.05), Vector3(0.0, slab_h + 0.54, 0.18), mat_brass, "GrateTopRail")

	# Rising wrought-iron chimney flue capped cleanly at 3.26m beam bottom + brass ceiling escutcheon
	_add_cyl(root, 0.22, 1.98, Vector3(0.0, slab_h + 2.13, -0.20), mat_iron, "ChimneyFlue", Vector3.ZERO, 16)
	_add_cyl(root, 0.32, 0.07, Vector3(0.0, 3.24, -0.20), mat_brass, "FlueCeilingEscutcheon", Vector3.ZERO, 18)
	for cy: float in [slab_h + 1.66, slab_h + 2.30, 3.16]:
		_add_cyl(root, 0.255, 0.07, Vector3(0.0, cy, -0.20), mat_brass, "FlueCollar", Vector3.ZERO, 16)

	# Layered glowing coal bed, charred logs & warm flame tongues
	var mat_coal := _mat_emissive("hearth_coal_bed", Color("ff4b14"), 2.4)
	var mat_flame := _mat_emissive("hearth_flame_tip", Color("ffaa3b"), 3.8)
	_add_box(root, Vector3(0.80, 0.09, 0.36), Vector3(0.0, slab_h + 0.14, -0.04), mat_coal, "GlowingCoalBed")
	_add_cyl(root, 0.07, 0.62, Vector3(-0.08, slab_h + 0.26, -0.02), mat_slate, "CharredLogA", Vector3(0.18, 0.25, 1.38), 10)
	_add_cyl(root, 0.065, 0.58, Vector3(0.10, slab_h + 0.24, 0.02), mat_slate, "CharredLogB", Vector3(-0.15, -0.30, 1.72), 10)
	_add_box(root, Vector3(0.16, 0.32, 0.12), Vector3(-0.14, slab_h + 0.36, -0.02), mat_flame, "FlameTongueL", Vector3(0.0, 0.3, 0.14))
	_add_box(root, Vector3(0.20, 0.42, 0.14), Vector3(0.02, slab_h + 0.42, -0.04), mat_flame, "FlameTongueC", Vector3(0.0, -0.2, -0.08))
	_add_box(root, Vector3(0.14, 0.28, 0.11), Vector3(0.18, slab_h + 0.34, -0.01), mat_flame, "FlameTongueR", Vector3(0.0, 0.4, -0.15))

	# Solid Layer-1 collider for fireplace/stove mass
	_add_collider(root, Vector3(2.10, 1.70, 0.72), Vector3(0.0, slab_h + 0.85, -0.18), "HearthMantelCol")

	# Warm 2400K OmniLight3D (Liftside Chamber warm hearth sanctuary pool)
	var fire_light := OmniLight3D.new()
	fire_light.name = "HearthFireLight"
	fire_light.position = Vector3(0.0, slab_h + 0.56, 0.42)
	fire_light.light_color = Color("ff8c38")
	fire_light.light_energy = 2.8
	fire_light.omni_range = 8.5
	fire_light.omni_attenuation = 1.8
	root.add_child(fire_light)


# ---------------------------------------------------------------------------
# 8. Ornate Brass Gas Lantern / Wall Sconce Lighting Fixture
# ---------------------------------------------------------------------------

static func build_lighting_fixture(
	parent: Node,
	pos: Vector3,
	polarity: String,
	ceiling_mount: bool = true
) -> OmniLight3D:
	var root := Node3D.new()
	root.name = "GasLantern_%s" % polarity if ceiling_mount else "WallSconce_%s" % polarity
	root.position = pos
	if parent != null:
		parent.add_child(root)

	var col := _polarity_color(polarity)
	var mat_brass := _mat("brass_antique")
	var mat_iron := _mat("iron_wrought")
	var mat_walnut := _mat("walnut_varnish")
	var mat_bulb := _mat_emissive("bulb_%s" % polarity.to_lower(), col, 3.6)

	var light_offset := Vector3.ZERO

	if ceiling_mount:
		# Stepped brass ceiling canopy & hanging downrod
		_add_cyl(root, 0.18, 0.06, Vector3(0.0, -0.03, 0.0), mat_brass, "CeilingCanopy", Vector3.ZERO, 16)
		_add_cyl(root, 0.024, 0.56, Vector3(0.0, -0.34, 0.0), mat_brass, "HangingRod", Vector3.ZERO, 10)
		_add_sphere(root, 0.05, Vector3(0.0, -0.34, 0.0), mat_brass, "RodCoupling", 10)
		# Flared brass lantern crown cap & lower finial
		_add_cyl(root, 0.22, 0.07, Vector3(0.0, -0.64, 0.0), mat_brass, "LanternCrown", Vector3.ZERO, 16)
		_add_torus(root, 0.16, 0.20, Vector3(0.0, -0.82, 0.0), mat_iron, "CageGuardRing")
		_add_cyl(root, 0.10, 0.05, Vector3(0.0, -1.00, 0.0), mat_brass, "LanternBaseCap", Vector3.ZERO, 12)
		_add_sphere(root, 0.045, Vector3(0.0, -1.06, 0.0), mat_brass, "LanternFinial", 10)
		# 4 wrought-iron cage ribs
		for ci in range(4):
			var a := float(ci) * (PI * 0.5)
			_add_cyl(root, 0.014, 0.36, Vector3(cos(a) * 0.17, -0.82, sin(a) * 0.17), mat_iron, "CageRib_%d" % ci, Vector3.ZERO, 8)
		# Glowing glass bulb
		_add_sphere(root, 0.125, Vector3(0.0, -0.82, 0.0), mat_bulb, "GlowingBulb", 16)
		light_offset = Vector3(0.0, -0.84, 0.0)
	else:
		# Ornate wall sconce: walnut/brass backplate, brass arm, drip cup, caged bulb
		_add_box(root, Vector3(0.18, 0.34, 0.04), Vector3(0.0, 0.0, 0.02), mat_walnut, "SconceBackplate")
		_add_box(root, Vector3(0.12, 0.26, 0.05), Vector3(0.0, 0.0, 0.03), mat_brass, "SconceBrassPlate")
		_add_cyl(root, 0.022, 0.26, Vector3(0.0, -0.02, 0.16), mat_brass, "SconceArm", Vector3(PI * 0.5, 0.0, 0.0), 10)
		_add_cyl(root, 0.09, 0.04, Vector3(0.0, 0.02, 0.27), mat_brass, "SconceDripCup", Vector3.ZERO, 12)
		_add_torus(root, 0.09, 0.11, Vector3(0.0, 0.14, 0.27), mat_iron, "SconceCageRing")
		_add_sphere(root, 0.085, Vector3(0.0, 0.13, 0.27), mat_bulb, "SconceBulb", 14)
		light_offset = Vector3(0.0, 0.15, 0.32)

	var omni := OmniLight3D.new()
	omni.name = "FixtureOmniLight"
	omni.position = light_offset
	omni.light_color = col
	omni.light_energy = 2.1 if ceiling_mount else 1.5
	omni.omni_range = 11.5 if ceiling_mount else 8.5
	omni.omni_attenuation = 1.5
	root.add_child(omni)
	return omni


# ---------------------------------------------------------------------------
# 9. Polished 1900 & Stormveil/Leyndell Architectural Detail Builders
# ---------------------------------------------------------------------------

static func _add_pressure_gauge(parent: Node3D, pos: Vector3, rot: Vector3) -> void:
	var g := Node3D.new()
	g.name = "BrassPressureGauge"
	g.position = pos
	g.rotation = rot
	parent.add_child(g)
	var mat_brass := _mat("brass_antique")
	var mat_iron := _mat("iron_wrought")
	var mat_dial := _mat_emissive("gauge_dial", Color("e8dfc5"), 0.55)
	var mat_needle := _mat("leather_oxblood")
	_add_cyl(g, 0.022, 0.18, Vector3(0.0, -0.14, -0.06), mat_brass, "SiphonStem", Vector3(0.35, 0.0, 0.0), 8)
	_add_cyl(g, 0.14, 0.07, Vector3.ZERO, mat_brass, "GaugeCase", Vector3(PI * 0.5, 0.0, 0.0), 16)
	_add_cyl(g, 0.115, 0.015, Vector3(0.0, 0.0, 0.035), mat_dial, "GaugeDial", Vector3(PI * 0.5, 0.0, 0.0), 16)
	_add_box(g, Vector3(0.014, 0.095, 0.01), Vector3(0.02, 0.02, 0.046), mat_needle, "GaugeNeedle", Vector3(0.0, 0.0, -0.65))
	_add_torus(g, 0.11, 0.145, Vector3(0.0, 0.0, 0.04), mat_iron, "GaugeBezel", Vector3(PI * 0.5, 0.0, 0.0))


static func _add_aux_steam_lines(parent: Node3D, seg_len: float, main_r: float) -> void:
	var mat_brass := _mat("brass_antique")
	var mat_iron := _mat_b1_pipe_iron()
	var z_off := main_r + 0.14
	_add_cyl(parent, 0.075, seg_len, Vector3(0.0, -0.22, z_off), mat_brass, "AuxCopperSteam", Vector3(0.0, 0.0, PI * 0.5), 10)
	_add_cyl(parent, 0.055, seg_len, Vector3(0.0, -0.42, z_off - 0.04), mat_iron, "AuxCondensateLine", Vector3(0.0, 0.0, PI * 0.5), 10)
	for bx: float in [-2.0, 0.0, 2.0]:
		_add_box(parent, Vector3(0.08, 0.36, 0.20), Vector3(bx, -0.32, z_off - 0.05), mat_iron, "AuxClamp")
	_add_cyl(parent, 0.04, 0.28, Vector3(1.15, -0.06, z_off), mat_brass, "SteamBleedNozzle", Vector3(0.4, 0.0, 0.0), 8)


static func _add_pipe_hanger_straps(parent: Node3D, seg_len: float, main_r: float, ceil_clearance: float) -> void:
	var mat_iron := _mat_b1_pipe_iron()
	var rod_h := maxf(0.4, ceil_clearance)
	for hx: float in [-seg_len * 0.32, seg_len * 0.32]:
		_add_torus(parent, main_r - 0.02, main_r + 0.06, Vector3(hx, 0.0, 0.0), mat_iron, "HangerRing", Vector3(0.0, 0.0, PI * 0.5))
		for side: float in [-1.0, 1.0]:
			_add_cyl(parent, 0.028, rod_h, Vector3(hx, rod_h * 0.5, side * (main_r + 0.04)), mat_iron, "HangerRod", Vector3.ZERO, 8)


static func build_b1_vault_ceiling(parent: Node, center: Vector3, size_xz: Vector2) -> void:
	var root := Node3D.new()
	root.name = "B1IndustrialVaultCeiling"
	root.position = center
	parent.add_child(root)
	var mat_stone := _mat_b1_stone()
	var mat_iron := _mat_b1_pipe_iron()
	_add_box(root, Vector3(size_xz.x, 0.10, size_xz.y), Vector3(0.0, -0.05, 0.0), mat_stone, "VaultSlab")
	for bx: float in [-size_xz.x * 0.33, 0.0, size_xz.x * 0.33]:
		_add_box(root, Vector3(0.18, 0.28, size_xz.y), Vector3(bx, -0.20, 0.0), mat_iron, "IBeamZ")
	for bz: float in [-size_xz.y * 0.33, size_xz.y * 0.33]:
		_add_box(root, Vector3(size_xz.x, 0.22, 0.16), Vector3(0.0, -0.18, bz), mat_iron, "IBeamX")


static func build_bordered_rug(parent: Node, center: Vector3, size_xz: Vector2) -> void:
	var root := Node3D.new()
	root.name = "BelleEpoqueRug"
	root.position = center
	parent.add_child(root)
	var mat_carpet := _mat("leather_oxblood")
	var mat_border := _mat("walnut_varnish")
	var mat_brass := _mat("brass_antique")
	var sx := size_xz.x
	var sz := size_xz.y
	_add_box(root, Vector3(sx, 0.016, sz), Vector3(0.0, 0.008, 0.0), mat_border, "RugOuterBorder")
	_add_box(root, Vector3(maxf(0.4, sx - 0.36), 0.022, maxf(0.4, sz - 0.36)), Vector3(0.0, 0.011, 0.0), mat_carpet, "RugField")
	var gx := maxf(0.3, sx - 0.56)
	var gz := maxf(0.3, sz - 0.56)
	_add_box(root, Vector3(gx, 0.025, 0.04), Vector3(0.0, 0.013, gz * 0.5), mat_brass, "TrimN")
	_add_box(root, Vector3(gx, 0.025, 0.04), Vector3(0.0, 0.013, -gz * 0.5), mat_brass, "TrimS")
	_add_box(root, Vector3(0.04, 0.025, gz), Vector3(gx * 0.5, 0.013, 0.0), mat_brass, "TrimE")
	_add_box(root, Vector3(0.04, 0.025, gz), Vector3(-gx * 0.5, 0.013, 0.0), mat_brass, "TrimW")


static func build_cast_iron_column(parent: Node, base_pos: Vector3, height: float) -> void:
	var root := Node3D.new()
	root.name = "CastIronColumn"
	root.position = base_pos
	parent.add_child(root)
	var mat_slate := _mat("slate_honed")
	var mat_iron := _mat("iron_wrought")
	var mat_brass := _mat("brass_antique")
	_add_box(root, Vector3(0.56, 0.36, 0.56), Vector3(0.0, 0.18, 0.0), mat_slate, "PlinthBase")
	_add_cyl(root, 0.24, 0.42, Vector3(0.0, 0.57, 0.0), mat_iron, "BasePedestal", Vector3.ZERO, 8)
	_add_torus(root, 0.19, 0.25, Vector3(0.0, 0.78, 0.0), mat_brass, "BaseBrassRing")
	var shaft_h := maxf(1.0, height - 1.15)
	var shaft_y := 0.78 + shaft_h * 0.5
	_add_cyl(root, 0.17, shaft_h, Vector3(0.0, shaft_y, 0.0), mat_iron, "IronShaft", Vector3.ZERO, 12)
	var cap_y := height - 0.36
	_add_torus(root, 0.18, 0.26, Vector3(0.0, cap_y, 0.0), mat_brass, "CapitalRing")
	_add_box(root, Vector3(0.52, 0.14, 0.52), Vector3(0.0, height - 0.22, 0.0), mat_iron, "Abacus")
	for di in range(4):
		var a := float(di) * (PI * 0.5)
		var dir := Vector3(cos(a), 0.0, sin(a))
		_add_box(root, Vector3(0.95, 0.09, 0.08), dir * 0.52 + Vector3(0.0, height - 0.62, 0.0), mat_iron, "CorbelBrace_%d" % di, Vector3(0.0, -a, 0.62))
		_add_torus(root, 0.12, 0.16, dir * 0.42 + Vector3(0.0, height - 0.48, 0.0), mat_brass, "CorbelScroll_%d" % di, Vector3(PI * 0.5, -a, 0.0))
	_add_collider(root, Vector3(0.54, height, 0.54), Vector3(0.0, height * 0.5, 0.0), "ColumnCol")


static func build_gatehouse_overhang_gallery(parent: Node, center_x: float, edge_z: float, span_w: float, deck_y: float) -> void:
	var root := Node3D.new()
	root.name = "F2OverhangGallery"
	root.position = Vector3(center_x, deck_y, edge_z)
	parent.add_child(root)
	var mat_iron := _mat("iron_wrought")
	var mat_walnut := _mat("walnut_varnish")
	var mat_brass := _mat("brass_antique")
	_add_box(root, Vector3(span_w, 0.36, 0.42), Vector3(0.0, -0.22, 0.0), mat_iron, "OverhangMainGirder")
	_add_box(root, Vector3(span_w, 0.06, 0.50), Vector3(0.0, -0.40, 0.0), mat_brass, "GirderBottomFlange")
	_add_box(root, Vector3(span_w, 0.09, 0.54), Vector3(0.0, -0.02, 0.0), mat_walnut, "OverhangCornice")
	var corbel_n := int(floor(span_w / 1.5))
	for i in range(corbel_n + 1):
		var cx := -span_w * 0.5 + 0.4 + (span_w - 0.8) * (float(i) / float(maxi(1, corbel_n)))
		_add_box(root, Vector3(0.14, 0.58, 0.72), Vector3(cx, -0.52, 0.22), mat_iron, "OverhangCorbel_%d" % i, Vector3(0.32, 0.0, 0.0))
		_add_cyl(root, 0.035, 0.16, Vector3(cx, -0.22, -0.22), mat_brass, "GirderRivet_%d" % i, Vector3(PI * 0.5, 0.0, 0.0), 8)
	for lx: float in [-span_w * 0.3, 0.0, span_w * 0.3]:
		var uplight := OmniLight3D.new()
		uplight.position = Vector3(lx, -0.55, -0.35)
		uplight.light_color = Color("ffb866")
		uplight.light_energy = 1.2
		uplight.omni_range = 6.5
		root.add_child(uplight)


static func build_orsay_skylight_ceiling(parent: Node, center: Vector3, size_xz: Vector2, is_skylight_bay: bool) -> void:
	var root := Node3D.new()
	root.name = "OrsaySkylightCeiling"
	root.position = center
	parent.add_child(root)
	var mat_iron := _mat("iron_wrought")
	var mat_brass := _mat("brass_antique")
	var mat_plaster := _mat("linen_cream")
	var mat_skyglass := _mat_emissive("orsay_skylight_glass", Color("e5c58e"), 0.58)
	var sx := size_xz.x
	var sz := size_xz.y
	_add_box(root, Vector3(sx, 0.06, sz), Vector3(0.0, -0.16, 0.0), mat_plaster, "CeilingSoffit")
	for bx: float in [-sx * 0.5 + 0.14, 0.0, sx * 0.5 - 0.14]:
		_add_box(root, Vector3(0.22, 0.22, sz), Vector3(bx, -0.26, 0.0), mat_iron, "IronRibZ")
		_add_box(root, Vector3(0.08, 0.04, sz), Vector3(bx, -0.38, 0.0), mat_brass, "BrassRibTrimZ")
	for bz: float in [-sz * 0.5 + 0.14, 0.0, sz * 0.5 - 0.14]:
		_add_box(root, Vector3(sx, 0.22, 0.22), Vector3(0.0, -0.26, bz), mat_iron, "IronRibX")
		_add_box(root, Vector3(sx, 0.04, 0.08), Vector3(0.0, -0.38, bz), mat_brass, "BrassRibTrimX")
	if is_skylight_bay:
		for qx: float in [-sx * 0.25, sx * 0.25]:
			for qz: float in [-sz * 0.25, sz * 0.25]:
				var gw := sx * 0.5 - 0.42
				var gd := sz * 0.5 - 0.42
				_add_box(root, Vector3(gw, 0.04, gd), Vector3(qx, -0.19, qz), mat_skyglass, "SkylightPane")
				for m in range(-1, 2):
					_add_box(root, Vector3(0.065, 0.07, gd), Vector3(qx + float(m) * (gw * 0.28), -0.22, qz), mat_iron, "MullionZ")
					_add_box(root, Vector3(gw, 0.07, 0.065), Vector3(qx, -0.22, qz + float(m) * (gd * 0.28)), mat_iron, "MullionX")


static func build_luggage_trolley(parent: Node, pos: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.name = "LuggageTrolley1900"
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	var mat_brass := _mat("brass_antique")
	var mat_iron := _mat("iron_wrought")
	var mat_carpet := _mat("leather_oxblood")
	var mat_oak := _mat("oak_aged")
	var mat_walnut := _mat("walnut_varnish")
	_add_box(root, Vector3(1.15, 0.08, 0.68), Vector3(0.0, 0.20, 0.0), mat_carpet, "TrolleyDeck")
	_add_box(root, Vector3(1.20, 0.09, 0.72), Vector3(0.0, 0.18, 0.0), mat_brass, "TrolleyRim")
	for wx: float in [-0.42, 0.42]:
		for wz: float in [-0.26, 0.26]:
			_add_cyl(root, 0.09, 0.05, Vector3(wx, 0.09, wz), mat_iron, "Wheel", Vector3(PI * 0.5, 0.0, 0.0), 12)
	for sx: float in [-0.52, 0.52]:
		for sz: float in [-0.28, 0.28]:
			_add_cyl(root, 0.022, 1.55, Vector3(sx, 0.98, sz), mat_brass, "CagePost", Vector3.ZERO, 8)
		_add_box(root, Vector3(0.04, 0.04, 0.60), Vector3(sx, 1.75, 0.0), mat_brass, "EndBar")
	_add_cyl(root, 0.025, 1.08, Vector3(0.0, 1.78, 0.0), mat_brass, "HangingRail", Vector3(0.0, 0.0, PI * 0.5), 10)
	_add_sphere(root, 0.055, Vector3(0.0, 1.86, 0.0), mat_brass, "CrownFinial", 10)
	_add_box(root, Vector3(0.76, 0.34, 0.48), Vector3(-0.06, 0.41, 0.0), mat_walnut, "TrunkLower")
	_add_box(root, Vector3(0.78, 0.04, 0.50), Vector3(-0.06, 0.41, 0.0), mat_brass, "TrunkStrap")
	_add_box(root, Vector3(0.56, 0.24, 0.38), Vector3(0.06, 0.70, -0.02), mat_oak, "SuitcaseUpper", Vector3(0.0, 0.18, 0.0))
	_add_collider(root, Vector3(1.22, 1.85, 0.74), Vector3(0.0, 0.925, 0.0), "TrolleyCol")


static func _build_roof_parapet_span(root: Node3D, length: float, height: float) -> void:
	var mat_slate := _mat("slate_honed")
	var mat_iron := _mat("iron_wrought")
	var mat_brass := _mat("brass_antique")
	var wall_h := minf(0.62, height * 0.68)
	_add_box(root, Vector3(length, wall_h, WALL_THICKNESS), Vector3(0.0, wall_h * 0.5, 0.0), mat_slate, "ParapetWall")
	_add_box(root, Vector3(length + 0.06, 0.07, WALL_THICKNESS + 0.08), Vector3(0.0, wall_h + 0.035, 0.0), mat_brass, "ParapetCoping")
	var rail_h := maxf(0.20, height - wall_h)
	var rail_top := wall_h + rail_h
	_add_box(root, Vector3(length, 0.06, 0.08), Vector3(0.0, rail_top, 0.0), mat_iron, "ParapetTopRail")
	var n_posts := maxi(3, int(round(length / 1.5)) + 1)
	for i in range(n_posts):
		var px := -length * 0.5 + length * (float(i) / float(n_posts - 1))
		_add_box(root, Vector3(0.18, height + 0.08, WALL_THICKNESS + 0.06), Vector3(px, (height + 0.08) * 0.5, 0.0), mat_slate, "MerlonPier_%d" % i)
		_add_sphere(root, 0.065, Vector3(px, height + 0.14, 0.0), mat_brass, "MerlonFinial_%d" % i, 8)
	_add_collider(root, Vector3(length, height, WALL_THICKNESS), Vector3(0.0, height * 0.5, 0.0), "ParapetCol")


static func build_lgap_floor_drop(parent: Node, cell_origin_xz: Vector2, floor_y: float, cell_size: float = 6.0) -> void:
	var root := Node3D.new()
	root.name = "LGapFloorDropWell"
	root.position = Vector3(cell_origin_xz.x, floor_y, cell_origin_xz.y)
	parent.add_child(root)
	var mat_oak := _mat("oak_aged")
	var mat_slate := _mat("slate_honed")
	var mat_walnut := _mat("walnut_varnish")
	var mat_brass := _mat("brass_antique")
	var mat_plaster := _mat("linen_cream")
	# North walkable arm (x: 0..6, z: 0..2.4)
	_add_box(root, Vector3(cell_size, 0.16, 2.4), Vector3(cell_size * 0.5, -0.08, 1.2), mat_oak, "NorthWalkArm")
	_add_collider(root, Vector3(cell_size, 0.16, 2.4), Vector3(cell_size * 0.5, -0.08, 1.2), "NorthWalkCol")
	# East walkable arm (x: 3.8..6.0, z: 2.4..6.0) -> leaves SW 3.6m x 3.4m OPEN DROP WELL!
	_add_box(root, Vector3(2.2, 0.16, 3.6), Vector3(4.9, -0.08, 4.2), mat_oak, "EastWalkArm")
	_add_collider(root, Vector3(2.2, 0.16, 3.6), Vector3(4.9, -0.08, 4.2), "EastWalkCol")
	# Drop curb & brass rim framing the open drop well (Stormveil 14:00 asymmetric L-gap cue)
	_add_box(root, Vector3(3.8, LGAP_CURB_H, 0.22), Vector3(1.9, LGAP_CURB_H * 0.5, 2.4), mat_slate, "DropCurbNorth")
	_add_box(root, Vector3(3.84, 0.05, 0.26), Vector3(1.9, LGAP_CURB_H + 0.025, 2.4), mat_brass, "DropCurbTrimN")
	_add_box(root, Vector3(0.22, LGAP_CURB_H, 3.6), Vector3(3.8, LGAP_CURB_H * 0.5, 4.2), mat_slate, "DropCurbEast")
	_add_box(root, Vector3(0.26, 0.05, 3.64), Vector3(3.8, LGAP_CURB_H + 0.025, 4.2), mat_brass, "DropCurbTrimE")
	# Narrowed & west-offset L-gap wing wall (clear of drop well & rug sightline)
	_add_box(root, Vector3(0.72, 1.10, 0.28), Vector3(0.55, 0.55, 2.4), mat_walnut, "LGapWingWainscot")
	_add_box(root, Vector3(0.76, 0.06, 0.32), Vector3(0.55, 1.13, 2.4), mat_brass, "LGapWingBelt")
	_add_box(root, Vector3(0.72, 0.72, 0.24), Vector3(0.55, 1.52, 2.4), mat_slate, "LGapWingUpper")
	_add_box(root, Vector3(0.78, 0.08, 0.32), Vector3(0.55, 1.92, 2.4), mat_brass, "LGapWingCap")
	_add_collider(root, Vector3(0.72, 1.96, 0.28), Vector3(0.55, 0.98, 2.4), "LGapWingCol")


static func build_roof_skylight_truss(parent: Node, center: Vector3, size_xz: Vector2, ceil_y: float) -> void:
	var root := Node3D.new()
	root.name = "RoofSkylightTruss"
	root.position = Vector3(center.x, ceil_y, center.z)
	parent.add_child(root)
	var mat_iron := _mat("iron_wrought")
	var mat_brass := _mat("brass_antique")
	var mat_sky := _mat_emissive("roof_skylight_glass", Color("2858a8"), 0.35)
	mat_sky.albedo_color = Color("12213a")
	var sx := size_xz.x
	var sz := size_xz.y
	# Perimeter eaves & pitched wrought-iron ridge trusses
	_add_box(root, Vector3(0.32, 0.24, sz), Vector3(-sx * 0.5 + 0.16, -0.10, 0.0), mat_iron, "EaveW")
	_add_box(root, Vector3(0.32, 0.24, sz), Vector3(sx * 0.5 - 0.16, -0.10, 0.0), mat_iron, "EaveE")
	_add_box(root, Vector3(0.18, 0.22, sz), Vector3(0.0, 1.25, 0.0), mat_iron, "RidgeBeam")
	for tz: float in [-sz * 0.45, 0.0, sz * 0.45]:
		_add_box(root, Vector3(sx * 0.54, 0.12, 0.14), Vector3(-sx * 0.25, 0.62, tz), mat_iron, "RafterW", Vector3(0.0, 0.0, 0.42))
		_add_box(root, Vector3(sx * 0.54, 0.12, 0.14), Vector3(sx * 0.25, 0.62, tz), mat_iron, "RafterE", Vector3(0.0, 0.0, -0.42))
		_add_box(root, Vector3(sx - 0.4, 0.08, 0.08), Vector3(0.0, 0.08, tz), mat_brass, "TieRod")
	# Translucent moonlit skylight panes
	_add_box(root, Vector3(sx * 0.52, 0.04, sz - 0.2), Vector3(-sx * 0.25, 0.68, 0.0), mat_sky, "SkyPaneW", Vector3(0.0, 0.0, 0.42))
	_add_box(root, Vector3(sx * 0.52, 0.04, sz - 0.2), Vector3(sx * 0.25, 0.68, 0.0), mat_sky, "SkyPaneE", Vector3(0.0, 0.0, -0.42))


static func build_terrace_balcony_wall(parent: Node, a: Vector3, b: Vector3, y_low: float, y_high: float, y_top: float) -> void:
	var a_xz := Vector3(a.x, 0.0, a.z)
	var b_xz := Vector3(b.x, 0.0, b.z)
	var delta := b_xz - a_xz
	var length := delta.length()
	if length < 0.05:
		return
	var mid := (a_xz + b_xz) * 0.5
	var root := Node3D.new()
	root.name = "TerraceBalconyWall"
	root.position = Vector3(mid.x, y_low, mid.z)
	root.rotation.y = atan2(-delta.z, delta.x)
	parent.add_child(root)
	var plinth_h := maxf(0.1, y_high - y_low)
	var mat_walnut := _mat("walnut_varnish")
	var mat_brass := _mat("brass_antique")
	_build_solid_wall_span(root, -length * 0.5, length * 0.5, plinth_h, _mat("oak_aged"), true)
	_add_box(root, Vector3(length + 0.08, 0.09, WALL_THICKNESS + 0.14), Vector3(0.0, plinth_h, 0.0), mat_walnut, "TerraceLedge")
	_add_box(root, Vector3(length + 0.10, 0.035, WALL_THICKNESS + 0.16), Vector3(0.0, plinth_h + 0.055, 0.0), mat_brass, "TerraceBrassTrim")
	var rail_host := Node3D.new()
	rail_host.position = Vector3(0.0, plinth_h, 0.0)
	root.add_child(rail_host)
	_build_balcony_rail(rail_host, length, BALCONY_H)
	# Top lintel framing the open terrace view
	var total_h := y_top - y_low
	if total_h > plinth_h + BALCONY_H + 0.6:
		_add_box(root, Vector3(length, 0.34, WALL_THICKNESS + 0.06), Vector3(0.0, total_h - 0.17, 0.0), mat_walnut, "TerraceHeaderBeam")
