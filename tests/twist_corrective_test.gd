extends SceneTree
## Twist dispersal (BoneTwistDisperser3D) at 155 deg and PSD corrective shapes
## (CorrectivePoseDriver3D): swing / twist decomposition, 125 deg elbow -> weight 1, 0 deg -> 0,
## data from <hero>.correctives.json or glTF extras, missing bones / shapes skipped.
## <godot> --headless --path . -s res://tests/twist_corrective_test.gd

const Cast := preload("res://gameplay/crossing/ProductionCast.gd")
const Driver := preload("res://framework/rendering/actors/CorrectivePoseDriver3D.gd")
const Fx := preload("res://tests/fixtures/rig/RigFixtures.gd")
const FIXTURE_SOURCE := "res://tests/fixtures/rig/fixture_hero" + ".glb"  # virtual model_source; only the sidecar JSON exists
const FIXTURE_JSON := "res://tests/fixtures/rig/fixture_hero.correctives.json"
const SHAPES := ["corr_elbow_l", "corr_elbow_r", "corr_knee_l", "corr_knee_r", "corr_shoulder_up_l",
	"corr_shoulder_up_r", "corr_wrist_twist_l", "corr_wrist_twist_r"]

var failed := 0
var passed := 0
var skel: Skeleton3D
var sample := {}

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("PASS  ", what)
	else:
		failed += 1
		print("FAIL  ", what)

func _initialize() -> void:
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func spawn(features: Dictionary, source := "") -> Node3D:
	var holder := Node3D.new()
	root.add_child(holder)
	Cast.attach_hero(holder, "detective", features)
	if source != "":
		holder.set_meta("model_source", source)
	skel = holder.get_meta("skeleton")
	var player: AnimationPlayer = holder.get_meta("animation_player")
	player.stop()
	player.active = false
	for i in skel.get_bone_count():
		skel.reset_bone_pose(i)
	if not skel.skeleton_updated.is_connected(_on_updated):
		skel.skeleton_updated.connect(_on_updated)
	return holder

func b(short: String) -> int:
	return skel.find_bone("mixamorig_" + short)

## Local twist (deg) of a bone relative to its rest, about the direction to `child`.
func local_twist(bone: int, axis: Vector3) -> float:
	var q := skel.get_bone_rest(bone).basis.get_rotation_quaternion().inverse() * skel.get_bone_pose_rotation(bone)
	return Driver.swing_twist(q, axis)[1]

func twist_axis(bone: int, child: int) -> Vector3:
	return skel.get_bone_rest(child).origin.normalized() if child >= 0 else Vector3.UP

func _on_updated() -> void:
	var arm := b("LeftArm")
	var fore := b("LeftForeArm")
	var hand := b("LeftHand")
	sample = {
		"arm": local_twist(arm, twist_axis(arm, fore)),
		"fore": local_twist(fore, twist_axis(fore, hand)),
		"hand": local_twist(hand, twist_axis(fore, hand)),
		"hand_global": skel.get_bone_global_pose(hand).basis.get_rotation_quaternion(),
		"fore_origin": skel.get_bone_global_pose(fore).origin,
		"hand_origin": skel.get_bone_global_pose(hand).origin,
	}

## Twist the left hand by `deg` about the forearm->hand axis (its own frame).
func twist_hand(deg: float) -> void:
	var fore := b("LeftForeArm")
	var hand := b("LeftHand")
	var axis_hand := (skel.get_bone_rest(hand).basis.inverse() * twist_axis(fore, hand)).normalized()
	skel.set_bone_pose_rotation(hand, skel.get_bone_rest(hand).basis.get_rotation_quaternion() * Quaternion(axis_hand, deg_to_rad(deg)))

func _run() -> void:
	await _twist()
	await _correctives_fixture()
	await _correctives_on_hero()
	print("TWIST_CORRECTIVE_SUMMARY passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)

func _twist() -> void:
	# Reference: dispersal off -> the whole 155 deg sits in the wrist.
	var off := spawn({"twist": false, "foot_ik": false})
	twist_hand(155.0)
	await frames(3)
	var ref: Dictionary = sample.duplicate()
	check(absf(ref.hand - 155.0) < 0.5 and absf(ref.fore) < 0.5, "Without dispersal a 155 deg wrist twist stays in the hand (hand %.1f, forearm %.1f)" % [ref.hand, ref.fore])
	off.queue_free()
	await frames(1)

	var on := spawn({"foot_ik": false})
	var anim: CharacterAnimator = on.get_meta("character_animator")
	var tw: BoneTwistDisperser3D = anim.rig().twist
	check(tw != null and tw.get_setting_count() == 4, "Twist dispersal is one native BoneTwistDisperser3D (forearm + upper arm, both sides)")
	twist_hand(155.0)
	await frames(4)
	var s: Dictionary = sample
	var total: float = s.arm + s.fore + s.hand
	var forearm_share: float = (s.arm + s.fore) / 155.0
	var upper_share: float = s.arm / maxf(0.001, s.arm + s.fore)
	print("      155 deg: arm %.1f  forearm %.1f  hand %.1f (local twists)" % [s.arm, s.fore, s.hand])
	check(absf(total - 155.0) < 2.0, "155 deg is conserved along the chain (sum %.1f, each bone about its own axis)" % total)
	check(absf(forearm_share - 0.5) < 0.05, "Forearm ratio 0.5: %.0f%% of the wrist twist moves up the forearm" % (forearm_share * 100.0))
	check(absf(upper_share - 0.5) < 0.05, "Upper-arm ratio 0.5: %.0f%% of the forearm twist moves into the upper arm" % (upper_share * 100.0))
	var hand_delta := rad_to_deg((s.hand_global as Quaternion).angle_to(ref.hand_global))
	check(hand_delta < 0.5, "Hand world orientation unchanged by dispersal (%.2f deg)" % hand_delta)
	check(((s.hand_origin as Vector3) - (ref.hand_origin as Vector3)).length() < 0.001, "Joint positions unchanged by dispersal")
	anim.set_feature_enabled(&"twist", false)
	await frames(3)
	check(absf(sample.hand - 155.0) < 0.5, "twist switch off restores the raw wrist twist")
	on.queue_free()
	await frames(1)

	var custom := spawn({"foot_ik": false, "forearm_twist_ratio": 0.7})
	twist_hand(155.0)
	await frames(4)
	var share: float = (sample.arm + sample.fore) / 155.0
	check(absf(share - 0.7) < 0.05, "Per-character forearm_twist_ratio 0.7 -> %.0f%%" % (share * 100.0))
	custom.queue_free()
	await frames(1)

func _correctives_fixture() -> void:
	# Bare driver on the hero skeleton + a small mesh with the eight corrective shapes.
	var holder := spawn({"foot_ik": false, "twist": false, "correctives": false})
	var mesh := Fx.blend_mesh("CorrectiveProbe", SHAPES)
	(holder.get_child(0) as Node3D).add_child(mesh)
	var driver := Driver.new()
	skel.add_child(driver)
	var data: Variant = Fx.load_json(FIXTURE_JSON)
	var count := driver.configure(data, skel, holder)
	check(count == 8, "Fixture JSON: 8 corrective entries bound, missing bone / missing shape skipped (%d)" % count)
	var fore := b("LeftForeArm")
	var rest_q := skel.get_bone_rest(fore).basis.get_rotation_quaternion()
	var idx := mesh.find_blend_shape_by_name(&"corr_elbow_l")
	for case in [[0.0, 0.0], [125.0, 1.0], [62.5, 0.5], [140.0, 1.0]]:
		# Elbow flexion: swing about the forearm's local X.
		skel.set_bone_pose_rotation(fore, rest_q * Quaternion(Vector3.RIGHT, deg_to_rad(case[0])))
		await frames(2)
		var w := mesh.get_blend_shape_value(idx)
		check(absf(w - case[1]) < 0.01, "Elbow %.1f deg -> corr_elbow_l %.3f (want %.2f)" % [case[0], w, case[1]])
	# A pure forearm twist is not elbow flexion.
	skel.set_bone_pose_rotation(fore, rest_q * Quaternion(Vector3.UP, deg_to_rad(80.0)))
	await frames(2)
	check(mesh.get_blend_shape_value(idx) < 0.01, "Swing ignores twist (80 deg forearm roll -> corr_elbow_l %.3f)" % mesh.get_blend_shape_value(idx))
	skel.reset_bone_pose(fore)
	# Twist decomposition on the wrist (linear 0..90, right side mirrored).
	var hand := b("LeftHand")
	var hand_rest := skel.get_bone_rest(hand).basis.get_rotation_quaternion()
	skel.set_bone_pose_rotation(hand, hand_rest * Quaternion(Vector3.UP, deg_to_rad(45.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(30.0)))
	await frames(2)
	var wt := mesh.get_blend_shape_value(mesh.find_blend_shape_by_name(&"corr_wrist_twist_l"))
	check(absf(wt - 0.5) < 0.02, "Wrist 45 deg twist (+30 deg bend) -> corr_wrist_twist_l %.3f (want 0.5)" % wt)
	var rhand := b("RightHand")
	skel.set_bone_pose_rotation(rhand, skel.get_bone_rest(rhand).basis.get_rotation_quaternion() * Quaternion(Vector3.UP, deg_to_rad(-90.0)))
	await frames(2)
	var wr := mesh.get_blend_shape_value(mesh.find_blend_shape_by_name(&"corr_wrist_twist_r"))
	check(absf(wr - 1.0) < 0.01, "Mirrored right wrist -90 deg -> corr_wrist_twist_r %.3f" % wr)
	# Signed swing: shoulder raise only counts in one direction.
	var arm := b("LeftArm")
	var arm_rest := skel.get_bone_rest(arm).basis.get_rotation_quaternion()
	skel.set_bone_pose_rotation(arm, arm_rest * Quaternion(Vector3.BACK, deg_to_rad(90.0)))
	await frames(2)
	var up_i := mesh.find_blend_shape_by_name(&"corr_shoulder_up_l")
	var up_w := mesh.get_blend_shape_value(up_i)
	skel.set_bone_pose_rotation(arm, arm_rest * Quaternion(Vector3.BACK, deg_to_rad(-90.0)))
	await frames(2)
	var down_w := mesh.get_blend_shape_value(up_i)
	check(up_w > 0.99 and down_w < 0.01, "Signed swing: +90 deg about the hinge -> %.2f, -90 deg -> %.2f" % [up_w, down_w])
	holder.queue_free()
	await frames(1)

func _correctives_on_hero() -> void:
	# Current hero GLBs carry no corrective shapes: the feature stays dormant and silent.
	var bare := spawn({"correctives_data": Fx.load_json(FIXTURE_JSON)})
	var anim: CharacterAnimator = bare.get_meta("character_animator")
	check(anim.rig().correctives == null, "Hero without corr_* shapes: no driver, no error")
	bare.queue_free()
	await frames(1)

	# Sidecar <hero>.correctives.json next to the model source.
	var holder := spawn({"foot_ik": false}, FIXTURE_SOURCE)
	anim = holder.get_meta("character_animator")
	var mesh := Fx.blend_mesh("CorrectiveProbe", SHAPES)
	(holder.get_child(0) as Node3D).add_child(mesh)
	anim.rebuild_rig()
	var drv = anim.rig().correctives
	check(drv != null and drv.entries.size() == 8, "Sidecar %s drives the corr_* shapes after rebuild_rig()" % FIXTURE_JSON.get_file())
	var knee := b("LeftLeg")
	skel.set_bone_pose_rotation(knee, skel.get_bone_rest(knee).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, deg_to_rad(130.0)))
	await frames(2)
	var kw := mesh.get_blend_shape_value(mesh.find_blend_shape_by_name(&"corr_knee_l"))
	check(absf(kw - 1.0) < 0.01, "Knee 130 deg -> corr_knee_l %.3f" % kw)
	anim.set_feature_enabled(&"correctives", false)
	await frames(2)
	check(mesh.get_blend_shape_value(mesh.find_blend_shape_by_name(&"corr_knee_l")) == 0.0, "correctives switch off zeroes the shapes")
	holder.queue_free()
	await frames(1)

	# glTF extras: the same data under the "correctives" key of a node's extras.
	var ex := spawn({"foot_ik": false})
	anim = ex.get_meta("character_animator")
	var m2 := Fx.blend_mesh("CorrectiveProbe", SHAPES)
	m2.set_meta("extras", {"correctives": (Fx.load_json(FIXTURE_JSON) as Dictionary).correctives})
	(ex.get_child(0) as Node3D).add_child(m2)
	anim.rebuild_rig()
	check(anim.rig().correctives != null and anim.rig().correctives.entries.size() == 8, "glTF extras 'correctives' is read when no sidecar exists")
	var elbow := b("RightForeArm")
	skel.set_bone_pose_rotation(elbow, skel.get_bone_rest(elbow).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, deg_to_rad(125.0)))
	await frames(2)
	var ew := m2.get_blend_shape_value(m2.find_blend_shape_by_name(&"corr_elbow_r"))
	check(absf(ew - 1.0) < 0.01, "Right elbow 125 deg -> corr_elbow_r %.3f" % ew)
	ex.queue_free()
	await frames(1)
