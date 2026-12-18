extends SceneTree
## Standalone Godot 4.8 headless SceneTree regression test for Chongqing V2.1
## PrologueImperialTower live scene budgets & runtime contracts:
##   1. Zero skipped assets / zero fallback collisions, 13 primary kits + 6 context
##      buildings + WingedAirship mounted cleanly.
##   2. Architecture/environment draw-call budget (<= 260) and full live scene
##      draw-call budget (<= 290) with exact category breakdown.
##   3. Prop MultiMesh batches (12 batches / 106 instances), local OmniLight3D cap
##      (<= 8), and MemoryFade_* shader bindings (7 bound with MemoryFadeBoundary.gdshader).
##   4. Audio bus & airship initial state: PrologueBgmController (3 stereo layers -> &"Music"),
##      WingedAirshipAudioController (4 mono AudioStreamPlayer3D -> &"Sfx" +
##      DOPPLER_TRACKING_PHYSICS_STEP), and PrologueAirshipFlightController starting in
##      IDLE_HOVER (hover-waiting) without auto-departing before look-up.
##
## Run:
##   DOTNET_ROOT="$HOME/.dotnet" PATH="$HOME/.dotnet:$PATH" \
##     /home/spark/godot_48/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux.x86_64 \
##     --headless --audio-driver Dummy --path . -s res://tests/prologue/test_prologue_chongqing_budgets.gd

const PrologueLevelScript := preload("res://levels/prologue_imperial_tower/PrologueImperialTower.gd")
const ChongqingManifest := preload("res://levels/prologue_imperial_tower/PrologueChongqingManifest.gd")
const AirshipFlightScript := preload("res://levels/prologue_imperial_tower/PrologueAirshipFlightController.gd")
const BgmControllerScript := preload("res://levels/prologue_imperial_tower/PrologueBgmController.gd")
const AirshipAudioScript := preload("res://levels/prologue_imperial_tower/WingedAirshipAudioController.gd")

const MAX_ARCH_ENV_DRAW_CALLS := 260
const MAX_LIVE_DRAW_CALLS := 290
const EXPECTED_PRIMARY_KIT_COUNT := 13
const EXPECTED_CONTEXT_BUILDING_COUNT := 6
const EXPECTED_MULTIMESH_BATCHES := 12
const EXPECTED_MULTIMESH_INSTANCES := 106
const MAX_LOCAL_OMNI_LIGHTS := 8
const EXPECTED_MEMORY_FADE_BOUND := 7
const MEMORY_FADE_SHADER_PATH := "res://levels/prologue_imperial_tower/MemoryFadeBoundary.gdshader"

var _ran: bool = false
var _passed: int = 0
var _failed: int = 0


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true

	if get_root().size.x <= 0 or get_root().size.y <= 0:
		get_root().size = Vector2i(1280, 720)

	print("=== [Prologue Chongqing V2.1 Live Scene Budget & Contract Test] ===")

	var level: Node3D = PrologueLevelScript.new()
	level.name = "PrologueImperialTower"
	get_root().add_child(level)

	_test_zero_skipped_and_mounts(level)
	_test_live_draw_call_budget(level)
	_test_props_lighting_and_memory_fade(level)
	_test_audio_buses_and_airship_initial_state(level)

	get_root().remove_child(level)
	level.free()

	print("-------------------------------------------------------------------")
	print("Summary: %d passed, %d failed" % [_passed, _failed])
	if _failed > 0:
		push_error("[test_prologue_chongqing_budgets] %d assertion(s) FAILED." % _failed)
		quit(1)
	else:
		print("ALL PROLOGUE CHONGQING BUDGET & CONTRACT TESTS PASSED.")
		quit(0)
	return true


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		print("  [FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _load_wav_direct(res_path: String) -> AudioStreamWAV:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	return AudioStreamWAV.load_from_file(abs_path)


# ---------------------------------------------------------------------------
# 1. Zero Skipped / Zero Fallback & Mounted Architecture Contract
# ---------------------------------------------------------------------------

func _test_zero_skipped_and_mounts(level: Node3D) -> void:
	print("\n[1] Zero Skipped / Zero Fallback & Mounted Assets")
	var report: Dictionary = level.get_assembly_report()
	var loaded: PackedStringArray = report.get("loaded", PackedStringArray())
	var skipped: PackedStringArray = report.get("skipped", PackedStringArray())
	var fallback_cols: int = int(report.get("generated_collision_count", -1))

	_check(loaded.size() >= 20, "Loaded assets >= 20", "loaded=%d" % loaded.size())
	_check(skipped.size() == 0, "Zero skipped assets", "skipped=%d (%s)" % [skipped.size(), str(skipped)])
	_check(fallback_cols == 0, "Zero fallback trimesh collisions", "fallback_cols=%d" % fallback_cols)

	var arch := level.get_node_or_null("Architecture")
	_check(arch != null, "Architecture container exists")
	if arch == null:
		return

	var primary_kits: Array[Dictionary] = ChongqingManifest.get_primary_kits()
	_check(
		primary_kits.size() == EXPECTED_PRIMARY_KIT_COUNT,
		"Primary kit manifest count == %d" % EXPECTED_PRIMARY_KIT_COUNT,
		"count=%d" % primary_kits.size()
	)
	var mounted_primary := 0
	var missing_primary: PackedStringArray = PackedStringArray()
	for entry in primary_kits:
		var kit_name := String(entry["name"])
		if arch.get_node_or_null(kit_name) is Node3D:
			mounted_primary += 1
		else:
			missing_primary.append(kit_name)
	_check(
		mounted_primary == EXPECTED_PRIMARY_KIT_COUNT,
		"All %d primary kits mounted cleanly" % EXPECTED_PRIMARY_KIT_COUNT,
		"mounted=%d/%d, missing=%s" % [mounted_primary, EXPECTED_PRIMARY_KIT_COUNT, str(missing_primary)]
	)

	var context_buildings: Array[Dictionary] = ChongqingManifest.get_context_buildings()
	_check(
		context_buildings.size() == EXPECTED_CONTEXT_BUILDING_COUNT,
		"Context building manifest count == %d" % EXPECTED_CONTEXT_BUILDING_COUNT,
		"count=%d" % context_buildings.size()
	)
	var mounted_context := 0
	var missing_context: PackedStringArray = PackedStringArray()
	for entry in context_buildings:
		var bldg_name := String(entry["name"])
		if arch.get_node_or_null(bldg_name) is Node3D:
			mounted_context += 1
		else:
			missing_context.append(bldg_name)
	_check(
		mounted_context == EXPECTED_CONTEXT_BUILDING_COUNT,
		"All %d context buildings mounted cleanly" % EXPECTED_CONTEXT_BUILDING_COUNT,
		"mounted=%d/%d, missing=%s" % [mounted_context, EXPECTED_CONTEXT_BUILDING_COUNT, str(missing_context)]
	)

	var hero_airship := arch.get_node_or_null("WingedAirship_Hero") as Node3D
	var distant_airship := arch.get_node_or_null("MemoryFade_WingedAirship_Distant") as Node3D
	_check(hero_airship != null, "WingedAirship_Hero mounted cleanly")
	_check(distant_airship != null, "MemoryFade_WingedAirship_Distant mounted cleanly")


# ---------------------------------------------------------------------------
# 2. Live Scene Visual Draw-Call Budget (<= 260)
# ---------------------------------------------------------------------------

func _count_subtree_draw_calls(root: Node) -> int:
	if root == null:
		return 0
	var dc := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null and mi.is_visible_in_tree():
				dc += mi.mesh.get_surface_count()
		elif cur is MultiMeshInstance3D:
			var mmi := cur as MultiMeshInstance3D
			if mmi.multimesh != null and mmi.multimesh.mesh != null and mmi.multimesh.instance_count > 0 and mmi.is_visible_in_tree():
				dc += mmi.multimesh.mesh.get_surface_count()
		for child in cur.get_children():
			stack.append(child)
	return dc


func _test_live_draw_call_budget(level: Node3D) -> void:
	print("\n[2] Live Scene Draw-Call Budget (<= %d)" % MAX_LIVE_DRAW_CALLS)
	var arch := level.get_node_or_null("Architecture")
	var props_root := level.get_node_or_null("UrbanBotanicalProps")

	var primary_dc := 0
	var context_dc := 0
	var airship_hero_dc := 0
	var airship_distant_dc := 0
	var forecourt_dc := 0
	var prop_dc := _count_subtree_draw_calls(props_root)
	var chars_dc := _count_subtree_draw_calls(level.get_node_or_null("Characters"))
	var mist_dc := _count_subtree_draw_calls(level.get_node_or_null("MistLayers"))
	var fade_bg_dc := _count_subtree_draw_calls(level.get_node_or_null("MemoryFadeBoundary"))

	if arch != null:
		for entry in ChongqingManifest.get_primary_kits():
			primary_dc += _count_subtree_draw_calls(arch.get_node_or_null(String(entry["name"])))
		for entry in ChongqingManifest.get_context_buildings():
			context_dc += _count_subtree_draw_calls(arch.get_node_or_null(String(entry["name"])))
		airship_hero_dc = _count_subtree_draw_calls(arch.get_node_or_null("WingedAirship_Hero"))
		airship_distant_dc = _count_subtree_draw_calls(arch.get_node_or_null("MemoryFade_WingedAirship_Distant"))
		forecourt_dc = _count_subtree_draw_calls(arch.get_node_or_null("S10_CeremonialForecourt"))

	var airship_dc := airship_hero_dc + airship_distant_dc
	var total_dc := _count_subtree_draw_calls(level)
	var other_dc := total_dc - (primary_dc + context_dc + prop_dc + airship_dc)

	print("  [INFO] Draw-call breakdown: primary_kits=%d | context_buildings=%d | multimesh_props=%d | airship=%d (hero=%d, distant=%d) | other=%d (forecourt=%d, chars=%d, mist=%d, fade_bg=%d) | TOTAL=%d" % [
		primary_dc,
		context_dc,
		prop_dc,
		airship_dc,
		airship_hero_dc,
		airship_distant_dc,
		other_dc,
		forecourt_dc,
		chars_dc,
		mist_dc,
		fade_bg_dc,
		total_dc,
	])

	_check(primary_dc > 0, "Primary kits contribute visual draw calls", "primary_kits=%d" % primary_dc)
	_check(context_dc > 0, "Context buildings contribute visual draw calls", "context_buildings=%d" % context_dc)
	_check(prop_dc > 0, "MultiMesh props contribute visual draw calls", "multimesh_props=%d" % prop_dc)
	_check(airship_dc > 0, "Airships contribute visual draw calls", "airship=%d" % airship_dc)
	var district_dc := _count_subtree_draw_calls(arch.get_node_or_null("BasinDistrict"))
	var rail_dc := _count_subtree_draw_calls(arch.get_node_or_null("StreetClosures"))
	_check(district_dc == 1 and rail_dc == 1, "One surface each for the basin and the closures")
	var arch_env_dc := primary_dc + context_dc + prop_dc + airship_dc + district_dc + rail_dc
	print("  [INFO] Arch/env draw calls (primary+context+props+airship+district+closures): %d / %d" % [arch_env_dc, MAX_ARCH_ENV_DRAW_CALLS])
	_check(
		arch_env_dc > 0 and arch_env_dc <= MAX_ARCH_ENV_DRAW_CALLS,
		"Architecture/environment visual draw calls <= %d" % MAX_ARCH_ENV_DRAW_CALLS,
		"arch_env=%d / %d" % [arch_env_dc, MAX_ARCH_ENV_DRAW_CALLS]
	)
	_check(
		total_dc > 0 and total_dc <= MAX_LIVE_DRAW_CALLS,
		"Total live scene visual draw calls <= %d" % MAX_LIVE_DRAW_CALLS,
		"total=%d / %d" % [total_dc, MAX_LIVE_DRAW_CALLS]
	)


# ---------------------------------------------------------------------------
# 3. Prop MultiMesh, Lighting & MemoryFade Caps
# ---------------------------------------------------------------------------

func _test_props_lighting_and_memory_fade(level: Node3D) -> void:
	print("\n[3] Prop MultiMesh, Local Lighting & MemoryFade Shader Caps")

	# MultiMesh batches & instance total
	var props_root := level.get_node_or_null("UrbanBotanicalProps")
	var batch_count := 0
	var total_instances := 0
	if props_root != null:
		var stack_p: Array[Node] = [props_root]
		while not stack_p.is_empty():
			var cur: Node = stack_p.pop_back()
			if cur is MultiMeshInstance3D:
				var mmi := cur as MultiMeshInstance3D
				batch_count += 1
				if mmi.multimesh != null:
					total_instances += mmi.multimesh.instance_count
			for child in cur.get_children():
				stack_p.append(child)

	_check(
		batch_count == EXPECTED_MULTIMESH_BATCHES,
		"MultiMesh prop batch count == %d" % EXPECTED_MULTIMESH_BATCHES,
		"batches=%d" % batch_count
	)
	_check(
		total_instances == EXPECTED_MULTIMESH_INSTANCES,
		"MultiMesh prop total instances == %d" % EXPECTED_MULTIMESH_INSTANCES,
		"instances=%d" % total_instances
	)

	# Local OmniLight3D cap
	var omni_lights: Array[OmniLight3D] = []
	var stack_l: Array[Node] = [level]
	while not stack_l.is_empty():
		var cur: Node = stack_l.pop_back()
		if cur is OmniLight3D:
			omni_lights.append(cur as OmniLight3D)
		for child in cur.get_children():
			stack_l.append(child)
	_check(
		omni_lights.size() > 0 and omni_lights.size() <= MAX_LOCAL_OMNI_LIGHTS,
		"Local OmniLight3D count <= %d" % MAX_LOCAL_OMNI_LIGHTS,
		"omni_lights=%d" % omni_lights.size()
	)

	# MemoryFade_* nodes with MemoryFadeBoundary.gdshader bound
	var fade_mesh_total := 0
	var fade_shader_bound := 0
	var fade_root_nodes: PackedStringArray = PackedStringArray()
	var stack_f: Array[Node] = [level]
	while not stack_f.is_empty():
		var cur: Node = stack_f.pop_back()
		if String(cur.name).begins_with("MemoryFade_"):
			fade_root_nodes.append(String(cur.name))
			var sub_stack: Array[Node] = [cur]
			while not sub_stack.is_empty():
				var sub: Node = sub_stack.pop_back()
				if sub is MeshInstance3D:
					fade_mesh_total += 1
					var mi := sub as MeshInstance3D
					if mi.material_override is ShaderMaterial:
						var sm := mi.material_override as ShaderMaterial
						if sm.shader != null and sm.shader.resource_path == MEMORY_FADE_SHADER_PATH:
							fade_shader_bound += 1
				for ch in sub.get_children():
					sub_stack.append(ch)
			continue
		for child in cur.get_children():
			stack_f.append(child)

	var report: Dictionary = level.get_assembly_report()
	var reported_fade := int(report.get("memory_fade_bound_count", -1))
	_check(
		fade_mesh_total == EXPECTED_MEMORY_FADE_BOUND and fade_shader_bound == EXPECTED_MEMORY_FADE_BOUND and reported_fade == EXPECTED_MEMORY_FADE_BOUND,
		"%d MemoryFade_* mesh nodes bound with MemoryFadeBoundary.gdshader" % EXPECTED_MEMORY_FADE_BOUND,
		"meshes=%d, shader_bound=%d, reported=%d, roots=%s" % [fade_mesh_total, fade_shader_bound, reported_fade, str(fade_root_nodes)]
	)


# ---------------------------------------------------------------------------
# 4. Audio Bus & Airship Initial State Contract
# ---------------------------------------------------------------------------

func _test_audio_buses_and_airship_initial_state(level: Node3D) -> void:
	print("\n[4] Audio Buses, 3D Airship Audio & Airship Initial State")

	var is_headless := DisplayServer.get_name() == "headless"
	var music_bus_idx := AudioServer.get_bus_index(&"Music")
	var sfx_bus_idx := AudioServer.get_bus_index(&"Sfx")
	_check(music_bus_idx != -1, "AudioServer has &'Music' bus", "idx=%d" % music_bus_idx)
	_check(sfx_bus_idx != -1, "AudioServer has &'Sfx' bus", "idx=%d" % sfx_bus_idx)

	# PrologueBgmController: 3 stereo layers routed to &"Music"
	# Note: In headless mode DisplayServer.get_name() == "headless", PrologueBgmController
	# intentionally gates live AudioStreamPlayer instantiation via _is_audio_disabled().
	var bgm_ctrl: Node = level.get_bgm_controller()
	_check(bgm_ctrl != null, "PrologueBgmController mounted")
	if bgm_ctrl != null:
		var bgm_state: Dictionary = bgm_ctrl.qa_get_audio_state()
		_check(
			String(bgm_state.get("bus", "")) == "Music",
			"PrologueBgmController resolves &'Music' bus",
			"bus=%s, audio_active=%s" % [String(bgm_state.get("bus", "")), str(bgm_state.get("audio_active", false))]
		)

		var stem_paths: PackedStringArray = PackedStringArray([
			BgmControllerScript.STEM_ALLEY_PATH,
			BgmControllerScript.STEM_SKYBRIDGE_PATH,
			BgmControllerScript.STEM_BRIDGE_TOWER_PATH,
		])
		var stereo_stems_ok := 0
		for sp in stem_paths:
			var wav := _load_wav_direct(sp)
			if wav != null and wav.stereo:
				stereo_stems_ok += 1
		_check(
			stereo_stems_ok == 3,
			"PrologueBgmController 3 BGM stem WAVs are stereo",
			"stereo_stems=%d/3" % stereo_stems_ok
		)

		if not is_headless:
			var bgm_players: Array[AudioStreamPlayer] = []
			for child in bgm_ctrl.get_children():
				if child is AudioStreamPlayer:
					bgm_players.append(child as AudioStreamPlayer)
			var all_music_bus := true
			for p in bgm_players:
				if p.bus != &"Music":
					all_music_bus = false
			_check(bgm_players.size() == 3 and all_music_bus, "PrologueBgmController live 3 AudioStreamPlayer layers on &'Music'", "count=%d" % bgm_players.size())

	# WingedAirshipAudioController: 4 mono AudioStreamPlayer3D layers -> &"Sfx" + DOPPLER_TRACKING_PHYSICS_STEP
	var audio_ctrl: Node = level.get_airship_audio_controller()
	_check(audio_ctrl != null, "WingedAirshipAudioController mounted")
	if audio_ctrl != null:
		var sfx_players: Array[AudioStreamPlayer3D] = []
		for child in audio_ctrl.get_children():
			if child is AudioStreamPlayer3D:
				sfx_players.append(child as AudioStreamPlayer3D)
		var all_sfx_bus := true
		var all_doppler_phys := true
		for p3 in sfx_players:
			if p3.bus != &"Sfx":
				all_sfx_bus = false
			if p3.doppler_tracking != AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP:
				all_doppler_phys = false
		_check(sfx_players.size() == 4, "WingedAirshipAudioController has 4 AudioStreamPlayer3D layers", "count=%d" % sfx_players.size())
		_check(all_sfx_bus, "All 4 airship SFX layers routed to &'Sfx'")
		_check(all_doppler_phys, "All 4 airship SFX layers use DOPPLER_TRACKING_PHYSICS_STEP")

		var mono_sfx_ok := 0
		var specs: Dictionary = AirshipAudioScript.EMITTER_SPECS
		for key in specs.keys():
			var sfx_path := String(specs[key]["path"])
			var wav := _load_wav_direct(sfx_path)
			if wav != null and not wav.stereo:
				mono_sfx_ok += 1
		_check(
			mono_sfx_ok == 4,
			"All 4 airship SFX WAVs are mono AudioStreamWAV",
			"mono_sfx=%d/4" % mono_sfx_ok
		)

	# PrologueAirshipFlightController: P0 exists & Y > 15m, starts in hover-waiting (IDLE_HOVER), no auto-depart
	var flight_ctrl: Node = level.get_airship_flight_controller()
	_check(flight_ctrl != null, "PrologueAirshipFlightController mounted")
	if flight_ctrl != null:
		var spline_pts: Array = AirshipFlightScript.HERO_SPLINE_POINTS
		var p0_valid := spline_pts.size() > 0 and (spline_pts[0] as Vector3).y > 15.0
		var p0_str := str(spline_pts[0]) if spline_pts.size() > 0 else "NONE"
		_check(p0_valid, "Airship P0 waypoint exists and Y > 15.0m", "P0=%s" % p0_str)

		var hero_ship: Node3D = flight_ctrl.get_hero_airship()
		_check(
			hero_ship != null and hero_ship.global_position.y > 15.0,
			"Hero airship starts at elevated P0 (Y > 15.0m)",
			"pos=%s" % (str(hero_ship.global_position) if hero_ship != null else "null")
		)

		var init_state: int = int(flight_ctrl.get_flight_state())
		var init_state_name: String = String(flight_ctrl.get_flight_state_name())
		var is_hover_waiting := (
			init_state == AirshipFlightScript.FlightState.IDLE_HOVER
			and (init_state_name == "IDLE_HOVER" or init_state_name == "HOVER_WAITING")
		)
		_check(
			is_hover_waiting,
			"PrologueAirshipFlightController starts in hover-waiting state (IDLE_HOVER)",
			"state=%s (%d)" % [init_state_name, init_state]
		)

		# Verify zero auto-departure before look-up: bind a level horizontal camera (pitch=0 deg) and step 3.0s
		var level_cam := Camera3D.new()
		level_cam.name = "LevelHorizonTestCam"
		level_cam.fov = 68.0
		level.add_child(level_cam)
		level_cam.global_position = Vector3(0.0, 1.65, -2.5)
		level_cam.look_at(Vector3(0.0, 1.65, -20.0), Vector3.UP)
		flight_ctrl.set_camera_override(level_cam)

		for _tick in range(30):
			flight_ctrl._physics_process(0.1)

		var after_state: int = int(flight_ctrl.get_flight_state())
		var after_state_name: String = String(flight_ctrl.get_flight_state_name())
		_check(
			after_state == AirshipFlightScript.FlightState.IDLE_HOVER,
			"Airship does NOT auto-depart before look-up (3.0s level gaze)",
			"state=%s (%d)" % [after_state_name, after_state]
		)
		level.remove_child(level_cam)
		level_cam.free()
