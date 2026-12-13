@tool
extends InteractablePropBase
## Place at the near threshold. Local -Z is the direction of passage.
@export_range(2.0, 40.0, 0.25, "suffix:m") var depth_m := 6.0

func _build_visuals() -> void:
	add_to_group(&"photo_passage")
	var trim := _make_mat(Finish.valid, 0.45)
	for end in [0.0, -depth_m]:
		for side in [-1, 1]:
			_add_box(self, "Jamb", Vector3(0.12, 2.65, 0.12), Vector3(side*1.25, 1.325, end), trim)
		_add_box(self, "Header", Vector3(2.62, 0.13, 0.15), Vector3(0, 2.65, end), trim)
		_add_box(self, "Threshold", Vector3(2.6, 0.012, 0.21), Vector3(0, 0.009, end), Finish.hardware())
	for i in 3:
		for side in [-1, 1]:
			_add_box(self, "Chevron", Vector3(0.51, 0.012, 0.09), Vector3(side*0.21, 0.009, -depth_m*(i+0.5)/3), trim, false, Vector3(0, -side*32, 0))
	_add_box(self, "Lintel", Vector3(2.8, 0.24, depth_m), Vector3(0, 2.83, -depth_m*0.5), _make_mat(Finish.iron), true)

func entrance() -> Vector3:
	return to_global(Vector3.UP * 1.35)

func destination() -> Vector3:
	return to_global(Vector3(0, 0.04, -depth_m - 0.85))
