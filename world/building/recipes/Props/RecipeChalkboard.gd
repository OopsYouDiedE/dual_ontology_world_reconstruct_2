@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: kit/special_props.py :: chalkboard
func _init() -> void:
	recipe_module = "res://world/building/recipes/Props/SpecialRecipes.gd"
	recipe_function = "chalkboard"
	parameter_order = ["name", "mats", "width", "height", "parent"]
	recipe_parameters = {"width": 3.3, "height": 1.7}
