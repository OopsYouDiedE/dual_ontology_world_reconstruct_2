@tool
class_name Satchel
extends InteractablePropBase
## 1900s detective leather messenger satchel pickup.
## Equips the 4x2 "detective_satchel" bag container (8 cells) into SlotInventory.

const SATCHEL_ID := "detective_satchel"
const SATCHEL_EXTRA_SLOTS := 8

var _visual_root: Node3D = null


func _init() -> void:
	prop_material = &"fabric"
	enable_hover_lift = true
	title_key = "[ID:prop_detective_satchel_title]"
	verb_key = "[ID:prop_detective_satchel_equip]"
	anchor_offset = Vector3(0.0, 0.24, 0.0)


func _build_visuals() -> void:
	set_meta(&"whitebox_preserve", true)
	var old_root := get_node_or_null("VisualRoot")
	if is_instance_valid(old_root):
		old_root.queue_free()

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.set_meta(&"whitebox_preserve", true)
	add_child(_visual_root)

	# 1900s dark saddle-brown leather & antique brass materials
	var body_leather := Finish.finish(Finish.hide_color, 0.03, 0.61)
	var flap_leather := Finish.finish(Finish.hide_color.lightened(0.09), 0.03, 0.52)
	var dark_leather := Finish.finish(Finish.hide_color.darkened(0.38), 0.03, 0.65)
	var stitch_trim := Finish.finish(Finish.cord, 0.0, 0.86)
	var brass_mat := Finish.hardware()

	# Bottom-center pivot: y = 0.0 is the base of the satchel.
	# Main pouch body: 0.34m (W) x 0.24m (H) x 0.11m (D)
	_add_box(_visual_root, "PouchBody", Vector3(0.34, 0.24, 0.11), Vector3(0.0, 0.12, 0.0), body_leather)

	# Burnished leather bottom welt / base reinforcement (cleanly proud by 4mm, sits flush at y=0)
	_add_box(_visual_root, "BaseReinforcement", Vector3(0.348, 0.018, 0.118), Vector3(0.0, 0.009, 0.0), dark_leather)

	# Side gusset trim bands (strictly outside x = +-0.170, zero Z-fighting)
	_add_box(_visual_root, "SideGussetLeft", Vector3(0.008, 0.206, 0.092), Vector3(-0.174, 0.122, 0.0), dark_leather)
	_add_box(_visual_root, "SideGussetRight", Vector3(0.008, 0.206, 0.092), Vector3(0.174, 0.122, 0.0), dark_leather)

	# Flat rear document slip pocket on -Z face (body back is z = -0.055)
	_add_box(_visual_root, "BackSlipPocket", Vector3(0.30, 0.15, 0.014), Vector3(0.0, 0.105, -0.062), dark_leather)

	# Top fold leather crown bridging the pouch top into the front flap
	_add_box(_visual_root, "TopFoldCap", Vector3(0.348, 0.022, 0.122), Vector3(0.0, 0.236, 0.003), flap_leather)

	# Slightly angled overhanging front flap (hinged cleanly forward of z = +0.055)
	var flap_pivot := Node3D.new()
	flap_pivot.name = "FrontFlapPivot"
	flap_pivot.position = Vector3(0.0, 0.236, 0.061)
	flap_pivot.rotation_degrees = Vector3(-5.5, 0.0, 0.0)
	flap_pivot.set_meta(&"whitebox_preserve", true)
	_visual_root.add_child(flap_pivot)

	# Flap leather panel (local z: 0.000 .. 0.016)
	_add_box(flap_pivot, "FlapPanel", Vector3(0.346, 0.155, 0.016), Vector3(0.0, -0.0775, 0.008), flap_leather)

	# Subtle stitching trim strip along flap perimeter (local z: 0.016 .. 0.020, proud by 4mm)
	_add_box(flap_pivot, "StitchTrimBottom", Vector3(0.326, 0.006, 0.004), Vector3(0.0, -0.146, 0.018), stitch_trim)
	_add_box(flap_pivot, "StitchTrimLeft", Vector3(0.006, 0.136, 0.004), Vector3(-0.160, -0.075, 0.018), stitch_trim)
	_add_box(flap_pivot, "StitchTrimRight", Vector3(0.006, 0.136, 0.004), Vector3(0.160, -0.075, 0.018), stitch_trim)

	# Twin vertical buckle straps & antique brass clasp buckles
	for side_idx in range(2):
		var sx := -0.095 if side_idx == 0 else 0.095
		var tag := "Left" if side_idx == 0 else "Right"

		# Leather clasp strap (local z: 0.016 .. 0.025, cleanly proud of flap & stitch trim)
		_add_box(flap_pivot, "ClaspStrap" + tag, Vector3(0.028, 0.150, 0.009), Vector3(sx, -0.082, 0.0205), dark_leather)

		# Brass buckle 4-bar frame (local z: 0.024 .. 0.034)
		_add_box(flap_pivot, "BuckleTop" + tag, Vector3(0.038, 0.006, 0.010), Vector3(sx, -0.111, 0.029), brass_mat)
		_add_box(flap_pivot, "BuckleBottom" + tag, Vector3(0.038, 0.006, 0.010), Vector3(sx, -0.145, 0.029), brass_mat)
		_add_box(flap_pivot, "BuckleOuter" + tag, Vector3(0.006, 0.028, 0.010), Vector3(sx - 0.016, -0.128, 0.029), brass_mat)
		_add_box(flap_pivot, "BuckleInner" + tag, Vector3(0.006, 0.028, 0.010), Vector3(sx + 0.016, -0.128, 0.029), brass_mat)

		# Brass center prong & upper strap rivet
		_add_box(flap_pivot, "BuckleProng" + tag, Vector3(0.005, 0.022, 0.006), Vector3(sx, -0.125, 0.033), brass_mat)
		_add_cyl(flap_pivot, "BrassRivet" + tag, 0.005, 0.005, 0.005, Vector3(sx, -0.032, 0.0265), brass_mat, 12, Vector3(90.0, 0.0, 0.0))


func apply_visual_state(state: String) -> void:
	var is_taken := (state == "equipped" or state == "collected")
	visible = not is_taken
	interact_enabled = not is_taken
	var inter := get_node_or_null("Interactable")
	if is_instance_valid(inter):
		inter.set("enabled", interact_enabled)


func make_satchel_item() -> Dictionary:
	return InventoryItemData.make_item(
		"detective_satchel",
		resolve_title(),
		InventoryItemData.SIZE_LARGE,
		Vector2i(2, 2),
		String(InventoryItemData.CONTAINER_BAG),
		8,
		"4x2 leather detective satchel",
		"detective_satchel",
		Vector2i(4, 2),
		true
	)


func equip_to_inventory(inv: Node, wearer: ShoulderPlayer3D = null) -> int:
	if not interact_enabled or inv == null or not is_instance_valid(inv):
		return 0
	var added_slot: Variant = inv.call("add_item", make_satchel_item())
	if String(added_slot).is_empty():
		return 0
	if not Engine.is_editor_hint() and is_inside_tree():
		emit_feel_latch(&"impact_fabric", 0.38, Vector3.UP, {"mass_kg": 1.6})
	set_visual_state("equipped")
	if wearer:
		_wear(wearer)
	return SATCHEL_EXTRA_SLOTS


func _wear(wearer: ShoulderPlayer3D) -> void:
	# Sling the existing bag high across the back, above the hip attachments.
	var sling := Node3D.new()
	sling.name = "WornSatchel"
	add_child(sling)
	_visual_root.reparent(sling, false)
	_visual_root.transform = Transform3D(Basis(Vector3.RIGHT, 0.16) * Basis(Vector3.BACK, 0.23), Vector3(0.013, 1.073, 0.175))
	var leather := Finish.finish(Finish.hide_color.darkened(0.24), 0.03, 0.65)
	var path := PackedVector3Array([
		_visual_root.transform * Vector3(0.16, 0.22, 0),
		Vector3(0.112, 1.389, 0.104), Vector3(0.123, 1.477, 0.052),
		Vector3(0.126, 1.493, -0.023), Vector3(0.12, 1.471, -0.091),
		Vector3(0.075, 1.391, -0.146), Vector3(-0.064, 1.251, -0.151),
		Vector3(-0.161, 1.177, -0.108), Vector3(-0.195, 1.155, -0.04),
		Vector3(-0.184, 1.139, 0.086), _visual_root.transform * Vector3(-0.17, 0.116, 0),
	])
	for i in path.size() - 1:
		var span := path[i + 1] - path[i]
		var along := span.normalized()
		var width := (Vector3.RIGHT if i < 7 else Vector3.UP).slide(along).normalized()
		var strip := _add_box(sling, "ShoulderStrap", Vector3(0.041, span.length() + 0.009, 0.008), path[i].lerp(path[i + 1], 0.5), leather)
		strip.basis = Basis(width, along, width.cross(along))
	wearer.attach_worn_item(sling, "SatchelSocket", ["mixamorig_Spine2", "mixamorig:Spine2", "Spine2", "Chest"], Transform3D.IDENTITY)
	var flap := _visual_root.get_node_or_null("FrontFlapPivot") as Node3D
	if not Engine.is_editor_hint() and is_instance_valid(flap) and flap.is_inside_tree():
		var tw := flap.create_tween()
		tw.tween_property(flap, "rotation_degrees:x", -16.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(flap, "rotation_degrees:x", -5.5, 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
