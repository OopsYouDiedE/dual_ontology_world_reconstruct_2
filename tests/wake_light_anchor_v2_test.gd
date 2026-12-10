extends SceneTree
## Headless V2 full acceptance test for Level 1 (`test_wake_light_anchor.tscn`).
## Run via:
##   /home/spark/tools/godot4 --headless --script tests/wake_light_anchor_v2_test.gd

const SCENE_PATH := "res://levels/sandbox/test_wake_light_anchor/test_wake_light_anchor.tscn"
const PRESENTER_SCRIPT_PATH := "res://framework/ui/UnifiedDialoguePresenter.gd"
const PLAYER_SCRIPT_PATH := "res://gameplay/player/ShoulderPlayer3D.gd"

const REQUIRED_NODES: Array[String] = [
	"UncertainAbyssBridge",
	"WorkLightAnchor",
	"WorkLightSpot",
	"AbyssDeepShaftLight",
	"VentDroppedGrille",
	"EnvVol_Vent",
	"ExitRevealAlcove",
	"HubBlueprintProp",
]

const REQUIRED_CONTROLLERS: Array[String] = [
	"WakeNarratorController",
	"WakeJuiceAudioController",
]

const REQUIRED_AUDIO_BUSES: Array[String] = [
	"L1Voice",
	"L1Music",
	"L1Ambience",
	"L1Sfx",
]

const VO_MANIFEST_CANDIDATES: Array[String] = [
	"res://levels/sandbox/test_wake_light_anchor/audio/vo/vo_manifest.json",
	"res://levels/sandbox/test_wake_light_anchor/audio/vo_manifest.json",
	"res://levels/sandbox/test_wake_light_anchor/vo_manifest.json",
]

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("PASS  %s%s" % [label, (" (%s)" % detail) if detail != "" else ""])
	else:
		_failed += 1
		print("FAIL  %s%s" % [label, (" (%s)" % detail) if detail != "" else ""])


func _find_controller(root_node: Node, target_name: String) -> Node:
	if root_node == null:
		return null
	var by_name := root_node.find_child(target_name, true, false)
	if by_name != null:
		return by_name
	return _find_controller_recursive(root_node, target_name)


func _find_controller_recursive(node: Node, target_name: String) -> Node:
	var scr: Script = node.get_script() as Script
	if scr != null:
		if scr.resource_path.ends_with("/" + target_name + ".gd") or scr.resource_path.ends_with(target_name + ".gd"):
			return node
		if scr.has_method("get_global_name") and str(scr.call("get_global_name")) == target_name:
			return node
	for child in node.get_children():
		var found := _find_controller_recursive(child, target_name)
		if found != null:
			return found
	return null


func _script_has_method(script_res: Script, method_name: String) -> bool:
	if script_res == null:
		return false
	for m in script_res.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false


func _script_has_signal(script_res: Script, signal_name: String) -> bool:
	if script_res == null:
		return false
	for sig in script_res.get_script_signal_list():
		if str(sig.get("name", "")) == signal_name:
			return true
	return false


func _locate_vo_manifest() -> String:
	for candidate in VO_MANIFEST_CANDIDATES:
		if FileAccess.file_exists(candidate):
			return candidate
	return _scan_for_file("res://levels/sandbox/test_wake_light_anchor", "vo_manifest.json")


func _scan_for_file(dir_path: String, target_filename: String) -> String:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return ""
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full_path := dir_path.path_join(entry)
			if dir.current_is_dir():
				var nested := _scan_for_file(full_path, target_filename)
				if nested != "":
					dir.list_dir_end()
					return nested
			elif entry == target_filename:
				dir.list_dir_end()
				return full_path
		entry = dir.get_next()
	dir.list_dir_end()
	return ""


func _count_vo_lines(parsed: Variant) -> int:
	if parsed is Array:
		return (parsed as Array).size()
	if parsed is Dictionary:
		var d := parsed as Dictionary
		for key in ["lines", "entries", "cues", "clips", "voices", "items"]:
			if d.has(key) and d[key] is Array:
				return (d[key] as Array).size()
		return d.size()
	return -1


func _run() -> void:
	print("=== Wake Light Anchor V2 Headless Acceptance Test ===")

	# 1. Load & instantiate test_wake_light_anchor.tscn cleanly
	var packed := load(SCENE_PATH) as PackedScene
	_check(packed != null, "scene_loaded", SCENE_PATH)
	var scene: Node = null
	if packed != null:
		scene = packed.instantiate()
	_check(scene != null, "scene_instantiated")

	if scene != null:
		root.add_child(scene)
		current_scene = scene
		# Allow _on_level_ready() and _setup.call_deferred() to finish
		await process_frame
		await physics_frame
		await create_timer(0.30).timeout
		await process_frame

	# 2. Verify all required V2 scene nodes exist
	for node_name in REQUIRED_NODES:
		var found: Node = scene.find_child(node_name, true, false) if scene != null else null
		_check(
			found != null,
			"node_exists:%s" % node_name,
			str(scene.get_path_to(found)) if (found != null and scene != null) else "missing"
		)

	# 3. Verify WakeNarratorController & WakeJuiceAudioController mounted + audio buses exist
	for ctrl_name in REQUIRED_CONTROLLERS:
		var ctrl := _find_controller(scene, ctrl_name)
		_check(
			ctrl != null,
			"controller_mounted:%s" % ctrl_name,
			str(scene.get_path_to(ctrl)) if (ctrl != null and scene != null) else "missing"
		)

	for bus_name in REQUIRED_AUDIO_BUSES:
		var idx := AudioServer.get_bus_index(bus_name)
		_check(idx >= 0, "audio_bus_exists:%s" % bus_name, "index=%d" % idx)

	# 4. Verify vo_manifest.json is parseable and contains 10 lines
	var manifest_path := _locate_vo_manifest()
	var manifest_ok := false
	var line_count := -1
	var manifest_detail := "not found"
	if manifest_path != "":
		var raw := FileAccess.get_file_as_string(manifest_path)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed != null:
			line_count = _count_vo_lines(parsed)
			manifest_ok = (line_count == 10)
			manifest_detail = "%s lines=%d" % [manifest_path, line_count]
		else:
			manifest_detail = "JSON parse error at %s" % manifest_path
	_check(manifest_ok, "vo_manifest_10_lines", manifest_detail)

	# 5. Verify UnifiedDialoguePresenter.say_voiced, ShoulderPlayer3D.add_camera_trauma & ledge_climb_started
	var presenter_script := load(PRESENTER_SCRIPT_PATH) as Script
	_check(
		_script_has_method(presenter_script, "say_voiced"),
		"UnifiedDialoguePresenter.has_method:say_voiced",
		PRESENTER_SCRIPT_PATH
	)

	var player: Node = scene.find_child("Player", true, false) if scene != null else null
	var player_script := load(PLAYER_SCRIPT_PATH) as Script
	var has_trauma := (player != null and player.has_method("add_camera_trauma")) or _script_has_method(player_script, "add_camera_trauma")
	var has_ledge_sig := (player != null and player.has_signal("ledge_climb_started")) or _script_has_signal(player_script, "ledge_climb_started")
	_check(has_trauma, "ShoulderPlayer3D.has_method:add_camera_trauma")
	_check(has_ledge_sig, "ShoulderPlayer3D.has_signal:ledge_climb_started")

	# 6. Verify _on_level_action("open_exit") is wired and advances completion logic
	var level: Node = scene.get_node_or_null("Level") if scene != null else null
	var open_exit_ok := false
	var open_exit_detail := "Level node missing"
	if level != null and level.has_method("_on_level_action"):
		var completed_signal_fired := false
		if level.has_signal("level_completed"):
			level.connect("level_completed", func(_payload = null) -> void: completed_signal_fired = true)

		# Place level into IN_CORRIDOR (4) so _on_level_action is not gated by INTRO_AUTO
		var in_corridor_phase: int = 4
		var phase_enum: Variant = level.get("Phase")
		if phase_enum is Dictionary and (phase_enum as Dictionary).has("IN_CORRIDOR"):
			in_corridor_phase = int((phase_enum as Dictionary)["IN_CORRIDOR"])
		level.set("_phase", in_corridor_phase)

		var phase_before: Variant = level.get("_phase")
		level.call("_on_level_action", "open_exit", {})
		await process_frame
		var phase_after: Variant = level.get("_phase")

		var flag_triggered := false
		for flag_name in ["_exit_opened", "_escaped", "_level_completed", "_ending_triggered", "_exit_unlocked"]:
			var v: Variant = level.get(flag_name)
			if v is bool and v:
				flag_triggered = true
				break

		open_exit_ok = (phase_after != phase_before) or completed_signal_fired or flag_triggered
		open_exit_detail = "phase %s -> %s, signal=%s, flag=%s" % [
			str(phase_before),
			str(phase_after),
			str(completed_signal_fired),
			str(flag_triggered),
		]
	_check(open_exit_ok, "level_action:open_exit", open_exit_detail)

	# Clean up scene before exiting
	if is_instance_valid(scene):
		scene.queue_free()
		await process_frame

	print("-----------------------------------------------------")
	print("SUMMARY: %d passed, %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL"))
	quit(0 if _failed == 0 else 1)
