@tool
extends "res://interactables/InteractablePropBase.gd"

var _lever_mesh: MeshInstance3D
var _status_mat: StandardMaterial3D


func _build_visuals() -> void:
	var box_mat := _make_mat(Color(0.22, 0.24, 0.28), 0.0, 0.6, 0.46)
	var lever_mat := _make_mat(Color(0.86, 0.26, 0.18), 0.15, 0.25, 0.4)
	_status_mat = _make_mat(Color(0.96, 0.66, 0.16), 1.1, 0.1, 0.3)

	_add_box(self, "BreakerBox", Vector3(0.46, 0.62, 0.16), Vector3(0.0, 0.0, 0.08), box_mat, true)
	_lever_mesh = _add_box(self, "LeverHandle", Vector3(0.32, 0.06, 0.14), Vector3(0.0, 0.08, 0.20), lever_mat)
	_add_box(self, "StatusBar", Vector3(0.34, 0.055, 0.03), Vector3(0.0, 0.22, 0.165), _status_mat)


func apply_visual_state(state: String) -> void:
	if _status_mat == null:
		return
	match state:
		"on":
			_set_mat_color(_status_mat, Color(0.20, 0.90, 0.44), 1.2)
			if is_instance_valid(_lever_mesh):
				_lever_mesh.position.y = -0.10
		"blackout":
			_set_mat_color(_status_mat, Color(0.86, 0.18, 0.16), 0.9)
			if is_instance_valid(_lever_mesh):
				_lever_mesh.position.y = -0.10
		_:
			_set_mat_color(_status_mat, Color(0.96, 0.66, 0.16), 1.1)
			if is_instance_valid(_lever_mesh):
				_lever_mesh.position.y = 0.08
