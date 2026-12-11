extends SkeletonModifier3D
## Runs after mocap and the cast rig. Rest geometry defines the grip frame and the signed
## hinge of each phalanx; Blender bone roll and mirrored local axes can differ by digit.

const DIGITS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
const LANTERN_CURL := [Vector3(24, 13, 11), Vector3(36, 32, 20), Vector3(42, 39, 22),
	Vector3(41, 38, 24), Vector3(36, 36, 24)]
const WATCH_CURL := [Vector3(16, 10, 7), Vector3(10, 9, 5), Vector3(4, 5, 4),
	Vector3(8, 11, 7), Vector3(13, 15, 9)]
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

var _grips: Array[Grip] = []
var _facing: Node3D
var read_amount := 0.0

func configure(skel: Skeleton3D, body_facing: Node3D, lantern_socket: Node3D, watch_socket: Node3D) -> void:
	_facing = body_facing
	_grips = [_bind(skel, true, lantern_socket), _bind(skel, false, watch_socket)]

func set_item(hand_index: int, prop: Node3D) -> void:
	_grips[hand_index].prop = prop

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

func _process_modification_with_delta(delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or _grips.is_empty():
		influence = 0.0
		return
	var max_progress := 0.0
	for g in _grips:
		var held := is_instance_valid(g.prop) and g.prop.get_parent() == g.socket
		g.progress = move_toward(g.progress, 1.0 if held else 0.0, delta / (0.21 if held else 0.16))
		max_progress = maxf(max_progress, g.progress)
	if max_progress <= 0.0:
		influence = 0.0
		return
	# Drive SkeletonModifier3D.influence from the active pickup envelope so Skeleton3D handles
	# the primary blend instead of double-lerping per bone.
	influence = smoothstep(0.0, 1.0, max_progress)
	var inv_env := 1.0 / maxf(max_progress, 0.001)
	for i in _grips.size():
		var g := _grips[i]
		if g.progress <= 0.0 or g.hinges.is_empty():
			continue
		var rel_weight := clampf(g.progress * inv_env, 0.0, 1.0)
		_pose_arm(skel, g, i == 0, rel_weight)
		_curl(skel, g, i == 0, rel_weight)

func _pose_arm(skel: Skeleton3D, g: Grip, left: bool, weight: float) -> void:
	if g.upper < 0 or g.fore < 0:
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
	animated_pole = (animated_pole - animated_pole.dot(axis) * axis).normalized()
	pole = (pole - pole.dot(axis) * axis).normalized()
	if not animated_pole.is_zero_approx() and animated_pole.dot(pole) > -0.8 and weight < 0.999:
		pole = animated_pole.lerp(pole, weight).normalized()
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

static func _aim_segment(skel: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	var pose := skel.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(from.normalized(), to.normalized())) * pose.basis
	skel.set_bone_global_pose(bone, pose)

func _curl(skel: Skeleton3D, g: Grip, left: bool, weight: float) -> void:
	for d in DIGITS.size():
		var delay: float = CLOSE_DELAY[d] if left else CLOSE_DELAY[d] + (0.1 if d > 1 else -0.1)
		var closed := smoothstep(delay, 0.86 + 0.03 * d, g.progress)
		var pre_shape := smoothstep(0.0, 0.22, g.progress) * (1.0 - closed)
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
