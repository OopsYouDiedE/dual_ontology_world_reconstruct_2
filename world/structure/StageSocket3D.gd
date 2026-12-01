@tool
class_name StageSocket3D
extends Marker3D
## Where a room hosts its crossing fixture. The seed decides which stage a room plays, so the
## fixture itself lives in its own editable scene (levels/_shared/stages/<stage>.tscn) and the
## game installs it here. Pick `preview_stage` to see any fixture in place while editing; the
## preview is editor-only and never saved. The fixture's front (+Z) faces the player's side.

const STAGE_DIR := "res://levels/_shared/stages/"

@export var preview_stage: String = "":
	set(v):
		preview_stage = v
		_refresh_preview()

func _ready() -> void:
	add_to_group(&"stage_socket")
	gizmo_extents = 0.6
	_refresh_preview()

func _validate_property(property: Dictionary) -> void:
	if property.name == "preview_stage":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(PackedStringArray([""]) + stage_ids())

static func stage_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for file in ResourceLoader.list_directory(STAGE_DIR):
		if file.ends_with(".tscn"):
			ids.append(file.get_basename())
	ids.sort()
	return ids

static func stage_path(stage: String) -> String:
	return STAGE_DIR + stage + ".tscn"

func _refresh_preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	var old := get_node_or_null("StagePreview")
	if old != null:
		remove_child(old)
		old.queue_free()
	if preview_stage == "" or not ResourceLoader.exists(stage_path(preview_stage)):
		return
	var preview := (load(stage_path(preview_stage)) as PackedScene).instantiate()
	preview.name = "StagePreview"  # editor-only, not owned: never written to the room scene
	add_child(preview)
