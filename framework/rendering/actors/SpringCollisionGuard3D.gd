extends SkeletonModifier3D
## Hard non-penetration pass after a SpringBoneSimulator3D.
##
## The native spring solver resolves joint spheres against its collision shapes once per joint
## step, so a fast leg sweep (run heel kick, sharp turn) can still leave a hem joint inside a leg.
## This modifier runs right after it and, walking each chain root -> tip, swings the parent bone
## just enough that the joint sits on the capsule surface (capsule radius + joint radius).
## Bone lengths are kept; only rotations change. It never feeds back into the simulator state.

## Each chain: {"joints": PackedInt32Array (root..end bone indices), "radius": float}
var chains: Array[Dictionary] = []
## SpringBoneCollisionCapsule3D nodes (bone + offsets are read every frame).
var capsules: Array = []
var iterations := 2
## Total joint push applied in the last frame (metres; inspection / tests).
var last_push := 0.0

func _process_modification_with_delta(_delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or chains.is_empty() or capsules.is_empty():
		return
	var segs := []
	for cap in capsules:
		if not is_instance_valid(cap) or cap.bone < 0:
			continue
		var xf: Transform3D = skel.get_bone_global_pose(cap.bone) * Transform3D(Basis(cap.rotation_offset), cap.position_offset)
		var half := maxf(0.0, cap.height * 0.5 - cap.radius)
		var axis := (xf.basis.orthonormalized() * Vector3.UP)
		segs.append([xf.origin - axis * half, xf.origin + axis * half, float(cap.radius)])
	last_push = 0.0
	for chain in chains:
		var joints: PackedInt32Array = chain.joints
		var jr: float = chain.radius
		for i in range(1, joints.size()):
			var parent := joints[i - 1]
			for it in iterations:
				var p := skel.get_bone_global_pose(joints[i]).origin
				var worst := 0.0
				var push := Vector3.ZERO
				for s in segs:
					var c := Geometry3D.get_closest_point_to_segment(p, s[0], s[1])
					var need: float = s[2] + jr
					var d := p.distance_to(c)
					if d < need and need - d > worst:
						var n := (p - c) / d if d > 0.0001 else ((s[1] - s[0]) as Vector3).cross(Vector3.UP).normalized()
						worst = need - d
						push = c + n * need - p
				if worst <= 0.0:
					break
				_swing_toward(skel, parent, p, p + push)
				last_push += push.length()

## Rotate `bone` (skeleton space) so its child at `from` moves toward `to`, keeping length.
func _swing_toward(skel: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	var g := skel.get_bone_global_pose(bone)
	var d0 := from - g.origin
	var d1 := to - g.origin
	if d0.length() < 0.0001 or d1.length() < 0.0001:
		return
	var r := Quaternion(d0.normalized(), d1.normalized())
	var new_basis := Basis(r) * g.basis.orthonormalized()
	var parent := skel.get_bone_parent(bone)
	var parent_b := skel.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	skel.set_bone_pose_rotation(bone, (parent_b.inverse() * new_basis).get_rotation_quaternion().normalized())
