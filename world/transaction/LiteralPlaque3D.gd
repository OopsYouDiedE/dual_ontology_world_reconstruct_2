@tool
extends Node3D
class_name LiteralPlaque3D
## C-03 literal notary iron plaque & enforcement hall zone.
## Evaluates strictly by literal syntax rather than intent:
##   - NO_FEET_ON_FLOOR: legal when riding LuggageCart3D (`on_luggage_cart` / `feet_off_floor`)
##   - NO_OPEN_FLAME:    legal when not carrying a lit open flame (`holding_open_flame == false`)
##   - NO_LIVING_ENTRY:  legal when deregistered via I-01 (`identity_living == false`)
##   - NO_CARRY_IRON:    legal when not carrying iron items (`carrying_iron == false`)

const TAG := &"literal_plaque"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")

const COLOR_IRON_GOLD := Color("b89b5e")
const COLOR_OK := Color("5cd69a")
const COLOR_VIOLATED := Color("e84855")

enum ClauseType {
	NO_FEET_ON_FLOOR = 0,
	NO_OPEN_FLAME = 1,
	NO_LIVING_ENTRY = 2,
	NO_CARRY_IRON = 3,
}

@export var plaque_id := "grand_hall":
	set(v):
		plaque_id = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var clause_type: ClauseType = ClauseType.NO_FEET_ON_FLOOR:
	set(v):
		clause_type = v
		_redraw()

@export var zone_size := Vector3(8.0, 3.2, 8.0):
	set(v):
		zone_size = v.max(Vector3(0.5, 0.5, 0.5))
		_rebuild_visuals()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var zone_offset := Vector3(0.0, 1.6, 0.0):
	set(v):
		zone_offset = v
		_rebuild_visuals()
		_redraw()

@export_range(0.05, 2.0, 0.05) var grace_seconds := 0.35
@export var plaque_text_zh := "午夜后严禁双足踏入大厅":
	set(v):
		plaque_text_zh = v
		_redraw()
@export var plaque_text_en := "NO TWO FEET ON HALL FLOOR"
@export_range(0, 6, 1) var violation_debt := 2
@export var eject_marker := NodePath(""):
	set(v):
		eject_marker = v
		_redraw()

var _vis_root: Node3D
var _beacon_mesh: MeshInstance3D
var _beacon_light: OmniLight3D
var _vis_ok := false
var _vis_violated := false

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_rebuild_visuals()
	_redraw()

func resolved_id() -> String:
	return plaque_id.strip_edges() if plaque_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func clause_name() -> String:
	return PackedStringArray(["NO_FEET_ON_FLOOR", "NO_OPEN_FLAME", "NO_LIVING_ENTRY", "NO_CARRY_IRON"])[clampi(int(clause_type), 0, 3)]

func contains_point(world_pos: Vector3) -> bool:
	var local := to_local(world_pos) - zone_offset
	var h := zone_size * 0.5
	return absf(local.x) <= h.x and absf(local.y) <= h.y and absf(local.z) <= h.z

func resolve_eject_position(fallback: Vector3) -> Vector3:
	if not eject_marker.is_empty():
		var n := get_node_or_null(eject_marker)
		if n is Node3D:
			return (n as Node3D).global_position
	return fallback

func set_visual_state(loophole_ok: bool, violated: bool) -> void:
	if loophole_ok == _vis_ok and violated == _vis_violated:
		return
	_vis_ok = loophole_ok
	_vis_violated = violated
	_sync_visuals()

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"literal_sign_active",
		"plaque_active_" + id,
		"plaque_loophole_ok_" + id,
		"plaque_violated_" + id,
		"debt_c03",
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if plaque_id.strip_edges() == "":
		out.append("LiteralPlaque3D '%s': plaque_id is empty." % name)
	if zone_size.x < 1.0 or zone_size.z < 1.0:
		out.append("LiteralPlaque3D '%s': zone_size is very small (%s)." % [name, str(zone_size)])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "PlaqueVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	# Iron plaque pedestal near entry edge of zone
	var plaque_pos := Vector3(zone_offset.x - zone_size.x * 0.45, 0.0, zone_offset.z)
	var stand := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.14, 1.5, 0.85)
	stand.mesh = sm
	stand.position = plaque_pos + Vector3(0.0, 0.75, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("34322e")
	smat.metallic = 0.75
	smat.roughness = 0.35
	stand.material_override = smat
	_vis_root.add_child(stand)

	_beacon_mesh = MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.11
	bm.height = 0.22
	_beacon_mesh.mesh = bm
	_beacon_mesh.position = plaque_pos + Vector3(0.0, 1.65, 0.0)
	_vis_root.add_child(_beacon_mesh)

	_beacon_light = OmniLight3D.new()
	_beacon_light.position = plaque_pos + Vector3(0.0, 1.75, 0.0)
	_beacon_light.omni_range = 4.5
	_beacon_light.shadow_enabled = false
	_vis_root.add_child(_beacon_light)
	_sync_visuals()

func _sync_visuals() -> void:
	if _beacon_mesh == null or not is_instance_valid(_beacon_mesh):
		return
	var mat := StandardMaterial3D.new()
	if _vis_violated:
		mat.albedo_color = COLOR_VIOLATED
		mat.emission_enabled = true
		mat.emission = COLOR_VIOLATED
		mat.emission_energy_multiplier = 2.6
		if _beacon_light != null:
			_beacon_light.light_color = COLOR_VIOLATED
			_beacon_light.light_energy = 2.0
	elif _vis_ok:
		mat.albedo_color = COLOR_OK
		mat.emission_enabled = true
		mat.emission = COLOR_OK
		mat.emission_energy_multiplier = 1.6
		if _beacon_light != null:
			_beacon_light.light_color = COLOR_OK
			_beacon_light.light_energy = 1.1
	else:
		mat.albedo_color = COLOR_IRON_GOLD
		mat.emission_enabled = true
		mat.emission = COLOR_IRON_GOLD
		mat.emission_energy_multiplier = 0.9
		if _beacon_light != null:
			_beacon_light.light_color = COLOR_IRON_GOLD
			_beacon_light.light_energy = 0.8
	_beacon_mesh.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(zone_size, zone_offset, COLOR_IRON_GOLD))
	var tag := Gizmo.label("C-03 [%s] · %s\n%s" % [clause_name(), fact_id(), plaque_text_zh], COLOR_IRON_GOLD, 0.0032)
	tag.position = zone_offset + Vector3(0.0, zone_size.y * 0.5 + 0.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
