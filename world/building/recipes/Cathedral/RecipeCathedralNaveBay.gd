@tool
extends "../Shared/RecipeComponent.gd"

func _init() -> void:
	recipe_module = "res://world/building/production/rule/CathedralRecipes.gd"
	recipe_function = "cathedral_nave_bay"
	parameter_order = ["name", "mats", "bay_length", "nave_width", "aisle_width", "vault_height", "include_pews", "parent"]
	recipe_parameters = {"bay_length": 12.0, "nave_width": 13.0, "aisle_width": 5.9, "vault_height": 33.0, "include_pews": true}
