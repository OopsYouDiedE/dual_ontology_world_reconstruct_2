extends Node
## Damped displacement modes in skeleton space. The mesh holds rest shape,
## skinning, fabric class and seam restrictions. No clock-driven sway.
const CHANNELS := [&"drape_wool", &"drape_canvas", &"drape_cotton", &"drape_silk", &"drape_knit"]
# Angular frequency, damping ratio, relative inertia, excursion cap in metres.
const MODES := [
	Vector4(12.0, 0.68, 0.58, 0.078),
	Vector4(21.0, 0.85, 0.40, 0.036),
	Vector4(15.5, 0.63, 0.56, 0.065),
	Vector4(8.5, 0.46, 0.78, 0.118),
	Vector4(13.0, 0.87, 0.45, 0.046)
]
var parts: Array[MeshInstance3D]
var rig: Skeleton3D
var hip := -1
var knees: Array[int] = []
var offset := PackedVector3Array()
var velocity := PackedVector3Array()
var previous := Vector3.ZERO
var speed := Vector3.ZERO
var facing := Vector3.ZERO
var primed := false


func configure(skeleton: Skeleton3D, layers: Array[MeshInstance3D]) -> void:
	if not is_instance_valid(skeleton):
		return
	rig = skeleton
	parts = layers
	process_priority = 50
	for i in rig.get_bone_count():
		if String(rig.get_bone_name(i)).ends_with("Hips"):
			hip = i
		elif String(rig.get_bone_name(i)).ends_with("LeftLeg") or String(rig.get_bone_name(i)).ends_with("RightLeg"):
			knees.append(i)
	offset.resize(CHANNELS.size())
	velocity.resize(CHANNELS.size())


func _process(delta: float) -> void:
	if not is_instance_valid(rig) or hip < 0 or delta <= 0.00001:
		return
	var pose := rig.global_transform * rig.get_bone_global_pose(hip)
	var position := pose.origin
	var forward := pose.basis.z.normalized() if pose.basis.z.length_squared() > 0.0001 else Vector3.BACK
	var shift := position - previous
	if not primed or delta > 0.12 or shift.length() > 0.9:
		primed = true
		speed = Vector3.ZERO
		offset.fill(Vector3.ZERO)
		velocity.fill(Vector3.ZERO)
	else:
		var current := shift / delta
		var force := (speed - current) / delta + (facing - forward) * (1.75 / delta)
		var local := rig.global_basis.orthonormalized().inverse() * force
		advance(delta, local.limit_length(34.0) * Vector3(1.0, 0.32, 1.0))
		speed = current
	previous = position
	facing = forward
	var stride := Vector2.ZERO
	var hip_z := rig.get_bone_global_pose(hip).origin.z
	for index in knees:
		var dz := rig.get_bone_global_pose(index).origin.z - hip_z
		stride.x = maxf(stride.x, dz - 0.06)
		stride.y = maxf(stride.y, -dz - 0.06)
	for part in parts:
		if not is_instance_valid(part):
			continue
		if part.visible and part.name != &"DetectiveCommon":
			part.set_instance_shader_parameter(&"drape_stride", stride)
			for i in CHANNELS.size():
				part.set_instance_shader_parameter(CHANNELS[i], offset[i])


func advance(dt: float, acceleration: Vector3) -> void:
	var count := maxi(1, ceili(dt * 120.0))
	var h := dt / count
	for i in MODES.size():
		var m: Vector4 = MODES[i]
		var x := offset[i]
		var v := velocity[i]
		for j in count:
			v += (acceleration * m.z - x * m.x * m.x - v * (2.0 * m.y * m.x)) * h
			x += v * h
			if x.length() > m.w:
				x = x.limit_length(m.w)
				var normal := x.normalized()
				v -= normal * maxf(0.0, v.dot(normal))
		velocity[i] = v
		offset[i] = x
