@tool
class_name NewspaperPickup
extends "res://interactables/InteractablePropBase.gd"
## World-space folded 1922 broadsheet newspaper pickup prop.
## Exposes issue_id + inventory item metadata for NewspaperReaderOverlay and SlotInventory.

@export var issue_id: String = NewspaperCatalog.ISSUE_IMPERIAL_TIMES_4812
@export var paper_tint: Color = Color(0.92, 0.88, 0.79)
@export var ink_tint: Color = Color(0.16, 0.14, 0.12)

var _paper_root: Node3D


func _build_visuals() -> void:
	var paper_mat := _make_mat(paper_tint, 0.0, 0.0, 0.90)
	var ink_mat := _make_mat(ink_tint, 0.0, 0.0, 0.85)
	_paper_root = Node3D.new()
	_paper_root.name = "NewspaperVisual"
	add_child(_paper_root)
	_add_box(_paper_root, "FoldedSheet", Vector3(0.34, 0.014, 0.25), Vector3(0.0, 0.007, 0.0), paper_mat, true)
	_add_box(_paper_root, "MastheadStrip", Vector3(0.28, 0.002, 0.036), Vector3(0.0, 0.015, -0.08), ink_mat)
	_add_box(_paper_root, "ColLeft", Vector3(0.12, 0.002, 0.12), Vector3(-0.075, 0.015, 0.025), ink_mat)
	_add_box(_paper_root, "ColRight", Vector3(0.12, 0.002, 0.12), Vector3(0.075, 0.015, 0.025), ink_mat)


func apply_visual_state(state: String) -> void:
	if is_instance_valid(_paper_root):
		_paper_root.visible = state != "collected"


func get_issue() -> NewspaperIssueData:
	return NewspaperCatalog.get_issue(issue_id)


func make_inventory_item() -> Dictionary:
	var issue := get_issue()
	var title := issue.title if issue != null else "报纸"
	return {
		"id": "newspaper_%s" % issue_id,
		"name": title,
		"category": "newspaper",
		"newspaper_id": issue_id,
		"width": 2,
		"height": 1,
		"stackable": false,
	}
