@tool
extends "../Shared/RecipeComponent.gd"

func _init() -> void:
	recipe_module = "res://world/building/production/rule/CathedralRecipes.gd"
	recipe_function = "cathedral_west_rose_tier"
	parameter_order = ["name", "mats", "width", "tier_height", "rose_radius", "flank_depth", "parent"]
	recipe_parameters = {"width": 43.5, "tier_height": 15.0, "rose_radius": 4.8, "flank_depth": 12.0}
