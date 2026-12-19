@tool
extends "res://levels/prologue_imperial_tower/CityPiece.gd"
## W22-inspired tea stall prototypes. Local origin is the contact point in metres.
const Forms := preload("res://world/structure/TeaForms.gd")
@export_enum("Lantern", "Sprig", "FruitDish") var design := "Lantern":
	set(value):
		design = value
		mesh_changed()

func plan_kind() -> String:
	return "tea_piece"

func shape_key() -> Array:
	return []

func rebuild() -> void:
	if is_inside_tree():
		show_mesh(Forms.prototype(design))
		var parent := get_parent()
		_preview.position.y = parent.height if parent != null and "recipe" in parent and "height" in parent and parent.recipe == "Counter" else 0.0
		super()

func batch_hillside(surface: SurfaceTool, inverse: Transform3D) -> void:
	if not is_instance_valid(_preview):
		return
	var table := get_parent()
	if is_visible_in_tree() and _preview.mesh != null and (table == null or not "part" in table or table.part == "BambooTeaStool_Table"):
		Forms.append(surface, _preview.mesh, inverse * _preview.global_transform)
	_preview.free()
