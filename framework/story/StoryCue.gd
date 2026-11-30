@tool
extends Resource
class_name StoryCue
## A compiled story cue (the story twin of RuleAstRule): in which scene, on which trigger, under
## which object state it may play, who says it, what it changes and which host hooks it calls.
## Built only by StoryDslCompiler from the one story script, so every line in the game is
## traceable to one block of that script.

@export var id := ""
@export var scene := ""                     ## "" = any scene
## Trigger alternatives, each "kind" or "kind target" (tick · event wake · gaze vault · interact watch
## · enter nave · choice hale · after <cue>). `time HH:MM` compiles to tick + a time term.
@export var on: PackedStringArray = PackedStringArray()
@export var when_all: Array[StoryTerm] = []
@export_enum("thought", "hale", "player", "object", "none") var by := "none"
@export var object_label_zh := ""          ## BY object <name>: the trigger object named in the script
@export var object_label_en := ""
@export var choice_zh := ""                ## ON choice: the menu label
@export var choice_en := ""
@export var text_zh := ""
@export var text_en := ""
## Effects: [{key, op ("=", "+=", "-="), value}]
@export var effects: Array[Dictionary] = []
@export var calls: PackedStringArray = PackedStringArray()
@export var priority := 0
@export var repeat := false
@export var note := ""
@export var order := 0                      ## position in the script (ties break by script order)
@export_multiline var source := ""

func silent() -> bool:
	return text_zh.is_empty() and text_en.is_empty()

func listens(kind: String, target := "") -> bool:
	for t in on:
		var k := t.get_slice(" ", 0)
		var tg := t.substr(k.length()).strip_edges()
		if k == kind and (tg == target or (tg.is_empty() and target.is_empty())):
			return true
	return false

func listens_kind(kind: String) -> bool:
	for t in on:
		if t.get_slice(" ", 0) == kind:
			return true
	return false

## Gaze and tick lines are not queued: if the caption bar is busy they simply wait or fade away.
func droppable() -> bool:
	for t in on:
		var k := t.get_slice(" ", 0)
		if k != "gaze" and k != "tick":
			return false
	return true

func holds(state) -> bool:
	if scene != "" and str(state.scene) != scene:
		return false
	for p in when_all:
		if p == null or not p.test(state):
			return false
	return true

## Why this cue cannot play right now ("" = it can).
func blockers(state) -> PackedStringArray:
	var out := PackedStringArray()
	if scene != "" and str(state.scene) != scene:
		out.append("scene.%s" % scene)
	for p in when_all:
		if p != null and not p.test(state):
			out.append(p.to_dsl())
	return out
