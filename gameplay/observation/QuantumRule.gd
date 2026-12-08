extends WorldRuleSystem
## Resident rule S-02 — the quantum state of the rooms (docs/design/world-rules-quantum-spin.md §2,
## docs/design/observation-hold.md). Not switched on by any level: it wakes wherever an
## ObservedSector3D (group "quantum") or a QuantumAnchor3D (group "quantum_anchor") stands.
##
## It runs the observation director over the level (the one authored in the scene, or one of its
## own), steps it with the other resident rules, and writes on the shared facts board:
##   variant_<id>      the shape a quantum piece shows now (index)
##   collapsed_<id>    a one-shot piece has settled for good
##   anchored_<id>     an anchor holds that piece or that branch cut right now (the spin rule reads
##                     it: an anchored cut stops turning — the spin × quantum lock)
##   room_unanchored   nothing pins, anchors, strongly lights, or guards any piece of the room (S-02)
##   eyes_closed       player's eyes are closed enough to break visual observation
## One-shot collapses go to the level's save the moment they happen and come back on load.

signal collapsed(sector: Node)

const RULE_ID := "S-02"
const TITLE_ZH := "量子态 · 观测锚定"
const TITLE_EN := "Quantum state · anchoring"
const TAGS := ["quantum", "quantum_anchor"]
const Director := preload("res://gameplay/observation/ObservationDirector.gd")

var director: ObservationDirector
## The director was made by the rule (none authored in the level).
var made_director := false

func phase_priority() -> int:
	return PHASE_SENSOR

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	director = _authored_director(host.scope)
	if director == null:
		director = Director.new()
		director.name = "ObservationDirector"
		add_child(director)
		made_director = true
	# The host steps it, in order with the other resident rules.
	director.set_physics_process(false)
	director.bind(host.scope, host.player(), host.eye_transform)
	if host.ui_layer != null and not is_instance_valid(director.veil):
		director.attach_veil(host.ui_layer)
	if not director.sector_collapsed.is_connected(_on_collapsed):
		director.sector_collapsed.connect(_on_collapsed)

static func _authored_director(scope: Node) -> ObservationDirector:
	if scope == null:
		return null
	if scope is ObservationDirector:
		return scope
	for n in scope.find_children("*", "Node", true, false):
		if n is ObservationDirector:
			return n
	return null

func step(delta: float) -> void:
	if suspended or director == null:
		return
	if not is_instance_valid(director.player):
		director.player = host.player()
	director.step(delta)

static func key(id: String) -> String:
	return FactExpression.sanitize_id(id)

func facts() -> Dictionary:
	if director == null:
		return {}
	var out := director.facts()
	out["eyes_closed"] = bool(director.eyes_closed) or float(director.eye_amount) >= 0.6
	for s in director.sectors:
		var id := key(str(s.fact_id()))
		out["variant_" + id] = int(s.variant)
		out["collapsed_" + id] = bool(s.is_collapsed())
	for id in director.anchored:
		out["anchored_" + key(str(id))] = bool(director.anchored[id])
	return out

func reader_context() -> Dictionary:
	if director == null:
		return {}
	return {
		"eyes_closed": bool(director.eyes_closed) or float(director.eye_amount) >= 0.6,
		"eye_amount": float(director.eye_amount),
		"mirrors": director.mirrors,
		"view_half_angle": director.effective_view_half_angle(),
		"sight_mask": director.sight_mask,
	}

func handle_action(action_id: String) -> bool:
	return director != null and director.handle_action(action_id)

func capture() -> Dictionary:
	return director.capture() if director != null else {}

func restore(snap: Dictionary) -> void:
	if director != null:
		director.restore(snap)

## One-shot pieces that collapsed and keep it ({"collapsed": {id: variant name}}).
func save_state() -> Dictionary:
	var down := {}
	for s in director.sectors:
		var q = s.quantum()
		if q != null and q.persist and q.collapsed:
			down[s.resolved_id()] = s.variant_name()
	return {"collapsed": down} if not down.is_empty() else {}

func load_state(state: Dictionary) -> void:
	var down: Dictionary = state.get("collapsed", {})
	for id in down:
		director.collapse(str(id), true)
	director.rebase_start()

func set_suspended(on: bool) -> void:
	super.set_suspended(on)
	if director != null:
		director.set_suspended("world_rules", on)

func audit() -> PackedStringArray:
	var out := QuantumConnectivity.audit(host.scope)
	for a in director.anchors:
		if a.target_nodes().is_empty():
			out.append("Anchor '%s' holds nothing (no targets)." % a.resolved_id())
	return out

func describe() -> String:
	var down := director.sectors.filter(func(s): return s.is_collapsed()).size()
	var held := director.anchored.values().filter(func(v): return v).size()
	return "%d pieces · %d anchors (%d holding) · %d collapsed%s" % [director.sectors.size(), director.anchors.size(),
		held, down, "" if not made_director else " · director made by the rule"]

func _on_collapsed(s: Node) -> void:
	var q = s.quantum()
	if q != null and q.persist and not director.is_quiet():
		host.save_now()
	collapsed.emit(s)
