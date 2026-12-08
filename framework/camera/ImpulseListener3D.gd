class_name ImpulseListener3D
extends CameraExtension3D
## Cinemachine 3.x CinemachineImpulseListener equivalent for Godot 4.7.
## Runs after the NOISE stage (stage == 2), sampling CameraImpulseBus for
## directional positional kicks and Trauma^2 6D high-frequency aftershocks.

const STAGE_NOISE: int = 2

## Overall multiplier for impulse position offset and trauma gain.
@export_range(0.0, 10.0, 0.01) var gain: float = 1.0
## Bitmask filtering which CameraImpulseBus channels this listener responds to.
@export var channel_mask: int = 1
## Linear decay rate of internal trauma per second.
@export_range(0.01, 20.0, 0.05) var trauma_decay_rate: float = 1.5
## Maximum rotational aftershock (degrees) at trauma == 1.0: X = Pitch, Y = Yaw, Z = Roll.
@export var max_rot_deg: Vector3 = Vector3(4.0, 4.0, 6.0)
## Maximum local-space positional aftershock (meters) at trauma == 1.0.
@export var max_pos_offset: Vector3 = Vector3(0.15, 0.15, 0.1)
## High-frequency noise speed for Trauma^2 aftershock.
@export_range(1.0, 60.0, 0.5) var shake_frequency: float = 22.0
## Seed base for the 6D aftershock FastNoiseLite channels.
@export var noise_seed: int = 4201

var _trauma: float = 0.0
var _time: float = 0.0
var _initialized: bool = false
var _channels: Array[FastNoiseLite] = []


func pre_pipeline_mutate(_vcam: VirtualCamera3D, _state: CameraState3D, _delta: float) -> void:
	pass


func post_pipeline_stage(_vcam: VirtualCamera3D, stage: int, state: CameraState3D, delta: float) -> void:
	if not enabled or stage != STAGE_NOISE:
		return
	var cam_state: CameraState3D = state
	if cam_state == null:
		return

	if delta > 0.0:
		_trauma = maxf(0.0, _trauma - trauma_decay_rate * delta)
		_time += delta * shake_frequency

	var listener_pos: Vector3 = cam_state.raw_position + cam_state.position_correction
	var sample: Dictionary = CameraImpulseBus.sample_at(listener_pos, channel_mask)
	var pos_kick: Vector3 = (sample.get("position_offset", Vector3.ZERO) as Vector3) * gain
	var trauma_add: float = float(sample.get("trauma_add", 0.0)) * gain

	if trauma_add > 0.0:
		_trauma = clampf(maxf(_trauma, trauma_add), 0.0, 1.0)

	# Apply directional positional impulse in world space.
	cam_state.position_correction += pos_kick

	# Apply Trauma^2 6D high-frequency aftershock in camera local space.
	if _trauma > 0.0001:
		_ensure_channels()
		var shake: float = _trauma * _trauma

		var local_pos_shake: Vector3 = Vector3(
			_channels[0].get_noise_1d(_time),
			_channels[1].get_noise_1d(_time),
			_channels[2].get_noise_1d(_time)
		) * max_pos_offset * shake

		var rot_deg_shake: Vector3 = Vector3(
			_channels[3].get_noise_1d(_time),
			_channels[4].get_noise_1d(_time),
			_channels[5].get_noise_1d(_time)
		) * max_rot_deg * shake

		var rot_rad: Vector3 = Vector3(
			deg_to_rad(rot_deg_shake.x),
			deg_to_rad(rot_deg_shake.y),
			deg_to_rad(rot_deg_shake.z)
		)
		var rot_q: Quaternion = Quaternion.from_euler(rot_rad).normalized()
		var cur_orient: Quaternion = (cam_state.raw_orientation * cam_state.orientation_correction).normalized()

		cam_state.position_correction += cur_orient * local_pos_shake
		cam_state.orientation_correction = (cam_state.orientation_correction * rot_q).normalized()


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + maxf(amount, 0.0), 0.0, 1.0)


func get_trauma() -> float:
	return _trauma


func reset_camera_state() -> void:
	_trauma = 0.0
	_time = 0.0


func _ensure_channels() -> void:
	if _initialized and _channels.size() == 6:
		return
	_channels.clear()
	const SEED_STRIDE: int = 7919
	for i: int in range(6):
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.seed = noise_seed + i * SEED_STRIDE
		noise.frequency = 1.0
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		_channels.append(noise)
	_initialized = true
