@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Potted plant (production/assembly/ResidentialRecipes.gd :: potted_plant)
func _init() -> void:
	recipe_module = "res://world/building/recipes/Props/ResidentialRecipes.gd"
	recipe_function = "potted_plant"
	parameter_order = ["name", "mats", "height", "pot_radius", "seed", "parent"]
	recipe_parameters = {"height": 0.95, "pot_radius": 0.22, "seed": 3}
