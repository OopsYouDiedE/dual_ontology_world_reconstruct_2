@tool
extends "res://interactables/InteractablePropBase.gd"

var _lens_mat: StandardMaterial3D


func _build_visuals() -> void:
	var base_mat := _make_mat(Color(0.22, 0.23, 0.27), 0.0, 0.45, 0.58)
	var barrel_mat := _make_mat(Color(0.30, 0.32, 0.36), 0.0, 0.65, 0.38)
	_lens_mat = _make_mat(Color(0.34, 0.37, 0.42), 0.05, 0.1, 0.22)

	_add_box(self, "Pedestal", Vector3(0.66, 0.84, 0.66), Vector3(0.0, 0.42, 0.0), base_mat, true)
	_add_cyl(self, "EmitterBarrel", 0.18, 0.24, 0.68, Vector3(0.0, 1.06, 0.08), barrel_mat, 16, Vector3(68.0, 0.0, 0.0))
	_add_cyl(self, "LensFace", 0.16, 0.16, 0.06, Vector3(0.0, 1.19, 0.40), _lens_mat, 16, Vector3(68.0, 0.0, 0.0))

	apply_visual_state("unpowered")


func apply_visual_state(state: String) -> void:
	if _lens_mat == null:
		return
	match state:
		"ready":
			_set_mat_color(_lens_mat, Color(0.95, 0.68, 0.18), 1.1)
		"active":
			_set_mat_color(_lens_mat, Color(0.16, 0.92, 0.72), 1.5)
		_:
			_set_mat_color(_lens_mat, Color(0.34, 0.37, 0.42), 0.05)
