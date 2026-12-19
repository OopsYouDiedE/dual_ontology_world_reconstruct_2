@tool
extends RefCounted
## Procedural tableware, adapted from W22's primitive/strip approach (see levels/prologue_imperial_tower/README.md).
## Share one StreetAlloys surface: RGB pigment, UV2 alloy and roughness, alpha glow mask.
const GOLD := Color("ebae50")
const INK := Color("382637")
const JADE := Color("429694")
const CHINA := Color("d3eee2")
const PAPER := Color("ffb24a")
static var cache := {}
var st := SurfaceTool.new()

static func prototype(key: String) -> ArrayMesh:
	if not cache.has(key):
		var form := new()
		form.st.begin(Mesh.PRIMITIVE_TRIANGLES)
		match key:
			"Lantern": form._lantern()
			"Sprig": form._sprig()
			"FruitDish": form._dish()
			_: assert(false, "Unknown tea form: " + key)
		form.st.index()
		var mesh: ArrayMesh = form.st.commit()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mesh.surface_set_material(0, mat)
		cache[key] = mesh
	return cache[key]

static func append(target: SurfaceTool, mesh: Mesh, xf: Transform3D) -> void:
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var det := xf.basis.determinant()
	if absf(det) < 1e-6:
		return
	var a := mesh.surface_get_arrays(0)
	if a[Mesh.ARRAY_INDEX] == null:
		return
	var normals := xf.basis.inverse().transposed()
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	if det < 0.0:
		indices.reverse()
	for i in indices:
		target.set_color(a[Mesh.ARRAY_COLOR][i])
		target.set_uv2(a[Mesh.ARRAY_TEX_UV2][i])
		target.set_normal((normals * a[Mesh.ARRAY_NORMAL][i]).normalized())
		target.add_vertex(xf * a[Mesh.ARRAY_VERTEX][i])

func _pigment(tint: Color) -> void:
	st.set_color(Color(tint.srgb_to_linear(), 0.0 if tint == PAPER else 1.0))
	st.set_uv2(Vector2(0.78, 0.29) if tint == GOLD else Vector2(0.0, 0.41))

func _solid(mesh: PrimitiveMesh, p: Vector3, tint: Color, axis := Basis.IDENTITY) -> void:
	var a := mesh.get_mesh_arrays()
	_pigment(tint)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for k in range(0, idx.size(), 3):
		var i0 := idx[k]
		var i1 := idx[k + 1]
		var i2 := idx[k + 2]
		var v0 := p + axis * verts[i0]
		var v1 := p + axis * verts[i1]
		var v2 := p + axis * verts[i2]
		if (v1 - v0).cross(v2 - v0).length_squared() < 1e-16:
			continue
		st.set_normal(axis * norms[i0]); st.add_vertex(v0)
		st.set_normal(axis * norms[i1]); st.add_vertex(v1)
		st.set_normal(axis * norms[i2]); st.add_vertex(v2)

func _box(p: Vector3, size: Vector3, tint: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	_solid(box, p, tint)

func _oval(p: Vector3, radius: float, height: float, tint: Color, axis := Basis.IDENTITY) -> void:
	var oval := SphereMesh.new()
	oval.radial_segments = 10
	oval.rings = 5
	oval.radius = radius
	oval.height = height
	_solid(oval, p, tint, axis)

# Join rings without internal caps. A four-sided section gives the lantern folded eaves.
func _profile(rows: Array, colors: Array, sides := 16) -> void:
	var previous := PackedVector3Array()
	for row: Vector2 in rows:
		var ring := PackedVector3Array()
		for i in sides:
			var a := TAU * (i + 0.5) / sides
			ring.append(Vector3(row.x * cos(a), row.y, row.x * sin(a)))
		if not previous.is_empty():
			_pigment(colors.pop_front())
			for i in sides:
				var j := (i + 1) % sides
				_triangle(previous[i], previous[j], ring[i])
				_triangle(ring[i], previous[j], ring[j])
		previous = ring

func _triangle(a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1e-16:
		return
	st.set_normal(normal.normalized())
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func _lantern() -> void:
	_profile([ Vector2(.122,0), Vector2(.122,.018), Vector2(.09,.031),
		Vector2(.09,.174), Vector2(.147,.18), Vector2(.15,.188), Vector2(.092,.21),
		Vector2(.042,.25), Vector2(0,.253)], [INK, GOLD, PAPER, INK, GOLD, JADE, JADE, GOLD], 4)
	for s in [-1, 1]:
		for t in [-1, 1]:
			_box(Vector3(.066*s,.102,.066*t),Vector3(.014,.156,.014),INK)
		_box(Vector3(.065*s,.102,0),Vector3(.005,.146,.006),GOLD)
		_box(Vector3(0,.102,.065*s),Vector3(.006,.146,.005),GOLD)
	_oval(Vector3(0,.264,0), .014, .03, GOLD)

func _dish() -> void:
	_profile([Vector2(.05,0),Vector2(.052,.013),Vector2(.105,.039),
		Vector2(.104,.046),Vector2(.096,.046),Vector2(.059,.022),Vector2(0,.022)],
		[JADE, CHINA, JADE, GOLD, CHINA, CHINA])
	for i in 3:
		var p := Vector3(.039,.053,0).rotated(Vector3.UP, i*TAU/3)
		_oval(p,.032,.062,Color("f58234"))
		_oval(p + Vector3.UP*.031,.005,.005,JADE)

func _sprig() -> void:
	_profile([Vector2(.038,0),Vector2(.04,.012),Vector2(.064,.062),
		Vector2(.06,.098),Vector2(.023,.142),Vector2(.023,.18),Vector2(.029,.187),
		Vector2(.019,.187),Vector2(.016,.154),Vector2(0,.154)],
		[GOLD,JADE,CHINA,JADE,JADE,GOLD,GOLD,INK,INK])
	for i in 4:
		var start := Vector3.UP*.154
		var tip := Vector3(.084,.32+.028*i,0).rotated(Vector3.UP, i*2.4)
		var axis := Basis(Quaternion(Vector3.UP, start.direction_to(tip)))
		var twig := CylinderMesh.new()
		twig.radial_segments = 5
		twig.rings = 0
		twig.bottom_radius = .003
		twig.top_radius = .001
		twig.height = start.distance_to(tip)
		_solid(twig, start.lerp(tip,.5), INK, axis)
		for j in 5:
			_leaf(start.lerp(tip, .36 + .145*j), i*2.4 + (1.15 if j%2 else -1.15), j)
		_oval(tip,.012,.029,Color("ff8e85"))

# Adapted from w22_grove.leaf: parabolic midrib, sine width and curled edges.
# Use a closed diamond section for two-sided leaves with ordinary backface culling.
func _leaf(origin: Vector3, angle: float, rank: int) -> void:
	var forward := Vector3.RIGHT.rotated(Vector3.UP, angle)
	var lateral := forward.cross(Vector3.UP)
	var previous: Array[Vector3] = []
	for step in 6:
		var t := step / 5.0
		var mid := origin + .061 * (forward*t + Vector3.UP*(1.1*t - .68*t*t))
		var width := .014 * pow(maxf(0, sin(PI*t)), .81) * (.85 + .25*t)
		var curl := .14*sin(6*t + angle) + .084*sin(20*t)
		var edge := width * (lateral + Vector3.UP*curl)
		var row: Array[Vector3] = [mid + edge, mid + Vector3.UP*width*.23,
			mid - edge, mid - Vector3.UP*width*.08]
		if step > 0:
			for i in 4:
				_pigment(Color("95ca67") if i == rank%2 else Color("409875"))
				var j := (i+1)%4
				_triangle(previous[i], previous[j], row[i])
				_triangle(row[i], previous[j], row[j])
		previous = row
