extends "res://interactables/PhysicalTableTest.gd"

@onready var _crate_small: CrateScript = $CrateSmall
@onready var _crate_large: CrateScript = $CrateLarge

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_crate",
		"title": "Crate Carry, Climb & GridTable Placement Test",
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


func get_small_crate() -> CrateScript:
	return _crate_small


func get_large_crate() -> CrateScript:
	return _crate_large


func try_carry_crate(crate: CrateScript) -> Dictionary:
	if not is_instance_valid(crate) or _player.is_carrying_two_handed():
		return {"ok": false}
	_carry_cargo(crate.get_interactable().action_id)
	return {"ok": _cargo == crate, "crate": crate}


func drop_carried_crate() -> Dictionary:
	if _inventory == null:
		return {"ok": false, "reason": "no_inventory"}
	var dropped: Dictionary = _inventory.call("drop_hand_item", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, true)
	if dropped.is_empty():
		return {"ok": false, "reason": "nothing_in_hand"}
	return {"ok": true, "item": dropped}
