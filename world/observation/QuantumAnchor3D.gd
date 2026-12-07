@tool
extends Node3D
class_name QuantumAnchor3D
## An anchor of the resident quantum rule (S-02): it holds its targets in their present state for
## as long as it is engaged, wherever the player is looking. Targets are ObservedSector3D pieces
## (held like a pin holds them) and BranchCutPlane3D cuts (their phase is pinned: crossings stop
## turning the sheet and leaving the hall no longer resets it — the spin × quantum lock, through
## the shared fact `anchored_<axis>` and nothing else).
##
##   LIGHT_CIRCUIT    holds while the SwitchLamp3D on its circuit (`lamp`) burns, however far the
##                    targets are from that lamp (a fuse-board gas jet, a beam on the pillar).
##   MIRROR_FRUSTUM   holds while someone looks into the mirror (`mirror`) from in front of it,
##                    within `reach`: the mirror keeps what it shows.
##   STATIC_SNAPSHOT  holds while `engaged` (a photograph pinned up); with `toggleable`, E on it
##                    (action obs_anchor:<id>) pins and unpins it.
## Children named `Engaged` / `Released` show with the state (the photograph pinned up / lying
## on the shelf). The editor draws a line from the anchor to every target (and to its lamp or mirror).

signal engaged_changed(on: bool)

const TAG := &"quantum_anchor"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Optics := preload("ObservationOptics.gd")
const COLORS := [Color("ffc46b"), Color("8fd3ff"), Color("f2f2f2")]

enum Mode { LIGHT_CIRCUIT, MIRROR_FRUSTUM, STATIC_SNAPSHOT }

@export var anchor_id := ""
@export var mode: Mode = Mode.LIGHT_CIRCUIT:
	set(v):
		mode = v
		_redraw()
@export var targets: Array[NodePath] = []:
	set(v):
		targets = v
		_redraw()
## LIGHT_CIRCUIT: the lamp on this circuit.
@export var lamp := NodePath():
	set(v):
		lamp = v
		_redraw()
## MIRROR_FRUSTUM: the mirror that keeps what it shows.
@export var mirror := NodePath():
	set(v):
		mirror = v
		_redraw()
@export_range(0.5, 20.0, 0.1) var reach := 4.5
@export_range(5.0, 60.0, 1.0) var view_half_angle := 26.0
## STATIC_SNAPSHOT: pinned up or not.
@export var engaged := true:
	set(v):
		if engaged == v:
			return
		engaged = v
		_sync_switch()
		engaged_changed.emit(engaged)
@export var toggleable := false
## The AcademyInteractable that pins / unpins it (its verb follows the state).
@export var switch_path := NodePath("Switch")

var _redraw_t := 0.0

func observation_kind() -> String:
	return "anchor"

func resolved_id() -> String:
	return anchor_id if anchor_id != "" else str(name)

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	_sync_switch()
	_redraw()
	set_process(Engine.is_editor_hint())

func _process(delta: float) -> void:
	_redraw_t += delta
	if _redraw_t >= 0.5:
		_redraw_t = 0.0
		_redraw()

func target_nodes() -> Array[Node]:
	var out: Array[Node] = []
	for p in targets:
		var n := get_node_or_null(p)
		if n != null:
			out.append(n)
	return out

## Fact ids of the targets (sector ids, cut axis ids).
func target_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for n in target_nodes():
		if n.has_method(&"fact_id"):
			out.append(str(n.fact_id()))
	return out

func lamp_node() -> Node:
	return get_node_or_null(lamp) if not lamp.is_empty() else null

func mirror_node() -> Node:
	return get_node_or_null(mirror) if not mirror.is_empty() else null

## Holding now, for an eye at `eye`.
func holds(eye: Transform3D) -> bool:
	match mode:
		Mode.LIGHT_CIRCUIT:
			var l := lamp_node()
			return l != null and bool(l.get("lit"))
		Mode.STATIC_SNAPSHOT:
			return engaged
		Mode.MIRROR_FRUSTUM:
			var m := mirror_node()
			if m == null or not m.has_method(&"relays") or not m.relays():
				return false
			var glass: Transform3D = m.glass_transform()
			var to_eye := eye.origin - glass.origin
			if to_eye.dot(glass.basis.z.normalized()) <= 0.05 or to_eye.length() > reach:
				return false
			return Optics.in_cone(eye.origin, -eye.basis.z, glass.origin, view_half_angle)
	return false

func toggle() -> bool:
	if mode == Mode.STATIC_SNAPSHOT and toggleable:
		engaged = not engaged
		return true
	return false

func _sync_switch() -> void:
	if not is_inside_tree():
		return
	var on := get_node_or_null("Engaged") as Node3D
	if on != null:
		on.visible = engaged
	var off := get_node_or_null("Released") as Node3D
	if off != null:
		off.visible = not engaged
	var sw := get_node_or_null(switch_path)
	if sw != null and toggleable:
		sw.set("verb_zh", "取下照片" if engaged else "钉上照片")
		sw.set("verb_en", "Unpin the photograph" if engaged else "Pin the photograph")

func _redraw() -> void:
	if not is_inside_tree():
		return
	var pts := PackedVector3Array()
	var from := Vector3.ZERO
	for n in target_nodes():
		if n is Node3D:
			pts.append(from)
			pts.append(to_local(_target_point(n as Node3D)))
	for n in [lamp_node(), mirror_node()]:
		if n is Node3D:
			pts.append(from)
			pts.append(to_local((n as Node3D).global_position))
	var root := Node3D.new()
	root.add_child(Gizmo.lines(pts, COLORS[mode]))
	var tag := Gizmo.label("S-02 anchor · %s" % ["light circuit", "mirror frustum", "snapshot"][mode], COLORS[mode], 0.003)
	tag.position = Vector3(0, 0.35, 0)
	root.add_child(tag)
	Gizmo.attach(self, root)

static func _target_point(n: Node3D) -> Vector3:
	if n.has_method(&"sample_points"):
		var pts: PackedVector3Array = n.sample_points()
		if not pts.is_empty():
			return pts[0]
	return n.global_position + Vector3(0, 1.0, 0)

func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if target_nodes().is_empty():
		out.append("An anchor needs at least one target (an ObservedSector3D or a BranchCutPlane3D).")
	if mode == Mode.LIGHT_CIRCUIT and lamp_node() == null:
		out.append("Light circuit: set `lamp` to the SwitchLamp3D on this circuit.")
	if mode == Mode.MIRROR_FRUSTUM and mirror_node() == null:
		out.append("Mirror frustum: set `mirror` to a RelayMirror3D.")
	return out
