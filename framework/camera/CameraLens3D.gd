class_name CameraLens3D
extends Resource
## Camera lens parameters (FOV, clipping planes, and Dutch roll in degrees).

@export_range(1.0, 179.0, 0.1) var fov: float = 60.0
@export_range(0.001, 100.0, 0.001) var near: float = 0.05
@export_range(0.1, 100000.0, 0.1) var far: float = 1000.0
## Dutch roll angle in degrees around the camera's local forward (-Z) axis.
@export_range(-180.0, 180.0, 0.1) var dutch: float = 0.0


## Returns an independent shallow copy of this lens resource.
func duplicate_lens() -> CameraLens3D:
	var copy: CameraLens3D = CameraLens3D.new()
	copy.fov = fov
	copy.near = near
	copy.far = far
	copy.dutch = dutch
	return copy


## Copies all lens parameters from another CameraLens3D.
func copy_from(other: CameraLens3D) -> void:
	if other == null:
		return
	fov = other.fov
	near = other.near
	far = other.far
	dutch = other.dutch


## Linearly interpolates between this lens and other by weight in [0, 1].
func lerp_lens(other: CameraLens3D, weight: float) -> CameraLens3D:
	if other == null:
		return duplicate_lens()
	var w: float = clampf(weight, 0.0, 1.0)
	var result: CameraLens3D = CameraLens3D.new()
	result.fov = lerpf(fov, other.fov, w)
	result.near = lerpf(near, other.near, w)
	result.far = lerpf(far, other.far, w)
	result.dutch = lerpf(dutch, other.dutch, w)
	return result


## Applies FOV and clipping plane settings to a Godot Camera3D.
func apply_to_camera(cam: Camera3D) -> void:
	if cam == null:
		return
	cam.fov = clampf(fov, 1.0, 179.0)
	cam.near = maxf(near, 0.001)
	cam.far = maxf(far, cam.near + 0.01)
