@tool
class_name ChessKnightPickup
extends "res://interactables/InteractablePropBase.gd"


func _init() -> void:
	prop_material = &"stone"
	enable_hover_lift = true
	action_id = "collect_knight"
	title_zh = "黑马棋子"
	title_en = "Black knight"
	verb_zh = "拾取"
	verb_en = "Pick up"
	anchor_offset = Vector3(0, 0.14, 0)


func collect(inventory: Node) -> bool:
	if not interact_enabled or inventory == null:
		return false
	var item := {"id": "chess_knight", "name": "黑马棋子", "grid_size": Vector2i.ONE, "size_tag": "small"}
	if inventory.add_item_to_container(inventory.SLOT_RIGHT_HAND, item).is_empty() and inventory.add_item(item) == &"":
		return false
	if not Engine.is_editor_hint() and is_inside_tree():
		emit_feel_latch(&"impact_stone", 0.34, Vector3.UP, {"mass_kg": 0.5})
	visual_state = "collected"
	return true


func _build_visuals() -> void:
	var dark_mat := Finish.finish(Finish.rubber, 0.18, 0.32)
	var gold_mat := Finish.hardware()

	_add_cyl(self, "Base", 0.028, 0.036, 0.024, Vector3(0.0, 0.012, 0.0), dark_mat, 14)
	_add_torus(self, "GoldCollar", 0.020, 0.028, Vector3(0.0, 0.028, 0.0), gold_mat)
	_add_box(self, "HorseNeck", Vector3(0.026, 0.064, 0.032), Vector3(0.0, 0.060, -0.004), dark_mat, false, Vector3(14.0, 0.0, 0.0))
	_add_box(self, "HorseHead", Vector3(0.024, 0.026, 0.048), Vector3(0.0, 0.088, 0.016), dark_mat, false, Vector3(18.0, 0.0, 0.0))


	_add_cyl(self, "Plinth", 0.023, 0.031, 0.016, Vector3(0, 0.036, 0), dark_mat, 24)
	_add_box(self, "Muzzle", Vector3(0.021, 0.018, 0.023), Vector3(0, 0.078, 0.041), dark_mat, false, Vector3(20, 0, 0))
	for side in [-1, 1]:
		_add_cyl(self, "Ear%d" % side, 0.001, 0.005, 0.017, Vector3(side * 0.007, 0.107, 0.003), dark_mat, 6)
		_add_cyl(self, "Eye%d" % side, 0.003, 0.003, 0.003, Vector3(side * 0.012, 0.09, 0.021), gold_mat, 10, Vector3(0, 0, 90))
	for i in 5:
		_add_box(self, "Mane%d" % i, Vector3(0.015, 0.007, 0.012), Vector3(0, 0.054 + i * 0.009, -0.023 + i * 0.002), dark_mat, false, Vector3(23, 0, 0))


func apply_visual_state(state: String) -> void:
	visible = state != "collected"
	interact_enabled = visible
	_sync_interactable_node()
