@tool
class_name VentGrilleProp
extends "res://interactables/InteractablePropBase.gd"
## Minimalist louvered vent grille cover (5 Meshes: back plate + 3 angled louvers + top status strip).
## States: "locked" (dark red), "ready" (bright yellow), "removed" (muted grey-green).

var _plate_mat: StandardMaterial3D = null
var _louver_mat: StandardMaterial3D = null
var _status_mat: StandardMaterial3D = null
var _louvers: Array[MeshInstance3D] = []


func _build_visuals() -> void:
	_plate_mat = _make_mat(Color(0.24, 0.27, 0.30), 0.0, 0.52, 0.54)
	_louver_mat = _make_mat(Color(0.36, 0.40, 0.44), 0.0, 0.58, 0.46)
	_status_mat = _make_mat(Color(0.62, 0.14, 0.14), 1.4, 0.10, 0.35)
	_louvers.clear()

	# 1. Metal back plate (with collision)
	_add_box(self, "BackPlate", Vector3(0.64, 0.44, 0.024), Vector3.ZERO, _plate_mat, true)

	# 2-4. 3 angled horizontal louver slats
	for i in range(3):
		var y_off := 0.095 - float(i) * 0.095
		var slat := _add_box(
			self,
			"Louver_%d" % i,
			Vector3(0.56, 0.052, 0.044),
			Vector3(0.0, y_off, 0.026),
			_louver_mat,
			false,
			Vector3(28.0, 0.0, 0.0)
		)
		_louvers.append(slat)

	# 5. Top status indicator bar
	_add_box(self, "StatusStrip", Vector3(0.56, 0.030, 0.018), Vector3(0.0, 0.185, 0.020), _status_mat, false)

	apply_visual_state("locked")


func apply_visual_state(state: String) -> void:
	if _plate_mat == null or _louver_mat == null or _status_mat == null:
		return
	match state:
		"locked":
			_set_mat_color(_plate_mat, Color(0.24, 0.27, 0.30), 0.0)
			_set_mat_color(_louver_mat, Color(0.36, 0.40, 0.44), 0.0)
			_set_mat_color(_status_mat, Color(0.68, 0.14, 0.14), 1.4)
			for s in _louvers:
				if is_instance_valid(s):
					s.visible = true
		"ready":
			_set_mat_color(_plate_mat, Color(0.26, 0.29, 0.32), 0.0)
			_set_mat_color(_louver_mat, Color(0.42, 0.46, 0.50), 0.0)
			_set_mat_color(_status_mat, Color(0.98, 0.82, 0.24), 1.8)
			for s in _louvers:
				if is_instance_valid(s):
					s.visible = true
		_:
			# "removed": muted grey-green, louvers hidden to show cleared state
			_set_mat_color(_plate_mat, Color(0.36, 0.44, 0.40), 0.0)
			_set_mat_color(_louver_mat, Color(0.36, 0.44, 0.40), 0.0)
			_set_mat_color(_status_mat, Color(0.42, 0.58, 0.48), 0.35)
			for s in _louvers:
				if is_instance_valid(s):
					s.visible = false
