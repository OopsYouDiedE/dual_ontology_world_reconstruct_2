extends "res://interactables/PhysicalTableTest.gd"

const TABLE_PRESETS := [
	{"name": "Small (10x6)", "cols": 10, "rows": 6, "step": 0.10, "height": 0.78},
	{"name": "Medium (16x8)", "cols": 16, "rows": 8, "step": 0.10, "height": 0.78},
	{"name": "Large (22x12)", "cols": 22, "rows": 12, "step": 0.10, "height": 0.78},
]

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_grid_table",
		"title": "Grid Table Inventory Test",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true,
			"allow_lamp": false,
			"allow_stomp": false,
			"allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [],
		"dialogues": [],
	}


func set_table_size_preset(idx: int) -> void:
	if idx < 0 or idx >= TABLE_PRESETS.size() or not is_instance_valid(_table):
		return
	if _table.get_placed_count() > 0:
		runtime.toast("请先取下桌上物品，再调整尺寸")
		return
	var p: Dictionary = TABLE_PRESETS[idx]
	_table.resize_table(int(p["cols"]), int(p["rows"]), float(p["step"]), float(p["height"]))
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not _inspector_visible:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key in [KEY_7, KEY_8, KEY_9]:
			set_table_size_preset(key - KEY_7)
			get_viewport().set_input_as_handled()
