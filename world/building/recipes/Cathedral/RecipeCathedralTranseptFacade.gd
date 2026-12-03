@tool
extends "../Shared/RecipeComponent.gd"

func _init() -> void:
	recipe_module = "res://world/building/production/rule/CathedralRecipes.gd"
	recipe_function = "cathedral_transept_facade"
	parameter_order = ["name", "mats", "width", "height", "rose_radius", "gable_height", "parent"]
	recipe_parameters = {"width": 14.5, "height": 34.0, "rose_radius": 6.55, "gable_height": 11.0}
