extends RefCounted
class_name StoryBook
## The compiled story script: declarations (scenes, objects, variables, trigger targets, hooks,
## speakers) and every cue, in script order. Produced only by StoryDslCompiler.

var source := ""
var errors := PackedStringArray()
## id -> {zh, en, start (minutes), spm (real seconds per game minute)}
var scenes := {}
## id -> {zh, en}
var objects := {}
## "<object>.<var>" -> {type: bool|num, default, min?, max?, zh}
var vars := {}
## kind -> {target: note}
var triggers := {}
## id -> note
var hooks := {}
## id -> {zh, en}
var speakers := {}
var cues: Array = []
var cue_by_id := {}
var seen_refs: Array = []

func ok() -> bool:
	return errors.is_empty()

func cue(id: String) -> StoryCue:
	return cue_by_id.get(id)

func default_of(key: String):
	var info: Dictionary = vars.get(key, {})
	return info.get("default", false)

## Variables of one object, in declaration order.
func vars_of(object_id: String) -> PackedStringArray:
	var out := PackedStringArray()
	for k in vars:
		if str(k).get_slice(".", 0) == object_id:
			out.append(k)
	return out

func cues_in(scene_id: String) -> Array:
	return cues.filter(func(c): return c.scene == "" or c.scene == scene_id)
