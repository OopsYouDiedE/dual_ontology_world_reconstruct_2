@tool
extends "../Shared/RecipeComponent.gd"

func _init() -> void:
	recipe_module = "res://world/building/production/rule/CathedralRecipes.gd"
	recipe_function = "cathedral_grand_organ"
	parameter_order = ["name", "mats", "width", "height", "depth", "tower_count", "parent"]
	recipe_parameters = {"width": 10.0, "height": 13.5, "depth": 4.2, "tower_count": 5}
