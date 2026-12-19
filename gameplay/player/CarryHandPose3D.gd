extends SkeletonModifier3D
## Runs after mocap and the cast rig. Rest geometry defines the grip frame and the signed
## hinge of each phalanx; Blender bone roll and mirrored local axes can differ by digit.

const DIGITS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
const LANTERN_CURL := [Vector3(24, 13, 11), Vector3(36, 32, 20), Vector3(42, 39, 22),
	Vector3(41, 38, 24), Vector3(36, 36, 24)]
const WATCH_CURL := [Vector3(16, 10, 7), Vector3(10, 9, 5), Vector3(4, 5, 4),
	Vector3(8, 11, 7), Vector3(13, 15, 9)]
const TWO_HAND_CURL := [Vector3(14, 10, 6), Vector3(18, 16, 10), Vector3(20, 18, 11),
	Vector3(19, 17, 11), Vector3(16, 15, 10)]
const CLOSE_DELAY := [0.22, 0.10, 0.14, 0.19, 0.24]
const OPEN_DEGREES := Vector3(-10, -7, -5)

class Grip:
	var wrist := -1
	var upper := -1
	var fore := -1
	var digits: Array[PackedInt32Array] = []
	var hinges: Array[PackedVector3Array] = []
	var bone_frame := Basis.IDENTITY
	var contact := Vector3.ZERO
	var socket: Node3D
	var prop: Node3D
	var progress := 0.0

var shoulder_offset := Vector3.ZERO
var _grips: Array[Grip] = []
var _facing: Node3D
var read_amount := 0.0
var auto_sleep_when_idle := false
var push_cart: Node3D
var tool: Node3D
var gliding := false
var swimming := false
var _stroke := 0.0
var _swim_weight := 0.0
var _swim_effort := 0.0
var _suspension := 0.0
var _legs: Array[PackedInt32Array] = []
var _two_hand_prop: Node3D = null
var _two_hand_half_width := 0.20
var _two_hand_center_y := 0.0
var _two_hand_progress := 0.0
var _last_two_hand_local_pos := Vector3(0.0, 1.02, -0.52)
var _carry_sway_phase := 0.0
var _carry_move_speed := 0.0
var _throw_charge_ratio := 0.0
var _throw_follow_through := 0.0

func configure(skel: Skeleton3D, body_facing: Node3D, lantern_socket: Node3D, watch_socket: Node3D) -> void:
	_facing = body_facing
	_legs.clear()
	for side in ["Left", "Right"]:
		var suffix := ".L" if side == "Left" else ".R"
		_legs.append(PackedInt32Array([_find(skel, side+"UpLeg", "thigh01"+suffix),
			_find(skel, side+"Leg", "calf01"+suffix), _find(skel, side+"Foot", "foot"+suffix)]))
	_grips = [_bind(skel, true, lantern_socket), _bind(skel, false, watch_socket)]

func set_item(hand_index: int, prop: Node3D) -> void:
	if hand_index >= 0 and hand_index < _grips.size():
		_grips[hand_index].prop = prop
		if is_instance_valid(prop):
			active = true

func set_two_handed_item(prop: Node3D, half_width: float = 0.20) -> void:
	_two_hand_prop = prop if is_instance_valid(prop) else null
	var safe_hw := half_width if is_finite(half_width) else 0.20
	_two_hand_half_width = clampf(safe_hw, 0.08, 0.45)
	if is_instance_valid(_two_hand_prop):
		active = true
		var cy := 0.0
		if _two_hand_prop.has_method("get_half_height"):
			cy = float(_two_hand_prop.call("get_half_height"))
		elif _two_hand_prop.has_method("get_crate_dimension"):
			cy = float(_two_hand_prop.call("get_crate_dimension")) * 0.5
		_two_hand_center_y = clampf(cy, 0.0, 1.5) if is_finite(cy) else 0.0
		if is_instance_valid(_facing) and _two_hand_prop.is_inside_tree():
			var prop_center_world := _two_hand_prop.global_transform * Vector3(0.0, _two_hand_center_y, 0.0)
			var local_p := _facing.to_local(prop_center_world)
			if local_p.is_finite():
				_last_two_hand_local_pos = local_p
	else:
		_two_hand_center_y = 0.0
		_throw_charge_ratio = 0.0


func set_two_handed_throw_feedback(charge_ratio: float, move_speed: float = 0.0) -> void:
	_throw_charge_ratio = clampf(charge_ratio, 0.0, 1.0) if is_finite(charge_ratio) else 0.0
	_carry_move_speed = maxf(move_speed, 0.0) if is_finite(move_speed) else 0.0


func trigger_two_handed_throw_release(strength: float = 1.0) -> void:
	_throw_charge_ratio = 0.0
	var safe_s := strength if is_finite(strength) else 1.0
	_throw_follow_through = clampf(safe_s, 0.25, 1.0)
	active = true

func _bind(skel: Skeleton3D, left: bool, socket: Node3D) -> Grip:
	var g := Grip.new()
	g.socket = socket
	var side := "Left" if left else "Right"
	var suffix := ".L" if left else ".R"
	g.wrist = _find(skel, side + "Hand", "wrist" + suffix)
	if g.wrist < 0:
		return g
	# Default MPFB splits the upper and lower arms into twist segments; rotate the proximal
	# joints while letting the intermediate pose offsets follow their original hierarchy.
	g.upper = _find(skel, side + "Arm", "upperarm01" + suffix)
	g.fore = _find(skel, side + "ForeArm", "lowerarm01" + suffix)
	for d in DIGITS.size():
		var chain := PackedInt32Array()
		for j in 3:
			chain.append(_find(skel, side + "Hand" + DIGITS[d] + str(j + 1),
				"finger%d-%d%s" % [d + 1, j + 1, suffix]))
		g.digits.append(chain)
	if g.digits[1][0] < 0 or g.digits[2][0] < 0 or g.digits[4][0] < 0:
		return g
	var wrist_rest := skel.get_bone_global_rest(g.wrist)
	var index := skel.get_bone_global_rest(g.digits[1][0]).origin
	var middle := skel.get_bone_global_rest(g.digits[2][0]).origin
	var pinky := skel.get_bone_global_rest(g.digits[4][0]).origin
	var fingers := ((index + middle + pinky) / 3.0 - wrist_rest.origin).normalized()
	var inward := fingers.cross(index - pinky).normalized() * (1.0 if left else -1.0)
	if inward.is_zero_approx():
		return g
	var frame := _palm_frame(fingers, inward)
	var palm_length := (middle - wrist_rest.origin).dot(fingers)
	var to_bone := wrist_rest.basis.orthonormalized().inverse()
	g.bone_frame = to_bone * frame
	# Left: top of the bail ring seats against the index/middle hook. Right: the case is
	# supported above the palm, with the near rim under the thumb and index.
	var contact := fingers * palm_length * (1.08 if left else 0.68) + inward * (0.022 if left else 0.017)
	if left:
		contact += (index - pinky).normalized() * 0.010
	g.contact = to_bone * contact
	for d in DIGITS.size():
		var chain := g.digits[d]
		var axes := PackedVector3Array()
		for j in 3:
			var hinge := Vector3.ZERO
			if chain[j] >= 0:
				var bone := skel.get_bone_global_rest(chain[j])
				var local := bone.basis.orthonormalized().inverse()
				# The exported skeleton has no terminal End joints; their +Y points down
				# the phalanx, confirmed on the production rest and the MPFB Blender rig.
				var along := bone.basis.y.normalized()
				if j < 2 and chain[j + 1] >= 0:
					along = bone.origin.direction_to(skel.get_bone_global_rest(chain[j + 1]).origin)
				var toward := inward
				if d == 0:
					toward = inward + (middle - bone.origin).normalized() * 0.85
				hinge = local * along.cross(toward).normalized()
			axes.append(hinge)
		g.hinges.append(axes)
	return g

static func _find(skel: Skeleton3D, mixamo: String, mpfb: String) -> int:
	# Godot sanitizes ':' on import; accept the original spelling for generated skeletons.
	for prefix in ["mixamorig_", "mixamorig:", ""]:
		var i := skel.find_bone(prefix + mixamo)
		if i >= 0:
			return i
	return skel.find_bone(mpfb)

static func _palm_frame(fingers: Vector3, inward: Vector3) -> Basis:
	return Basis(fingers.cross(inward).normalized(), fingers, inward)

func swim(in_water: bool, speed: float, dt: float) -> void:
	swimming = in_water
	if not in_water and _swim_weight <= 0:
		return
	if in_water:
		active = true
	_swim_effort = move_toward(_swim_effort, clampf(speed/3.75,0,1), dt*5.5)
	_swim_weight = move_toward(_swim_weight, float(in_water), dt*6.8)
	_stroke = fposmod(_stroke + dt * (3.05 + _swim_effort*5.25), TAU)


func _has_active_single_hand_grip() -> bool:
	for g in _grips:
		if is_instance_valid(g.prop) and g.prop.get_parent() == g.socket:
			return true
	return false

func _process_modification_with_delta(delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or _grips.is_empty():
		influence = 0.0
		return
	var safe_dt := delta if (is_finite(delta) and delta > 0.0) else 0.0
	if is_instance_valid(push_cart) and push_cart.is_inside_tree() and push_cart.is_being_pushed():
		var bar: Transform3D = push_cart.get_handle_world_transform()
		var local := skel.global_transform.affine_inverse()
		influence = minf(1.0, influence + safe_dt * 7.0)
		for i in 2:
			var grip := _grips[i]
			_pose_two_handed_arm(skel, grip, i == 0, bar.origin, bar.basis, local, local.basis.orthonormalized(), 1.0, true)
			if not grip.hinges.is_empty():
				_curl_two_handed(skel, grip, 1.0)
		return
	var using_tool: bool = is_instance_valid(tool) and is_instance_valid(tool.model) and tool.model.visible and not is_instance_valid(_two_hand_prop)
	_suspension = move_toward(_suspension, float(using_tool and gliding), safe_dt*6.0)
	var max_progress := 1.0 if using_tool else _suspension
	for g in _grips:
		if g.prop != null and not is_instance_valid(g.prop):
			g.prop = null
		var held := is_instance_valid(g.prop) and is_instance_valid(g.socket) and g.prop.get_parent() == g.socket
		if safe_dt > 0.0:
			g.progress = move_toward(g.progress, 1.0 if held else 0.0, safe_dt / (0.21 if held else 0.16))
		max_progress = maxf(max_progress, g.progress)

	if _two_hand_prop != null and not is_instance_valid(_two_hand_prop):
		_two_hand_prop = null
		_two_hand_center_y = 0.0
		_throw_charge_ratio = 0.0
	var two_held := is_instance_valid(_two_hand_prop) and _two_hand_prop.is_inside_tree()
	if safe_dt > 0.0:
		_two_hand_progress = move_toward(_two_hand_progress, 1.0 if two_held else 0.0, safe_dt / (0.22 if two_held else 0.18))
		if _throw_follow_through > 0.0:
			_throw_follow_through = move_toward(_throw_follow_through, 0.0, safe_dt / 0.24)
	if two_held and is_instance_valid(_facing):
		var prop_center_world := _two_hand_prop.global_transform * Vector3(0.0, _two_hand_center_y, 0.0)
		var local_p := _facing.to_local(prop_center_world)
		if local_p.is_finite():
			_last_two_hand_local_pos = local_p
	elif not two_held:
		_throw_charge_ratio = 0.0
	if not _last_two_hand_local_pos.is_finite():
		_last_two_hand_local_pos = Vector3(0.0, 1.02, -0.52)
	var two_eff := maxf(_two_hand_progress, _throw_follow_through * 0.75)
	max_progress = maxf(maxf(max_progress, two_eff), _swim_weight)

	if max_progress <= 0.0:
		influence = 0.0
		_carry_sway_phase = 0.0
		# The skeleton may evaluate immediately with zero delta after reparenting.
		# Do not put the modifier to sleep before the first pickup blend can run.
		if auto_sleep_when_idle and not two_held and not is_instance_valid(tool) and not _has_active_single_hand_grip():
			active = false
		return
	# Drive SkeletonModifier3D.influence from the active pickup envelope so Skeleton3D handles
	# the primary blend instead of double-lerping per bone.
	influence = smoothstep(0.0, 1.0, max_progress)
	var inv_env := 1.0 / maxf(max_progress, 0.001)
	if _swim_weight > 0 and is_instance_valid(_facing):
		_swim_pose(skel, _swim_weight * inv_env, using_tool, two_eff)
	if two_eff > 0.0 and _grips.size() >= 2 and is_instance_valid(_facing):
		var two_w := clampf(two_eff * inv_env, 0.0, 1.0)
		if safe_dt > 0.0:
			var sway_freq := 1.8 + clampf(_carry_move_speed, 0.0, 4.0) * 0.9
			_carry_sway_phase = fposmod(_carry_sway_phase + safe_dt * sway_freq, TAU)
		var sway_scale := (1.0 - _throw_charge_ratio * 0.6) * _two_hand_progress
		var local_offset := Vector3(
			sin(_carry_sway_phase * 0.5) * 0.009 * sway_scale,
			sin(_carry_sway_phase) * 0.011 * sway_scale + 0.045 * _throw_charge_ratio + 0.06 * _throw_follow_through,
			0.11 * _throw_charge_ratio - 0.18 * _throw_follow_through
		)
		var center_world := _facing.to_global(_last_two_hand_local_pos + local_offset)
		var facing_basis := _facing.global_basis.orthonormalized()
		var to_skeleton := skel.global_transform.affine_inverse()
		var to_skel_basis := to_skeleton.basis.orthonormalized()
		if two_held and _two_hand_prop.has_method("get_folded_length") and _grips[1].upper >= 0:
			# Follow the animated shoulder and brace the forward rail with the
			# right palm. Leave the other arm on its locomotion track.
			var shoulder := skel.global_transform * skel.get_bone_global_pose(_grips[1].upper).origin
			var socket := _two_hand_prop.get_parent_node_3d()
			var rail := Vector3(-_two_hand_prop.get_ladder_width() * 0.5 + 0.018, _two_hand_prop.get_folded_length() * 0.5, 0.0)
			if is_instance_valid(socket) and is_instance_valid(_facing):
				socket.position = _facing.to_local(shoulder) + shoulder_offset - socket.basis * rail
			var grip_point := _two_hand_prop.to_global(rail + Vector3(-0.02, 0.34, 0.0))
			_pose_two_handed_arm(skel, _grips[1], false, grip_point, facing_basis, to_skeleton, to_skel_basis, two_w, false, true, true)
			if not _grips[1].hinges.is_empty():
				_curl_two_handed(skel, _grips[1], two_w)
			return
		for i in 2:
			var g := _grips[i]
			# Fingerless whitebox rigs still have a shoulder, elbow and wrist.
			_pose_two_handed_arm(skel, g, i == 0, center_world, facing_basis, to_skeleton, to_skel_basis, two_w)
			if not g.hinges.is_empty():
				_curl_two_handed(skel, g, two_w)
		return
	if _suspension > 0.0:
		_hang_under_canopy(skel, smoothstep(0.0, 1.0, _suspension))
	if using_tool:
		if tool.has_method("unfurl_pose") and _grips[1].progress <= 0.0 and is_instance_valid(_facing):
			var turn: float = tool.unfurl_pose()
			var arm := _grips[1]
			var axes := (skel.global_basis.inverse() * _facing.global_basis).orthonormalized()
			if mini(arm.upper, mini(arm.fore,arm.wrist)) >= 0:
				_suspend_segment(skel, arm.upper, arm.fore, axes*Vector3(0.91,-0.41,0.32), absf(turn))
				_suspend_segment(skel, arm.fore, arm.wrist, axes*Vector3(0.42,0.24,-0.82), absf(turn))
		var local := skel.global_transform.affine_inverse()
		var grip := _grips[0 if tool.wrist_mounted else 1]
		_pose_two_handed_arm(skel, grip, tool.wrist_mounted, tool.hand_target(), tool.model.global_basis, local, local.basis.orthonormalized(), 1.0, false, true)
		if tool.wrist_mounted and grip.fore >= 0 and grip.wrist >= 0:
			var wrist := skel.global_transform * skel.get_bone_global_pose(grip.wrist).origin
			var elbow := skel.global_transform * skel.get_bone_global_pose(grip.fore).origin
			tool.fit_wrist(wrist, elbow)
		if not grip.hinges.is_empty():
			_curl(skel, grip, tool.wrist_mounted, 1.0, 1.0)
	for i in _grips.size():
		if using_tool and i == (0 if tool.wrist_mounted else 1):
			continue
		var g := _grips[i]
		if g.progress <= 0.0 or g.hinges.is_empty():
			continue
		var rel_weight := clampf(g.progress * inv_env, 0.0, 1.0)
		_pose_arm(skel, g, i == 0, rel_weight)
		_curl(skel, g, i == 0, rel_weight)

func _pose_two_handed_arm(
	skel: Skeleton3D,
	g: Grip,
	left: bool,
	center_world: Vector3,
	facing_basis: Basis,
	to_skeleton: Transform3D,
	to_skel_basis: Basis,
	weight: float,
	pushing := false,
	single_tool := false,
	under_rail := false
) -> void:
	if g.upper < 0 or g.fore < 0 or g.wrist < 0:
		return
	var side_sign := -1.0 if left else 1.0
	# Left palm faces right (+X) and right palm faces left (-X), with slight upward cradle tilt.
	var fingers := (facing_basis * Vector3(-side_sign * 0.08, 0.12, -1.0)).normalized()
	var inward := (facing_basis * Vector3(-side_sign, 0.18, 0.0)).normalized()
	if under_rail:
		fingers = -facing_basis.x
		inward = facing_basis.y
	if pushing:
		fingers = -facing_basis.z
		inward = -facing_basis.y
	inward = (inward - fingers * inward.dot(fingers)).normalized()
	if inward.is_zero_approx():
		return
	var bone_basis := to_skel_basis * _palm_frame(fingers, inward) * g.bone_frame.inverse()
	var world_contact := center_world \
		+ facing_basis.x * (side_sign * (_two_hand_half_width + 0.015)) \
		+ facing_basis.z * 0.03 \
		- facing_basis.y * 0.02
	if pushing:
		world_contact = center_world + facing_basis.x * side_sign * 0.205 + facing_basis.y * 0.021
	if single_tool:
		world_contact = center_world
	var target := to_skeleton * world_contact - bone_basis * g.contact
	var upper := skel.get_bone_global_pose(g.upper)
	var fore := skel.get_bone_global_pose(g.fore)
	var wrist := skel.get_bone_global_pose(g.wrist)
	var a := upper.origin.distance_to(fore.origin)
	var b := fore.origin.distance_to(wrist.origin)
	if minf(a, b) < 0.001:
		return
	var goal := target if weight >= 0.999 else wrist.origin.lerp(target, weight)
	var reach := goal - upper.origin
	var axis := reach.normalized() if reach.length_squared() > 0.000001 else upper.origin.direction_to(wrist.origin)
	var distance := clampf(reach.length(), absf(a - b) + 0.001, a + b - 0.001)
	var pole_world := facing_basis * Vector3(side_sign * 0.85, -0.85, 0.45)
	var pole := to_skeleton.basis * pole_world
	var animated_pole := fore.origin - upper.origin
	animated_pole -= animated_pole.dot(axis) * axis
	animated_pole = animated_pole.normalized() if animated_pole.length_squared() > 1e-8 else Vector3.ZERO
	pole -= pole.dot(axis) * axis
	pole = pole.normalized() if pole.length_squared() > 1e-8 else Vector3.DOWN
	if not animated_pole.is_zero_approx() and animated_pole.dot(pole) > -0.8 and weight < 0.999:
		var blended := animated_pole.lerp(pole, weight)
		if blended.length_squared() > 1e-8:
			pole = blended.normalized()
	var along := (a * a - b * b + distance * distance) / (2.0 * distance)
	var elbow := upper.origin + axis * along + pole * sqrt(maxf(0.0, a * a - along * along))
	_aim_segment(skel, g.upper, fore.origin - upper.origin, elbow - upper.origin)
	fore = skel.get_bone_global_pose(g.fore)
	wrist = skel.get_bone_global_pose(g.wrist)
	_aim_segment(skel, g.fore, wrist.origin - fore.origin, upper.origin + axis * distance - fore.origin)
	var base := skel.get_bone_global_pose(g.wrist)
	var target_wrist := bone_basis if weight >= 0.999 else wrist.basis.orthonormalized().slerp(bone_basis, weight)
	base.basis = target_wrist.scaled_local(base.basis.get_scale())
	skel.set_bone_global_pose(g.wrist, base)

func _curl_two_handed(skel: Skeleton3D, g: Grip, weight: float) -> void:
	for d in DIGITS.size():
		var delay: float = CLOSE_DELAY[d] * 0.7
		var closed := smoothstep(delay, 0.85 + 0.03 * d, _two_hand_progress)
		var pre_shape := smoothstep(0.0, 0.22, _two_hand_progress) * (1.0 - closed)
		var degrees: Vector3 = TWO_HAND_CURL[d]
		for j in 3:
			var bone := g.digits[d][j]
			var hinge := g.hinges[d][j]
			if bone < 0 or hinge.is_zero_approx():
				continue
			var angle := deg_to_rad(degrees[j] * closed + OPEN_DEGREES[j] * pre_shape)
			var authored := skel.get_bone_rest(bone).basis.get_rotation_quaternion() * Quaternion(hinge, angle)
			if weight >= 0.999:
				skel.set_bone_pose_rotation(bone, authored)
			else:
				var animated := skel.get_bone_pose_rotation(bone)
				skel.set_bone_pose_rotation(bone, animated.slerp(authored, weight))

func _pose_arm(skel: Skeleton3D, g: Grip, left: bool, weight: float) -> void:
	if g.upper < 0 or g.fore < 0 or not is_instance_valid(_facing) or not is_instance_valid(g.socket):
		return
	var facing_basis := _facing.global_basis.orthonormalized()
	var to_skeleton := skel.global_transform.affine_inverse()
	var socket_basis := g.socket.global_basis.orthonormalized()
	# Left palm faces the body; the watch palm faces up with the dial.
	var fingers := socket_basis * (Vector3(0, -0.78, -0.63).normalized() if left else Vector3.FORWARD)
	var inward := socket_basis * (Vector3.RIGHT if left else Vector3.UP)
	var bone_basis := to_skeleton.basis.orthonormalized() * _palm_frame(fingers, inward) * g.bone_frame.inverse()
	var target := to_skeleton * g.socket.global_position - bone_basis * g.contact
	var upper := skel.get_bone_global_pose(g.upper)
	var fore := skel.get_bone_global_pose(g.fore)
	var wrist := skel.get_bone_global_pose(g.wrist)
	var a := upper.origin.distance_to(fore.origin)
	var b := fore.origin.distance_to(wrist.origin)
	if minf(a, b) < 0.001:
		return
	var goal := target if weight >= 0.999 else wrist.origin.lerp(target, weight)
	var reach := goal - upper.origin
	var axis := reach.normalized() if reach.length_squared() > 0.000001 else upper.origin.direction_to(wrist.origin)
	var distance := clampf(reach.length(), absf(a - b) + 0.001, a + b - 0.001)
	var pole_world := facing_basis * Vector3(-0.7 if left else 0.65, -1.0, 0.54)
	var pole := to_skeleton.basis * pole_world
	# Preserve the animated elbow plane during the first frames of the hand-over.
	var animated_pole := fore.origin - upper.origin
	animated_pole -= animated_pole.dot(axis) * axis
	animated_pole = animated_pole.normalized() if animated_pole.length_squared() > 1e-8 else Vector3.ZERO
	pole -= pole.dot(axis) * axis
	pole = pole.normalized() if pole.length_squared() > 1e-8 else Vector3.DOWN
	if not animated_pole.is_zero_approx() and animated_pole.dot(pole) > -0.8 and weight < 0.999:
		var blended := animated_pole.lerp(pole, weight)
		if blended.length_squared() > 1e-8:
			pole = blended.normalized()
	var along := (a * a - b * b + distance * distance) / (2.0 * distance)
	var elbow := upper.origin + axis * along + pole * sqrt(maxf(0.0, a * a - along * along))
	_aim_segment(skel, g.upper, fore.origin - upper.origin, elbow - upper.origin)
	fore = skel.get_bone_global_pose(g.fore)
	wrist = skel.get_bone_global_pose(g.wrist)
	_aim_segment(skel, g.fore, wrist.origin - fore.origin, upper.origin + axis * distance - fore.origin)
	var base := skel.get_bone_global_pose(g.wrist)
	var target_wrist := bone_basis if weight >= 0.999 else wrist.basis.orthonormalized().slerp(bone_basis, weight)
	base.basis = target_wrist.scaled_local(base.basis.get_scale())
	skel.set_bone_global_pose(g.wrist, base)

func _swim_pose(skel: Skeleton3D, weight: float, using_tool: bool, two: float) -> void:
	var frame := (skel.global_basis.inverse() * _facing.global_basis).orthonormalized()
	var reach := cos(_stroke)
	var sweep := sin(_stroke)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var leg := _legs[i]
		if not leg.has(-1):
			var kick := side * sin(2.0*_stroke)
			var trail := 0.19 + 0.57*_swim_effort
			_suspend_segment(skel, leg[0], leg[1], frame * Vector3(side*0.16,-1,trail+kick*0.47), weight)
			_suspend_segment(skel, leg[1], leg[2], frame * Vector3(-side*0.09,-0.86,trail+0.73-kick*0.32), weight)
		var arm := _grips[i]
		if (using_tool and i == (0 if tool.wrist_mounted else 1)) or two > 0.0 or arm.progress > 0.0 or mini(arm.upper,mini(arm.fore,arm.wrist)) < 0:
			continue
		# Tread with the hands just under the surface, then reach, sweep and
		# recover in a breaststroke. Leave occupied hands to their grip solver.
		var extension := 0.26 + _swim_effort*0.74
		var outward := 0.91 + sweep*0.58*extension
		var upper := Vector3(side*outward,-0.79+reach*0.35*extension,-0.16-reach*0.90*extension)
		var fore := Vector3(side*(-0.16+sweep*0.70),-0.58-sweep*0.46,-0.59-reach*0.45)
		_suspend_segment(skel, arm.upper, arm.fore, frame * upper, weight)
		_suspend_segment(skel, arm.fore, arm.wrist, frame * fore, weight)


# Aim in body space so bone roll and the direction of travel cannot swing the knees.
func _hang_under_canopy(skel: Skeleton3D, weight: float) -> void:
	if not is_instance_valid(_facing):
		return
	var frame := (skel.global_basis.inverse() * _facing.global_basis).orthonormalized()
	for i in 2:
		var leg := _legs[i]
		if leg.has(-1):
			continue
		var side := -1.0 if i == 0 else 1.0
		_suspend_segment(skel, leg[0], leg[1], frame * Vector3(side*0.09, -1, -0.18 + side*0.12), weight)
		_suspend_segment(skel, leg[1], leg[2], frame * Vector3(-side*0.04, -1, 0.49 + side*0.13), weight)
	var arm := _grips[1]
	if arm.progress == 0.0 and mini(arm.upper, mini(arm.fore, arm.wrist)) >= 0:
		_suspend_segment(skel, arm.upper, arm.fore, frame * Vector3(0.85, -1, 0.32), weight)
		_suspend_segment(skel, arm.fore, arm.wrist, frame * Vector3(0.66, -1, -0.26), weight)

static func _suspend_segment(skel: Skeleton3D, bone: int, tip: int, target: Vector3, weight: float) -> void:
	var axis := skel.get_bone_global_pose(tip).origin - skel.get_bone_global_pose(bone).origin
	if axis.length_squared() > 0.000001 and target.length_squared() > 0.000001:
		_aim_segment(skel, bone, axis, axis.normalized().slerp(target.normalized(), weight))

static func _aim_segment(skel: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	if from.length_squared() <= 1e-8 or to.length_squared() <= 1e-8:
		return
	var pose := skel.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(from.normalized(), to.normalized())) * pose.basis
	skel.set_bone_global_pose(bone, pose)

func _curl(skel: Skeleton3D, g: Grip, left: bool, weight: float, progress := -1.0) -> void:
	if progress < 0.0:
		progress = g.progress
	for d in DIGITS.size():
		var delay: float = CLOSE_DELAY[d] if left else CLOSE_DELAY[d] + (0.1 if d > 1 else -0.1)
		var closed := smoothstep(delay, 0.86 + 0.03 * d, progress)
		var pre_shape := smoothstep(0.0, 0.22, progress) * (1.0 - closed)
		var degrees: Vector3 = LANTERN_CURL[d] if left else WATCH_CURL[d]
		# A raised lantern tightens the supporting three fingers, leaving the thumb quiet.
		if left and d > 1:
			degrees += Vector3(3, 4, 2) * read_amount
		for j in 3:
			var bone := g.digits[d][j]
			var hinge := g.hinges[d][j]
			if bone < 0 or hinge.is_zero_approx():
				continue
			var angle := deg_to_rad(degrees[j] * closed + OPEN_DEGREES[j] * pre_shape)
			var authored := skel.get_bone_rest(bone).basis.get_rotation_quaternion() * Quaternion(hinge, angle)
			if weight >= 0.999:
				skel.set_bone_pose_rotation(bone, authored)
			else:
				var animated := skel.get_bone_pose_rotation(bone)
				skel.set_bone_pose_rotation(bone, animated.slerp(authored, weight))
