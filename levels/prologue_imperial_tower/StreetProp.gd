@tool
extends "res://levels/prologue_imperial_tower/CityPiece.gd"
## Editor mesh only. At runtime the parent batches the saved local transforms.
const Kit := preload("res://world/structure/StreetKit.gd")
const Source := preload("res://assets/architecture/prologue/UrbanBotanicalPropsKit.glb")
const PROP_NAMES: PackedStringArray = [
	"HuanggeTree_CliffRoot",
	"HuanggeTree_PlazaCanopy",
	"HuanggeTree_WallSapling",
	"CastIronGasLamp_1900",
	"WoodenTelegraphPole_1900",
	"StoneBollard_Chain",
	"BambooTeaStool_Table",
	"EnamelStreetSign_Post",
	"CoalBrazier_Stove",
	"StoneDrainGrate_Curb",
	"HangingClothSign_Banner",
	"WoodenHandcart_RickshawWheel",
]


static var meshes := {}

@export var part := "CastIronGasLamp_1900":
	set(value):
		part = value
		shape_changed()

func rebuild() -> void:
	if not Engine.is_editor_hint():
		return
	if meshes.is_empty():
		var source := Source.instantiate()
		if source != null:
			Kit.collect(source, meshes)
			source.free()
	show_mesh(meshes.get(part))
	super()

func _validate_property(property: Dictionary) -> void:
	if property.name == &"part":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(PROP_NAMES)
