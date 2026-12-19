extends RefCounted
## Per-character precision rig on top of CharacterAnimator: native SkeletonModifier3D stack built
## from what the skeleton / meshes / sidecar data actually contain. Anything missing is skipped.
##
## Modifier order under the Skeleton3D (after the AnimationTree pose):
##   FootPlan (FootGrounding3D PLAN) -> FootIK (TwoBoneIK3D) -> FootLimit (LimitAngularVelocity)
##   -> FootAlign (FootGrounding3D ALIGN) -> TwistDisperser (BoneTwistDisperser3D)
##   -> SpringBones (SpringBoneSimulator3D + leg capsules) -> SpringGuard (SpringCollisionGuard3D)
##   -> Correctives (CorrectivePoseDriver3D)
##
## Features (all switchable per character, see DEFAULT_FEATURES):
##   foot_ik, twist, correctives, spring_bones, expression, blink
## Sidecar data next to the GLB (`<hero dir>/<hero>.glb`):
##   <hero>.correctives.json  -> CorrectivePoseDriver3D format
##   <hero>.extra_bones.json  -> spring chains + collision capsules (see build_springs())
## or the same dictionaries under glTF extras keys "correctives" / "extra_bones".

const FootGrounding := preload("res://framework/rendering/actors/FootGrounding3D.gd")
const CorrectiveDriver := preload("res://framework/rendering/actors/CorrectivePoseDriver3D.gd")
const CollisionGuard := preload("res://framework/rendering/actors/SpringCollisionGuard3D.gd")

const DEFAULT_FEATURES := {
	"foot_ik": true,
	"twist": true,
	"correctives": true,
	"spring_bones": true,
	"expression": true,
	"blink": true,
	"ground_mask": 1,
	"foot_limit_velocity": false,
	"forearm_twist_ratio": 0.5,
	"upperarm_twist_ratio": 0.5,
	"spring_inertia": 0.02,
	"spring_inertia_max": 0.3,
	"spring_collision_guard": true,
	"spring_native_collisions": false,
}
const SPRING_PREFIXES := ["hem_", "braid_"]
## Default spring parameters per chain prefix: stiffness, drag, gravity, joint radius.
const SPRING_DEFAULTS := {
	"hem_": {"stiffness": 1.4, "drag": 0.45, "gravity": 0.6, "radius": 0.03},
	"braid_": {"stiffness": 0.8, "drag": 0.35, "gravity": 1.2, "radius": 0.02},
}
## Default leg capsules: bone -> [tail bone, radius].
const LEG_CAPSULES := {
	"LeftUpLeg": ["LeftLeg", 0.085], "RightUpLeg": ["RightLeg", 0.085],
	"LeftLeg": ["LeftFoot", 0.06], "RightLeg": ["RightFoot", 0.06],
}

var owner: Node3D
var body: Node3D
var skeleton: Skeleton3D
var features := {}
var model_source := ""

var foot_plan: SkeletonModifier3D
var foot_ik: TwoBoneIK3D
var foot_limit: LimitAngularVelocityModifier3D
var foot_align: SkeletonModifier3D
var twist: BoneTwistDisperser3D
var springs: SpringBoneSimulator3D
var spring_guard: SkeletonModifier3D
var correctives: SkeletonModifier3D
var spring_chains: Array[Dictionary] = []
var spring_colliders: Array[SpringBoneCollisionCapsule3D] = []

var _last_pos := Vector3.ZERO
var _last_vel := Vector3.ZERO
var _accel := Vector3.ZERO
var _have_pos := false
var _twist_ratios: Array = []

static func merge_features(base: Dictionary, over: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for k in over:
		out[k] = over[k]
	return out

func build(owner_node: Node3D, body_node: Node3D, skel: Skeleton3D, feature_set: Dictionary) -> void:
	owner = owner_node
	body = body_node
	skeleton = skel
	features = merge_features(DEFAULT_FEATURES, feature_set)
	model_source = str(owner.get_meta("model_source", "")) if owner != null else ""
	if skeleton == null:
		return
	if features.get("foot_ik", false):
		_build_foot_ik()
	if features.get("twist", false):
		_build_twist()
	if features.get("spring_bones", false):
		build_springs(_data("extra_bones", features.get("extra_bones_data", null)))
	if features.get("correctives", false):
		_build_correctives(_data("correctives", features.get("correctives_data", null)))

func teardown() -> void:
	for n in [foot_plan, foot_ik, foot_limit, foot_align, twist, springs, spring_guard, correctives]:
		if n != null and is_instance_valid(n):
			if n == correctives:
				correctives.clear_weights()
			var parent: Node = n.get_parent()
			if parent != null:
				parent.remove_child(n)
			n.free()
	foot_plan = null; foot_ik = null; foot_limit = null; foot_align = null
	twist = null; springs = null; spring_guard = null; correctives = null
	_twist_ratios = []
	spring_chains.clear()
	spring_colliders.clear()

func is_enabled(feature: String) -> bool:
	return bool(features.get(feature, false))

## Switch one feature at runtime. Rig features that were never built (because disabled at
## attach, or no data) are built on first enable.
func set_enabled(feature: String, on: bool) -> void:
	features[feature] = on
	match feature:
		"foot_ik":
			if on and foot_ik == null:
				_build_foot_ik()
			for n in [foot_plan, foot_ik, foot_limit, foot_align]:
				if n != null:
					n.active = on
			if foot_plan != null and not on:
				foot_plan.reset_state()
		"twist":
			if on and twist == null:
				_build_twist()
			if twist != null:
				twist.active = on
		"spring_bones":
			if on and springs == null:
				build_springs(_data("extra_bones", features.get("extra_bones_data", null)))
			if springs != null:
				springs.active = on
				if on:
					springs.reset()
			if spring_guard != null:
				spring_guard.active = on
		"correctives":
			if on and correctives == null:
				_build_correctives(_data("correctives", features.get("correctives_data", null)))
			if correctives != null:
				correctives.active = on
				if not on:
					correctives.clear_weights()

## Reset cached spring inertia and simulation state (call on spawn, respawn, or teleport).
func reset_springs() -> void:
	_have_pos = false
	_last_pos = owner.global_position if (owner != null and owner.is_inside_tree()) else Vector3.ZERO
	_last_vel = Vector3.ZERO
	_accel = Vector3.ZERO
	if springs != null:
		springs.external_force = Vector3.ZERO
		springs.reset()

## Per-frame inputs from CharacterAnimator (locomotion speed + body motion for spring inertia).
func update(delta: float, locomotion_speed: float) -> void:
	if not _twist_ratios.is_empty():
		_apply_twist_ratios()
	if is_instance_valid(foot_plan):
		foot_plan.locomotion_speed = locomotion_speed
	if not is_instance_valid(springs) or not is_instance_valid(owner) or not owner.is_inside_tree() or delta <= 0.0001:
		return
	var pos := owner.global_position
	if not _have_pos:
		_have_pos = true
		_last_pos = pos
		return
	# Teleport / respawn jump (> 1.5 m in a single frame): zero inertia & reset springs immediately.
	if pos.distance_squared_to(_last_pos) > 2.25:
		reset_springs()
		_have_pos = true
		_last_pos = pos
		return
	var vel := (pos - _last_pos) / delta
	_last_pos = pos
	var acc := (vel - _last_vel) / delta
	_last_vel = vel
	_accel = _accel.lerp(acc, 1.0 - exp(-12.0 * delta))
	var force := -_accel * float(features.get("spring_inertia", 0.02))
	force.y = 0.0
	springs.external_force = force.limit_length(float(features.get("spring_inertia_max", 0.3)))

# ---------------------------------------------------------------- foot IK

func _build_foot_ik() -> void:
	var legs := []
	for side in ["Left", "Right"]:
		var ids := [bone(side + "UpLeg"), bone(side + "Leg"), bone(side + "Foot"), bone(side + "ToeBase")]
		if ids[0] >= 0 and ids[1] >= 0 and ids[2] >= 0:
			legs.append(ids)
	if legs.is_empty():
		return
	foot_plan = FootGrounding.new()
	foot_plan.name = "FootPlan"
	foot_plan.role = FootGrounding.Role.PLAN
	foot_plan.body = owner if owner != null else body
	foot_plan.hips = bone("Hips")
	foot_plan.collision_mask = int(features.get("ground_mask", 1))
	skeleton.add_child(foot_plan)
	foot_ik = TwoBoneIK3D.new()
	foot_ik.name = "FootIK"
	skeleton.add_child(foot_ik)
	foot_ik.setting_count = legs.size()
	var fwd_s := _skeleton_forward()
	for i in legs.size():
		var ids: Array = legs[i]
		var target := Marker3D.new()
		target.name = "FootTarget%d" % i
		var pole := Marker3D.new()
		pole.name = "KneePole%d" % i
		foot_plan.add_child(target)
		foot_plan.add_child(pole)
		foot_ik.set_root_bone(i, ids[0])
		foot_ik.set_middle_bone(i, ids[1])
		foot_ik.set_end_bone(i, ids[2])
		foot_ik.set_target_node(i, foot_ik.get_path_to(target))
		foot_ik.set_pole_node(i, foot_ik.get_path_to(pole))
		# Knee-forward axis in the shin's own frame, from the rest pose.
		var shin_rest := skeleton.get_bone_global_rest(ids[1]).basis.orthonormalized()
		foot_ik.set_pole_direction_vector(i, (shin_rest.inverse() * fwd_s).normalized())
		foot_plan.add_foot(ids[0], ids[1], ids[2], ids[3], target, pole)
	if features.get("foot_limit_velocity", false):
		foot_limit = LimitAngularVelocityModifier3D.new()
		foot_limit.name = "FootLimit"
		foot_limit.max_angular_velocity = TAU * 4.0
		skeleton.add_child(foot_limit)
		foot_limit.chain_count = legs.size()
		for i in legs.size():
			foot_limit.set_root_bone(i, legs[i][0])
			foot_limit.set_end_bone(i, legs[i][2])
	foot_align = FootGrounding.new()
	foot_align.name = "FootAlign"
	foot_align.role = FootGrounding.Role.ALIGN
	foot_align.planner = foot_plan
	foot_align.body = foot_plan.body
	skeleton.add_child(foot_align)
	_order()

# ---------------------------------------------------------------- twist dispersal

func _build_twist() -> void:
	var settings := []
	for side in ["Left", "Right"]:
		var arm := bone(side + "Arm")
		var fore := bone(side + "ForeArm")
		var hand := bone(side + "Hand")
		if fore >= 0 and hand >= 0:
			settings.append([fore, hand, float(features.get("forearm_twist_ratio", 0.5))])
		if arm >= 0 and fore >= 0:
			settings.append([arm, fore, float(features.get("upperarm_twist_ratio", 0.5))])
	if settings.is_empty():
		return
	twist = BoneTwistDisperser3D.new()
	twist.name = "TwistDisperser"
	skeleton.add_child(twist)
	twist.setting_count = settings.size()
	for i in settings.size():
		var s: Array = settings[i]
		twist.set_root_bone(i, s[0])
		twist.set_end_bone(i, s[1])
		twist.set_extend_end_bone(i, true)
		twist.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		twist.set_twist_from_rest(i, true)
		twist.set_disperse_mode(i, BoneTwistDisperser3D.DISPERSE_MODE_EVEN)
	_twist_ratios = settings.map(func(s): return s[2])
	_apply_twist_ratios()
	_order()

## The disperser resolves its joint lists lazily; custom ratios are applied once they exist.
func _apply_twist_ratios() -> void:
	if not is_instance_valid(twist) or _twist_ratios.is_empty():
		return
	for i in _twist_ratios.size():
		if twist.get_joint_count(i) < 2:
			return
	for i in _twist_ratios.size():
		var n := twist.get_joint_count(i)
		twist.set_disperse_mode(i, BoneTwistDisperser3D.DISPERSE_MODE_CUSTOM)
		for j in n:
			twist.set_joint_twist_amount(i, j, 1.0 if j == n - 1 else float(_twist_ratios[i]))
	_twist_ratios = []

# ---------------------------------------------------------------- correctives

func _build_correctives(data: Variant) -> void:
	if data == null:
		return
	var driver := CorrectiveDriver.new()
	driver.name = "Correctives"
	skeleton.add_child(driver)
	if driver.configure(data, skeleton, body) == 0:
		skeleton.remove_child(driver)
		driver.free()
		return
	correctives = driver
	_order()

# ---------------------------------------------------------------- spring bones

## Build SpringBoneSimulator3D chains. `data` (optional) format:
## {
##   "version": 1,
##   "center_bone": "mixamorig:Hips",
##   "chains": [ { "root": "hem_back_01", "end": "hem_back_04", "extend_end": true,
##                 "end_length": 0.08, "stiffness": 1.4, "drag": 0.45, "gravity": 0.6,
##                 "radius": 0.03, "collide": true } ],
##   "colliders": [ { "bone": "mixamorig:LeftUpLeg", "tail": "mixamorig:LeftLeg",
##                    "radius": 0.085, "height": 0.45, "offset": [0, 0.2, 0],
##                    "rotation_deg": [0, 0, 0] } ]
## }
## Without chains, every hem_* / braid_* bone chain on the skeleton is used; without colliders,
## capsules are placed on both thighs and shins.
func build_springs(data: Variant = null) -> int:
	if skeleton == null:
		return 0
	if is_instance_valid(springs):
		if springs.get_parent() != null:
			springs.get_parent().remove_child(springs)
		springs.free()
		springs = null
	if is_instance_valid(spring_guard):
		if spring_guard.get_parent() != null:
			spring_guard.get_parent().remove_child(spring_guard)
		spring_guard.free()
		spring_guard = null
		spring_chains.clear()
		spring_colliders.clear()
	var d: Dictionary = data if data is Dictionary else {}
	var chains: Array[Dictionary] = []
	for c in d.get("chains", []):
		var root_i := bone_any(str(c.get("root", "")))
		var end_i := bone_any(str(c.get("end", "")))
		if root_i >= 0 and end_i >= 0 and _is_ancestor(root_i, end_i):
			var e := (c as Dictionary).duplicate()
			e["root_i"] = root_i
			e["end_i"] = end_i
			chains.append(e)
	if chains.is_empty():
		chains = auto_chains()
	if chains.is_empty():
		return 0
	springs = SpringBoneSimulator3D.new()
	springs.name = "SpringBones"
	skeleton.add_child(springs)
	var center := bone_any(str(d.get("center_bone", ""))) if d.has("center_bone") else -1
	if center < 0:
		center = bone("Hips")
	springs.setting_count = chains.size()
	for i in chains.size():
		var c := chains[i]
		var defaults: Dictionary = SPRING_DEFAULTS.get(_prefix_of(skeleton.get_bone_name(c.root_i)), SPRING_DEFAULTS["hem_"])
		springs.set_root_bone(i, c.root_i)
		springs.set_end_bone(i, c.end_i)
		springs.set_extend_end_bone(i, bool(c.get("extend_end", true)))
		springs.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		springs.set_end_bone_length(i, float(c.get("end_length", _bone_length(c.end_i) * 0.8)))
		springs.set_stiffness(i, float(c.get("stiffness", defaults.stiffness)))
		springs.set_drag(i, float(c.get("drag", defaults.drag)))
		springs.set_gravity(i, float(c.get("gravity", defaults.gravity)))
		springs.set_radius(i, float(c.get("radius", defaults.radius)))
		if center >= 0:
			springs.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_BONE)
			springs.set_center_bone(i, center)
		# Godot 4.7.2 resolves SpringBoneCollision3D shapes from their world transforms while
		# CENTER_FROM_BONE joints live in skeleton (bone) space, so native collisions drift as soon
		# as the character leaves the world origin. Leg capsules are therefore enforced by the
		# SpringCollisionGuard3D pass (skeleton space) unless spring_native_collisions is set.
		springs.set_enable_all_child_collisions(i, bool(c.get("collide", true)) and bool(features.get("spring_native_collisions", false)))
		spring_chains.append({"root": c.root_i, "end": c.end_i, "name": skeleton.get_bone_name(c.root_i),
			"radius": springs.get_radius(i), "collide": bool(c.get("collide", true))})
	var colliders: Array = d.get("colliders", [])
	if colliders.is_empty():
		for b in LEG_CAPSULES:
			colliders.append({"bone": b, "tail": LEG_CAPSULES[b][0], "radius": LEG_CAPSULES[b][1]})
	for col in colliders:
		_add_capsule(col)
	if features.get("spring_collision_guard", true) and not spring_colliders.is_empty():
		var guard := CollisionGuard.new()
		guard.name = "SpringGuard"
		for c in spring_chains:
			if not c.collide:
				continue
			var joints := PackedInt32Array()
			var b: int = c.end
			while b >= 0:
				joints.insert(0, b)
				if b == c.root:
					break
				b = skeleton.get_bone_parent(b)
			guard.chains.append({"joints": joints, "radius": c.radius})
		guard.capsules = spring_colliders.duplicate()
		if guard.chains.is_empty():
			guard.free()
		else:
			skeleton.add_child(guard)
			spring_guard = guard
	_order()
	return chains.size()

func _add_capsule(col: Dictionary) -> void:
	var b := bone_any(str(col.get("bone", "")))
	if b < 0:
		return
	var radius := float(col.get("radius", 0.08))
	var tail := bone_any(str(col.get("tail", ""))) if col.has("tail") else -1
	var dir := Vector3.UP
	var length := float(col.get("height", 0.4))
	if tail >= 0:
		var rel := skeleton.get_bone_global_rest(b).affine_inverse() * skeleton.get_bone_global_rest(tail).origin
		if rel.length() > 0.001:
			dir = rel.normalized()
			length = rel.length()
	var cap := SpringBoneCollisionCapsule3D.new()
	cap.name = "Capsule_" + skeleton.get_bone_name(b)
	springs.add_child(cap)
	cap.bone = b
	cap.radius = radius
	cap.height = float(col.get("height", length + radius))
	if col.has("offset"):
		cap.position_offset = CorrectiveDriver._vec(col.offset, Vector3.ZERO)
	else:
		cap.position_offset = dir * length * 0.5
	if col.has("rotation_deg"):
		var r := CorrectiveDriver._vec(col.rotation_deg, Vector3.ZERO)
		cap.rotation_offset = Quaternion.from_euler(r * (PI / 180.0))
	elif not dir.is_equal_approx(Vector3.UP):
		if dir.dot(Vector3.UP) < -0.999:
			cap.rotation_offset = Quaternion(Vector3.RIGHT, PI)
		else:
			cap.rotation_offset = Quaternion(Vector3.UP, dir)
	spring_colliders.append(cap)

## hem_* / braid_* chains: a root is a prefixed bone whose parent is not prefixed; the chain
## follows the first prefixed child down to its end. Branches start their own chains.
func auto_chains() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in skeleton.get_bone_count():
		if _prefix_of(skeleton.get_bone_name(i)) == "":
			continue
		var p := skeleton.get_bone_parent(i)
		if p >= 0 and _prefix_of(skeleton.get_bone_name(p)) != "" and skeleton.get_bone_children(p).size() == 1:
			continue  # interior joint of a chain
		var end := i
		while true:
			var kids := skeleton.get_bone_children(end)
			if kids.size() != 1 or _prefix_of(skeleton.get_bone_name(kids[0])) == "":
				break
			end = kids[0]
		out.append({"root_i": i, "end_i": end})
	return out

# ---------------------------------------------------------------- helpers

func bone(short: String) -> int:
	if skeleton == null:
		return -1
	for n in ["mixamorig_" + short, "mixamorig:" + short, short]:
		var i := skeleton.find_bone(n)
		if i >= 0:
			return i
	return -1

func bone_any(bone_name: String) -> int:
	if skeleton == null or bone_name == "":
		return -1
	return CorrectiveDriver.find_bone(skeleton, bone_name)

func _data(key: String, override: Variant) -> Variant:
	if override != null:
		return override
	if model_source != "":
		# Sidecar is <model>.<key>.json; fall back to <dir>/<hero>.<key>.json so a renamed
		# model file (e.g. detective_final.glb) still finds detective.correctives.json.
		var path := "%s.%s.json" % [model_source.get_basename(), key]
		var hero := str(owner.get_meta("hero", "")) if owner != null else ""
		if not FileAccess.file_exists(path) and hero != "":
			path = "%s/%s.%s.json" % [model_source.get_base_dir(), hero, key]
		if FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed != null:
				return parsed
			push_warning("CharacterRig: could not parse " + path)
	if body != null:
		var nodes: Array = [body]
		nodes.append_array(body.find_children("*", "", true, false))
		for n in nodes:
			var holders: Array = [n]
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				holders.append((n as MeshInstance3D).mesh)
			for h in holders:
				if (h as Object).has_meta("extras"):
					var extras: Variant = (h as Object).get_meta("extras")
					if extras is Dictionary and (extras as Dictionary).has(key):
						return extras[key]
	return null

func _order() -> void:
	# Keep the modifier stack order regardless of build order.
	for n in [foot_plan, foot_ik, foot_limit, foot_align, twist, springs, spring_guard, correctives]:
		if n != null and n.get_parent() == skeleton:
			skeleton.move_child(n, skeleton.get_child_count() - 1)

func _skeleton_forward() -> Vector3:
	# Character forward (+Z of the body) expressed in skeleton space.
	var rel := Transform3D.IDENTITY
	var n: Node = skeleton
	while n != null and n != owner and n is Node3D:
		rel = (n as Node3D).transform * rel
		if n == body:
			break
		n = n.get_parent()
	var f := rel.basis.orthonormalized().inverse() * Vector3.BACK
	return f.normalized() if f.length() > 0.001 else Vector3.BACK

func _is_ancestor(a: int, b: int) -> bool:
	var p := b
	while p >= 0:
		if p == a:
			return true
		p = skeleton.get_bone_parent(p)
	return false

func _bone_length(i: int) -> float:
	var l := skeleton.get_bone_rest(i).origin.length()
	return l if l > 0.001 else 0.08

static func _prefix_of(bone_name: String) -> String:
	var n := bone_name.to_lower()
	for strip in ["mixamorig_", "mixamorig:"]:
		if n.begins_with(strip):
			n = n.substr(strip.length())
	for p in SPRING_PREFIXES:
		if n.begins_with(p):
			return p
	return ""
