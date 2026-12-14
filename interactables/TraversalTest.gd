extends "res://interactables/InteractableTest.gd"

func define_level_manifest() -> Dictionary:
	return {
		"level_id": scene_file_path.get_file().get_basename(), "title": "移动与借力",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true, "allow_lamp": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [], "interactables": [], "triggers": [], "dialogues": [],
	}

func _on_level_ready() -> void:
	var id := scene_file_path.get_base_dir().get_file()
	_player.pitch = deg_to_rad(-6.0 if id in ["grapple_rope", "passage_camera"] else -14.0)
	if id == "seesaw":
		_player.pitch = deg_to_rad(-9)
	_status_label.text = TestHud.HINTS[id][1] + "\n\n左键  放下物品     Tab  整理背包\nShift + Backspace  重置场景"

	if id == "water_seesaw":
		_player.pitch = deg_to_rad(-21)
		_status_label.text += "\n\n面对水池，抱球或小箱起跳。入水后按 Q 或松开右键。\n抬头直上，压低视角向前送。左键保留物品。\n从至少 3 米高处起跳。走向池边上岸，沿楼梯返回跳台。"

func _on_level_action(action: String, _ctx: Dictionary) -> void:
	_carry_cargo(action)
