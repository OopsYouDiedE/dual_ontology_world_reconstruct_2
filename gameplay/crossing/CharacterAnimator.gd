class_name CharacterAnimator
extends Node
## Unified runtime character animation controller for the Mixamo 52-bone hero GLBs:
## - AnimationTree BlendSpace1D (idle <-> walk <-> run) + TimeScale foot-speed synchronization
## - Smooth pose state blending + automatic one-shot gesture return-to-idle
## - Axis-agnostic world-space Neck + Head LookAt with realistic human angle limits & damping
## - Randomized idle phase offset so crowds do not breathe in robotic lockstep
## - Lazy AnimationTree activation so unit tests that directly call AnimationPlayer.advance()
##   keep working without interference.
## - Precision rig (CharacterRig, per-character switchable): foot IK grounding (TwoBoneIK3D),
##   forearm / upper-arm twist dispersal (BoneTwistDisperser3D), PSD corrective shapes
##   (CorrectivePoseDriver3D), hem / braid spring bones (SpringBoneSimulator3D)
## - Facial expression layer (FaceExpression): presets, auto blink, look-down lid follow

const Rig := preload("res://gameplay/crossing/CharacterRig.gd")
const Face := preload("res://gameplay/crossing/FaceExpression.gd")
const ONE_SHOT_CLIPS := [&"interact", &"ward", &"repair"]
const Tuning := preload("res://gameplay/player/GameFeel.tres")

var _body: Node3D
var _skeleton: Skeleton3D
var _anim: AnimationPlayer
var _tree: AnimationTree
var _playback: AnimationNodeStateMachinePlayback
var _active := false

var _walk_ref := Tuning.movement.anim_walk_ref
var _run_ref := maxf(_walk_ref + 0.01, Tuning.movement.anim_run_ref)
var _sprint_ref := maxf(_run_ref + 0.01, Tuning.movement.sprint_speed)
var _has_sprint := false
var _stride_curve := PackedVector2Array()
var _slow_ref := 0.0
var _smooth_speed := 0.0
var _pose_clip: StringName = &""
var _pose_blend := 0.0
var _pose_target := 0.0
var _pose_paused := false
var _gesture_clip: StringName = &""
var _gesture_left := 0.0
var _semantic_clip: StringName = &"idle"

# World-space LookAt state (axis-agnostic for the Mixamo hero rigs)
var _neck_idx := -1
var _head_idx := -1
var _has_look_target := false
var _look_target := Vector3.ZERO
var _look_yaw := 0.0
var _look_pitch := 0.0
var _look_weight := 0.0
var _head_fwd_local := Vector3.BACK
var _head_rest_pitch := 0.0

var _rig: Rig
var _face: Face
var _features := {}

## `features` switches the precision rig per character (see CharacterRig.DEFAULT_FEATURES):
## foot_ik, twist, correctives, spring_bones, expression, blink (+ tuning keys). Precedence:
## defaults < parent meta "rig_features" < `features`.
static func attach(parent: Node3D, body: Node3D, skeleton: Skeleton3D, anim: AnimationPlayer, features: Dictionary = {}) -> CharacterAnimator:
	var ctrl := CharacterAnimator.new()
	ctrl.name = "CharacterAnimator"
	ctrl._body = body
	ctrl._skeleton = skeleton
	ctrl._anim = anim
	parent.add_child(ctrl)
	parent.set_meta("character_animator", ctrl)
	ctrl._resolve_head_bones()
	ctrl._build_tree()
	var meta_features: Variant = parent.get_meta("rig_features", {})
	ctrl._features = Rig.merge_features(meta_features if meta_features is Dictionary else {}, features)
	ctrl._build_rig()
	return ctrl

func _build_rig() -> void:
	_rig = Rig.new()
	_rig.build(get_parent() as Node3D, _body, _skeleton, _features)
	_face = Face.new()
	_face.bind(_body)
	_face.blink_enabled = _rig.is_enabled("blink")

## Rebuild the precision rig (e.g. after the skeleton or meshes changed). `features` overrides
## the current set key by key.
func rebuild_rig(features: Dictionary = {}) -> void:
	if _rig != null:
		_rig.teardown()
	_features = Rig.merge_features(_features, features)
	_build_rig()

func rig() -> Rig:
	return _rig

func face() -> Face:
	return _face

## Switch one precision feature at runtime: foot_ik, twist, correctives, spring_bones,
## expression, blink.
func set_feature_enabled(feature: StringName, enabled: bool) -> void:
	_features[str(feature)] = enabled
	match str(feature):
		"expression":
			if _rig != null:
				_rig.features["expression"] = enabled
			if not enabled and _face != null:
				_face.set_expression(&"neutral", 1.0, 0.0)
				_face.blink_enabled = false
				_face.update(0.0)
			elif _face != null:
				_face.blink_enabled = _rig != null and _rig.is_enabled("blink")
		"blink":
			if _rig != null:
				_rig.features["blink"] = enabled
			if _face != null:
				_face.blink_enabled = enabled and is_feature_enabled(&"expression")
		_:
			if _rig != null:
				_rig.set_enabled(str(feature), enabled)

func is_feature_enabled(feature: StringName) -> bool:
	return _rig != null and _rig.is_enabled(str(feature))

## Facial expression: a preset (neutral, duchenne, smirk, sad, focused) or a raw blend shape
## name, at `weight`, reached over `fade` seconds. Missing shapes are ignored. Returns false
## when nothing on this face can show it.
func set_expression(expr_name: StringName, weight: float = 1.0, fade: float = 0.25) -> bool:
	if _face == null or not is_feature_enabled(&"expression"):
		return false
	return _face.set_expression(expr_name, weight, fade)

## Current value of a face blend shape (0 when absent).
func get_expression_weight(shape: StringName) -> float:
	return _face.get_weight(str(shape)) if _face != null else 0.0

func current_expression() -> StringName:
	return _face.current_expression() if _face != null else &"neutral"

## Head pitch (deg, negative = down) measured on the final skeleton pose.
func head_pitch_degrees() -> float:
	return _face.head_pitch_deg if _face != null else 0.0

func _resolve_head_bones() -> void:
	if _skeleton == null:
		return
	for name_try in ["mixamorig_Neck", "mixamorig:Neck", "neck_01", "Neck"]:
		var idx := _skeleton.find_bone(name_try)
		if idx >= 0:
			_neck_idx = idx
			break
	for name_try in ["mixamorig_Head", "mixamorig:Head", "head", "Head"]:
		var idx := _skeleton.find_bone(name_try)
		if idx >= 0:
			_head_idx = idx
			break
	if _head_idx >= 0:
		# Head forward axis in the head bone's frame, from the rest pose (character faces +Z).
		var rest := _skeleton.get_bone_global_rest(_head_idx).basis.orthonormalized()
		_head_fwd_local = (rest.inverse() * Vector3.BACK).normalized()
		_head_rest_pitch = 0.0
	if _neck_idx >= 0 or _head_idx >= 0:
		if not _skeleton.skeleton_updated.is_connected(_on_skeleton_updated):
			_skeleton.skeleton_updated.connect(_on_skeleton_updated)

func _build_tree() -> void:
	if _anim == null or _body == null:
		return
	_tree = AnimationTree.new()
	_tree.name = "LocomotionTree"
	_body.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(_anim)

	var root := AnimationNodeBlendTree.new()

	# 1. Locomotion BlendSpace1D: 0.0 (idle) -> walk_ref (walk) -> run_ref (run) [-> sprint_ref (sprint)]
	_has_sprint = _anim.has_animation(&"sprint")
	var bs := AnimationNodeBlendSpace1D.new()
	if _anim.has_animation(&"walk") and _anim.get_animation(&"walk").has_meta("stride_m"):
		# One common one-second phase, independent of the original clip lengths.
		# Keep even zero-weight nodes advancing so a speed change keeps the lead leg.
		bs.sync = true
		for key in [&"walk_formal", &"walk", &"run", &"sprint"]:
			if not _anim.has_animation(key):
				continue
			var clip := _anim.get_animation(key)
			if clip == null or clip.length <= 0.0001 or not clip.has_meta("stride_m"):
				continue
			var stride := float(clip.get_meta("stride_m"))
			_stride_curve.append(Vector2(stride / clip.length, stride))
		if _stride_curve.size() == 4:
			_slow_ref = _stride_curve[0].x
			_walk_ref = _stride_curve[1].x
			_run_ref = _stride_curve[2].x
			_sprint_ref = _stride_curve[3].x
		else:
			bs.sync = false
			_stride_curve.clear()
	bs.min_space = 0.0
	bs.max_space = _sprint_ref if _has_sprint else _run_ref
	bs.blend_mode = AnimationNodeBlendSpace1D.BLEND_MODE_INTERPOLATED
	if _anim.has_animation(&"idle"):
		var n_idle := AnimationNodeAnimation.new()
		n_idle.animation = &"idle"
		bs.add_blend_point(n_idle, 0.0, -1, &"idle")
	if _anim.has_animation(&"walk"):
		var n_walk := AnimationNodeAnimation.new()
		n_walk.animation = &"walk"
		bs.add_blend_point(n_walk, _walk_ref, -1, &"walk")
	if _anim.has_animation(&"run"):
		var n_run := AnimationNodeAnimation.new()
		n_run.animation = &"run"
		bs.add_blend_point(n_run, _run_ref, -1, &"run")
	if _has_sprint:
		var n_sprint := AnimationNodeAnimation.new()
		n_sprint.animation = &"sprint"
		bs.add_blend_point(n_sprint, _sprint_ref, -1, &"sprint")
	if _slow_ref > 0.0:
		var slow := AnimationNodeAnimation.new()
		slow.animation = &"walk_formal"
		bs.add_blend_point(slow, _slow_ref, -1, &"walk_formal")
		for idx in bs.get_blend_point_count():
			var node := bs.get_blend_point_node(idx) as AnimationNodeAnimation
			if node.animation != &"idle":
				node.use_custom_timeline = true
				node.timeline_length = 1.0
				node.stretch_time_scale = true
				node.loop_mode = Animation.LOOP_LINEAR
	root.add_node(&"loco", bs, Vector2(-420, -100))

	# 2. TimeScale to match stride speed to actual ground velocity (prevents foot sliding)
	var ts := AnimationNodeTimeScale.new()
	root.add_node(&"loco_scale", ts, Vector2(-200, -100))
	root.connect_node(&"loco_scale", 0, &"loco")

	# 3. Pose StateMachine for all contextual actions / gestures / story poses
	var sm := AnimationNodeStateMachine.new()
	var clips := _anim.get_animation_list()
	var added: Array[StringName] = []
	for c in clips:
		var sn := StringName(c)
		if sn == &"RESET":
			continue
		var node := AnimationNodeAnimation.new()
		node.animation = sn
		sm.add_node(sn, node)
		added.append(sn)
	for a in added:
		for b in added:
			if a == b:
				continue
			var trans := AnimationNodeStateMachineTransition.new()
			trans.xfade_time = 0.24
			sm.add_transition(a, b, trans)
	root.add_node(&"pose_sm", sm, Vector2(-420, 140))

	var pose_ts := AnimationNodeTimeScale.new()
	root.add_node(&"pose_scale", pose_ts, Vector2(-200, 140))
	root.connect_node(&"pose_scale", 0, &"pose_sm")

	# 4. Blend2 between Locomotion (0.0) and Pose/Gesture (1.0)
	var blend := AnimationNodeBlend2.new()
	root.add_node(&"pose_blend", blend, Vector2(40, 20))
	root.connect_node(&"pose_blend", 0, &"loco_scale")
	root.connect_node(&"pose_blend", 1, &"pose_scale")
	root.connect_node(&"output", 0, &"pose_blend")

	_tree.tree_root = root
	_tree.active = false  # Activated lazily on first runtime drive call

func activate() -> void:
	if _active or _tree == null:
		return
	_active = true
	_tree.active = true
	_playback = _tree.get("parameters/pose_sm/playback") as AnimationNodeStateMachinePlayback
	if _playback != null and _anim.has_animation(&"idle"):
		_playback.start(&"idle")
	_tree.set("parameters/loco/blend_position", 0.0)
	_tree.set("parameters/loco_scale/scale", 1.0)
	_tree.set("parameters/pose_scale/scale", 1.0)
	_tree.set("parameters/pose_blend/blend_amount", 0.0)

func has_stride_curve() -> bool:
	return not _stride_curve.is_empty()


func stride_phase() -> float:
	if not _active or not has_stride_curve() or _pose_target > 0.0 or _pose_blend > 0.5:
		return -1.0
	return float(_tree.get("parameters/loco/walk/current_position"))


func cycle_rate(speed: float) -> float:
	if _stride_curve.is_empty():
		return 1.0
	# Below the first point the blend with idle already shortens the step.
	var prev := _stride_curve[0]
	if speed < prev.x:
		return lerpf(1.0, prev.x / prev.y, speed / prev.x)
	for i in range(1, _stride_curve.size()):
		var point := _stride_curve[i]
		if speed <= point.x:
			var t := inverse_lerp(prev.x, point.x, speed)
			return speed / lerpf(prev.y, point.y, t)
		prev = point
	return minf(speed / prev.y, 2.2)


## Drive locomotion smoothly from real planar speed (m/s).
## Clears non-timed poses automatically when speed > 0.18 unless a pose is explicitly held.
func drive_locomotion(planar_speed: float, delta: float) -> void:
	activate()
	var spd_rate := 18.0 if planar_speed < _smooth_speed else 12.0
	_smooth_speed = lerpf(_smooth_speed, maxf(0.0, planar_speed), 1.0 - exp(-spd_rate * maxf(delta, 0.001)))
	if planar_speed < 0.05 and _smooth_speed < 0.06:
		_smooth_speed = 0.0
	var top_ref := _sprint_ref if _has_sprint else _run_ref
	var blend_pos := clampf(_smooth_speed, 0.0, top_ref)
	_tree.set("parameters/loco/blend_position", blend_pos)

	# Match the blended stride distance to measured movement.
	var scale := 1.0
	if has_stride_curve():
		scale = cycle_rate(_smooth_speed)
	elif _smooth_speed > 0.14:
		if _smooth_speed < _walk_ref:
			scale = clampf(_smooth_speed / _walk_ref, 0.72, 1.0)
		elif _smooth_speed <= top_ref:
			var t := (_smooth_speed - _walk_ref) / maxf(0.01, top_ref - _walk_ref)
			var ref_spd := lerpf(_walk_ref, top_ref, t)
			scale = clampf(_smooth_speed / ref_spd, 0.85, 1.35)
		else:
			scale = clampf(_smooth_speed / top_ref, 1.0, 2.0)
	_tree.set("parameters/loco_scale/scale", scale)

	if _pose_target < 0.5 and _gesture_left <= 0.0:
		if _has_sprint and _smooth_speed > (_run_ref + _sprint_ref) * 0.50:
			_semantic_clip = &"sprint"
		elif _smooth_speed > (_walk_ref + _run_ref) * 0.52:
			_semantic_clip = &"run"
		elif _smooth_speed > 0.18:
			_semantic_clip = &"walk"
		else:
			_semantic_clip = &"idle"

## Hold a contextual pose (watch_plate, examine, listen, peek, gate_effort, signal, ward, repair).
## Pass &"" or &"idle" to release back to locomotion.
func set_pose(clip: StringName, speed: float = 1.0, force_restart: bool = false) -> void:
	activate()
	if clip == &"" or clip == &"idle":
		clear_pose()
		return
	if _anim == null or not _anim.has_animation(clip):
		return
	_gesture_left = 0.0
	_gesture_clip = &""
	_pose_paused = false
	_pose_target = 1.0
	_tree.set("parameters/pose_scale/scale", speed)
	if _pose_clip != clip or force_restart:
		_pose_clip = clip
		if _playback != null:
			if force_restart:
				_playback.start(clip, true)
			else:
				_playback.travel(clip)
	_semantic_clip = clip

func clear_pose() -> void:
	if not _active:
		return
	_pose_target = 0.0
	_pose_clip = &""
	_pose_paused = false
	_tree.set("parameters/pose_scale/scale", 1.0)
	if _has_sprint and _smooth_speed > (_run_ref + _sprint_ref) * 0.50:
		_semantic_clip = &"sprint"
	elif _smooth_speed > (_walk_ref + _run_ref) * 0.52:
		_semantic_clip = &"run"
	elif _smooth_speed > 0.18:
		_semantic_clip = &"walk"
	else:
		_semantic_clip = &"idle"

## Pause the currently held pose (e.g., holding kneeling pose during collapse()).
func pause_pose(paused: bool) -> void:
	activate()
	_pose_paused = paused
	_tree.set("parameters/pose_scale/scale", 0.0 if paused else 1.0)

## Play a timed gesture (e.g., talk, signal, interact) that automatically fades back to idle/locomotion.
func play_gesture(clip: StringName, duration: float = -1.0, speed: float = 1.0) -> void:
	activate()
	if _anim == null or not _anim.has_animation(clip):
		return
	var anim_len := _anim.get_animation(clip).length
	var clip_dur := anim_len / maxf(0.1, speed)
	var total_dur := duration if duration > 0.0 else clip_dur
	# Begin crossfade before the final frame so non-looping clips do not freeze for 0.42s.
	var fade_lead := minf(0.36, total_dur * 0.40)
	_gesture_clip = clip
	_gesture_left = maxf(0.05, total_dur - fade_lead)
	_pose_clip = clip
	_pose_target = 1.0
	_pose_paused = false
	_tree.set("parameters/pose_scale/scale", speed)
	if _playback != null:
		_playback.start(clip, true)
	_semantic_clip = clip

## Smoothly track a world-space point with Neck + Head (axis-agnostic).
func set_look_target(world_pos: Vector3) -> void:
	_has_look_target = true
	_look_target = world_pos

func clear_look_target() -> void:
	_has_look_target = false

func current_clip() -> StringName:
	if not _active and _anim != null:
		return StringName(_anim.current_animation)
	return _semantic_clip

func is_gesture_active() -> bool:
	return _gesture_left > 0.0

func has_clip(clip: StringName) -> bool:
	return _anim != null and _anim.has_animation(clip)

func current_pose() -> StringName:
	return _pose_clip if _pose_target >= 0.5 else &""

func _process(delta: float) -> void:
	if _rig != null:
		_rig.update(delta, _smooth_speed)
	if _face != null and is_feature_enabled(&"expression"):
		_face.update(delta)
	if _active and is_instance_valid(_tree):
		if _gesture_left > 0.0:
			_gesture_left -= delta
			if _gesture_left <= 0.0:
				_gesture_left = 0.0
				_gesture_clip = &""
				clear_pose()
		# Smooth linear-progress + smoothstep crossfade (0.24s in, 0.42s out -> zero 1-frame arm snap!)
		var step := (delta / 0.24) if _pose_target > _pose_blend else (delta / 0.42)
		_pose_blend = move_toward(_pose_blend, _pose_target, step)
		var smooth_b := _pose_blend * _pose_blend * (3.0 - 2.0 * _pose_blend)
		_tree.set("parameters/pose_blend/blend_amount", smooth_b)

	# Update damped LookAt angles
	var target_w := 0.0
	var want_yaw := 0.0
	var want_pitch := 0.0
	if _has_look_target and is_instance_valid(_body) and _body.is_inside_tree() and is_instance_valid(_skeleton):
		var head_pos := _body.global_position + Vector3(0.0, 1.55, 0.0)
		if _head_idx >= 0:
			head_pos = (_skeleton.global_transform * _skeleton.get_bone_global_pose(_head_idx)).origin
		var to_target := _look_target - head_pos
		var flat_len := Vector2(to_target.x, to_target.z).length()
		if flat_len > 0.25 and flat_len < 12.0:
			# Character forward in world space (+Z of parent/body)
			var fwd := _body.global_transform.basis.z
			fwd.y = 0.0
			if fwd.length_squared() > 0.001:
				fwd = fwd.normalized()
				var right := Vector3.UP.cross(fwd).normalized()
				var flat_dir := Vector3(to_target.x, 0.0, to_target.z).normalized()
				var rel_yaw := atan2(flat_dir.dot(right), flat_dir.dot(fwd))
				# Only engage natural gaze when target is within front ~110 deg hemisphere
				if absf(rel_yaw) < 1.9:
					want_yaw = clampf(rel_yaw, -0.88, 0.88)
					want_pitch = clampf(atan2(to_target.y, flat_len), -0.36, 0.32)
					target_w = 1.0
	var damp := 1.0 - exp(-6.5 * delta)
	_look_weight = lerpf(_look_weight, target_w, damp)
	_look_yaw = lerpf(_look_yaw, want_yaw, damp)
	_look_pitch = lerpf(_look_pitch, want_pitch, damp)

func _exit_tree() -> void:
	if _skeleton != null and is_instance_valid(_skeleton) and _skeleton.skeleton_updated.is_connected(_on_skeleton_updated):
		_skeleton.skeleton_updated.disconnect(_on_skeleton_updated)

func _on_skeleton_updated() -> void:
	# Guard additive look-at behind an active AnimationTree so bone rotations never accumulate
	# frame-over-frame when the tree is inactive and no longer resets poses each tick.
	if _active and _tree != null and _tree.active and _look_weight >= 0.01 and is_instance_valid(_skeleton) and is_instance_valid(_body) and _body.is_inside_tree():
		_apply_look_at()
	if _face != null and _head_idx >= 0 and is_instance_valid(_skeleton) and _skeleton.is_inside_tree():
		var head_b := _skeleton.global_transform.basis.orthonormalized() * _skeleton.get_bone_global_pose(_head_idx).basis.orthonormalized()
		var fwd := (head_b * _head_fwd_local).normalized()
		_face.head_pitch_deg = rad_to_deg(asin(clampf(fwd.y, -1.0, 1.0))) - _head_rest_pitch

func _apply_look_at() -> void:
	var skel_basis := _skeleton.global_transform.basis.orthonormalized()
	var body_right := _body.global_transform.basis.x.normalized()
	# Apply 35% of gaze to Neck and 65% to Head in world space (100% bone-axis agnostic!)
	if _neck_idx >= 0:
		_apply_world_bone_delta(_neck_idx, skel_basis, body_right, _look_yaw * 0.35 * _look_weight, _look_pitch * 0.30 * _look_weight)
	if _head_idx >= 0:
		_apply_world_bone_delta(_head_idx, skel_basis, body_right, _look_yaw * 0.65 * _look_weight, _look_pitch * 0.60 * _look_weight)

func _apply_world_bone_delta(bone_idx: int, skel_basis: Basis, body_right: Vector3, yaw: float, pitch: float) -> void:
	if absf(yaw) < 0.002 and absf(pitch) < 0.002:
		return
	var delta_w := Quaternion(Vector3.UP, yaw) * Quaternion(body_right, -pitch)
	var parent_idx := _skeleton.get_bone_parent(bone_idx)
	var parent_w_basis := skel_basis
	if parent_idx >= 0:
		parent_w_basis = skel_basis * _skeleton.get_bone_global_pose(parent_idx).basis.orthonormalized()
	var bone_w_basis := skel_basis * _skeleton.get_bone_global_pose(bone_idx).basis.orthonormalized()
	var new_bone_w_q := delta_w * bone_w_basis.get_rotation_quaternion()
	var new_local_q := parent_w_basis.get_rotation_quaternion().inverse() * new_bone_w_q
	_skeleton.set_bone_pose_rotation(bone_idx, new_local_q.normalized())
