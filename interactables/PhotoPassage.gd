@tool
extends InteractablePropBase
## Place at the near threshold. Local -Z is the direction of passage.
@export_range(2.0, 40.0, 0.25, "suffix:m") var depth_m := 6.0

var replica := false
var studio := false

func _build_visuals() -> void:
	if not replica:
		add_to_group(&"photo_passage")
	var trim := _make_mat(Finish.valid, 0.45)
	for end in [0.0, -depth_m]:
		for side in [-1, 1]:
			_add_box(self, "Jamb", Vector3(0.12, 2.65, 0.12), Vector3(side*1.25, 1.325, end), trim)
		_add_box(self, "Header", Vector3(2.62, 0.13, 0.15), Vector3(0, 2.65, end), trim)
		_add_box(self, "Threshold", Vector3(2.6, 0.012, 0.21), Vector3(0, 0.009, end), Finish.hardware())
	if studio:
		var light := OmniLight3D.new()
		light.position = Vector3(0, 2.39, -depth_m*0.5)
		light.light_color = Color("fff1d8")
		light.light_energy = 1.65
		light.omni_range = 3.0
		add_child(light)
		_add_box(self, "Light", Vector3(1.3, 0.05, 0.38), Vector3(0, 2.66, -depth_m*0.5), _make_mat(Finish.porcelain, 0.5, 0, 1.0))
		_add_box(self, "Dado", Vector3(2.56, 0.08, 0.025), Vector3(0, 1.1, 0.12-depth_m), trim)
	else:
		for i in 3:
			for side in [-1, 1]:
				_add_box(self, "Chevron", Vector3(0.51, 0.012, 0.09), Vector3(side*0.21, 0.009, -depth_m*(i+0.5)/3), trim, false, Vector3(0, -side*32, 0))
	_add_box(self, "Lintel", Vector3(2.8, 0.24, depth_m), Vector3(0, 2.83, -depth_m*0.5), _make_mat(Finish.iron), true)

func entrance() -> Vector3:
	return to_global(Vector3.UP * 1.35)
