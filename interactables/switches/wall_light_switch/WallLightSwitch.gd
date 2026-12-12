@tool
extends "res://interactables/InteractablePropBase.gd"

var _toggle_mesh: MeshInstance3D
var _status_mat: StandardMaterial3D


func _build_visuals() -> void:
	var plate_mat := _make_mat(Color(0.24, 0.25, 0.28), 0.0, 0.35, 0.55)
	var toggle_mat := _make_mat(Color(0.84, 0.82, 0.76), 0.0, 0.15, 0.42)
	_status_mat = _make_mat(Color(0.22, 0.88, 0.44), 1.0, 0.1, 0.3)

	_add_box(self, "BackPlate", Vector3(0.18, 0.28, 0.04), Vector3(0.0, 0.0, 0.02), plate_mat)
	_toggle_mesh = _add_box(self, "RockerToggle", Vector3(0.06, 0.11, 0.05), Vector3(0.0, -0.02, 0.055), toggle_mat, false, Vector3(-22.0, 0.0, 0.0))
	_add_box(self, "StatusStrip", Vector3(0.13, 0.035, 0.025), Vector3(0.0, 0.095, 0.045), _status_mat)


func apply_visual_state(state: String) -> void:
	if _status_mat == null:
		return
	match state:
		"off":
			_set_mat_color(_status_mat, Color(0.92, 0.26, 0.20), 1.0)
			if is_instance_valid(_toggle_mesh):
				_toggle_mesh.rotation_degrees = Vector3(22.0, 0.0, 0.0)
		"dissolving":
			_set_mat_color(_status_mat, Color(0.96, 0.58, 0.14), 1.2)
			if is_instance_valid(_toggle_mesh):
				_toggle_mesh.rotation_degrees = Vector3(22.0, 0.0, 0.0)
		"done", "on":
			_set_mat_color(_status_mat, Color(0.20, 0.90, 0.44), 1.15)
			if is_instance_valid(_toggle_mesh):
				_toggle_mesh.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
		_:
			_set_mat_color(_status_mat, Color(0.22, 0.88, 0.44), 0.95)
