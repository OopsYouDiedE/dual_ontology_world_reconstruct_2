@tool
extends "../Shared/RecipeComponent.gd"

func _init() -> void:
	recipe_module = "res://world/building/production/rule/CathedralRecipes.gd"
	recipe_function = "cathedral_bell_tower"
	parameter_order = ["name", "mats", "width", "depth", "height", "louver_count", "pinnacle_height", "parent"]
	recipe_parameters = {"width": 14.3, "depth": 11.4, "height": 24.0, "louver_count": 12, "pinnacle_height": 3.2}
