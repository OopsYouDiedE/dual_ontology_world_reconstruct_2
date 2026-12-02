@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: production/assembly/StudyRecipes.gd :: gen_pedestal_desk (Victorian twin-pedestal writing desk)
func _init() -> void:
	recipe_module = "res://world/building/production/assembly/StudyRecipes.gd"
	recipe_function = "pedestal_desk"
	parameter_order = ["name", "mats", "width", "depth", "height", "parent"]
	recipe_parameters = {"width": 1.5, "depth": 0.8, "height": 0.77}
