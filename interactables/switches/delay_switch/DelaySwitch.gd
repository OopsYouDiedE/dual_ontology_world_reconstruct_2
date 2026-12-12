@tool
extends "res://interactables/InteractablePropBase.gd"

var _body_mat: StandardMaterial3D
var _pull_bar: MeshInstance3D


func _build_visuals() -> void:
	_body_mat = _make_mat(Color(0.28, 0.48, 0.78), 0.55, 0.25, 0.45)
	var bar_mat := _make_mat(Color(0.92, 0.88, 0.80), 0.1, 0.5, 0.35)

	_add_box(self, "DelayBox", Vector3(0.22, 0.32, 0.09), Vector3(0.0, 0.0, 0.045), _body_mat)
	_pull_bar = _add_box(self, "PullHandle", Vector3(0.16, 0.045, 0.09), Vector3(0.0, -0.05, 0.11), bar_mat)


func apply_visual_state(state: String) -> void:
	if _body_mat == null:
		return
	match state:
		"ready":
			_set_mat_color(_body_mat, Color(0.96, 0.52, 0.12), 1.25)
		"boost":
			_set_mat_color(_body_mat, Color(0.96, 0.96, 0.86), 1.5)
		"used":
			_set_mat_color(_body_mat, Color(0.20, 0.88, 0.44), 0.95)
			if is_instance_valid(_pull_bar):
				_pull_bar.position.y = -0.11
		_:
			_set_mat_color(_body_mat, Color(0.28, 0.48, 0.78), 0.55)
			if is_instance_valid(_pull_bar):
				_pull_bar.position.y = -0.05
