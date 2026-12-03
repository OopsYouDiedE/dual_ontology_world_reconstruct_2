@tool
extends "../Shared/RecipeComponent.gd"

func _init() -> void:
	recipe_module = "res://world/building/production/rule/CathedralRecipes.gd"
	recipe_function = "cathedral_flying_buttress"
	parameter_order = ["name", "mats", "span", "pier_height", "spring_height", "target_height", "double_tier", "pinnacle_height", "parent"]
	recipe_parameters = {"span": 15.0, "pier_height": 28.0, "spring_height": 21.5, "target_height": 31.8, "double_tier": true, "pinnacle_height": 8.5}
