extends RefCounted
class_name RuleAstEngine
## Evaluates compiled 1900 rules for one actor and arbitrates what they must do now
## (docs/design/1900-rule-horror-design-bible.md):
##   - every prohibition of every holding rule applies at once (they never conflict);
##   - instant actions (damp cloth, grip copper pipe, lower gaze, cover mouth…) all run at once;
##   - movement / posture actions compete: the lowest priority number in RuleVocabulary wins.
## An actor is bound only by the rules it knows; rules that hold but the actor does not know
## (or is misled about by faction dogma, e.g. railroad_faction on P-04) are reported as `blind`.

const Vocab := preload("res://framework/rules/RuleVocabulary.gd")
const Compiler := preload("res://framework/rules/RuleDslCompiler.gd")

var rules: Array = []
var _by_id := {}

## Compile and add a rule from DSL; returns the compile result.
func add_source(source: String, text_zh := "", text_en := "") -> Dictionary:
	var res := Compiler.compile(source)
	if res.ok:
		res.rule.text_zh = text_zh
		res.rule.text_en = text_en
		add_rule(res.rule)
	return res

func add_rule(rule) -> void:
	if _by_id.has(rule.id):
		rules.erase(_by_id[rule.id])
	rules.append(rule)
	_by_id[rule.id] = rule

func rule(id: String):
	return _by_id.get(id)

func ids() -> PackedStringArray:
	return PackedStringArray(rules.map(func(r): return r.id))

## actor: {scope: "player" | "contracted" | "railroad_faction" | "outsider",
##         known: PackedStringArray (empty = all), facts: Dictionary, sample: EnvSample or null}
## Returns {holding, active, blind: PackedStringArray, forbid: {word: rule_id},
##          instant: PackedStringArray, move: String, move_rule: String, moves: Array[{action, rule, priority}]}
func evaluate(actor: Dictionary) -> Dictionary:
	var scope := str(actor.get("scope", "player"))
	var known: PackedStringArray = actor.get("known", PackedStringArray())
	var facts: Dictionary = actor.get("facts", {})
	facts["always"] = true
	var sample = actor.get("sample", null)
	var out := {"holding": PackedStringArray(), "active": PackedStringArray(), "blind": PackedStringArray(),
		"forbid": {}, "instant": PackedStringArray(), "move": "", "move_rule": "", "moves": []}
	for r in rules:
		if not r.binds(scope) or not r.holds(facts, sample):
			continue
		if r.forbid.is_empty() and r.actions.is_empty():
			continue  # pure statement: nothing to do
		out.holding.append(r.id)
		if not known.is_empty() and not known.has(r.id):
			out.blind.append(r.id)
			continue
		out.active.append(r.id)
		for w in r.forbid:
			if not out.forbid.has(w):
				out.forbid[w] = r.id
		for a in r.actions:
			if Vocab.is_instant(a):
				if not out.instant.has(a):
					out.instant.append(a)
			else:
				out.moves.append({"action": a, "rule": r.id, "priority": Vocab.priority(a)})
	out.moves.sort_custom(func(x, y): return int(x.priority) < int(y.priority))
	if not out.moves.is_empty():
		out.move = out.moves[0].action
		out.move_rule = out.moves[0].rule
	return out

## The rule an attempted act breaks under `result` ("" when allowed).
static func violated_by(result: Dictionary, act: String) -> String:
	return str(result.forbid.get(act, ""))

## What happens when `rule_id` is broken, by danger phase.
func consequence(rule_id: String, lethal: bool) -> String:
	var r = rule(rule_id)
	return r.consequence(lethal) if r != null else "none"
