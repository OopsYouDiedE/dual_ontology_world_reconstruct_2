@tool
extends "res://interactables/InteractablePropBase.gd"

var _screen_mat: StandardMaterial3D


func _build_visuals() -> void:
	var base_mat := _make_mat(Color(0.26, 0.22, 0.18), 0.0, 0.2, 0.62)
	_screen_mat = _make_mat(Color(0.18, 0.78, 0.88), 0.85, 0.1, 0.24)

	_add_box(self, "ConsoleBase", Vector3(1.16, 0.84, 0.82), Vector3(0.0, 0.42, 0.0), base_mat, true)
	_add_box(self, "MapScreen", Vector3(0.96, 0.06, 0.64), Vector3(0.0, 0.88, 0.02), _screen_mat, false, Vector3(12.0, 0.0, 0.0))


func apply_visual_state(state: String) -> void:
	if _screen_mat == null:
		return
	if state == "editing":
		_set_mat_color(_screen_mat, Color(0.32, 0.96, 0.98), 1.45)
	else:
		_set_mat_color(_screen_mat, Color(0.18, 0.78, 0.88), 0.85)
