@tool
extends "../Shared/RecipeComponent.gd"

func _init() -> void:
	recipe_module = "res://world/building/production/rule/CathedralRecipes.gd"
	recipe_function = "cathedral_crossing_bay"
	parameter_order = ["name", "mats", "width", "length", "vault_height", "include_altar", "parent"]
	recipe_parameters = {"width": 14.0, "length": 13.0, "vault_height": 33.0, "include_altar": true}
