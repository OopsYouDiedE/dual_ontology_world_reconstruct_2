@tool
extends StaticBody3D
## A physical utility pipe with two hangers. Local X follows the pipe.
const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
@export_range(1.5, 16.0, 0.25, "suffix:m") var span := 6.2
@export_range(0.08, 0.36, 0.01, "suffix:m") var radius := 0.19
@export_range(0.2, 6.0, 0.1, "suffix:m") var suspension := 3.1


func _ready() -> void:
	set_meta(&"whitebox_preserve", true)
	var enamel := Finish.finish(Color("286564"), 0.32, 0.45)
	var steel := Finish.finish(Finish.iron, 0.5, 0.37)
	var metal := Finish.hardware()
	_round_part(Vector3.ZERO, radius, span, enamel, true)
	for side: int in [-1, 1]:
		var end := float(side) * span * 0.5
		_round_part(Vector3.RIGHT*end, radius*1.14, 0.08, metal)
		_round_part(Vector3.RIGHT*(end+side*0.04), radius*0.86, 0.015, steel)
		var center := Vector3.RIGHT * (end - side*0.39)
		_round_part(center, radius*1.21, 0.15, steel)
		for i in [-1, 1]:
			_round_part(center + Vector3.RIGHT*i*0.082, radius*1.23, 0.025, metal)
		_round_part(center + Vector3.UP*suspension*0.5, 0.047, suspension, steel, true, false)
		_round_part(center + Vector3.UP*(suspension-0.045), 0.142, 0.09, steel, false, false)
		for i in 3:
			_round_part(center - Vector3.RIGHT*side*(0.25+i*0.11), radius+0.004, 0.038, metal)


func _round_part(at: Vector3, r: float, height: float, mat: Material, solid := false, horizontal := true) -> void:
	if r <= 0.001 or height <= 0.001:
		return
	var node := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = r
	tube.bottom_radius = r
	tube.radial_segments = 24
	tube.height = height
	node.mesh = tube
	node.material_override = mat
	node.position = at
	node.set_meta(&"whitebox_preserve", true)
	if horizontal:
		node.rotation.z = PI / 2
	add_child(node)
	if solid and (not is_inside_tree() or absf(global_transform.basis.determinant()) >= 1e-6):
		var collision := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = r
		shape.height = height
		collision.shape = shape
		collision.transform = node.transform
		add_child(collision)
