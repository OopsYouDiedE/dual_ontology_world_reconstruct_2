@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: kit/special_props.py :: stove
func _init() -> void:
	recipe_module = "res://world/building/recipes/Props/SpecialRecipes.gd"
	recipe_function = "stove"
	parameter_order = ["name", "mats", "width", "depth", "height", "parent"]
	recipe_parameters = {"width": 1.4, "depth": 0.72, "height": 0.9}
