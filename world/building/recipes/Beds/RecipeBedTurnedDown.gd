@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: production/assembly/SpecialRecipes.gd :: gen_bed_turned_down
func _init() -> void:
	recipe_module = "res://world/building/recipes/Props/SpecialRecipes.gd"
	recipe_function = "bed_turned_down"
	parameter_order = ["name", "mats", "width", "length", "height", "medical", "parent"]
	recipe_parameters = {"width": 1.15, "length": 2.15, "height": 0.52, "medical": false}
