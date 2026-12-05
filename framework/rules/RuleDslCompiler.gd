extends RefCounted
class_name RuleDslCompiler
## Typed Rule DSL → RuleAstRule, 1:1 and unambiguous (1900-rule-horror-design-bible.md §05). One clause per line:
##
##   RULE P-04 FOR player, contracted
##   WHEN fact.gas_flame_cyan
##   FORBID turn_up_gas_valve, strike_match
##   DO damp_cloth_cover_lamp, grip_copper_pipe
##   PROLOGUE faint_reset MAIN critical_blast
##   HIDDEN                                   (optional: never printed)
##
## Terms: fact.<FACT> · not <term> · env.<channel> <op> <number> · any(<term> | <term> …) · always.
## Every word must come from RuleVocabulary; unknown words are compile errors, never guesses.
## A player-written rule can only bind and oblige (forbid / do); it cannot switch off the
## physical consequences of the 38 world-OS rules, which the environment field applies regardless.

const Vocab := preload("res://framework/rules/RuleVocabulary.gd")
const Rule := preload("res://framework/rules/RuleAstRule.gd")
const Pred := preload("res://framework/rules/RuleAstPredicate.gd")

## Returns {ok: bool, rule: RuleAstRule or null, errors: PackedStringArray}.
static func compile(source: String) -> Dictionary:
	var errors := PackedStringArray()
	var rule := Rule.new()
	rule.source = source.strip_edges()
	var seen := {}
	for raw in source.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var head := line.get_slice(" ", 0).to_upper()
		var rest := line.substr(head.length()).strip_edges()
		if seen.has(head) and head != "HIDDEN":
			errors.append("duplicate clause %s" % head)
		seen[head] = true
		match head:
			"RULE":
				var parts := rest.split(" FOR ", false, 1)
				rule.id = parts[0].strip_edges()
				if rule.id.is_empty():
					errors.append("RULE needs an id")
				if parts.size() > 1:
					var sc := PackedStringArray()
					for s in parts[1].split(",", false):
						var name := s.strip_edges()
						if not name in Vocab.SCOPES:
							errors.append("unknown scope '%s'" % name)
						sc.append(name)
					rule.scope = sc
			"WHEN":
				for term in _split_top(rest, " AND "):
					var res := _term(term.strip_edges(), errors)
					if res != null:
						rule.when_all.append(res)
			"FORBID":
				rule.forbid = _words(rest, Vocab.PROHIBITIONS, "prohibition", errors)
			"DO":
				rule.actions = _words(rest, Vocab.ACTIONS, "action", errors)
			"PROLOGUE":
				var parts := rest.split(" MAIN ", false, 1)
				rule.consequence_prologue = _consequence(parts[0].strip_edges(), errors)
				if parts.size() > 1:
					rule.consequence_main = _consequence(parts[1].strip_edges(), errors)
			"MAIN":
				rule.consequence_main = _consequence(rest, errors)
			"HIDDEN":
				rule.hidden = true
			_:
				errors.append("unknown clause '%s'" % head)
	if rule.id.is_empty() and not seen.has("RULE"):
		errors.append("missing RULE clause")
	if rule.when_all.is_empty():
		errors.append("missing WHEN clause")
	if rule.forbid.is_empty() and rule.actions.is_empty() and not _is_statement(rule):
		errors.append("rule obliges nothing: add FORBID or DO")
	return {"ok": errors.is_empty(), "rule": rule if errors.is_empty() else null, "errors": errors}

## A pure statement ("instruments never malfunction") holds always and obliges nothing.
static func _is_statement(rule) -> bool:
	return rule.when_all.size() == 1 and rule.when_all[0].kind == "always"

static func _words(text: String, table: Dictionary, what: String, errors: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for w in text.split(",", false):
		var word := w.strip_edges()
		if not table.has(word):
			errors.append("unknown %s '%s'" % [what, word])
		elif not out.has(word):
			out.append(word)
	return out

static func _consequence(word: String, errors: PackedStringArray) -> String:
	if not Vocab.CONSEQUENCES.has(word):
		errors.append("unknown consequence '%s'" % word)
	return word

## Split on a separator that is not inside parentheses.
static func _split_top(text: String, sep: String) -> PackedStringArray:
	var out := PackedStringArray()
	var depth := 0
	var start := 0
	var i := 0
	while i < text.length():
		var ch := text[i]
		if ch == "(":
			depth += 1
		elif ch == ")":
			depth -= 1
		elif depth == 0 and text.substr(i, sep.length()) == sep:
			out.append(text.substr(start, i - start))
			i += sep.length()
			start = i
			continue
		i += 1
	out.append(text.substr(start))
	return out

static func _term(text: String, errors: PackedStringArray) -> RuleAstPredicate:
	var p := Pred.new()
	if text.begins_with("not "):
		var inner := _term(text.substr(4).strip_edges(), errors)
		if inner != null:
			inner.negate = not inner.negate
		return inner
	if text == "always":
		p.kind = "always"
		return p
	if text.begins_with("any(") and text.ends_with(")"):
		p.kind = "any"
		for part in _split_top(text.substr(4, text.length() - 5), "|"):
			var c := _term(part.strip_edges(), errors)
			if c != null:
				p.children.append(c)
		if p.children.size() < 2:
			errors.append("any(…) needs at least two terms: '%s'" % text)
		return p
	if text.begins_with("fact."):
		p.kind = "fact"
		p.key = text.substr(5)
		if not Vocab.FACTS.has(p.key):
			errors.append("unknown fact '%s'" % p.key)
			return null
		return p
	if text.begins_with("env."):
		var tokens := text.substr(4).split(" ", false)
		if tokens.size() != 3 or not tokens[2].is_valid_float():
			errors.append("env term must read 'env.<channel> <op> <number>': '%s'" % text)
			return null
		p.kind = "env"
		p.key = tokens[0]
		p.op = tokens[1]
		p.value = tokens[2].to_float()
		if not p.key in Vocab.env_channels():
			errors.append("unknown channel '%s'" % p.key)
		if not p.op in Vocab.ENV_OPS:
			errors.append("unknown operator '%s'" % p.op)
		return p
	errors.append("cannot read term '%s'" % text)
	return null

## RuleAstRule → canonical DSL (compile(decompile(r)) reproduces r).
static func decompile(rule) -> String:
	var lines := PackedStringArray()
	lines.append("RULE %s FOR %s" % [rule.id, ", ".join(rule.scope)])
	lines.append("WHEN " + " AND ".join(PackedStringArray(rule.when_all.map(func(p): return p.to_dsl()))))
	if not rule.forbid.is_empty():
		lines.append("FORBID " + ", ".join(rule.forbid))
	if not rule.actions.is_empty():
		lines.append("DO " + ", ".join(rule.actions))
	lines.append("PROLOGUE %s MAIN %s" % [rule.consequence_prologue, rule.consequence_main])
	if rule.hidden:
		lines.append("HIDDEN")
	return "\n".join(lines)
