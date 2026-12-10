class_name WhiteboxCampaignFlow
extends RefCounted
## Lightweight continuity helper for the 3-level whitebox campaign chain (1-1 -> 1-2 -> 1-3).
## Handles level ordering, monotonic tar-cycle elapsed offsets, crash-safe inventory/metadata
## carryover via InventoryPersistence, and headless-safe scene transitions.

const _InventoryPersistence := preload("res://framework/inventory/InventoryPersistence.gd")

const LEVEL_CHAIN: Array[String] = [
	"res://levels/whitebox/1-1/1-1.tscn",
	"res://levels/whitebox/1-2/1-2.tscn",
	"res://levels/whitebox/1-3/1-3.tscn",
]

## Default tar-cycle elapsed seconds at level entry:
##   1-1: 00:00 dry -> 1-2: 10:00 damp -> 1-3: 15:00 blackout/tar climax
const DEFAULT_TAR_OFFSETS: Dictionary = {
	"1-1": 0.0,
	"1-2": 600.0,
	"1-3": 900.0,
}

const CARRYOVER_SAVE_PATH: String = "user://whitebox_campaign_carryover.json"


## Returns the next scene path in LEVEL_CHAIN, or "" if at the end (or unrecognized).
static func get_next_level_path(current_scene_path: String) -> String:
	var idx := LEVEL_CHAIN.find(current_scene_path)
	if idx == -1:
		var code := get_level_code(current_scene_path)
		if not code.is_empty():
			for i: int in range(LEVEL_CHAIN.size()):
				if get_level_code(LEVEL_CHAIN[i]) == code:
					idx = i
					break
	if idx < 0 or idx + 1 >= LEVEL_CHAIN.size():
		return ""
	return LEVEL_CHAIN[idx + 1]


## Extracts the campaign level code ("1-1", "1-2", "1-3") from a scene path or code string.
static func get_level_code(scene_path: String) -> String:
	var trimmed := scene_path.strip_edges()
	if trimmed.is_empty():
		return ""
	if DEFAULT_TAR_OFFSETS.has(trimmed):
		return trimmed
	var stem := trimmed.get_file().get_basename()
	if DEFAULT_TAR_OFFSETS.has(stem):
		return stem
	for code in DEFAULT_TAR_OFFSETS.keys():
		var code_str := str(code)
		if trimmed.contains("/" + code_str + "/") or trimmed.ends_with("/" + code_str):
			return code_str
	return ""


## Returns max(DEFAULT_TAR_OFFSETS[level_code], carried_elapsed) so tar-cycle time
## advances monotonically across levels.
static func get_initial_tar_elapsed(level_code: String, carried_elapsed: float = -1.0) -> float:
	var code := get_level_code(level_code)
	var default_offset: float = float(DEFAULT_TAR_OFFSETS.get(code, 0.0))
	return maxf(default_offset, carried_elapsed)


## Persists player inventory (via InventoryPersistence) plus tar_elapsed and from_level metadata.
static func save_carryover(
	inventory: Object,
	tar_elapsed: float,
	from_level: String,
	save_path: String = CARRYOVER_SAVE_PATH
) -> bool:
	var persistence := _InventoryPersistence.new()
	var has_inventory := false
	if inventory != null and inventory.has_method("serialize_state"):
		var serialized: Variant = inventory.call("serialize_state")
		if serialized is Dictionary:
			persistence.player_state = (serialized as Dictionary).duplicate(true)
			has_inventory = true

	var payload := persistence.to_payload()
	var normalized_from := get_level_code(from_level)
	if normalized_from.is_empty():
		normalized_from = from_level.strip_edges()
	payload["tar_elapsed"] = maxf(0.0, tar_elapsed)
	payload["from_level"] = normalized_from
	payload["has_inventory"] = has_inventory

	return _InventoryPersistence.write_save(save_path, payload) == OK


## Loads carryover metadata and restores saved inventory state (if inventory is provided).
## Returns {"ok": bool, "tar_elapsed": float, "from_level": String}.
static func load_carryover(
	inventory: Object,
	save_path: String = CARRYOVER_SAVE_PATH
) -> Dictionary:
	var res := _InventoryPersistence.load_save(save_path)
	if str(res.get("status", "")) != "ok":
		return {
			"ok": false,
			"tar_elapsed": -1.0,
			"from_level": "",
		}

	var data: Dictionary = res.get("data", {}) as Dictionary
	var persistence := _InventoryPersistence.new()
	persistence.from_payload(data)

	if inventory != null and not persistence.player_state.is_empty() and inventory.has_method("deserialize_state"):
		inventory.call("deserialize_state", persistence.player_state)

	return {
		"ok": true,
		"tar_elapsed": float(data.get("tar_elapsed", -1.0)),
		"from_level": str(data.get("from_level", "")),
	}


## Removes the carryover save file and any atomic backup/temp sidecars (.tmp, .bak).
static func clear_carryover(save_path: String = CARRYOVER_SAVE_PATH) -> void:
	var abs_path := _resolve_abs_path(save_path)
	for candidate in [abs_path, abs_path + ".tmp", abs_path + ".bak"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)


## Saves carryover and, when permitted and not running headless, transitions to the next level.
## Returns {"transitioned": bool, "next_path": String, "saved": bool}.
static func transition_to_next_level(
	tree: SceneTree,
	current_scene_path: String,
	inventory: Object = null,
	tar_elapsed: float = 0.0,
	allow_scene_change: bool = true,
	save_path: String = CARRYOVER_SAVE_PATH
) -> Dictionary:
	var from_code := get_level_code(current_scene_path)
	var next_path := get_next_level_path(current_scene_path)
	var saved := save_carryover(
		inventory,
		tar_elapsed,
		from_code if not from_code.is_empty() else current_scene_path,
		save_path
	)

	var transitioned := false
	if (
		allow_scene_change
		and tree != null
		and not next_path.is_empty()
		and DisplayServer.get_name() != "headless"
		and ResourceLoader.exists(next_path)
	):
		transitioned = (tree.change_scene_to_file(next_path) == OK)

	return {
		"transitioned": transitioned,
		"next_path": next_path,
		"saved": saved,
	}


static func _resolve_abs_path(path: String) -> String:
	if path.begins_with("user://") or path.begins_with("res://"):
		return ProjectSettings.globalize_path(path)
	return path
