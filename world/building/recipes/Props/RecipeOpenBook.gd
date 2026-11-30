@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: production/assembly/FurnitureRecipes.gd :: gen_open_book (the watch log on the desk)
func _init() -> void:
	recipe_module = "res://world/building/recipes/Tables/FurnitureRecipes.gd"
	recipe_function = "open_book"
	parameter_order = ["name", "mats", "width", "depth", "height", "parent"]
	recipe_parameters = {"width": 0.45, "depth": 0.3, "height": 0.055}
