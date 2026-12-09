@tool
extends Node3D
class_name ArcaneAltar3D
## E-02 high-tier arcane invocation altar.
## Invoking (`invoke_arcane:<id>`) raises reversible `acute_strain`. Exceeding 0.75 triggers
## a 10s frost-breath / pale-pupil warning (`essence_warning = true`); intentionally invoking
## again during the warning irreversibly advances `essence_stage` (0 -> 1 -> 2 -> 3).

const TAG := &"arcane_altar"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_FROST := Color("9b82c9")
const COLOR_WARN := Color("a9c8f0")
const COLOR_ASCEND := Color("c4a0f2")

enum AspectKind { WINTER = 0, LANTERN = 1 }

@export var altar_id := "winter_altar":
	set(v):
		altar_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var aspect_kind: AspectKind = AspectKind.WINTER:
	set(v):
		aspect_kind = v
		_redraw()

@export_range(0.2, 1.0, 0.05) var strain_per_invoke := 0.55:
	set(v):
		strain_per_invoke = v
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(3.0, 20.0, 1.0) var warning_window := 10.0
@export var auto_interactable := true

var _vis_root: Node3D
var _crystal_mesh: MeshInstance3D
var _vis_stage := 0
var _vis_warn := false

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
	return altar_id.strip_edges() if altar_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func invoke_action() -> String:
	return "invoke_arcane:" + fact_id()

func set_visual_state(stage: int, is_warn: bool) -> void:
	if stage == _vis_stage and is_warn == _vis_warn:
		return
	_vis_stage = stage
	_vis_warn = is_warn
	_sync_visuals()

func published_facts() -> PackedStringArray:
	return PackedStringArray([
		"essence_stage",
		"essence_strain",
		"essence_warning",
		"assimilation_warning",
		"human_privilege_intact",
		"essence_ascended",
		"frost_breath_active",
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if altar_id.strip_edges() == "":
		out.append("ArcaneAltar3D '%s': altar_id is empty." % name)
	if strain_per_invoke <= 0.0:
		out.append("ArcaneAltar3D '%s': strain_per_invoke must be > 0." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactable() -> void:
	if get_node_or_null("InvokeInteractable") != null:
		return
	var it := Interactable.new()
	it.name = "InvokeInteractable"
	it.interactable_id = "e02_altar_" + fact_id()
	it.title_zh = "异化秘法祭坛"
	it.title_en = "Arcane Essence Altar"
	it.verb_zh = "调用高阶异化秘法"
	it.verb_en = "Invoke arcane rite"
	it.action_id = invoke_action()
	it.position = Vector3(0.0, 1.05, 0.0)
	it.dist_activatable = 2.6
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("InvokeInteractable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", invoke_action())

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "AltarVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.95, 0.9, 0.95)
	base.mesh = bm
	base.position = Vector3(0.0, 0.45, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("221e2b")
	bmat.roughness = 0.55
	base.material_override = bmat
	_vis_root.add_child(base)

	_crystal_mesh = MeshInstance3D.new()
	var cm := PrismMesh.new()
	cm.size = Vector3(0.32, 0.55, 0.32)
	_crystal_mesh.mesh = cm
	_crystal_mesh.position = Vector3(0.0, 1.25, 0.0)
	_vis_root.add_child(_crystal_mesh)
	_sync_visuals()

func _sync_visuals() -> void:
	if _crystal_mesh == null or not is_instance_valid(_crystal_mesh):
		return
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.28
	if _vis_stage >= 3:
		mat.albedo_color = Color("b28ce8")
		mat.emission_enabled = true
		mat.emission = COLOR_ASCEND
		mat.emission_energy_multiplier = 1.25
	elif _vis_warn:
		mat.albedo_color = Color("96bae6")
		mat.emission_enabled = true
		mat.emission = COLOR_WARN
		mat.emission_energy_multiplier = 1.15
	else:
		mat.albedo_color = COLOR_FROST
		mat.emission_enabled = true
		mat.emission = COLOR_FROST
		mat.emission_energy_multiplier = 0.55 + float(_vis_stage) * 0.22
	_crystal_mesh.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(1.0, 1.6, 1.0), Vector3(0.0, 0.8, 0.0), COLOR_FROST))
	var asp := "冬" if aspect_kind == AspectKind.WINTER else "光"
	var tag := Gizmo.label("E-02 异化祭坛 · %s [%s]\n[+%.2f / 预警:%.0fs]" % [fact_id(), asp, strain_per_invoke, warning_window], COLOR_FROST, 0.0032)
	tag.position = Vector3(0.0, 1.95, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
