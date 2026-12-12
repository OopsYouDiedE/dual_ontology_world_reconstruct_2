@tool
extends "res://interactables/InteractablePropBase.gd"

var _wheel_mat: StandardMaterial3D


func _build_visuals() -> void:
	var body_mat := _make_mat(Color(0.21, 0.25, 0.29), 0.0, 0.45, 0.56)
	_wheel_mat = _make_mat(Color(0.38, 0.41, 0.45), 0.05, 0.35, 0.4)

	_add_box(self, "Pedestal", Vector3(0.54, 0.88, 0.54), Vector3(0.0, 0.44, 0.0), body_mat, true)
	_add_torus(self, "TopWheel", 0.18, 0.25, Vector3(0.0, 0.98, 0.0), _wheel_mat)

	apply_visual_state("locked")


func apply_visual_state(state: String) -> void:
	if _wheel_mat == null:
		return
	match state:
		"ready":
			_set_mat_color(_wheel_mat, Color(0.16, 0.82, 0.94), 1.15)
		"done":
			_set_mat_color(_wheel_mat, Color(0.20, 0.88, 0.42), 1.15)
		_:
			_set_mat_color(_wheel_mat, Color(0.38, 0.41, 0.45), 0.05)
