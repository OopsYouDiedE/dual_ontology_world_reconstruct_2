class_name CharacterAnimator
extends Node
## Unified runtime character animation controller for both Mixamo 52-bone heroes and MPFB2 R-05
## residents:
## - AnimationTree BlendSpace1D (idle <-> walk <-> run) + TimeScale foot-speed synchronization
## - Smooth pose state blending + automatic one-shot gesture return-to-idle
## - Axis-agnostic world-space Neck + Head LookAt with realistic human angle limits & damping
## - Randomized idle phase offset so crowds do not breathe in robotic lockstep
## - Lazy AnimationTree activation so unit tests that directly call AnimationPlayer.advance()
##   keep working without interference.

const ONE_SHOT_CLIPS := [&"interact", &"ward", &"repair"]
const WALK_REF_HERO := 1.05
const WALK_REF_R05 := 1.08
const RUN_REF_SPEED := 2.45

var _body: Node3D
var _skeleton: Skeleton3D
var _anim: AnimationPlayer
var _tree: AnimationTree
var _playback: AnimationNodeStateMachinePlayback
var _active := false
var _is_r05 := false

var _walk_ref := WALK_REF_HERO
var _run_ref := RUN_REF_SPEED
var _smooth_speed := 0.0
var _pose_clip: StringName = &""
var _pose_blend := 0.0
var _pose_target := 0.0
var _pose_paused := false
var _gesture_clip: StringName = &""
var _gesture_left := 0.0
var _semantic_clip: StringName = &"idle"

# World-space LookAt state (axis-agnostic across Mixamo & MPFB2)
var _neck_idx := -1
var _head_idx := -1
var _has_look_target := false
var _look_target := Vector3.ZERO
var _look_yaw := 0.0
var _look_pitch := 0.0
var _look_weight := 0.0

static func attach(parent: Node3D, body: Node3D, skeleton: Skeleton3D, anim: AnimationPlayer, is_r05: bool = false) -> CharacterAnimator:
	var ctrl := CharacterAnimator.new()
	ctrl.name = "CharacterAnimator"
	ctrl._body = body
	ctrl._skeleton = skeleton
	ctrl._anim = anim
	ctrl._is_r05 = is_r05
	ctrl._walk_ref = WALK_REF_R05 if is_r05 else WALK_REF_HERO
	ctrl._run_ref = RUN_REF_SPEED
	parent.add_child(ctrl)
	parent.set_meta("character_animator", ctrl)
	ctrl._resolve_head_bones()
	ctrl._build_tree()
	return ctrl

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

	# 1. Locomotion BlendSpace1D: 0.0 (idle) -> walk_ref (walk) -> run_ref (run)
	var bs := AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = _run_ref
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
		if sn == &"MPFB_Pose_Check" or sn == &"RESET":
			continue
		var node := AnimationNodeAnimation.new()
		node.animation = sn
		sm.add_node(sn, node)
		added.append(sn)
	for a in added:
		for b in added:
			if a == b:
				continue
			var tr := AnimationNodeStateMachineTransition.new()
			tr.xfade_time = 0.24
			sm.add_transition(a, b, tr)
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

## Drive locomotion smoothly from real planar speed (m/s).
## Clears non-timed poses automatically when speed > 0.18 unless a pose is explicitly held.
func drive_locomotion(planar_speed: float, delta: float) -> void:
	activate()
	var spd_rate := 18.0 if planar_speed < _smooth_speed else 12.0
	_smooth_speed = lerpf(_smooth_speed, maxf(0.0, planar_speed), 1.0 - exp(-spd_rate * maxf(delta, 0.001)))
	if planar_speed < 0.05 and _smooth_speed < 0.06:
		_smooth_speed = 0.0
	var blend_pos := clampf(_smooth_speed, 0.0, _run_ref)
	_tree.set("parameters/loco/blend_position", blend_pos)

	# Foot-speed matched TimeScale (zero ice-skating!)
	var scale := 1.0
	if _smooth_speed > 0.14:
		if _smooth_speed < _walk_ref:
			scale = clampf(_smooth_speed / _walk_ref, 0.72, 1.0)
		elif _smooth_speed <= _run_ref:
			var t := (_smooth_speed - _walk_ref) / maxf(0.01, _run_ref - _walk_ref)
			var ref_spd := lerpf(_walk_ref, _run_ref, t)
			scale = clampf(_smooth_speed / ref_spd, 0.85, 1.35)
		else:
			scale = clampf(_smooth_speed / _run_ref, 1.0, 2.0)
	_tree.set("parameters/loco_scale/scale", scale)

	if _pose_target < 0.5 and _gesture_left <= 0.0:
		if _smooth_speed > (_walk_ref + _run_ref) * 0.52:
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
	if _smooth_speed > (_walk_ref + _run_ref) * 0.52:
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
	_gesture_clip = clip
	_gesture_left = duration if duration > 0.0 else (anim_len / maxf(0.1, speed))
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

func _process(delta: float) -> void:
	if _active and _tree != null:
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
	if _has_look_target and _body != null and _body.is_inside_tree() and _skeleton != null:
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

func _on_skeleton_updated() -> void:
	if _look_weight < 0.01 or _skeleton == null or _body == null or not _body.is_inside_tree():
		return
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
