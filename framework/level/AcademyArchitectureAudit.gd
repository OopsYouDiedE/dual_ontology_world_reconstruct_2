extends RefCounted
class_name AcademyArchitectureAudit
## Source-level guard that keeps every level, item, UI and post-render on ONE pipeline.
##
## Each rule names a construct that only the shared pipeline may use, and the files that
## implement that pipeline. Any other formal-runtime file using it is a bypass and fails
## `tests/architecture/architecture_unity_test.gd` (and `tools/inspect/inspect_level.py`).
##
##   level logic ─▶ AcademyLevelRuntime.install()            (UI stack, input routing)
##                   └▶ AcademyInteractionDirector ─▶ DualModeInteractionHud (presenter)
##   scene items ─▶ AcademyInteractable / AcademyInteractionSchema descriptors
##   rendering   ─▶ AcademyLevelPipeline.bootstrap_viewport ─▶ AcademyStage (env/ink/essence)
##   items       ─▶ AcademyFurnitureCatalog / ComponentFactory (catalog.json)

const FORMAL_DIRS := [
	"res://app",
	"res://framework",
	"res://world",
	"res://gameplay",
	"res://levels",
]

## Editor/CLI tooling that is audited alongside the runtime (layout rules only apply by prefix).
const TOOLING_DIRS := [
	"res://addons/path_guard",
]
const SCAN_DIRS := [
	"res://app",
	"res://framework",
	"res://world",
	"res://gameplay",
	"res://levels",
	"res://addons/path_guard",
]

const SELF_PATH := "res://framework/level/AcademyArchitectureAudit.gd"
const PIPELINE := "res://framework/level/AcademyLevelPipeline.gd"
const RUNTIME := "res://framework/level/AcademyLevelRuntime.gd"
const DIRECTOR := "res://framework/interaction/AcademyInteractionDirector.gd"
const STAGE := "res://framework/rendering/AcademyStage.gd"
const HUD := "res://framework/ui/DualModeInteractionHud.gd"
const PRESENTER := "res://framework/ui/UnifiedDialoguePresenter.gd"
const TEAMMATE := "res://framework/interaction/TeammateInteractable.gd"

## id, regex, allowed files, why
const RULES := [
	{"id": "ui.hud_instance", "pattern": "(DualModeInteractionHud|DualHud|DualInteractionHud)\\.new\\(",
		"allow": [PIPELINE], "why": "Interaction UI is created only by AcademyLevelRuntime.install()."},
	{"id": "ui.dialogue_instance", "pattern": "(UnifiedDialoguePresenter|DialoguePresenter)\\.new\\(",
		"allow": [PIPELINE, "res://framework/level/StoryDirector.gd"], "why": "Captions/voice come from the runtime (cutscenes reuse the same presenter)."},
	{"id": "ui.teammate_wheel_removed", "pattern": "(UnifiedTeammateWheel|AcademyCommandWheel|CommandWheel)",
		"allow": [], "why": "Teammates use the object interaction HUD: a TeammateInteractable group whose hotspots are his orders (Q only calls him up)."},
	{"id": "ui.raw_components", "pattern": "preload\\(\"res://framework/ui/AcademyCaptions\\.gd\"\\)",
		"allow": [PRESENTER], "why": "The raw caption bar is wrapped by the unified presenter."},
	{"id": "ui.direct_sync", "pattern": "\\.sync_groups\\(",
		"allow": [DIRECTOR], "why": "Levels publish interaction descriptors; only the director talks to the presenter."},
	{"id": "ui.stack_bootstrap", "pattern": "bootstrap_ui_stack\\(",
		"allow": [RUNTIME, PIPELINE], "why": "Install AcademyLevelRuntime instead of assembling the UI stack."},
	{"id": "render.stage_env", "pattern": "(Stage|AcademyStage)\\.(environment|ink|apply_to_viewport|create_compatibility_fill_light)\\(",
		"allow": [PIPELINE, STAGE], "why": "Render stage + post passes come from AcademyLevelPipeline.bootstrap_viewport()."},
	{"id": "render.post_pass", "pattern": "(EssenceShiftPass|InkPass)(\\.gd\"\\))?\\.create\\(|post/(EssenceShiftPass|InkPass)\\.gd",
		"allow": [STAGE], "why": "Post-render passes are attached only by AcademyStage."},
	{"id": "render.blue_prince_lab", "pattern": "res://scenes/blue_prince_lab/",
		"allow": [], "why": "Formal runtime must not depend on the experimental blue_prince_lab."},
	{"id": "render.shared_to_expedition", "pattern": "res://levels/expedition_01/",
		"allow_prefix_block": ["res://framework", "res://world"], "why": "Shared framework / world components must not depend on a specific level."},
	{"id": "items.catalog_json", "pattern": "building/catalog\\.json",
		"allow": ["res://world/building/recipes/Shared/ComponentFactory.gd"], "why": "Load items via ComponentFactory.load_catalog() / AcademyFurnitureCatalog."},
	# Placement layers (docs/production/project-structure.html): framework < world < gameplay/levels < app.
	{"id": "layout.framework_upward", "pattern": "res://(app|gameplay|levels|world/(?!furniture/))",
		"allow_prefix_block": ["res://framework"], "why": "framework/ is the bottom layer: only assets/ and the world/furniture/ catalog entry."},
	{"id": "layout.world_upward", "pattern": "res://(app|gameplay|levels)/",
		"allow_prefix_block": ["res://world"], "allow": [
			"res://world/structure/StageSocket3D.gd",
			"res://world/building/gallery/GallerySample3D.gd",
			"res://world/building/gallery/GalleryTeammate.gd",
		], "why": "world/ components are reusable: no app/gameplay/levels references (listed exceptions only)."},
	{"id": "layout.runtime_to_tooling", "pattern": "res://(tests|tools|mcp)/",
		"allow_prefix_block": FORMAL_DIRS, "why": "Runtime code never depends on tests/, tools/ or mcp/."},
	# Registered exception: addons/path_guard is not runtime code, it is the move/check tool the
	# whole repo relies on (enabled in project.godot). tests/ may load it, never the reverse.
	{"id": "layout.tooling_addon_to_tests", "pattern": "res://(tests|tools)/",
		"allow_prefix_block": TOOLING_DIRS, "why": "addons/path_guard must stay self-contained: it may not load tests/ or tools/."},
]

## Returns {ok, violations: [{rule, file, line, text, why}], scanned}
static func scan(dirs: Array = SCAN_DIRS) -> Dictionary:
	var files: PackedStringArray = []
	for d in dirs:
		_collect(str(d), files)
	var compiled := []
	for rule in RULES:
		var re := RegEx.new()
		re.compile(str(rule.pattern))
		compiled.append(re)
	var violations: Array[Dictionary] = []
	for path in files:
		if path == SELF_PATH:
			continue
		var text := FileAccess.get_file_as_string(path)
		var lines := text.split("\n")
		for ri in RULES.size():
			var rule: Dictionary = RULES[ri]
			if _allowed(rule, path):
				continue
			var re: RegEx = compiled[ri]
			for li in lines.size():
				var line := lines[li]
				var code := line.split("#", true, 1)[0] if not line.strip_edges().begins_with("##") else ""
				if code.strip_edges().is_empty():
					continue
				if re.search(code) != null:
					violations.append({"rule": rule.id, "file": path, "line": li + 1, "text": line.strip_edges(), "why": rule.why})
	return {"ok": violations.is_empty(), "violations": violations, "scanned": files.size()}

static func format_report(report: Dictionary) -> String:
	var out: PackedStringArray = ["Architecture audit: %s (%d files)" % ["PASS" if report.ok else "FAIL", int(report.scanned)]]
	for v in report.violations:
		out.append("  [%s] %s:%d  %s\n      -> %s" % [v.rule, v.file, v.line, v.text, v.why])
	return "\n".join(out)

static func _allowed(rule: Dictionary, path: String) -> bool:
	if rule.has("allow_prefix_block"):
		if path in (rule.get("allow", []) as Array):
			return true
		for prefix in rule.allow_prefix_block:
			if path.begins_with(str(prefix)):
				return false
		return true
	return path in (rule.get("allow", []) as Array)

static func _collect(dir_path: String, out: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		var full := dir_path.path_join(entry)
		if dir.current_is_dir():
			if not entry.begins_with("."):
				_collect(full, out)
		elif entry.get_extension() in ["gd", "tscn"]:
			out.append(full)
		entry = dir.get_next()
	dir.list_dir_end()
