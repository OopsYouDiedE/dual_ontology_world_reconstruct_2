@tool
extends "res://interactables/InteractablePropBase.gd"

var _parcel_mesh: MeshInstance3D


func _build_visuals() -> void:
	var base_mat := _make_mat(Color(0.24, 0.25, 0.28), 0.0, 0.4, 0.62)
	var tray_mat := _make_mat(Color(0.46, 0.40, 0.28), 0.0, 0.65, 0.42)
	var parcel_mat := _make_mat(Color(0.96, 0.76, 0.20), 1.15, 0.2, 0.32)

	_add_box(self, "TrayStand", Vector3(0.68, 0.78, 0.56), Vector3(0.0, 0.39, 0.0), base_mat, true)
	_add_box(self, "TrayDish", Vector3(0.64, 0.06, 0.52), Vector3(0.0, 0.81, 0.0), tray_mat)
	_parcel_mesh = _add_box(self, "RecoveredParcel", Vector3(0.34, 0.16, 0.26), Vector3(0.0, 0.92, 0.0), parcel_mat)


func apply_visual_state(state: String) -> void:
	if is_instance_valid(_parcel_mesh):
		_parcel_mesh.visible = state == "has_items"
