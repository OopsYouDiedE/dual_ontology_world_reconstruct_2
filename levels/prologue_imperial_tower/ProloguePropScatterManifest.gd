class_name ProloguePropScatterManifest
extends RefCounted
## Deterministic, hand-curated 10-segment Chongqing world-space prop scatter manifest
## for res://assets/architecture/prologue/UrbanBotanicalPropsKit.glb.
##
## Supplies batch MultiMeshInstance3D placement transforms (<= 12 extra draw calls)
## while honoring all S1 sky-LOS, S4 cliff-walkway, S5/S6 vertical clearance,
## and S7/S8/S10 ceremonial corridor constraints.

const StreetKit := preload("res://world/structure/StreetKit.gd")

const Prop := preload("res://levels/prologue_imperial_tower/StreetProp.gd")
const PROP_NAMES := Prop.PROP_NAMES
const NO_SHADOW_PROPS := [
	"StoneDrainGrate_Curb",
	"HangingClothSign_Banner",
]


static func get_scatter_entries() -> Dictionary:
	var layout := preload("res://levels/prologue_imperial_tower/StreetFurniture.tscn").instantiate()
	var recipe := _read_layout(layout)
	layout.free()
	return recipe


static func _read_layout(layout: Node) -> Dictionary:
	var recipe := {}
	for key in PROP_NAMES:
		recipe[key] = []
	_collect_parts(layout, Transform3D.IDENTITY, recipe)
	return recipe


static func _collect_parts(group: Node, parent_xf: Transform3D, recipe: Dictionary) -> void:
	for item in group.get_children():
		if not item is Node3D or not item.visible:
			continue
		var xf: Transform3D = parent_xf * item.transform
		if item is Prop:
			if recipe.has(item.part):
				recipe[item.part].append(xf)
		else:
			_collect_parts(item, xf, recipe)


static func _collect_meshes(node: Node, out_map: Dictionary) -> void:
	StreetKit.collect(node, out_map)


static func populate_multimeshes(
	parent: Node3D,
	kit_scene: PackedScene,
	shadow_mode: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
) -> int:
	if parent == null or kit_scene == null:
		return 0
	var markers: Array[Node] = parent.get_children()
	var recipe := _read_layout(parent)
	var count := StreetKit.assemble(parent, kit_scene, recipe, shadow_mode, NO_SHADOW_PROPS)
	if count > 0:
		preload("res://levels/prologue_imperial_tower/PrologueStreetParts.gd").add_colliders(parent, recipe)
		for marker in markers:
			parent.remove_child(marker)
			marker.free()
	return count
