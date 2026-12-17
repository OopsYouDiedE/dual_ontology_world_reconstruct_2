extends SceneTree
## Headless integration test for SA-07 Playable Whitebox Ecological Creature Prototypes:
## PaperMoth, PipeCrawler, and LanternSlug.

const CreatureBaseScript := preload("res://gameplay/creatures/EcologyCreatureBase.gd")
const PaperMothScript := preload("res://gameplay/creatures/paper_moth/PaperMoth.gd")
const PipeCrawlerScript := preload("res://gameplay/creatures/pipe_crawler/PipeCrawler.gd")
const LanternSlugScript := preload("res://gameplay/creatures/lantern_slug/LanternSlug.gd")

const PAPER_MOTH_SCENE := preload("res://gameplay/creatures/paper_moth/PaperMoth.tscn")
const PIPE_CRAWLER_SCENE := preload("res://gameplay/creatures/pipe_crawler/PipeCrawler.tscn")
const LANTERN_SLUG_SCENE := preload("res://gameplay/creatures/lantern_slug/LanternSlug.tscn")


class MockEcologyWorld extends Node:
	var sounds: Array[Dictionary] = []
	var lights: Array[Dictionary] = []
	var foods: Array[Dictionary] = []
	var shelters: Array[Dictionary] = []
	var threats: Array[Dictionary] = []

	func emit_sound(pos: Vector3, radius: float, intensity: float, source: Node = null) -> void:
		sounds.append({"pos": pos, "radius": radius, "intensity": intensity, "source": source})

	func register_light(pos: Vector3, radius: float, energy: float, source: Node = null) -> void:
		lights.append({"pos": pos, "radius": radius, "energy": energy, "source": source})

	func register_food(node: Node, nutrition: float, pos: Vector3) -> void:
		foods.append({"node": node, "nutrition": nutrition, "pos": pos})

	func register_shelter(pos: Vector3, radius: float, id: String = "") -> void:
		shelters.append({"pos": pos, "radius": radius, "id": id})

	func register_threat(pos: Vector3, radius: float, severity: float, source: Node = null) -> void:
		threats.append({"pos": pos, "radius": radius, "severity": severity, "source": source})

	func clear_all() -> void:
		sounds.clear()
		lights.clear()
		foods.clear()
		shelters.clear()
		threats.clear()

	func query_stimuli(pos: Vector3, sense_radius: float) -> Dictionary:
		var out := {"sounds": [], "lights": [], "foods": [], "shelters": [], "threats": []}
		for key in out.keys():
			var src: Array = get(key)
			for item in src:
				var p: Vector3 = item.get("pos", Vector3.ZERO)
				var extra_r: float = float(item.get("radius", 0.0))
				if pos.distance_to(p) <= sense_radius + extra_r:
					out[key].append(item)
		return out


var _failures: PackedStringArray = []


func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures.append(label)
		push_error("FAIL: " + label)


func _step_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	await process_frame

	var arena := Node3D.new()
	arena.name = "EcologyTestArena"
	get_root().add_child(arena)

	# Ground floor collider so grounded creatures have a physical surface.
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var floor_col := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(60.0, 1.0, 60.0)
	floor_col.shape = floor_box
	floor_col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)
	arena.add_child(floor_body)

	var mock_world := MockEcologyWorld.new()
	arena.add_child(mock_world)

	await physics_frame

	# ── 1. PaperMoth: phototaxis, paper foraging, loud sound scatter ──────────
	var moth := PAPER_MOTH_SCENE.instantiate() as PaperMothScript
	_check(moth != null, "PaperMoth.tscn instantiates PaperMoth")
	moth.auto_discover_scene_nodes = false
	moth.set_ecology_world(mock_world)
	arena.add_child(moth)
	moth.global_position = Vector3(0.0, 1.6, 0.0)

	# 1a. Phototaxis toward active light via duck-typed EcologyWorldState
	var light_pos := Vector3(6.0, 1.8, 0.0)
	mock_world.register_light(light_pos, 10.0, 1.8)
	var dist_before_light: float = moth.global_position.distance_to(light_pos)
	await _step_physics(75)
	var dist_after_light: float = moth.global_position.distance_to(light_pos)
	_check(moth.current_state == &"seek_light", "PaperMoth enters seek_light under active light")
	_check(dist_after_light < dist_before_light - 1.5, "PaperMoth flies closer to active light")

	# 1b. Paper bundle foraging when light is removed
	mock_world.clear_all()
	var paper_pos := Vector3(-4.0, 0.4, 2.0)
	mock_world.register_food(null, 1.0, paper_pos)
	var dist_before_paper: float = moth.global_position.distance_to(paper_pos)
	await _step_physics(75)
	_check(moth.current_state == &"forage_paper", "PaperMoth enters forage_paper when drawn to paper bundle")
	_check(moth.global_position.distance_to(paper_pos) < dist_before_paper - 1.0, "PaperMoth moves toward paper bundle")

	# 1c. Loud impact sound (intensity > 0.6) scatters PaperMoth away
	var bang_pos: Vector3 = moth.global_position + Vector3(0.8, 0.0, 0.0)
	mock_world.emit_sound(bang_pos, 12.0, 0.85)
	await _step_physics(60)
	_check(moth.current_state == &"scatter", "PaperMoth enters scatter on loud impact (intensity > 0.6)")
	_check(moth.global_position.distance_to(bang_pos) > 3.0, "PaperMoth flees away from loud impact source")

	# Pause PaperMoth movement while using it as stationary prey for PipeCrawler test
	moth.set_physics_process(false)

	# ── 2. PipeCrawler: hunts PaperMoth, investigates sound, retreats on light/threat ─
	mock_world.clear_all()
	var crawler := PIPE_CRAWLER_SCENE.instantiate() as PipeCrawlerScript
	_check(crawler != null, "PipeCrawler.tscn instantiates PipeCrawler")
	crawler.auto_discover_scene_nodes = false
	crawler.set_ecology_world(mock_world)
	arena.add_child(crawler)
	crawler.global_position = Vector3(0.0, 0.05, 0.0)
	moth.global_position = Vector3(0.0, 1.2, -7.0)

	# 2a. Predator hunts PaperMoth prey
	var hunt_dist_before: float = crawler.global_position.distance_to(moth.global_position)
	await _step_physics(60)
	_check(crawler.current_state == &"hunt_prey", "PipeCrawler hunts nearby PaperMoth")
	_check(crawler.global_position.distance_to(moth.global_position) < hunt_dist_before - 1.5, "PipeCrawler closes distance on PaperMoth")

	# Verify multi-segment procedural spine remains finite
	var segs: Array[Vector3] = crawler.get_segment_world_positions()
	_check(segs.size() == PipeCrawlerScript.SEGMENT_COUNT, "PipeCrawler maintains 4 procedural spine segments")
	for s in segs:
		_check(s.is_finite(), "PipeCrawler spine segment transform is finite")

	# 2b. Sound impulse investigation (remove prey out of sense_radius first)
	moth.global_position = Vector3(50.0, 1.5, 50.0)
	crawler.global_position = Vector3(0.0, 0.05, 0.0)
	crawler.velocity = Vector3.ZERO
	var throw_sound_pos := Vector3(5.0, 0.2, 0.0)
	# Also verify standalone local fallback queue (no ecology_world) works cleanly!
	crawler.set_ecology_world(null)
	crawler.notify_sound(throw_sound_pos, 10.0, 0.50)
	var sound_dist_before: float = crawler.global_position.distance_to(throw_sound_pos)
	await _step_physics(60)
	_check(crawler.current_state == &"investigate_sound", "PipeCrawler investigates thrown-object sound via fallback queue")
	_check(crawler.global_position.distance_to(throw_sound_pos) < sound_dist_before - 1.0, "PipeCrawler moves toward thrown-object sound")

	# 2c. Weak-protagonist counterplay: strong direct light forces retreat to shelter
	crawler.set_ecology_world(mock_world)
	var shelter_pos := Vector3(-8.0, 0.0, 0.0)
	mock_world.register_shelter(shelter_pos, 2.5, "pipe_alcove")
	mock_world.register_light(crawler.global_position + Vector3(1.5, 0.5, 0.0), 8.0, 2.4)
	var shelter_dist_before: float = crawler.global_position.distance_to(shelter_pos)
	await _step_physics(75)
	_check(crawler.current_state == &"retreat_shelter", "PipeCrawler retreats to shelter under strong direct light")
	_check(crawler.global_position.distance_to(shelter_pos) < shelter_dist_before - 2.0, "PipeCrawler moves toward shelter during retreat")

	crawler.set_physics_process(false)

	# ── 3. LanternSlug: 14.0 kg mass, 1.05 buoyancy, calm-player curiosity, shell curl ─
	mock_world.clear_all()
	var slug := LANTERN_SLUG_SCENE.instantiate() as LanternSlugScript
	_check(slug != null, "LanternSlug.tscn instantiates LanternSlug")
	slug.auto_discover_scene_nodes = false
	arena.add_child(slug)
	slug.global_position = Vector3(0.0, 0.05, 4.0)

	_check(is_equal_approx(slug.mass_kg, 14.0), "LanternSlug mass_kg == 14.0")
	_check(is_equal_approx(slug.buoyancy_factor, 1.05), "LanternSlug buoyancy_factor == 1.05")

	# 3a. Calm player curiosity
	var calm_player := Node3D.new()
	arena.add_child(calm_player)
	calm_player.global_position = Vector3(4.5, 0.0, 4.0)
	slug.set_observed_player(calm_player, 1.0)
	var slug_dist_before: float = slug.global_position.distance_to(calm_player.global_position)
	await _step_physics(75)
	_check(slug.current_state == &"approach_calm_player", "LanternSlug approaches calm player out of curiosity")
	_check(slug.global_position.distance_to(calm_player.global_position) < slug_dist_before - 0.5, "LanternSlug moves closer to calm player")

	# 3b. Amphibious buoyancy (floats upward when submerged below water_surface_y)
	slug.set_observed_player(null, 0.0)
	slug.global_position = Vector3(0.0, 1.0, 4.0)
	slug.velocity = Vector3.ZERO
	slug.set_water_context(true, 2.4)
	var y_before: float = slug.global_position.y
	await _step_physics(60)
	_check(slug.current_state == &"swim", "LanternSlug enters swim state in water")
	_check(slug.global_position.y > y_before + 0.2, "LanternSlug floats upward with buoyancy_factor = 1.05")
	slug.set_water_context(false)

	# 3c. Armored shell curl on physical impact -> 14.0 kg living counterweight
	slug.apply_physical_impact(18.0, slug.global_position, null)
	await _step_physics(18)
	_check(slug.is_curled, "LanternSlug curls into armored shell on impact")
	_check(slug.current_state == &"curled_shell", "LanternSlug state is curled_shell")
	_check(is_equal_approx(slug.get_effective_counterweight_mass_kg(), 14.0), "LanternSlug curled counterweight mass == 14.0 kg")
	_check(Vector2(slug.velocity.x, slug.velocity.z).length() < 0.2, "LanternSlug damps horizontal motion while curled")

	# Clean teardown
	arena.queue_free()
	await process_frame

	if _failures.is_empty():
		print("PASS ecology_creatures_test (PaperMoth, PipeCrawler, LanternSlug)")
		quit(0)
	else:
		print("FAIL ecology_creatures_test failures=", _failures.size(), " -> ", _failures)
		quit(1)
