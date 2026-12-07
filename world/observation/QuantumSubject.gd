@tool
extends Node
class_name QuantumSubject
## Modifier for an ObservedSector3D: how that piece of room lives under the resident quantum rule
## (S-02; docs/design/world-rules-quantum-spin.md). Put it as a child of the sector; the sector's
## child shapes are its variants.
##
##   ONE_SHOT_LOCK  the main state of the way on (a door, a passage, a shortcut). Until it
##                  collapses it is superposed (drifts like any sector, or, with `superposed` off,
##                  keeps its authored shape). Walking through it while it shows
##                  `collapse_variant` (PASS_THROUGH), or the story's ritual (RITUAL), collapses it
##                  for good: held by its own lifecycle, never drifting again, written to the save.
##                  You may hold it with an anchor and look as long as you like before you go
##                  through — that is the preview; going through is the confirmation.
##                  The check refuses a collapse that cuts the room off from a safe exit.
##   CYCLIC_ORDER   minor states (a clue, a stepping plank, a side door): each time it is left
##                  unseen for `cycle_seconds` it steps strictly index → (index + 1) % N, never by
##                  chance, so two or three looks always bring the wanted state round. The room's
##                  safe-exit ports may never be part of it.

enum Lifecycle { ONE_SHOT_LOCK, CYCLIC_ORDER }
enum Confirm { PASS_THROUGH, RITUAL }

@export var lifecycle: Lifecycle = Lifecycle.CYCLIC_ORDER:
	set(v):
		lifecycle = v
		update_configuration_warnings()
## ONE_SHOT_LOCK: the variant it collapses into (the way through).
@export var collapse_variant := "":
	set(v):
		collapse_variant = v
		update_configuration_warnings()
@export var confirm: Confirm = Confirm.PASS_THROUGH
## ONE_SHOT_LOCK: drift between its shapes until it collapses (off: hold the authored shape until the ritual).
@export var superposed := true
## ONE_SHOT_LOCK: keep the collapse in the level's save.
@export var persist := true
## CYCLIC_ORDER: seconds left unseen before it steps on (0 = the sector's own drift time).
@export_range(0.0, 60.0, 0.1) var cycle_seconds := 1.5
## The room it stands in (for the no-stranding check); empty = the zone of the ports in its shapes.
@export var zone := ""
## Ports this subject must never touch and whose way out must survive every one of its states
## (empty = every safe-exit port in the level).
@export var safe_exit_ports: Array[NodePath] = []
## Editor only: show this variant in the viewport (-1 = the authored one). No effect in the game.
@export_range(-1, 7) var preview_index := -1:
	set(v):
		preview_index = v
		if is_inside_tree() and Engine.is_editor_hint() and sector() != null:
			sector().preview_variant = v

var collapsed := false

func sector() -> ObservedSector3D:
	return get_parent() as ObservedSector3D

func is_one_shot() -> bool:
	return lifecycle == Lifecycle.ONE_SHOT_LOCK

func collapse_index() -> int:
	var s := sector()
	return s.variant_index(collapse_variant) if s != null else -1

func lifecycle_name() -> String:
	return "one_shot" if is_one_shot() else "cyclic"

func safe_ports() -> Array[Node]:
	var out: Array[Node] = []
	for p in safe_exit_ports:
		var n := get_node_or_null(p)
		if n != null:
			out.append(n)
	return out

func _ready() -> void:
	if Engine.is_editor_hint() and preview_index >= 0 and sector() != null:
		sector().preview_variant = preview_index

func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	var s := sector()
	if s == null:
		out.append("QuantumSubject modifies an ObservedSector3D: make it a child of one.")
		return out
	if s.variant_names.size() < 2:
		out.append("A quantum subject needs at least two variants.")
	if is_one_shot() and collapse_index() < 0:
		out.append("One-shot lock: collapse_variant must name one of %s." % str(s.variant_names))
	if not is_one_shot() and not s.drift_next.is_empty():
		out.append("Cyclic order ignores the sector's drift_next (it always steps index + 1).")
	for p in safe_exit_ports:
		if get_node_or_null(p) == null:
			out.append("Safe exit port %s not found." % str(p))
	return out
