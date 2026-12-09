@tool
extends Node3D
class_name NotaryReissueDesk3D
## I-01 anti-softlock notary reissue desk.
## Restores `identity_living = true` (clears GHOST_DEREGISTERED) when triggered via `notary_reissue:<id>`.

const TAG := &"notary_reissue"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_REISSUE := Color("5cd69a")
const COLOR_INDIGO := Color("5c7ec4")

@export var desk_id := "notary_desk_01":
	set(v):
		desk_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var reissue_cost_label := "铜印验身（清除无籍态）"
@export_range(0.0, 10.0, 0.25) var cooldown_seconds := 1.0
@export var auto_interactable := true

var _vis_root: Node3D
var _seal_mesh: MeshInstance3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_rebuild_visuals()
		if auto_interactable:
			_ensure_interactable()
	_sync_interactable()
	_redraw()

func resolved_id() -> String:
	return desk_id.strip_edges() if desk_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func resolved_action() -> String:
	return "notary_reissue:" + fact_id()

func published_facts() -> PackedStringArray:
	return PackedStringArray([
		"identity_state",
		"identity_living",
		"identity_voided",
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if desk_id.strip_edges() == "":
		out.append("NotaryReissueDesk3D '%s': desk_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "i01_notary_" + fact_id()
	it.title_zh = "公证复籍补录台"
	it.title_en = "Notary Reissue Desk"
	it.verb_zh = "盖印复籍"
	it.verb_en = "Reissue living seal"
	it.action_id = resolved_action()
	it.position = Vector3(0.0, 0.96, 0.0)
	it.anchor_offset = Vector3(0.0, 0.20, 0.0)
	it.dist_selected = 3.2
	it.dist_activatable = 4.6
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
	_vis_root.name = "NotaryVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.95, 0.88, 0.65)
	base.mesh = bm
	base.position = Vector3(0.0, 0.44, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("2a3548")
	bmat.roughness = 0.65
	base.material_override = bmat
	_vis_root.add_child(base)

	_seal_mesh = MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.09
	sm.bottom_radius = 0.11
	sm.height = 0.14
	_seal_mesh.mesh = sm
	_seal_mesh.position = Vector3(0.0, 0.95, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = COLOR_REISSUE
	smat.emission_enabled = true
	smat.emission = COLOR_REISSUE
	smat.emission_energy_multiplier = 2.0
	_seal_mesh.material_override = smat
	_vis_root.add_child(_seal_mesh)

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(1.0, 1.0, 0.7), Vector3(0.0, 0.5, 0.0), COLOR_REISSUE))
	var tag := Gizmo.label("I-01 复籍补录台 · %s" % fact_id(), COLOR_INDIGO, 0.0032)
	tag.position = Vector3(0.0, 1.4, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
