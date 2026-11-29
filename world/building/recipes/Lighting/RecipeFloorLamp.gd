@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Standing reading lamp (production/rule/LightingRecipes.gd :: floor_lamp)
func _init() -> void:
	recipe_module = "res://world/building/recipes/Lighting/LightingRecipes.gd"
	recipe_function = "floor_lamp"
	parameter_order = ["name", "mats", "height", "light", "light_energy", "parent"]
	recipe_parameters = {"height": 1.45, "light": true, "light_energy": 6.0}
