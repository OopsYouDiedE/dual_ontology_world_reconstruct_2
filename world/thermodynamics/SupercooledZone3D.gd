@tool
extends Node3D
class_name SupercooledZone3D
## P-07 supercooled metastable zone (-12°C liquid water basin & suspended dust).
## Holding breath + tiptoeing (`<= safe_speed_limit`) traverses safely without disturbance.
## Running, bumping a FragileTriggerProp3D, or throwing a pebble from outside (`nucleate_zone:<id>`)
## triggers instant flash-freeze (`supercooled_frozen_<id> = true`).

const TAG := &"supercooled_zone"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_ICE := Color("66b8d9")
const COLOR_WARN := Color("f0a848")
const COLOR_FROZEN := Color("c2f0ff")

@export var zone_id := "ice_cellar":
	set(v):
		zone_id = v
		_sync_interactable()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var box_size := Vector3(8.0, 3.2, 8.0):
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

@export_range(0.5, 3.0, 0.05) var safe_speed_limit := 1.45:
	set(v):
		safe_speed_limit = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(3.0, 30.0, 0.5) var breath_capacity := 12.0:
	set(v):
		breath_capacity = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(2.0, 15.0, 0.5) var freeze_wave_speed := 6.5

## External safe point where the player can toss a pebble to nucleate the zone from outside.
@export var nucleate_point_offset := Vector3(-4.5, 0.9, 0.0):
	set(v):
		nucleate_point_offset = v
		_sync_interactable()
		_redraw()

@export var auto_interactable := true

var _vis_root: Node3D
var _basin_water: MeshInstance3D
var _zone_light: OmniLight3D
var _vis_frozen := false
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
	return zone_id.strip_edges() if zone_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func nucleate_action() -> String:
	return "nucleate_zone:" + fact_id()

func contains_point(world_pos: Vector3) -> bool:
	var local := to_local(world_pos) - box_offset
	var h := box_size * 0.5
	return absf(local.x) <= h.x and absf(local.y) <= h.y and absf(local.z) <= h.z

func set_visual_state(dist: float, is_frozen: bool) -> void:
	var warn := (not is_frozen) and dist >= 0.5
	if is_frozen == _vis_frozen and warn == _vis_warn:
		return
	_vis_frozen = is_frozen
	_vis_warn = warn
	_sync_visuals()

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"supercooled_still",
		"supercooled_disturbance_" + id,
		"supercooled_frozen_" + id,
		"breath_holding",
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if zone_id.strip_edges() == "":
		out.append("SupercooledZone3D '%s': zone_id is empty." % name)
	if box_size.x < 1.5 or box_size.z < 1.5:
		out.append("SupercooledZone3D '%s': box_size is too small (%s)." % [name, str(box_size)])
	var max_span := maxf(box_size.x, box_size.z)
	var max_quiet_reach := safe_speed_limit * breath_capacity
	if max_span > max_quiet_reach:
		out.append("SupercooledZone3D '%s': span %.1fm exceeds single-breath quiet reach %.1fm (speed %.2f * breath %.1fs)." % [
			name, max_span, max_quiet_reach, safe_speed_limit, breath_capacity
		])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactable() -> void:
	if get_node_or_null("NucleateInteractable") != null:
		return
	var it := Interactable.new()
	it.name = "NucleateInteractable"
	it.interactable_id = "p07_nucleate_" + fact_id()
	it.title_zh = "过冷区门外投石点"
	it.title_en = "Remote Nucleation Toss"
	it.verb_zh = "远程投石成核瞬冻"
	it.verb_en = "Toss pebble to flash-freeze"
	it.action_id = nucleate_action()
	it.position = nucleate_point_offset
	it.dist_activatable = 2.6
	add_child(it)

func _sync_interactable() -> void:
	var it := get_node_or_null("NucleateInteractable")
	if it != null and it.get("action_id") != null:
		it.set("action_id", nucleate_action())
		(it as Node3D).position = nucleate_point_offset

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "SupercooledVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	# Teaching -12°C mirror water basin near zone center
	var rim := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.42
	rm.bottom_radius = 0.36
	rm.height = 0.24
	rim.mesh = rm
	rim.position = Vector3(box_offset.x, 0.12, box_offset.z)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("3a4048")
	rmat.roughness = 0.5
	rim.material_override = rmat
	_vis_root.add_child(rim)

	_basin_water = MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.37
	wm.bottom_radius = 0.37
	wm.height = 0.04
	_basin_water.mesh = wm
	_basin_water.position = Vector3(box_offset.x, 0.23, box_offset.z)
	_vis_root.add_child(_basin_water)

	_zone_light = OmniLight3D.new()
	_zone_light.position = box_offset + Vector3(0.0, 0.6, 0.0)
	_zone_light.omni_range = maxf(box_size.x, box_size.z) * 0.9
	_zone_light.shadow_enabled = false
	_vis_root.add_child(_zone_light)
	_sync_visuals()

func _sync_visuals() -> void:
	if _basin_water == null or not is_instance_valid(_basin_water):
		return
	var mat := StandardMaterial3D.new()
	if _vis_frozen:
		mat.albedo_color = COLOR_FROZEN
		mat.emission_enabled = true
		mat.emission = COLOR_FROZEN
		mat.emission_energy_multiplier = 2.0
		if _zone_light != null:
			_zone_light.light_color = COLOR_FROZEN
			_zone_light.light_energy = 2.0
	elif _vis_warn:
		mat.albedo_color = COLOR_WARN
		mat.emission_enabled = true
		mat.emission = COLOR_WARN
		mat.emission_energy_multiplier = 1.6
		if _zone_light != null:
			_zone_light.light_color = COLOR_WARN
			_zone_light.light_energy = 1.4
	else:
		mat.albedo_color = COLOR_ICE
		mat.emission_enabled = true
		mat.emission = COLOR_ICE
		mat.emission_energy_multiplier = 0.7
		if _zone_light != null:
			_zone_light.light_color = COLOR_ICE
			_zone_light.light_energy = 1.0
	_basin_water.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(box_size, box_offset, COLOR_ICE))
	var tag := Gizmo.label("P-07 过冷静区 · %s\n[<=%.2fm/s 屏息:%.0fs]" % [fact_id(), safe_speed_limit, breath_capacity], COLOR_ICE, 0.0032)
	tag.position = box_offset + Vector3(0.0, box_size.y * 0.5 + 0.35, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
