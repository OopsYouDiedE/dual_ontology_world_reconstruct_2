@tool
extends PortalPort3D
class_name AffiliatedDoor3D
## C-01 affiliated door / VIP internal shortcut / emergency escape window.
## Inherits PortalPort3D so it naturally participates in QuantumConnectivity no-stranding graphs
## and FactSwitch3D shape switching (shape 0 = locked/closed, shape 1 = open).
## Renders a clear red/green brass status lamp above the lintel so lock state is immediately legible.

const CHECKOUT_DOOR_TAG := &"checkout_door"
const COLOR_LOCKED := Color("ef3b3b")
const COLOR_OPEN := Color("3ee07a")
const COLOR_WINDOW := Color("f08c2e")
const COLOR_VIP := Color("f5c542")

enum DoorRole { STANDARD_AFFILIATED = 0, VIP_RESIDENT_ONLY = 1, EMERGENCY_WINDOW = 2 }

@export var hotel_id := "inn":
	set(v):
		hotel_id = v
		_sync_auto_expression()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var door_role: DoorRole = DoorRole.STANDARD_AFFILIATED:
	set(v):
		door_role = v
		_sync_auto_expression()
		_sync_status_lamp()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

## Automatically derives `expression` from `door_role` and `hotel_id`.
@export var auto_expression := true:
	set(v):
		auto_expression = v
		_sync_auto_expression()
		_redraw()

## Builds a runtime red/green brass lamp above the doorway for clear visual lock feedback.
@export var show_status_lamp := true:
	set(v):
		show_status_lamp = v
		_sync_status_lamp()

var _lamp_mesh: MeshInstance3D
var _lamp_light: OmniLight3D

func _init() -> void:
	# Affiliated doors slam locked or unlock immediately on state change (never hidden behind gaze).
	swap_unseen = false

func _enter_tree() -> void:
	super._enter_tree()
	add_to_group(CHECKOUT_DOOR_TAG)
	_sync_auto_expression()

func _ready() -> void:
	_sync_auto_expression()
	super._ready()
	if not Engine.is_editor_hint() and show_status_lamp:
		_ensure_status_lamp()
	_sync_status_lamp()
	_redraw()

func hotel_key() -> String:
	return Facts.sanitize_id(hotel_id if hotel_id.strip_edges() != "" else "inn")

func derived_expression() -> String:
	var h := hotel_key()
	match door_role:
		DoorRole.STANDARD_AFFILIATED:
			return "not affiliated_locked_" + h
		DoorRole.VIP_RESIDENT_ONLY:
			return "checkout_open_%s and not affiliated_locked_%s" % [h, h]
		DoorRole.EMERGENCY_WINDOW:
			return ""
	return ""

func _sync_auto_expression() -> void:
	if auto_expression:
		expression = derived_expression()

func apply_facts(facts: Dictionary, ctx: Dictionary) -> bool:
	_sync_auto_expression()
	var changed := super.apply_facts(facts, ctx)
	_sync_status_lamp()
	return changed

func _ensure_status_lamp() -> void:
	if _lamp_mesh != null and is_instance_valid(_lamp_mesh):
		return
	var holder := Node3D.new()
	holder.name = "BrassStatusLamp"
	holder.position = Vector3(0.0, opening.y + 0.16, 0.0)
	add_child(holder, false, Node.INTERNAL_MODE_BACK)

	var frame := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(0.26, 0.14, 0.34)
	frame.mesh = fbox
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("5c4426")
	fmat.metallic = 0.65
	fmat.roughness = 0.35
	frame.material_override = fmat
	holder.add_child(frame)

	_lamp_mesh = MeshInstance3D.new()
	var bulb := BoxMesh.new()
	bulb.size = Vector3(0.18, 0.09, 0.38)
	_lamp_mesh.mesh = bulb
	holder.add_child(_lamp_mesh)

	_lamp_light = OmniLight3D.new()
	_lamp_light.omni_range = 2.6
	_lamp_light.omni_attenuation = 1.4
	_lamp_light.light_energy = 1.1
	_lamp_light.shadow_enabled = false
	_lamp_light.position = Vector3(0.0, -0.05, 0.25)
	holder.add_child(_lamp_light)

func _sync_status_lamp() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if not show_status_lamp:
		return
	if _lamp_mesh == null or not is_instance_valid(_lamp_mesh):
		_ensure_status_lamp()
	if _lamp_mesh == null:
		return
	var col := COLOR_OPEN
	if door_role == DoorRole.EMERGENCY_WINDOW:
		col = COLOR_WINDOW
	else:
		col = COLOR_OPEN if is_open() else COLOR_LOCKED
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.2
	_lamp_mesh.material_override = mat
	if _lamp_light != null and is_instance_valid(_lamp_light):
		_lamp_light.light_color = col

func rule_warnings() -> PackedStringArray:
	var out := super.rule_warnings()
	if hotel_id.strip_edges() == "":
		out.append("AffiliatedDoor3D '%s': hotel_id is empty." % name)
	if safe_exit and door_role != DoorRole.EMERGENCY_WINDOW:
		out.append("AffiliatedDoor3D '%s': safe_exit may not be set on an affiliated/VIP gated door." % name)
	return out

func _redraw() -> void:
	if not is_inside_tree():
		return
	var color := COLOR_VIP if door_role == DoorRole.VIP_RESIDENT_ONLY else (COLOR_WINDOW if door_role == DoorRole.EMERGENCY_WINDOW else Color("e8a849"))
	var root := Gizmo.sheet(opening, color, 0.75)
	var role_str: String = PackedStringArray(["AFFILIATED", "VIP_ONLY", "EMERGENCY_WINDOW"])[clampi(int(door_role), 0, 2)]
	var text := "C-01 %s · %s\n%s → %s" % [role_str, hotel_key(), zone, leads_to]
	if not expression.strip_edges().is_empty():
		text += "\nopen if " + expression.strip_edges()
	var tag := Gizmo.label(text, color, 0.0028)
	tag.position = Vector3(0.0, opening.y + 0.32, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
