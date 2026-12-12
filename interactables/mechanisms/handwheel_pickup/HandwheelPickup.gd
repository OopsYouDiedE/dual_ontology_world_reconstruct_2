@tool
extends "res://interactables/InteractablePropBase.gd"

var _brass_mat: StandardMaterial3D
var _wheel_root: Node3D


func _build_visuals() -> void:
	var plinth_mat := _make_mat(Color(0.24, 0.25, 0.28), 0.0, 0.25, 0.68)
	_brass_mat = _make_mat(Color(0.92, 0.72, 0.24), 0.45, 0.75, 0.28)

	_add_box(self, "Plinth", Vector3(0.56, 0.14, 0.56), Vector3(0.0, 0.07, 0.0), plinth_mat, true)

	_wheel_root = Node3D.new()
	_wheel_root.name = "WheelRoot"
	_wheel_root.position = Vector3(0.0, 0.24, 0.0)
	add_child(_wheel_root)

	_add_torus(_wheel_root, "WheelRim", 0.18, 0.24, Vector3.ZERO, _brass_mat)
	_add_box(_wheel_root, "SpokeX", Vector3(0.40, 0.04, 0.045), Vector3.ZERO, _brass_mat)
	_add_box(_wheel_root, "SpokeZ", Vector3(0.045, 0.04, 0.40), Vector3.ZERO, _brass_mat)

	apply_visual_state("available")


func apply_visual_state(state: String) -> void:
	if _wheel_root == null or _brass_mat == null:
		return
	match state:
		"collected":
			_wheel_root.visible = false
		_:
			_wheel_root.visible = true
			_set_mat_color(_brass_mat, Color(0.92, 0.72, 0.24), 0.45)
