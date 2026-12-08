@tool
extends Node3D
class_name BranchCutPlane3D
## A branch cut (resident rule S-06, docs/design/world-rules-quantum-spin.md): an invisible sheet
## from a pillar (or any singular point) out to the wall. The space around the pillar is a covering
## space and this sheet is where its leaves are glued: crossing along the arrow (local +Z) turns
## the phase on by one, crossing against it turns it back; `winding` keeps the signed count of
## crossings (the winding number) and `tail` the latest turns as tokens ("L" / "R").
##
##   modulus 2   spin ½: one lap is not enough — 360° gets you to the other leaf, 720° back home
##   modulus 3   spin ⅓: 1080° to come back; three leaves (red, blue, home)
##   modulus 1   no leaves, the cut only counts laps (winding locks: "left three round A, right
##               two round B")
## What changes with the phase is not this node's business: FactSwitch3D / PortalPort3D gates read
## `phase_<axis>`, PhaseIndicator3D gauges show it. Put the cut where the pillar or a corner hides
## the things that change at the moment you cross. A QuantumAnchor3D that targets the cut pins its
## phase while engaged.
## The spin rule (gameplay) does the crossing; this node is the geometry and the state.

signal crossed(direction: int)
signal phase_changed(from: int, to: int)

const TAG := &"branch_cut"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const TAIL_MAX := 16
const COLOR := Color("c58cff")

## Its name on the facts board: phase_<axis_id>, winding_<axis_id>, tail_<axis_id>, anchored_<axis_id>.
@export var axis_id := "":
	set(v):
		axis_id = v
		_redraw()
@export_range(1, 12) var modulus := 2:
	set(v):
		modulus = maxi(1, v)
		_redraw()
## The sheet: width along local X (centred), height up local Y from the node.
@export var size := Vector2(2.0, 3.0):
	set(v):
		size = v
		_redraw()
@export var start_phase := 0
## Tokens of a crossing along the arrow / against it (for turn sequences).
@export var plus_token := "L"
@export var minus_token := "R"
## Spatial hysteresis deadband half-width (metres): after a crossing, the body must clear ±hysteresis
## (or leave the sheet's XY span) before another crossing can trigger, preventing jitter/line-scrubbing.
@export_range(0.0, 1.0, 0.05) var hysteresis := 0.25
## Optional minimum time (seconds) between counted crossings on this sheet (0 = spatial hysteresis only).
@export_range(0.0, 2.0, 0.05) var cooldown := 0.0
## Leaving this box (local; zero = never) puts phase, winding and tail back to the start, unless
## an anchor pins the cut: the hall forgets you once you walk out.
@export var home_size := Vector3.ZERO:
	set(v):
		home_size = v
		_redraw()
@export var home_offset := Vector3.ZERO:
	set(v):
		home_offset = v
		_redraw()

var phase := 0
var winding := 0
var crossings := 0
var tail := ""
var _armed := true
var _cooldown_left := 0.0

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	phase = posmod(start_phase, modulus)
	_redraw()

func fact_id() -> String:
	return axis_id if axis_id != "" else str(name).to_snake_case()

## Fact names published by this branch cut on the shared blackboard.
func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray(["phase_" + id, "winding_" + id, "tail_" + id, "anchored_" + id, "spin_tail", "pillar_orbit_complete"])

func spin_label() -> String:
	match modulus:
		1:
			return "winding counter"
		2:
			return "spin ½ · 720°"
	return "spin 1/%d · %d°" % [modulus, 360 * modulus]

func token(direction: int) -> String:
	return plus_token if direction > 0 else minus_token

## Which way the segment `p0 → p1` (world) passes the sheet: +1 along the arrow, -1 against, 0 not at all.
func crossing(p0: Vector3, p1: Vector3) -> int:
	return plane_crossing(global_transform, size, p0, p1)

## The same for any sheet: local XY rectangle (x centred, y from 0 to size.y) at z = 0.
static func plane_crossing(xf: Transform3D, rect: Vector2, p0: Vector3, p1: Vector3) -> int:
	var inv := xf.affine_inverse()
	var a := inv * p0
	var b := inv * p1
	if (a.z < 0.0) == (b.z < 0.0):
		return 0
	var t := a.z / (a.z - b.z)
	var hit := a.lerp(b, t)
	if absf(hit.x) > rect.x * 0.5 or hit.y < -0.05 or hit.y > rect.y + 0.05:
		return 0
	return 1 if b.z >= 0.0 else -1

## True when hysteresis and cooldown allow the next crossing to count.
func is_armed() -> bool:
	return _armed and _cooldown_left <= 0.0

func tick_cooldown(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(0.0, _cooldown_left - maxf(0.0, delta))

## Re-arm the sheet once `world_point` has cleared the ±hysteresis band (or left the sheet's XY span).
func update_arming(world_point: Vector3) -> void:
	if _armed:
		return
	if hysteresis <= 0.0:
		_armed = true
		return
	var local := global_transform.affine_inverse() * world_point
	var outside_xy := absf(local.x) > size.x * 0.5 + hysteresis or local.y < -hysteresis or local.y > size.y + hysteresis
	if outside_xy or absf(local.z) >= hysteresis:
		_armed = true

## Disarm after a counted crossing unless `world_point` already cleared the hysteresis band.
func on_crossed_to(world_point: Vector3) -> void:
	if cooldown > 0.0:
		_cooldown_left = cooldown
	if hysteresis <= 0.0:
		_armed = true
		return
	_armed = false
	update_arming(world_point)

## Apply one crossing. `locked` (an anchor pins the cut): nothing turns. Returns true when it counted.
func cross(direction: int, locked := false) -> bool:
	crossings += 1
	if locked or direction == 0:
		return false
	winding += direction
	tail = (tail + token(direction)).right(TAIL_MAX)
	var from := phase
	phase = posmod(phase + direction, modulus)
	crossed.emit(direction)
	if phase != from:
		phase_changed.emit(from, phase)
	return true

func in_home(world_point: Vector3) -> bool:
	if home_size == Vector3.ZERO:
		return true
	var p := global_transform.affine_inverse() * world_point - home_offset
	var h := home_size * 0.5
	return absf(p.x) <= h.x and absf(p.y) <= h.y and absf(p.z) <= h.z

func at_start() -> bool:
	return phase == posmod(start_phase, modulus) and winding == 0 and tail == ""

## Back to the start (phase, winding, tail). Returns true when anything changed.
func reset() -> bool:
	_armed = true
	_cooldown_left = 0.0
	if at_start():
		return false
	var from := phase
	phase = posmod(start_phase, modulus)
	winding = 0
	tail = ""
	if phase != from:
		phase_changed.emit(from, phase)
	return true

func capture_state() -> Dictionary:
	return {"phase": phase, "winding": winding, "tail": tail, "crossings": crossings}

func restore_state(d: Dictionary) -> void:
	var from := phase
	phase = int(d.get("phase", posmod(start_phase, modulus)))
	winding = int(d.get("winding", 0))
	tail = str(d.get("tail", ""))
	crossings = int(d.get("crossings", 0))
	_armed = true
	_cooldown_left = 0.0
	if phase != from:
		phase_changed.emit(from, phase)

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	var id := fact_id()
	var re := RegEx.create_from_string("^[a-z][a-z0-9_]*$")
	if re.search(id) == null:
		out.append("Branch cut '%s': axis_id must be a lower-case identifier (it becomes phase_%s)." % [name, id])
	if size.x <= 0.05 or size.y <= 0.05:
		out.append("Branch cut '%s': the sheet has no size." % id)
	if is_inside_tree():
		for other in get_tree().get_nodes_in_group(TAG):
			if other != self and other.has_method(&"fact_id") and other.fact_id() == id and _same_scene(other):
				out.append("Branch cut axis '%s' is used twice." % id)
				break
		if Engine.is_editor_hint():
			var scope := Facts.scope_of(self)
			if scope != null:
				var shown := false
				for r in WorldRuleHost.tagged_in(scope, PackedStringArray([WorldRuleHost.READER_GROUP])):
					if r is PhaseIndicator3D and Facts.names_axis(str(r.expression), id):
						shown = true
						break
				if not shown:
					out.append("Branch cut '%s' has no PhaseIndicator3D in the room reading it: the player must see the leaf turn." % id)
	return out

func _same_scene(other: Node) -> bool:
	return other.owner == owner

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Gizmo.sheet(size, COLOR, 0.9)
	var tag := Gizmo.label("S-06 · %s\n%s" % [fact_id(), spin_label()], COLOR, 0.0032)
	tag.position = Vector3(0, size.y + 0.3, 0)
	root.add_child(tag)
	if home_size != Vector3.ZERO:
		root.add_child(Gizmo.box(home_size, home_offset, Color(COLOR, 0.5)))
	Gizmo.attach(self, root)
