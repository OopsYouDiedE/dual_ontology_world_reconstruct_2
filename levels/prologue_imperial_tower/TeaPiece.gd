@tool
extends "res://levels/prologue_imperial_tower/CityPiece.gd"
## W22-inspired tea stall prototypes. Local origin is the contact point in metres.
const Forms := preload("res://world/structure/TeaForms.gd")
@export_enum("Lantern", "Sprig", "FruitDish") var design := "Lantern":
	set(value):
		design = value
		shape_changed()

func shape_key() -> Array:
	return [design]

func rebuild() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		show_mesh(Forms.prototype(design))
		super()

func emit_tableware(surface: SurfaceTool, inverse: Transform3D) -> void:
	if not is_visible_in_tree():
		return
	var table := get_parent()
	if "part" in table and table.part != "BambooTeaStool_Table":
		return
	Forms.append(surface, Forms.prototype(design), inverse * global_transform)
