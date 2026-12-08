@tool
extends FactSwitch3D
class_name PortalPort3D
## A doorway in the level's topology (docs/design/world-rules-quantum-spin.md §4). Three jobs:
##
##   graph   `zone` → `leads_to` is an edge of the map the quantum rule's no-stranding check walks
##           (QuantumConnectivity). `safe_exit` marks the way out the rules may never touch: a
##           cycling quantum piece may not contain it, a one-shot collapse may not cut a room off
##           from it.
##   gate    like any FactSwitch3D it may show one of its child shapes by an expression over the
##           facts (shape 0 = shut, any other = open): the hall door that is wood only on the
##           other leaf, the vault wall that opens for three laps left and two right.
##   seam    with `link` set it is one side of a glued seam: walk through it against its arrow
##           (from the front, the side local +Z points to, to the back) and you come out of the
##           linked port along its arrow. Four 90° corners make a corridor loop; skip one with a
##           seam and the loop closes after 270° — the angle deficit you feel but cannot see.
##           Build the corridor behind a seam congruent to the one in front of its partner so the
##           view through the opening is the view you get.
## The opening is a rectangle in local XY (x centred, y from the floor up); the arrow is local +Z.

const SEAM := &"portal_seam"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Cut := preload("BranchCutPlane3D.gd")
const COLOR_SAFE := Color("6ee08f")
const COLOR_SEAM := Color("f0b24a")
const COLOR_PLAIN := Color("9aa3ad")

@export var port_id := "":
	set(v):
		port_id = v
		_redraw()
## The room this side of the door stands in.
@export var zone := "":
	set(v):
		zone = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()
## The room it leads to (empty for a seam: the linked port's zone is where it goes).
@export var leads_to := "":
	set(v):
		leads_to = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()
@export var one_way := false:
	set(v):
		one_way = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()
## The way out the rules may never touch.
@export var safe_exit := false:
	set(v):
		safe_exit = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()
## The other side of a seam (a PortalPort3D); empty = a plain doorway.
@export var link := NodePath(""):
	set(v):
		link = v
		_sync_group()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()
@export var opening := Vector2(1.2, 2.2):
	set(v):
		opening = v
		_redraw()

func _enter_tree() -> void:
	super._enter_tree()
	_sync_group()

func _ready() -> void:
	super._ready()
	_redraw()

func _sync_group() -> void:
	if not is_inside_tree():
		return
	if link.is_empty():
		if is_in_group(SEAM):
			remove_from_group(SEAM)
	elif not is_in_group(SEAM):
		add_to_group(SEAM)

func resolved_id() -> String:
	return port_id if port_id != "" else str(name).to_snake_case()

func fact_id() -> String:
	return resolved_id()

## Passable now: no gate expression, or the gate shows an open shape.
func is_open() -> bool:
	return expression.strip_edges().is_empty() or index != 0

func linked() -> PortalPort3D:
	if link.is_empty() or not is_inside_tree():
		return null
	return get_node_or_null(link) as PortalPort3D

## True when a body entering this port against its arrow may be carried to `linked()`.
## Blocked in reverse when the partner port is marked `one_way` toward this port.
func can_carry() -> bool:
	var other := linked()
	if other == null or not is_open():
		return false
	if other.one_way and other.linked() == self and not one_way:
		return false
	return true

## Where the segment `p0 → p1` (world) passes the opening: +1 along the arrow, -1 against, 0 not at all.
func crossing(p0: Vector3, p1: Vector3) -> int:
	return Cut.plane_crossing(global_transform, opening, p0, p1)

## The world transform that carries what is just behind this port to just in front of the linked one.
func seam_transform() -> Transform3D:
	var other := linked()
	if other == null:
		return Transform3D.IDENTITY
	return other.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * global_transform.affine_inverse()

func rule_warnings() -> PackedStringArray:
	var out := super.rule_warnings()
	var id := resolved_id()
	if zone == "":
		out.append("Port '%s': set its zone (the room this side stands in)." % id)
	if link.is_empty():
		if leads_to == "":
			out.append("Port '%s': set leads_to (or link it to another port to make a seam)." % id)
	else:
		var other := linked()
		if other == null:
			out.append("Port '%s': link does not point at a PortalPort3D." % id)
		else:
			if other == self:
				out.append("Port '%s' is linked to itself." % id)
			elif not one_way and other.linked() != self:
				out.append("Seam '%s' → '%s' is one-sided: link the other port back." % [id, other.resolved_id()])
			if not opening.is_equal_approx(other.opening):
				out.append("Seam '%s': its opening differs from the linked port's." % id)
	if safe_exit and not expression.strip_edges().is_empty():
		out.append("Safe exit '%s' may not be gated by facts: the way out is always open." % id)
	if safe_exit and not link.is_empty():
		out.append("Safe exit '%s' may not be a seam." % id)
	return out

func _redraw() -> void:
	if not is_inside_tree():
		return
	var color := COLOR_SAFE if safe_exit else (COLOR_SEAM if not link.is_empty() else COLOR_PLAIN)
	var root := Gizmo.sheet(opening, color, 0.7)
	var text := ""
	if safe_exit:
		text = "SAFE EXIT · %s → %s" % [zone, leads_to]
	elif not link.is_empty():
		var other := linked()
		var arrow := "→" if one_way else "⇄"
		text = "seam %s %s %s" % [resolved_id(), arrow, other.resolved_id() if other != null else "?"]
	else:
		text = "port %s → %s" % [zone, leads_to]
	if not expression.strip_edges().is_empty():
		text += "\nopen if " + expression.strip_edges()
	var tag := Gizmo.label(text, color, 0.0028)
	tag.position = Vector3(0, opening.y + 0.25, 0)
	root.add_child(tag)
	Gizmo.attach(self, root)
