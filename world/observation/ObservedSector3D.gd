@tool
extends Node3D
class_name ObservedSector3D
## A piece of a room that only keeps its shape while something holds it: a door that can be a
## wall, a chair that can be somewhere else. Its shapes are the child nodes named in
## `variant_names` (authored in the scene; only the current one is in the tree while the game
## runs, so its meshes, colliders and interactables come and go in one frame).
##
## Who holds it is decided elsewhere (gameplay's ObservationDirector) and handed to `advance()`:
##   pin (coin / wedge) or strong light  -> HELD: instability back to 0, nothing moves
##   watched, in at least a glow         -> WATCHED: instability frozen where it is
##   neither                             -> DRIFT: instability climbs; at T1 and T2 the shape
##                                          creeps (nudge / twist), at 1.0 it becomes the next
##                                          variant, once, until somebody has seen it again.
##
## As a quantum subject (resident rule S-02, docs/design/world-rules-quantum-spin.md) it is in the
## group "quantum", so the rule wakes wherever one stands. A QuantumSubject child (modifier) says
## how it lives: one-shot lock (superposed until passed through or the ritual, then collapsed for
## good) or cyclic order (strictly index → index + 1 each time it is left unseen).

signal variant_changed(from: int, to: int)
signal stage_changed(stage: int)
signal hold_changed(hold_state: int, holders: int)
## One-shot lock: it has collapsed for good into this variant.
signal collapsed(variant: int)

enum Hold { HELD, WATCHED, DRIFT }

const BY_PIN := 1
const BY_LIGHT := 2
const BY_GAZE := 4
const BY_MIRROR_GAZE := 8
const BY_MIRROR_LIGHT := 16
## A QuantumAnchor3D on it (light circuit, mirror frustum, pinned snapshot).
const BY_ANCHOR := 32
## Its own lifecycle holds it: collapsed for good, or a one-shot waiting for its ritual.
const BY_LOCK := 64
const HOLDING := BY_PIN | BY_LIGHT | BY_MIRROR_LIGHT | BY_ANCHOR | BY_LOCK
const WATCHING := BY_GAZE | BY_MIRROR_GAZE
const T1 := 0.34
const T2 := 0.67
const LOOSE_GROUP := &"observation_loose_item"
## The resident quantum rule wakes on this tag.
const TAG := &"quantum"
const Facts := preload("res://framework/rules/FactExpression.gd")

@export var sector_id := ""
## Child nodes that are this sector's shapes, in drift order.
@export var variant_names := PackedStringArray()
@export var variant := 0:
	set(v):
		var from := variant
		variant = v
		if is_node_ready():
			_apply_variant()
			if from != variant:
				variant_changed.emit(from, variant)
## What each variant drifts into (index per variant); empty = the next one, round and round.
@export var drift_next := PackedInt32Array()
## Unheld and unwatched with open eyes, it changes after this long…
@export var drift_seconds := 24.0
## …and after this long once the eyes are shut.
@export var closed_eyes_seconds := 3.0
## Box (local) whose centre and four corners are tested for light and for sight.
@export var sample_size := Vector3(1.0, 2.0, 0.2)
@export var sample_offset := Vector3(0.0, 1.0, 0.0)
## The sector will not change while the player stands in this box (local; zero = no check):
## nothing closes on somebody standing in the doorway.
@export var clearance_size := Vector3.ZERO
@export var clearance_offset := Vector3.ZERO
## How far the current shape creeps at T1 (twice that at T2), and how far it turns.
@export var nudge := Vector3(0.05, 0.0, 0.03)
@export var twist_deg := 3.0
## Loose things (group observation_loose_item) caught in the clearance box when the sector
## changes are set down here instead of being walled in.
@export var evict_marker := NodePath()

var instability := 0.0
var hold_state: int = Hold.HELD
var holders := 0
var stage := 0
## It has changed and nobody has seen it since: it waits.
var spent := false
var flips := 0
## Best light on it this step (ObservationOptics.GRADE_*), for readouts.
var light_grade := 0
## Editor only: show this variant in the viewport instead of the current one (-1 = the current).
var preview_variant := -1:
	set(v):
		preview_variant = v
		if is_node_ready():
			_apply_variant()

var _nodes: Array[Node3D] = []
var _rest: Array[Transform3D] = []

func observation_kind() -> String:
	return "sector"

func resolved_id() -> String:
	return sector_id if sector_id != "" else str(name)

## Its name on the world rules' blackboard (variant_<id>, collapsed_<id>, anchored_<id>).
func fact_id() -> String:
	return resolved_id()

## Fact names published by this quantum piece on the shared blackboard.
func published_facts() -> PackedStringArray:
	var id := Facts.sanitize_id(fact_id())
	return PackedStringArray(["variant_" + id, "collapsed_" + id, "anchored_" + id, "room_unanchored"])

func _enter_tree() -> void:
	add_to_group(TAG)

## The QuantumSubject modifier under it, if any.
func quantum() -> QuantumSubject:
	for c in get_children():
		if c is QuantumSubject:
			return c
	return null

func _ready() -> void:
	_nodes.clear()
	_rest.clear()
	for vn in variant_names:
		var n := get_node_or_null(NodePath(vn)) as Node3D
		if n == null:
			push_error("ObservedSector3D '%s': no variant child '%s'" % [resolved_id(), vn])
			continue
		_nodes.append(n)
		_rest.append(n.transform)
		for socket in _sockets_under(n):
			socket.owner_sector = self
	_apply_variant()

func _notification(what: int) -> void:
	# Variants that are not in the tree would outlive the sector otherwise.
	if what == NOTIFICATION_PREDELETE:
		for n in _nodes:
			if is_instance_valid(n) and n.get_parent() == null:
				n.free()

func variant_count() -> int:
	return variant_names.size()

func variant_name(index := -1) -> String:
	var i := variant if index < 0 else index
	return variant_names[i] if i >= 0 and i < variant_names.size() else ""

func variant_index(vname: String) -> int:
	return variant_names.find(vname)

## Every variant's root node, in or out of the tree.
func variant_nodes() -> Array[Node3D]:
	return _nodes

func next_variant(from := -1) -> int:
	var i := variant if from < 0 else from
	var q := quantum()
	if q != null and q.lifecycle == QuantumSubject.Lifecycle.CYCLIC_ORDER:
		return (i + 1) % maxi(1, variant_names.size())
	if i < drift_next.size():
		return drift_next[i]
	return (i + 1) % maxi(1, variant_names.size())

func sample_points() -> PackedVector3Array:
	var h := sample_size * 0.45
	var gt := global_transform
	return PackedVector3Array([
		gt * sample_offset,
		gt * (sample_offset + Vector3(h.x, h.y, h.z)),
		gt * (sample_offset + Vector3(-h.x, h.y, -h.z)),
		gt * (sample_offset + Vector3(h.x, -h.y, -h.z)),
		gt * (sample_offset + Vector3(-h.x, -h.y, h.z)),
	])

func player_inside(world_point: Vector3) -> bool:
	if clearance_size == Vector3.ZERO:
		return false
	return _in_clearance(world_point, Vector3(0.3, 0.2, 0.3))

func _in_clearance(world_point: Vector3, margin := Vector3.ZERO) -> bool:
	var p := global_transform.affine_inverse() * world_point - clearance_offset
	var h := clearance_size * 0.5 + margin
	return absf(p.x) <= h.x and absf(p.y) <= h.y and absf(p.z) <= h.z

## One step of the state machine. `holder_mask` is who holds it now (BY_*); `blocked` keeps it
## from changing this step (the player stands in it). Returns true when it changed variant.
func advance(holder_mask: int, delta: float, eyes_closed: bool, blocked := false) -> bool:
	var q := quantum()
	if q != null:
		if q.collapsed or (q.is_one_shot() and not q.superposed):
			holder_mask |= BY_LOCK
		elif q.is_one_shot() and q.confirm == QuantumSubject.Confirm.PASS_THROUGH and blocked and variant == q.collapse_index():
			# Walking through it while it is the way through is the observation that settles it.
			collapse()
			holder_mask |= BY_LOCK
	var state: int = Hold.DRIFT
	if holder_mask & HOLDING:
		state = Hold.HELD
	elif holder_mask & WATCHING:
		state = Hold.WATCHED
	var flipped := false
	match state:
		Hold.HELD:
			instability = 0.0
			spent = false
		Hold.WATCHED:
			spent = false
		Hold.DRIFT:
			if not spent and next_variant() != variant:
				instability += delta / maxf(0.05, drift_time(eyes_closed))
				if instability >= 1.0:
					if blocked:
						instability = 0.999
					else:
						flipped = true
	if state != hold_state or holder_mask != holders:
		hold_state = state
		holders = holder_mask
		hold_changed.emit(hold_state, holders)
	if flipped:
		flip()
	else:
		_set_stage(0 if instability < T1 else (1 if instability < T2 else 2))
	return flipped

## Seconds unheld and unwatched before it changes (a cyclic subject's own cycle time first).
func drift_time(eyes_closed: bool) -> float:
	var q := quantum()
	if q != null and q.lifecycle == QuantumSubject.Lifecycle.CYCLIC_ORDER and q.cycle_seconds > 0.0:
		return minf(q.cycle_seconds, closed_eyes_seconds) if eyes_closed else q.cycle_seconds
	return closed_eyes_seconds if eyes_closed else drift_seconds

## One-shot lock: collapse for good into the modifier's collapse variant (from wherever it is).
## Returns false when it has no one-shot modifier or has already collapsed.
func collapse() -> bool:
	var q := quantum()
	if q == null or not q.is_one_shot() or q.collapsed:
		return false
	var to := q.collapse_index()
	if to < 0:
		push_error("ObservedSector3D '%s': collapse variant '%s' is not one of %s" % [resolved_id(), q.collapse_variant, variant_names])
		return false
	q.collapsed = true
	instability = 0.0
	spent = false
	_set_stage(0)
	if variant != to:
		flips += 1
		variant = to
		_evict_loose_items()
	collapsed.emit(variant)
	return true

func is_collapsed() -> bool:
	var q := quantum()
	return q != null and q.collapsed

## Become the next variant now.
func flip() -> void:
	instability = 0.0
	spent = true
	flips += 1
	_set_stage(0)
	variant = next_variant()
	_evict_loose_items()

## Back to a known state (room reset); a one-shot comes back collapsed or not as told.
func reset_to(index: int, collapsed_state := false) -> void:
	var q := quantum()
	if q != null:
		q.collapsed = collapsed_state and q.is_one_shot()
	instability = 0.0
	spent = false
	_set_stage(0)
	variant = index

func _set_stage(s: int) -> void:
	if s == stage:
		return
	stage = s
	_apply_stage()
	stage_changed.emit(stage)

func _apply_stage() -> void:
	if variant < 0 or variant >= _nodes.size():
		return
	var n := _nodes[variant]
	var rest := _rest[variant]
	n.transform = Transform3D(rest.basis.rotated(Vector3.UP, deg_to_rad(twist_deg) * stage), rest.origin + nudge * stage)

func _apply_variant() -> void:
	for i in _nodes.size():
		var n := _nodes[i]
		n.transform = _rest[i]
		var here := i == variant
		if Engine.is_editor_hint():
			var want := i == (preview_variant if preview_variant >= 0 and preview_variant < _nodes.size() else variant)
			if n.visible != want:
				n.visible = want
			continue
		n.visible = true
		if here and n.get_parent() == null:
			add_child(n)
		elif not here and n.get_parent() == self:
			remove_child(n)
	if stage != 0:
		_apply_stage()

func _evict_loose_items() -> void:
	if clearance_size == Vector3.ZERO or not is_inside_tree():
		return
	var to := get_node_or_null(evict_marker) as Node3D
	if to == null:
		return
	for item in get_tree().get_nodes_in_group(LOOSE_GROUP):
		if item is Node3D and _in_clearance((item as Node3D).global_position):
			(item as Node3D).global_position = to.global_position

static func _sockets_under(node: Node) -> Array:
	var out := []
	for c in node.get_children():
		if c.has_method(&"observation_kind") and c.observation_kind() == "socket":
			out.append(c)
		out.append_array(_sockets_under(c))
	return out

## The no-stranding checks of the quantum rule for this subject (QuantumConnectivity), for the
## editor badge (ActiveRulesProbe3D) and the node's own warnings.
func rule_warnings() -> PackedStringArray:
	var scope := _audit_scope()
	return QuantumConnectivity.audit(scope, self) if scope != null else PackedStringArray()

func _audit_scope() -> Node:
	return Facts.scope_of(self)

func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	for vn in variant_names:
		if get_node_or_null(NodePath(vn)) == null and not _nodes.any(func(n): return n.name == vn):
			out.append("No variant child named '%s'." % vn)
	out.append_array(rule_warnings())
	return out
