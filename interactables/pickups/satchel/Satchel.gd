@tool
class_name Satchel
extends InteractablePropBase
## 1900s detective leather messenger satchel pickup (body only, no shoulder strap).
## Equips the 4x2 "detective_satchel" bag container (8 cells) into SlotInventory.

const SATCHEL_ID := "detective_satchel"
const SATCHEL_EXTRA_SLOTS := 8

var _visual_root: Node3D = null


func _init() -> void:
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
	var body_leather := _make_mat(Color(0.24, 0.13, 0.075), 0.0, 0.04, 0.62)
	var flap_leather := _make_mat(Color(0.28, 0.155, 0.088), 0.0, 0.05, 0.54)
	var dark_leather := _make_mat(Color(0.15, 0.08, 0.045), 0.0, 0.05, 0.52)
	var stitch_trim := _make_mat(Color(0.62, 0.48, 0.30), 0.0, 0.0, 0.78)
	var brass_mat := _make_mat(Color(0.76, 0.58, 0.24), 0.0, 0.85, 0.28)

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

	# Twin vertical buckle straps & antique brass clasp buckles (no shoulder strap!)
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
		"Detective Satchel",
		InventoryItemData.SIZE_LARGE,
		Vector2i(2, 2),
		String(InventoryItemData.CONTAINER_BAG),
		8,
		"4x2 leather detective satchel",
		"detective_satchel",
		Vector2i(4, 2),
		true
	)


func equip_to_inventory(inv: Node) -> int:
	if inv == null or not is_instance_valid(inv):
		return 0
	var added_slot: Variant = inv.call("add_item", make_satchel_item())
	if String(added_slot).is_empty():
		return 0
	set_visual_state("equipped")
	return SATCHEL_EXTRA_SLOTS
