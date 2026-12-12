@tool
extends "res://interactables/InteractablePropBase.gd"

var _wheel_mat: StandardMaterial3D
var _installed_wheel: Node3D


func _build_visuals() -> void:
	var pipe_mat := _make_mat(Color(0.24, 0.26, 0.29), 0.0, 0.45, 0.55)
	var body_mat := _make_mat(Color(0.18, 0.19, 0.22), 0.0, 0.6, 0.48)
	_wheel_mat = _make_mat(Color(0.68, 0.14, 0.12), 0.35, 0.35, 0.42)

	_add_cyl(self, "PipeColumn", 0.14, 0.14, 2.2, Vector3(0.0, 1.1, 0.0), pipe_mat, 16)
	_add_box(self, "ValveBody", Vector3(0.42, 0.36, 0.42), Vector3(0.0, 1.05, 0.0), body_mat, true)

	_installed_wheel = Node3D.new()
	_installed_wheel.name = "InstalledWheel"
	_installed_wheel.position = Vector3(0.0, 1.05, 0.28)
	add_child(_installed_wheel)

	_add_torus(_installed_wheel, "WheelRim", 0.17, 0.23, Vector3.ZERO, _wheel_mat, Vector3(90.0, 0.0, 0.0))
	_add_box(_installed_wheel, "WheelCrossbar", Vector3(0.38, 0.05, 0.05), Vector3.ZERO, _wheel_mat)

	apply_visual_state("closed")


func apply_visual_state(state: String) -> void:
	if _wheel_mat == null:
		return
	match state:
		"open":
			_set_mat_color(_wheel_mat, Color(0.18, 0.86, 0.38), 1.15)
			if _installed_wheel != null:
				_installed_wheel.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		_:
			_set_mat_color(_wheel_mat, Color(0.68, 0.14, 0.12), 0.35)
			if _installed_wheel != null:
				_installed_wheel.rotation_degrees = Vector3.ZERO
