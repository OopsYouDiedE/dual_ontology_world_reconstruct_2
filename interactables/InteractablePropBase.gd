@tool
class_name InteractablePropBase
extends Node3D

const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
const ACADEMY_INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const DEFAULT_TITLE_KEY := "[ID:interactable_title]"
const DEFAULT_VERB_KEY := "[ID:interactable_verb]"

@export var visual_state: String = "idle":
	set(v):
		visual_state = v
		if is_node_ready():
			apply_visual_state(v)

@export var interactable_id: String = ""
@export var action_id: String = ""
@export var title_key: String = DEFAULT_TITLE_KEY:
	set(v):
		title_key = v
		if is_node_ready():
			_sync_interactable_node()
@export var verb_key: String = DEFAULT_VERB_KEY:
	set(v):
		verb_key = v
		if is_node_ready():
			_sync_interactable_node()
@export var interact_enabled: bool = true
@export var anchor_offset: Vector3 = Vector3(0.0, 0.25, 0.0)

var _legacy_title_zh: String = ""
var _legacy_title_en: String = ""
var _legacy_verb_zh: String = ""
var _legacy_verb_en: String = ""

## Non-exported compatibility accessors for legacy scenes/subclasses not yet migrated to title_key/verb_key.
var title_zh: String:
	get:
		return _legacy_title_zh if not _legacy_title_zh.is_empty() else resolve_title()
	set(value):
		_legacy_title_zh = value

var title_en: String:
	get:
		return _legacy_title_en if not _legacy_title_en.is_empty() else resolve_title()
	set(value):
		_legacy_title_en = value

var verb_zh: String:
	get:
		return _legacy_verb_zh if not _legacy_verb_zh.is_empty() else resolve_verb()
	set(value):
		_legacy_verb_zh = value

var verb_en: String:
	get:
		return _legacy_verb_en if not _legacy_verb_en.is_empty() else resolve_verb()
	set(value):
		_legacy_verb_en = value

var _visuals_built: bool = false


func _ready() -> void:
	_rebuild_if_needed()
	_sync_interactable_node()
	apply_visual_state(visual_state)


func _rebuild_if_needed() -> void:
	if _visuals_built:
		return
	_visuals_built = true
	_build_visuals()


func _build_visuals() -> void:
	pass


func set_visual_state(state: String) -> void:
	visual_state = state


func apply_visual_state(_state: String) -> void:
	pass


func get_interactable() -> Node:
	var existing := get_node_or_null("Interactable")
	if is_instance_valid(existing):
		return existing
	if action_id.is_empty():
		return null
	var inter := ACADEMY_INTERACTABLE_SCRIPT.new()
	inter.name = "Interactable"
	add_child(inter)
	_sync_interactable_props(inter)
	return inter


func _resolve_localized_text(key: String) -> String:
	if key.is_empty():
		return ""
	var translated: String = tr(key)
	if translated == key:
		translated = preload("res://framework/ui/R18n.gd").t(key)
	return translated if not translated.is_empty() else key


func resolve_title() -> String:
	return _resolve_localized_text(title_key)


func resolve_verb() -> String:
	return _resolve_localized_text(verb_key)


func configure_interactable(
	p_action_id: String,
	p_title_key: String,
	p_verb_key: String,
	p_interactable_id: String = "",
	p_enabled: bool = true,
	p_offset: Vector3 = Vector3.ZERO
) -> Node:
	action_id = p_action_id
	title_key = p_title_key
	verb_key = p_verb_key
	_legacy_title_zh = ""
	_legacy_title_en = ""
	_legacy_verb_zh = ""
	_legacy_verb_en = ""
	interactable_id = p_interactable_id if not p_interactable_id.is_empty() else p_action_id
	interact_enabled = p_enabled
	if p_offset != Vector3.ZERO:
		anchor_offset = p_offset
	var inter := get_interactable()
	if is_instance_valid(inter):
		_sync_interactable_props(inter)
	return inter


func _sync_interactable_node() -> void:
	if action_id.is_empty():
		return
	var inter := get_interactable()
	if is_instance_valid(inter):
		_sync_interactable_props(inter)


func _sync_interactable_props(inter: Node) -> void:
	inter.set("interactable_id", interactable_id if not interactable_id.is_empty() else action_id)
	inter.set("action_id", action_id)

	var use_legacy_title: bool = (title_key == DEFAULT_TITLE_KEY or title_key.is_empty()) and (not _legacy_title_zh.is_empty() or not _legacy_title_en.is_empty())
	if use_legacy_title:
		var t_zh := _legacy_title_zh if not _legacy_title_zh.is_empty() else _legacy_title_en
		var t_en := _legacy_title_en if not _legacy_title_en.is_empty() else _legacy_title_zh
		inter.set("title_zh", t_zh)
		inter.set("title_en", t_en)
	else:
		var resolved_title := resolve_title()
		inter.set("title_zh", resolved_title)
		inter.set("title_en", resolved_title)

	var use_legacy_verb: bool = (verb_key == DEFAULT_VERB_KEY or verb_key.is_empty()) and (not _legacy_verb_zh.is_empty() or not _legacy_verb_en.is_empty())
	if use_legacy_verb:
		var v_zh := _legacy_verb_zh if not _legacy_verb_zh.is_empty() else _legacy_verb_en
		var v_en := _legacy_verb_en if not _legacy_verb_en.is_empty() else _legacy_verb_zh
		inter.set("verb_zh", v_zh)
		inter.set("verb_en", v_en)
	else:
		var resolved_verb := resolve_verb()
		inter.set("verb_zh", resolved_verb)
		inter.set("verb_en", resolved_verb)

	inter.set("enabled", interact_enabled)
	inter.set("anchor_offset", anchor_offset)


func _make_mat(
	albedo: Color,
	emission_energy: float = 0.0,
	metallic: float = 0.0,
	roughness: float = 0.58
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = albedo
		mat.emission_energy_multiplier = emission_energy
	return mat


func _set_mat_color(mat: StandardMaterial3D, albedo: Color, emission_energy: float = 0.0) -> void:
	if mat == null:
		return
	mat.albedo_color = albedo
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = albedo
		mat.emission_energy_multiplier = emission_energy
	else:
		mat.emission_enabled = false
		mat.emission_energy_multiplier = 0.0


func _add_box(
	parent: Node,
	n: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	with_collision: bool = false,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	if with_collision:
		var body := StaticBody3D.new()
		body.name = n
		body.position = pos
		body.rotation_degrees = rot_deg
		body.set_meta(&"whitebox_preserve", true)
		var body_mi := MeshInstance3D.new()
		body_mi.name = "Mesh"
		body_mi.mesh = bm
		body_mi.material_override = mat
		body_mi.set_meta(&"whitebox_preserve", true)
		body.add_child(body_mi)
		var cs := CollisionShape3D.new()
		cs.name = "Col"
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		parent.add_child(body)
		return body_mi
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


func _add_cyl(
	parent: Node,
	n: String,
	top_r: float,
	bottom_r: float,
	height: float,
	pos: Vector3,
	mat: Material,
	segments: int = 16,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = height
	cm.radial_segments = segments
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


func _add_torus(
	parent: Node,
	n: String,
	inner_r: float,
	outer_r: float,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 16
	tm.ring_segments = 12
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = tm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi
