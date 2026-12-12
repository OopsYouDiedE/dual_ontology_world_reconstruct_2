@tool
extends "res://interactables/InteractablePropBase.gd"

var _status_mat: StandardMaterial3D


func _build_visuals() -> void:
	var body_mat := _make_mat(Color(0.22, 0.24, 0.28), 0.0, 0.4, 0.58)
	var drum_mat := _make_mat(Color(0.32, 0.30, 0.26), 0.0, 0.65, 0.44)
	_status_mat = _make_mat(Color(0.36, 0.39, 0.43), 0.05, 0.15, 0.45)

	_add_box(self, "Pedestal", Vector3(0.76, 0.92, 0.62), Vector3(0.0, 0.46, 0.0), body_mat, true)
	_add_box(self, "ControlDeck", Vector3(0.68, 0.10, 0.44), Vector3(0.0, 0.98, 0.06), _status_mat, false, Vector3(24.0, 0.0, 0.0))
	_add_cyl(self, "WinchDrum", 0.16, 0.16, 0.72, Vector3(0.0, 1.30, -0.14), drum_mat, 16, Vector3(0.0, 0.0, 90.0))

	apply_visual_state("locked")


func apply_visual_state(state: String) -> void:
	if _status_mat == null:
		return
	match state:
		"ready":
			_set_mat_color(_status_mat, Color(0.96, 0.64, 0.14), 1.1)
		"done":
			_set_mat_color(_status_mat, Color(0.20, 0.88, 0.42), 1.1)
		_:
			_set_mat_color(_status_mat, Color(0.36, 0.39, 0.43), 0.05)
