extends SceneTree
## Dumps the level plan of a scene as JSON and SVG: the data behind the 2D-tab plan plus
## environment fields, routes, triggers, anchors and interactables (addons/archbuilder/structure_dump.gd).
##   <godot> --headless --path . --script res://tools/inspect/archbuilder_dump.gd -- <res://scene.tscn> [--json path] [--svg path]
## Default outputs: .runtime/archbuilder_dump/<scene name>.json and .svg. Exit 0 ok, 2 bad arguments
## or scene, 3 no LevelStructure3D.

const Dump := preload("res://addons/archbuilder/structure_dump.gd")
const OUT_DIR := "res://.runtime/archbuilder_dump/"

func _initialize() -> void:
	run.call_deferred()

func fail(code: int, message: String) -> void:
	printerr("archbuilder_dump: " + message)
	quit(code)

func run() -> void:
	var scene_path := ""
	var json_path := ""
	var svg_path := ""
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		match args[i]:
			"--json":
				i += 1
				json_path = args[i] if i < args.size() else ""
			"--svg":
				i += 1
				svg_path = args[i] if i < args.size() else ""
			_:
				scene_path = args[i]
		i += 1
	if scene_path == "" or not scene_path.begins_with("res://"):
		return fail(2, "usage: --script res://tools/inspect/archbuilder_dump.gd -- <res://scene.tscn> [--json path] [--svg path]")
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return fail(2, "cannot load scene " + scene_path)
	var scene := packed.instantiate()
	root.add_child(scene)
	await Dump.settle(self)
	var data := Dump.dump(scene, scene_path)
	if data.is_empty():
		return fail(3, "%s has no LevelStructure3D" % scene_path)
	var base := scene_path.get_file().get_basename()
	if json_path == "":
		json_path = OUT_DIR + base + ".json"
	if svg_path == "":
		svg_path = OUT_DIR + base + ".svg"
	if not _write(json_path, JSON.stringify(data, "\t")) or not _write(svg_path, Dump.to_svg(data)):
		return fail(2, "cannot write output files")
	print(Dump.summary(data))
	print("json         " + json_path)
	print("svg          " + svg_path)
	quit(0)

func _write(path: String, text: String) -> bool:
	var abs_path := ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	return true
