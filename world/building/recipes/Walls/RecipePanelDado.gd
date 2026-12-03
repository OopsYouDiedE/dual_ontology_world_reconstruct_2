@tool
extends "res://world/structure/StructurePiece3D.gd"
## A run of walnut panelling, near face on local +Z. Place against a SmartWall; the timber
## is merely an applied finish. The backing wall continues to provide collision.

const Geo := preload("res://world/building/recipes/Shared/RecipeGeometry.gd")
const Opening := preload("res://world/building/production/rule/OpeningRecipes.gd")

@export var width := 1.4:
	set(v): width = maxf(v, 0.35); shape_changed()
@export var height := 1.04:
	set(v): height = maxf(v, 0.45); mesh_changed()
@export_range(1, 16) var bays := 2:
	set(v): bays = maxi(v, 1); mesh_changed()
@export var field_finish: Material:
	set(v): field_finish = v; mesh_changed()
@export var rail_finish: Material:
	set(v): rail_finish = v; mesh_changed()

func plan_kind() -> String:
	return "panelling"

func shape_key() -> Array:
	return [width]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([to_plan(Vector3(-width * 0.5, 0, 0)), to_plan(Vector3(width * 0.5, 0, 0)),
		to_plan(Vector3(width * 0.5, 0, 0.11)), to_plan(Vector3(-width * 0.5, 0, 0.11))])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()
	var group := Geo.gen_group("Timberwork") as Dictionary
	var palette := {"wood": field_finish, "wood_light": rail_finish}
	Geo.gen_box("Back", [0, -0.012, height * 0.5], [width, 0.066, height], field_finish, 0.006, group)
	Geo.gen_box("ChairRail", [0, -0.036, height - 0.018], [width + 0.035, 0.14, 0.094], rail_finish, 0.012, group)
	Geo.gen_box("BaseRail", [0, -0.032, 0.046], [width + 0.01, 0.117, 0.092], rail_finish, 0.006, group)
	var pitch := width / bays
	for i in bays:
		var x := -width * 0.5 + pitch * (i + 0.5)
		Opening.gen__raised_panel("Bay%d" % i, palette, x, height * 0.53, pitch * 0.87, height - 0.28, group)
	add_child(Geo.finish(group))
