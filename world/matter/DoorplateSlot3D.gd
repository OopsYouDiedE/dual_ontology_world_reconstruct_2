@tool
extends Node3D
class_name DoorplateSlot3D
## M-01 copper dormitory doorplate plaque. Dynamically displays `base_number + shift_offset`
## when its parent HilbertCorridor3D shifts doorplates (n -> n+1).

const TAG := &"doorplate_slot"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")

const COLOR_COPPER := Color("c4785a")

@export var corridor_id := "dorm_west":
	set(v):
		corridor_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(1, 20, 1) var base_number := 1:
	set(v):
		base_number = v
		current_plate = base_number
		_sync_plate_label()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

var current_plate := 1
var _vis_root: Node3D
var _plate_label: Label3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	current_plate = base_number
	if not Engine.is_editor_hint():
		_rebuild_visuals()
	_sync_plate_label()
	_redraw()

func corridor_key() -> String:
	return Facts.sanitize_id(corridor_id if corridor_id.strip_edges() != "" else "dorm")

func set_shift(offset: int) -> void:
	current_plate = base_number + maxi(0, offset)
	_sync_plate_label()

func reset_state() -> void:
	current_plate = base_number
	_sync_plate_label()

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if corridor_id.strip_edges() == "":
		out.append("DoorplateSlot3D '%s': corridor_id is empty." % name)
	if base_number < 1:
		out.append("DoorplateSlot3D '%s': base_number must be >= 1." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "DoorplateVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	var plaque := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.32, 0.22, 0.04)
	plaque.mesh = pm
	plaque.position = Vector3(0.0, 1.75, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = COLOR_COPPER
	pmat.metallic = 0.78
	pmat.roughness = 0.3
	plaque.material_override = pmat
	_vis_root.add_child(plaque)

	_plate_label = Label3D.new()
	_plate_label.position = Vector3(0.0, 1.75, 0.03)
	_plate_label.pixel_size = 0.004
	_plate_label.modulate = Color("fff0d4")
	_vis_root.add_child(_plate_label)
	_sync_plate_label()

func _sync_plate_label() -> void:
	if _plate_label != null and is_instance_valid(_plate_label):
		_plate_label.text = "No.%d" % current_plate

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.36, 0.26, 0.08), Vector3(0.0, 1.75, 0.0), COLOR_COPPER))
	var tag := Gizmo.label("M-01 #%d (%s)" % [base_number, corridor_key()], COLOR_COPPER, 0.003)
	tag.position = Vector3(0.0, 2.08, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
