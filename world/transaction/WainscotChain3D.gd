@tool
extends Node3D
class_name WainscotChain3D
## C-02 continuous wainscot rail & auspicious starting point.
## Press E once at `points[0]` (auspicious start) to enter CHAIN_ACTIVE auto-trace mode.
## Staying within `reach_radius` (1.15m default) maintains hand contact with `coyote_seconds` (0.45s)
## grace around corners/doorframes. Optional `bridge_segment_index` can be bridged either by
## toggling `bridge_closed` (`c02_bridge:<id>`) or via a FactExpression (`bridge_expression`).

const TAG := &"wainscot_chain"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_START := Color("5cd69a")
const COLOR_CHAIN := Color("a875d1")
const COLOR_ACTIVE := Color("f2c86b")
const COLOR_GAP := Color("e85c5c")

@export var chain_id := "ward_east":
	set(v):
		chain_id = v
		_sync_interactables()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

## Local-space polyline vertices of the continuous wainscot rail (y=0 floor baseline).
@export var points := PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(6.0, 0.0, 0.0)]):
	set(v):
		points = v
		_rebuild_visuals()
		_sync_interactables()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(0.5, 3.0, 0.05) var start_zone_radius := 1.4:
	set(v):
		start_zone_radius = v
		_sync_interactables()
		_redraw()

@export_range(0.5, 2.5, 0.05) var reach_radius := 1.15:
	set(v):
		reach_radius = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(0.05, 2.0, 0.05) var coyote_seconds := 0.45

@export var start_is_auspicious := true:
	set(v):
		start_is_auspicious = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

## Optional segment index `i` (between points[i] and points[i+1]) that starts broken/gapped (-1 = none).
@export var bridge_segment_index := -1:
	set(v):
		bridge_segment_index = v
		_rebuild_visuals()
		_sync_interactables()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

## When `bridge_segment_index >= 0` and `bridge_expression` is empty, toggling this closes/opens the gap.
@export var bridge_closed := false:
	set(v):
		bridge_closed = v
		_sync_visual_colors()
		_redraw()

## Optional FactExpression (e.g. "variant_gap_wall == 1") that bridges `bridge_segment_index` when true.
@export var bridge_expression := "":
	set(v):
		bridge_expression = v
		_compiled_expr = null
		_redraw()

@export var auto_interactable := true

var _initial_bridge_closed := false
var _compiled_expr: RefCounted
var _vis_root: Node3D
var _seg_meshes: Array[MeshInstance3D] = []
var _start_plaque: MeshInstance3D
var _is_active_visual := false
var _is_bridged_visual := true
var _is_coyote_visual := false

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	_initial_bridge_closed = bridge_closed
	if not Engine.is_editor_hint():
		_rebuild_visuals()
		if auto_interactable:
			_ensure_interactables()
	_sync_interactables()
	_sync_visual_colors()
	_redraw()

func resolved_id() -> String:
	return chain_id.strip_edges() if chain_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func start_action_id() -> String:
	return "c02_start:" + fact_id()

func bridge_action_id() -> String:
	return "c02_bridge:" + fact_id()

func world_point(idx: int) -> Vector3:
	if points.is_empty():
		return global_position
	var i := clampi(idx, 0, points.size() - 1)
	return to_global(points[i])

func start_world_pos() -> Vector3:
	return world_point(0)

func reset_state() -> void:
	bridge_closed = _initial_bridge_closed
	_is_active_visual = false
	_is_coyote_visual = false
	_sync_visual_colors()

func is_bridge_intact(facts: Dictionary) -> bool:
	if bridge_segment_index < 0 or bridge_segment_index >= points.size() - 1:
		return true
	if bridge_expression.strip_edges() != "":
		if _compiled_expr == null:
			_compiled_expr = Facts.new(bridge_expression)
		return bool(_compiled_expr.evaluate(facts, false))
	return bridge_closed

func reachable_segment_count(facts: Dictionary) -> int:
	var total := maxi(0, points.size() - 1)
	if total == 0:
		return 0
	if bridge_segment_index >= 0 and bridge_segment_index < total and not is_bridge_intact(facts):
		return bridge_segment_index
	return total

## Computes horizontal XZ distance from `world_pos` to the currently reachable (contiguous from 0)
## wainscot chain, plus normalized progress along the full polyline.
func distance_to_reachable_chain(world_pos: Vector3, facts: Dictionary) -> Dictionary:
	var total_segs := maxi(0, points.size() - 1)
	if total_segs == 0:
		var d0 := Vector2(world_pos.x - global_position.x, world_pos.z - global_position.z).length()
		return {"dist": d0, "progress": 0.0, "nearest": global_position, "blocked_by_gap": false}

	var reach_segs := reachable_segment_count(facts)
	var total_len := 0.0
	for i in range(total_segs):
		total_len += _xz_len(world_point(i), world_point(i + 1))
	total_len = maxf(total_len, 0.001)

	var best_dist := INF
	var best_nearest := start_world_pos()
	var best_along := 0.0
	var accum := 0.0

	if reach_segs == 0:
		var p0 := world_point(0)
		best_dist = _xz_len(world_pos, p0)
		best_nearest = p0
		best_along = 0.0
	else:
		for i in range(reach_segs):
			var a := world_point(i)
			var b := world_point(i + 1)
			var seg_len := _xz_len(a, b)
			var proj := _closest_xz_on_segment(world_pos, a, b)
			if proj.dist < best_dist:
				best_dist = proj.dist
				best_nearest = proj.point
				best_along = accum + proj.t * seg_len
			accum += seg_len

	return {
		"dist": best_dist,
		"progress": clampf(best_along / total_len, 0.0, 1.0),
		"nearest": best_nearest,
		"blocked_by_gap": reach_segs < total_segs,
	}

## Returns sampled world points along the entire authored polyline (for audit() ward intersection checks).
func sample_world_points(step_m: float = 0.5) -> PackedVector3Array:
	var out := PackedVector3Array()
	if points.is_empty():
		return out
	out.append(world_point(0))
	for i in range(points.size() - 1):
		var a := world_point(i)
		var b := world_point(i + 1)
		var seg_len := a.distance_to(b)
		var steps := maxi(1, int(ceil(seg_len / maxf(0.1, step_m))))
		for s in range(1, steps + 1):
			out.append(a.lerp(b, float(s) / float(steps)))
	return out

func set_visual_state(active: bool, bridged: bool, coyote_warn: bool) -> void:
	if active == _is_active_visual and bridged == _is_bridged_visual and coyote_warn == _is_coyote_visual:
		return
	_is_active_visual = active
	_is_bridged_visual = bridged
	_is_coyote_visual = coyote_warn
	_sync_visual_colors()

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"chain_active_" + id,
		"chain_progress_" + id,
		"chain_bridged_" + id,
		"chain_active",
		"auspicious_chain_broken",
	])

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if chain_id.strip_edges() == "":
		out.append("WainscotChain3D '%s': chain_id is empty." % name)
	if points.size() < 2:
		out.append("WainscotChain3D '%s': points must have at least 2 vertices." % name)
	if reach_radius < 0.6:
		out.append("WainscotChain3D '%s': reach_radius (%.2fm) is too tight (< 0.6m)." % [name, reach_radius])
	if bridge_segment_index >= 0 and bridge_segment_index >= points.size() - 1:
		out.append("WainscotChain3D '%s': bridge_segment_index %d is out of range." % [name, bridge_segment_index])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactables() -> void:
	if get_node_or_null("StartInteractable") == null and not points.is_empty():
		var it := Interactable.new()
		it.name = "StartInteractable"
		it.interactable_id = "c02_start_" + fact_id()
		it.title_zh = "吉位墙裙起点"
		it.title_en = "Auspicious Wainscot Start"
		it.verb_zh = "扶墙起手"
		it.verb_en = "Trace wainscot"
		it.action_id = start_action_id()
		it.position = points[0] + Vector3(0.0, 0.95, 0.0)
		it.anchor_offset = Vector3(0.0, 0.25, 0.0)
		it.dist_activatable = maxf(2.0, start_zone_radius + 0.6)
		add_child(it)

	if bridge_segment_index >= 0 and bridge_segment_index < points.size() - 1 and bridge_expression.strip_edges() == "":
		if get_node_or_null("BridgeInteractable") == null:
			var bit := Interactable.new()
			bit.name = "BridgeInteractable"
			bit.interactable_id = "c02_bridge_" + fact_id()
			bit.title_zh = "墙裙断口木门"
			bit.title_en = "Wainscot Gap Panel"
			bit.verb_zh = "闭合/推开补接墙裙"
			bit.verb_en = "Close/Open wainscot bridge"
			bit.action_id = bridge_action_id()
			var mid := (points[bridge_segment_index] + points[bridge_segment_index + 1]) * 0.5
			bit.position = mid + Vector3(0.0, 0.95, 0.0)
			bit.anchor_offset = Vector3(0.0, 0.25, 0.0)
			bit.dist_activatable = 2.4
			add_child(bit)

func _sync_interactables() -> void:
	var sit := get_node_or_null("StartInteractable")
	if sit != null and sit.get("action_id") != null:
		sit.set("action_id", start_action_id())
		if not points.is_empty():
			(sit as Node3D).position = points[0] + Vector3(0.0, 0.95, 0.0)
	var bit := get_node_or_null("BridgeInteractable")
	if bit != null and bit.get("action_id") != null:
		bit.set("action_id", bridge_action_id())
		if bridge_segment_index >= 0 and bridge_segment_index < points.size() - 1:
			var mid := (points[bridge_segment_index] + points[bridge_segment_index + 1]) * 0.5
			(bit as Node3D).position = mid + Vector3(0.0, 0.95, 0.0)

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_seg_meshes.clear()
	_vis_root = Node3D.new()
	_vis_root.name = "WainscotVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	if not points.is_empty():
		_start_plaque = MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.32, 0.24, 0.08)
		_start_plaque.mesh = pm
		_start_plaque.position = points[0] + Vector3(0.0, 1.05, 0.0)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = COLOR_START
		pmat.emission_enabled = true
		pmat.emission = COLOR_START
		pmat.emission_energy_multiplier = 0.85
		_start_plaque.material_override = pmat
		_vis_root.add_child(_start_plaque)

	for i in range(maxi(0, points.size() - 1)):
		var a := points[i]
		var b := points[i + 1]
		var diff := b - a
		var length := diff.length()
		if length < 0.05:
			continue
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09, 0.14, length)
		seg.mesh = bm
		_vis_root.add_child(seg)
		seg.position = (a + b) * 0.5 + Vector3(0.0, 0.95, 0.0)
		if absf(diff.normalized().dot(Vector3.UP)) < 0.99:
			seg.look_at(to_global(b + Vector3(0.0, 0.95, 0.0)), Vector3.UP)
		seg.set_meta("seg_index", i)
		_seg_meshes.append(seg)
	_sync_visual_colors()

func _sync_visual_colors() -> void:
	for seg in _seg_meshes:
		if not is_instance_valid(seg):
			continue
		var idx := int(seg.get_meta("seg_index", -1))
		var is_gap := (idx == bridge_segment_index and not _is_bridged_visual)
		var mat := StandardMaterial3D.new()
		if is_gap:
			mat.albedo_color = COLOR_GAP
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color.a = 0.28
		elif _is_coyote_visual:
			mat.albedo_color = Color("f28044")
			mat.emission_enabled = true
			mat.emission = Color("f28044")
			mat.emission_energy_multiplier = 1.6
		elif _is_active_visual:
			mat.albedo_color = COLOR_ACTIVE
			mat.emission_enabled = true
			mat.emission = COLOR_ACTIVE
			mat.emission_energy_multiplier = 1.3
		else:
			mat.albedo_color = Color("8c6b43")
			mat.emission_enabled = true
			mat.emission = Color("5c4a2e")
			mat.emission_energy_multiplier = 0.25
		seg.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	if not points.is_empty():
		var start_p := points[0] + Vector3(0.0, 0.06, 0.0)
		var ring_pts := PackedVector3Array()
		var segs := 16
		for k in range(segs):
			var a0 := TAU * float(k) / float(segs)
			var a1 := TAU * float(k + 1) / float(segs)
			ring_pts.append(start_p + Vector3(cos(a0) * start_zone_radius, 0.0, sin(a0) * start_zone_radius))
			ring_pts.append(start_p + Vector3(cos(a1) * start_zone_radius, 0.0, sin(a1) * start_zone_radius))
		root.add_child(Gizmo.lines(ring_pts, COLOR_START if start_is_auspicious else COLOR_GAP))
		var tag := Gizmo.label("C-02 · %s\n[reach=%.2fm coyote=%.2fs]" % [fact_id(), reach_radius, coyote_seconds], COLOR_CHAIN, 0.0032)
		tag.position = points[0] + Vector3(0.0, 1.55, 0.0)
		root.add_child(tag)
	for i in range(maxi(0, points.size() - 1)):
		var a := points[i] + Vector3(0.0, 0.95, 0.0)
		var b := points[i + 1] + Vector3(0.0, 0.95, 0.0)
		var col := COLOR_GAP if (i == bridge_segment_index and not bridge_closed and bridge_expression.strip_edges() == "") else COLOR_CHAIN
		root.add_child(Gizmo.lines(PackedVector3Array([a, b]), col))
	Gizmo.attach(self, root)

static func _xz_len(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

static func _closest_xz_on_segment(p: Vector3, a: Vector3, b: Vector3) -> Dictionary:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(p.x - a.x, p.z - a.z)
	var len_sq := ab.length_squared()
	var t := 0.0 if len_sq < 0.00001 else clampf(ap.dot(ab) / len_sq, 0.0, 1.0)
	var closest := a.lerp(b, t)
	var d := Vector2(p.x - closest.x, p.z - closest.z).length()
	return {"dist": d, "t": t, "point": closest}
