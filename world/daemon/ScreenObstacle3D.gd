@tool
extends Node3D
class_name ScreenObstacle3D
## D-02 folding wooden screen / half-height latch gate.
## Toggle deployment via `toggle_screen:<id>`. When deployed across a LinearPatrolDaemon3D's
## corridor axis, it deterministically snags the daemon (`SNAGGED_CORNER`) for `durability`
## seconds (10s folding screen / 18s half gate) before collapsing from high-frequency vibration.

const TAG := &"screen_obstacle"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_OCHRE := Color("b8653e")
const COLOR_DEPLOYED := Color("e6b85c")
const COLOR_COLLAPSED := Color("5c4238")

enum ObstacleKind { FOLDING_SCREEN = 0, HALF_GATE = 1 }

@export var screen_id := "corner_screen_01":
	set(v):
		screen_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var obstacle_kind: ObstacleKind = ObstacleKind.FOLDING_SCREEN:
	set(v):
		obstacle_kind = v
		_redraw()

@export_range(4.0, 30.0, 1.0) var durability := 10.0:
	set(v):
		durability = v
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var deployed := false:
	set(v):
		deployed = v
		_sync_visuals()
		_redraw()

@export var auto_interactable := true

var collapsed := false
var hp_left := 10.0
var _initial_deployed := false
var _vis_root: Node3D
var _panel_mesh: MeshInstance3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	_initial_deployed = deployed
	hp_left = durability
	if not Engine.is_editor_hint():
		_rebuild_visuals()
		if auto_interactable:
			_ensure_interactable()
	_sync_interactable()
	_sync_visuals()
	_redraw()

func resolved_id() -> String:
	return screen_id.strip_edges() if screen_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func toggle_action() -> String:
	return "toggle_screen:" + fact_id()

func set_collapsed(v: bool) -> void:
	collapsed = v
	if v:
		deployed = false
	_sync_visuals()

func reset_state() -> void:
	collapsed = false
	deployed = _initial_deployed
	hp_left = durability
	_sync_visuals()

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"screen_deployed_" + id,
		"screen_collapsed_" + id,
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if screen_id.strip_edges() == "":
		out.append("ScreenObstacle3D '%s': screen_id is empty." % name)
	if durability < 4.0:
		out.append("ScreenObstacle3D '%s': durability (%.1fs) is too short (< 4.0s)." % [name, durability])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactable() -> void:
	if get_node_or_null("ToggleInteractable") != null:
		return
	var it := Interactable.new()
	it.name = "ToggleInteractable"
	it.interactable_id = "d02_screen_" + fact_id()
	it.title_zh = "折叠木屏风" if obstacle_kind == ObstacleKind.FOLDING_SCREEN else "半截木栅栏"
	it.title_en = "Folding Screen" if obstacle_kind == ObstacleKind.FOLDING_SCREEN else "Half Wooden Gate"
	it.verb_zh = "展开 / 收拢（扶起）"
	it.verb_en = "Deploy / Fold screen"
	it.action_id = toggle_action()
	it.position = Vector3(0.0, 0.95, 0.0)
	it.dist_selected = 2.4
	it.dist_activatable = 3.2
	it.dist_potential = 4.5
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("ToggleInteractable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", toggle_action())

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "ScreenVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	_panel_mesh = MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.14, 1.55 if obstacle_kind == ObstacleKind.FOLDING_SCREEN else 1.1, 1.45)
	_panel_mesh.mesh = pm
	_vis_root.add_child(_panel_mesh)
	_sync_visuals()

func _sync_visuals() -> void:
	if _panel_mesh == null or not is_instance_valid(_panel_mesh):
		return
	var h := 1.55 if obstacle_kind == ObstacleKind.FOLDING_SCREEN else 1.1
	var mat := StandardMaterial3D.new()
	if collapsed:
		_panel_mesh.position = Vector3(0.5, 0.1, 0.0)
		_panel_mesh.rotation = Vector3(0.0, 0.0, -PI * 0.48)
		mat.albedo_color = COLOR_COLLAPSED
	elif deployed:
		_panel_mesh.position = Vector3(0.0, h * 0.5, 0.0)
		_panel_mesh.rotation = Vector3.ZERO
		mat.albedo_color = COLOR_DEPLOYED
		mat.emission_enabled = true
		mat.emission = COLOR_DEPLOYED
		mat.emission_energy_multiplier = 0.55
	else:
		_panel_mesh.position = Vector3(0.0, h * 0.5, -0.75)
		_panel_mesh.rotation = Vector3(0.0, PI * 0.45, 0.0)
		mat.albedo_color = Color("544234")
	_panel_mesh.material_override = mat
	var it := get_node_or_null("ToggleInteractable") as Node3D
	if it != null:
		it.position = Vector3(_panel_mesh.position.x, 0.95, _panel_mesh.position.z * 0.5)

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.3, 1.6, 1.5), Vector3(0.0, 0.8, 0.0), COLOR_DEPLOYED if deployed else COLOR_OCHRE))
	var kind_s := "屏风" if obstacle_kind == ObstacleKind.FOLDING_SCREEN else "半截栅栏"
	var tag := Gizmo.label("D-02 %s · %s\n[耐久:%.0fs]" % [kind_s, fact_id(), durability], COLOR_OCHRE, 0.003)
	tag.position = Vector3(0.0, 1.95, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
