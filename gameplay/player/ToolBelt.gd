@tool
extends MeshInstance3D
## One mesh for the display and the worn belt. Origin at the pouch bottoms.
const HIDE := Color("613523")
const FLAP := Color("a35b32")
const EDGE := Color("38241e")
const BRASS := Color("e4ac55")
const THREAD := Color("e7bd83")
const LINING := Color("26474a")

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
	# Three gusseted leather cases, angled around the back of the hips.
	for i in range(-1, 2):
		var angle := i * 0.74
		_frame = Transform3D(Basis(Vector3.UP, angle), Vector3(0.183 * sin(angle), 0, 0.133 * cos(angle)))
		_case(0.142 if not i else 0.108, i)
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


func _case(width: float, index: int) -> void:
	_box(Vector3(0, 0.073, 0.034), Vector3(width, 0.146, 0.074), EDGE, 0.016)
	_box(Vector3(0, 0.073, 0.043), Vector3(width - 0.005, 0.14, 0.07), HIDE, 0.014)
	_box(Vector3(0, 0.143, 0.045), Vector3(width, 0.018, 0.083), FLAP, 0.008)
	_box(Vector3(0, 0.115, 0.081), Vector3(width, 0.07, 0.014), FLAP, 0.017)
	_box(Vector3(0, 0.085, 0.09), Vector3(0.024, 0.065, 0.009), EDGE, 0.007)
	_box(Vector3(0, 0.068, 0.097), Vector3(0.014, 0.014, 0.006), BRASS, 0.007)
	for side in [-1, 1]:
		for j in 6:
			_box(Vector3(side * (width * 0.5 - 0.012), 0.023 + j * 0.009, 0.079), Vector3(0.002, 0.005, 0.002), THREAD)
	if index == 1:
		# Open side sleeve with two marking pencils.
		for j in 2:
			var x := 0.055 + 0.013 * j
			_box(Vector3(x, 0.13 + 0.012 * j, 0.052), Vector3(0.011, 0.137, 0.011), BRASS if j else LINING)
			_box(Vector3(x, 0.194 + 0.012 * j, 0.052), Vector3(0.012, 0.01, 0.012), THREAD)
		_box(Vector3(0.062, 0.082, 0.052), Vector3(0.036, 0.093, 0.029), FLAP, 0.007)
	elif index == 0:
		_box(Vector3(0, 0.128, 0.09), Vector3(0.049, 0.018, 0.005), LINING, 0.004)
		for i in 3:
			_box(Vector3((i - 1) * 0.012, 0.128, 0.094), Vector3(0.005, 0.01, 0.003), BRASS)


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
