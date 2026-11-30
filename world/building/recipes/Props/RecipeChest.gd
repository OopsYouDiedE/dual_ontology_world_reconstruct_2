@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: production/assembly/SpecialRecipes.gd :: gen_chest
func _init() -> void:
	recipe_module = "res://world/building/recipes/Props/SpecialRecipes.gd"
	recipe_function = "chest"
	parameter_order = ["name", "mats", "width", "depth", "height", "parent"]
	recipe_parameters = {"width": 0.62, "depth": 0.42, "height": 0.40}
