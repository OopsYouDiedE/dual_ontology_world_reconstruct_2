extends SceneTree
## Headless V2 acceptance test for Level 3 (`levels/whitebox/1-3/1-3.tscn`).
## Run via:
##   /home/spark/tools/godot4 --headless --path . --script tests/commissary_blackout_v2_test.gd

const SCENE_PATH := "res://levels/whitebox/1-3/1-3.tscn"

const REQUIRED_VO_BEATS: Array[StringName] = [
	&"l3_01_arrival_blackout",
	&"l3_02_tar_rising",
	&"l3_03_first_ration",
	&"l3_04_deep_dark_flicker",
	&"l3_05_shelter_dash",
	&"l3_06_latch_sealed",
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


func _find_by_class_or_name(root_node: Node, target_name: String, script_suffix: String) -> Node:
	if root_node == null:
		return null
	var by_name := root_node.find_child(target_name, true, false)
	if by_name != null:
		return by_name
	return _find_recursive(root_node, script_suffix)


func _find_recursive(node: Node, script_suffix: String) -> Node:
	var scr: Script = node.get_script() as Script
	if scr != null and scr.resource_path.ends_with(script_suffix):
		return node
	for child in node.get_children():
		var found := _find_recursive(child, script_suffix)
		if found != null:
			return found
	return null


func _run() -> void:
	print("=== Commissary Blackout V2 (1-3) Headless Acceptance Test ===")

	# 1. Load & instantiate 1-3.tscn cleanly
	var packed := load(SCENE_PATH) as PackedScene
	_check(packed != null, "scene_loaded", SCENE_PATH)
	var scene: Node = null
	if packed != null:
		scene = packed.instantiate()
	_check(scene != null, "scene_instantiated")

	if scene != null:
		root.add_child(scene)
		current_scene = scene
		await process_frame
		await physics_frame
		await create_timer(0.25).timeout
		await process_frame

	var level: Node = scene.get_node_or_null("Level") if scene != null else null
	_check(level != null, "level_node_exists")

	# 2. Verify initial_tar_elapsed_sec == 900.0 and TarExclusionVolume mounted for Shelter
	var has_tar_meta := level != null and level.has_meta("initial_tar_elapsed_sec")
	var tar_meta_val: float = float(level.get_meta("initial_tar_elapsed_sec")) if has_tar_meta else -1.0
	_check(has_tar_meta and is_equal_approx(tar_meta_val, 900.0), "meta:initial_tar_elapsed_sec_900", "value=%.1f" % tar_meta_val)

	var tar_ex: Node = _find_by_class_or_name(scene, "ShelterTarExclusion", "TarExclusionVolume.gd")
	_check(tar_ex != null and tar_ex is TarExclusionVolume, "tar_exclusion_volume_mounted", str(scene.get_path_to(tar_ex)) if (tar_ex != null and scene != null) else "missing")
	if tar_ex is TarExclusionVolume:
		var ex := tar_ex as TarExclusionVolume
		var in_group := ex.is_in_group("tar_exclusion")
		var covers_shelter := ex.contains_world_point(Vector3(-4.0, 1.0, 0.0))
		var excludes_outside := not ex.contains_world_point(Vector3(1.4, 1.0, 1.5))
		_check(in_group and ex.is_primary_shelter, "tar_exclusion_group_and_primary", "group=%s primary=%s" % [str(in_group), str(ex.is_primary_shelter)])
		_check(covers_shelter and excludes_outside, "tar_exclusion_bounds_shelter_refuge", "inside=%s outside_dry=%s aabb=%s" % [str(covers_shelter), str(excludes_outside), str(ex.get_world_aabb())])

	# 3. Verify Level3NarratorController is mounted and registers all 6 required VO beats
	var narrator := _find_by_class_or_name(scene, "Level3NarratorController", "Level3NarratorController.gd")
	_check(narrator != null and narrator is Level3NarratorController, "narrator_controller_mounted", str(scene.get_path_to(narrator)) if (narrator != null and scene != null) else "missing")
	if narrator is Level3NarratorController:
		var nc := narrator as Level3NarratorController
		var known := nc.get_known_beats()
		var all_known := true
		var missing_beats: Array[String] = []
		for bid in REQUIRED_VO_BEATS:
			if not known.has(bid):
				all_known = false
				missing_beats.append(String(bid))
		_check(all_known, "narrator_knows_all_6_vo_beats", "known=%d missing=%s" % [known.size(), str(missing_beats)])
		_check(nc.has_played_beat(&"l3_01_arrival_blackout"), "narrator_fired:l3_01_arrival_blackout")

	# 4. Verify ArrivalLiftGate prop exists behind player spawn
	var arrival_gate: Node3D = scene.find_child("ArrivalLiftGate", true, false) as Node3D if scene != null else null
	var player: Node3D = scene.find_child("Player", true, false) as Node3D if scene != null else null
	_check(arrival_gate != null, "arrival_gate_exists", str(scene.get_path_to(arrival_gate)) if (arrival_gate != null and scene != null) else "missing")
	if arrival_gate != null and player != null:
		var spawn_yaw: float = deg_to_rad(52.0)
		var backward_dir := Vector3(sin(spawn_yaw), 0.0, cos(spawn_yaw)).normalized()
		var to_gate := (arrival_gate.global_position - player.global_position)
		to_gate.y = 0.0
		var behind_dot := to_gate.normalized().dot(backward_dir)
		var has_grate := arrival_gate.find_child("GrateBar_0", true, false) != null
		_check(behind_dot > 0.5 and has_grate, "arrival_gate_behind_spawn_with_grate", "dot=%.3f pos=%s" % [behind_dot, str(arrival_gate.global_position)])

	# 5. Verify SlotInventory mounted cleanly (handles both carryover file and standalone runs)
	var inv_node := level.get_node_or_null("SlotInventory") if level != null else null
	_check(inv_node != null, "slot_inventory_mounted")

	# 6. Verify real stage progression, blackout interactions, climax sequence, and cycle reset
	if level != null and level.has_method("_on_level_action"):
		var init_food: int = int(level.get("food_count"))
		var init_blackout: bool = bool(level.get("blackout_active"))
		var init_victory: bool = bool(level.get("victory"))
		var init_aux: bool = bool(level.get("aux_breaker_on"))
		_check(init_food == 0 and not init_blackout and not init_victory and not init_aux, "initial_state_clean", "food=%d blackout=%s victory=%s aux=%s" % [init_food, str(init_blackout), str(init_victory), str(init_aux)])

		# Stage 1: Ration winch delivery must be blocked before auxiliary breaker is activated
		level.call("_on_level_action", "deliver_ration_1", {})
		await process_frame
		var delivered_before: Dictionary = level.get("ration_delivered") as Dictionary
		_check(not bool(delivered_before.get("ration_1", false)), "deliver_ration_1_blocked_before_aux_breaker")

		# Activate auxiliary breaker -> unlocks ration delivery & disables breaker interactable
		level.call("_on_level_action", "activate_aux_breaker", {})
		await process_frame
		var aux_now: bool = bool(level.get("aux_breaker_on"))
		var aux_inter: Variant = level.get("aux_breaker_interact")
		var aux_disabled: bool = (aux_inter == null) or (not bool(aux_inter.get("enabled")))
		_check(aux_now and aux_disabled, "activate_aux_breaker_enables_power", "aux=%s disabled=%s" % [str(aux_now), str(aux_disabled)])

		# Now deliver_ration_1 succeeds; also verify Z2 clutter clearing & Z3 light toggle
		level.call("_on_level_action", "deliver_ration_1", {})
		level.call("_on_level_action", "clear_z2_clutter", {})
		level.call("_on_level_action", "toggle_z3_light", {})
		await process_frame
		var delivered_after: Dictionary = level.get("ration_delivered") as Dictionary
		_check(bool(delivered_after.get("ration_1", false)), "deliver_ration_1_succeeds_after_aux_breaker")
		_check(bool(level.get("z2_clutter_cleared")), "clear_z2_clutter_updates_state")
		_check(not bool(level.get("z3_light_on")), "toggle_z3_light_turns_off_z3_light")
		level.call("_on_level_action", "toggle_z3_light", {})
		await process_frame
		_check(bool(level.get("z3_light_on")), "toggle_z3_light_restores_z3_light")

		# Clear arrival VO before ration 1 so P3 first-ration beat can dispatch cleanly
		if narrator is Level3NarratorController:
			(narrator as Level3NarratorController)._process(20.0)
			(narrator as Level3NarratorController)._process(2.0)

		# Pick up Ration 1 -> food_count == 1 + l3_03_first_ration
		level.call("_on_level_action", "pickup_ration_1", {})
		await process_frame
		if narrator is Level3NarratorController:
			(narrator as Level3NarratorController)._process(0.5)
		var food_after_1: int = int(level.get("food_count"))
		_check(food_after_1 == 1 and not bool(level.get("blackout_active")), "pickup_ration_1_advances_food", "food=%d" % food_after_1)
		if narrator is Level3NarratorController:
			_check((narrator as Level3NarratorController).has_played_beat(&"l3_03_first_ration"), "narrator_fired:l3_03_first_ration")

		# Pick up Rations 2, 3, 4 -> food_count == 4, blackout_active == true, shelter latch enabled, l3_05_shelter_dash
		level.call("_on_level_action", "pickup_ration_2", {})
		level.call("_on_level_action", "pickup_ration_3", {})
		level.call("_on_level_action", "pickup_ration_4", {})
		await process_frame
		if narrator is Level3NarratorController:
			(narrator as Level3NarratorController)._process(0.25)
			(narrator as Level3NarratorController)._process(0.25)
		var food_after_4: int = int(level.get("food_count"))
		var blackout_now: bool = bool(level.get("blackout_active"))
		var seal_interact: Variant = level.get("shelter_seal_interact")
		var seal_enabled: bool = bool(seal_interact.get("enabled")) if seal_interact != null else false
		_check(food_after_4 == 4 and blackout_now and seal_enabled, "four_rations_trigger_blackout_and_unlock_latch", "food=%d blackout=%s latch=%s" % [food_after_4, str(blackout_now), str(seal_enabled)])
		if narrator is Level3NarratorController:
			_check((narrator as Level3NarratorController).has_played_beat(&"l3_05_shelter_dash"), "narrator_fired:l3_05_shelter_dash")

		# Trigger blackout delay breaker -> grants delay_bonus & speed boost, disables switch
		level.call("_on_level_action", "delay_blackout", {})
		await process_frame
		var delay_used_now: bool = bool(level.get("delay_used"))
		var delay_bonus_now: float = float(level.get("delay_bonus"))
		var delay_boost_now: float = float(level.get("delay_boost_t"))
		var delay_inter: Variant = level.get("delay_switch_interact")
		var delay_disabled: bool = (delay_inter == null) or (not bool(delay_inter.get("enabled")))
		_check(delay_used_now and delay_bonus_now > 0.0 and delay_boost_now > 0.0 and delay_disabled,
			"delay_blackout_grants_bonus_and_boost",
			"used=%s bonus=%.1f boost=%.1f disabled=%s" % [str(delay_used_now), delay_bonus_now, delay_boost_now, str(delay_disabled)])

		# Let shelter_dash VO finish + clear MIN_VO_GAP, then tick Zone 4/3 & Zone 2/1 blackout progression
		if level.has_method("_process"):
			if narrator is Level3NarratorController:
				(narrator as Level3NarratorController)._process(20.0)
				(narrator as Level3NarratorController)._process(2.0)
			level.set("blackout_t", 6.6 + delay_bonus_now)
			level.call("_process", 0.2)
			if narrator is Level3NarratorController:
				(narrator as Level3NarratorController)._process(0.5)
				(narrator as Level3NarratorController)._process(20.0)
				(narrator as Level3NarratorController)._process(2.0)
			level.set("blackout_t", 13.0 + delay_bonus_now)
			level.call("_process", 0.2)
			if narrator is Level3NarratorController:
				(narrator as Level3NarratorController)._process(0.5)
		if narrator is Level3NarratorController:
			var nc2 := narrator as Level3NarratorController
			_check(nc2.has_played_beat(&"l3_02_tar_rising"), "narrator_fired:l3_02_tar_rising")
			_check(nc2.has_played_beat(&"l3_04_deep_dark_flicker"), "narrator_fired:l3_04_deep_dark_flicker")

		# Attempting seal_shelter while outside Shelter must NOT win
		if player != null:
			player.global_position = Vector3(1.40, 0.02, 1.50)
		level.call("_on_level_action", "seal_shelter", {})
		await process_frame
		_check(not bool(level.get("victory")), "seal_shelter_blocked_outside_shelter")

		# Move player inside Shelter and seal -> step real climax progression (SEALING -> HOLD_BREATH -> SETTLED)
		if player != null:
			player.global_position = Vector3(-3.35, 0.02, -0.40)
		level.call("_on_level_action", "seal_shelter", {})
		await process_frame
		var climax_start: int = int(level.get("climax_state"))
		if level.has_method("_process"):
			for _step in range(32):
				level.call("_process", 0.2)
				if narrator is Level3NarratorController:
					(narrator as Level3NarratorController)._process(0.2)
				if int(level.get("climax_state")) == 3:
					break
		await process_frame
		if narrator is Level3NarratorController:
			(narrator as Level3NarratorController)._process(0.5)
		var won: bool = bool(level.get("victory"))
		var climax_end: int = int(level.get("climax_state"))
		var door_y: float = float(level.get("shelter_door_y"))
		var sdoor: Node3D = level.get("shelter_door_sealed") as Node3D
		var door_vis: bool = is_instance_valid(sdoor) and sdoor.visible
		_check(won and door_vis and climax_start >= 1 and climax_end == 3 and door_y <= 0.10,
			"seal_shelter_completes_climax_and_closes_door",
			"victory=%s door_vis=%s climax=%d->%d door_y=%.2f" % [str(won), str(door_vis), climax_start, climax_end, door_y])
		if narrator is Level3NarratorController:
			_check((narrator as Level3NarratorController).has_played_beat(&"l3_06_latch_sealed"), "narrator_fired:l3_06_latch_sealed")

		# Verify cycle restart / reset cleanly restores initial state and increments death_count
		if level.has_method("_reset_cycle_state"):
			var deaths_before: int = int(level.get("death_count"))
			level.call("_reset_cycle_state", true)
			await process_frame
			var deaths_after: int = int(level.get("death_count"))
			var reset_ok: bool = (
				deaths_after == deaths_before + 1
				and int(level.get("food_count")) == 0
				and not bool(level.get("aux_breaker_on"))
				and not bool(level.get("blackout_active"))
				and not bool(level.get("delay_used"))
				and is_equal_approx(float(level.get("delay_bonus")), 0.0)
				and not bool(level.get("victory"))
				and int(level.get("climax_state")) == 0
				and float(level.get("shelter_door_y")) >= 2.0
			)
			var aux_re_enabled: bool = (aux_inter == null) or bool(aux_inter.get("enabled"))
			_check(reset_ok and aux_re_enabled, "cycle_reset_restores_clean_state",
				"deaths=%d->%d food=%d blackout=%s victory=%s door_y=%.2f aux_enabled=%s" % [
					deaths_before, deaths_after, int(level.get("food_count")),
					str(level.get("blackout_active")), str(level.get("victory")),
					float(level.get("shelter_door_y")), str(aux_re_enabled)
				])

	# Clean up
	if is_instance_valid(scene):
		scene.queue_free()
		await process_frame

	print("-----------------------------------------------------")
	print("SUMMARY: %d passed, %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL"))
	quit(0 if _failed == 0 else 1)
