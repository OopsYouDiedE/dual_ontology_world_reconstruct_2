@tool
extends "res://interactables/InteractablePropBase.gd"

var _cap_mat: StandardMaterial3D


func _build_visuals() -> void:
	var base_mat := _make_mat(Color(0.24, 0.26, 0.30), 0.0, 0.6, 0.46)
	_cap_mat = _make_mat(Color(0.94, 0.64, 0.16), 0.85, 0.4, 0.34)

	_add_box(self, "SteelBase", Vector3(0.76, 0.28, 0.46), Vector3(0.0, 0.14, 0.0), base_mat, true)
	_add_cyl(self, "CapacitorLeft", 0.14, 0.14, 0.74, Vector3(-0.18, 0.65, 0.0), _cap_mat, 16)
	_add_cyl(self, "CapacitorRight", 0.14, 0.14, 0.74, Vector3(0.18, 0.65, 0.0), _cap_mat, 16)

	apply_visual_state("idle")


func apply_visual_state(state: String) -> void:
	if _cap_mat == null:
		return
	match state:
		"charged":
			_set_mat_color(_cap_mat, Color(0.20, 0.90, 0.44), 1.35)
		_:
			_set_mat_color(_cap_mat, Color(0.94, 0.64, 0.16), 0.85)
