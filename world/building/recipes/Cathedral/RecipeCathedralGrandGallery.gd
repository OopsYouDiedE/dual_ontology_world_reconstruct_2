@tool
extends "../Shared/RecipeComponent.gd"

func _init() -> void:
	recipe_module = "res://world/building/production/rule/CathedralRecipes.gd"
	recipe_function = "cathedral_grand_gallery"
	parameter_order = ["name", "mats", "width", "depth", "height", "bay_count", "has_chimeras", "parent"]
	recipe_parameters = {"width": 43.5, "depth": 3.0, "height": 5.5, "bay_count": 24, "has_chimeras": true}
