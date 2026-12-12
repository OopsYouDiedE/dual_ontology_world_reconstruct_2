@tool
extends "res://interactables/InteractablePropBase.gd"


func _build_visuals() -> void:
	var dark_mat := _make_mat(Color(0.11, 0.11, 0.13), 0.0, 0.2, 0.36)
	var gold_mat := _make_mat(Color(0.96, 0.78, 0.22), 0.85, 0.75, 0.26)

	_add_cyl(self, "Base", 0.028, 0.036, 0.024, Vector3(0.0, 0.012, 0.0), dark_mat, 14)
	_add_torus(self, "GoldCollar", 0.020, 0.028, Vector3(0.0, 0.028, 0.0), gold_mat)
	_add_box(self, "HorseNeck", Vector3(0.026, 0.064, 0.032), Vector3(0.0, 0.060, -0.004), dark_mat, false, Vector3(14.0, 0.0, 0.0))
	_add_box(self, "HorseHead", Vector3(0.024, 0.026, 0.048), Vector3(0.0, 0.088, 0.016), dark_mat, false, Vector3(18.0, 0.0, 0.0))


func apply_visual_state(state: String) -> void:
	visible = state != "collected"
