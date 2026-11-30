@tool
extends "res://world/building/recipes/Shared/RecipeComponent.gd"

# Source: production/assembly/SpecialRecipes.gd :: gen_rules_booklet
func _init() -> void:
	recipe_module = "res://world/building/recipes/Props/SpecialRecipes.gd"
	recipe_function = "rules_booklet"
	parameter_order = ["name", "mats", "scale", "parent"]
	recipe_parameters = {"scale": 1.3}
