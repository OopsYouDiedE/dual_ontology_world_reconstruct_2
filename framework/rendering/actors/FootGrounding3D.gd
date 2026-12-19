extends SkeletonModifier3D
## Foot grounding around a native TwoBoneIK3D (one setting per leg).
##
## Stack under the Skeleton3D, in this order:
##   FootGrounding3D (role PLAN)   probes the ground under each animated foot, lowers the hips,
##                                 places the IK target / pole markers
##   TwoBoneIK3D                   UpLeg -> Leg -> Foot reaches the target
##   [LimitAngularVelocityModifier3D]  optional anti-jitter on the leg chains
##   FootGrounding3D (role ALIGN)  rotates each foot so the sole follows the ground normal
##
## Everything is weighted per foot: a foot that the clip lifts (run swing phase) fades out of the
## ground lock, so swing trajectories stay authored. With no ground under a foot, that foot is
## left alone. Pure skeleton-space math, bone-axis agnostic.

signal foot_planted(foot_idx: int, world_pos: Vector3, surface_collider: Object)

enum Role { PLAN, ALIGN }

var role := Role.PLAN
## For role ALIGN: the PLAN node that owns the per-foot state.
var planner: SkeletonModifier3D
## Character root: its origin is the authored ground plane of the clips.
var body: Node3D
var hips := -1
var collision_mask := 1
var max_step_up := 0.5
var max_step_down := 0.5
var max_slope_deg := 45.0
var align_feet := true
var pelvis_rate := 14.0
var ground_rate := 22.0
var weight_rate := 16.0
## Locomotion speed (m/s) fed by CharacterAnimator; raises the lift fade when running.
var locomotion_speed := 0.0
var walk_speed := 1.05
var run_speed := 2.45
## Lift fade bands (metres above the foot's rest height): [walk_lo, walk_hi, run_lo, run_hi].
var lift_fade := PackedFloat32Array([0.06, 0.2, 0.03, 0.1])

## Per foot: {upper, lower, foot, toe, target: Node3D, pole: Node3D, rest_h, off, normal, w,
##   anim_h, anim_basis, anim_pos, hit}
var feet: Array[Dictionary] = []
var pelvis_offset := 0.0
var _primed := false
var _exclude: Array[RID] = []
var _exclude_resolved := false
var _ray_query := PhysicsRayQueryParameters3D.new()
var _ray_result := PhysicsIntersectRayResult3D.new()

func add_foot(upper: int, lower: int, foot: int, toe: int, target: Node3D, pole: Node3D) -> void:
	feet.append({
		"upper": upper, "lower": lower, "foot": foot, "toe": toe, "target": target, "pole": pole,
		"rest_h": NAN, "toe_rest_h": NAN, "lift": 0.0, "off": 0.0, "normal": Vector3.UP, "w": 0.0, "anim_h": 0.0,
		"anim_basis": Basis(), "anim_pos": Vector3.ZERO, "hit": false,
		"was_planted": false, "ray_hit": false, "ray_pos": Vector3.ZERO, "ray_normal": Vector3.UP,
		"ray_collider": null, "ray_valid": false,
	})

func reset_state() -> void:
	_primed = false
	pelvis_offset = 0.0
	for f in feet:
		f.off = 0.0
		f.normal = Vector3.UP
		f.w = 0.0
		f.hit = false
		f.was_planted = false
		f.ray_hit = false
		f.ray_collider = null
		f.ray_valid = false

func _physics_process(_delta: float) -> void:
	if role != Role.PLAN or not is_instance_valid(body) or not is_inside_tree() or feet.is_empty():
		return
	var skel := get_skeleton()
	var world := get_world_3d()
	if skel == null or world == null:
		return
	var space := world.direct_space_state
	if space == null:
		return
	if not _exclude_resolved:
		_resolve_exclude()
	var s_xf := skel.global_transform
	var root_y := body.global_position.y
	_ray_query.collision_mask = collision_mask
	_ray_query.exclude = _exclude
	_ray_query.hit_back_faces = false
	for f in feet:
		var a: Vector3 = f.anim_pos if _primed else (s_xf * skel.get_bone_global_pose(f.foot).origin)
		_ray_query.from = Vector3(a.x, maxf(a.y, root_y + max_step_up), a.z)
		_ray_query.to = Vector3(a.x, root_y - max_step_down, a.z)
		var hit := space.intersect_ray_into(_ray_query, _ray_result)
		f.ray_hit = hit
		f.ray_valid = true
		if hit:
			f.ray_pos = _ray_result.position
			f.ray_normal = _ray_result.normal.normalized()
			f.ray_collider = _ray_result.collider
			if f.ray_collider is StaticBody3D and f.ray_normal.y > 0.6:
				var support: Node = f.ray_collider.get_parent()
				if support != null and support.has_method("tread_contact"):
					f.ray_pos = support.tread_contact(f.ray_pos)
					f.ray_normal = support.global_basis.y.normalized()
		else:
			f.ray_collider = null

func _process_modification_with_delta(delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or not is_instance_valid(body) or not is_inside_tree():
		return
	if role == Role.PLAN:
		_plan(skel, delta)
	else:
		_align(skel)

func _plan(skel: Skeleton3D, delta: float) -> void:
	var s_xf := skel.global_transform
	var root_y := body.global_position.y
	if not _exclude_resolved:
		_resolve_exclude()
	var dt := maxf(delta, 0.0001)
	var k_ground := 1.0 - exp(-ground_rate * dt)
	var k_w := 1.0 - exp(-weight_rate * dt)
	var k_pelvis := 1.0 - exp(-pelvis_rate * dt)
	if not _primed:
		k_ground = 1.0
		k_w = 1.0
		k_pelvis = 1.0
	var run_t := clampf((locomotion_speed - walk_speed) / maxf(0.01, run_speed - walk_speed), 0.0, 1.0)
	var lo := lerpf(lift_fade[0], lift_fade[2], run_t)
	var hi := lerpf(lift_fade[1], lift_fade[3], run_t)
	var min_slope_y := cos(deg_to_rad(max_slope_deg))
	var pelvis_want := 0.0
	var b_inv := body.global_transform.affine_inverse()
	for foot_idx in feet.size():
		var f := feet[foot_idx]
		var foot_s := skel.get_bone_global_pose(f.foot)
		var a := s_xf * foot_s.origin
		f.anim_pos = a
		f.anim_basis = foot_s.basis
		if is_nan(f.rest_h):
			f.rest_h = (b_inv * (s_xf * skel.get_bone_global_rest(f.foot).origin)).y
		var h := a.y - root_y
		f.anim_h = h
		# Contact = the lower of heel (ankle) and toe lift, so forefoot strikes count as planted.
		var lift: float = h - f.rest_h
		if f.toe >= 0:
			if is_nan(f.toe_rest_h):
				f.toe_rest_h = (b_inv * (s_xf * skel.get_bone_global_rest(f.toe).origin)).y
			var toe_y := (s_xf * skel.get_bone_global_pose(f.toe).origin).y - root_y
			lift = minf(lift, toe_y - f.toe_rest_h)
		f.lift = lift
		# Consume raycast results cached during _physics_process() for thread safety.
		var ray_hit: bool = bool(f.ray_valid) and bool(f.ray_hit)
		var ray_n: Vector3 = f.ray_normal as Vector3
		var ok := ray_hit and ray_n.y >= min_slope_y
		f.hit = ok
		var want_off := 0.0
		var want_n := Vector3.UP
		var want_w := 0.0
		if ok:
			var p: Vector3 = f.ray_pos as Vector3
			# Vertical ray at (a.x, a.z) already hits directly under the foot (p.x == a.x, p.z == a.z).
			want_off = clampf(p.y - root_y, -max_step_down, max_step_up)
			want_n = ray_n
			want_w = 1.0 - smoothstep(lo, hi, lift)
		var is_planted_now := ok and want_w >= 0.5
		if is_planted_now and not bool(f.was_planted) and _primed:
			foot_planted.emit(foot_idx, f.ray_pos as Vector3, f.ray_collider as Object)
		f.was_planted = is_planted_now
		f.off = lerpf(f.off, want_off, k_ground)
		var cur_n := f.normal as Vector3
		# slerp's cross-product axis underflows to a denormal when the normals are nearly parallel,
		# which spams "axis must be normalized"; lerp is exact enough there.
		f.normal = (cur_n.lerp(want_n, k_ground) if cur_n.dot(want_n) > 0.9999 else cur_n.slerp(want_n, k_ground)).normalized()
		f.w = lerpf(f.w, want_w, k_w)
		pelvis_want = minf(pelvis_want, f.off * f.w)
	pelvis_offset = lerpf(pelvis_offset, pelvis_want, k_pelvis)
	_primed = true

	# Lower the hips (world up -> hips parent space).
	if hips >= 0 and absf(pelvis_offset) > 0.00001:
		var shift_s := s_xf.basis.inverse() * Vector3(0.0, pelvis_offset, 0.0)
		var parent := skel.get_bone_parent(hips)
		if parent >= 0:
			shift_s = skel.get_bone_global_pose(parent).basis.inverse() * shift_s
		skel.set_bone_pose_position(hips, skel.get_bone_pose_position(hips) + shift_s)

	# Targets + poles.
	var fwd := (s_xf.basis * Vector3.BACK).normalized()
	if body != null:
		fwd = body.global_transform.basis.z.normalized()
	for f in feet:
		var a: Vector3 = f.anim_pos
		var n: Vector3 = f.normal
		# Keep animated clearance without dividing by n.y (which floats +41% on 45-deg slopes);
		# add a small bounded slope compensation instead.
		var slope_comp := minf(maxf(0.0, f.anim_h) * (1.0 - clampf(n.y, 0.5, 1.0)) * 0.25, 0.04)
		var grounded: Vector3 = Vector3(a.x, root_y + f.off + f.anim_h + slope_comp, a.z)
		var target := a.lerp(grounded, f.w)
		if is_instance_valid(f.target):
			(f.target as Node3D).global_position = target
		var hip_w := s_xf * skel.get_bone_global_pose(f.upper).origin
		var knee_w := s_xf * skel.get_bone_global_pose(f.lower).origin
		# Knee plane: the clip's own knee bend, biased to the body's forward so near-straight
		# legs (idle) never pick a sideways / backward pole.
		var leg := (a - hip_w).normalized()
		var bend := knee_w - (hip_w + a) * 0.5
		bend -= leg * bend.dot(leg)
		var fwd_perp := fwd - leg * fwd.dot(leg)
		var pole_dir := (fwd_perp.normalized() * 0.05 + bend).normalized()
		if bend.dot(fwd_perp) < 0.0 or not pole_dir.is_finite():
			pole_dir = fwd_perp.normalized()
		if is_instance_valid(f.pole):
			(f.pole as Node3D).global_position = knee_w + pole_dir * 0.6

func _align(skel: Skeleton3D) -> void:
	if not align_feet or not is_instance_valid(planner):
		return
	var s_basis_inv := skel.global_transform.basis.orthonormalized().inverse()
	for f in planner.feet:
		var w: float = f.w
		if w < 0.001:
			continue
		var n_s: Vector3 = (s_basis_inv * (f.normal as Vector3)).normalized()
		var up_s: Vector3 = (s_basis_inv * Vector3.UP).normalized()
		var tilt := Quaternion(up_s, n_s) if not up_s.is_equal_approx(n_s) else Quaternion.IDENTITY
		tilt = Quaternion.IDENTITY.slerp(tilt, w)
		var want := Basis(tilt) * (f.anim_basis as Basis)
		var parent := skel.get_bone_parent(f.foot)
		var parent_b := skel.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
		var local := (parent_b.orthonormalized().inverse() * want.orthonormalized()).get_rotation_quaternion()
		skel.set_bone_pose_rotation(f.foot, local.normalized())

func _resolve_exclude() -> void:
	_exclude_resolved = true
	_exclude.clear()
	var n: Node = get_parent()
	while n != null:
		if n is CollisionObject3D:
			_exclude.append((n as CollisionObject3D).get_rid())
		n = n.get_parent()
