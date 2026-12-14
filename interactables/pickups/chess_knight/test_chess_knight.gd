extends "res://interactables/InteractableTest.gd"

@onready var knight := $ChessKnightPickup

func define_level_manifest() -> Dictionary:
	return {"level_id": "test_chess_knight", "title": "黑马棋子", "capabilities": LevelPipeline.capabilities_for("expedition", {"allow_teammate_call": false})}

func _on_level_ready() -> void:
	_interface.bind_surface($GridTable).display_desks.append($GridTable)
	_player.pitch = deg_to_rad(-21.0)
	knight.position.y = $GridTable.position.y + $GridTable.table_height
	_inventory.items_dropped_to_world.connect(_on_drop)
	_update_hud()

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id == "collect_knight":
		var collected: bool = knight.collect(_inventory)
		if collected and $GridTable.remove_object(knight):
			add_child(knight)
		runtime.toast("已拾取黑马棋子" if collected else "背包已满")
		_update_hud()

func _build_prop_node(item: Dictionary) -> Node3D:
	if item.get("id") != "chess_knight":
		return null
	knight.visual_state = "idle"
	return knight

func _rollback_surface_prop(_prop: Node3D) -> void:
	knight.visual_state = "collected"

func _on_drop(items: Array[Dictionary]) -> void:
	for item in items:
		if item.get("id") == "chess_knight":
			knight.global_transform = _player.compute_drop_transform(0.75, 0.001)
			knight.visual_state = "idle"
			_update_hud()

func _update_hud() -> void:
	_status_label.text = "黑马棋子   1 × 1\n" + ("已收纳" if _inventory.has_item("chess_knight") else "可拾取")
