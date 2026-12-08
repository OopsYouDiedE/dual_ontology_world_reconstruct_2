@tool
extends Node3D
class_name FragileTriggerProp3D
## P-07 delicate nucleation trigger prop (silver needle / glass vial) inside a SupercooledZone3D.
## Approaching without holding breath (or moving above safe speed) knocks it over and triggers
## instant flash-freeze; can also be intentionally triggered via `nucleate_prop:<zone>:<prop>`.

const TAG := &"fragile_prop"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_ICE := Color("66b8d9")
const COLOR_BROKEN := Color("c2f0ff")

@export var zone_id := "ice_cellar":
	set(v):
		zone_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var prop_id := "silver_needle":
	set(v):
		prop_id = v
		_sync_interactable()
		_redraw()

@export_range(0.4, 2.5, 0.1) var bump_radius := 1.1:
	set(v):
		bump_radius = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var auto_interactable := true

var triggered := false
var _vis_root: Node3D
var _prop_mesh: MeshInstance3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_rebuild_visuals()
		if auto_interactable:
			_ensure_interactable()
	_sync_interactable()
	_redraw()

func zone_key() -> String:
	return Facts.sanitize_id(zone_id if zone_id.strip_edges() != "" else "")

func prop_key() -> String:
	return Facts.sanitize_id(prop_id if prop_id.strip_edges() != "" else str(name))

func resolved_action() -> String:
	return "nucleate_prop:%s:%s" % [zone_key(), prop_key()]

func set_triggered(v: bool) -> void:
	if triggered == v:
		return
	triggered = v
	_sync_visuals()

func reset_state() -> void:
	set_triggered(false)

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if zone_id.strip_edges() == "":
		out.append("FragileTriggerProp3D '%s': zone_id is empty." % name)
	if bump_radius < 0.4:
		out.append("FragileTriggerProp3D '%s': bump_radius is too small (%.2fm)." % [name, bump_radius])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "p07_prop_%s_%s" % [zone_key(), prop_key()]
	it.title_zh = "桌边银针 / 易碎玻璃杯"
	it.title_en = "Fragile Nucleation Prop"
	it.verb_zh = "碰落触发瞬冻"
	it.verb_en = "Tip over to flash-freeze"
	it.action_id = resolved_action()
	it.position = Vector3(0.0, 0.85, 0.0)
	it.dist_activatable = 2.0
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("Interactable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", resolved_action())

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "FragileVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	var ped := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.16
	pm.bottom_radius = 0.2
	pm.height = 0.78
	ped.mesh = pm
	ped.position = Vector3(0.0, 0.39, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("3c3630")
	pmat.roughness = 0.7
	ped.material_override = pmat
	_vis_root.add_child(ped)

	_prop_mesh = MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.04
	gm.bottom_radius = 0.05
	gm.height = 0.22
	_prop_mesh.mesh = gm
	_prop_mesh.position = Vector3(0.0, 0.89, 0.0)
	_vis_root.add_child(_prop_mesh)
	_sync_visuals()

func _sync_visuals() -> void:
	if _prop_mesh == null or not is_instance_valid(_prop_mesh):
		return
	var mat := StandardMaterial3D.new()
	if triggered:
		_prop_mesh.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		mat.albedo_color = COLOR_BROKEN
		mat.emission_enabled = true
		mat.emission = COLOR_BROKEN
		mat.emission_energy_multiplier = 2.0
	else:
		_prop_mesh.rotation = Vector3.ZERO
		mat.albedo_color = COLOR_ICE
		mat.emission_enabled = true
		mat.emission = COLOR_ICE
		mat.emission_energy_multiplier = 0.9
	_prop_mesh.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(bump_radius * 2.0, 1.1, bump_radius * 2.0), Vector3(0.0, 0.55, 0.0), COLOR_ICE))
	var tag := Gizmo.label("P-07 易碎物 · %s (%s)" % [prop_key(), zone_key()], COLOR_ICE, 0.003)
	tag.position = Vector3(0.0, 1.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
