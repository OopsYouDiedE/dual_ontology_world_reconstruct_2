extends SceneTree
## Global Tar Cycle E2E test (headless):
##   1. GlobalTarCycleRule.gd is registered in project.godot under academy/world_rules/systems
##   2. levels/sandbox/test_global_tar_cycle/test_global_tar_cycle.tscn loads cleanly in headless Godot
##   3. Phase progression (NORMAL -> DAMP -> RISING -> CRITICAL, plus detailed sub-phases) & tar height
##   4. TarExclusionVolume auto-discovery & containment check
##   5. set_elapsed_seconds(), initial_tar_elapsed_sec meta, get_initial_tar_elapsed_sec() method,
##      and null-safe WorldRuleHost attachment without optional visual bindings.
## Run:
##   /home/spark/tools/godot4 --headless --path . -s res://tests/e2e/global_tar_cycle_test.gd

const SCENE_PATH := "res://levels/sandbox/test_global_tar_cycle/test_global_tar_cycle.tscn"
const RULE_SCRIPT_PATH := "res://gameplay/tar_cycle/GlobalTarCycleRule.gd"

var failed := 0

class MethodOffsetLevel extends Node3D:
	var offset_sec: float = 1110.0

	func get_initial_tar_elapsed_sec() -> float:
		return offset_sec

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	WorldRuleHost.override_registry(PackedStringArray())

	# ── 1. Project registration ──
	var systems := PackedStringArray(ProjectSettings.get_setting("academy/world_rules/systems", PackedStringArray()))
	check(systems.has(RULE_SCRIPT_PATH), "project.godot registers GlobalTarCycleRule.gd under academy/world_rules/systems")
	check(systems.has("res://gameplay/observation/QuantumRule.gd") and systems.has("res://gameplay/topology/SpinRule.gd"),
		"project.godot retains QuantumRule.gd and SpinRule.gd alongside GlobalTarCycleRule.gd")

	var reg := WorldRuleHost.registered()
	var reg_ids := reg.map(func(m): return str(m.rule_id))
	check(reg_ids.has("T-04"), "WorldRuleHost.registered() includes T-04 (%s)" % ", ".join(reg_ids))

	# ── 2. Load TestGlobalTarCycleLevel baked scene in headless Godot ──
	var packed := load(SCENE_PATH) as PackedScene
	check(packed != null, "test_global_tar_cycle.tscn loads as a valid PackedScene")
	var level_instance := packed.instantiate() as TestGlobalTarCycleLevel
	check(level_instance != null, "test_global_tar_cycle.tscn instantiates TestGlobalTarCycleLevel")
	root.add_child(level_instance)
	await process_frame
	await process_frame

	var tar: GlobalTarCycleRule = level_instance.tar_system
	check(tar != null and is_instance_valid(tar), "TestGlobalTarCycleLevel builds GlobalTarCycleRule")
	check(tar.get_exclusions().size() == 1, "TestGlobalTarCycleLevel auto-discovers 1 TarExclusionVolume (found=%d)" % tar.get_exclusions().size())
	check(level_instance.light_nodes.size() == 6, "TestGlobalTarCycleLevel builds 6 Zone A corridor lights")

	# ── 3. TarExclusionVolume containment checks ──
	var shelter_vol: TarExclusionVolume = tar.get_exclusions()[0]
	check(shelter_vol.contains_world_point(Vector3(0.0, 1.0, 0.0)), "shelter volume contains center point (0, 1, 0)")
	check(tar.is_point_excluded(Vector3(1.5, 1.5, 1.5)), "GlobalTarCycleRule.is_point_excluded returns true inside shelter")
	check(not shelter_vol.contains_world_point(Vector3(0.0, 1.0, -6.0)), "shelter volume excludes Zone A corridor point (0, 1, -6)")
	check(not tar.is_point_excluded(Vector3(0.0, 1.0, -6.0)), "GlobalTarCycleRule.is_point_excluded returns false outside shelter")
	check(not shelter_vol.contains_world_point(Vector3(0.0, 4.5, 0.0)), "shelter volume excludes point above ceiling (0, 4.5, 0)")

	# ── 4. Phase progression (NORMAL -> DAMP -> RISING -> CRITICAL) & Mode A/B sub-phases ──
	tar.standalone_process = false
	tar.active_mode = TarCycleConfig.TarMode.MODE_A_CONTINUOUS

	var observed_phases: Array[StringName] = []
	tar.phase_changed.connect(func(p_name: StringName, _prog: float): observed_phases.append(p_name))

	tar.set_elapsed_seconds(0.0)
	check(tar.get_stage() == &"NORMAL" and tar.get_phase() == &"NORMAL" and tar.current_tar_height < 0.0,
		"00:00 -> stage=NORMAL, phase=NORMAL, tar below floor (h=%.3f)" % tar.current_tar_height)

	tar.set_elapsed_seconds(899.0)
	check(tar.get_stage() == &"NORMAL" and is_equal_approx(tar.config.get_endgame_progress(tar.elapsed_sec), 0.0),
		"14:59 -> still NORMAL with 0%% endgame progress")

	tar.set_elapsed_seconds(930.0) # 15:30 -> p = 0.10
	check(tar.get_stage() == &"DAMP" and tar.get_phase() == &"SILENT_SEEP",
		"15:30 -> stage=DAMP, phase=SILENT_SEEP")

	tar.set_elapsed_seconds(1050.0) # 17:30 -> p = 0.50
	check(tar.get_stage() == &"DAMP" and tar.get_phase() == &"POWER_FLICKER",
		"17:30 -> stage=DAMP, phase=POWER_FLICKER")

	tar.set_elapsed_seconds(1095.0) # 18:15 -> p = 0.65
	var h_rising := tar.current_tar_height
	check(tar.get_stage() == &"RISING" and tar.get_phase() == &"LIGHT_RETREAT" and h_rising > 0.03,
		"18:15 -> stage=RISING, phase=LIGHT_RETREAT (h=%.3fm)" % h_rising)

	tar.set_elapsed_seconds(1125.0) # 18:45 -> p = 0.75
	check(tar.get_stage() == &"RISING" and tar.get_phase() == &"MODE_A_SURGE" and tar.current_tar_height >= tar.config.ankle_height_m,
		"18:45 (Mode A) -> stage=RISING, phase=MODE_A_SURGE (h=%.3fm)" % tar.current_tar_height)

	tar.set_elapsed_seconds(1185.0) # 19:45 -> p = 0.95
	check(tar.get_stage() == &"CRITICAL" and tar.current_tar_height > h_rising,
		"19:45 -> stage=CRITICAL, tar rising sharply (h=%.3fm)" % tar.current_tar_height)

	tar.set_elapsed_seconds(1200.0) # 20:00 -> p = 1.00
	check(tar.get_stage() == &"CRITICAL" and is_equal_approx(tar.current_tar_height, tar.config.submerge_height_m),
		"20:00 -> stage=CRITICAL, tar reaches submerge_height_m (%.2fm)" % tar.current_tar_height)

	check(observed_phases.has(&"SILENT_SEEP") and observed_phases.has(&"POWER_FLICKER")
		and observed_phases.has(&"LIGHT_RETREAT") and observed_phases.has(&"MODE_A_SURGE"),
		"phase_changed emitted full Mode A sequence (%s)" % ", ".join(observed_phases.map(func(x): return String(x))))

	# Mode B false calm -> droplets -> surge
	tar.active_mode = TarCycleConfig.TarMode.MODE_B_FALSE_CALM
	tar.set_elapsed_seconds(1125.0) # 18:45 -> p = 0.75
	check(tar.get_stage() == &"RISING" and tar.get_phase() == &"MODE_B_FALSE_CALM" and is_equal_approx(tar.current_tar_height, tar.config.ankle_height_m),
		"18:45 (Mode B) -> stage=RISING, phase=MODE_B_FALSE_CALM holds ankle height")
	tar.set_elapsed_seconds(1165.0) # 19:25 -> p = 0.883
	check(tar.get_stage() == &"RISING" and tar.get_phase() == &"MODE_B_DROPLETS",
		"19:25 (Mode B) -> stage=RISING, phase=MODE_B_DROPLETS")
	tar.set_elapsed_seconds(1176.0) # 19:36 -> p = 0.92
	check(tar.get_stage() == &"CRITICAL" and tar.get_phase() == &"MODE_B_SURGE" and tar.current_tar_height > tar.config.ankle_height_m,
		"19:36 (Mode B) -> stage=CRITICAL, phase=MODE_B_SURGE surges above ankle (h=%.3fm)" % tar.current_tar_height)

	# Clamping check on set_elapsed_seconds
	tar.set_elapsed_seconds(-50.0)
	check(is_equal_approx(tar.elapsed_sec, 0.0), "set_elapsed_seconds clamps negative input to 0.0")
	tar.set_elapsed_seconds(9999.0)
	check(is_equal_approx(tar.elapsed_sec, tar.config.total_cycle_sec), "set_elapsed_seconds clamps overflow to total_cycle_sec")

	level_instance.queue_free()
	await process_frame

	# ── 5. WorldRuleHost global registration: null-safe bindings + initial_tar_elapsed_sec ──
	# 5a. Bare room without tar tags: T-04 stays dormant
	var bare := Node3D.new()
	bare.name = "BareRoomNoTar"
	root.add_child(bare)
	var host_bare := WorldRuleHost.new()
	root.add_child(host_bare)
	host_bare.attach(bare, bare)
	host_bare.set_physics_process(false)
	check(not host_bare.is_awake("T-04") and host_bare.dormant.has("T-04"),
		"level without tar tags keeps GlobalTarCycleRule (T-04) dormant")
	host_bare.queue_free()
	bare.queue_free()

	# 5b. Level with only a TarExclusionVolume + meta initial_tar_elapsed_sec (no materials/plane/particles/player)
	var meta_level := Node3D.new()
	meta_level.name = "MetaOffsetLevel"
	meta_level.set_meta("initial_tar_elapsed_sec", 960.0) # 16:00 -> p = 0.20 (DAMP / SILENT_SEEP)
	var vol := TarExclusionVolume.new()
	vol.name = "AutoExclusion"
	vol.position = Vector3(2.0, 1.0, -3.0)
	vol.box_size = Vector3(4.0, 3.0, 4.0)
	meta_level.add_child(vol)
	root.add_child(meta_level)

	var host_meta := WorldRuleHost.new()
	root.add_child(host_meta)
	host_meta.attach(meta_level, meta_level)
	host_meta.set_physics_process(false)
	var rule_meta := host_meta.system("T-04") as GlobalTarCycleRule
	check(rule_meta != null, "WorldRuleHost wakes T-04 when TarExclusionVolume is present")
	check(rule_meta.whitebox_surface_material == null and rule_meta.tar_plane_node == null and rule_meta.droplet_particles == null,
		"optional visual bindings remain null on minimal level")
	check(is_equal_approx(rule_meta.elapsed_sec, 960.0) and rule_meta.get_stage() == &"DAMP",
		"initial_tar_elapsed_sec metadata sets initial clock to 960s (stage=DAMP)")
	check(rule_meta.get_exclusions().size() == 1 and rule_meta.is_point_excluded(Vector3(2.0, 1.0, -3.0)) and not rule_meta.is_point_excluded(Vector3(10.0, 1.0, -3.0)),
		"WorldRuleHost-managed GlobalTarCycleRule auto-discovers TarExclusionVolume and evaluates containment")

	# Step across critical threshold without materials/plane/particles/player -> must not crash
	host_meta.step(1.0)
	check(is_equal_approx(rule_meta.elapsed_sec, 961.0) and host_meta.fact("tar_stage") == "DAMP",
		"WorldRuleHost.step advances T-04 cleanly and publishes tar_stage fact")
	rule_meta.set_elapsed_seconds(1195.0)
	host_meta.step(5.0)
	check(rule_meta.get_stage() == &"CRITICAL" and host_meta.fact("tar_stage") == "CRITICAL",
		"stepping to CRITICAL with null optional bindings succeeds with zero errors")

	# Capture / restore
	var snap := host_meta.capture()
	rule_meta.set_elapsed_seconds(100.0)
	check(rule_meta.get_stage() == &"NORMAL", "set_elapsed_seconds(100) resets stage to NORMAL")
	host_meta.restore(snap)
	check(is_equal_approx(rule_meta.elapsed_sec, 1200.0) and rule_meta.get_stage() == &"CRITICAL",
		"WorldRuleHost capture/restore round-trips T-04 clock and stage")

	host_meta.queue_free()
	meta_level.queue_free()

	# 5c. Level implementing get_initial_tar_elapsed_sec() method
	var method_level := MethodOffsetLevel.new()
	method_level.name = "MethodOffsetLevel"
	method_level.offset_sec = 1110.0 # 18:30 -> p = 0.70 (RISING)
	var vol2 := TarExclusionVolume.new()
	vol2.name = "MethodExclusion"
	method_level.add_child(vol2)
	root.add_child(method_level)

	var host_method := WorldRuleHost.new()
	root.add_child(host_method)
	host_method.attach(method_level, method_level)
	host_method.set_physics_process(false)
	var rule_method := host_method.system("T-04") as GlobalTarCycleRule
	check(rule_method != null and is_equal_approx(rule_method.elapsed_sec, 1110.0) and rule_method.get_stage() == &"RISING",
		"get_initial_tar_elapsed_sec() method sets initial clock to 1110s (stage=RISING)")

	host_method.queue_free()
	method_level.queue_free()
	await process_frame

	print("global tar cycle e2e: %s (%d failed)" % ["OK" if failed == 0 else "FAILED", failed])
	quit(1 if failed > 0 else 0)
