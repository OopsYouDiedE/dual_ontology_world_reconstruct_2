@tool
extends Node3D
class_name TeaSmokeStation3D
## E-02 warm tea & tobacco relief station.
## Interacting (`soothe_strain:<id>`) suppresses reversible `acute_strain` and clears the 10s
## warning window so the player can preserve human privilege—but NEVER reverts an already-crossed
## irreversible `essence_stage`.

const TAG := &"tea_smoke_station"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_WARM := Color("e6b06a")
const COLOR_FROST := Color("9b82c9")

@export var station_id := "hearth_tea_01":
	set(v):
		station_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(0.2, 1.0, 0.05) var soothe_amount := 0.55:
	set(v):
		soothe_amount = v
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var auto_interactable := true

var _vis_root: Node3D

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
	return station_id.strip_edges() if station_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func soothe_action() -> String:
	return "soothe_strain:" + fact_id()

func published_facts() -> PackedStringArray:
	return PackedStringArray([
		"essence_strain",
		"essence_warning",
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if station_id.strip_edges() == "":
		out.append("TeaSmokeStation3D '%s': station_id is empty." % name)
	if soothe_amount <= 0.0:
		out.append("TeaSmokeStation3D '%s': soothe_amount must be > 0." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactable() -> void:
	if get_node_or_null("SootheInteractable") != null:
		return
	var it := Interactable.new()
	it.name = "SootheInteractable"
	it.interactable_id = "e02_tea_" + fact_id()
	it.title_zh = "热茶与烟草暂缓台"
	it.title_en = "Warm Tea & Tobacco Station"
	it.verb_zh = "饮茶抽烟压制压力"
	it.verb_en = "Soothe acute strain"
	it.action_id = soothe_action()
	it.position = Vector3(0.0, 0.9, 0.0)
	it.dist_activatable = 2.6
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("SootheInteractable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", soothe_action())

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "TeaSmokeVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	var table := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.85, 0.78, 0.65)
	table.mesh = tm
	table.position = Vector3(0.0, 0.39, 0.0)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color("4a3626")
	tmat.roughness = 0.7
	table.material_override = tmat
	_vis_root.add_child(table)

	var pot := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.14
	pm.height = 0.22
	pot.mesh = pm
	pot.position = Vector3(0.0, 0.89, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = COLOR_WARM
	pmat.metallic = 0.75
	pmat.emission_enabled = true
	pmat.emission = COLOR_WARM
	pmat.emission_energy_multiplier = 0.8
	pot.material_override = pmat
	_vis_root.add_child(pot)

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.9, 1.05, 0.7), Vector3(0.0, 0.525, 0.0), COLOR_WARM))
	var tag := Gizmo.label("E-02 烟茶暂缓台 · %s (-%.2f)" % [fact_id(), soothe_amount], COLOR_FROST, 0.003)
	tag.position = Vector3(0.0, 1.38, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
