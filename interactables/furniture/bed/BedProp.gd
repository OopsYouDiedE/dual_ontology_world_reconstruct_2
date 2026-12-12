@tool
class_name BedProp
extends "res://interactables/InteractablePropBase.gd"
## Minimalist single bed prop (3 Meshes: mattress + headboard + pillow).
## States: "idle" (calm grey-white), "ready" (warm yellow sleep/wake cue).

var _mattress_mat: StandardMaterial3D = null
var _pillow_mat: StandardMaterial3D = null


func _build_visuals() -> void:
	var wood_mat := _make_mat(Color(0.28, 0.18, 0.12), 0.0, 0.04, 0.72)
	_mattress_mat = _make_mat(Color(0.76, 0.77, 0.79), 0.0, 0.0, 0.86)
	_pillow_mat = _make_mat(Color(0.90, 0.90, 0.88), 0.0, 0.0, 0.84)

	# 1. Mattress main block (with collision)
	_add_box(self, "Mattress", Vector3(1.10, 0.44, 2.05), Vector3(0.0, 0.22, 0.0), _mattress_mat, true)
	# 2. Upright wooden headboard (with collision)
	_add_box(self, "Headboard", Vector3(1.14, 0.96, 0.10), Vector3(0.0, 0.48, -1.04), wood_mat, true)
	# 3. Light-colored pillow block
	_add_box(self, "Pillow", Vector3(0.68, 0.14, 0.38), Vector3(0.0, 0.51, -0.74), _pillow_mat, false)

	apply_visual_state("idle")


func apply_visual_state(state: String) -> void:
	if _mattress_mat == null or _pillow_mat == null:
		return
	match state:
		"ready":
			_set_mat_color(_mattress_mat, Color(0.88, 0.83, 0.68), 0.18)
			_set_mat_color(_pillow_mat, Color(1.0, 0.90, 0.56), 0.55)
		_:
			_set_mat_color(_mattress_mat, Color(0.76, 0.77, 0.79), 0.0)
			_set_mat_color(_pillow_mat, Color(0.90, 0.90, 0.88), 0.0)
