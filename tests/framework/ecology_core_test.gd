extends SceneTree
## Headless unit & simulation tests for the Rain World-style Ecological Creature Core Engine
## (EcologyWorldState, CreatureGenome, CreatureBrain, ProceduralLimbLocomotion).

const WorldStateScript := preload("res://framework/ecology/EcologyWorldState.gd")
const GenomeScript := preload("res://framework/ecology/CreatureGenome.gd")
const BrainScript := preload("res://framework/ecology/CreatureBrain.gd")
const LocomotionScript := preload("res://framework/ecology/ProceduralLimbLocomotion.gd")

var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("FAIL: ", msg)


func _initialize() -> void:
	_test_world_state_stimuli_and_decay()
	_test_abstract_offscreen_migration()
	_test_genome_relations_and_vision()
	_test_brain_nine_states_and_determinism()
	_test_social_memory_bistable_decay()
	_test_procedural_limb_locomotion_stability()

	if _failures.is_empty():
		print("PASS ecology_core_test: all checks passed (0 failures)")
		quit(0)
	else:
		printerr("FAIL ecology_core_test: %d failure(s)" % _failures.size())
		quit(1)


func _test_world_state_stimuli_and_decay() -> void:
	var ws: WorldStateScript = WorldStateScript.new()
	ws.sound_ttl_sec = 2.0

	ws.emit_sound(Vector3(4.0, 0.0, 0.0), 12.0, 1.0, &"thrown_crate")
	ws.register_light(Vector3(-3.0, 1.5, 0.0), 10.0, 2.0, &"desk_lamp")
	var food_node := Node3D.new()
	ws.register_food(food_node, 0.8, Vector3(2.0, 0.0, 2.0), &"bait_1")
	ws.register_shelter(Vector3(-6.0, 0.0, 0.0), 2.5, &"dark_alcove")

	var q0: Dictionary = ws.query_stimuli(Vector3.ZERO, 15.0)
	_assert(q0["sounds"].size() == 1, "Expected 1 sound in query_stimuli")
	_assert(q0["lights"].size() == 1, "Expected 1 light in query_stimuli")
	_assert(q0["foods"].size() == 1, "Expected 1 food in query_stimuli")
	_assert(q0["shelters"].size() == 1, "Expected 1 shelter in query_stimuli")
	var eff0: float = float(q0["sounds"][0]["effective_intensity"])
	_assert(eff0 > 0.5 and eff0 < 1.0, "Sound should attenuate with distance (got %f)" % eff0)
	_assert(float(q0["ambient_light"]) > 0.5, "Ambient light should accumulate from nearby light")

	# Exclude self source_id check
	var q_excl: Dictionary = ws.query_stimuli(Vector3.ZERO, 15.0, &"thrown_crate")
	_assert(q_excl["sounds"].is_empty(), "Sound emitted by excluded source_id should be filtered out")

	# Decay halfway
	ws.step_world(1.0)
	var q1: Dictionary = ws.query_stimuli(Vector3.ZERO, 15.0)
	_assert(q1["sounds"].size() == 1, "Sound should persist at half TTL")
	_assert(float(q1["sounds"][0]["effective_intensity"]) < eff0, "Sound intensity should decay over time")

	# Decay past TTL
	ws.step_world(1.1)
	var q2: Dictionary = ws.query_stimuli(Vector3.ZERO, 15.0)
	_assert(q2["sounds"].is_empty(), "Sound should expire after TTL")

	food_node.free()
	ws.free()


func _test_abstract_offscreen_migration() -> void:
	var ws: WorldStateScript = WorldStateScript.new()
	ws.register_zone(&"alley", [&"courtyard", &"sealed_vault"], {"light_level": 0.5, "food_density": 0.4})
	ws.register_zone(&"courtyard", [&"alley"], {"light_level": 0.6, "food_density": 0.8})
	ws.register_zone(&"sealed_vault", [&"alley"], {"light_level": 0.1, "food_density": 1.0, "banned_species": [&"paper_moth"]})

	# Prey and predator share alley -> prey should migrate to open courtyard (not banned sealed_vault)
	ws.register_abstract_entity(&"moth_1", &"paper_moth", &"alley", {
		"light_preference": 0.8,
		"predator_species": [&"pipe_crawler"],
	})
	ws.register_abstract_entity(&"crawler_1", &"pipe_crawler", &"alley", {
		"light_preference": -0.6,
		"prey_species": [&"paper_moth"],
	})

	var moved: Array[Dictionary] = ws.tick_abstract_migration(2.0)
	var moth_state: Dictionary = ws.get_abstract_entity(&"moth_1")
	_assert(moth_state.get("zone_id", &"") == &"courtyard", "Prey should migrate away from predator into open courtyard")
	_assert(not moved.is_empty(), "Expected at least one abstract migration event")

	# Close edges on a fresh 2-zone graph -> entity must stay blocked in its zone.
	var ws_blocked: WorldStateScript = WorldStateScript.new()
	ws_blocked.register_zone(&"room_a", [&"room_b"], {"light_level": 0.1, "food_density": 0.1})
	ws_blocked.register_zone(&"room_b", [&"room_a"], {"light_level": 0.9, "food_density": 1.0})
	ws_blocked.set_zone_edge_passable(&"room_a", &"room_b", false)
	ws_blocked.register_abstract_entity(&"moth_blocked", &"paper_moth", &"room_a", {"light_preference": 0.9})
	ws_blocked.tick_abstract_migration(2.0)
	var blocked_state: Dictionary = ws_blocked.get_abstract_entity(&"moth_blocked")
	_assert(blocked_state.get("zone_id", &"") == &"room_a", "Closed edge must block off-screen migration")

	ws_blocked.free()
	ws.free()


func _test_genome_relations_and_vision() -> void:
	var g: GenomeScript = GenomeScript.new()
	g.species_id = &"pipe_crawler"
	g.sight_range = 12.0
	g.sight_cone_deg = 90.0
	g.peripheral_range = 2.0
	g.predator_tags = PackedStringArray(["kiln_back"])
	g.prey_tags = PackedStringArray(["paper_moth"])
	g.inter_species_relations = {&"lantern_slug": {"type": GenomeScript.Relation.COMPETE, "intensity": 0.6}}

	_assert(g.validate(), "Valid genome should pass validate()")
	_assert(g.get_relation(&"kiln_back") == GenomeScript.Relation.FLEE, "Predator tag should resolve to FLEE")
	_assert(g.get_relation(&"paper_moth") == GenomeScript.Relation.HUNT, "Prey tag should resolve to HUNT")
	_assert(g.get_relation(&"lantern_slug") == GenomeScript.Relation.COMPETE, "Explicit matrix relation should resolve to COMPETE")
	_assert(is_equal_approx(g.get_relation_intensity(&"lantern_slug"), 0.6), "Explicit relation intensity should be 0.6")
	_assert(g.is_within_sight_cone(Vector3.ZERO, Vector3.FORWARD, Vector3(0.0, 0.0, -5.0)), "Point ahead should be visible")
	_assert(not g.is_within_sight_cone(Vector3.ZERO, Vector3.FORWARD, Vector3(0.0, 0.0, 8.0)), "Point behind outside peripheral should not be visible")


func _test_brain_nine_states_and_determinism() -> void:
	var g: GenomeScript = GenomeScript.new()
	g.species_id = &"pipe_crawler"
	g.sight_range = 15.0
	g.sight_cone_deg = 120.0
	g.hearing_threshold = 0.25
	g.light_aversion = 0.8
	g.light_glare_threshold = 1.5
	g.predator_tags = PackedStringArray(["kiln_back"])
	g.prey_tags = PackedStringArray(["paper_moth"])
	g.can_curl_defense = true
	g.curl_impact_threshold = 0.5

	# 1. ROAM (empty perception, full energy)
	var m_roam: Dictionary = BrainScript.create_memory(Vector3.ZERO, 42)
	var r_roam: Dictionary = BrainScript.step_brain(0.1, g, {"self_pos": Vector3.ZERO}, m_roam)
	_assert(r_roam["state"] == BrainScript.STATE_ROAM, "Empty world should yield ROAM, got %s" % str(r_roam["state"]))

	# Determinism check
	var m_roam2: Dictionary = BrainScript.create_memory(Vector3.ZERO, 42)
	var r_roam2: Dictionary = BrainScript.step_brain(0.1, g, {"self_pos": Vector3.ZERO}, m_roam2)
	_assert(r_roam["state"] == r_roam2["state"] and r_roam["target_pos"] == r_roam2["target_pos"], "CreatureBrain must be strictly deterministic")

	# 2. PERCH_REST (low energy, no stimuli)
	var m_rest: Dictionary = BrainScript.create_memory(Vector3.ZERO, 7)
	m_rest["energy"] = 0.1
	var r_rest: Dictionary = BrainScript.step_brain(0.1, g, {"self_pos": Vector3.ZERO}, m_rest)
	_assert(r_rest["state"] == BrainScript.STATE_PERCH_REST, "Low energy should yield PERCH_REST, got %s" % str(r_rest["state"]))

	# 3. FORAGE (food nearby)
	var m_forage: Dictionary = BrainScript.create_memory(Vector3.ZERO, 7)
	m_forage["hunger"] = 0.7
	var r_forage: Dictionary = BrainScript.step_brain(0.1, g, {
		"self_pos": Vector3.ZERO,
		"foods": [{"id": "bait_1", "pos": Vector3(3.0, 0.0, 0.0), "nutrition": 0.9}],
	}, m_forage)
	_assert(r_forage["state"] == BrainScript.STATE_FORAGE, "Food nearby when hungry should yield FORAGE, got %s" % str(r_forage["state"]))

	# 4. INVESTIGATE_SOUND (loud impact sound)
	var m_snd: Dictionary = BrainScript.create_memory(Vector3.ZERO, 7)
	var r_snd: Dictionary = BrainScript.step_brain(0.1, g, {
		"self_pos": Vector3.ZERO,
		"sounds": [{"id": "snd_1", "pos": Vector3(5.0, 0.0, -2.0), "effective_intensity": 0.85}],
	}, m_snd)
	_assert(r_snd["state"] == BrainScript.STATE_INVESTIGATE_SOUND, "Loud sound should yield INVESTIGATE_SOUND, got %s" % str(r_snd["state"]))
	_assert(r_snd["target_pos"] == Vector3(5.0, 0.0, -2.0), "INVESTIGATE_SOUND must target sound origin")

	# 5. STALK_PREY (prey at long range)
	var m_stalk: Dictionary = BrainScript.create_memory(Vector3.ZERO, 7)
	m_stalk["hunger"] = 0.65
	var r_stalk: Dictionary = BrainScript.step_brain(0.1, g, {
		"self_pos": Vector3.ZERO,
		"self_forward": Vector3.FORWARD,
		"creatures": [{"id": "moth_1", "species_id": &"paper_moth", "pos": Vector3(0.0, 0.0, -10.0), "velocity": Vector3(1.0, 0.0, 0.0)}],
	}, m_stalk)
	_assert(r_stalk["state"] == BrainScript.STATE_STALK_PREY, "Distant prey should yield STALK_PREY, got %s" % str(r_stalk["state"]))

	# 6. PURSUE (prey at close range)
	var m_pursue: Dictionary = BrainScript.create_memory(Vector3.ZERO, 7)
	m_pursue["hunger"] = 0.65
	var r_pursue: Dictionary = BrainScript.step_brain(0.1, g, {
		"self_pos": Vector3.ZERO,
		"self_forward": Vector3.FORWARD,
		"creatures": [{"id": "moth_1", "species_id": &"paper_moth", "pos": Vector3(0.0, 0.0, -3.0), "velocity": Vector3(1.0, 0.0, 0.0)}],
	}, m_pursue)
	_assert(r_pursue["state"] == BrainScript.STATE_PURSUE, "Close prey should yield PURSUE, got %s" % str(r_pursue["state"]))

	# 7. FLEE_THREAT (predator nearby, no shelter)
	var m_flee: Dictionary = BrainScript.create_memory(Vector3.ZERO, 7)
	var r_flee: Dictionary = BrainScript.step_brain(0.1, g, {
		"self_pos": Vector3.ZERO,
		"self_forward": Vector3.FORWARD,
		"creatures": [{"id": "kiln_1", "species_id": &"kiln_back", "pos": Vector3(0.0, 0.0, -4.0), "velocity": Vector3.ZERO}],
	}, m_flee)
	_assert(r_flee["state"] == BrainScript.STATE_FLEE_THREAT, "Predator nearby should yield FLEE_THREAT, got %s" % str(r_flee["state"]))

	# 8. SHELTER (aversive light + shelter available)
	var m_sh: Dictionary = BrainScript.create_memory(Vector3.ZERO, 7)
	var r_sh: Dictionary = BrainScript.step_brain(0.1, g, {
		"self_pos": Vector3.ZERO,
		"ambient_light": 1.8,
		"lights": [{"id": "lamp_1", "pos": Vector3(2.0, 1.0, 0.0), "effective_energy": 1.8}],
		"shelters": [{"id": "dark_pipe", "pos": Vector3(-5.0, 0.0, 0.0), "radius": 2.0}],
	}, m_sh)
	_assert(r_sh["state"] == BrainScript.STATE_SHELTER, "Aversive light with shelter should yield SHELTER, got %s" % str(r_sh["state"]))

	# 9. CURLED_DEFENSE (impact exceeds curl threshold)
	var m_curl: Dictionary = BrainScript.create_memory(Vector3.ZERO, 7)
	var r_curl: Dictionary = BrainScript.step_brain(0.1, g, {
		"self_pos": Vector3.ZERO,
		"impact_intensity": 0.9,
	}, m_curl)
	_assert(r_curl["state"] == BrainScript.STATE_CURLED_DEFENSE, "Strong impact on curl-capable creature should yield CURLED_DEFENSE, got %s" % str(r_curl["state"]))


func _test_social_memory_bistable_decay() -> void:
	var g: GenomeScript = GenomeScript.new()
	g.fear_decay = 0.2
	g.memory_lock_threshold = 0.5
	var mem: Dictionary = BrainScript.create_memory()
	BrainScript.update_social_memory(mem, "weak_foe", g, 0.30, 0.0, 0.0, Vector3.ZERO)
	BrainScript.update_social_memory(mem, "nemesis", g, 0.80, 0.0, 0.0, Vector3.ZERO)

	BrainScript.decay_social_memory(mem, g, 1.0)
	var rels: Dictionary = mem["relations"]
	_assert(float(rels["weak_foe"]["fear"]) < 0.25, "Weak fear below lock threshold should decay")
	_assert(float(rels["nemesis"]["fear"]) >= 0.75, "Strong fear above lock threshold must not decay")


func _test_procedural_limb_locomotion_stability() -> void:
	var loco: LocomotionScript = LocomotionScript.new()
	loco.setup_spine(6, 0.4, Vector3.ZERO, Vector3.FORWARD)
	loco.setup_quadruped(0.45, 0.25)

	var floor_fn := func(p: Vector3) -> Vector3:
		return Vector3(p.x, sin(p.x * 0.5) * 0.3, p.z)

	var stepped_at_least_once := false
	var head := Vector3.ZERO
	for step_i in 120:
		var angle := float(step_i) * 0.08
		var dir := Vector3(sin(angle), 0.0, -cos(angle)).normalized()
		head += dir * 0.08
		head.y = sin(head.x * 0.5) * 0.3 + 0.35
		var res: Dictionary = loco.step(1.0 / 60.0, head, dir, floor_fn)
		_assert(bool(res["all_finite"]), "All segment transforms must remain finite at tick %d" % step_i)
		var xfs: Array = res["segment_transforms"]
		_assert(xfs.size() == 6, "Expected 6 segment transforms")
		for xf in xfs:
			_assert(LocomotionScript.is_transform_finite(xf), "Segment Transform3D must be finite")
		if int(res["grounded_count"]) < 4:
			stepped_at_least_once = true

	_assert(stepped_at_least_once, "Procedural gait should lift feet during locomotion")

	# Stress test: zero delta, large delta, and coincident spine points must not produce NaN.
	for i in loco.positions.size():
		loco.positions[i] = head
		loco.prev_positions[i] = head
	var stress_zero: Dictionary = loco.step(0.0, head, Vector3.FORWARD, floor_fn)
	var stress_big: Dictionary = loco.step(0.5, head + Vector3(0.0, 2.0, -1.0), Vector3.UP, floor_fn)
	_assert(bool(stress_zero["all_finite"]), "Zero-delta coincident stress must stay finite")
	_assert(bool(stress_big["all_finite"]), "Large-delta collinear-up stress must stay finite")
