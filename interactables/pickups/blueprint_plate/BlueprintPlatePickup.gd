@tool
extends "res://interactables/InteractablePropBase.gd"

@export var accent_color: Color = Color(0.95, 0.64, 0.18):
	set(v):
		accent_color = v
		if _plate_mat != null:
			_set_mat_color(_plate_mat, accent_color, 1.05)

var _plate_root: Node3D
var _plate_mat: StandardMaterial3D


func _build_visuals() -> void:
	var ped_mat := _make_mat(Color(0.28, 0.30, 0.34), 0.0, 0.3, 0.65)
	var backing_mat := _make_mat(Color(0.54, 0.34, 0.20), 0.0, 0.72, 0.36)
	_plate_mat = _make_mat(accent_color, 1.05, 0.2, 0.28)

	_add_box(self, "Pedestal", Vector3(0.56, 0.86, 0.56), Vector3(0.0, 0.43, 0.0), ped_mat, true)
	_plate_root = Node3D.new()
	_plate_root.name = "BlueprintVisual"
	_plate_root.position = Vector3(0.0, 0.98, 0.0)
	_plate_root.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
	add_child(_plate_root)
	_add_box(_plate_root, "CopperBacking", Vector3(0.46, 0.025, 0.34), Vector3.ZERO, backing_mat)
	_add_box(_plate_root, "GlowingBlueprint", Vector3(0.40, 0.012, 0.28), Vector3(0.0, 0.016, 0.0), _plate_mat)


func apply_visual_state(state: String) -> void:
	if is_instance_valid(_plate_root):
		_plate_root.visible = state != "collected"
