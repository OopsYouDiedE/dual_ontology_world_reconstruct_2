@tool
extends "../Shared/RecipeComponent.gd"

func _init() -> void:
	recipe_module = "res://world/building/production/rule/CathedralRecipes.gd"
	recipe_function = "cathedral_kings_gallery"
	parameter_order = ["name", "mats", "width", "height", "depth", "statue_count", "has_balustrade", "parent"]
	recipe_parameters = {"width": 43.5, "height": 4.6, "depth": 2.6, "statue_count": 28, "has_balustrade": true}
