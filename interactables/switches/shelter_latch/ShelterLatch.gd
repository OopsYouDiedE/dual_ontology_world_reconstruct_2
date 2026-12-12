@tool
extends "res://interactables/InteractablePropBase.gd"

var _handle_root: Node3D
var _status_mat: StandardMaterial3D


func _build_visuals() -> void:
	var frame_mat := _make_mat(Color(0.24, 0.26, 0.30), 0.0, 0.65, 0.44)
	var handle_mat := _make_mat(Color(0.86, 0.72, 0.28), 0.15, 0.7, 0.32)
	_status_mat = _make_mat(Color(0.45, 0.48, 0.54), 0.15, 0.1, 0.35)

	_add_box(self, "ValveFrame", Vector3(0.30, 0.40, 0.10), Vector3(0.0, 0.0, 0.05), frame_mat)
	_add_box(self, "LockStrip", Vector3(0.22, 0.055, 0.03), Vector3(0.0, 0.13, 0.105), _status_mat)
	_handle_root = Node3D.new()
	_handle_root.name = "HandlePivot"
	_handle_root.position = Vector3(0.0, -0.04, 0.12)
	add_child(_handle_root)
	_add_box(_handle_root, "WrenchArm", Vector3(0.22, 0.055, 0.055), Vector3(0.09, 0.0, 0.0), handle_mat)


func apply_visual_state(state: String) -> void:
	if _status_mat == null:
		return
	match state:
		"ready":
			_set_mat_color(_status_mat, Color(0.20, 0.92, 0.44), 1.35)
			if is_instance_valid(_handle_root):
				_handle_root.rotation_degrees = Vector3.ZERO
		"sealed":
			_set_mat_color(_status_mat, Color(0.16, 0.86, 0.74), 1.2)
			if is_instance_valid(_handle_root):
				_handle_root.rotation_degrees = Vector3(0.0, 0.0, -90.0)
		_:
			_set_mat_color(_status_mat, Color(0.45, 0.48, 0.54), 0.15)
			if is_instance_valid(_handle_root):
				_handle_root.rotation_degrees = Vector3.ZERO
