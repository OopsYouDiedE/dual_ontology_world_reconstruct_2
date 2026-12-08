extends Node
class_name WorldRuleSystem
## One resident world rule — a system axiom of the world, written once (docs/design/world-rules-quantum-spin.md).
## A level never switches it on or off: the rule is listed once in project settings
## (`academy/world_rules/systems`, like an autoload) and WorldRuleHost wakes it only where nodes
## carrying one of its TAGS (groups) stand. No such node in the level: never instantiated.
##
## A subclass declares, as constants (read without instancing, so the editor badge
## ActiveRulesProbe3D and the host agree):
##   RULE_ID    the rulebook id (AcademyRuleBook), e.g. "S-02"
##   TITLE_ZH / TITLE_EN
##   TAGS       groups whose nodes wake it, e.g. ["quantum", "quantum_anchor"]
## and overrides the virtuals below. Facts it publishes go on the host's shared blackboard under
## identifier keys (phase_<axis>, variant_<id>, anchored_<id>…), where every other rule and every
## fact reader (gates, phase switches, gauges) can read them.

## Recommended step-order tiers (lower runs earlier; ties keep registry order).
const PHASE_SENSOR := 10
const PHASE_WORLD := 50
const PHASE_META := 80
const PHASE_DAEMON := 90
const PHASE_DEFAULT := 100

var host: WorldRuleHost
## The tagged nodes that woke it.
var subjects: Array[Node] = []
var suspended := false

static func meta_of(script: Script) -> Dictionary:
	var c := script.get_script_constant_map()
	return {
		"rule_id": str(c.get("RULE_ID", "")),
		"title_zh": str(c.get("TITLE_ZH", "")),
		"title_en": str(c.get("TITLE_EN", "")),
		"tags": PackedStringArray(c.get("TAGS", [])),
		"script": script,
	}

func meta() -> Dictionary:
	return meta_of(get_script())

func rule_id() -> String:
	return str(meta().rule_id)

# ── virtuals ────────────────────────────────────────────────────────────────

## Step priority (lower runs earlier): Sensor=10, World=50, Meta=80, Daemon=90, default=100.
func phase_priority() -> int:
	return PHASE_DEFAULT

## Called once with the tagged nodes found in the level (never empty).
func attach(nodes: Array[Node]) -> void:
	subjects = nodes

## One step of the rule (the host calls it every physics frame, sorted by phase_priority()).
func step(_delta: float) -> void:
	pass

## Facts for the shared blackboard (identifier keys).
func facts() -> Dictionary:
	return {}

## Extra context fields contributed to `fact_reader` nodes each step (e.g. eyes_closed, mirrors).
func reader_context() -> Dictionary:
	return {}

## Level actions this rule answers itself; true = handled.
func handle_action(_action_id: String) -> bool:
	return false

func capture() -> Dictionary:
	return {}

func restore(_snap: Dictionary) -> void:
	pass

## What must outlive the level (one-shot collapses): written to the level's save by the host.
func save_state() -> Dictionary:
	return {}

func load_state(_state: Dictionary) -> void:
	pass

## Design problems in its subjects (the no-stranding checks…); empty = sound.
func audit() -> PackedStringArray:
	return PackedStringArray()

func set_suspended(on: bool) -> void:
	suspended = on

## One line for the F2 blueprint and the game MCP.
func describe() -> String:
	return "%d nodes" % subjects.size()
