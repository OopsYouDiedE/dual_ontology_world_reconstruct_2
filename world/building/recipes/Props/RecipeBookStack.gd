@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: production/assembly/StudyRecipes.gd :: gen_book_stack (Stack of hardbacks)
func _init() -> void:
	recipe_module = "res://world/building/production/assembly/StudyRecipes.gd"
	recipe_function = "book_stack"
	parameter_order = ["name", "mats", "count", "seed", "parent"]
	recipe_parameters = {"count": 3, "seed": 3}
