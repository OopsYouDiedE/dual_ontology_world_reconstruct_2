extends SceneTree
## path_guard regression test (addons/path_guard). Builds throw-away fixture trees under the user
## data dir and moves things around in them with the same code the editor plugin and
## move.gd use, covering every known trap:
##   res:// literals in code / scenes / .import / project.godot (autoload, main scene) / JSON /
##   Python / docs backticks; root-relative prose paths; Markdown links (and a moved Markdown
##   file's own links); relative preload; directory prefix constants ("dir/" + name); stems
##   completed with an extension; "$ROOT/x" suffixes; glb-extracted textures and their import
##   settings; .uid / .import sidecars; Python parents[N]; path boundaries (X.gd vs X.gdshader,
##   dir vs dir_suffix); conflicts; swaps; git mv history; check.gd findings; the plugin's
##   already-moved mode; the move.gd command line.
## Plus the nine evaluation moves (a, b, c, d, d2, e, e2, f, f2) on look-alike fixtures.
##
##   godot --headless --path . -s res://tests/addons/path_guard_test.gd
##
## path-guard: ignore-file  (fixture paths below are not references to this repository)

const Rewriter := preload("res://addons/path_guard/PathRewriter.gd")
const Planner := preload("res://addons/path_guard/MovePlanner.gd")
const Plugin := preload("res://addons/path_guard/plugin.gd")

var failed := 0
var passed := 0
var fx := ""


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if ok:
		passed += 1
	else:
		failed += 1


# ------------------------------------------------------------------ fixture

func glb_bytes(image_names: Array) -> PackedByteArray:
	var images := []
	for n in image_names:
		images.append({"name": n, "mimeType": "image/png", "bufferView": 0})
	var json := JSON.stringify({"asset": {"version": "2.0"}, "images": images,
		"bufferViews": [{"buffer": 0, "byteLength": 4}], "buffers": [{"byteLength": 4}]})
	while json.length() % 4 != 0:
		json += " "
	var body := json.to_utf8_buffer()
	var out := PackedByteArray()
	out.resize(20)
	out.encode_u32(0, 0x46546C67)
	out.encode_u32(4, 2)
	out.encode_u32(8, 20 + body.size())
	out.encode_u32(12, body.size())
	out.encode_u32(16, 0x4E4F534A)
	out.append_array(body)
	return out


func png_bytes() -> PackedByteArray:
	return PackedByteArray([0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10, 0, 0, 0, 13, 0, 0, 0, 0])


func scene_import(src: String, uid: String) -> String:
	return "[remap]\n\nimporter=\"scene\"\nimporter_version=1\ntype=\"PackedScene\"\nuid=\"%s\"\npath=\"res://.godot/imported/%s-0.scn\"\n\n[deps]\n\nsource_file=\"res://%s\"\ndest_files=[\"res://.godot/imported/%s-0.scn\"]\n\n[params]\n\nnodes/root_type=\"\"\nmeshes/generate_lods=true\n_subresources={}\ngltf/naming_version=2\ngltf/embedded_image_handling=1\n" % [uid, src.get_file(), src, src.get_file()]


func texture_import(src: String, uid: String) -> String:
	return "[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\nuid=\"%s\"\npath.s3tc=\"res://.godot/imported/%s-0.s3tc.ctex\"\n\n[deps]\n\nsource_file=\"res://%s\"\ndest_files=[\"res://.godot/imported/%s-0.s3tc.ctex\"]\n\n[params]\n\ncompress/mode=2\nmipmaps/generate=true\nprocess/fix_alpha_border=false\n" % [uid, src.get_file(), src, src.get_file()]


func fixture_files() -> Dictionary:
	return {
		"project.godot": "[application]\n\nconfig/name=\"Fixture\"\nrun/main_scene=\"res://shell/Main.tscn\"\n\n[autoload]\n\nBridge=\"*res://svc/live/Bridge.gd\"\n\n[editor_plugins]\n\nenabled=PackedStringArray(\"res://addons/demo/plugin.cfg\")\n",
		"addons/demo/plugin.cfg": "[plugin]\nname=\"Demo\"\nscript=\"demo.gd\"\n",
		"addons/demo/demo.gd": "@tool\nextends EditorPlugin\n",
		"shell/Main.tscn": "[gd_scene load_steps=2 format=3 uid=\"uid://fxmain\"]\n\n[ext_resource type=\"Script\" uid=\"uid://fxlang\" path=\"res://lib/ui/Lang.gd\" id=\"1_l\"]\n\n[node name=\"Main\" type=\"Node\"]\nscript = ExtResource(\"1_l\")\n",
		"lib/ui/Lang.gd": "extends RefCounted\n## Language table.\n",
		"lib/ui/Lang.gd.uid": "uid://fxlang\n",
		"lib/ui/Lang.gdshader": "shader_type spatial;\n",
		"lib/ui/Lang.gdshader.uid": "uid://fxlangshader\n",
		"lib/ui/Langs.gd": "extends RefCounted\nconst L := preload(\"res://lib/ui/Lang.gd\")\n",
		"lib/ui/Hud.gd": "extends Node\nconst L := preload(\"res://lib/ui/Lang.gd\")\nconst S := preload(\"res://lib/ui/Lang.gdshader\")\nconst LS := preload(\"res://lib/ui/Langs.gd\")\nconst SIB := preload(\"Lang.gd\")\nconst SIB_SHADER := preload(\"Lang.gdshader\")\nconst RULE := \"res://(lib|props/(?!x))\"\n",
		"svc/live/Bridge.gd": "extends Node\n",
		"svc/live/Bridge.gd.uid": "uid://fxbridge\n",
		"svc/live/bridge.py": "AUTOLOAD = 'Bridge=\"*res://svc/live/Bridge.gd\"'\n",
		"props/orrery/Orrery.gd": "extends Node3D\nconst ASSETS := \"res://props/orrery/meshes/\"\nvar spring := preload(\"res://props/orrery/Spring.gd\").new()\nvar shader := preload(\"Spring.gdshader\")\nvar ink := \"res://props/orrery/Ink.png\"\n\nfunc piece(key: String) -> PackedScene:\n\treturn load(ASSETS + key + \".glb\")\n",
		"props/orrery/Spring.gd": "extends Node3D\nvar finish := preload(\"res://props/orrery/Spring.gdshader\")\n",
		"props/orrery/Spring.gd.uid": "uid://fxspring\n",
		"props/orrery/Spring.gdshader": "shader_type spatial;\n",
		"props/orrery/Spring.gdshader.uid": "uid://fxspringshader\n",
		"props/orrery/meshes/Case.glb": glb_bytes([]),
		"props/orrery/meshes/Case.glb.import": scene_import("props/orrery/meshes/Case.glb", "uid://fxcase"),
		"props/orrery/Ink.png": png_bytes(),
		"props/orrery/Ink.png.import": texture_import("props/orrery/Ink.png", "uid://fxink"),
		"props/orrery_glass/Glass.gd": "extends Node\n",
		"props/hall/Well.gd": "extends Node\nconst W = preload(\"res://props/orrery/Orrery.gd\")\nconst G = preload(\"res://props/orrery_glass/Glass.gd\")\n",
		"props/lamp/Lamp.gd": "extends Node3D\n",
		"props/lamp/Lamp.tscn": "[gd_scene format=3 uid=\"uid://fxlamp\"]\n\n[ext_resource type=\"Script\" path=\"res://props/lamp/Lamp.gd\" id=\"1\"]\n\n[node name=\"Lamp\" type=\"Node3D\"]\nscript = ExtResource(\"1\")\n",
		"levels/Room.tscn": "[gd_scene format=3 uid=\"uid://fxroom\"]\n\n[ext_resource type=\"PackedScene\" path=\"res://props/lamp/Lamp.tscn\" id=\"1\"]\n\n[node name=\"Room\" type=\"Node3D\"]\n\n[node name=\"Lamp\" parent=\".\" instance=ExtResource(\"1\")]\n",
		"art/kit/seat.glb": glb_bytes(["dungeon_texture"]),
		"art/kit/seat.glb.import": scene_import("art/kit/seat.glb", "uid://fxseat"),
		"art/kit/seat_dungeon_texture.png": png_bytes(),
		"art/kit/seat_dungeon_texture.png.import": texture_import("art/kit/seat_dungeon_texture.png", "uid://fxseattex"),
		"art/kit/seat_detail.png": png_bytes(),
		"art/kit/seat_detail.png.import": texture_import("art/kit/seat_detail.png", "uid://fxseatdetail"),
		"catalog.json": "{\n  \"seat\": \"res://art/kit/seat.glb\",\n  \"detail\": \"res://art/kit/seat_detail.png\"\n}\n",
		"play/crossing/Watch.gd": "extends Node\nfunc chart():\n\tvar map := preload(\"Chart.gd\").new()\n\treturn map\n",
		"play/crossing/Chart.gd": "extends RefCounted\n",
		"play/crossing/Chart.gd.uid": "uid://fxchart\n",
		"scripts/probe_level.py": "\"\"\"Usage: python scripts/probe_level.py --scene r01\"\"\"\nfrom pathlib import Path\nROOT = Path(__file__).resolve().parents[1]\nDUMP = \"res://scripts/level_dump.gd\"\n",
		"scripts/level_dump.gd": "extends SceneTree\n## Used by `scripts/probe_level.py`.\n",
		"scripts/run_all.py": "STEPS = [\n    ('probe', 'scripts/probe_level.py'),\n    ('chart', 'play/crossing/Chart'),  # completed with .gd\n]\nWRAP = f\"$ROOT/scripts/probe_level.py\"\n",
		"docs/guide/README.md": "# Guide\n\nMain scene: [Main.tscn](../../shell/Main.tscn), also `shell/Main.tscn` and `res://lib/ui/Lang.gd`.\nRun `python scripts/probe_level.py`. See [chart](../../play/crossing/Chart.gd).\nOrrery folder: `props/orrery/`, script props/orrery/Spring.gd. Not this: props/orrery_glass/Glass.gd.\nInk: ![ink](../../props/orrery/Ink.png). Sibling: [other](other.md).\n",
		"docs/guide/other.md": "Other page, back to [guide](README.md).\n",
		"docs/guide/index.html": "<p><a href=\"../../shell/Main.tscn\">main</a> <code>shell/Main.tscn</code> <code>props/orrery/</code></p>\n",
		"README.md": "# Fixture\n\n[guide](docs/guide/README.md) and **shell/Main.tscn**.\n",
	}


func build() -> void:
	if DirAccess.dir_exists_absolute(fx):
		_rmrf(fx)
	DirAccess.make_dir_recursive_absolute(fx)
	var files := fixture_files()
	for rel in files:
		var p := fx.path_join(rel)
		DirAccess.make_dir_recursive_absolute(p.get_base_dir())
		var f := FileAccess.open(p, FileAccess.WRITE)
		var v: Variant = files[rel]
		if v is PackedByteArray:
			f.store_buffer(v)
		else:
			f.store_buffer(str(v).to_utf8_buffer())
		f.close()


func _rmrf(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		DirAccess.remove_absolute(dir.path_join(f))
	for sd in d.get_directories():
		_rmrf(dir.path_join(sd))
	DirAccess.remove_absolute(dir)


func read(rel: String) -> String:
	return FileAccess.get_file_as_string(fx.path_join(rel))


func exists(rel: String) -> bool:
	return FileAccess.file_exists(fx.path_join(rel))


## Same sequence as move.gd: expand -> plan -> execute -> apply. Returns the planner result
## plus {plan, warnings, executed}.
func move(pairs: Array, use_git := false) -> Dictionary:
	var mp := Planner.expand(fx, pairs)
	if not mp.ok:
		mp["executed"] = false
		return mp
	var plan := Rewriter.plan(fx, mp.map)
	var warnings: PackedStringArray = mp.warnings.duplicate()
	warnings.append_array(Planner.analyze(fx, mp.map))
	warnings.append_array(plan.warnings)
	var ex := Planner.execute(fx, mp.file_moves, use_git)
	var werr := Rewriter.apply(fx, plan)
	mp["plan"] = plan
	mp["warnings"] = warnings
	mp["executed"] = ex.ok and werr.is_empty()
	mp["errors"] = ex.errors + werr
	return mp


func clean_check(label: String) -> void:
	var rep := Rewriter.check(fx)
	check(rep.missing.is_empty(), "%s: check finds no missing reference%s" % [label,
		"" if rep.missing.is_empty() else "\n" + Rewriter.format_missing(rep.missing)])


# ------------------------------------------------------------------ scenarios

func run() -> void:
	var links := Rewriter.scan_refs("docs/导览/page.md",
		"[报纸](./1924_第42号.html) <img src=\"../图库/assets/plate.jpg\"> `assets/local.jpg`", {"assets": true})
	check(links.size() == 3 and links[0].cands[0].path == "docs/导览/1924_第42号.html"
		and links[1].cands[0].path == "docs/图库/assets/plate.jpg"
		and links[2].cands[0].path == "docs/导览/assets/local.jpg"
		and links[2].cands[1].path == "assets/local.jpg", "Unicode links and sibling image directories resolve in full")
	fx = OS.get_user_data_dir().path_join("path_guard_test")
	unit_tests()
	build()
	clean_check("baseline fixture")
	scenario_a()
	scenario_b()
	scenario_c()
	scenario_d()
	scenario_d_rename()
	scenario_d2()
	scenario_e()
	scenario_e2()
	scenario_f()
	scenario_f2()
	scenario_nodepath_untouched()
	scenario_moved_markdown()
	scenario_prefix_risk()
	scenario_conflicts()
	scenario_swap()
	scenario_check()
	scenario_plugin()
	scenario_git()
	scenario_cli()
	_rmrf(fx)
	print("PATH_GUARD_SUMMARY passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


func unit_tests() -> void:
	check(Rewriter.normalize("res://a/b/") == "a/b" and Rewriter.normalize("./a\\b") == "a/b" and Rewriter.normalize("a/../../b") == Rewriter.INVALID,
		"normalize folds scheme, slashes and dot segments")
	check(Rewriter.relative("gameplay/crossing", "gameplay/route/RouteChart.gd") == "../route/RouteChart.gd"
		and Rewriter.relative("docs/production", "app/Run.tscn") == "../../app/Run.tscn",
		"relative() computes ../ paths")
	var refs := Rewriter.scan_refs("x/A.gd", "const A := preload(\"res://x/Hairspring.gd\")\nconst B := preload(\"res://x/Hairspring.gdshader\")\n")
	var raws := refs.map(func(r): return r.raw)
	var gallery := "res://levels/test_综合_展厅/test_综合_展厅.tscn"
	var unicode_refs := Rewriter.scan_refs("x/A.gd", "const SCENE := \"%s\"" % gallery)
	check(unicode_refs.size() == 1 and unicode_refs[0].raw == gallery, "quoted Unicode resource paths stay intact")
	check(raws == ["res://x/Hairspring.gd", "res://x/Hairspring.gdshader"], "tokens stop at path boundaries (%s)" % str(raws))
	var map := Rewriter.make_map({"x/Hairspring.gd": "y/Hairspring.gd"}, [])
	var out := Rewriter.rewrite_text("", map, "x/A.gd", "x/A.gd", "a(\"res://x/Hairspring.gd\")\nb(\"res://x/Hairspring.gdshader\")\nc(\"res://x/Hairspring.gd.uid\")\n")
	check(out.text == "a(\"res://y/Hairspring.gd\")\nb(\"res://x/Hairspring.gdshader\")\nc(\"res://x/Hairspring.gd.uid\")\n",
		"moving Hairspring.gd leaves Hairspring.gdshader alone")
	var crlf := Rewriter.rewrite_text("", map, "n.md", "n.md", "see `x/Hairspring.gd`.\r\nend\r\n")
	check(crlf.text == "see `y/Hairspring.gd`.\r\nend\r\n", "CRLF and sentence punctuation survive a rewrite")


func scenario_a() -> void:
	build()
	var r := move([["lib/ui/Lang.gd", "lib/i18n/"]])
	check(r.executed and exists("lib/i18n/Lang.gd") and exists("lib/i18n/Lang.gd.uid") and not exists("lib/ui/Lang.gd.uid"),
		"(a) script + .uid moved into lib/i18n/")
	var hud := read("lib/ui/Hud.gd")
	check(hud.contains("preload(\"res://lib/i18n/Lang.gd\")") and hud.contains("preload(\"res://lib/ui/Lang.gdshader\")")
		and hud.contains("preload(\"res://lib/ui/Langs.gd\")"), "(a) res:// preload rewritten; Lang.gdshader / Langs.gd untouched")
	check(hud.contains("preload(\"../i18n/Lang.gd\")") and hud.contains("preload(\"Lang.gdshader\")"),
		"(a) relative preload recomputed, sibling shader kept")
	check(read("lib/ui/Langs.gd").contains("res://lib/i18n/Lang.gd"), "(a) prefix-sibling file's reference rewritten")
	check(read("shell/Main.tscn").contains("path=\"res://lib/i18n/Lang.gd\""), "(a) .tscn ext_resource path rewritten")
	check(read("docs/guide/README.md").contains("`res://lib/i18n/Lang.gd`"), "(a) backticked res:// in docs rewritten")
	clean_check("(a)")


func scenario_b() -> void:
	build()
	var r := move([["svc/live/Bridge.gd", "svc/live/runtime/"]])
	check(r.executed and read("project.godot").contains("Bridge=\"*res://svc/live/runtime/Bridge.gd\""), "(b) autoload in project.godot rewritten")
	check(read("svc/live/bridge.py").contains("*res://svc/live/runtime/Bridge.gd"), "(b) Python string with the autoload line rewritten")
	clean_check("(b)")


func scenario_c() -> void:
	build()
	var r := move([["shell/Main.tscn", "shell/scenes/Main.tscn"]])
	check(r.executed and read("project.godot").contains("run/main_scene=\"res://shell/scenes/Main.tscn\""), "(c) run/main_scene rewritten")
	var doc := read("docs/guide/README.md")
	check(doc.contains("[Main.tscn](../../shell/scenes/Main.tscn)") and doc.contains("`shell/scenes/Main.tscn`"),
		"(c) Markdown link and fx-relative backtick path rewritten")
	check(read("README.md").contains("**shell/scenes/Main.tscn**"), "(c) bold prose path rewritten")
	check(read("docs/guide/index.html").contains("<a href=\"../../shell/scenes/Main.tscn\">") and read("docs/guide/index.html").contains("<code>shell/scenes/Main.tscn</code>"),
		"(c) HTML href and <code> path rewritten")
	clean_check("(c)")


func scenario_d() -> void:
	build()
	var before_import := read("art/kit/seat_dungeon_texture.png.import")
	var r := move([["art/kit/seat.glb", "art/seating/seat.glb"]])
	check(r.executed and exists("art/seating/seat.glb") and exists("art/seating/seat.glb.import")
		and exists("art/seating/seat_dungeon_texture.png") and exists("art/seating/seat_dungeon_texture.png.import"),
		"(d) glb moves with its extracted texture and both .import files")
	check(exists("art/kit/seat_detail.png") and not exists("art/kit/seat_dungeon_texture.png"),
		"(d) look-alike texture that is not an extraction product stays")
	var after_import := read("art/seating/seat_dungeon_texture.png.import")
	check(after_import == before_import.replace("res://art/kit/seat_dungeon_texture.png", "res://art/seating/seat_dungeon_texture.png"),
		"(d) extracted texture import settings unchanged (only source_file follows)")
	check(read("art/seating/seat.glb.import").contains("source_file=\"res://art/seating/seat.glb\""), "(d) model .import source_file rewritten")
	check(read("catalog.json").contains("\"res://art/seating/seat.glb\"") and read("catalog.json").contains("res://art/kit/seat_detail.png"),
		"(d) JSON catalog rewritten")
	clean_check("(d)")


func scenario_d_rename() -> void:
	build()
	var r := move([["art/kit/seat.glb", "art/seating/chair.glb"]])
	check(r.executed and exists("art/seating/chair_dungeon_texture.png") and exists("art/seating/chair_dungeon_texture.png.import"),
		"(d') renamed model renames its extraction product so re-import reuses it")
	clean_check("(d')")


func scenario_d2() -> void:
	build()
	var r := move([["props/orrery/Ink.png", "props/orrery/textures/"]])
	check(r.executed and exists("props/orrery/textures/Ink.png.import")
		and read("props/orrery/textures/Ink.png.import").contains("source_file=\"res://props/orrery/textures/Ink.png\""),
		"(d2) texture + .import moved, source_file rewritten")
	check(read("props/orrery/Orrery.gd").contains("\"res://props/orrery/textures/Ink.png\"")
		and read("docs/guide/README.md").contains("![ink](../../props/orrery/textures/Ink.png)"), "(d2) code string and Markdown image link rewritten")
	clean_check("(d2)")


func scenario_e() -> void:
	build()
	var r := move([["props/lamp", "props/lighting/lamp"]])
	check(r.executed and exists("props/lighting/lamp/Lamp.tscn") and not DirAccess.dir_exists_absolute(fx.path_join("props/lamp")),
		"(e) directory moved, emptied folder removed")
	check(read("props/lighting/lamp/Lamp.tscn").contains("path=\"res://props/lighting/lamp/Lamp.gd\"")
		and read("levels/Room.tscn").contains("path=\"res://props/lighting/lamp/Lamp.tscn\""), "(e) scene chain rewritten")
	clean_check("(e)")


func scenario_e2() -> void:
	build()
	var r := move([["props/orrery", "props/clockwork/orrery"]])
	var orr := read("props/clockwork/orrery/Orrery.gd")
	check(r.executed and orr.contains("const ASSETS := \"res://props/clockwork/orrery/meshes/\""), "(e2) directory prefix constant rewritten")
	check(orr.contains("preload(\"res://props/clockwork/orrery/Spring.gd\")") and orr.contains("preload(\"Spring.gdshader\")"),
		"(e2) absolute preload rewritten, relative sibling preload kept")
	check(read("props/clockwork/orrery/Spring.gd").contains("res://props/clockwork/orrery/Spring.gdshader"), "(e2) moved file's own references rewritten")
	var well := read("props/hall/Well.gd")
	check(well.contains("res://props/clockwork/orrery/Orrery.gd") and well.contains("res://props/orrery_glass/Glass.gd"),
		"(e2) outside reference rewritten; look-alike folder orrery_glass untouched")
	var doc := read("docs/guide/README.md")
	check(doc.contains("`props/clockwork/orrery/`") and doc.contains("props/clockwork/orrery/Spring.gd.") and doc.contains("props/orrery_glass/Glass.gd")
		and read("docs/guide/index.html").contains("<code>props/clockwork/orrery/</code>"),
		"(e2) docs: folder and file prose paths rewritten, look-alike kept")
	check(read("props/clockwork/orrery/meshes/Case.glb.import").contains("res://props/clockwork/orrery/meshes/Case.glb"), "(e2) nested .import rewritten")
	check(r.warnings.is_empty(), "(e2) whole-folder move raises no prefix warning (%s)" % str(r.warnings))
	clean_check("(e2)")


func scenario_f() -> void:
	build()
	var r := move([["scripts/probe_level.py", "scripts/level/"]])
	var py := read("scripts/level/probe_level.py")
	check(r.executed and py.contains("parents[2]") and py.contains("python scripts/level/probe_level.py"), "(f) Python parents[N] deepened and usage rewritten")
	var runner := read("scripts/run_all.py")
	check(runner.contains("'scripts/level/probe_level.py'") and runner.contains("$ROOT/scripts/level/probe_level.py"),
		"(f) Python path string and $ROOT suffix rewritten")
	check(read("docs/guide/README.md").contains("python scripts/level/probe_level.py") and read("scripts/level_dump.gd").contains("`scripts/level/probe_level.py`"),
		"(f) docs and comments rewritten")
	clean_check("(f)")


func scenario_f2() -> void:
	build()
	var r := move([["play/crossing/Chart.gd", "play/route/"]])
	check(r.executed and read("play/crossing/Watch.gd").contains("preload(\"../route/Chart.gd\")"), "(f2) relative preload recomputed")
	check(read("docs/guide/README.md").contains("[chart](../../play/route/Chart.gd)"), "(f2) Markdown link rewritten")
	check(read("scripts/run_all.py").contains("'play/route/Chart'"), "(f2) extension-less stem rewritten")
	clean_check("(f2)")


## Regression: moving a script one level deeper must not touch NodePath strings like "../Lamp"
## (they looked like dangling relative files and were rewritten to "../../Lamp").
func scenario_nodepath_untouched() -> void:
	build()
	var src := "extends Node\nfunc go() -> void:\n\tvar a := NodePath(\"../Lamp\")\n\tvar b := get_node(\"../Portcullis\")\n"
	var p := fx.path_join("play/editor_case.gd")
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(src)
	f.close()
	var r := move([["play/editor_case.gd", "play/deeper/"]])
	var text := read("play/deeper/editor_case.gd")
	check(r.executed and text.contains("NodePath(\"../Lamp\")") and text.contains("get_node(\"../Portcullis\")"),
		"(nodepath) node paths in a moved script stay as written")


func scenario_moved_markdown() -> void:
	build()
	var r := move([["docs/guide/README.md", "docs/README.md"]])
	var doc := read("docs/README.md")
	check(r.executed and doc.contains("[Main.tscn](../shell/Main.tscn)") and doc.contains("[other](guide/other.md)")
		and doc.contains("![ink](../props/orrery/Ink.png)"), "moved Markdown file's own relative links recomputed")
	check(read("README.md").contains("[guide](docs/README.md)") and read("docs/guide/other.md").contains("[guide](../README.md)"),
		"links into the moved Markdown file rewritten")
	clean_check("moved Markdown")


func scenario_prefix_risk() -> void:
	build()
	var mp := Planner.expand(fx, [["props/orrery/meshes/Case.glb", "props/models/Case.glb"]])
	var warns := Planner.analyze(fx, mp.map)
	check(warns.size() == 1 and warns[0].contains("Orrery.gd") and warns[0].contains("res://props/orrery/meshes/"),
		"moving one file out of a concatenated prefix folder warns (%s)" % str(warns))
	var mp2 := Planner.expand(fx, [["scripts/probe_level.py", "elsewhere/deep/x/probe_level.py"]])
	var plan := Rewriter.plan(fx, mp2.map)
	var py := ""
	for e in plan.edits:
		if e.new_file == "elsewhere/deep/x/probe_level.py":
			py = e.new_text
	check(py.contains("parents[3]"), "parents[N] follows any new depth")


func scenario_conflicts() -> void:
	build()
	var e1 := Planner.expand(fx, [["lib/ui/Lang.gd", "lib/ui/Hud.gd"]])
	check(not e1.ok and str(e1.errors).contains("already exists"), "destination collision refused")
	var e2 := Planner.expand(fx, [["props", "props/inner"]])
	check(not e2.ok and str(e2.errors).contains("into itself"), "moving a folder into itself refused")
	var e3 := Planner.expand(fx, [["lib/ui/Lang.gd", "x/A.gd"], ["lib/ui/Langs.gd", "x/A.gd"]])
	check(not e3.ok and str(e3.errors).contains("both"), "two sources onto one destination refused")
	var e4 := Planner.expand(fx, [["nope/Missing.gd", "x/"]])
	check(not e4.ok and str(e4.errors).contains("does not exist"), "missing source refused")
	var e5 := Planner.expand(fx, [[".godot/x", "y/"]])
	check(not e5.ok, "excluded folders refused")
	check(not Planner.expand(fx, [["lib/ui/Lang.gd.uid", "Other.gd.uid"]]).ok, "detached UID refused")
	check(not Planner.expand(fx, [["art/kit/seat.glb", "Seat.glb"],
		["art/kit/seat.glb.import", "Other.glb.import"]]).ok, "mismatched import destination refused")
	Rewriter.write_text(fx.path_join("Old.gd.uid"), "uid://old\n")
	check(not Planner.expand(fx, [["play/crossing/Chart.gd", "Old.gd"]]).ok, "stale destination UID refused")
	check(exists("lib/ui/Lang.gd") and exists("lib/ui/Hud.gd"), "refused moves change nothing")


func scenario_swap() -> void:
	build()
	var r := move([["lib/ui/Lang.gd", "lib/ui/Langs.gd"], ["lib/ui/Langs.gd", "lib/ui/Lang.gd"]])
	check(r.executed and read("lib/ui/Lang.gd").contains("preload(") and not read("lib/ui/Langs.gd").contains("preload("),
		"swap of two files goes through a temporary name")
	var hud := read("lib/ui/Hud.gd")
	check(hud.contains("const L := preload(\"res://lib/ui/Langs.gd\")") and hud.contains("const LS := preload(\"res://lib/ui/Lang.gd\")"),
		"references follow both halves of a swap")


func scenario_check() -> void:
	build()
	DirAccess.remove_absolute(fx.path_join("props/orrery/Spring.gdshader"))
	var t := read("scripts/run_all.py")
	Rewriter.write_text(fx.path_join("scripts/run_all.py"), t + "BROKEN = 'play/crossing/Gone.gd'\nOK = 'play/crossing/Gone.gd'  # path-guard: ignore\n")
	DirAccess.make_dir_recursive_absolute(fx.path_join("scripts/deep"))
	Rewriter.write_text(fx.path_join("scripts/deep/x.py"), "from pathlib import Path\nROOT = Path(__file__).resolve().parents[0]\n")
	var rep := Rewriter.check(fx)
	var text := Rewriter.format_missing(rep.missing)
	check(text.contains("props/orrery/Spring.gd:2") and text.contains("props/orrery/Orrery.gd:4"), "check reports deleted file at each file:line")
	check(text.contains("scripts/run_all.py:6") and not text.contains("scripts/run_all.py:7"), "check reports prose path; ignore marker honoured")
	check(text.contains("scripts/deep/x.py:2") and text.contains("expected parents[2]"), "check reports wrong Python repo-root depth")
	var allowed := Rewriter.check(fx, PackedStringArray(["props/orrery/Spring.gdshader", "play/crossing/Gone.gd"]))
	check(allowed.missing.size() == 1 and allowed.allowed.size() == rep.missing.size() - 1, "known-missing targets are allowed, others still fail")


func scenario_plugin() -> void:
	build()
	# What the FileSystem dock does: move the file, its .import and .uid; then emit signals.
	for pair in [["art/kit/seat.glb", "art/seating/seat.glb"], ["art/kit/seat.glb.import", "art/seating/seat.glb.import"],
			["lib/ui/Lang.gd", "lib/text/Lang.gd"], ["lib/ui/Lang.gd.uid", "lib/text/Lang.gd.uid"]]:
		DirAccess.make_dir_recursive_absolute(fx.path_join(pair[1]).get_base_dir())
		DirAccess.rename_absolute(fx.path_join(pair[0]), fx.path_join(pair[1]))
	DirAccess.make_dir_recursive_absolute(fx.path_join("props/clockwork"))
	DirAccess.rename_absolute(fx.path_join("props/orrery"), fx.path_join("props/clockwork/orrery"))
	var rep := Plugin.handle_moves(fx, [["res://art/kit/seat.glb", "res://art/seating/seat.glb", false],
		["res://lib/ui/Lang.gd", "res://lib/text/Lang.gd", false], ["res://props/orrery/", "res://props/clockwork/orrery/", true]])
	check(exists("art/seating/seat_dungeon_texture.png") and exists("art/seating/seat_dungeon_texture.png.import"),
		"plugin: extracted texture left behind by the dock follows the model")
	check(read("lib/ui/Hud.gd").contains("res://lib/text/Lang.gd") and read("lib/ui/Hud.gd").contains("preload(\"../text/Lang.gd\")")
		and read("catalog.json").contains("res://art/seating/seat.glb"), "plugin: references rewritten after the dock moved the files")
	check(read("props/clockwork/orrery/Orrery.gd").contains("\"res://props/clockwork/orrery/meshes/\"")
		and read("props/hall/Well.gd").contains("res://props/clockwork/orrery/Orrery.gd"), "plugin: folder move rewrites prefixes and users")
	check(int(rep.files) > 0 and rep.products == 1, "plugin reports rewritten files and moved texture")
	var again := Plugin.handle_moves(fx, [["res://lib/ui/Lang.gd", "res://lib/text/Lang.gd", false]])
	check(again.files == 0 and again.products == 0, "already repaired references need no further scan")
	clean_check("plugin")


func scenario_git() -> void:
	build()
	var out: Array = []
	if OS.execute("git", ["-C", fx, "init", "-q"], out, true) != 0:
		print("SKIP git mv scenario (git unavailable)")
		return
	OS.execute("git", ["-C", fx, "add", "-A"], out, true)
	OS.execute("git", ["-C", fx, "-c", "user.name=t", "-c", "user.email=t@t", "commit", "-qm", "fixture"], out, true)
	Rewriter.write_text(fx.path_join("lib/ui/Untracked.gd"), "extends Node\nconst L := preload(\"Lang.gd\")\n")
	var r := move([["lib/ui", "lib/text"]], true)
	var status: Array = []
	OS.execute("git", ["-C", fx, "status", "--porcelain"], status, true)
	var s := str(status[0]) if not status.is_empty() else ""
	check(r.executed and s.contains("R  lib/ui/Lang.gd -> lib/text/Lang.gd") and s.contains("RM lib/ui/Hud.gd -> lib/text/Hud.gd"),
		"git mv records renames in the index (rewritten files as rename + edit) (%s)" % s.replace("\n", "; "))
	check(exists("lib/text/Untracked.gd") and s.contains("?? lib/text/"), "untracked file moved with a plain rename")
	clean_check("git")


func scenario_cli() -> void:
	build()
	var map_file := fx.path_join("moves.json")
	Rewriter.write_text(map_file, JSON.stringify([{"from": "play/crossing/Chart.gd", "to": "play/route/"}, ["props/lamp", "props/lighting/lamp"]]))
	var exe := OS.get_executable_path()
	var console := exe.get_basename() + "_console.exe"
	if FileAccess.file_exists(console):
		exe = console
	var out: Array = []
	var code := OS.execute(exe, ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://addons/path_guard/move.gd",
		"--", "--root", fx, "--map", map_file, "--preview"], out, true)
	var text := "".join(out)
	check(code == 0 and text.contains("PATH_GUARD_MOVE PREVIEW") and text.contains("+ var map := preload(\"../route/Chart.gd\").new()") and exists("play/crossing/Chart.gd"),
		"move.gd --preview prints the diff and changes nothing")
	out.clear()
	code = OS.execute(exe, ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://addons/path_guard/move.gd",
		"--", "--root", fx, "--map", map_file, "--no-git", "--no-import"], out, true)
	text = "".join(out)
	check(code == 0 and text.contains("PATH_GUARD_MOVE OK") and exists("play/route/Chart.gd") and exists("props/lighting/lamp/Lamp.tscn"),
		"move.gd --map applies both moves (exit %d)" % code)
	out.clear()
	code = OS.execute(exe, ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://addons/path_guard/check.gd",
		"--", "--root", fx], out, true)
	check(code == 0 and "".join(out).contains("PATH_GUARD_CHECK PASS"), "check.gd exits 0 on the moved fixture")
	DirAccess.remove_absolute(fx.path_join("props/lighting/lamp/Lamp.gd"))
	out.clear()
	code = OS.execute(exe, ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://addons/path_guard/check.gd",
		"--", "--root", fx], out, true)
	check(code == 1 and "".join(out).contains("props/lighting/lamp/Lamp.tscn:3"), "check.gd exits 1 and names file:line when a target is gone")
	out.clear()
	code = OS.execute(exe, ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://addons/path_guard/move.gd",
		"--", "--root", fx, "play/route/Chart.gd", "play/crossing/Watch.gd", "--no-git", "--no-import"], out, true)
	check(code == 2, "move.gd exits 2 on a conflict (exit %d)" % code)
