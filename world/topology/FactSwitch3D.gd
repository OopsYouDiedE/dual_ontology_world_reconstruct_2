@tool
extends Node3D
class_name FactSwitch3D
## Shows one of its child shapes, picked by an expression over the world rules' facts
## (WorldRuleHost.facts; FactExpression): a door that is iron on one leaf of the hall and wood on
## the other (`phase_atrium`), a wall that opens when the laps are right
## (`winding_a == 3 and winding_b == -2`), a niche that answers a turn sequence
## (`tail_a.ends_with("LLLRR")`), a hatch that wants the lamp off (`phase_x == 1 and not anchored_x`).
## A bool picks shape 0 / 1, a number picks that index. Only the current shape is in the tree
## while the game runs (meshes, colliders and interactables come and go in one frame).
##
## `swap_unseen`: the change waits until the player cannot see it happen (out of the view cone, or
## behind something, including via active RelayMirror3D reflections) — the pillar or the corner does
## the trick, not a pop in plain sight.
## `latch`: once it has left shape 0 it stays (a lock that opened stays open).

signal switched(from: int, to: int)

const READER := &"fact_reader"
const Facts := preload("res://framework/rules/FactExpression.gd")
const Optics := preload("res://world/observation/ObservationOptics.gd")
const SEEN_HALF_ANGLE := 58.0
const SEEN_RANGE := 40.0

@export_multiline var expression := ""
@export var variant_names := PackedStringArray()
@export var index := 0:
	set(v):
		var from := index
		index = v
		if is_node_ready():
			_apply()
			if from != index:
				switched.emit(from, index)
@export var latch := false
@export var swap_unseen := true
## Where it is looked at from (local), and how big it is, for the "could they see it" test.
@export var sample_offset := Vector3(0, 1.2, 0)
@export_range(0.0, 4.0, 0.05) var sample_radius := 0.6
## Editor only: show this shape in the viewport (-1 = the current one).
@export_range(-1, 7) var preview_index := -1:
	set(v):
		preview_index = v
		if is_node_ready():
			_apply()

var latched := false
## A change waiting for a blind spot (-1 = none).
var pending := -1
var _nodes: Array[Node3D] = []
var _expr: FactExpression

func _enter_tree() -> void:
	add_to_group(READER)

func _ready() -> void:
	_nodes.clear()
	for vn in variant_names:
		var n := get_node_or_null(NodePath(vn)) as Node3D
		if n == null:
			push_error("FactSwitch3D '%s': no shape child '%s'" % [name, vn])
			continue
		_nodes.append(n)
	_apply()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for n in _nodes:
			if is_instance_valid(n) and n.get_parent() == null:
				n.free()

func variant_nodes() -> Array[Node3D]:
	return _nodes

func current_name() -> String:
	return variant_names[index] if index >= 0 and index < variant_names.size() else ""

## The shape the facts ask for now (or -1 when the expression cannot be read yet).
func wanted(facts: Dictionary) -> int:
	if expression.strip_edges().is_empty():
		return -1
	if _expr == null or _expr.source != expression:
		_expr = Facts.new(expression)
	var v = _expr.evaluate(facts, null)
	if v == null:
		return -1
	var count := variant_names.size() if not variant_names.is_empty() else 2
	return Facts.to_index(v, count)

func expression_error() -> String:
	return _expr.error if _expr != null else ""

## Read the facts; swap when they ask for another shape (unless the player would see it).
## Returns true when a shape went in or out of the tree.
func apply_facts(facts: Dictionary, ctx: Dictionary) -> bool:
	var want := wanted(facts)
	if want < 0:
		return false
	if latched:
		want = index
	if want == index:
		pending = -1
		return false
	if swap_unseen and could_be_seen(ctx):
		pending = want
		return false
	pending = -1
	set_shape(want)
	return true

func set_shape(i: int) -> void:
	index = i
	if latch and index != 0:
		latched = true

## Sample points used for direct and mirror sightline checks.
func sample_points() -> PackedVector3Array:
	var at := global_transform * sample_offset
	return PackedVector3Array([
		at,
		at + Vector3(0, sample_radius, 0),
		at - Vector3(0, sample_radius * 0.8, 0),
	])

## Is the sample within the eye's cone (directly or reflected in an active mirror) and unobstructed?
func could_be_seen(ctx: Dictionary) -> bool:
	if bool(ctx.get("eyes_closed", false)):
		return false
	if not ctx.has("eye"):
		return false
	var eye: Transform3D = ctx.eye
	var at := global_transform * sample_offset
	var to := at - eye.origin
	var dist := to.length()
	var space: PhysicsDirectSpaceState3D = ctx.get("space")
	var player: Node = ctx.get("player") as Node
	var half_angle: float = maxf(SEEN_HALF_ANGLE, float(ctx.get("view_half_angle", SEEN_HALF_ANGLE)))
	var sight_mask: int = int(ctx.get("sight_mask", 1))
	var pts := sample_points()

	if dist <= SEEN_RANGE:
		var in_direct_cone := true
		if dist > sample_radius + 0.05:
			var ang := rad_to_deg((-eye.basis.z).angle_to(to))
			var widen := rad_to_deg(atan2(sample_radius, dist))
			in_direct_cone = ang <= half_angle + widen
		if in_direct_cone:
			if space == null:
				return true
			var pass_through: Array = [self, player] if is_instance_valid(player) else [self]
			for target in pts:
				if Optics.segment_clear(space, eye.origin, target, pass_through, sight_mask):
					return true

	# Also check active mirrors so a door behind the player never pops while visible in a mirror.
	var mirrors: Array = ctx.get("mirrors", [])
	if not mirrors.is_empty() and Optics.can_see_through_mirrors(eye, pts, mirrors, space, self, player, half_angle, sight_mask):
		return true
	return false

func capture_state() -> Dictionary:
	return {"index": index, "latched": latched}

func restore_state(d: Dictionary) -> void:
	latched = bool(d.get("latched", false))
	pending = -1
	index = int(d.get("index", 0))

func _apply() -> void:
	for i in _nodes.size():
		var n := _nodes[i]
		var here := i == index
		if Engine.is_editor_hint():
			var want := i == (preview_index if preview_index >= 0 and preview_index < _nodes.size() else index)
			if n.visible != want:
				n.visible = want
			continue
		n.visible = true
		if here and n.get_parent() == null:
			add_child(n)
		elif not here and n.get_parent() == self:
			remove_child(n)

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	for vn in variant_names:
		if get_node_or_null(NodePath(vn)) == null and not _nodes.any(func(n): return n.name == vn):
			out.append("%s: no shape child '%s'." % [name, vn])
	if Engine.is_editor_hint() and not expression.strip_edges().is_empty():
		var scope := Facts.scope_of(self)
		if scope != null:
			var err := Facts.check(expression, WorldRuleHost.published_facts_in(scope))
			if err != "":
				out.append("%s: expression '%s' does not read against the facts here (%s)" % [name, expression.strip_edges(), err])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()
