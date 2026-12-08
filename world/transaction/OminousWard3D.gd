@tool
extends Node3D
class_name OminousWard3D
## C-02 sealed / purple-mist ominous ward boundary.
## Entering directly without an active auspicious WainscotChain3D, or breaking the chain inside
## for more than `penalty_grace` (0.6s), triggers purple-mist backlash (`auspicious_chain_broken`)
## and evicts the player safely to `evict_marker` (or the associated chain's auspicious start).

const TAG := &"ominous_ward"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")

const COLOR_WARD := Color("a875d1")
const COLOR_EXEMPT := Color("d4b86a")
const COLOR_BREACH := Color("e8487a")

@export var ward_id := "sealed_study":
	set(v):
		ward_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var box_size := Vector3(6.0, 3.2, 6.0):
	set(v):
		box_size = v.max(Vector3(0.5, 0.5, 0.5))
		_rebuild_visuals()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var box_offset := Vector3(0.0, 1.6, 0.0):
	set(v):
		box_offset = v
		_rebuild_visuals()
		_redraw()

## Leave empty to accept any active auspicious WainscotChain3D; otherwise require this chain_id.
@export var required_chain_id := "":
	set(v):
		required_chain_id = v
		_redraw()

@export_range(0.1, 3.0, 0.05) var penalty_grace := 0.6

## Safe eviction Marker3D/Node3D on purple-mist backlash. If empty, defaults to an associated chain start.
@export var evict_marker := NodePath(""):
	set(v):
		evict_marker = v
		_redraw()

var _mist_mesh: MeshInstance3D
var _mist_light: OmniLight3D
var _vis_exempt := false
var _vis_breach := false

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_rebuild_visuals()
	_redraw()

func resolved_id() -> String:
	return ward_id.strip_edges() if ward_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func required_chain_key() -> String:
	return Facts.sanitize_id(required_chain_id) if required_chain_id.strip_edges() != "" else ""

func contains_point(world_pos: Vector3) -> bool:
	var local := to_local(world_pos) - box_offset
	var h := box_size * 0.5
	return absf(local.x) <= h.x and absf(local.y) <= h.y and absf(local.z) <= h.z

func resolve_evict_position(fallback: Vector3) -> Vector3:
	if not evict_marker.is_empty():
		var n := get_node_or_null(evict_marker)
		if n is Node3D:
			return (n as Node3D).global_position
	return fallback

func set_visual_state(exempt: bool, breached: bool) -> void:
	if exempt == _vis_exempt and breached == _vis_breach:
		return
	_vis_exempt = exempt
	_vis_breach = breached
	_sync_visuals()

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"ward_entered_" + id,
		"ward_exempt_" + id,
		"ward_breached_" + id,
		"auspicious_chain_broken",
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if ward_id.strip_edges() == "":
		out.append("OminousWard3D '%s': ward_id is empty." % name)
	if box_size.x < 1.0 or box_size.z < 1.0:
		out.append("OminousWard3D '%s': box_size is very small (%s)." % [name, str(box_size)])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _mist_mesh != null and is_instance_valid(_mist_mesh):
		_mist_mesh.queue_free()
	if _mist_light != null and is_instance_valid(_mist_light):
		_mist_light.queue_free()

	_mist_mesh = MeshInstance3D.new()
	_mist_mesh.name = "PurpleMistVolume"
	var bm := BoxMesh.new()
	bm.size = Vector3(box_size.x, 0.18, box_size.z)
	_mist_mesh.mesh = bm
	_mist_mesh.position = Vector3(box_offset.x, 0.09, box_offset.z)
	add_child(_mist_mesh, false, Node.INTERNAL_MODE_BACK)

	_mist_light = OmniLight3D.new()
	_mist_light.name = "WardGlow"
	_mist_light.position = box_offset + Vector3(0.0, 0.4, 0.0)
	_mist_light.omni_range = maxf(box_size.x, box_size.z) * 0.9
	_mist_light.shadow_enabled = false
	add_child(_mist_light, false, Node.INTERNAL_MODE_BACK)
	_sync_visuals()

func _sync_visuals() -> void:
	if _mist_mesh == null or not is_instance_valid(_mist_mesh):
		return
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if _vis_breach:
		mat.albedo_color = Color(COLOR_BREACH, 0.45)
		mat.emission_enabled = true
		mat.emission = COLOR_BREACH
		mat.emission_energy_multiplier = 2.4
		if _mist_light != null:
			_mist_light.light_color = COLOR_BREACH
			_mist_light.light_energy = 2.2
	elif _vis_exempt:
		mat.albedo_color = Color(COLOR_EXEMPT, 0.14)
		mat.emission_enabled = true
		mat.emission = COLOR_EXEMPT
		mat.emission_energy_multiplier = 0.5
		if _mist_light != null:
			_mist_light.light_color = COLOR_EXEMPT
			_mist_light.light_energy = 0.7
	else:
		mat.albedo_color = Color(COLOR_WARD, 0.28)
		mat.emission_enabled = true
		mat.emission = COLOR_WARD
		mat.emission_energy_multiplier = 1.1
		if _mist_light != null:
			_mist_light.light_color = COLOR_WARD
			_mist_light.light_energy = 1.3
	_mist_mesh.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(box_size, box_offset, COLOR_WARD))
	var req := required_chain_key()
	var req_str := "any" if req == "" else req
	var tag := Gizmo.label("C-02 凶煞禁区 · %s\n[chain=%s grace=%.2fs]" % [fact_id(), req_str, penalty_grace], COLOR_WARD, 0.0032)
	tag.position = box_offset + Vector3(0.0, box_size.y * 0.5 + 0.35, 0.0)
	root.add_child(tag)
	if not evict_marker.is_empty():
		var target := get_node_or_null(evict_marker)
		if target is Node3D:
			root.add_child(Gizmo.lines(PackedVector3Array([Vector3(box_offset.x, 0.2, box_offset.z), to_local((target as Node3D).global_position) + Vector3(0.0, 0.2, 0.0)]), COLOR_EXEMPT))
	Gizmo.attach(self, root)
