@tool
extends Node3D
class_name StarLockedChest3D
## T-03 star-aligned iron coffer.
## Prying off-alignment (`pry_star_chest:<id>` while `stars_aligned_<armillary>` is false) triggers
## star-skew backlash (adds `pry_penalty_seconds` to the closed cycle / shaves alignment window).
## Opening during alignment cleanly unlocks the coffer (`star_chest_opened_<id> = true`).

const TAG := &"star_chest"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_STAR := Color("7d8ce0")
const COLOR_OPEN := Color("5cd69a")
const COLOR_BACKLASH := Color("e84855")

@export var chest_id := "star_coffer":
	set(v):
		chest_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var armillary_id := "crypt_sky":
	set(v):
		armillary_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(5.0, 90.0, 5.0) var pry_penalty_seconds := 30.0
@export var auto_interactable := true

var opened := false
var _vis_root: Node3D
var _seal_mesh: MeshInstance3D
var _vis_state := "locked"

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
	return chest_id.strip_edges() if chest_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func armillary_key() -> String:
	return Facts.sanitize_id(armillary_id) if armillary_id.strip_edges() != "" else ""

func pry_action() -> String:
	return "pry_star_chest:" + fact_id()

func set_opened(v: bool) -> void:
	opened = v
	_vis_state = "open" if v else "locked"
	_sync_visuals()

func flash_backlash() -> void:
	if not opened:
		_vis_state = "backlash"
		_sync_visuals()

func reset_state() -> void:
	set_opened(false)

func published_facts() -> PackedStringArray:
	return PackedStringArray(["star_chest_opened_" + fact_id()])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if chest_id.strip_edges() == "":
		out.append("StarLockedChest3D '%s': chest_id is empty." % name)
	if armillary_id.strip_edges() == "":
		out.append("StarLockedChest3D '%s': armillary_id is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactable() -> void:
	if get_node_or_null("PryInteractable") != null:
		return
	var it := Interactable.new()
	it.name = "PryInteractable"
	it.interactable_id = "t03_chest_" + fact_id()
	it.title_zh = "星位铁匣"
	it.title_en = "Star-Locked Iron Coffer"
	it.verb_zh = "开启/撬动铁匣"
	it.verb_en = "Open / Pry coffer"
	it.action_id = pry_action()
	it.position = Vector3(0.0, 0.65, 0.0)
	it.dist_activatable = 2.4
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("PryInteractable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", pry_action())

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "ChestVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.85, 0.56, 0.55)
	body.mesh = bm
	body.position = Vector3(0.0, 0.28, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("2e3038")
	bmat.metallic = 0.78
	bmat.roughness = 0.35
	body.material_override = bmat
	_vis_root.add_child(body)

	_seal_mesh = MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.26, 0.08, 0.26)
	_seal_mesh.mesh = sm
	_seal_mesh.position = Vector3(0.0, 0.6, 0.0)
	_vis_root.add_child(_seal_mesh)
	_sync_visuals()

func _sync_visuals() -> void:
	if _seal_mesh == null or not is_instance_valid(_seal_mesh):
		return
	var mat := StandardMaterial3D.new()
	match _vis_state:
		"open":
			mat.albedo_color = COLOR_OPEN
			mat.emission_enabled = true
			mat.emission = COLOR_OPEN
			mat.emission_energy_multiplier = 1.6
		"backlash":
			mat.albedo_color = COLOR_BACKLASH
			mat.emission_enabled = true
			mat.emission = COLOR_BACKLASH
			mat.emission_energy_multiplier = 2.4
		_:
			mat.albedo_color = COLOR_STAR
			mat.emission_enabled = true
			mat.emission = COLOR_STAR
			mat.emission_energy_multiplier = 0.9
	_seal_mesh.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.9, 0.65, 0.6), Vector3(0.0, 0.325, 0.0), COLOR_STAR))
	var tag := Gizmo.label("T-03 星位铁匣 · %s\n[armillary=%s]" % [fact_id(), armillary_key()], COLOR_STAR, 0.003)
	tag.position = Vector3(0.0, 1.05, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
