class_name CameraState3D
extends RefCounted
## Complete output state of a VirtualCamera3D pipeline evaluation or blend.

const EPSILON: float = 1e-6

var raw_position: Vector3 = Vector3.ZERO
var raw_orientation: Quaternion = Quaternion.IDENTITY
var position_correction: Vector3 = Vector3.ZERO
var orientation_correction: Quaternion = Quaternion.IDENTITY
var reference_up: Vector3 = Vector3.UP
var reference_look_at: Vector3 = Vector3.ZERO
var has_look_at: bool = false
var lens: CameraLens3D = CameraLens3D.new()
var shot_quality: float = 1.0


## Returns final camera position including position_correction.
func get_final_position() -> Vector3:
	return raw_position + position_correction


## Returns final camera orientation including orientation_correction and local -Z Dutch roll.
func get_final_orientation() -> Quaternion:
	var base_rot: Quaternion = _get_pre_dutch_orientation()
	if lens != null and absf(lens.dutch) > EPSILON:
		var dutch_quat: Quaternion = Quaternion(Vector3.FORWARD, deg_to_rad(lens.dutch))
		return (base_rot * dutch_quat).normalized()
	return base_rot


## Returns final camera Transform3D in world space.
func get_final_transform() -> Transform3D:
	return Transform3D(Basis(get_final_orientation()), get_final_position())


## Resets all state fields to clean defaults.
func reset() -> void:
	raw_position = Vector3.ZERO
	raw_orientation = Quaternion.IDENTITY
	position_correction = Vector3.ZERO
	orientation_correction = Quaternion.IDENTITY
	reference_up = Vector3.UP
	reference_look_at = Vector3.ZERO
	has_look_at = false
	if lens == null:
		lens = CameraLens3D.new()
	else:
		lens.fov = 60.0
		lens.near = 0.05
		lens.far = 1000.0
		lens.dutch = 0.0
	shot_quality = 1.0


## Deep-copies all fields from another CameraState3D.
func copy_from(other: CameraState3D) -> void:
	if other == null:
		return
	raw_position = other.raw_position
	raw_orientation = other.raw_orientation
	position_correction = other.position_correction
	orientation_correction = other.orientation_correction
	reference_up = other.reference_up
	reference_look_at = other.reference_look_at
	has_look_at = other.has_look_at
	lens = other.lens.duplicate_lens() if other.lens != null else CameraLens3D.new()
	shot_quality = other.shot_quality


## Interpolates two CameraState3D instances using shortest-arc quaternion slerp.
static func lerp_state(a: CameraState3D, b: CameraState3D, weight: float) -> CameraState3D:
	var result: CameraState3D = CameraState3D.new()
	if a == null and b == null:
		return result
	if a == null:
		result.copy_from(b)
		return result
	if b == null:
		result.copy_from(a)
		return result

	var w: float = clampf(weight, 0.0, 1.0)
	result.raw_position = a.get_final_position().lerp(b.get_final_position(), w)
	result.position_correction = Vector3.ZERO

	var qa: Quaternion = a._get_pre_dutch_orientation()
	var qb: Quaternion = b._get_pre_dutch_orientation()
	if qa.dot(qb) < 0.0:
		qb = -qb
	result.raw_orientation = qa.slerp(qb, w).normalized()
	result.orientation_correction = Quaternion.IDENTITY

	var up_a: Vector3 = a.reference_up.normalized() if a.reference_up.length_squared() > EPSILON else Vector3.UP
	var up_b: Vector3 = b.reference_up.normalized() if b.reference_up.length_squared() > EPSILON else Vector3.UP
	var blended_up: Vector3 = up_a.lerp(up_b, w)
	result.reference_up = blended_up.normalized() if blended_up.length_squared() > EPSILON else up_b

	if a.has_look_at and b.has_look_at:
		result.has_look_at = true
		result.reference_look_at = a.reference_look_at.lerp(b.reference_look_at, w)
	elif a.has_look_at:
		result.has_look_at = w < 1.0
		result.reference_look_at = a.reference_look_at
	elif b.has_look_at:
		result.has_look_at = w > 0.0
		result.reference_look_at = b.reference_look_at
	else:
		result.has_look_at = false
		result.reference_look_at = Vector3.ZERO

	var lens_a: CameraLens3D = a.lens if a.lens != null else CameraLens3D.new()
	var lens_b: CameraLens3D = b.lens if b.lens != null else CameraLens3D.new()
	result.lens = lens_a.lerp_lens(lens_b, w)
	result.shot_quality = lerpf(a.shot_quality, b.shot_quality, w)
	return result


func _get_pre_dutch_orientation() -> Quaternion:
	var r: Quaternion = raw_orientation.normalized() if raw_orientation.length_squared() > EPSILON else Quaternion.IDENTITY
	var c: Quaternion = orientation_correction.normalized() if orientation_correction.length_squared() > EPSILON else Quaternion.IDENTITY
	return (r * c).normalized()
