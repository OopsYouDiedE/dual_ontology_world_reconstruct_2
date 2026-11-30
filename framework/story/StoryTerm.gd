@tool
extends Resource
class_name StoryTerm
## One condition node of a compiled story cue (the story twin of RuleAstPredicate):
##   var      <object>.<var>                 truthy test of a declared variable
##   cmp      <object>.<var> <op> <number>   numeric comparison
##   time     time <op> HH:MM                comparison with the scene clock
##   seen     seen.<cue_id>                  the cue has already been posted
##   scene    scene.<scene_id>               that scene is the loaded one
##   any      any(<term> | <term> …)
##   always

@export_enum("always", "var", "cmp", "time", "seen", "scene", "any") var kind := "var"
@export var key := ""
@export var negate := false
@export var op := ">="
@export var value := 0.0
@export var children: Array[StoryTerm] = []

## state: StoryState-like object with get_var(key), clock_minutes, fired (Dictionary), scene.
func test(state) -> bool:
	var r := false
	match kind:
		"always":
			r = true
		"var":
			var v = state.get_var(key)
			r = bool(v) if not (v is float or v is int) else float(v) != 0.0
		"cmp":
			r = _compare(float(state.get_var(key)))
		"time":
			r = _compare(float(state.clock_minutes))
		"seen":
			r = state.fired.has(key)
		"scene":
			r = str(state.scene) == key
		"any":
			for c in children:
				if c != null and c.test(state):
					r = true
					break
	return r != negate

func _compare(v: float) -> bool:
	match op:
		"<": return v < value
		"<=": return v <= value
		">": return v > value
		">=": return v >= value
		"==": return is_equal_approx(v, value)
		"!=": return not is_equal_approx(v, value)
	return false

## The first sub-term that blocks this term ("" when it holds): the debugger's "why not".
func blocker(state) -> String:
	return "" if test(state) else to_dsl()

func to_dsl() -> String:
	var s := ""
	match kind:
		"always": s = "always"
		"var": s = key
		"cmp": s = "%s %s %s" % [key, op, _num(value)]
		"time": s = "time %s %s" % [op, minutes_to_hhmm(value)]
		"seen": s = "seen." + key
		"scene": s = "scene." + key
		"any": s = "any(" + " | ".join(PackedStringArray(children.map(func(c): return c.to_dsl()))) + ")"
	return ("not " + s) if negate else s

static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(v)

static func minutes_to_hhmm(m: float) -> String:
	var t := int(floor(m))
	return "%02d:%02d" % [int(t / 60) % 24, t % 60]

## "03:38" → 218.0; -1.0 when unreadable.
static func hhmm_to_minutes(text: String) -> float:
	var parts := text.strip_edges().split(":")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return -1.0
	return float(int(parts[0]) * 60 + int(parts[1]))
