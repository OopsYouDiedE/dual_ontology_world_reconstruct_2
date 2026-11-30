@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: production/assembly/SpecialRecipes.gd :: gen_pocket_watch
func _init() -> void:
	recipe_module = "res://world/building/recipes/Props/SpecialRecipes.gd"
	recipe_function = "pocket_watch"
	parameter_order = ["name", "mats", "scale", "parent"]
	recipe_parameters = {"scale": 1.6}
