@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: kit/lighting.py :: banker_lamp
func _init() -> void:
	recipe_module = "res://world/building/recipes/Lighting/LightingRecipes.gd"
	recipe_function = "banker_lamp"
	parameter_order = ["name", "mats", "height", "width", "parent", "light", "light_energy"]
	recipe_parameters = {"height": 0.55, "width": 0.43, "light": true, "light_energy": 8.0}
