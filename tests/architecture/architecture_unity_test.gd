extends SceneTree
## Single-pipeline + decoupling gate.
##  1. Source audit: no formal-runtime file bypasses the shared runtime / render stage / item catalog.
##  2. Scene selectables (AcademyInteractable) reach the UI only through descriptors, and UI
##     activation reaches the scene only through signals — neither side references the other.
##  3. Items: catalog `interaction` blocks become selectables; optional missing items are filtered.
##  4. Tools: ArchBuilder (BuildingSimulator) and the Component Library item-property inspector
##     load the shared catalog, place items and edit interaction properties.
##
## & .runtime/godot/4.7.2/Godot_v4.7.2-stable_mono_win64_console.exe --headless --path . -s res://tests/architecture/architecture_unity_test.gd

const Audit := preload("res://framework/level/AcademyArchitectureAudit.gd")
const Runtime := preload("res://framework/level/AcademyLevelRuntime.gd")
const Pipeline := preload("res://framework/level/AcademyLevelPipeline.gd")
const Schema := preload("res://framework/interaction/AcademyInteractionSchema.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const Hotspot := preload("res://framework/interaction/AcademyHotspot.gd")
const Teammate := preload("res://framework/interaction/TeammateInteractable.gd")
const Factory := preload("res://world/building/recipes/Shared/ComponentFactory.gd")
const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")
class ManifestProbeLevel extends AcademyLevelBase:
	func define_level_manifest() -> Dictionary:
		return {
			"level_id": "manifest_probe_r01",
			"title": "R-01 Manifest Contract Probe",
			"allow_deep_lore": false,
			"capabilities": LevelPipeline.capabilities_expedition(),
			"objects": [
				{
					"id": "r01_supply_chest",
					"kind": "glb",
					"catalog_id": "manor_chest",
					"pos": Vector3(-2.3, 0.0, -6.2),
					"yaw": PI * 0.5,
					"scale": 0.8,
					"zone": "probe_west",
					"interaction": {
						"from_catalog": true,
						"action_id": "search_supply_chest",
						"dialogue_id": "dlg_chest_supplies",
					},
				},
			],
			"interactables": [
				{
					"id": "r01_logbook",
					"title": "北翼编号登记簿",
					"anchor_world": Vector3(2.3, 1.12, -4.8),
					"hotspots": [
						{
							"id": "r01_log_read",
							"part_name": "登记簿",
							"verb": "核对通道编号",
							"world_pos": Vector3(2.3, 1.12, -4.8),
							"action_id": "read_corridor_log",
							"dialogue_id": "dlg_log_read",
						},
					],
				},
				{
					"id": "r01_drifted_letter",
					"title": "窗台湿咸信件",
					"anchor_world": Vector3(2.4, 0.85, -8.6),
					"hotspots": [
						{
							"id": "r01_letter_inspect",
							"part_name": "陌生邮戳信件",
							"verb": "俯身观察",
							"world_pos": Vector3(2.4, 0.85, -8.6),
							"action_id": "inspect_drifted_letter",
							"dialogue_id": "dlg_letter_salt",
						},
						{
							"id": "r01_letter_sweep",
							"part_name": "工具拨离",
							"verb": "用铜尺拨离主通道",
							"world_pos": Vector3(2.1, 0.82, -8.9),
							"action_id": "sweep_drifted_letter",
							"unlock_when": "letter_inspected",
							"dialogue_id": "dlg_hale_h5_nod",
						},
					],
				},
			],
			"dialogues": [
				{"id": "dlg_chest_supplies", "speaker": "", "voice_profile": "resident", "text_zh": "箱里只有几截蜡烛头和一卷麻绳，封条完好。", "text_en": "Only a few candle stubs and a coil of rope inside."},
				{"id": "dlg_log_read", "speaker": "", "voice_profile": "resident", "text_zh": "登记簿记着通道顺序，墨迹干燥，没有撕页。", "text_en": "The log lists the corridor sequence, ink dry."},
				{"id": "dlg_letter_salt", "speaker": "", "voice_profile": "resident", "text_zh": "信封表面渗满湿咸盐渍，邮戳竟是昨天。", "text_en": "The envelope is damp with sea salt."},
				{"id": "dlg_hale_h5_nod", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "用桌面铜尺挑去一边更稳妥。", "text_en": "Nudge it aside with the brass rule."},
			],
		}

var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e

func run() -> void:
	# 1. Source audit
	var report := Audit.scan()
	print(Audit.format_report(report))
	check(report.ok and int(report.scanned) > 50, "No formal-runtime file bypasses the unified pipeline (%d files scanned)" % int(report.scanned))
	# Negative control: a level that builds its own HUD, syncs it and attaches a post pass is caught.
	DirAccess.make_dir_recursive_absolute("user://arch_audit_probe")
	var probe := FileAccess.open("user://arch_audit_probe/BypassLevel.gd", FileAccess.WRITE)
	probe.store_string("extends Node3D
func _ready():
	var hud := DualModeInteractionHud.new()
	hud.sync_groups(null, Rect2(), Vector2.ONE, Vector3.ZERO, [], false)
	add_child(preload(\"res://framework/rendering/post/InkPass.gd\").create())
	var e := Stage.environment()
")
	probe.close()
	var bypass := Audit.scan(["user://arch_audit_probe"])
	var hit_rules: Array = bypass.violations.map(func(v): return v.rule)
	check(not bypass.ok and "ui.hud_instance" in hit_rules and "ui.direct_sync" in hit_rules and "render.post_pass" in hit_rules and "render.stage_env" in hit_rules,
		"Audit catches a bypassing level (%s)" % str(hit_rules))
	for path in ["res://framework/interaction/AcademyInteractable.gd", "res://framework/interaction/AcademyHotspot.gd"]:
		var src := FileAccess.get_file_as_string(path)
		check(not src.contains("DualModeInteractionHud") and not src.contains("sync_groups") and not src.contains("Control"),
			"%s holds scene data only (no UI references)" % path.get_file())
	var hud_src := FileAccess.get_file_as_string("res://framework/ui/DualModeInteractionHud.gd")
	check(not hud_src.contains("AcademyInteractable") and not hud_src.contains("get_nodes_in_group"),
		"DualModeInteractionHud never reaches into scene nodes")
	await _check_layout_contract()

	# 2. Schema contract
	var bad := Schema.validate_groups([{"id": "", "anchor_world": 3, "hotspots": []}, {"id": "a", "anchor_world": Vector3.ZERO, "hotspots": [{"id": "h", "world_pos": Vector3.ZERO}]}])
	check(bad.size() >= 3, "Schema rejects empty ids, bad anchors and callback-less hotspots (%d errors)" % bad.size())
	var good := Schema.single("x", "X", Vector3.ZERO, "E · Open", func(): pass)
	check(Schema.validate_groups([good]).is_empty() and good.hotspots[0].verb == "Open", "Schema.single builds a valid group and strips key-cap prefixes")
	var caps := Pipeline.capabilities_for("hall", {"allow_jump": false})
	check(caps.level_kind == "hall" and not caps.allow_jump, "capabilities_for() derives explicit overrides from a standard profile")

	# 3. Decoupled scene selectable -> runtime -> presenter -> signal back
	var host := Node3D.new()
	host.name = "DecoupleHost"
	root.add_child(host)
	var cam := Camera3D.new()
	host.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.57, 2.0), Vector3(0, 0.9, 0), Vector3.UP)
	cam.current = true
	var crate := Node3D.new()
	crate.name = "Crate"
	host.add_child(crate)
	var it := Interactable.attach_to(crate, {"id": "crate", "title_en": "Crate", "title_zh": "木箱", "verb_en": "Open", "verb_zh": "打开",
		"action_id": "open_crate", "anchor_offset": [0, 0.9, 0],
		"hotspots": [{"id": "crate_lid", "part_en": "Lid", "verb_en": "Lift", "action_id": "lift_lid", "offset": [0, 0.9, 0]},
			{"id": "crate_seal", "part_en": "Seal", "verb_en": "Break", "action_id": "break_seal", "unlock_flag": "seal_known", "offset": [0.2, 0.9, 0]}]})
	var layer := CanvasLayer.new()
	host.add_child(layer)
	var rt := Runtime.install(host, layer, Pipeline.capabilities_campaign_room(), {"auto_refresh": false})
	check(Runtime.install(host, layer, Pipeline.capabilities_campaign_room()) == rt, "Runtime.install is idempotent per host")
	check(is_instance_valid(rt.dual_ui) and is_instance_valid(rt.dialogue) and not ("teammate_wheel" in rt), "Runtime owns HUD + dialogue (no separate teammate wheel)")
	rt.set_view_provider(func(): return {"camera": cam, "rect": Rect2(0, 0, 1280, 720), "vp_size": Vector2(1280, 720), "player_pos": cam.global_position, "can_show": true})
	var signals := []
	it.activated.connect(func(hid: String, act: String): signals.append("node:%s:%s" % [hid, act]))
	rt.interactions.action_requested.connect(func(act: String, ctx: Dictionary): signals.append("dir:%s:%s" % [act, ctx.hotspot_id]))
	await frames(2)
	rt.refresh_interactions()
	var groups := rt.interactions.last_groups()
	check(groups.size() == 1 and groups[0].hotspots.size() == 1, "Locked hotspot stays hidden until its flag is set (%s)" % str(groups.map(func(g): return g.hotspots.size())))
	rt.interactions.set_flag("seal_known")
	rt.refresh_interactions()
	groups = rt.interactions.last_groups()
	check(groups[0].hotspots.size() == 2, "Setting a flag unlocks the hotspot without touching the UI")
	var snap: Dictionary = rt.interaction_snapshot()
	check(snap.get("cplus_state", "") == "selected" and snap.get("cplus_focus_group", "") == "crate", "Presenter selects the scene interactable it only knows as a descriptor (%s)" % str(snap))
	var consumed := rt.handle_input(key(KEY_E))
	check(consumed and "node:crate_lid:lift_lid" in signals and "dir:lift_lid:crate_lid" in signals,
		"Pressing E reaches the scene via signals only (%s)" % str(signals))
	it.enabled = false
	rt.refresh_interactions()
	check(rt.interactions.last_groups().is_empty(), "Disabling the scene node removes its prompt")
	# Teammates are not a second UI: Q calls the nearest TeammateInteractable, whose orders are the
	# hotspots of one group in the same HUD.
	var mate_script := GDScript.new()
	mate_script.source_code = "extends Node3D
var got: Array = []
func teammate_orders() -> Array:
	return [{\"id\": \"stop\", \"verb_en\": \"Stop\", \"verb_zh\": \"停下\", \"part\": \"hand\"}, {\"id\": \"ask\", \"verb_en\": \"Ask\", \"verb_zh\": \"询问\", \"part\": \"head\"}]
func on_teammate_order(id: String, _ctx: Dictionary) -> void:
	got.append(id)
"
	mate_script.reload()
	var mate := Node3D.new()
	mate.name = "Mate"
	mate.set_script(mate_script)
	host.add_child(mate)
	mate.position = Vector3(4.0, 0.0, 6.0)  # behind the camera: only Q can select him
	var mate_it := Teammate.new()
	mate_it.interactable_id = "mate"
	mate.add_child(mate_it)
	rt.refresh_interactions()
	check(rt.interaction_snapshot().get("cplus_focus_group", "") != "mate" or rt.interaction_snapshot().get("cplus_state", "") != "selected", "An unaimed teammate is not selected")
	check(rt.handle_input(key(KEY_Q)) and mate_it.summoned(), "Q calls the nearest teammate through the runtime")
	var mate_snap: Dictionary = rt.interaction_snapshot()
	check(mate_snap.get("cplus_focus_group", "") == "mate" and mate_snap.get("cplus_state", "") == "selected", "Called teammate's order group is selected in the shared HUD (%s)" % str(mate_snap))
	check(rt.handle_input(key(KEY_E)) and mate.got == ["stop"], "E runs the teammate's selected order via the provider (%s)" % str(mate.got))
	host.queue_free()
	await frames(2)

	# 4. Items: catalog interaction + optional filtering
	var catalog := Factory.load_catalog()
	var ids := (catalog.get("items", []) as Array).map(func(e): return str(e.id))
	check(ids.size() >= 20 and not ("PhysicalButton" in ids), "Shared catalog loader drops optional items missing from this checkout (%d items)" % ids.size())
	var lamp_entry: Dictionary = {}
	for e in catalog.items:
		if e.id == "RecipeBankerLamp":
			lamp_entry = e
	var chest := Factory.create_entry(lamp_entry)
	var chest_it := chest.get_node_or_null("Interactable") if chest else null
	check(chest_it is Interactable and chest_it.action_id == "toggle_light", "Catalog item with an interaction block becomes a scene selectable")
	if chest: chest.free()
	check(FurnitureCatalog.default_interaction("manor_chest").get("action_id", "") == "search_container", "Furniture catalog exposes default item interactions")

	# 5. Level built on AcademyLevelBase: manifest interactables are scene nodes
	var lvl := ManifestProbeLevel.new()
	root.add_child(lvl)
	await frames(3)
	check(lvl.audit_report.ok, "R-01 manifest (incl. object interaction) passes the audit (%s)" % str(lvl.audit_report.errors))
	check(lvl.interactable_nodes.has("r01_logbook") and lvl.interactable_nodes.has("r01_supply_chest"), "Manifest interactables + catalog item spawn as AcademyInteractable nodes (%s)" % str(lvl.interactable_nodes.keys()))
	check(lvl.interactable_nodes.get("r01_supply_chest") is Interactable and lvl.interactable_nodes.r01_supply_chest.get_parent() == lvl.spawned_objects.get("r01_supply_chest"), "Item interaction lives on the item node")
	var before := lvl.runtime.interactions.collect().map(func(g): return g.hotspots.size())
	lvl.unlocked_flags["letter_inspected"] = true
	var after := lvl.runtime.interactions.collect().map(func(g): return g.hotspots.size())
	check(before != after, "Level flags unlock manifest hotspots through the director (%s -> %s)" % [str(before), str(after)])
	lvl.queue_free()
	await frames(2)

	# 6. Shared catalog integrity (used by native addons/archbuilder & AcademyFurnitureCatalog)
	check(not catalog.items.is_empty(), "Shared catalog contains active mainline recipes")

	print("ARCHITECTURE_UNITY_SUMMARY failed=%d" % failed)
	quit(0 if failed == 0 else 1)

## Directory contract (repo-root layout.toml): the repo passes, and a probe tree that breaks
## every layout.* rule is caught rule by rule.
func _check_layout_contract() -> void:
	var loaded := Audit.load_layout()
	check(loaded.errors.is_empty() and loaded.data.has("top_level") and loaded.data.has("dependencies"),
		"layout.toml parses (%s)" % str(loaded.errors))
	var layout_report := Audit.scan_layout()
	print(Audit.format_report(layout_report, "Layout contract (%s)" % layout_report.source))
	check(layout_report.ok and int(layout_report.scanned) > 500, "Repo satisfies the layout.toml directory contract (%d files)" % int(layout_report.scanned))
	var bad_toml := Audit.parse_toml("[ok]\nkey = \"open\nlist = [\"a\", b]\n[[array_tables]]\n")
	var missing := Audit.scan_layout({}, "user://layout_probe_missing")
	check(bad_toml.errors.size() == 3 and not missing.ok and missing.violations[0].rule == "layout.contract_file",
		"Malformed or missing layout.toml is reported (%s)" % str(bad_toml.errors))
	# Negative control: one probe file per rule.
	var probe_root := "user://layout_probe"
	var probe_files := {
		"stray.txt": "x", "stray_dir/x.txt": "x",
		"world/README.md": "x", "world/structure/README.md": "x",
		"world/structure/UpLevel.gd": "extends Node\nconst L := preload(\"res://levels/chapter1/chapter1_r01/Chapter1R01Level.gd\")\n",  # path-guard: ignore (probe paths)
		"world/structure/stray_test.gd": "extends SceneTree\n",  # path-guard: ignore (probe paths)
		"tools/README.md": "x", "tools/__pycache__/m.pyc": "x",  # path-guard: ignore (probe paths)
		"levels/README.md": "x",
	}
	for i in 26:
		probe_files["levels/README_less/f%02d.txt" % i] = "x"
	for rel in probe_files:
		DirAccess.make_dir_recursive_absolute(probe_root.path_join(str(rel).get_base_dir()))
		var f := FileAccess.open(probe_root.path_join(rel), FileAccess.WRITE)
		f.store_string(probe_files[rel])
		f.close()
	DirAccess.make_dir_recursive_absolute(probe_root.path_join("world/empty_dir/inner"))
	var listed := PackedStringArray(probe_files.keys())
	var neg := Audit.scan_layout(loaded.data, probe_root, listed)
	var hits := {}
	for v in neg.violations:
		hits["%s %s" % [v.rule, v.file]] = true
	var expected := [
		"layout.top_level_allowed stray.txt", "layout.top_level_allowed stray_dir/",
		"layout.dependency world/structure/UpLevel.gd", "layout.max_files_per_dir levels/README_less/",  # path-guard: ignore (probe paths)
		"layout.forbidden tools/__pycache__/m.pyc", "layout.test_location world/structure/stray_test.gd",  # path-guard: ignore (probe paths)
		"layout.no_empty_dirs world/empty_dir/", "layout.readme_present levels/README_less/",  # path-guard: ignore (probe paths)
	]
	var caught := expected.filter(func(e): return hits.has(e))
	check(caught.size() == expected.size(), "Layout audit catches every layout.* violation in a probe tree (%d/%d: %s)" % [caught.size(), expected.size(), str(hits.keys())])
