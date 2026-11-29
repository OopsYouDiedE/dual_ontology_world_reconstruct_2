@tool
extends Resource
class_name RuleAstPredicate
## One condition node of a compiled rule: a fact, an environment comparison, or any-of.

@export_enum("always", "fact", "env", "any") var kind := "fact"
@export var key := ""
@export var negate := false
@export var op := ">"
@export var value := 0.0
@export var children: Array[RuleAstPredicate] = []

func test(facts: Dictionary, sample) -> bool:
	var r := false
	match kind:
		"always":
			r = true
		"fact":
			r = bool(facts.get(key, false))
		"env":
			var v := 0.0
			if sample != null:
				v = sample.scalar(key) if sample.has_method("scalar") else float(sample.get(key))
			elif facts.has("env." + key):
				v = float(facts["env." + key])
			match op:
				"<": r = v < value
				"<=": r = v <= value
				">": r = v > value
				">=": r = v >= value
				"==": r = is_equal_approx(v, value)
				"!=": r = not is_equal_approx(v, value)
		"any":
			for c in children:
				if c != null and c.test(facts, sample):
					r = true
					break
	return r != negate

func to_dsl() -> String:
	var s := ""
	match kind:
		"always": s = "always"
		"fact": s = "fact." + key
		"env": s = "env.%s %s %s" % [key, op, str(value)]
		"any": s = "any(" + " | ".join(PackedStringArray(children.map(func(c): return c.to_dsl()))) + ")"
	return ("not " + s) if negate else s
