@tool
extends LevelStructure3D
## GLB instances keep their imported geometry. Preview the same local cuts as F6.
func _ready() -> void:
	super()
	preload("res://levels/prologue_imperial_tower/PrologueChongqingManifest.gd").fit_joints(self)
	if not Engine.is_editor_hint():
		preload("res://levels/prologue_imperial_tower/StreetClosures.gd").new().build(self)
		if get_tree().current_scene == self:
			var scatter := preload("res://levels/prologue_imperial_tower/ProloguePropScatterManifest.gd")
			scatter.populate_multimeshes($UrbanBotanicalProps, scatter.Prop.Source)
			$BasinDistrict.generate(false)


func refresh_summary() -> void:
	super()
	var pieces := _collect(func(node): return node is StructurePiece3D)
	summary = "ArchBuilder: %d city pieces\n" % pieces.size() + summary


func _validate_property(property: Dictionary) -> void:
	# Derived editor feedback must not override a nested instance on save.
	if property.name == &"summary":
		property.usage = PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY
