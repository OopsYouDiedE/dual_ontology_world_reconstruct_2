extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func press(player: ShoulderPlayer3D, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	player._unhandled_input(event)


func run() -> void:
	change_scene_to_file("res://levels/sandbox/test_controller_showcase/test_controller_showcase.tscn")
	await scene_changed
	await physics_frame
	var player := current_scene.get_node("Player") as ShoulderPlayer3D
	var rig: Skeleton3D = player.visual.get_meta("skeleton")
	var last: Mesh = player.visual.get_meta("scholar_layers")[0].mesh
	for id in ["hale", "quer", "lucian", "detective"]:
		var before := player.global_transform
		var outfit := player.outfit
		press(player, KEY_F7)
		if player.hero_id != id or player.global_transform != before or player.outfit != outfit or rig != player.visual.get_meta("skeleton"):
			push_error("FAIL switch " + id)
			quit(1)
			return
		var parts: Array = player.visual.get_meta("scholar_layers")
		if last == parts[0].mesh:
			quit(1)
			return
		last = parts[0].mesh
		for layer in [0, 1, 2]:
			press(player, KEY_O)
			for j in parts.size():
				if parts[j].visible != (j == 0 or j == layer + 1) or parts[j].skin.get_bind_count() != 52:
					push_error("FAIL outfit " + id)
					quit(1)
					return
			await physics_frame
		print("CAST ", id)
	print("PASS atelier cast")
	quit()
