@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: kit/public_props.py :: medicine_cabinet
func _init() -> void:
	recipe_module = "res://world/building/recipes/Props/PublicRecipes.gd"
	recipe_function = "medicine_cabinet"
	parameter_order = ["name", "mats", "width", "height", "parent"]
	recipe_parameters = {"width": 1.5, "height": 2.2}
