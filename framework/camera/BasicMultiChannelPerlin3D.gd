class_name BasicMultiChannelPerlin3D
extends Resource
## Cinemachine 3.x BasicMultiChannelPerlin equivalent for Godot 4.7.
## Applies 6D independent-seed FastNoiseLite procedural camera shake (Pos XYZ + Rot Pitch/Yaw/Roll).

## Global multiplier for positional and rotational noise amplitudes.
@export_range(0.0, 10.0, 0.01) var amplitude_gain: float = 1.0
## Global multiplier for noise playback speed / frequency.
@export_range(0.0, 20.0, 0.01) var frequency_gain: float = 1.0
## Maximum local-space positional shake amplitude (meters) per axis.
@export var pos_amplitude: Vector3 = Vector3(0.05, 0.05, 0.02)
## Maximum rotational shake amplitude (degrees): X = Pitch, Y = Yaw, Z = Roll.
@export var rot_amplitude_deg: Vector3 = Vector3(0.5, 0.5, 0.3)
## Local-space pivot offset around which rotational noise is applied.
@export var pivot_offset: Vector3 = Vector3.ZERO
## Base seed used to derive 6 independent FastNoiseLite channel seeds.
@export var base_seed: int = 1337:
	set(value):
		base_seed = value
		_initialized = false
## Base frequency fed to each FastNoiseLite channel.
@export_range(0.01, 20.0, 0.01) var base_frequency: float = 1.0:
	set(value):
		base_frequency = maxf(value, 0.001)
		_initialized = false

var _noise_time: float = 0.0
var _initialized: bool = false
var _channels: Array[FastNoiseLite] = []


func mutate_state(_vcam: Node, state: RefCounted, delta: float) -> void:
	var cam_state: CameraState3D = state as CameraState3D
	if cam_state == null:
		return
	if amplitude_gain <= 0.0:
		return

	_ensure_channels()
	if delta > 0.0:
		_noise_time += delta * frequency_gain

	var sample_pos: Vector3 = Vector3(
		_channels[0].get_noise_1d(_noise_time),
		_channels[1].get_noise_1d(_noise_time),
		_channels[2].get_noise_1d(_noise_time)
	) * pos_amplitude * amplitude_gain

	var sample_rot_deg: Vector3 = Vector3(
		_channels[3].get_noise_1d(_noise_time),
		_channels[4].get_noise_1d(_noise_time),
		_channels[5].get_noise_1d(_noise_time)
	) * rot_amplitude_deg * amplitude_gain

	var sample_rot_rad: Vector3 = Vector3(
		deg_to_rad(sample_rot_deg.x),
		deg_to_rad(sample_rot_deg.y),
		deg_to_rad(sample_rot_deg.z)
	)
	var rot_offset: Quaternion = Quaternion.from_euler(sample_rot_rad).normalized()

	var local_pos_offset: Vector3 = sample_pos
	if pivot_offset != Vector3.ZERO:
		local_pos_offset += pivot_offset - (rot_offset * pivot_offset)

	var current_orient: Quaternion = (cam_state.raw_orientation * cam_state.orientation_correction).normalized()
	cam_state.position_correction += current_orient * local_pos_offset
	cam_state.orientation_correction = (cam_state.orientation_correction * rot_offset).normalized()


func reset_camera_state() -> void:
	_noise_time = 0.0


func reseed(new_seed: int) -> void:
	base_seed = new_seed
	_initialized = false
	_ensure_channels()


func _ensure_channels() -> void:
	if _initialized and _channels.size() == 6:
		return
	_channels.clear()
	const SEED_STRIDE: int = 104729
	for i: int in range(6):
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_PERLIN
		noise.seed = base_seed + i * SEED_STRIDE
		noise.frequency = base_frequency
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		_channels.append(noise)
	_initialized = true
