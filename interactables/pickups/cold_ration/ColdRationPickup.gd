@tool
extends "res://interactables/InteractablePropBase.gd"


func _build_visuals() -> void:
	var tin_mat := _make_mat(Color(0.95, 0.78, 0.22), 1.1, 0.35, 0.38)
	var strap_mat := _make_mat(Color(0.22, 0.24, 0.26), 0.0, 0.5, 0.5)

	_add_box(self, "RationTin", Vector3(0.40, 0.28, 0.30), Vector3(0.0, 0.14, 0.0), tin_mat)
	_add_box(self, "SealStrap", Vector3(0.42, 0.045, 0.08), Vector3(0.0, 0.28, 0.0), strap_mat)


func apply_visual_state(state: String) -> void:
	visible = state != "collected"
