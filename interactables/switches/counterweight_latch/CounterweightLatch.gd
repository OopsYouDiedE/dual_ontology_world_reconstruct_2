@tool
extends "res://interactables/InteractablePropBase.gd"

var _pin_mesh: MeshInstance3D
var _status_mat: StandardMaterial3D


func _build_visuals() -> void:
	var body_mat := _make_mat(Color(0.24, 0.25, 0.29), 0.0, 0.65, 0.44)
	var pin_mat := _make_mat(Color(0.84, 0.70, 0.26), 0.1, 0.7, 0.34)
	_status_mat = _make_mat(Color(0.88, 0.24, 0.20), 0.95, 0.1, 0.32)

	_add_box(self, "LatchHousing", Vector3(0.42, 0.64, 0.24), Vector3(0.0, 0.32, 0.0), body_mat, true)
	_pin_mesh = _add_box(self, "CounterweightPin", Vector3(0.09, 0.36, 0.09), Vector3(0.0, 0.54, 0.15), pin_mat)
	_add_box(self, "StateBeacon", Vector3(0.28, 0.08, 0.05), Vector3(0.0, 0.56, 0.13), _status_mat)


func apply_visual_state(state: String) -> void:
	if _status_mat == null:
		return
	match state:
		"ready":
			_set_mat_color(_status_mat, Color(0.96, 0.76, 0.16), 1.2)
			if is_instance_valid(_pin_mesh):
				_pin_mesh.position.y = 0.54
		"released":
			_set_mat_color(_status_mat, Color(0.20, 0.92, 0.44), 1.25)
			if is_instance_valid(_pin_mesh):
				_pin_mesh.position.y = 0.28
		_:
			_set_mat_color(_status_mat, Color(0.88, 0.24, 0.20), 0.95)
			if is_instance_valid(_pin_mesh):
				_pin_mesh.position.y = 0.54
