@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: kit/special_props.py :: work_counter
func _init() -> void:
	recipe_module = "res://world/building/recipes/Props/SpecialRecipes.gd"
	recipe_function = "work_counter"
	parameter_order = ["name", "mats", "width", "depth", "height", "parent"]
	recipe_parameters = {"width": 2, "depth": 0.7, "height": 0.9}
