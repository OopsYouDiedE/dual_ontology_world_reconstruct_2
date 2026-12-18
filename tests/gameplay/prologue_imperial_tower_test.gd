extends SceneTree
## Headless automated verification suite for PrologueImperialTower.tscn (Godot 4.8).
## Validates:
##  1. All 12 architectural anchor instances + 2 character rigs (DetectiveRig, QuerRig) load cleanly.
##  2. All 6 narrative beat Area3D triggers + 4 MemoryFadeBoundaryZone Area3D volumes exist.
##  3. MemoryFadeBoundary.gdshader loads and compiles cleanly.
##  4. After 2 physics frames, downward PhysicsRayQueryParameters3D probes across all 7
##     spine waypoints hit solid floor trimesh collisions within < 0.5m of SCENE_SPEC.md heights.

const SCENE_PATH := "res://levels/prologue_imperial_tower/PrologueImperialTower.tscn"
const SHADER_PATH := "res://levels/prologue_imperial_tower/MemoryFadeBoundary.gdshader"

const EXPECTED_ARCH_NODES: PackedStringArray = [
	"BackAlleyBaokan",
	"SteppedAlleyKit",
	"S2SwitchbackStairs",
	"OverpassBridge",
	"CliffBoardwalk",
	"KuixingPlaza",
	"BaixiangSkybridge",
	"S7CornerTeaPlaza",
	"ArchwayGate",
	"ImperialAvenueKit",
	"PressPavilion",
	"CeremonialBridge",
	"ImperialTower",
	"WingedAirship_Hero",
	"MemoryFade_WingedAirship_Distant",
]

const EXPECTED_CHAR_NODES: PackedStringArray = [
	"DetectiveRig",
	"QuerRig",
]

const EXPECTED_BEAT_IDS: PackedStringArray = [
	"beat_s1_window_ledge",
	"beat_s2_teahouse_switchback",
	"beat_s3_overpass_center",
	"beat_s4_cliff_overlook",
	"beat_s5_kuixing_compass",
	"beat_s6_baixiang_balcony",
	"beat_s7_tea_plaza_stove",
	"beat_s8_press_pavilion",
	"beat_s9_ceremonial_bridge",
	"beat_s10_tower_forecourt",
]

const EXPECTED_FADE_ZONES: PackedStringArray = [
	"MemoryFadeBoundaryZone_NW",
	"MemoryFadeBoundaryZone_NE",
	"MemoryFadeBoundaryZone_SW",
	"MemoryFadeBoundaryZone_SE",
]

## 7 spine floor raycast checkpoints (from_y placed cleanly below roofs/arches, tolerance < 0.5m)
const FLOOR_RAYCAST_PROBES: Array[Dictionary] = [
	{"label": "S1_AlleyStart", "x": 0.0, "z": -3.0, "from_y": 1.6, "to_y": -2.0, "expected_y": 0.12},
	{"label": "S1_MidWindowLedge", "x": 0.0, "z": -19.5, "from_y": 4.2, "to_y": 0.0, "expected_y": 2.19},
	{"label": "S2_SwitchbackTop", "x": -14.0, "z": -8.0, "from_y": 8.2, "to_y": 4.0, "expected_y": 6.60},
	{"label": "S3_OverpassCenter", "x": 1.0, "z": -8.0, "from_y": 8.5, "to_y": 5.0, "expected_y": 6.90},
	{"label": "S4_CliffOverlook", "x": 14.8, "z": -18.8, "from_y": 11.0, "to_y": 7.0, "expected_y": 9.00},
	{"label": "S5_KuixingCompass", "x": 36.0, "z": -44.0, "from_y": 14.0, "to_y": 10.0, "expected_y": 12.00},
	{"label": "S6_BaixiangBalcony", "x": 56.5, "z": -40.0, "from_y": 18.8, "to_y": 14.5, "expected_y": 16.80},
	{"label": "S8_UpperImperialAvenue", "x": 101.0, "z": -36.0, "from_y": 20.0, "to_y": 15.5, "expected_y": 18.00},
	{"label": "S9_CeremonialBridgeMid", "x": 146.0, "z": -36.0, "from_y": 21.5, "to_y": 16.5, "expected_y": 19.00},
	{"label": "S10_ImperialTowerForecourt", "x": 204.0, "z": -36.0, "from_y": 23.5, "to_y": 19.0, "expected_y": 21.20},
]

const HEIGHT_TOLERANCE_M := 0.5

var _failures: PackedStringArray = PackedStringArray()
var _physical_beats: Array[String] = []
var _physical_fades: Array[String] = []


func _initialize() -> void:
	call_deferred("_run_suite")


func _fail(msg: String) -> void:
	_failures.append(msg)
	push_error("[FAIL] " + msg)
	print("[FAIL] " + msg)


func _pass(msg: String) -> void:
	print("[PASS] " + msg)


func _run_suite() -> void:
	# 1. Verify MemoryFadeBoundary.gdshader loads cleanly
	if not ResourceLoader.exists(SHADER_PATH):
		_fail("Shader missing: " + SHADER_PATH)
	else:
		var shader := load(SHADER_PATH) as Shader
		if shader == null or shader.code.is_empty():
			_fail("Shader failed to load or empty code: " + SHADER_PATH)
		else:
			_pass("MemoryFadeBoundary.gdshader loaded (%d bytes)" % shader.code.length())

	# 2. Load and instantiate PrologueImperialTower.tscn
	if not ResourceLoader.exists(SCENE_PATH):
		_fail("Scene missing: " + SCENE_PATH)
		quit(1)
		return

	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		_fail("Failed to load PackedScene: " + SCENE_PATH)
		quit(1)
		return

	var level := packed.instantiate() as Node3D
	if level == null:
		_fail("Failed to instantiate PrologueImperialTower as Node3D")
		quit(1)
		return

	level.connect(&"prologue_beat_reached", _record_physical_beat)
	level.connect(&"memory_boundary_approached", _record_physical_fade)
	root.add_child(level)

	# Wait 2 physics frames so trimesh StaticBody3D shapes register in PhysicsServer3D
	await physics_frame
	await physics_frame

	# 3. Assert 12 architecture anchor nodes exist and are non-empty
	var arch_container := level.get_node_or_null("Architecture")
	if arch_container == null:
		_fail("Missing Architecture container")
	else:
		for arch_name in EXPECTED_ARCH_NODES:
			var n := arch_container.get_node_or_null(arch_name)
			if n == null:
				_fail("Missing architecture anchor: " + arch_name)
			elif n.get_child_count() == 0:
				_fail("Empty architecture anchor (0 children): " + arch_name)
			else:
				_pass("Architecture anchor loaded: %s (children=%d)" % [arch_name, n.get_child_count()])

	# 4. Assert 2 character rigs exist and are non-empty
	var char_container := level.get_node_or_null("Characters")
	if char_container == null:
		_fail("Missing Characters container")
	else:
		for char_name in EXPECTED_CHAR_NODES:
			var c := char_container.get_node_or_null(char_name)
			if c == null:
				_fail("Missing character rig: " + char_name)
			elif c.get_child_count() == 0:
				_fail("Empty character rig: " + char_name)
			else:
				_pass("Character rig loaded: %s (children=%d)" % [char_name, c.get_child_count()])

	# 5. Assert 6 narrative beat triggers exist
	var beats_root := level.get_node_or_null("PrologueBeatTriggers")
	if beats_root == null:
		_fail("Missing PrologueBeatTriggers container")
	else:
		for beat_id in EXPECTED_BEAT_IDS:
			var area := beats_root.get_node_or_null(beat_id) as Area3D
			if area == null:
				_fail("Missing narrative beat trigger: " + beat_id)
			elif area.collision_mask != 1 << 1:
				_fail("Narrative beat is not on player layer: " + beat_id)
			else:
				_pass("Narrative beat Area3D present: " + beat_id)

	# 6. Assert 4 memory fade boundary zones exist
	var zones_root := level.get_node_or_null("MemoryFadeBoundaryZones")
	if zones_root == null:
		_fail("Missing MemoryFadeBoundaryZones container")
	else:
		for zone_id in EXPECTED_FADE_ZONES:
			var area := zones_root.get_node_or_null(zone_id) as Area3D
			if area == null:
				_fail("Missing MemoryFadeBoundaryZone: " + zone_id)
			elif area.collision_mask != 1 << 1:
				_fail("Memory fade sensor is not on player layer: " + zone_id)
			else:
				_pass("MemoryFadeBoundaryZone Area3D present: " + zone_id)

	# 6b. Assert all MemoryFade_* MeshInstance3D nodes in the level are bound to MemoryFadeBoundary.gdshader
	var mf_meshes: Array[MeshInstance3D] = []
	for child in level.find_children("MemoryFade_*", "MeshInstance3D", true, false):
		mf_meshes.append(child as MeshInstance3D)
	if mf_meshes.is_empty():
		_fail("No MemoryFade_* MeshInstance3D nodes found in level")
	else:
		var bound_ok := 0
		for mi in mf_meshes:
			var smat := mi.material_override as ShaderMaterial
			if smat == null or smat.shader == null or smat.shader.resource_path != SHADER_PATH:
				_fail("MemoryFade node missing MemoryFadeBoundary ShaderMaterial: " + mi.name)
			else:
				bound_ok += 1
		if bound_ok == mf_meshes.size():
			_pass("All %d MemoryFade_* meshes bound to MemoryFadeBoundary.gdshader" % bound_ok)

	# 7. Verify trimesh floor raycasts across all 7 spine waypoints
	var space_state := level.get_world_3d().direct_space_state
	if space_state == null:
		_fail("World3D direct_space_state is null")
	else:
		for probe in FLOOR_RAYCAST_PROBES:
			var label := String(probe["label"])
			var from_pt := Vector3(float(probe["x"]), float(probe["from_y"]), float(probe["z"]))
			var to_pt := Vector3(float(probe["x"]), float(probe["to_y"]), float(probe["z"]))
			var expected_y := float(probe["expected_y"])

			var query := PhysicsRayQueryParameters3D.create(from_pt, to_pt)
			query.collide_with_areas = false
			query.collide_with_bodies = true
			var hit := space_state.intersect_ray(query)
			if hit.is_empty():
				_fail("Floor raycast MISSED at %s (%s -> %s)" % [label, str(from_pt), str(to_pt)])
			else:
				var hit_pos: Vector3 = hit["position"]
				var delta_y := absf(hit_pos.y - expected_y)
				var collider: Object = hit["collider"]
				var collider_name := String(collider.name) if collider is Node else str(collider)
				if delta_y >= HEIGHT_TOLERANCE_M:
					_fail("Floor height mismatch at %s: hit_y=%.3f vs expected=%.3f (err=%.3fm >= %.2fm, collider=%s)" % [
						label, hit_pos.y, expected_y, delta_y, HEIGHT_TOLERANCE_M, collider_name
					])
				else:
					_pass("Floor raycast HIT %s: hit_y=%.3f (expected=%.3f, err=%.3fm, collider=%s)" % [
						label, hit_pos.y, expected_y, delta_y, collider_name
					])

	var veil := level.get_node_or_null("MistLayers/MistLayer_UpperVeil") as MeshInstance3D
	if veil != null and veil.mesh is PlaneMesh and veil.position.x - (veil.mesh as PlaneMesh).size.x * 0.5 > 4.0:
		_pass("Upper basin veil does not cover the low alley spawn")
	else:
		_fail("Upper basin veil covers the low alley spawn")
	if beats_root != null:
		await _check_physical_beats(level, beats_root)
	if zones_root != null:
		await _check_physical_fades(level, zones_root)

	if _failures.is_empty():
		print("=== PROLOGUE IMPERIAL TOWER TEST: ALL CHECKS PASSED ===")
		quit(0)
	else:
		print("=== PROLOGUE IMPERIAL TOWER TEST: FAILED (%d errors) ===" % _failures.size())
		quit(1)


func _record_physical_beat(beat: String) -> void:
	if beat == "airship_first_lookup":
		return
	_physical_beats.append(beat)


func _probe_shape() -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.15
	collider.shape = sphere
	return collider


func _wait_physics() -> void:
	for _i in range(3):
		await physics_frame


func _check_physical_beats(level: Node3D, beats_root: Node) -> void:
	var first := beats_root.get_node_or_null(EXPECTED_BEAT_IDS[0]) as Area3D
	if first == null:
		_fail("Missing first physical cue")
		return
	if not _physical_beats.is_empty():
		_fail("Static architecture consumed narrative cues")
	_physical_beats.clear()
	level.call("reset_beat_triggers")
	var prop := RigidBody3D.new()
	prop.gravity_scale = 0.0
	prop.collision_layer = 1 << 1
	prop.collision_mask = 0
	prop.add_child(_probe_shape())
	prop.position = level.to_local(first.global_position)
	level.add_child(prop)
	await _wait_physics()
	if not _physical_beats.is_empty():
		_fail("RigidBody3D prop consumed narrative cues: " + str(_physical_beats))
	prop.queue_free()
	await physics_frame
	_physical_beats.clear()
	level.call("reset_beat_triggers")
	var actor := CharacterBody3D.new()
	actor.collision_layer = 1 << 1
	actor.collision_mask = 0
	actor.position = Vector3(0, 1000, 0)
	actor.add_child(_probe_shape())
	level.add_child(actor)
	for id in EXPECTED_BEAT_IDS:
		var area := beats_root.get_node_or_null(id) as Area3D
		if area == null:
			continue
		for _pass_index in range(2):
			actor.global_position = area.global_position
			await _wait_physics()
			actor.global_position = Vector3(0, 1000, 0)
			await _wait_physics()
	actor.queue_free()
	if PackedStringArray(_physical_beats) == EXPECTED_BEAT_IDS:
		_pass("Real CharacterBody3D overlaps emitted all six cues exactly once")
	else:
		_fail("Physical cue order/count mismatch: " + str(_physical_beats))

func _record_physical_fade(zone: String, _intensity: float) -> void:
	_physical_fades.append(zone)


func _check_physical_fades(level: Node3D, zones_root: Node) -> void:
	var zone := zones_root.get_node_or_null(EXPECTED_FADE_ZONES[0]) as Area3D
	if zone == null:
		_fail("Missing memory fade physics probe")
		return
	var prop := RigidBody3D.new()
	prop.gravity_scale = 0.0
	prop.collision_layer = 1 << 1
	prop.collision_mask = 0
	prop.add_child(_probe_shape())
	prop.position = level.to_local(zone.global_position)
	level.add_child(prop)
	await _wait_physics()
	if _physical_fades.is_empty():
		_pass("Rigid prop on player layer does not activate memory fade")
	else:
		_fail("Rigid prop activated memory fade: " + str(_physical_fades))
	prop.queue_free()
	await physics_frame
	_physical_fades.clear()
	var actor := CharacterBody3D.new()
	actor.collision_layer = 1 << 1
	actor.collision_mask = 0
	actor.add_child(_probe_shape())
	actor.position = level.to_local(zone.global_position)
	level.add_child(actor)
	await _wait_physics()
	if not _physical_fades.is_empty() and _physical_fades[0] == EXPECTED_FADE_ZONES[0]:
		_pass("Character entering the memory fade receives the correct zone")
	else:
		_fail("Character did not receive the memory fade")
	actor.queue_free()
	await _wait_physics()
	var prior := _physical_fades.size()
	await _wait_physics()
	if _physical_fades.size() == prior:
		_pass("Freed character leaves the memory fade without stale signals")
	else:
		_fail("Memory fade emits for a freed character")
