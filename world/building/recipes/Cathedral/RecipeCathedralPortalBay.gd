@tool
extends "../Shared/RecipeComponent.gd"

func _init() -> void:
	recipe_module = "res://world/building/production/rule/CathedralRecipes.gd"
	recipe_function = "cathedral_portal_bay"
	parameter_order = ["name", "mats", "span", "height", "depth", "orders", "has_gable", "door_width", "door_height", "parent"]
	recipe_parameters = {"span": 12.6, "height": 19.8, "depth": 3.2, "orders": 5, "has_gable": false, "door_width": 4.6, "door_height": 5.0}
