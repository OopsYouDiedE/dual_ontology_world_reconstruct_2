@tool
extends "../Shared/RecipeComponent.gd"

func _init() -> void:
	recipe_module = "res://world/building/production/rule/CathedralRecipes.gd"
	recipe_function = "cathedral_crossing_spire"
	parameter_order = ["name", "mats", "base_width", "spire_height", "stage_count", "include_apostles", "parent"]
	recipe_parameters = {"base_width": 7.6, "spire_height": 54.0, "stage_count": 2, "include_apostles": true}
