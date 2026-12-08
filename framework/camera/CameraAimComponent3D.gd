class_name CameraAimComponent3D
extends Resource
## Base class for VirtualCamera3D Aim stage components (orients the camera).


## Mutates the camera state during Stage.AIM.
func mutate_state(_vcam: VirtualCamera3D, _state: CameraState3D, _delta: float) -> void:
	pass


## Notifies the component that the look-at target teleported by delta_pos.
func on_target_warped(_delta_pos: Vector3) -> void:
	pass


## Resets internal damping and aim tracking state.
func reset_camera_state() -> void:
	pass
