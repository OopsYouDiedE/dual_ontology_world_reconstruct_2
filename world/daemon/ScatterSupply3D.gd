@tool
extends Node3D
class_name ScatterSupply3D
## D-04 refillable scattered coins / poppy seed supply container.
## Interacting (`pickup_scatter:<id>`) refills `scatter_charges` so the player can one-press throw
## (`throw_scatter`) to stall CountingDaemon3D for 12s.

const TAG := &"scatter_supply"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_COIN := Color("e6b84c")
const COLOR_DAEMON := Color("d9534f")

@export var supply_id := "coin_jar_01":
	set(v):
		supply_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(1, 10, 1) var refill_charges := 3:
	set(v):
		refill_charges = v
		_redraw()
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
	return supply_id.strip_edges() if supply_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func pickup_action() -> String:
	return "pickup_scatter:" + fact_id()

func published_facts() -> PackedStringArray:
	return PackedStringArray(["scatter_charges"])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if supply_id.strip_edges() == "":
		out.append("ScatterSupply3D '%s': supply_id is empty." % name)
	if refill_charges < 1:
		out.append("ScatterSupply3D '%s': refill_charges must be >= 1." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactable() -> void:
	if get_node_or_null("PickupInteractable") != null:
		return
	var it := Interactable.new()
	it.name = "PickupInteractable"
	it.interactable_id = "d04_supply_" + fact_id()
	it.title_zh = "碎铜币 / 罂粟籽补给罐"
	it.title_en = "Coin & Poppy Seed Jar"
	it.verb_zh = "拾取抛撒补给"
	it.verb_en = "Refill scatter charges"
	it.action_id = pickup_action()
	it.position = Vector3(0.0, 0.75, 0.0)
	it.dist_activatable = 2.4
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("PickupInteractable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", pickup_action())

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "SupplyVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	var jar := MeshInstance3D.new()
	var jm := CylinderMesh.new()
	jm.top_radius = 0.18
	jm.bottom_radius = 0.22
	jm.height = 0.45
	jar.mesh = jm
	jar.position = Vector3(0.0, 0.225, 0.0)
	var jmat := StandardMaterial3D.new()
	jmat.albedo_color = Color("5c4828")
	jmat.metallic = 0.72
	jmat.emission_enabled = true
	jmat.emission = COLOR_COIN
	jmat.emission_energy_multiplier = 0.55
	jar.material_override = jmat
	_vis_root.add_child(jar)

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.55, 0.65, 0.55), Vector3(0.0, 0.325, 0.0), COLOR_COIN))
	var tag := Gizmo.label("D-04 碎币补给 · %s (+%d)" % [fact_id(), refill_charges], COLOR_DAEMON, 0.003)
	tag.position = Vector3(0.0, 1.0, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
