@tool
extends "res://interactables/InteractablePropBase.gd"

var _item_root: Node3D


func _build_visuals() -> void:
	var plinth_mat := _make_mat(Color(0.26, 0.28, 0.31), 0.0, 0.3, 0.65)
	var copper_mat := _make_mat(Color(0.84, 0.44, 0.22), 0.2, 0.82, 0.28)
	var core_mat := _make_mat(Color(0.20, 0.88, 0.96), 1.25, 0.1, 0.22)

	_add_box(self, "Plinth", Vector3(0.48, 0.16, 0.48), Vector3(0.0, 0.08, 0.0), plinth_mat, true)
	_item_root = Node3D.new()
	_item_root.name = "ItemVisual"
	_item_root.position = Vector3(0.0, 0.24, 0.0)
	add_child(_item_root)
	_add_cyl(_item_root, "GlassTube", 0.048, 0.048, 0.24, Vector3.ZERO, core_mat, 14, Vector3(0.0, 0.0, 90.0))
	_add_cyl(_item_root, "CopperCapL", 0.056, 0.056, 0.065, Vector3(-0.145, 0.0, 0.0), copper_mat, 14, Vector3(0.0, 0.0, 90.0))
	_add_cyl(_item_root, "CopperCapR", 0.056, 0.056, 0.065, Vector3(0.145, 0.0, 0.0), copper_mat, 14, Vector3(0.0, 0.0, 90.0))


func apply_visual_state(state: String) -> void:
	if is_instance_valid(_item_root):
		_item_root.visible = state != "collected"
