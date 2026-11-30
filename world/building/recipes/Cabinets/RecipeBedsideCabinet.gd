@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: production/assembly/SpecialRecipes.gd :: gen_cabinet
func _init() -> void:
	recipe_module = "res://world/building/recipes/Props/SpecialRecipes.gd"
	recipe_function = "cabinet"
	parameter_order = ["name", "mats", "width", "depth", "height", "drawers", "parent"]
	recipe_parameters = {"width": 0.60, "depth": 0.48, "height": 0.58, "drawers": 1}
