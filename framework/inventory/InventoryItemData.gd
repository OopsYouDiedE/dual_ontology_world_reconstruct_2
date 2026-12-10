class_name InventoryItemData
extends RefCounted
## Structured item descriptor and Dictionary normalization helper for SlotInventory.
## Callers may construct InventoryItemData instances or pass plain Dictionaries
## directly to SlotInventory; both representations stay interoperable.

const SIZE_SMALL := "small"
const SIZE_MEDIUM := "medium"
const SIZE_LARGE := "large"

const CONTAINER_NONE := &""
const CONTAINER_BELT := &"belt_attachment"
const CONTAINER_BAG := &"bag"

var id: String = ""
var display_name: String = ""
var description: String = ""
var size_tag: String = SIZE_MEDIUM
var grid_size: Vector2i = Vector2i.ZERO
var container_kind: StringName = CONTAINER_NONE
var extra_slots: int = 0
var tags: PackedStringArray = PackedStringArray()
var metadata: Dictionary = {}


func _init(
	p_id: String = "",
	p_display_name: String = "",
	p_size_tag: String = SIZE_MEDIUM,
	p_grid_size: Vector2i = Vector2i.ZERO,
	p_container_kind: StringName = CONTAINER_NONE,
	p_extra_slots: int = 0,
	p_description: String = ""
) -> void:
	id = p_id
	display_name = p_display_name if not p_display_name.is_empty() else p_id
	size_tag = p_size_tag
	grid_size = p_grid_size
	container_kind = p_container_kind
	extra_slots = maxi(p_extra_slots, 0)
	description = p_description


func is_small() -> bool:
	return size_tag == SIZE_SMALL or grid_size == Vector2i(1, 1)


func is_container() -> bool:
	return container_kind == CONTAINER_BELT or container_kind == CONTAINER_BAG


func to_dict() -> Dictionary:
	var out: Dictionary = metadata.duplicate(true)
	out["id"] = id
	out["display_name"] = display_name if not display_name.is_empty() else id
	out["description"] = description
	out["size_tag"] = size_tag
	if grid_size != Vector2i.ZERO:
		out["grid_size"] = grid_size
	if container_kind != CONTAINER_NONE:
		out["container_kind"] = String(container_kind)
	if extra_slots > 0:
		out["extra_slots"] = extra_slots
	if not tags.is_empty():
		out["tags"] = tags.duplicate()
	return out


static func from_dict(raw: Dictionary) -> InventoryItemData:
	var item_id := get_item_id(raw)
	var item_name := get_display_name(raw)
	var item_size_tag := str(raw.get("size_tag", SIZE_MEDIUM))
	var item_grid := parse_grid_size(raw.get("grid_size", Vector2i.ZERO))
	var item_container := get_container_kind(raw)
	var item_extra := int(raw.get("extra_slots", raw.get("capacity", 0)))
	var item_desc := str(raw.get("description", ""))
	var data: InventoryItemData = new(
		item_id,
		item_name,
		item_size_tag,
		item_grid,
		item_container,
		item_extra,
		item_desc
	)
	var raw_tags: Variant = raw.get("tags", null)
	if raw_tags is PackedStringArray:
		data.tags = raw_tags.duplicate()
	elif raw_tags is Array:
		var packed := PackedStringArray()
		for entry in raw_tags:
			packed.append(str(entry))
		data.tags = packed
	for key in raw.keys():
		if key not in ["id", "item_id", "display_name", "name", "title", "description", "size_tag", "grid_size", "container_kind", "extra_slots", "capacity", "tags"]:
			data.metadata[key] = raw[key]
	return data


static func make_item(
	p_id: String,
	p_display_name: String,
	p_size_tag: String = SIZE_MEDIUM,
	p_grid_size: Vector2i = Vector2i.ZERO,
	p_container_kind: String = "",
	p_extra_slots: int = 0,
	p_description: String = ""
) -> Dictionary:
	var data: InventoryItemData = new(
		p_id,
		p_display_name,
		p_size_tag,
		p_grid_size,
		StringName(p_container_kind),
		p_extra_slots,
		p_description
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
	if out.has("grid_size"):
		out["grid_size"] = parse_grid_size(out["grid_size"])
	var kind := get_container_kind(out)
	if kind != CONTAINER_NONE:
		out["container_kind"] = String(kind)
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


static func get_container_kind(item: Dictionary) -> StringName:
	var raw_kind := str(item.get("container_kind", "")).strip_edges()
	if raw_kind.is_empty():
		return CONTAINER_NONE
	return StringName(raw_kind)


static func parse_grid_size(value: Variant) -> Vector2i:
	if value is Vector2i:
		return value
	if value is Vector2:
		return Vector2i(int(round(value.x)), int(round(value.y)))
	if value is Array and value.size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	return Vector2i.ZERO


static func is_small_item(item: Dictionary) -> bool:
	if str(item.get("size_tag", "")).strip_edges().to_lower() == SIZE_SMALL:
		return true
	if item.has("grid_size"):
		return parse_grid_size(item["grid_size"]) == Vector2i(1, 1)
	return false
