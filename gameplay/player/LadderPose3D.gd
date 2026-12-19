extends SkeletonModifier3D
## Feet and opposite hands advance in pairs. The phase belongs to the ladder,
## so stopping holds the rung and descending retraces the same motion.
var ladder: Node3D
var _chains: Array[PackedInt32Array] = []

func configure(rig: RefCounted) -> void:
	for side in ["Left", "Right"]:
		for suffixes in [["UpLeg", "Leg", "Foot"], ["Arm", "ForeArm", "Hand"]]:
			var ids := PackedInt32Array()
			for suffix in suffixes:
				ids.append(rig.bone(side + suffix))
			_chains.append(ids)

func _process_modification_with_delta(_delta: float) -> void:
	if not is_instance_valid(ladder):
		return
	var skel := get_skeleton()
	if skel == null:
		return
	var local := skel.global_transform.affine_inverse() * ladder.global_transform
	var slope: float = ladder.get_climb_tilt_rad()
	var along := Vector3(0, sin(slope), -cos(slope))
	var out := Vector3(0, cos(slope), sin(slope))
	var distance: float = ladder.get_climb_progress() * ladder.get_deployed_length()
	var step: float = maxf(float(ladder.RUNG_STEP_Y), 0.001)
	var phase: float = (distance - ladder.RUNG_FIRST_Y) / step
	for i in _chains.size():
		var ids := _chains[i]
		if ids.has(-1):
			continue
		var arm := i % 2 == 1
		var side := -1.0 if i < 2 else 1.0
		var parity := 1.0 if i in [1, 2] else 0.0
		var cycle := (phase - parity + 1.0) * 0.5
		var swing := smoothstep(0.51, 0.99, fposmod(cycle, 1.0))
		var rung := parity + 2.0 * (floorf(cycle) + swing) + (4.0 if arm else 0.0)
		var reach: float = ladder.RUNG_FIRST_Y + maxf(rung, 0) * step
		var clearance := sin(PI * swing) * (0.09 if arm else 0.115)
		var point := Vector3.RIGHT * side * (0.17 if arm else 0.122)
		point += along * (reach + (0.0 if arm else 0.06))
		point += out * (clearance + (0.04 if arm else 0.115))
		# Above the last rung, hands brace on the lip instead of climbing empty air.
		if arm and reach > ladder.get_deployed_length():
			point.y = minf(point.y, maxf(ladder.get_climb_vertical_reach() + 0.05, distance * along.y + 1.02))
			point.z = maxf(point.z, -ladder.get_deployed_length() * cos(slope) + 0.04)
		var pole := (out + Vector3.DOWN * 0.7) if arm else -out
		pole.x += side * (0.55 if arm else 0.2)
		_solve(skel, ids, local * point, local.basis * pole)

func _solve(skel: Skeleton3D, ids: PackedInt32Array, goal: Vector3, pole: Vector3) -> void:
	var root := skel.get_bone_global_pose(ids[0]).origin
	var joint := skel.get_bone_global_pose(ids[1]).origin
	var tip := skel.get_bone_global_pose(ids[2])
	var a := root.distance_to(joint)
	var b := joint.distance_to(tip.origin)
	var axis := root.direction_to(goal)
	if axis.is_zero_approx() or minf(a, b) < 0.001:
		return
	var d := clampf(root.distance_to(goal), absf(a - b) + 0.001, a + b - 0.001)
	var along := (a * a - b * b + d * d) / (2.0 * d)
	var bend_proj := pole.slide(axis)
	var bend := bend_proj.normalized() if bend_proj.length_squared() > 1e-6 else Vector3.FORWARD
	var elbow := root + axis * along + bend * sqrt(maxf(a * a - along * along, 0.0))
	_aim(skel, ids[0], ids[1], elbow)
	_aim(skel, ids[1], ids[2], goal)
	var solved := skel.get_bone_global_pose(ids[2])
	solved.basis = tip.basis
	skel.set_bone_global_pose(ids[2], solved)

func _aim(skel: Skeleton3D, bone: int, child: int, goal: Vector3) -> void:
	var xf := skel.get_bone_global_pose(bone)
	var before := xf.origin.direction_to(skel.get_bone_global_pose(child).origin)
	var after := xf.origin.direction_to(goal)
	if not before.is_zero_approx() and not after.is_zero_approx():
		xf.basis = Basis(Quaternion(before, after)) * xf.basis
		skel.set_bone_global_pose(bone, xf)
