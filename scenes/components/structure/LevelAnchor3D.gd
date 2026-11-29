@tool
class_name LevelAnchor3D
extends Marker3D
## A named gameplay point inside a LevelStructure3D (spawn, pendulum, cot, gate, entry, exit,
## need object…). Drag it in the Godot editor; the level reads it through LevelStructure3D.
## Anchors with a `role` also become lot objects for room gameplay (entries, exits, windows,
## inspectables, need objects). `extra` keeps any additional lot fields (cell, dir, interior…).

@export var anchor_id: String = "":
	set(v):
		anchor_id = v
		_refresh_label()
## Empty = plain named anchor. Lot roles: entry, exit, focal, inspect, landmark, window, object.
@export var role: String = ""
@export var label: String = ""
@export var guid: int = 0
@export var extra: Dictionary = {}
@export_group("Model")
## Furniture drawn at this anchor, in the editor and in game alike: an AcademyFurnitureCatalog
## id (GLB_CATALOG / RECIPE_CATALOG key, e.g. "bed", "academy_side_chair") or "silhouette"
## (the catalog silhouette for `guid`, for items the furniture catalog has no entry for).
## Empty = invisible gameplay point.
@export var model: String = "":
	set(v):
		model = v
		_rebuild_model()
## Material preset override (walnut_varnish, oak_aged, brass_antique…); empty = catalog default.
@export var model_preset: String = "":
	set(v):
		model_preset = v
		_rebuild_model()
@export var model_params: Dictionary = {}:
	set(v):
		model_params = v
		_rebuild_model()
@export_group("")

const FurnitureCatalog := preload("res://scenes/components/shared/AcademyFurnitureCatalog.gd")
const Silhouette := preload("res://scenes/rogue_view/CatalogSilhouette.gd")

func _ready() -> void:
	add_to_group(&"level_anchor")
	gizmo_extents = 0.45
	_refresh_label()
	_rebuild_model()

func _validate_property(property: Dictionary) -> void:
	if property.name == "model":
		var ids: Array = [""] + FurnitureCatalog.RECIPE_CATALOG.keys() + FurnitureCatalog.GLB_CATALOG.keys() + ["silhouette"]
		property.hint = PROPERTY_HINT_ENUM_SUGGESTION
		property.hint_string = ",".join(ids)

## The visible furniture child ("Model"). Generated, never saved: the anchor's fields are the source.
func _rebuild_model() -> void:
	if not is_inside_tree():
		return
	var old := get_node_or_null("Model")
	if old != null:
		remove_child(old)
		old.queue_free()
	if model == "":
		return
	var holder := Node3D.new()
	holder.name = "Model"
	add_child(holder)
	if model == "silhouette":
		Silhouette.populate(holder, guid)
	elif FurnitureCatalog.RECIPE_CATALOG.has(model) or "/" in model:
		FurnitureCatalog.spawn_recipe(holder, model, Vector3.ZERO, 0.0, model_params, model_preset)
	else:
		FurnitureCatalog.spawn_glb(holder, model, Vector3.ZERO, 0.0, 1.0, model_preset)

func _refresh_label() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	var tag := get_node_or_null("EditorTag") as Label3D
	if tag == null:
		tag = Label3D.new()
		tag.name = "EditorTag"  # editor-only helper, never owned / saved
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.pixel_size = 0.004
		tag.position = Vector3(0, 0.55, 0)
		add_child(tag)
	tag.text = anchor_id if anchor_id != "" else (label if label != "" else role)

## Lot object dictionary in the same shape NativeBlueprint produces.
func lot_object(local_position: Vector3) -> Dictionary:
	var item: Dictionary = extra.duplicate(true)
	item["position"] = Vector2(local_position.x, local_position.z)
	item["role"] = role if role not in ["need", "object"] else ""
	item["label"] = label
	item["guid"] = guid
	if model != "":
		item["model"] = model  # drawn by the anchor itself; runtime adds no stand-in
	if not item.has("yaw"):
		item["yaw"] = rotation.y
	return item
