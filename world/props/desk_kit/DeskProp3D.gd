@tool
class_name DeskProp3D
extends Node3D
## A hand prop of the desk kit (note, letter, lantern, pocket watch) at true scale. It draws
## itself (internal children, never saved), publishes its examine pose and real size, and
## remembers where it lies so "put back" returns it exactly. Interaction is not built here: the
## scene gives it an AcademyInteractable child (the HUD only sees that).
## Sizes and materials: docs/design/desk-calibration-level.md §2–3.

const Mats := preload("res://world/props/desk_kit/DeskKitMaterials.gd")

## Stable id the level uses (note / letter / lantern / watch).
@export var prop_id := ""
## Distance from the eye while examined (m). 0.32 for paper per spec.
@export_range(0.12, 0.8, 0.01) var examine_distance := 0.32
## Local rotation shown to the eye at the start of an examine (degrees, applied after facing
## the camera with the prop's local +Y towards it).
@export var examine_tilt_deg := Vector3(0, 0, 0)
## True when E in the examine view takes the prop with you.
@export var takeable := true
## Mouse drag in the examine view turns the prop at most this far each way (degrees; 0 = free).
@export_range(0.0, 180.0, 1.0) var turn_limit_deg := 0.0

## Render layer 18: only the examine fill light (cull mask = this layer) lights it. A prop joins
## the layer while held up and leaves it on the desk, so the fill never touches the scene.
const EXAMINE_LAYER := 1 << 17

var taken := false
var home := Transform3D.IDENTITY
var _home_parent: Node
var _toon: Array[ShaderMaterial] = []
var _built := false
var _contact: Decal

func _ready() -> void:
	_rebuild()
	home = transform
	_home_parent = get_parent()

func _rebuild() -> void:
	for c in get_children(true):
		if c.has_meta(&"_desk_generated"):
			c.free()
	_toon.clear()
	_build()
	_built = true

## Subclasses draw here with `part()`.
func _build() -> void:
	pass

## Real-world bounding size in metres (x, y, z) — what the calibration test checks.
func true_size() -> Vector3:
	return Vector3.ZERO

func gen(n: Node, parent: Node = null) -> Node:
	n.set_meta(&"_desk_generated", true)
	(parent if parent != null else self).add_child(n, false, Node.INTERNAL_MODE_BACK)
	return n

func toon(key: String) -> ShaderMaterial:
	var m := Mats.toon(key)
	_toon.append(m)
	return m

## A mesh part with material, local position / rotation (degrees).
func part(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot_deg := Vector3.ZERO, parent: Node = null, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gen(mi, parent)
	return mi

static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func cyl(r_top: float, r_bottom: float, h: float, segments := 32) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bottom
	c.height = h
	c.radial_segments = segments
	c.rings = 1
	return c

## Surface of revolution about +Y. The radius/height profile runs from bottom to top.
## Analytic normals keep the seam smooth; poles emit one triangle per segment.
static func lathe(profile: PackedVector2Array, segments := 32) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ys := profile[0].y
	var height := maxf(profile[-1].y - ys, 0.00001)
	for i in profile.size() - 1:
		var a := profile[i]
		var b := profile[i + 1]
		var along := (b - a).normalized()
		var na := along
		var nb := along
		if i > 0:
			var before := (a - profile[i - 1]).normalized()
			if before.dot(along) > 0.55:
				na = (before + along).normalized()
		if i + 2 < profile.size():
			var after := (profile[i + 2] - b).normalized()
			if after.dot(along) > 0.55:
				nb = (along + after).normalized()
		for k in segments:
			if b.x > 0.0:
				_lathe_vertex(st, a, na, float(k) / segments, ys, height)
				_lathe_vertex(st, b, nb, float(k + 1) / segments, ys, height)
				_lathe_vertex(st, b, nb, float(k) / segments, ys, height)
			if a.x > 0.0:
				_lathe_vertex(st, a, na, float(k) / segments, ys, height)
				_lathe_vertex(st, a, na, float(k + 1) / segments, ys, height)
				_lathe_vertex(st, b, nb, float(k + 1) / segments, ys, height)
	st.index()
	return st.commit()

static func _lathe_vertex(st: SurfaceTool, p: Vector2, tangent: Vector2, u: float, y0: float, height: float) -> void:
	var a := TAU * (0.0 if u == 1.0 else u)
	var radial := Vector3(cos(a), 0, sin(a))
	st.set_normal(radial * tangent.y - Vector3.UP * tangent.x)
	st.set_uv(Vector2(u, (p.y - y0) / height))
	st.add_vertex(radial * p.x + Vector3.UP * p.y)

## Bake static copies of one mesh into a single surface for one material.
static func copies(mesh: Mesh, transforms: Array[Transform3D]) -> ArrayMesh:
	var st := SurfaceTool.new()
	for xf in transforms:
		st.append_from(mesh, 0, xf)
	return st.commit()

## A round wire / tube along `points` (radius `r`), capped at both ends.
static func tube(points: PackedVector3Array, r: float, sides := 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	var prev_side := Vector3.ZERO
	for i in points.size():
		var t := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var ref := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
		var side := t.cross(ref).normalized()
		if prev_side != Vector3.ZERO and prev_side.dot(side) < 0.0:
			side = -side
		prev_side = side
		var up := side.cross(t).normalized()
		var ring := PackedVector3Array()
		for k in sides:
			var ang := TAU * float(k) / float(sides)
			ring.append(points[i] + (side * cos(ang) + up * sin(ang)) * r)
		rings.append(ring)
	for i in rings.size() - 1:
		for k in sides:
			var k1 := (k + 1) % sides
			for v in [rings[i][k], rings[i + 1][k1], rings[i + 1][k], rings[i][k], rings[i][k1], rings[i + 1][k1]]:
				st.add_vertex(v)
	for e in [[0, true], [rings.size() - 1, false]]:
		var ring: PackedVector3Array = rings[e[0]]
		var c := points[e[0]]
		for k in sides:
			var k1 := (k + 1) % sides
			if e[1]:
				st.add_vertex(c); st.add_vertex(ring[k]); st.add_vertex(ring[k1])
			else:
				st.add_vertex(c); st.add_vertex(ring[k1]); st.add_vertex(ring[k])
	st.generate_normals()
	return st.commit()

static func torus(inner: float, outer: float, rings := 24, ring_segments := 10) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = rings
	t.ring_segments = ring_segments
	return t

## Ink writing lying on a surface (Label3D, MSDF pen face, shaded so lamp and window light it).
func writing(text: String, pos: Vector3, line_mm: float, width_m: float, align := HORIZONTAL_ALIGNMENT_LEFT, parent: Node = null, color := Color("1c2230"), font_override: Font = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font_override if font_override != null else Mats.pen_font()
	l.font_size = 64
	# pixel_size: one font pixel in metres so a line (≈1.25 em) is `line_mm` tall.
	l.pixel_size = line_mm * 0.001 / (64.0 * 1.25)
	l.width = width_m / l.pixel_size
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.line_spacing = 2.0
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Label3D starts a LEFT line at its origin (RIGHT ends there): shift so `pos` is the centre
	# of the text column.
	var shift := {HORIZONTAL_ALIGNMENT_LEFT: -0.5, HORIZONTAL_ALIGNMENT_RIGHT: 0.5}.get(align, 0.0) as float
	l.position = pos + Vector3(width_m * shift, 0, 0)
	l.rotation_degrees = Vector3(-90, 0, 0)
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gen(l, parent)
	return l

## No generated part casts a shadow (lantern body, watch): a lamp inside a prop must not throw
## the prop over the walls, and a small case near a lamp shows point-shadow acne on the desk.
static func _no_shadows(n: Node) -> void:
	for c in n.get_children(true):
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_no_shadows(c)

## Soft contact shadow under a prop whose own mesh casts none (lantern, watch): a projected
## radial-gradient decal `size` (x, z) across, a few mm deep, so it only darkens the desk under it.
func contact_shadow(size: Vector2, strength := 0.62) -> Decal:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, strength))
	g.set_color(1, Color(0, 0, 0, 0))
	g.add_point(0.45, Color(0, 0, 0, strength * 0.55))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	_contact = Decal.new()
	_contact.texture_albedo = tex
	_contact.modulate = Color(0.05, 0.06, 0.09)
	_contact.albedo_mix = 1.0
	_contact.size = Vector3(size.x, 0.024, size.y)
	# The box reaches 4 mm above the desk only: it darkens the desk, not the prop standing on it.
	_contact.position = Vector3(0, -0.008, 0)
	_contact.upper_fade = 0.2
	_contact.lower_fade = 0.2
	_contact.cull_mask = 1
	gen(_contact)
	return _contact

## The contact shadow shows only while the prop lies on the desk.
func set_contact(on: bool) -> void:
	if is_instance_valid(_contact):
		_contact.visible = on

## Join / leave the examine fill's light layer (all generated meshes, labels included).
func set_examine_layer(on: bool) -> void:
	for n in _internal_visuals(self):
		var v := n as VisualInstance3D
		if v is Decal or v is Light3D:
			continue
		v.layers = (v.layers | EXAMINE_LAYER) if on else (v.layers & ~EXAMINE_LAYER)

static func _internal_visuals(n: Node) -> Array[Node]:
	var out: Array[Node] = []
	for c in n.get_children(true):
		if c is VisualInstance3D:
			out.append(c)
		out.append_array(_internal_visuals(c))
	return out

## Warm brass rim on the soft-locked prop (0 = off).
func set_highlight(v: float) -> void:
	for m in _toon:
		m.set_shader_parameter("highlight", v)

func set_ink_bleed(v: float) -> void:
	for m in _toon:
		m.set_shader_parameter("ink_bleed_amount", v)

## World point the eye should look at (the prop's centre of interest).
func focus_point() -> Vector3:
	return global_position

## Lies where the scene put it.
func is_home() -> bool:
	return transform.is_equal_approx(home) and get_parent() == _home_parent

func put_back() -> void:
	if _home_parent != null and get_parent() != _home_parent:
		reparent(_home_parent, false)
	transform = home
	visible = true
	set_contact(true)
	set_examine_layer(false)

## Taken along: hidden (letter, watch go in a pocket); the lantern overrides this.
func take() -> void:
	taken = true
	visible = false
	set_contact(false)
	set_examine_layer(false)
