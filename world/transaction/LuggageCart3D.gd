@tool
extends CharacterBody3D
class_name LuggageCart3D
## C-03 kinematic luggage cart (CharacterBody3D — zero RigidBody tipping/jitter).
## Press E (`cart_toggle:<id>`) to mount/dismount. While mounted, the player's feet stay off the
## hall floor (`on_luggage_cart = true`, `feet_off_floor = true`) and the cart glides smoothly
## beneath the player. Supports `teleport_by(xf)` for S-06 PortalPort3D co-transport.

const TAG := &"luggage_cart"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_IRON_GOLD := Color("b89b5e")
const COLOR_MOUNTED := Color("5cd69a")

@export var cart_id := "hall_cart_01":
	set(v):
		cart_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(1.5, 6.0, 0.2) var max_speed := 4.2:
	set(v):
		max_speed = v
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(0.5, 4.0, 0.1) var coast_friction := 1.6
@export var auto_interactable := true

var mounted := false
var home_transform := Transform3D.IDENTITY
var _vis_root: Node3D
var _deck_mesh: MeshInstance3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	home_transform = global_transform
	if not Engine.is_editor_hint():
		_rebuild_visuals()
		if auto_interactable:
			_ensure_interactable()
	_sync_interactable()
	_redraw()

func resolved_id() -> String:
	return cart_id.strip_edges() if cart_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func resolved_action() -> String:
	return "cart_toggle:" + fact_id()

func set_mounted(v: bool) -> void:
	if mounted == v:
		return
	mounted = v
	_sync_visuals()

func sync_to_player(player_pos: Vector3, player_yaw: float) -> void:
	global_position = Vector3(player_pos.x, player_pos.y, player_pos.z)
	rotation = Vector3(0.0, player_yaw, 0.0)
	velocity = Vector3.ZERO

func teleport_by(xf: Transform3D) -> void:
	global_transform = xf * global_transform
	rotation.x = 0.0
	rotation.z = 0.0
	velocity = Vector3.ZERO

func reset_state() -> void:
	mounted = false
	global_transform = home_transform
	velocity = Vector3.ZERO
	_sync_visuals()

func published_facts() -> PackedStringArray:
	return PackedStringArray([
		"on_luggage_cart",
		"feet_off_floor",
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if cart_id.strip_edges() == "":
		out.append("LuggageCart3D '%s': cart_id is empty." % name)
	if max_speed > 6.0:
		out.append("LuggageCart3D '%s': max_speed (%.1f) exceeds safe SpinRule step envelope." % [name, max_speed])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactable() -> void:
	if get_node_or_null("Interactable") != null:
		return
	var it := Interactable.new()
	it.name = "Interactable"
	it.interactable_id = "c03_cart_" + fact_id()
	it.title_zh = "黄铜行李手推车"
	it.title_en = "Brass Luggage Cart"
	it.verb_zh = "登车/下车"
	it.verb_en = "Mount/Dismount cart"
	it.action_id = resolved_action()
	it.position = Vector3(0.0, 0.6, 0.0)
	it.dist_activatable = 2.4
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
	_vis_root.name = "CartVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	_deck_mesh = MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.76, 0.14, 1.15)
	_deck_mesh.mesh = dm
	_deck_mesh.position = Vector3(0.0, 0.18, 0.0)
	_vis_root.add_child(_deck_mesh)

	# Brass push rail at rear
	var rail := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(0.72, 0.85, 0.06)
	rail.mesh = rm
	rail.position = Vector3(0.0, 0.62, -0.52)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = COLOR_IRON_GOLD
	rmat.metallic = 0.82
	rmat.roughness = 0.28
	rail.material_override = rmat
	_vis_root.add_child(rail)
	_sync_visuals()

func _sync_visuals() -> void:
	if _deck_mesh == null or not is_instance_valid(_deck_mesh):
		return
	var mat := StandardMaterial3D.new()
	if mounted:
		mat.albedo_color = Color("4a6e58")
		mat.emission_enabled = true
		mat.emission = COLOR_MOUNTED
		mat.emission_energy_multiplier = 0.85
	else:
		mat.albedo_color = Color("5e3a2e")
		mat.roughness = 0.65
	_deck_mesh.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.78, 0.95, 1.18), Vector3(0.0, 0.475, 0.0), COLOR_IRON_GOLD))
	var tag := Gizmo.label("C-03 行李车 · %s" % fact_id(), COLOR_IRON_GOLD, 0.0032)
	tag.position = Vector3(0.0, 1.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
