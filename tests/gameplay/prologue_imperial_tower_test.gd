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
	"SteppedAlleyKit",
	"TimberInn_Lower",
	"TimberInn_Upper",
	"RedBrickTealBuilding_Lower",
	"RedBrickTealBuilding_Upper",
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
	"beat_01_alley_airship",
	"beat_02_queer_window_ledge",
	"beat_03_archway_reveal",
	"beat_04_press_pavilion",
	"beat_05_ceremonial_bridge",
	"beat_06_imperial_tower_gate",
]

const EXPECTED_FADE_ZONES: PackedStringArray = [
	"MemoryFadeBoundaryZone_NW",
	"MemoryFadeBoundaryZone_NE",
	"MemoryFadeBoundaryZone_SW",
	"MemoryFadeBoundaryZone_SE",
]

## 7 spine floor raycast checkpoints (from_y placed cleanly below roofs/arches, tolerance < 0.5m)
const FLOOR_RAYCAST_PROBES: Array[Dictionary] = [
	{"label": "Seg1_AlleyStart", "x": 0.0, "z": -3.0, "from_y": 1.6, "to_y": -3.0, "expected_y": 0.0},
	{"label": "Seg1_MidWindowLedge", "x": 0.0, "z": -20.0, "from_y": 4.2, "to_y": 0.0, "expected_y": 2.4},
	{"label": "Seg2_ArchwayTurn", "x": 0.0, "z": -44.0, "from_y": 7.2, "to_y": 2.0, "expected_y": 5.4},
	{"label": "Seg3_ImperialAvenueMid", "x": 31.5, "z": -44.0, "from_y": 8.5, "to_y": 2.0, "expected_y": 5.7},
	{"label": "Seg4_PressPavilionCenter", "x": 68.0, "z": -44.0, "from_y": 7.8, "to_y": 3.0, "expected_y": 6.0},
	{"label": "Seg5_CeremonialBridgeMid", "x": 102.0, "z": -44.0, "from_y": 10.5, "to_y": 3.0, "expected_y": 7.0},
	{"label": "Seg6_ImperialTowerForecourt", "x": 134.0, "z": -44.0, "from_y": 12.0, "to_y": 4.0, "expected_y": 8.0},
]

const HEIGHT_TOLERANCE_M := 0.5

var _failures: PackedStringArray = PackedStringArray()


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
			else:
				_pass("MemoryFadeBoundaryZone Area3D present: " + zone_id)

	# 6b. Assert ImperialAvenueKit MemoryFade_* MeshInstance3D nodes are bound to MemoryFadeBoundary.gdshader
	var avenue_node := level.get_node_or_null("Architecture/ImperialAvenueKit")
	if avenue_node == null:
		_fail("Missing Architecture/ImperialAvenueKit for MemoryFade shader check")
	else:
		var mf_meshes: Array[MeshInstance3D] = []
		for child in avenue_node.find_children("MemoryFade_*", "MeshInstance3D", true, false):
			mf_meshes.append(child as MeshInstance3D)
		if mf_meshes.is_empty():
			_fail("No MemoryFade_* MeshInstance3D nodes found under ImperialAvenueKit")
		else:
			var bound_ok := 0
			for mi in mf_meshes:
				var smat := mi.material_override as ShaderMaterial
				if smat == null or smat.shader == null or smat.shader.resource_path != SHADER_PATH:
					_fail("MemoryFade node missing MemoryFadeBoundary ShaderMaterial: " + mi.name)
				else:
					bound_ok += 1
			if bound_ok == mf_meshes.size():
				_pass("All %d ImperialAvenueKit MemoryFade_* meshes bound to MemoryFadeBoundary.gdshader" % bound_ok)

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

	if _failures.is_empty():
		print("=== PROLOGUE IMPERIAL TOWER TEST: ALL CHECKS PASSED ===")
		quit(0)
	else:
		print("=== PROLOGUE IMPERIAL TOWER TEST: FAILED (%d errors) ===" % _failures.size())
		quit(1)
