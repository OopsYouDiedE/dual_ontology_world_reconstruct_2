@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: production/assembly/StudyRecipes.gd :: gen_high_back_chair (High-backed study chair)
func _init() -> void:
	recipe_module = "res://world/building/production/assembly/StudyRecipes.gd"
	recipe_function = "high_back_chair"
	parameter_order = ["name", "mats", "width", "depth", "seat_height", "back_height", "parent"]
	recipe_parameters = {"width": 0.5, "depth": 0.5, "seat_height": 0.47, "back_height": 1.18}
