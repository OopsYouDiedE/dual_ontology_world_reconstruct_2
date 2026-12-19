class_name InventoryPersistence
extends RefCounted
## Crash-safe, versioned, SHA-256 checksummed JSON persistence for player
## inventories and dirty-state world containers across zones and days.
##
## Design rules:
##   - Never saves untrusted .tres/.res files (eliminates GDScript injection & refactor breakage)
##   - Tracks only dirty (touched/looted) crates & drawers keyed by zone_id -> container_id
##   - Atomic write pipeline: write .tmp -> flush/close -> rotate .bak -> rename .tmp -> target
##   - Sequential schema migration vN -> vN+1 with future-version refusal ("too_new")

const CURRENT_SCHEMA_VERSION: int = 1

var current_day: int = 1
var next_item_seq: int = 1
var player_state: Dictionary = {}
var dirty_containers: Dictionary = {} # { zone_id: { container_id: state_dict } }


func mint_item_uid() -> String:
	var uid := "itm_%06x" % next_item_seq
	next_item_seq += 1
	return uid


func has_container_state(zone_id: String, container_id: String) -> bool:
	return dirty_containers.has(zone_id) and (dirty_containers[zone_id] as Dictionary).has(container_id)


func get_container_state(zone_id: String, container_id: String) -> Dictionary:
	if has_container_state(zone_id, container_id):
		return ((dirty_containers[zone_id] as Dictionary)[container_id] as Dictionary).duplicate(true)
	return {}


func mark_container_dirty(zone_id: String, container_id: String, state: Dictionary) -> void:
	if not dirty_containers.has(zone_id):
		dirty_containers[zone_id] = {}
	var copy := state.duplicate(true)
	copy["touched_day"] = current_day
	(dirty_containers[zone_id] as Dictionary)[container_id] = copy


func clear_zone_dirty_state(zone_id: String) -> void:
	dirty_containers.erase(zone_id)


func to_payload() -> Dictionary:
	return {
		"current_day": current_day,
		"next_item_seq": next_item_seq,
		"player_state": player_state.duplicate(true),
		"dirty_containers": dirty_containers.duplicate(true),
	}


func from_payload(data: Dictionary) -> void:
	current_day = int(data.get("current_day", 1))
	next_item_seq = int(data.get("next_item_seq", 1))
	var ps: Variant = data.get("player_state", {})
	player_state = (ps as Dictionary).duplicate(true) if ps is Dictionary else {}
	var dc: Variant = data.get("dirty_containers", {})
	dirty_containers = (dc as Dictionary).duplicate(true) if dc is Dictionary else {}


func save_to_file(path: String) -> Error:
	return write_save(path, to_payload())


func load_from_file(path: String) -> Dictionary:
	var res := load_save(path)
	if str(res.get("status", "")) == "ok":
		from_payload(res["data"] as Dictionary)
	return res


static func write_save(path: String, payload_dict: Dictionary) -> Error:
	var abs_path := ProjectSettings.globalize_path(path) if path.begins_with("user://") or path.begins_with("res://") else path
	var parent_dir := abs_path.get_base_dir()
	if not parent_dir.is_empty():
		var dir_err := DirAccess.make_dir_recursive_absolute(parent_dir)
		if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
			return dir_err

	var payload := JSON.stringify(payload_dict, "\t", true)
	var header := JSON.stringify({
		"schema_version": CURRENT_SCHEMA_VERSION,
		"sha256": payload.sha256_text(),
	})

	var tmp_path := abs_path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(header + "\n" + payload)
	file.flush()
	var write_err := file.get_error()
	file.close()
	if write_err != OK:
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(tmp_path)
		return write_err

	var bak_path := abs_path + ".bak"
	var rotated_to_bak := false
	if FileAccess.file_exists(abs_path):
		var primary_valid := str(_try_read(abs_path).get("status", "")) == "ok"
		if primary_valid or not FileAccess.file_exists(bak_path):
			if FileAccess.file_exists(bak_path):
				var rm_bak_err := DirAccess.remove_absolute(bak_path)
				if rm_bak_err != OK:
					if FileAccess.file_exists(tmp_path):
						DirAccess.remove_absolute(tmp_path)
					return rm_bak_err
			var bak_err := DirAccess.rename_absolute(abs_path, bak_path)
			if bak_err != OK:
				if FileAccess.file_exists(tmp_path):
					DirAccess.remove_absolute(tmp_path)
				return bak_err
			rotated_to_bak = true
		else:
			var rm_cur_err := DirAccess.remove_absolute(abs_path)
			if rm_cur_err != OK:
				if FileAccess.file_exists(tmp_path):
					DirAccess.remove_absolute(tmp_path)
				return rm_cur_err

	var commit_err := DirAccess.rename_absolute(tmp_path, abs_path)
	if commit_err != OK:
		if rotated_to_bak and not FileAccess.file_exists(abs_path) and FileAccess.file_exists(bak_path):
			DirAccess.rename_absolute(bak_path, abs_path)
		return commit_err
	return OK


static func load_save(path: String) -> Dictionary:
	var abs_path := ProjectSettings.globalize_path(path) if path.begins_with("user://") or path.begins_with("res://") else path
	var primary := _try_read(abs_path)
	var status := str(primary.get("status", ""))
	if status == "ok" or status == "too_new":
		return primary
	for fallback in [abs_path + ".bak", abs_path + ".tmp"]:
		var candidate := _try_read(fallback)
		if str(candidate.get("status", "")) == "ok":
			return candidate
	return primary


static func _try_read(abs_path: String) -> Dictionary:
	if not FileAccess.file_exists(abs_path):
		return {"status": "missing", "source": abs_path}
	var raw := FileAccess.get_file_as_string(abs_path)
	var nl := raw.find("\n")
	if nl <= 0:
		return {"status": "corrupt", "source": abs_path}

	var parser := JSON.new()
	if parser.parse(raw.substr(0, nl)) != OK:
		return {"status": "corrupt", "source": abs_path}
	var header: Variant = parser.data
	var payload := raw.substr(nl + 1)
	if not (header is Dictionary):
		return {"status": "corrupt", "source": abs_path}
	if str((header as Dictionary).get("sha256", "")) != payload.sha256_text():
		return {"status": "corrupt", "source": abs_path}

	var version := int((header as Dictionary).get("schema_version", 0))
	if version <= 0:
		return {"status": "corrupt", "source": abs_path}
	if version > CURRENT_SCHEMA_VERSION:
		return {"status": "too_new", "version": version, "source": abs_path}

	var data: Variant = JSON.parse_string(payload)
	if not (data is Dictionary):
		return {"status": "corrupt", "source": abs_path}

	var migrated: Dictionary = data as Dictionary
	while version < CURRENT_SCHEMA_VERSION:
		migrated = _migrate_step(migrated, version)
		version += 1
	return {"status": "ok", "data": migrated, "source": abs_path}


static func _migrate_step(data: Dictionary, _from_version: int) -> Dictionary:
	# Add sequential v1 -> v2, v2 -> v3 steps here when schema evolves.
	return data
