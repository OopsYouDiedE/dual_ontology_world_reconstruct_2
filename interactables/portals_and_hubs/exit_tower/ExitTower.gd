@tool
extends "res://interactables/InteractablePropBase.gd"

var _beacon_mat: StandardMaterial3D


func _build_visuals() -> void:
	var pad_mat := _make_mat(Color(0.24, 0.26, 0.30), 0.0, 0.45, 0.58)
	_beacon_mat = _make_mat(Color(0.92, 0.22, 0.18), 1.25, 0.1, 0.25)

	_add_box(self, "LandingPad", Vector3(1.80, 0.18, 1.80), Vector3(0.0, 0.09, 0.0), pad_mat, true)
	_add_cyl(self, "ExitPowerIndicator", 0.14, 0.18, 3.60, Vector3(0.0, 1.98, 0.0), _beacon_mat, 16)
	_add_torus(self, "CrownRing", 0.34, 0.44, Vector3(0.0, 3.82, 0.0), _beacon_mat)


func apply_visual_state(state: String) -> void:
	if _beacon_mat == null:
		return
	match state:
		"powered":
			_set_mat_color(_beacon_mat, Color(0.18, 0.84, 0.96), 1.35)
		"reachable":
			_set_mat_color(_beacon_mat, Color(0.20, 0.96, 0.44), 1.6)
		_:
			_set_mat_color(_beacon_mat, Color(0.92, 0.22, 0.18), 1.25)
