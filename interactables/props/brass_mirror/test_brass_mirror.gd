extends SceneTree
## Headless verification suite for BrassMirrorProp (Rounds 1–5):
##   1. Optical reflection vector math (0°, 45°, back-face, grazing, Godot bounce/reflect parity)
##   2. Presets ("table_40" & "standing_tall"), groups (&"lightable", &"pushable"), GridTable metadata
##   3. Single-mirror reflection & lighting tag protocol alignment
##   4. Double-mirror cascade reflection lighting a downstream target
##   5. Automatic extinguish & lit_by_lamp / lit_objects cleanup when source turns off
##   6. Cycle / infinite-loop deadlock prevention (A <-> B)
##   7. max_bounce_depth = 4 enforcement across a 5-mirror chain
##   8. Volumetric BeamConeMesh & dynamic first-hit raycast truncation
##   9. Dual concurrent light sources reflecting simultaneously to two independent targets
##  10. Round 3: Mid-cascade pickup, queue_free cleanup, & preset-switch pool deduplication
##  11. Round 4 & 5: Smooth 0.16s rotation sweep, caster wheel spin, & idle zero-scan gate
##
## Run headless:
##   godot --headless --path . --script res://interactables/props/brass_mirror/test_brass_mirror.gd

const BrassMirrorScript := preload("res://interactables/props/brass_mirror/BrassMirror.gd")

var _passed: int = 0
var _failed: int = 0


class MockLightSource extends Node3D:
	var is_on: bool = true
	var light_color: Color = Color(1.0, 0.86, 0.62, 1.0)


class MockBeltLantern extends Node3D:
	var emitting: bool = true
	var light_radius: float = 4.0
	var light_color: Color = Color(1.0, 0.82, 0.52, 1.0)
	var origin_offset: Vector3 = Vector3(0.0, 0.24, 0.0)

	func is_light_emitting() -> bool:
		return emitting

	func get_light_world_origin() -> Vector3:
		return global_position + origin_offset


class MockLightableTarget extends Node3D:
	var callback_events: Array[Dictionary] = []

	func _ready() -> void:
		add_to_group(BrassMirrorScript.LIGHTABLE_GROUP)

	func on_lamp_light_changed(lit: bool, intensity: float, source: Node) -> void:
		callback_events.append({
			"lit": lit,
			"intensity": intensity,
			"source": source,
		})


func _initialize() -> void:
	call_deferred(&"_run_all_tests")


func _run_all_tests() -> void:
	print("=== BrassMirrorProp Headless Verification Suite (Rounds 1–10) ===")
	_test_reflection_math()
	await _test_presets_and_metadata()
	await _test_single_and_double_mirror_cascade()
	await _test_cycle_deadlock_prevention()
	await _test_shallow_mirror_pair()
	await _test_max_bounce_depth_limit()
	await _test_volumetric_beam_cone_truncation()
	await _test_dual_concurrent_light_sources()
	await _test_lifecycle_hardening_round3()
	await _test_feel_and_idle_perf_round4_round5()
	await _test_cross_prop_and_ergonomics_rounds6_to_8()
	await _test_adversarial_stress_round9()

	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % label)
	else:
		_failed += 1
		printerr("  [FAIL] %s" % label)


func _assert_vec_approx(actual: Vector3, expected: Vector3, tol: float, label: String) -> void:
	var ok: bool = actual.distance_to(expected) <= tol
	if ok:
		_passed += 1
		print("  [PASS] %s (got %s)" % [label, str(actual)])
	else:
		_failed += 1
		printerr("  [FAIL] %s (expected %s, got %s)" % [label, str(expected), str(actual)])


func _test_reflection_math() -> void:
	print("\n[1] Reflection Vector Math")
	var r_normal: Vector3 = BrassMirrorScript.compute_reflection_dir(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, 1.0))
	_assert_vec_approx(r_normal, Vector3(0.0, 0.0, 1.0), 0.001, "Normal incidence reflects directly back (+Z)")

	var n45: Vector3 = Vector3(1.0, 0.0, 1.0).normalized()
	var inc: Vector3 = Vector3(0.0, 0.0, -1.0)
	var r45: Vector3 = BrassMirrorScript.compute_reflection_dir(inc, n45)
	_assert_vec_approx(r45, Vector3(1.0, 0.0, 0.0), 0.001, "45-deg incidence reflects cleanly to +X")
	_assert_vec_approx(r45, inc.bounce(n45).normalized(), 0.001, "Matches Godot Vector3.bounce(N) exactly")

	var r_back: Vector3 = BrassMirrorScript.compute_reflection_dir(Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, 1.0))
	_assert_vec_approx(r_back, Vector3.ZERO, 0.0001, "Back-face hit produces zero reflection")

	var r_graze: Vector3 = BrassMirrorScript.compute_reflection_dir(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0))
	_assert_vec_approx(r_graze, Vector3.ZERO, 0.0001, "Grazing hit produces zero reflection")


func _test_presets_and_metadata() -> void:
	print("\n[2] Presets, Groups & GridTable Metadata")
	var stage := Node3D.new()
	stage.name = "StagePresets"
	root.add_child(stage)

	var table_mirror: BrassMirrorScript = BrassMirrorScript.new()
	table_mirror.size_preset = "table_40"
	stage.add_child(table_mirror)

	var tall_mirror: BrassMirrorScript = BrassMirrorScript.new()
	tall_mirror.size_preset = "standing_tall"
	stage.add_child(tall_mirror)

	await process_frame

	_assert_true(table_mirror.is_in_group(BrassMirrorScript.LIGHTABLE_GROUP), "table_40 joins &'lightable' group")
	_assert_true(not table_mirror.is_in_group(BrassMirrorScript.PUSHABLE_GROUP), "table_40 is not in &'pushable' group")
	_assert_true(table_mirror.is_carryable(), "table_40 is two-handed carryable")
	_assert_true(table_mirror.is_table_placeable(), "table_40 is placeable on GridTable")

	var inv_item: Dictionary = table_mirror.make_inventory_item()
	_assert_true(inv_item.get("table_footprint", Vector2i.ZERO) == Vector2i(4, 2), "table_40 GridTable footprint is 4x2")
	_assert_true(bool(inv_item.get("allow_table_place", false)), "table_40 inventory item enables allow_table_place")
	_assert_true(str(inv_item.get("grip_mode", "")) == "two_handed", "table_40 uses two_handed grip_mode")

	_assert_true(tall_mirror.is_in_group(BrassMirrorScript.LIGHTABLE_GROUP), "standing_tall joins &'lightable' group")
	_assert_true(tall_mirror.is_in_group(BrassMirrorScript.PUSHABLE_GROUP), "standing_tall joins &'pushable' group")
	_assert_true(not tall_mirror.is_carryable(), "standing_tall is push-only (not carryable)")
	_assert_true(is_equal_approx(float(tall_mirror.get_preset_config()["height"]), 1.65), "standing_tall height is 1.65m")
	_assert_true(float(tall_mirror.get_push_profile().get("push_mass", 0.0)) > 20.0, "standing_tall exposes valid push_profile")

	var yaw_before: float = tall_mirror.mirror_yaw_deg
	tall_mirror.interact()
	_assert_true(is_equal_approx(wrapf(tall_mirror.mirror_yaw_deg - yaw_before, -180.0, 180.0), 45.0), "interact() advances target yaw by +45 deg")

	stage.queue_free()
	await process_frame


func _test_single_and_double_mirror_cascade() -> void:
	print("\n[3] Single-Mirror & Double-Mirror Cascade + Turn-Off Cleanup")
	var stage := Node3D.new()
	stage.name = "StageCascade"
	root.add_child(stage)

	var lamp := MockLightSource.new()
	lamp.name = "MockLamp"
	lamp.position = Vector3(0.0, 0.24, 2.0)
	stage.add_child(lamp)

	var m1: BrassMirrorScript = BrassMirrorScript.new()
	m1.name = "Mirror1"
	m1.size_preset = "table_40"
	m1.freeze = true
	m1.position = Vector3(0.0, 0.0, 0.0)
	m1.mirror_yaw_deg = -135.0
	stage.add_child(m1)

	var t1 := MockLightableTarget.new()
	t1.name = "TargetSingle"
	t1.position = Vector3(1.5, 0.24, 0.0)
	stage.add_child(t1)

	var m2: BrassMirrorScript = BrassMirrorScript.new()
	m2.name = "Mirror2"
	m2.size_preset = "table_40"
	m2.freeze = true
	m2.position = Vector3(2.5, 0.0, 0.0)
	m2.mirror_yaw_deg = 45.0
	stage.add_child(m2)

	var t2 := MockLightableTarget.new()
	t2.name = "TargetCascade"
	t2.position = Vector3(2.5, 0.24, -2.0)
	stage.add_child(t2)

	await physics_frame
	await process_frame

	m1.on_lamp_light_changed(true, 0.95, lamp)
	await physics_frame

	_assert_true(m1.is_reflecting(), "Mirror1 activates reflection when front-lit")
	_assert_true(m1.get_active_bounce_depth() == 1, "Mirror1 active bounce depth is 1")
	_assert_vec_approx(m1.get_active_reflected_dir(), Vector3(1.0, 0.0, 0.0), 0.02, "Mirror1 reflects beam along +X")
	_assert_true(is_instance_valid(m1.get_reflect_spot()) and m1.get_reflect_spot().visible, "Mirror1 SpotLight3D is enabled")
	_assert_true(bool(t1.get_meta(BrassMirrorScript.META_LIT, false)), "Single-mirror target has lit_by_lamp=true")
	_assert_true(t1.is_in_group(BrassMirrorScript.LIT_GROUP), "Single-mirror target joins &'lit_objects'")
	_assert_true(t1.get_meta(BrassMirrorScript.META_SOURCE) == m1.get_path(), "Single-mirror target lit_source points to Mirror1")
	_assert_true(t1.callback_events.size() >= 1 and bool(t1.callback_events.back()["lit"]), "Single-mirror target received on_lamp_light_changed(true)")

	_assert_true(m2.is_reflecting(), "Mirror2 activates cascade reflection from Mirror1")
	_assert_true(m2.get_active_bounce_depth() == 2, "Mirror2 active bounce depth is 2")
	_assert_vec_approx(m2.get_active_reflected_dir(), Vector3(0.0, 0.0, -1.0), 0.02, "Mirror2 reflects beam along -Z")
	_assert_true(bool(t2.get_meta(BrassMirrorScript.META_LIT, false)), "Double-mirror target has lit_by_lamp=true")
	_assert_true(t2.is_in_group(BrassMirrorScript.LIT_GROUP), "Double-mirror target joins &'lit_objects'")
	_assert_true(t2.get_meta(BrassMirrorScript.META_SOURCE) == m2.get_path(), "Double-mirror target lit_source points to Mirror2")
	_assert_true(float(t2.get_meta(BrassMirrorScript.META_INTENSITY, 0.0)) > 0.0, "Double-mirror target has positive lit_intensity")

	lamp.is_on = false
	m1.on_lamp_light_changed(false, 0.0, lamp)
	await physics_frame

	_assert_true(not m1.is_reflecting(), "Mirror1 extinguishes when lamp turns off")
	_assert_true(not m1.get_reflect_spot().visible, "Mirror1 SpotLight3D turns off")
	_assert_true(not m2.is_reflecting(), "Mirror2 extinguishes when Mirror1 turns off")
	_assert_true(not bool(t1.get_meta(BrassMirrorScript.META_LIT, true)), "Single-mirror target lit_by_lamp reset to false")
	_assert_true(not t1.is_in_group(BrassMirrorScript.LIT_GROUP), "Single-mirror target removed from &'lit_objects'")
	_assert_true(not bool(t2.get_meta(BrassMirrorScript.META_LIT, true)), "Double-mirror target lit_by_lamp reset to false")
	_assert_true(not t2.has_meta(BrassMirrorScript.META_SOURCE), "Double-mirror target lit_source metadata cleared")
	_assert_true(not t2.is_in_group(BrassMirrorScript.LIT_GROUP), "Double-mirror target removed from &'lit_objects'")

	stage.queue_free()
	await process_frame


func _test_cycle_deadlock_prevention() -> void:
	print("\n[4] Cycle / Deadlock Prevention (MirrorA <-> MirrorB)")
	var stage := Node3D.new()
	stage.name = "StageCycle"
	root.add_child(stage)

	var lamp := MockLightSource.new()
	lamp.name = "CycleLamp"
	lamp.position = Vector3(0.8, 0.24, 0.0)
	stage.add_child(lamp)

	var ma: BrassMirrorScript = BrassMirrorScript.new()
	ma.name = "MirrorA"
	ma.size_preset = "table_40"
	ma.freeze = true
	ma.position = Vector3(0.0, 0.0, 0.0)
	ma.mirror_yaw_deg = -90.0
	stage.add_child(ma)

	var mb: BrassMirrorScript = BrassMirrorScript.new()
	mb.name = "MirrorB"
	mb.size_preset = "table_40"
	mb.freeze = true
	mb.position = Vector3(2.0, 0.0, 0.0)
	mb.mirror_yaw_deg = 90.0
	stage.add_child(mb)

	await physics_frame
	await process_frame

	ma.on_lamp_light_changed(true, 1.0, lamp)
	await physics_frame

	_assert_true(ma.is_reflecting(), "MirrorA reflects toward MirrorB")
	_assert_true(mb.is_reflecting(), "MirrorB reflects back toward MirrorA")
	_assert_true(not mb.get_lit_targets().has(ma), "MirrorB blocks re-illuminating upstream MirrorA (cycle guard)")

	lamp.is_on = false
	ma.on_lamp_light_changed(false, 0.0, lamp)
	await physics_frame

	_assert_true(not ma.is_reflecting(), "MirrorA cleanly extinguishes (no self-sustaining ghost loop)")
	_assert_true(not mb.is_reflecting(), "MirrorB cleanly extinguishes (no self-sustaining ghost loop)")

	stage.queue_free()
	await process_frame


func _test_shallow_mirror_pair() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var light := MockLightSource.new()
	light.position = Vector3(0, 0.24, 0.8)
	stage.add_child(light)
	var pair: Array[BrassMirrorScript] = []
	for i in 2:
		var mirror := BrassMirrorScript.new()
		mirror.freeze = true
		mirror.size_preset = "table_40"
		mirror.mirror_yaw_deg = 180.0 if i == 0 else 0.5
		mirror.position.z = i * 2.0
		mirror.reflectance = 1.0
		stage.add_child(mirror)
		pair.append(mirror)
	await physics_frame
	pair[0].on_lamp_light_changed(true, 1.0, light)
	for i in 30:
		pair[0].force_rescan()
		pair[1].force_rescan()
	_assert_true(pair[1].get_active_bounce_depth() == 2 and not pair[0].has_incoming_source(pair[1]), "Half-degree mirror pair cannot feed itself")
	_assert_true(pair[1].get_active_intensity() < pair[0].get_active_intensity(), "Even ideal glass loses beam energy over distance")
	pair[1].position.x = 0.55
	pair[0].force_rescan()
	_assert_true(not pair[1].is_reflecting(), "Beam misses the glass outside its aperture")
	stage.queue_free()
	await process_frame


func _test_max_bounce_depth_limit() -> void:
	print("\n[5] Max Bounce Depth (max_bounce_depth = 4) Enforcement")
	var stage := Node3D.new()
	stage.name = "StageDepth"
	root.add_child(stage)

	var lamp := MockLightSource.new()
	lamp.name = "DepthLamp"
	lamp.position = Vector3(0.0, 0.24, 1.5)
	stage.add_child(lamp)

	var configs: Array[Dictionary] = [
		{"name": "M1", "pos": Vector3(0.0, 0.0, 0.0), "yaw": -135.0},
		{"name": "M2", "pos": Vector3(2.0, 0.0, 0.0), "yaw": 45.0},
		{"name": "M3", "pos": Vector3(2.0, 0.0, -2.0), "yaw": -135.0},
		{"name": "M4", "pos": Vector3(4.0, 0.0, -2.0), "yaw": 45.0},
		{"name": "M5", "pos": Vector3(4.0, 0.0, -4.0), "yaw": -135.0},
	]
	var mirrors: Array = []
	for cfg in configs:
		var m: BrassMirrorScript = BrassMirrorScript.new()
		m.name = str(cfg["name"])
		m.size_preset = "table_40"
		m.freeze = true
		m.reflectance = 0.95
		m.max_bounce_depth = 4
		m.position = cfg["pos"] as Vector3
		m.mirror_yaw_deg = float(cfg["yaw"])
		stage.add_child(m)
		mirrors.append(m)

	var end_target := MockLightableTarget.new()
	end_target.name = "BeyondMaxDepthTarget"
	end_target.position = Vector3(6.0, 0.24, -4.0)
	stage.add_child(end_target)

	await physics_frame
	await process_frame

	mirrors[0].on_lamp_light_changed(true, 1.0, lamp)
	await physics_frame

	_assert_true(mirrors[0].is_reflecting() and mirrors[0].get_active_bounce_depth() == 1, "M1 reflects at depth 1")
	_assert_true(mirrors[1].is_reflecting() and mirrors[1].get_active_bounce_depth() == 2, "M2 reflects at depth 2")
	_assert_true(mirrors[2].is_reflecting() and mirrors[2].get_active_bounce_depth() == 3, "M3 reflects at depth 3")
	_assert_true(mirrors[3].is_reflecting() and mirrors[3].get_active_bounce_depth() == 4, "M4 reflects at depth 4")
	_assert_true(not mirrors[4].is_reflecting(), "M5 does NOT emit a 5th bounce (max_bounce_depth=4 enforced)")
	_assert_true(not bool(end_target.get_meta(BrassMirrorScript.META_LIT, false)), "Target beyond max_bounce_depth stays unlit")

	stage.queue_free()
	await process_frame


func _test_volumetric_beam_cone_truncation() -> void:
	print("\n[6] Volumetric BeamConeMesh & Dynamic Occluder Truncation")
	var stage := Node3D.new()
	stage.name = "StageBeamCone"
	root.add_child(stage)

	var lamp := MockLightSource.new()
	lamp.name = "ConeLamp"
	lamp.position = Vector3(0.0, 0.24, 2.0)
	stage.add_child(lamp)

	var m: BrassMirrorScript = BrassMirrorScript.new()
	m.name = "ConeMirror"
	m.size_preset = "table_40"
	m.freeze = true
	m.reflection_range = 7.5
	m.show_beam_cone = true
	m.position = Vector3(0.0, 0.0, 0.0)
	m.mirror_yaw_deg = -135.0
	stage.add_child(m)

	await physics_frame
	await process_frame

	m.on_lamp_light_changed(true, 0.90, lamp)
	await physics_frame

	var cone_mesh: MeshInstance3D = m.get_beam_cone_mesh(0)
	_assert_true(is_instance_valid(cone_mesh) and cone_mesh.name == "BeamConeMesh", "BeamConeMesh exists for slot 0")
	_assert_true(bool(cone_mesh.get_meta(&"whitebox_preserve", false)), "BeamConeMesh carries whitebox_preserve=true")
	var cone_mat := cone_mesh.material_override as StandardMaterial3D
	_assert_true(
		cone_mat != null
		and cone_mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
		and cone_mat.blend_mode == BaseMaterial3D.BLEND_MODE_ADD
		and cone_mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED,
		"BeamConeMesh uses additive unshaded alpha material"
	)
	_assert_true(cone_mat.albedo_color.a > 0.02, "BeamConeMesh alpha is visible when reflecting")
	_assert_true(absf(m.get_beam_length(0) - 7.5) < 0.05, "Unobstructed beam length equals reflection_range (7.5m)")
	var cyl := cone_mesh.mesh as CylinderMesh
	_assert_true(cyl != null and absf(cyl.height - 7.5) < 0.05, "Unobstructed BeamConeMesh cylinder height matches 7.5m")

	var wall := StaticBody3D.new()
	wall.name = "OccluderWall"
	wall.collision_layer = 1
	wall.position = Vector3(1.60, 0.30, 0.0)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.10, 1.0, 2.0)
	col.shape = box
	wall.add_child(col)
	stage.add_child(wall)

	await physics_frame
	m.force_rescan()
	await physics_frame

	var trunc_len: float = m.get_beam_length(0)
	_assert_true(trunc_len > 1.35 and trunc_len < 1.65, "Beam length dynamically truncates at occluder (~1.53m, got %.2fm)" % trunc_len)
	_assert_true(absf(cyl.height - trunc_len) < 0.02, "BeamConeMesh cylinder height dynamically matches truncated length")

	m.show_beam_cone = false
	var cone_pivot := cone_mesh.get_parent() as Node3D
	_assert_true(is_instance_valid(cone_pivot) and not cone_pivot.visible, "Setting show_beam_cone=false hides BeamConePivot")

	stage.queue_free()
	await process_frame


func _test_dual_concurrent_light_sources() -> void:
	print("\n[7] Dual Independent Concurrent Light Sources")
	var stage := Node3D.new()
	stage.name = "StageDual"
	root.add_child(stage)

	var m: BrassMirrorScript = BrassMirrorScript.new()
	m.name = "DualMirror"
	m.size_preset = "table_40"
	m.freeze = true
	m.max_concurrent_beams = 2
	m.reflection_angle_deg = 22.0
	m.position = Vector3(0.0, 0.0, 0.0)
	m.mirror_yaw_deg = 180.0
	stage.add_child(m)

	var lamp_a := MockLightSource.new()
	lamp_a.name = "LampA"
	lamp_a.position = Vector3(-2.0, 0.24, 2.0)
	lamp_a.light_color = Color(1.0, 0.85, 0.55, 1.0)
	stage.add_child(lamp_a)

	var lamp_b := MockLightSource.new()
	lamp_b.name = "LampB"
	lamp_b.position = Vector3(2.0, 0.24, 2.0)
	lamp_b.light_color = Color(0.65, 0.88, 1.0, 1.0)
	stage.add_child(lamp_b)

	var target_a := MockLightableTarget.new()
	target_a.name = "TargetA"
	target_a.position = Vector3(2.0, 0.24, 2.0)
	stage.add_child(target_a)

	var target_b := MockLightableTarget.new()
	target_b.name = "TargetB"
	target_b.position = Vector3(-2.0, 0.24, 2.0)
	stage.add_child(target_b)

	await physics_frame
	await process_frame

	m.on_lamp_light_changed(true, 0.95, lamp_a)
	m.on_lamp_light_changed(true, 0.80, lamp_b)
	await physics_frame

	_assert_true(m.get_active_beam_count() == 2, "Mirror activates 2 concurrent reflected beams")
	_assert_true(m.get_reflect_spot(0).visible and m.get_reflect_spot(1).visible, "Both SpotLight3D pool slots are active")
	_assert_true(
		(m.get_beam_cone_mesh(0).get_parent() as Node3D).visible
		and (m.get_beam_cone_mesh(1).get_parent() as Node3D).visible,
		"Both volumetric beam cone slots are visible"
	)
	_assert_true(bool(target_a.get_meta(BrassMirrorScript.META_LIT, false)), "TargetA is lit by Beam 0 (from LampA)")
	_assert_true(bool(target_b.get_meta(BrassMirrorScript.META_LIT, false)), "TargetB is lit by Beam 1 (from LampB)")
	_assert_true(target_a.is_in_group(BrassMirrorScript.LIT_GROUP) and target_b.is_in_group(BrassMirrorScript.LIT_GROUP), "Both TargetA and TargetB join &'lit_objects'")

	lamp_b.is_on = false
	m.on_lamp_light_changed(false, 0.0, lamp_b)
	await physics_frame

	_assert_true(m.get_active_beam_count() == 1, "Extinguishing LampB drops active beam count to 1")
	_assert_true(m.get_reflect_spot(0).visible and not m.get_reflect_spot(1).visible, "Slot 0 stays on while Slot 1 turns off")
	_assert_true(bool(target_a.get_meta(BrassMirrorScript.META_LIT, false)), "TargetA remains lit by LampA")
	_assert_true(not bool(target_b.get_meta(BrassMirrorScript.META_LIT, true)), "TargetB cleanly extinguishes when LampB turns off")
	_assert_true(not target_b.is_in_group(BrassMirrorScript.LIT_GROUP), "TargetB removed from &'lit_objects'")

	lamp_a.is_on = false
	m.on_lamp_light_changed(false, 0.0, lamp_a)
	await physics_frame

	_assert_true(m.get_active_beam_count() == 0 and not m.is_reflecting(), "Mirror fully extinguishes when both lamps are off")
	_assert_true(not bool(target_a.get_meta(BrassMirrorScript.META_LIT, true)), "TargetA cleanly extinguishes")

	stage.queue_free()
	await process_frame


func _test_lifecycle_hardening_round3() -> void:
	print("\n[8] Round 3 — Mid-Cascade Pickup, queue_free Cleanup & Preset Deduplication")
	var stage := Node3D.new()
	stage.name = "StageLifecycle"
	root.add_child(stage)

	var lamp := MockLightSource.new()
	lamp.name = "TriLamp"
	lamp.position = Vector3(0.0, 0.24, 1.5)
	stage.add_child(lamp)

	var m1: BrassMirrorScript = BrassMirrorScript.new()
	m1.name = "TriM1"
	m1.size_preset = "table_40"
	m1.freeze = true
	m1.position = Vector3(0.0, 0.0, 0.0)
	m1.mirror_yaw_deg = -135.0
	stage.add_child(m1)

	var m2: BrassMirrorScript = BrassMirrorScript.new()
	m2.name = "TriM2"
	m2.size_preset = "table_40"
	m2.freeze = true
	m2.position = Vector3(2.0, 0.0, 0.0)
	m2.mirror_yaw_deg = 45.0
	stage.add_child(m2)

	var m3: BrassMirrorScript = BrassMirrorScript.new()
	m3.name = "TriM3"
	m3.size_preset = "table_40"
	m3.freeze = true
	m3.position = Vector3(2.0, 0.0, -2.0)
	m3.mirror_yaw_deg = -135.0
	stage.add_child(m3)

	var target := MockLightableTarget.new()
	target.name = "TriTarget"
	target.position = Vector3(4.0, 0.24, -2.0)
	stage.add_child(target)

	await physics_frame
	await process_frame

	m1.on_lamp_light_changed(true, 1.0, lamp)
	await physics_frame
	_assert_true(m3.is_reflecting() and bool(target.get_meta(BrassMirrorScript.META_LIT, false)), "3-mirror cascade lights downstream target")

	# Pick up middle mirror M2 -> synchronous extinguish across M2, M3, and target (zero ghost light)
	m2.set_carried_state(true)
	_assert_true(not m2.is_reflecting(), "Picked-up M2 immediately extinguishes")
	_assert_true(not m3.is_reflecting(), "Downstream M3 immediately extinguishes on M2 pickup")
	_assert_true(not bool(target.get_meta(BrassMirrorScript.META_LIT, true)), "Downstream target lit_by_lamp cleared immediately on M2 pickup")
	_assert_true(not target.is_in_group(BrassMirrorScript.LIT_GROUP), "Downstream target removed from &'lit_objects' on M2 pickup")

	# Place M2 back down and re-trigger cascade, then queue_free() M2
	m2.set_carried_state(false)
	m2.freeze = true
	m1.force_rescan()
	await physics_frame
	_assert_true(m3.is_reflecting() and bool(target.get_meta(BrassMirrorScript.META_LIT, false)), "3-mirror cascade restores after M2 placed back")

	m2.queue_free()
	await process_frame
	await physics_frame
	_assert_true(not m3.is_reflecting(), "Downstream M3 extinguishes cleanly when M2 is queue_free()'d")
	_assert_true(not bool(target.get_meta(BrassMirrorScript.META_LIT, true)), "Downstream target lit_by_lamp cleared on M2 queue_free()")
	_assert_true(not target.has_meta(BrassMirrorScript.META_SOURCE), "Downstream target lit_source removed on M2 queue_free()")

	# Repeated preset switches must never duplicate VisualRoot or beam pool nodes
	m1.size_preset = "standing_tall"
	m1.size_preset = "table_40"
	m1.size_preset = "standing_tall"
	await process_frame
	var vis_count: int = 0
	for c in m1.get_children():
		if String(c.name).begins_with("VisualRoot"):
			vis_count += 1
	_assert_true(vis_count == 1, "Repeated preset switching keeps exactly 1 VisualRoot (no duplicates)")

	stage.queue_free()
	await process_frame


func _test_feel_and_idle_perf_round4_round5() -> void:
	print("\n[9] Round 4 & 5 — Smooth 0.16s Sweep, Caster Spin & Idle Zero-Scan Gate")
	var stage := Node3D.new()
	stage.name = "StageFeelPerf"
	root.add_child(stage)

	var tall: BrassMirrorScript = BrassMirrorScript.new()
	tall.name = "TallMirror"
	tall.size_preset = "standing_tall"
	tall.freeze = true
	tall.rotate_anim_duration = 0.16
	tall.position = Vector3(0.0, 0.0, 0.0)
	tall.mirror_yaw_deg = 0.0
	stage.add_child(tall)

	await physics_frame
	await process_frame

	# Verify idle sleep gate: unlit stationary mirror executes 0 extra scans
	var scans_before_idle: int = tall.get_scan_count()
	for _i in range(8):
		await physics_frame
	_assert_true(tall.get_scan_count() == scans_before_idle, "Unlit stationary mirror executes 0 idle scans (Round 5 gate)")

	# Verify smooth 0.16s rotation animation
	tall.interact()
	_assert_true(is_equal_approx(tall.mirror_yaw_deg, 45.0), "interact() sets target mirror_yaw_deg to 45 deg")
	_assert_true(tall.is_rotating(), "interact() starts smooth 0.16s mirror frame animation")
	await physics_frame
	var mid_yaw: float = tall.get_visual_yaw_deg()
	_assert_true(mid_yaw > 0.0 and mid_yaw < 45.0, "Visual yaw sweeps smoothly mid-animation (got %.1f deg)" % mid_yaw)

	# Let animation finish (~15 physics frames at 60Hz = 0.25s > 0.16s)
	for _j in range(15):
		await physics_frame
	_assert_true(not tall.is_rotating(), "Smooth rotation animation completes after 0.16s")
	_assert_true(is_equal_approx(tall.get_visual_yaw_deg(), 45.0), "Final visual yaw matches target 45.0 deg")

	# Verify standing_tall caster wheels spin when pushed/translated
	var spin_before: float = tall.get_wheel_spin_rad()
	tall.position = Vector3(0.0, 0.0, -0.50)
	await physics_frame
	_assert_true(absf(tall.get_wheel_spin_rad() - spin_before) > 0.1, "standing_tall brass caster wheels spin visually on travel")

	stage.queue_free()
	await process_frame


func _test_cross_prop_and_ergonomics_rounds6_to_8() -> void:
	print("\n[10] Rounds 6–8 — Cross-Prop Protocol, Tactile Telemetry & Input Ergonomics")
	var stage := Node3D.new()
	stage.name = "StageWave2"
	root.add_child(stage)

	var m: BrassMirrorScript = BrassMirrorScript.new()
	m.name = "TableMirror"
	m.size_preset = "table_40"
	m.freeze = true
	m.position = Vector3(0.0, 0.0, 0.0)
	m.mirror_yaw_deg = -135.0
	stage.add_child(m)

	var belt_lantern := MockBeltLantern.new()
	belt_lantern.name = "BeltLantern"
	belt_lantern.position = Vector3(0.0, 0.0, 1.8)
	stage.add_child(belt_lantern)

	var target := MockLightableTarget.new()
	target.name = "BeltChainTarget"
	target.position = Vector3(2.0, 0.24, 0.0)
	stage.add_child(target)

	var tall: BrassMirrorScript = BrassMirrorScript.new()
	tall.name = "StandingMirror"
	tall.size_preset = "standing_tall"
	tall.freeze = true
	tall.position = Vector3(5.0, 0.0, 0.0)
	stage.add_child(tall)

	await physics_frame
	await process_frame

	# Round 6: Unified prop protocol & GridTable duck-typed synergy
	_assert_true(m.get_prop_kind() == &"brass_mirror", "get_prop_kind() returns &'brass_mirror'")
	_assert_true(m.can_rotate_on_table(), "table_40 reports can_rotate_on_table() == true")
	_assert_true(m.get_table_footprint_cells() == Vector2i(4, 2), "get_table_footprint_cells() returns 4x2")
	_assert_true(not tall.can_rotate_on_table() and tall.get_table_footprint_cells() == Vector2i.ZERO, "standing_tall is not table-placeable")

	# Round 8: Floor table_40 E binds to carry, table-placed table_40 E/R/F rotate/tilt without detaching
	_assert_true(m.get_input_bindings()["E"] == &"carry", "Floor table_40 E binds to &'carry'")
	_assert_true(m.handle_input_action(&"interact")["action"] == &"carry", "Floor table_40 interact returns &'carry'")
	_assert_true(m.get_interactable().get("action_id") == m.get_carry_action_id(), "Floor table_40 interactable uses carry action_id")

	m.set_table_placed_state(true)
	_assert_true(m.is_table_placed(), "set_table_placed_state(true) marks mirror table-placed")
	_assert_true(m.get_input_bindings()["E"] == &"rotate_yaw", "Table-placed table_40 E binds to &'rotate_yaw'")
	_assert_true(m.get_interactable().get("action_id") == m.get_rotate_action_id(), "Table-placed table_40 interactable uses rotate action_id")

	var res_r: Dictionary = m.handle_input_action(&"rotate_yaw")
	_assert_true(bool(res_r["handled"]) and not bool(res_r["detached_from_table"]) and m.is_table_placed(), "R rotates table-placed mirror in-place without detaching")
	var res_f: Dictionary = m.handle_input_action(&"tilt_pitch")
	_assert_true(bool(res_f["handled"]) and not bool(res_f["detached_from_table"]) and m.is_table_placed() and not is_equal_approx(m.mirror_pitch_deg, 0.0), "F tilts pitch in-place without detaching")
	# Reset orientation for optical belt-lantern test
	m.set_mirror_yaw_deg(-135.0)
	m.set_mirror_pitch_deg(0.0)

	# Round 6: External duck-typed light source (belt-mounted Lantern) feeds mirror chain
	var accepted: bool = m.accept_external_light_source(belt_lantern)
	await physics_frame
	_assert_true(accepted and m.is_reflecting(), "accept_external_light_source() activates reflection from duck-typed Lantern")
	_assert_true(bool(target.get_meta(BrassMirrorScript.META_LIT, false)), "External belt Lantern feeds mirror chain to light downstream target")

	# Round 7: Beam-lock pulse & zero-alloc telemetry dictionary
	_assert_true(m.get_beam_lock_pulse() > 0.0, "Beam lock triggers specular micro-pulse")
	var tel1: Dictionary = m.get_interaction_telemetry()
	var tel2: Dictionary = m.get_interaction_telemetry()
	_assert_true(is_same(tel1, tel2), "get_interaction_telemetry() reuses pre-allocated Dictionary (zero alloc)")
	_assert_true(
		tel1.get("kind") == &"brass_mirror"
		and bool(tel1.get("active", false))
		and float(tel1.get("intensity", 0.0)) > 0.0
		and tel1.has("speed")
		and tel1.has("audio")
		and tel1.has("haptic_impulse"),
		"Telemetry exposes kind/active/intensity/speed/audio/haptic_impulse"
	)

	# Round 6: Thrown prop impact nudges yaw by 1 45-deg detent without detaching from table
	var yaw_pre_hit: float = m.mirror_yaw_deg
	m.on_thrown_prop_impact(null, null, Vector3(0.0, 0.0, -3.5), m.get_mirror_surface_origin() + Vector3(0.12, 0.0, 0.0), 1.0)
	_assert_true(absf(wrapf(m.mirror_yaw_deg - yaw_pre_hit, -180.0, 180.0)) > 40.0, "Thrown prop impact nudges mirror yaw by one 45-deg detent")
	_assert_true(m.is_table_placed(), "Thrown prop impact does not detach mirror from GridTable")
	_assert_true(m.get_detent_pulse() > 0.0, "Thrown prop impact triggers detent visual micro-pulse")

	# Standing mirror light impact rattles pitch without breaking state
	tall.on_thrown_prop_impact(null, null, Vector3(0.0, 0.0, -1.0), tall.get_mirror_surface_origin(), 0.8)
	await physics_frame
	_assert_true(absf(tall.get_rattle_pitch_offset()) > 0.05, "Standing mirror rattles pitch subtly on impact")
	_assert_true(tall.get_input_bindings()["push_mode"] == &"physical_contact" and tall.get_input_bindings()["E"] == &"rotate_yaw", "standing_tall E rotates cleanly while push stays physical_contact")

	# External Lantern turning off cleanly extinguishes mirror & target
	belt_lantern.emitting = false
	m.accept_external_light_source(belt_lantern)
	await physics_frame
	_assert_true(not m.is_reflecting() and not bool(target.get_meta(BrassMirrorScript.META_LIT, true)), "External Lantern turning off cleanly extinguishes mirror chain")

	stage.queue_free()
	await process_frame


func _test_adversarial_stress_round9() -> void:
	print("\n[11] Round 9 — Adversarial Stress & Corner-Case Hardening")
	var stage := Node3D.new()
	stage.name = "StageRound9"
	root.add_child(stage)

	# 1. NAN / INF / extreme velocity & non-positive mass in on_thrown_prop_impact()
	var m: BrassMirrorScript = BrassMirrorScript.new()
	m.name = "ImpactStressMirror"
	m.size_preset = "table_40"
	m.freeze = true
	m.position = Vector3(0.0, 0.0, 0.0)
	m.mirror_yaw_deg = 0.0
	stage.add_child(m)

	var tall: BrassMirrorScript = BrassMirrorScript.new()
	tall.name = "StandingStressMirror"
	tall.size_preset = "standing_tall"
	tall.freeze = true
	tall.position = Vector3(6.0, 0.0, 0.0)
	stage.add_child(tall)

	await physics_frame
	await process_frame

	_assert_true(
		BrassMirrorScript.compute_reflection_dir(Vector3(NAN, 0.0, -1.0), Vector3(0.0, 0.0, 1.0)) == Vector3.ZERO,
		"compute_reflection_dir rejects NAN incident vector"
	)
	_assert_true(
		BrassMirrorScript.compute_reflection_dir(Vector3(0.0, 0.0, -1.0), Vector3(INF, 0.0, 1.0)) == Vector3.ZERO,
		"compute_reflection_dir rejects INF normal vector"
	)

	var base_yaw: float = m.mirror_yaw_deg
	m.on_thrown_prop_impact(null, null, Vector3(NAN, 0.0, -3.0), m.get_mirror_surface_origin(), 1.5)
	m.on_thrown_prop_impact(null, null, Vector3(INF, 0.0, -3.0), m.get_mirror_surface_origin(), 1.5)
	m.on_thrown_prop_impact(null, null, Vector3(0.0, 0.0, -3.0), Vector3(NAN, 0.0, 0.0), 1.5)
	m.on_thrown_prop_impact(null, null, Vector3(0.0, 0.0, -3.0), m.get_mirror_surface_origin(), 0.0)
	m.on_thrown_prop_impact(null, null, Vector3(0.0, 0.0, -3.0), m.get_mirror_surface_origin(), -4.0)
	m.on_thrown_prop_impact(null, null, Vector3(0.0, 0.0, -3.0), m.get_mirror_surface_origin(), NAN)
	m.on_thrown_prop_impact(null, null, Vector3(0.0, 0.0, -3.0), m.get_mirror_surface_origin(), INF)
	_assert_true(
		is_equal_approx(m.mirror_yaw_deg, base_yaw) and not is_nan(m.mirror_yaw_deg) and not is_nan(m.get_rattle_pitch_offset()),
		"NAN/INF/zero/negative-mass impacts ignored without corrupting state"
	)

	# Extreme velocity clamped cleanly to a single 45-deg detent with finite telemetry
	m.on_thrown_prop_impact(null, null, Vector3(0.0, 0.0, -1e7), m.get_mirror_surface_origin() + Vector3(0.2, 0.0, 0.0), 1e5)
	var tel_ext: Dictionary = m.get_interaction_telemetry()
	_assert_true(
		is_equal_approx(absf(wrapf(m.mirror_yaw_deg - base_yaw, -180.0, 180.0)), 45.0)
		and not is_nan(float(tel_ext["intensity"]))
		and not is_nan(float(tel_ext["haptic_impulse"])),
		"Extreme velocity/mass impact clamps cleanly to 1 detent with finite telemetry"
	)

	# 2. accept_external_light_source(null) / freed source / queued-for-deletion source
	_assert_true(not m.accept_external_light_source(null), "accept_external_light_source(null) returns false safely")
	var doomed := MockBeltLantern.new()
	stage.add_child(doomed)
	doomed.free()
	_assert_true(not m.accept_external_light_source(doomed), "accept_external_light_source(freed) returns false safely")

	# 3. Cyclic 3-mirror loop (A -> B -> C -> A) with external lantern turning off + queue_free mid-bounce
	var cycle_stage := Node3D.new()
	cycle_stage.name = "CycleABCStage"
	stage.add_child(cycle_stage)

	var mA: BrassMirrorScript = BrassMirrorScript.new()
	mA.name = "CycleA"
	mA.size_preset = "table_40"
	mA.freeze = true
	mA.position = Vector3(0.0, 0.0, 0.0)
	mA.mirror_yaw_deg = -135.0 # +Z->-Z incident reflects +X toward B
	cycle_stage.add_child(mA)

	var mB: BrassMirrorScript = BrassMirrorScript.new()
	mB.name = "CycleB"
	mB.size_preset = "table_40"
	mB.freeze = true
	mB.position = Vector3(2.0, 0.0, 0.0)
	mB.mirror_yaw_deg = 135.0 # +X incident reflects +Z toward C
	cycle_stage.add_child(mB)

	var mC: BrassMirrorScript = BrassMirrorScript.new()
	mC.name = "CycleC"
	mC.size_preset = "table_40"
	mC.freeze = true
	mC.position = Vector3(2.0, 0.0, 2.0)
	mC.mirror_yaw_deg = 22.5 # +Z incident reflects (-0.707, 0, -0.707) back toward A
	cycle_stage.add_child(mC)

	var ext_lantern := MockBeltLantern.new()
	ext_lantern.name = "CycleLantern"
	ext_lantern.position = Vector3(0.0, 0.0, 1.8)
	cycle_stage.add_child(ext_lantern)

	await physics_frame
	await process_frame

	_assert_true(mA.accept_external_light_source(ext_lantern), "External lantern feeds mirror A in A->B->C->A triangle")
	await physics_frame
	mA.force_rescan()
	mB.force_rescan()
	mC.force_rescan()
	await physics_frame

	_assert_true(mA.is_reflecting() and mA.get_active_bounce_depth() == 1, "Cycle A reflects at depth 1")
	_assert_true(mB.is_reflecting() and mB.get_active_bounce_depth() == 2, "Cycle B reflects at depth 2")
	_assert_true(mC.is_reflecting() and mC.get_active_bounce_depth() == 3, "Cycle C reflects at depth 3")
	_assert_true(not mA.has_incoming_source(mC), "Cycle A blocks cyclic return beam from C")

	# Simultaneously extinguish AND queue_free() external lantern mid-bounce
	ext_lantern.emitting = false
	ext_lantern.queue_free()
	_assert_true(not mA.accept_external_light_source(ext_lantern), "accept_external_light_source rejects queued_for_deletion lantern")
	mA.force_rescan()
	mB.force_rescan()
	mC.force_rescan()
	await physics_frame
	await physics_frame

	_assert_true(
		not mA.is_reflecting() and not mB.is_reflecting() and not mC.is_reflecting(),
		"A->B->C->A cycle cleanly extinguishes all 3 mirrors on lantern turn-off + queue_free"
	)

	# 4. Rapid E / R / F detent spam mid-sweep while table-placed
	m.set_table_placed_state(true)
	m.set_mirror_yaw_deg(0.0)
	m.set_mirror_pitch_deg(0.0)
	await physics_frame

	for i in range(12):
		var r_res: Dictionary = m.handle_input_action(&"rotate_yaw")
		var e_res: Dictionary = m.handle_input_action(&"interact")
		var f_res: Dictionary = m.handle_input_action(&"tilt_pitch")
		if not bool(r_res["handled"]) or not bool(e_res["handled"]) or not bool(f_res["handled"]):
			_assert_true(false, "Rapid E/R/F spam action unexpectedly unhandled at iter %d" % i)
		await physics_frame

	_assert_true(m.is_table_placed(), "Rapid E/R/F spam mid-sweep never detaches mirror from GridTable")
	_assert_true(
		not is_nan(m.mirror_yaw_deg) and not is_nan(m.mirror_pitch_deg) and not is_nan(m.get_visual_yaw_deg()),
		"Rapid E/R/F spam keeps yaw/pitch/visual_yaw strictly finite"
	)

	# Let final sweep settle
	for _k in range(15):
		await physics_frame
	_assert_true(not m.is_rotating(), "Mirror sweep settles cleanly after rapid detent spam")
	_assert_true(
		is_equal_approx(wrapf(m.get_visual_yaw_deg() - m.mirror_yaw_deg, -180.0, 180.0), 0.0),
		"Visual yaw converges cleanly to target mirror_yaw_deg after rapid spam"
	)

	stage.queue_free()
	await process_frame
