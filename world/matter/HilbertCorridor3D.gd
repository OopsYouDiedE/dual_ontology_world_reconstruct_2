@tool
extends Node3D
class_name HilbertCorridor3D
## M-01 Hilbert dormitory corridor controller & warden's copper shift rail.
## Shifting doorplates forward (`hilbert_shift:<id>:forward`) extrudes Room 1 and records
## `debt_m01` (`shift * debt_per_shift`), which flows directly into B-01 BalanceRule.
## Reverting (`hilbert_shift:<id>:revert`) collapses Room 1 and clears the temporary debt,
## blocked while the player stands inside `secret_room_bounds` (anti-entombment lock).

const TAG := &"hilbert_corridor"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_COPPER := Color("c4785a")
const COLOR_SHIFTED := Color("e86b4a")
const COLOR_ROOM1 := Color("b07ee8")

@export var corridor_id := "dorm_west":
	set(v):
		corridor_id = v
		_sync_interactables()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(1, 3, 1) var max_shift := 2
@export_range(1, 6, 1) var debt_per_shift := 2

## Anti-entombment volume covering extruded Room 1: reverting is refused while player is inside.
@export var secret_room_bounds := Vector3(3.6, 3.2, 4.6):
	set(v):
		secret_room_bounds = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var secret_room_offset := Vector3(-2.5, 1.6, 0.0):
	set(v):
		secret_room_offset = v
		_redraw()

@export var allow_lever_batch_shift := true
@export var auto_interactable := true

var _vis_root: Node3D
var _lamp_mesh: MeshInstance3D
var _vis_shift := 0

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_rebuild_visuals()
		if auto_interactable and allow_lever_batch_shift:
			_ensure_interactables()
	_sync_interactables()
	_redraw()

func resolved_id() -> String:
	return corridor_id.strip_edges() if corridor_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func forward_action() -> String:
	return "hilbert_shift:%s:forward" % fact_id()

func revert_action() -> String:
	return "hilbert_shift:%s:revert" % fact_id()

func is_player_in_secret_room(world_pos: Vector3) -> bool:
	if secret_room_bounds.x <= 0.1 or secret_room_bounds.z <= 0.1:
		return false
	var local := to_local(world_pos) - secret_room_offset
	var h := secret_room_bounds * 0.5
	return absf(local.x) <= h.x and absf(local.y) <= h.y and absf(local.z) <= h.z

func set_visual_shift(offset: int) -> void:
	if offset == _vis_shift:
		return
	_vis_shift = offset
	_sync_visuals()

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"doorplates_shifted",
		"hilbert_shift_" + id,
		"hilbert_room1_open_" + id,
		"hilbert_stretch_" + id,
		"debt_m01",
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if corridor_id.strip_edges() == "":
		out.append("HilbertCorridor3D '%s': corridor_id is empty." % name)
	if secret_room_bounds.x < 1.0 or secret_room_bounds.z < 1.0:
		out.append("HilbertCorridor3D '%s': secret_room_bounds is too small (%s); anti-entombment box required." % [name, str(secret_room_bounds)])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactables() -> void:
	if get_node_or_null("ShiftForwardInteractable") == null:
		var fwd := Interactable.new()
		fwd.name = "ShiftForwardInteractable"
		fwd.interactable_id = "m01_fwd_" + fact_id()
		fwd.title_zh = "宿管铜滑轨 · 顺移门牌"
		fwd.title_en = "Copper Rail · Shift n→n+1"
		fwd.verb_zh = "顺号挪动挤出 1 号密室"
		fwd.verb_en = "Shift doorplates forward"
		fwd.action_id = forward_action()
		fwd.position = Vector3(-0.52, 1.05, 0.0)
		fwd.anchor_offset = Vector3(0.0, 0.25, 0.0)
		fwd.dist_activatable = 2.4
		add_child(fwd)

	if get_node_or_null("ShiftRevertInteractable") == null:
		var rev := Interactable.new()
		rev.name = "ShiftRevertInteractable"
		rev.interactable_id = "m01_rev_" + fact_id()
		rev.title_zh = "宿管铜滑轨 · 逆移归位"
		rev.title_en = "Copper Rail · Revert n+1→n"
		rev.verb_zh = "归位合拢密室平账"
		rev.verb_en = "Revert doorplates home"
		rev.action_id = revert_action()
		rev.position = Vector3(0.52, 1.05, 0.0)
		rev.anchor_offset = Vector3(0.0, 0.25, 0.0)
		rev.dist_activatable = 2.4
		add_child(rev)

func _sync_interactables() -> void:
	var fwd := get_node_or_null("ShiftForwardInteractable")
	if fwd != null and fwd.get("action_id") != null:
		fwd.set("action_id", forward_action())
	var rev := get_node_or_null("ShiftRevertInteractable")
	if rev != null and rev.get("action_id") != null:
		rev.set("action_id", revert_action())

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "HilbertRailVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	var stand := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(1.65, 1.05, 0.30)
	stand.mesh = sm
	stand.position = Vector3(0.0, 0.525, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("4a3228")
	smat.roughness = 0.65
	stand.material_override = smat
	_vis_root.add_child(stand)

	# Distinct left (Shift n->n+1, amber) and right (Revert n+1->n, emerald) levers (>= 1.04m apart)
	for cfg in [[-0.52, Color("e68c48")], [0.52, Color("48c98a")]]:
		var ped := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.24, 0.10, 0.24)
		ped.mesh = pm
		ped.position = Vector3(float(cfg[0]), 1.10, 0.0)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color("2b2420")
		ped.material_override = pmat
		_vis_root.add_child(ped)
		var lev := MeshInstance3D.new()
		var lm_bar := BoxMesh.new()
		lm_bar.size = Vector3(0.08, 0.30, 0.08)
		lev.mesh = lm_bar
		lev.position = Vector3(float(cfg[0]), 1.28, 0.0)
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = cfg[1]
		lmat.emission_enabled = true
		lmat.emission = cfg[1]
		lmat.emission_energy_multiplier = 1.1
		lev.material_override = lmat
		_vis_root.add_child(lev)

	_lamp_mesh = MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.09
	lm.height = 0.18
	_lamp_mesh.mesh = lm
	_lamp_mesh.position = Vector3(0.0, 1.18, 0.0)
	_vis_root.add_child(_lamp_mesh)
	_sync_visuals()

func _sync_visuals() -> void:
	if _lamp_mesh == null or not is_instance_valid(_lamp_mesh):
		return
	var mat := StandardMaterial3D.new()
	if _vis_shift > 0:
		mat.albedo_color = COLOR_SHIFTED
		mat.emission_enabled = true
		mat.emission = COLOR_SHIFTED
		mat.emission_energy_multiplier = 2.0
	else:
		mat.albedo_color = COLOR_COPPER
		mat.emission_enabled = true
		mat.emission = COLOR_COPPER
		mat.emission_energy_multiplier = 0.7
	_lamp_mesh.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(1.0, 1.2, 0.35), Vector3(0.0, 0.6, 0.0), COLOR_COPPER))
	if secret_room_bounds.x >= 0.5 and secret_room_bounds.z >= 0.5:
		root.add_child(Gizmo.box(secret_room_bounds, secret_room_offset, COLOR_ROOM1))
	var tag := Gizmo.label("M-01 希尔伯特走廊 · %s\n[max=%d debt=%d/shift]" % [fact_id(), max_shift, debt_per_shift], COLOR_COPPER, 0.0032)
	tag.position = Vector3(0.0, 1.55, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
