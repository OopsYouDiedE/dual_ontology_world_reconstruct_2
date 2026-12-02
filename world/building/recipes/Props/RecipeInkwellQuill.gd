@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: production/assembly/StudyRecipes.gd :: gen_inkwell_quill (Inkwell with quill)
func _init() -> void:
	recipe_module = "res://world/building/production/assembly/StudyRecipes.gd"
	recipe_function = "inkwell_quill"
	parameter_order = ["name", "mats", "parent"]
	recipe_parameters = {}
