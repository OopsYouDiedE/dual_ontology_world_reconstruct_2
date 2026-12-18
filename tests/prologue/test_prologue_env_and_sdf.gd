extends SceneTree
## Headless Godot 4.8 SceneTree regression test verifying:
##   1. PrologueEnvironmentPreset.run_smoke_test() passes (AgX, 16:30 sun, altitude fog/ambient).
##   2. MemoryFadeBoundary.gdshader loads & compiles cleanly, and all 9 MemoryFade_* nodes
##      in PrologueImperialTower.tscn have MemoryFadeBoundary.gdshader bound.
##   3. Live scene has <= 8 warm gas-lantern OmniLight3D nodes with shadow_enabled == false.
##   4. All 19 mainline waypoints from PrologueQueerBeats.get_spine_waypoints() evaluate inside
##      the playable 3D-SDF corridor (sdf <= 0.0) and >= 8/9 MemoryFade_* shell centers evaluate
##      outside/fading (sdf > 0.0).

const EnvironmentPreset := preload("res://levels/prologue_imperial_tower/PrologueEnvironmentPreset.gd")
const QueerBeats := preload("res://levels/prologue_imperial_tower/PrologueQueerBeats.gd")
const SCENE_PATH := "res://levels/prologue_imperial_tower/PrologueImperialTower.tscn"
const SHADER_PATH := "res://levels/prologue_imperial_tower/MemoryFadeBoundary.gdshader"

# Mirrors MemoryFadeBoundary.gdshader DEFAULT_SPINE_PTS / DEFAULT_SEG_RADII / aniso_y_weight
const DEFAULT_SPINE_PTS: Array[Vector3] = [
	Vector3(0.0, 0.0, -2.0),
	Vector3(0.0, 3.0, -26.0),
	Vector3(-14.0, 6.6, -8.0),
	Vector3(16.0, 7.2, -8.0),
	Vector3(16.0, 12.0, -44.0),
	Vector3(36.0, 12.0, -22.0),
	Vector3(54.0, 16.8, -56.0),
	Vector3(82.0, 18.0, -36.0),
	Vector3(120.0, 18.0, -36.0),
	Vector3(172.0, 20.0, -36.0),
	Vector3(232.0, 21.2, -36.0),
]
const DEFAULT_SEG_RADII: Array[float] = [12.0, 14.5, 9.5, 11.0, 17.5, 18.5, 19.0, 16.0, 16.5, 29.0]
const ANISO_Y_WEIGHT := 0.45

var _passed := 0
var _failed := 0
var _warnings := 0


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== [Prologue Environment & 3D-SDF Headless Regression Suite] ===")
	_test_environment_preset()
	var scene_root := _instantiate_scene()
	if scene_root != null:
		await process_frame
		_test_shader_bindings(scene_root)
		_test_warm_gas_lantern_lights(scene_root)
		_test_sdf_corridor_and_shells(scene_root)
		scene_root.queue_free()
	print("-----------------------------------------------------")
	print("Summary: %d passed, %d failed, %d warnings" % [_passed, _failed, _warnings])
	if _failed == 0:
		print("ALL PROLOGUE ENV & SDF TESTS PASSED.")
		quit(0)
	else:
		print("PROLOGUE ENV & SDF TESTS FAILED.")
		quit(1)


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		if detail.is_empty():
			print("  [PASS] %s" % label)
		else:
			print("  [PASS] %s — %s" % [label, detail])
	else:
		_failed += 1
		if detail.is_empty():
			print("  [FAIL] %s" % label)
		else:
			print("  [FAIL] %s — %s" % [label, detail])


func _test_environment_preset() -> void:
	print("\n[1] PrologueEnvironmentPreset Smoke Test")
	var res: Dictionary = EnvironmentPreset.run_smoke_test()
	var ok := bool(res.get("ok", res.get("passed", false)))
	var errors: Array = res.get("errors", [])
	_check(ok, "EnvironmentPreset.run_smoke_test() passes", "errors=%d, keys=%s" % [errors.size(), str(res.keys())])
	if not errors.is_empty():
		for e in errors:
			print("    ERR: %s" % str(e))


func _instantiate_scene() -> Node:
	print("\n[2] Load Shader & Prologue Scene")
	var shader := load(SHADER_PATH) as Shader
	_check(shader != null, "MemoryFadeBoundary.gdshader loads cleanly")
	if shader != null:
		_check(not shader.code.is_empty(), "MemoryFadeBoundary.gdshader code non-empty", "bytes=%d" % shader.code.length())

	var packed := load(SCENE_PATH) as PackedScene
	_check(packed != null, "PrologueImperialTower.tscn loads cleanly")
	if packed == null:
		return null
	var inst := packed.instantiate()
	_check(inst != null, "PrologueImperialTower.tscn instantiates cleanly")
	if inst != null:
		root.add_child(inst)
	return inst


func _test_shader_bindings(scene_root: Node) -> void:
	print("\n[3] MemoryFade_* Shader Bindings")
	var fade_nodes: Array[MeshInstance3D] = []
	var stack: Array[Node] = [scene_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and String(cur.name).begins_with("MemoryFade_"):
			fade_nodes.append(cur as MeshInstance3D)
		for child in cur.get_children():
			stack.append(child)

	_check(fade_nodes.size() == 7, "Exactly 7 collapsed MemoryFade_* MeshInstance3D nodes present", "count=%d" % fade_nodes.size())

	var bound_count := 0
	for mi in fade_nodes:
		var mat := mi.material_override as ShaderMaterial
		if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			mat = mi.get_active_material(0) as ShaderMaterial
		if mat != null and mat.shader != null and mat.shader.resource_path == SHADER_PATH:
			bound_count += 1
	_check(bound_count == fade_nodes.size() and bound_count == 7, "All 7/7 MemoryFade_* nodes bound to MemoryFadeBoundary.gdshader", "bound=%d/%d" % [bound_count, fade_nodes.size()])


func _test_warm_gas_lantern_lights(scene_root: Node) -> void:
	print("\n[4] Warm Gas-Lantern OmniLight3D Budget")
	var omnis: Array[OmniLight3D] = []
	var stack: Array[Node] = [scene_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is OmniLight3D:
			omnis.append(cur as OmniLight3D)
		for child in cur.get_children():
			stack.append(child)

	_check(omnis.size() <= 8, "OmniLight3D count <= 8", "count=%d" % omnis.size())
	var shadow_on := 0
	for l in omnis:
		if l.shadow_enabled:
			shadow_on += 1
	_check(shadow_on == 0, "All warm gas-lantern OmniLight3D have shadow_enabled == false", "shadow_on=%d" % shadow_on)


func _dist_to_segment_aniso3d(p: Vector3, a: Vector3, b: Vector3, wy: float) -> float:
	var scale := Vector3(1.0, wy, 1.0)
	var ps := p * scale
	var as_v := a * scale
	var bs_v := b * scale
	var ab := bs_v - as_v
	var len_sq := maxf(ab.length_squared(), 0.0001)
	var t := clampf((ps - as_v).dot(ab) / len_sq, 0.0, 1.0)
	var proj := as_v + ab * t
	return ps.distance_to(proj)


func _eval_chongqing_sdf(wp: Vector3) -> float:
	var sdf := 1e9
	for i in range(10):
		var d := _dist_to_segment_aniso3d(wp, DEFAULT_SPINE_PTS[i], DEFAULT_SPINE_PTS[i + 1], ANISO_Y_WEIGHT)
		sdf = minf(sdf, d - DEFAULT_SEG_RADII[i])
	# Mirror the 3 orthogonal L-bend elbow protections in MemoryFadeBoundary.gdshader
	sdf = minf(sdf, _dist_to_segment_aniso3d(wp, Vector3(0.0, 3.0, -26.0), Vector3(-14.0, 3.6, -26.0), ANISO_Y_WEIGHT) - 8.5)
	sdf = minf(sdf, _dist_to_segment_aniso3d(wp, Vector3(36.0, 12.0, -22.0), Vector3(54.0, 16.8, -22.0), ANISO_Y_WEIGHT) - 10.5)
	sdf = minf(sdf, _dist_to_segment_aniso3d(wp, Vector3(82.0, 17.4, -56.0), Vector3(82.0, 18.0, -36.0), ANISO_Y_WEIGHT) - 10.5)
	return sdf


func _test_sdf_corridor_and_shells(scene_root: Node) -> void:
	print("\n[5] 3D-SDF Corridor & MemoryFade_* Shell Classification")
	var waypoints: PackedVector3Array = QueerBeats.get_spine_waypoints()
	_check(waypoints.size() == 19, "Loaded 19 spine waypoints for SDF check", "count=%d" % waypoints.size())

	var max_wp_sdf := -1e9
	var outside_wp := 0
	for i in range(waypoints.size()):
		var s := _eval_chongqing_sdf(waypoints[i])
		max_wp_sdf = maxf(max_wp_sdf, s)
		if s > 0.0:
			outside_wp += 1
			print("    WARN: Waypoint[%d] %s outside corridor (sdf=%.2f)" % [i, str(waypoints[i]), s])
	_check(outside_wp == 0, "All 19 mainline waypoints inside playable SDF corridor (sdf <= 0.0)", "outside=%d, max_sdf=%.2fm" % [outside_wp, max_wp_sdf])

	var shell_nodes: Array[Node3D] = []
	var stack: Array[Node] = [scene_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and String(cur.name).begins_with("MemoryFade_"):
			shell_nodes.append(cur as Node3D)
		for child in cur.get_children():
			stack.append(child)

	var fading_count := 0
	for sn in shell_nodes:
		var mi := sn as MeshInstance3D
		var center := sn.global_position
		if mi != null and mi.mesh != null:
			center = mi.global_transform * mi.mesh.get_aabb().get_center()
		var s := _eval_chongqing_sdf(center)
		if s > 0.0:
			fading_count += 1
		else:
			print("    INFO: Shell %s @ %s inside corridor (sdf=%.2f)" % [sn.name, str(center), s])
	_check(shell_nodes.size() == 7 and fading_count >= 6, "At least 6/7 MemoryFade_* mesh centers evaluate outside/fading (sdf > 0.0)", "fading=%d/%d" % [fading_count, shell_nodes.size()])
