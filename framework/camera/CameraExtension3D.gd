class_name CameraExtension3D
extends Resource
## Base class for VirtualCamera3D pipeline extensions (pre-pipeline and post-stage hooks).

@export var enabled: bool = true


## Called before Stage.BODY executes.
func pre_pipeline_mutate(_vcam: VirtualCamera3D, _state: CameraState3D, _delta: float) -> void:
	pass


## Called after each pipeline stage (VirtualCamera3D.Stage).
func post_pipeline_stage(_vcam: VirtualCamera3D, _stage: int, _state: CameraState3D, _delta: float) -> void:
	pass


## Notifies the extension that a camera target teleported by delta_pos.
func on_target_warped(_delta_pos: Vector3) -> void:
	pass


## Resets any internal extension state.
func reset_camera_state() -> void:
	pass
