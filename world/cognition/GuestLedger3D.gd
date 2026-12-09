@tool
extends Node3D
class_name GuestLedger3D
## I-01 diegetic three-choice ink-signing guest ledger / boat ticket desk.
## Left page displays deceased archive names; right page provides three one-press sign options:
##   - ledger_sign:<id>:full            (full name — collides & deregisters if listed in deceased_names)
##   - ledger_sign:<id>:missing_stroke  (taboo omitted final stroke — safe living identity)
##   - ledger_sign:<id>:homophone       (homophone substitution — safe unless listed in deceased_names)

const TAG := &"guest_ledger"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_INDIGO := Color("5c7ec4")
const COLOR_SAFE := Color("5cd69a")
const COLOR_VOID := Color("d9526b")

@export var ledger_id := "lobby_register":
	set(v):
		ledger_id = v
		_sync_interactables()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var deceased_names := PackedStringArray(["沈清安 / S. Vance", "林伯衡 / B. Lin", "周允执 / Y. Zhou"]):
	set(v):
		deceased_names = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var option_exact_name := "沈清安 / S. Vance":
	set(v):
		option_exact_name = v
		_sync_interactables()
		_redraw()

@export var option_taboo_name := "沈清宀（缺末笔） / S. Vanc-":
	set(v):
		option_taboo_name = v
		_sync_interactables()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var option_homophone_name := "沈青岸 / S. Vain":
	set(v):
		option_homophone_name = v
		_sync_interactables()
		_redraw()

@export var allow_resign := true
@export var auto_interactable := true

var _vis_root: Node3D
var _stamp_mesh: MeshInstance3D
var _vis_state := "idle" # "idle" | "safe" | "void"

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_rebuild_visuals()
		if auto_interactable:
			_ensure_interactables()
	_sync_interactables()
	_redraw()

func resolved_id() -> String:
	return ledger_id.strip_edges() if ledger_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func action_for(mode: String) -> String:
	return "ledger_sign:%s:%s" % [fact_id(), mode]

func name_for_mode(mode: String) -> String:
	match mode:
		"full":
			return option_exact_name
		"missing_stroke":
			return option_taboo_name
		"homophone":
			return option_homophone_name
		_:
			return option_exact_name

func is_deceased_name(candidate: String) -> bool:
	var c := candidate.strip_edges()
	if c == "":
		return false
	for d in deceased_names:
		if d.strip_edges() == c:
			return true
	return false

func can_trigger_collision() -> bool:
	return is_deceased_name(option_exact_name) or is_deceased_name(option_homophone_name)

func set_visual_state(state: String) -> void:
	if state == _vis_state:
		return
	_vis_state = state
	_sync_visuals()

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"identity_state",
		"identity_living",
		"identity_voided",
		"name_collision_risk",
		"ledger_signed_" + id,
		"ledger_collided_" + id,
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if ledger_id.strip_edges() == "":
		out.append("GuestLedger3D '%s': ledger_id is empty." % name)
	if deceased_names.is_empty():
		out.append("GuestLedger3D '%s': deceased_names is empty; name-taboo mechanic has no collision target." % name)
	if is_deceased_name(option_taboo_name):
		out.append("GuestLedger3D '%s': option_taboo_name collides with deceased_names; player must have a safe taboo option." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactables() -> void:
	_make_sign_interactable("SignFullInteractable", "full", "正楷全名：" + option_exact_name, "Full Name: " + option_exact_name, Vector3(-0.32, 0.96, 0.15))
	_make_sign_interactable("SignMissingStrokeInteractable", "missing_stroke", "缺笔避讳：" + option_taboo_name, "Missing Stroke: " + option_taboo_name, Vector3(0.0, 0.96, 0.15))
	_make_sign_interactable("SignHomophoneInteractable", "homophone", "同音改字：" + option_homophone_name, "Homophone: " + option_homophone_name, Vector3(0.32, 0.96, 0.15))

func _make_sign_interactable(node_name: String, mode: String, title_zh: String, title_en: String, pos: Vector3) -> void:
	if get_node_or_null(node_name) != null:
		return
	var it := Interactable.new()
	it.name = node_name
	it.interactable_id = "i01_%s_%s" % [fact_id(), mode]
	it.title_zh = title_zh
	it.title_en = title_en
	it.verb_zh = "蘸墨落款"
	it.verb_en = "Sign ledger"
	it.action_id = action_for(mode)
	it.position = pos
	it.anchor_offset = Vector3(0.0, 0.14, 0.0)
	it.dist_activatable = 2.6
	add_child(it)

func _sync_interactables() -> void:
	for pair in [
		["SignFullInteractable", "full"],
		["SignMissingStrokeInteractable", "missing_stroke"],
		["SignHomophoneInteractable", "homophone"],
	]:
		var it := get_node_or_null(pair[0])
		if it != null and it.get("action_id") != null:
			it.set("action_id", action_for(pair[1]))

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "LedgerVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	# Desk base
	var desk := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(1.2, 0.88, 0.72)
	desk.mesh = dm
	desk.position = Vector3(0.0, 0.44, 0.0)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color("3b2c22")
	dmat.roughness = 0.7
	desk.material_override = dmat
	_vis_root.add_child(desk)

	# Left archive page (deceased names) + right blank sign page
	var book := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.84, 0.05, 0.46)
	book.mesh = bm
	book.position = Vector3(0.0, 0.905, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("e3d4b4")
	bmat.roughness = 0.85
	book.material_override = bmat
	_vis_root.add_child(book)

	# Status ink stamp indicator
	_stamp_mesh = MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.07
	sm.bottom_radius = 0.07
	sm.height = 0.04
	_stamp_mesh.mesh = sm
	_stamp_mesh.position = Vector3(0.24, 0.945, -0.06)
	_vis_root.add_child(_stamp_mesh)
	_sync_visuals()

func _sync_visuals() -> void:
	if _stamp_mesh == null or not is_instance_valid(_stamp_mesh):
		return
	var mat := StandardMaterial3D.new()
	if _vis_state == "void":
		mat.albedo_color = COLOR_VOID
		mat.emission_enabled = true
		mat.emission = COLOR_VOID
		mat.emission_energy_multiplier = 2.0
	elif _vis_state == "safe":
		mat.albedo_color = COLOR_SAFE
		mat.emission_enabled = true
		mat.emission = COLOR_SAFE
		mat.emission_energy_multiplier = 1.2
	else:
		mat.albedo_color = COLOR_INDIGO
		mat.emission_enabled = true
		mat.emission = COLOR_INDIGO
		mat.emission_energy_multiplier = 0.5
	_stamp_mesh.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(1.25, 1.0, 0.76), Vector3(0.0, 0.5, 0.0), COLOR_INDIGO))
	var tag := Gizmo.label("I-01 签客簿 · %s\n[故人:%d]" % [fact_id(), deceased_names.size()], COLOR_INDIGO, 0.0032)
	tag.position = Vector3(0.0, 1.45, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
