extends RefCounted
class_name FactExpression
## A condition or a number over the world rules' shared facts (WorldRuleHost.facts), written as a
## Godot Expression whose identifiers are fact names:
##   phase_atrium == 1 and not anchored_atrium
##   winding_a == 3 and winding_b == -2
##   tail_a.ends_with("LLLRR")
## Facts that do not exist yet make the expression fail quietly: the default comes back until
## the rule that publishes them is awake.

const MAX_EXPRESSION_LENGTH := 1024

var source := ""
## Last parse or run error ("" when fine).
var error := ""
var _expr: Expression
var _parsed_source := ""
var _ref_names := PackedStringArray()
var _ref_sn: Array[StringName] = []
var _values := []

func _init(text := "") -> void:
	source = text

func _compile() -> void:
	_parsed_source = source
	if source.length() > MAX_EXPRESSION_LENGTH:
		error = "expression exceeds maximum length (%d)" % MAX_EXPRESSION_LENGTH
		_expr = null
		_ref_names = PackedStringArray()
		_ref_sn.clear()
		_values.clear()
		return
	_ref_names = unknown_names(source, PackedStringArray())
	_ref_sn.clear()
	for n in _ref_names:
		_ref_sn.append(StringName(n))
	_values.resize(_ref_names.size())
	_expr = Expression.new()
	if _expr.parse(source, _ref_names) != OK:
		error = _expr.get_error_text()
		_expr = null
	else:
		error = ""

func evaluate(facts: Dictionary, default_value = null):
	if source.strip_edges().is_empty():
		return default_value
	if _expr == null or source != _parsed_source:
		if source != _parsed_source:
			_compile()
	if _expr == null:
		return default_value
	var count := _ref_names.size()
	for i in count:
		var k: String = _ref_names[i]
		if facts.has(k):
			_values[i] = facts[k]
		else:
			var sn: StringName = _ref_sn[i]
			if facts.has(sn):
				_values[i] = facts[sn]
			else:
				error = "missing fact " + k
				return default_value
	var out = _expr.execute(_values, null, false, true)
	if _expr.has_execute_failed():
		error = _expr.get_error_text()
		return default_value
	error = ""
	return out

const WORDS := ["and", "or", "not", "in", "true", "false", "null", "PI", "TAU", "INF", "NAN"]

## Read `text` against the fact names alone: "" when it parses and every name in it is a fact.
## (Expression itself takes an unknown name for a property of `self` and only fails when run.)
static func check(text: String, names: PackedStringArray) -> String:
	if text.strip_edges().is_empty():
		return ""
	if text.length() > MAX_EXPRESSION_LENGTH:
		return "expression exceeds maximum length (%d)" % MAX_EXPRESSION_LENGTH
	var e := Expression.new()
	if e.parse(text, names) != OK:
		return e.get_error_text()
	var unknown := unknown_names(text, names)
	return "" if unknown.is_empty() else "unknown fact %s" % ", ".join(unknown)

## The bare names in `text` that are not facts (string literals, .methods and calls left out).
static func unknown_names(text: String, names: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var i := 0
	var n := text.length()
	while i < n:
		var c := text[i]
		if c == "\"" or c == "'":
			i += 1
			while i < n and text[i] != c:
				i += 2 if text[i] == "\\" else 1
			i += 1
			continue
		if c == "_" or (c >= "a" and c <= "z") or (c >= "A" and c <= "Z"):
			var j := i
			while j < n and (text[j] == "_" or text[j].is_valid_int() or (text[j] >= "a" and text[j] <= "z") or (text[j] >= "A" and text[j] <= "Z")):
				j += 1
			var word := text.substr(i, j - i)
			var before := text.substr(0, i).strip_edges(false, true)
			var after := text.substr(j).strip_edges(true, false)
			if not before.ends_with(".") and not after.begins_with("(") and not WORDS.has(word) and not names.has(word) and not out.has(word):
				out.append(word)
			i = j
			continue
		if c.is_valid_int():
			while i < n and (text[i] == "_" or text[i] == "." or text[i].is_valid_int() or (text[i] >= "a" and text[i] <= "z") or (text[i] >= "A" and text[i] <= "Z")):
				i += 1
			continue
		i += 1
	return out

## A result as a shape index: bool → 0 / 1, numbers rounded and clamped to [0, count - 1].
static func to_index(value, count: int) -> int:
	var i := 0
	match typeof(value):
		TYPE_BOOL:
			i = 1 if value else 0
		TYPE_INT, TYPE_FLOAT:
			i = int(round(float(value)))
		_:
			i = 0
	return clampi(i, 0, maxi(0, count - 1)) if count > 0 else i

## A result as a signed number (bool → 0 / 1).
static func to_number(value) -> int:
	match typeof(value):
		TYPE_BOOL:
			return 1 if value else 0
		TYPE_INT, TYPE_FLOAT:
			return int(round(float(value)))
	return 0

## Normalize an identifier fragment for fact names (lowercase [a-z0-9_], others replaced by _).
static func sanitize_id(id: String) -> String:
	var out := ""
	for ch in id.to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" else "_"
	return out

## Resolve the scene/level root for editor or runtime audits of `node`.
static func scope_of(node: Node) -> Node:
	if node == null or not node.is_inside_tree():
		return null
	if Engine.is_editor_hint() and node.get_tree().edited_scene_root != null:
		return node.get_tree().edited_scene_root
	if node.owner != null:
		return node.owner
	return node.get_tree().current_scene

## True when `expression` references `<prefix><axis>` as a whole identifier (e.g. phase_atrium).
static func names_axis(expression: String, axis: String, prefixes := ["phase_", "winding_", "tail_"]) -> bool:
	for k in prefixes:
		var needle: String = str(k) + axis
		var at: int = expression.find(needle)
		while at >= 0:
			var left_ok: bool = at == 0 or not _is_ident_char(expression.unicode_at(at - 1))
			var end: int = at + needle.length()
			var right_ok: bool = end >= expression.length() or not _is_ident_char(expression.unicode_at(end))
			if left_ok and right_ok:
				return true
			at = expression.find(needle, at + 1)
	return false

static func _is_ident_char(c: int) -> bool:
	return (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95
