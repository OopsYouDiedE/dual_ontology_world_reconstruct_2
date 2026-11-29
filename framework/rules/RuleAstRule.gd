@tool
extends Resource
class_name RuleAstRule
## A compiled rule (RuleAstNode root): who it binds, when it holds, what it forbids, what it
## makes you do, and what follows in each danger phase. Built only by RuleDslCompiler from the
## typed DSL, so every rule here is executable and unambiguous.
## The player-facing wording (text_zh / text_en) is carried along for the field guide; hidden
## rules (Hale's H1–H6) have `hidden = true` and are never printed.

@export var id := ""
@export var hidden := false
@export var scope: PackedStringArray = PackedStringArray(["player"])
@export var when_all: Array[RuleAstPredicate] = []
@export var forbid: PackedStringArray = PackedStringArray()
@export var actions: PackedStringArray = PackedStringArray()
@export var consequence_prologue := "faint_reset"
@export var consequence_main := "death"
@export_multiline var text_zh := ""
@export_multiline var text_en := ""
@export_multiline var source := ""

func holds(facts: Dictionary, sample) -> bool:
	if when_all.is_empty():
		return false
	for p in when_all:
		if p == null or not p.test(facts, sample):
			return false
	return true

func binds(scope_name: String) -> bool:
	return scope.has(scope_name)

func consequence(lethal: bool) -> String:
	return consequence_main if lethal else consequence_prologue
