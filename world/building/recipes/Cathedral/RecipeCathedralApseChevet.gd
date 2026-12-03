@tool
extends "../Shared/RecipeComponent.gd"

func _init() -> void:
	recipe_module = "res://world/building/production/rule/CathedralRecipes.gd"
	recipe_function = "cathedral_apse_chevet"
	parameter_order = ["name", "mats", "inner_radius", "outer_radius", "vault_height", "segments", "include_golden_cross", "parent"]
	recipe_parameters = {"inner_radius": 6.5, "outer_radius": 23.0, "vault_height": 33.0, "segments": 5, "include_golden_cross": true}
