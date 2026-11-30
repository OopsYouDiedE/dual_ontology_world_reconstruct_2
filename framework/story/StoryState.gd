extends RefCounted
class_name StoryState
## The live story state every cue is judged against: the loaded scene, the scene clock, every
## object variable and which cues have already played. Snapshots round-trip through
## to_dict / from_dict (the editor's story debugger reads and writes the same dictionary).

var book: StoryBook
var scene := ""
var clock_minutes := 0.0
var vars := {}
var fired := {}

func _init(b: StoryBook = null) -> void:
	book = b

func get_var(key: String):
	if vars.has(key):
		return vars[key]
	return book.default_of(key) if book != null else false

func set_var(key: String, value) -> void:
	if book != null and book.vars.has(key):
		var info: Dictionary = book.vars[key]
		if info.type == "bool":
			value = bool(value) if not (value is float or value is int) else float(value) != 0.0
		else:
			value = float(value)
			if info.has("min"):
				value = clampf(value, float(info.min), float(info.max))
	vars[key] = value

func reset_vars() -> void:
	vars.clear()
	if book != null:
		for k in book.vars:
			vars[k] = book.vars[k].default
	fired.clear()

func to_dict() -> Dictionary:
	return {"scene": scene, "clock": clock_minutes, "vars": vars.duplicate(), "fired": fired.keys()}

func from_dict(d: Dictionary) -> void:
	scene = str(d.get("scene", scene))
	clock_minutes = float(d.get("clock", clock_minutes))
	var vs: Dictionary = d.get("vars", {})
	for k in vs:
		set_var(str(k), vs[k])
	fired.clear()
	for id in d.get("fired", []):
		fired[str(id)] = true
