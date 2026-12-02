@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: production/assembly/StudyRecipes.gd :: gen_loose_papers (Loose written sheets)
func _init() -> void:
	recipe_module = "res://world/building/production/assembly/StudyRecipes.gd"
	recipe_function = "loose_papers"
	parameter_order = ["name", "mats", "count", "seed", "parent"]
	recipe_parameters = {"count": 3, "seed": 5}
