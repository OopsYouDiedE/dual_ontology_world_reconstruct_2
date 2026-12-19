class_name InventoryItemData
extends RefCounted
## Structured item descriptor, 2D grid size helpers, grip/strap metadata,
## anti-nesting rules, and Dictionary normalization for SlotInventory.

const SIZE_SMALL := "small"
const SIZE_MEDIUM := "medium"
const SIZE_LARGE := "large"

const GRIP_ONE_HANDED := &"one_handed"
const GRIP_ONE_HANDED_HEAVY := &"one_handed_heavy"
const GRIP_TWO_HANDED := &"two_handed"

const CONTAINER_NONE := &""
const CONTAINER_STRAP := &"strap"
const CONTAINER_BELT := &"belt_attachment" # Legacy alias normalized to CONTAINER_STRAP
const CONTAINER_BAG := &"bag"
const CONTAINER_CRATE := &"crate"
const CONTAINER_DRAWER := &"drawer"

var id: String = ""
var display_name: String = ""
var description: String = ""
var category: String = "misc"
var size_tag: String = SIZE_MEDIUM
var grid_size: Vector2i = Vector2i(1, 1)
var can_rotate: bool = true
var grip_mode: StringName = GRIP_ONE_HANDED
var preferred_hand: String = "" # "", "left", "right"
var container_kind: StringName = CONTAINER_NONE
var container_model: String = ""
var container_grid_size: Vector2i = Vector2i.ZERO
var extra_slots: int = 0
var max_item_size: Vector2i = Vector2i.ZERO
var folded: bool = false
var mesh_scene_path: String = ""
var tags: PackedStringArray = PackedStringArray()
var metadata: Dictionary = {}


func _init(
	p_id: String = "",
	p_display_name: String = "",
	p_size_tag: String = SIZE_MEDIUM,
	p_grid_size: Vector2i = Vector2i.ZERO,
	p_container_kind: StringName = CONTAINER_NONE,
	p_extra_slots: int = 0,
	p_description: String = "",
	p_container_model: String = "",
	p_container_grid_size: Vector2i = Vector2i.ZERO,
	p_can_rotate: bool = true
) -> void:
	id = p_id
	display_name = p_display_name if not p_display_name.is_empty() else p_id
	size_tag = p_size_tag
	grid_size = p_grid_size if (p_grid_size.x > 0 and p_grid_size.y > 0) else infer_grid_size_from_tag(p_size_tag)
	can_rotate = p_can_rotate
	container_kind = canonical_container_kind(p_container_kind)
	container_model = p_container_model
	container_grid_size = p_container_grid_size
	extra_slots = maxi(p_extra_slots, 0)
	description = p_description


func is_small() -> bool:
	return size_tag == SIZE_SMALL or grid_size == Vector2i(1, 1)


func is_container() -> bool:
	return is_equipment_container_kind(container_kind)


func to_dict() -> Dictionary:
	var out: Dictionary = metadata.duplicate(true)
	out["id"] = id
	out["display_name"] = display_name if not display_name.is_empty() else id
	out["description"] = description
	out["category"] = category
	out["size_tag"] = size_tag
	out["grid_size"] = grid_size
	out["can_rotate"] = can_rotate
	out["grip_mode"] = String(grip_mode)
	if not preferred_hand.is_empty():
		out["preferred_hand"] = preferred_hand
	if container_kind != CONTAINER_NONE:
		out["container_kind"] = String(container_kind)
	if not container_model.is_empty():
		out["container_model"] = container_model
	if container_grid_size.x > 0 and container_grid_size.y > 0:
		out["container_grid_size"] = container_grid_size
	if extra_slots > 0:
		out["extra_slots"] = extra_slots
	if max_item_size.x > 0 and max_item_size.y > 0:
		out["max_item_size"] = max_item_size
	if folded:
		out["folded"] = true
	if not mesh_scene_path.is_empty():
		out["mesh_scene_path"] = mesh_scene_path
	if not tags.is_empty():
		out["tags"] = tags.duplicate()
	return out


static func from_dict(raw: Dictionary) -> InventoryItemData:
	var item_id := get_item_id(raw)
	var item_name := get_display_name(raw)
	var item_size_tag := str(raw.get("size_tag", SIZE_MEDIUM))
	var item_grid := get_grid_size(raw)
	var item_container := get_container_kind(raw)
	var item_extra := int(raw.get("extra_slots", raw.get("capacity", 0)))
	var item_desc := str(raw.get("description", ""))
	var item_model := str(raw.get("container_model", raw.get("model_id", "")))
	var item_container_grid := parse_grid_size(raw.get("container_grid_size", Vector2i.ZERO))
	var item_can_rotate := can_rotate_item(raw)
	var data: InventoryItemData = new(
		item_id,
		item_name,
		item_size_tag,
		item_grid,
		item_container,
		item_extra,
		item_desc,
		item_model,
		item_container_grid,
		item_can_rotate
	)
	data.category = str(raw.get("category", "misc"))
	data.grip_mode = get_grip_mode(raw)
	data.preferred_hand = str(raw.get("preferred_hand", "")).strip_edges().to_lower()
	data.max_item_size = parse_grid_size(raw.get("max_item_size", Vector2i.ZERO))
	data.folded = bool(raw.get("folded", false))
	data.mesh_scene_path = str(raw.get("mesh_scene_path", ""))
	var raw_tags: Variant = raw.get("tags", null)
	if raw_tags is PackedStringArray:
		data.tags = raw_tags.duplicate()
	elif raw_tags is Array:
		var packed := PackedStringArray()
		for entry in raw_tags:
			packed.append(str(entry))
		data.tags = packed
	for key in raw.keys():
		if key not in [
			"id", "item_id", "display_name", "name", "title", "description", "category",
			"size_tag", "grid_size", "can_rotate", "grip_mode", "preferred_hand",
			"container_kind", "container_model", "model_id", "container_grid_size",
			"extra_slots", "capacity", "max_item_size", "folded", "mesh_scene_path", "tags"
		]:
			data.metadata[key] = raw[key]
	return data


static func make_item(
	p_id: String,
	p_display_name: String,
	p_size_tag: String = SIZE_MEDIUM,
	p_grid_size: Vector2i = Vector2i.ZERO,
	p_container_kind: String = "",
	p_extra_slots: int = 0,
	p_description: String = "",
	p_container_model: String = "",
	p_container_grid_size: Vector2i = Vector2i.ZERO,
	p_can_rotate: bool = true
) -> Dictionary:
	var data: InventoryItemData = new(
		p_id,
		p_display_name,
		p_size_tag,
		p_grid_size,
		StringName(p_container_kind),
		p_extra_slots,
		p_description,
		p_container_model,
		p_container_grid_size,
		p_can_rotate
	)
	return data.to_dict()


static func normalize_dict(raw: Dictionary) -> Dictionary:
	var out: Dictionary = raw.duplicate(true)
	var item_id := get_item_id(out)
	var item_name := get_display_name(out)
	if not item_id.is_empty():
		out["id"] = item_id
	if not item_name.is_empty():
		out["display_name"] = item_name
	out["grid_size"] = get_grid_size(out)
	out["can_rotate"] = can_rotate_item(out)
	out["grip_mode"] = String(get_grip_mode(out))
	if not out.has("category"):
		out["category"] = "misc"
	if out.has("container_grid_size"):
		out["container_grid_size"] = parse_grid_size(out["container_grid_size"])
	if out.has("max_item_size"):
		out["max_item_size"] = parse_grid_size(out["max_item_size"])
	var kind := get_container_kind(out)
	if kind != CONTAINER_NONE:
		out["container_kind"] = String(kind)
	return out


static func to_json_safe_dict(item: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key in item.keys():
		var val: Variant = item[key]
		if val is Vector2i:
			var v: Vector2i = val
			out[str(key)] = [v.x, v.y]
		elif val is Vector2:
			var v2: Vector2 = val
			out[str(key)] = [v2.x, v2.y]
		elif val is StringName:
			out[str(key)] = String(val)
		elif val is PackedStringArray:
			var arr: Array[String] = []
			for s in val:
				arr.append(str(s))
			out[str(key)] = arr
		elif val is Dictionary:
			out[str(key)] = to_json_safe_dict(val as Dictionary)
		elif val is Array:
			out[str(key)] = _to_json_safe_array(val as Array)
		elif val is int or val is float or val is bool or val is String:
			out[str(key)] = val
	return out


static func _to_json_safe_array(arr: Array) -> Array:
	var out: Array = []
	for val in arr:
		if val is Vector2i:
			var v := val as Vector2i
			out.append([v.x, v.y])
		elif val is StringName:
			out.append(String(val))
		elif val is PackedStringArray:
			var s_arr: Array[String] = []
			for s in val:
				s_arr.append(str(s))
			out.append(s_arr)
		elif val is Dictionary:
			out.append(to_json_safe_dict(val as Dictionary))
		elif val is Array:
			out.append(_to_json_safe_array(val as Array))
		elif val is int or val is float or val is bool or val is String:
			out.append(val)
	return out


static func get_item_id(item: Dictionary) -> String:
	if item.has("id"):
		return str(item["id"])
	if item.has("item_id"):
		return str(item["item_id"])
	return ""


static func get_display_name(item: Dictionary) -> String:
	for key in ["display_name", "name", "title"]:
		if item.has(key):
			var text := str(item[key]).strip_edges()
			if not text.is_empty():
				return text
	return get_item_id(item)


static func get_grip_mode(item: Dictionary) -> StringName:
	var raw := str(item.get("grip_mode", "")).strip_edges().to_lower()
	match raw:
		"two_handed", "2h":
			return GRIP_TWO_HANDED
		"one_handed_heavy", "1h_heavy":
			return GRIP_ONE_HANDED_HEAVY
		_:
			return GRIP_ONE_HANDED


static func is_two_handed(item: Dictionary) -> bool:
	return get_grip_mode(item) == GRIP_TWO_HANDED


static func get_preferred_hand(item: Dictionary) -> String:
	return str(item.get("preferred_hand", "")).strip_edges().to_lower()


static func canonical_container_kind(kind: StringName) -> StringName:
	if kind == CONTAINER_BELT:
		return CONTAINER_STRAP
	return kind


static func get_container_kind(item: Dictionary) -> StringName:
	var raw_kind := str(item.get("container_kind", "")).strip_edges()
	if raw_kind.is_empty():
		return CONTAINER_NONE
	return canonical_container_kind(StringName(raw_kind))


static func is_equipment_container_kind(kind: StringName) -> bool:
	var canonical := canonical_container_kind(kind)
	return canonical == CONTAINER_STRAP or canonical == CONTAINER_BAG


static func is_container_equipment(item: Dictionary) -> bool:
	if bool(item.get("folded", false)):
		return false
	return is_equipment_container_kind(get_container_kind(item))


static func is_unfolded_container_item(item: Dictionary) -> bool:
	if bool(item.get("folded", false)):
		return false
	var kind := get_container_kind(item)
	return kind == CONTAINER_BAG or kind == CONTAINER_CRATE or kind == CONTAINER_DRAWER


static func parse_grid_size(value: Variant) -> Vector2i:
	if value is Vector2i:
		return value
	if value is Vector2:
		return Vector2i(int(round(value.x)), int(round(value.y)))
	if value is Array and value.size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	if value is String:
		var cleaned := (value as String).strip_edges().to_lower().replace("×", "x")
		var parts := cleaned.split("x")
		if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
			return Vector2i(int(parts[0]), int(parts[1]))
	return Vector2i.ZERO


static func infer_grid_size_from_tag(size_tag_value: String) -> Vector2i:
	match size_tag_value.strip_edges().to_lower():
		SIZE_SMALL:
			return Vector2i(1, 1)
		SIZE_MEDIUM:
			return Vector2i(1, 2)
		SIZE_LARGE:
			return Vector2i(2, 3)
		_:
			return Vector2i(1, 1)


static func get_grid_size(item: Dictionary) -> Vector2i:
	if item.has("grid_size"):
		var parsed := parse_grid_size(item["grid_size"])
		if parsed.x > 0 and parsed.y > 0:
			return parsed
	if item.has("size_tag"):
		return infer_grid_size_from_tag(str(item["size_tag"]))
	return Vector2i(1, 1)


static func can_rotate_item(item: Dictionary) -> bool:
	if item.has("can_rotate"):
		return bool(item["can_rotate"])
	return true


static func effective_size(base_size: Vector2i, rotated: bool) -> Vector2i:
	if rotated:
		return Vector2i(base_size.y, base_size.x)
	return base_size


static func fits_within_bounds(item_size: Vector2i, max_bounds: Vector2i, allow_rotate: bool = true) -> bool:
	if item_size.x <= 0 or item_size.y <= 0:
		return false
	if max_bounds.x <= 0 or max_bounds.y <= 0:
		return true
	if item_size.x <= max_bounds.x and item_size.y <= max_bounds.y:
		return true
	if allow_rotate and item_size.y <= max_bounds.x and item_size.x <= max_bounds.y:
		return true
	return false


static func item_fits_within(item: Dictionary, max_bounds: Vector2i) -> bool:
	return fits_within_bounds(get_grid_size(item), max_bounds, can_rotate_item(item))


static func format_grid_size(size: Vector2i) -> String:
	return "%d×%d" % [size.x, size.y]


static func draw_time_for_size(size: Vector2i) -> float:
	var longest := maxi(size.x, size.y)
	if longest <= 1:
		return 0.35
	if longest == 2:
		return 0.55
	return 0.75


static func is_small_item(item: Dictionary) -> bool:
	if str(item.get("size_tag", "")).strip_edges().to_lower() == SIZE_SMALL:
		return true
	return get_grid_size(item) == Vector2i(1, 1)
