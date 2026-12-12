@tool
extends "res://interactables/InteractablePropBase.gd"

var _door_body: Node3D
var _status_mat: StandardMaterial3D


func _build_visuals() -> void:
	var leaf_mat := _make_mat(Color(0.24, 0.27, 0.32), 0.0, 0.45, 0.52)
	var handle_mat := _make_mat(Color(0.86, 0.74, 0.32), 0.1, 0.75, 0.3)
	_status_mat = _make_mat(Color(0.92, 0.22, 0.18), 1.15, 0.1, 0.28)

	var mi := _add_box(self, "DoorLeaf", Vector3(1.10, 2.22, 0.12), Vector3(0.0, 1.11, 0.0), leaf_mat, true)
	_door_body = mi.get_parent() as Node3D
	_add_box(_door_body, "DoorHandle", Vector3(0.06, 0.24, 0.16), Vector3(0.42, -0.04, 0.06), handle_mat)
	_add_box(self, "HeaderBeacon", Vector3(0.92, 0.10, 0.16), Vector3(0.0, 2.30, 0.0), _status_mat)


func apply_visual_state(state: String) -> void:
	if _status_mat == null:
		return
	match state:
		"unlocked":
			_set_mat_color(_status_mat, Color(0.20, 0.92, 0.44), 1.35)
			if is_instance_valid(_door_body):
				_door_body.visible = true
		"open":
			_set_mat_color(_status_mat, Color(0.18, 0.90, 0.78), 1.2)
			if is_instance_valid(_door_body):
				_door_body.visible = false
		_:
			_set_mat_color(_status_mat, Color(0.92, 0.22, 0.18), 1.15)
			if is_instance_valid(_door_body):
				_door_body.visible = true
