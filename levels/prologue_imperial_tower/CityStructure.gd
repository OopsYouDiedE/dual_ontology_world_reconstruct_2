@tool
extends LevelStructure3D
## GLB instances keep their imported geometry. Preview the same local cuts as F6.
func _ready() -> void:
	super()
	if not has_meta(&"_joints_fitted"):
		preload("res://levels/prologue_imperial_tower/PrologueChongqingManifest.gd").fit_joints(self)
		set_meta(&"_joints_fitted", true)
	if not Engine.is_editor_hint():
		preload("res://levels/prologue_imperial_tower/StreetClosures.gd").new().build(self)
		if get_tree().current_scene == self:
			var props := get_node_or_null("UrbanBotanicalProps")
			if props != null:
				var scatter := preload("res://levels/prologue_imperial_tower/ProloguePropScatterManifest.gd")
				scatter.populate_multimeshes(props, scatter.Prop.Source)
			var basin := get_node_or_null("BasinDistrict")
			if basin != null and basin.has_method("generate"):
				basin.generate(false)


func refresh_summary() -> void:
	super()
	var pieces := _collect(func(node): return node is StructurePiece3D)
	summary = "ArchBuilder: %d city pieces\n" % pieces.size() + summary


func _validate_property(property: Dictionary) -> void:
	# Derived editor feedback must not override a nested instance on save.
	if property.name == &"summary":
		property.usage = PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY
