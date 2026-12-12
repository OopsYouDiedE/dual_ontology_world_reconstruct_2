extends Node

const SCENES := [
	{"name": "test_grid_table", "path": "res://interactables/furniture/grid_table/test_grid_table.tscn"},
	{"name": "test_chessboard_endgame", "path": "res://interactables/furniture/chessboard_endgame/test_chessboard_endgame.tscn"},
	{"name": "test_desk_lamp", "path": "res://interactables/lighting/desk_lamp/test_desk_lamp.tscn"},
	{"name": "test_dresser_drawer", "path": "res://interactables/furniture/dresser_drawer/test_dresser_drawer.tscn"},
]

const OUT_DIR := "res://artifacts/batch1_screenshots"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_capture_all()


func _capture_all() -> void:
	for entry in SCENES:
		var packed: PackedScene = load(String(entry["path"]))
		if packed == null:
			push_error("Failed to load " + String(entry["path"]))
			continue
		var inst := packed.instantiate()
		add_child(inst)
		for _i in range(10):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var out_path := ProjectSettings.globalize_path(OUT_DIR + "/" + String(entry["name"]) + ".png")
		img.save_png(out_path)
		print("SAVED: " + out_path)
		inst.queue_free()
		for _j in range(3):
			await get_tree().process_frame
	get_tree().quit(0)
