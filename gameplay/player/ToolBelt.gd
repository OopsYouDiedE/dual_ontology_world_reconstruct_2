@tool
extends MeshInstance3D
## One mesh for the display and the worn belt. Mount indices follow the inventory hotkeys from left to right.
const HIDE := Color("613523")
const FLAP := Color("a35b32")
const EDGE := Color("38241e")
const BRASS := Color("e4ac55")
const LINING := Color("26474a")

var mounts: Array[Marker3D] = []

var _surface := SurfaceTool.new()
var _frame := Transform3D.IDENTITY


func _ready() -> void:
	set_meta(&"whitebox_preserve", true)
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_smooth_group(0xffffffff)
	# Elliptical waist band and rolled edges.
	for i in 48:
		var a := TAU * i / 48.0
		var b := TAU * (i + 1) / 48.0
		var p := Vector3(0.183 * sin(a), 0.123, 0.133 * cos(a))
		var q := Vector3(0.183 * sin(b), 0.123, 0.133 * cos(b))
		_frame = Transform3D(Basis(Vector3.UP, -atan2(q.z - p.z, q.x - p.x)), (p + q) * 0.5)
		_box(Vector3.ZERO, Vector3(p.distance_to(q) + 0.002, 0.052, 0.012), EDGE)
		_box(Vector3(0, 0, 0.005), Vector3(p.distance_to(q) + 0.002, 0.041, 0.006), HIDE)
	for i in 3:
		_build_mount(i)
	_frame = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.123, -0.14))
	for sign_x in [-1, 1]:
		_box(Vector3(0.039 * sign_x, 0, 0.007), Vector3(0.009, 0.062, 0.012), BRASS)
		_box(Vector3(0, 0.027 * sign_x, 0.007), Vector3(0.08, 0.008, 0.012), BRASS)
		_box(Vector3(0.062 * sign_x, 0, -0.001), Vector3(0.014, 0.058, 0.017), FLAP)
	_box(Vector3(-0.014, 0, 0.013), Vector3(0.059, 0.007, 0.008), BRASS)
	_surface.generate_normals()
	_surface.index()
	var leather := StandardMaterial3D.new()
	leather.vertex_color_use_as_albedo = true
	leather.vertex_color_is_srgb = true
	leather.roughness = 0.68
	_surface.set_material(leather)
	mesh = _surface.commit()
	_surface.clear()


func _build_mount(index: int) -> void:
	var angle := (index - 1) * 1.08
	var origin := Vector3(0.183 * sin(angle), 0, 0.133 * cos(angle))
	var outward := atan2(0.133 * sin(angle), 0.183 * cos(angle))
	_frame = Transform3D(Basis(Vector3.UP, outward), origin)
	# Riveted keeper and a brass D-ring folded out from the belt.
	_box(Vector3(0, 0.114, 0.01), Vector3(0.06, 0.079, 0.018), FLAP, 0.009)
	_box(Vector3(0, 0.116, 0.02), Vector3(0.045, 0.056, 0.008), EDGE, 0.006)
	for side in [-1, 1]:
		_box(Vector3(side * 0.014, 0.135, 0.026), Vector3(0.009, 0.009, 0.006), BRASS, 0.004)
	_box(Vector3(0, 0.094, 0.028), Vector3(0.078, 0.013, 0.014), BRASS, 0.005)
	_box(Vector3(0, 0.094, 0.03), Vector3(0.045, 0.018, 0.018), LINING, 0.004)
	var hinge := _frame.translated_local(Vector3(0, 0.094, 0.028)).rotated_local(Vector3.RIGHT, -0.51)
	for side in [-1, 1]:
		_frame = hinge
		_box(Vector3(side * 0.033, -0.016, 0), Vector3(0.012, 0.035, 0.012), BRASS)
	for i in 12:
		var arc := PI * (i + 0.5) / 12.0
		_frame = hinge.translated_local(Vector3(0, -0.032, 0)).rotated_local(Vector3.BACK, -arc)
		_box(Vector3(0.033, 0, 0), Vector3(0.012, 0.011, 0.012), BRASS)
	var point := Marker3D.new()
	point.name = "Mount%d" % (index + 1)
	point.transform = Transform3D(Basis(Vector3.UP, outward), hinge * (Vector3.DOWN * 0.065))
	add_child(point)
	mounts.append(point)


# Extrude a rounded rectangular outline. Winding is clockwise from outside.
func _box(center: Vector3, size: Vector3, color: Color, radius := 0.0) -> void:
	var half := size * 0.5
	var rim := PackedVector3Array()
	var depth := Vector3.BACK * half.z
	for corner in 4:
		var start := corner * PI * 0.5
		var offset := Vector3(half.x - radius, half.y - radius, 0)
		if corner in [1, 2]:
			offset.x *= -1
		if corner >= 2:
			offset.y *= -1
		for j in (4 if radius > 0 else 1):
			var angle := start + j * PI / 6.0
			var pos := center + offset + radius * Vector3(cos(angle), sin(angle), 0)
			if rim.is_empty() or not rim[-1].is_equal_approx(pos):
				rim.append(pos)
	if rim[0].is_equal_approx(rim[-1]):
		rim.remove_at(rim.size() - 1)
	_surface.set_color(color)
	for i in rim.size():
		var a := rim[i - 1]
		var b := rim[i]
		for v in [center + depth, b + depth, a + depth, center - depth, a - depth, b - depth,
				a - depth, a + depth, b + depth, a - depth, b + depth, b - depth]:
			_surface.add_vertex(_frame * v)
