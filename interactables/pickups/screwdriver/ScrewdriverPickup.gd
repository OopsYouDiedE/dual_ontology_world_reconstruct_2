@tool
extends "res://interactables/InteractablePropBase.gd"


func _build_visuals() -> void:
	var handle_mat := _make_mat(Color(0.95, 0.48, 0.12), 0.65, 0.1, 0.42)
	var shaft_mat := _make_mat(Color(0.76, 0.80, 0.85), 0.08, 0.85, 0.26)

	_add_cyl(self, "Handle", 0.022, 0.024, 0.13, Vector3(-0.07, 0.024, 0.0), handle_mat, 12, Vector3(0.0, 0.0, 90.0))
	_add_cyl(self, "Shaft", 0.006, 0.006, 0.16, Vector3(0.075, 0.024, 0.0), shaft_mat, 10, Vector3(0.0, 0.0, 90.0))
	_add_box(self, "FlatTip", Vector3(0.026, 0.005, 0.016), Vector3(0.165, 0.024, 0.0), shaft_mat)


func apply_visual_state(state: String) -> void:
	visible = state != "collected"
