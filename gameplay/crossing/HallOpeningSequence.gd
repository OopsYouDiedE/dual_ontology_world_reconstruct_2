extends CanvasLayer
## Opening of the Public Hall (03:38 AM), powered by StoryDirector: a single 2.5 s beat of opening
## the eyes and sitting up on the west-wing cot, one line of inner voice, then the view and the
## legs are handed straight back. Everything after that is the player's own looking around
## (see HallAwakening.gd); Hale is met in person in the nave, not shown by the camera.

signal finished

const StoryDirector = preload("res://framework/level/StoryDirector.gd")

const WAKE_EYE := Vector3(-0.72, 0.86, 0.0)
## Standing up into the 1 m gap between the two cots, clear of the bedside cabinet that stands
## flush against the head wall behind (its pool of light spills past): the first view holds the
## lantern on the chest at the foot (middle) and the arch out of the wing to the nave (far) —
## never a wall. The strip between the cots stays open to the aisle (capsule 0.29 m).
const STAND_EYE := Vector3(-0.40, 1.55, 1.075)
## Heading and pitch (radians, < 0 looks down) of that first view.
const STAND_FACING := Vector3(1.0, 0.0, -0.10)
const STAND_PITCH := -0.24
const WAKE_SECONDS := 2.5

const BEATS := [
	{
		"id": "natural_wake",
		"speaker": "",
		"text": "……我在哪？",
		"text_en": "...Where am I?",
		"duration": WAKE_SECONDS,
		"shot": "wake",
		"shift": 0.0,
	},
]

var active: bool:
	get: return is_instance_valid(_director) and _director.active

var beat_index: int:
	get: return _director.beat_index if is_instance_valid(_director) else -1

var last_skipped := false

var _director: CanvasLayer
var _cot_pos := Vector3.ZERO
var _player_eye_pos := Vector3.ZERO
var _player_look := Vector3.FORWARD
var _player_fov := 73.0

func _ready() -> void:
	layer = 20
	_director = StoryDirector.new()
	add_child(_director)
	_director.finished.connect(func(skipped: bool) -> void:
		last_skipped = skipped
		finished.emit()
	)

func start(viewport: SubViewport, player_cam: Camera3D, cot_pos: Vector3, _pendulum_pos: Vector3, _gate_pos: Vector3, shift := Callable()) -> void:
	if active or viewport == null or player_cam == null:
		return
	last_skipped = false
	_cot_pos = cot_pos
	_player_eye_pos = player_cam.global_position
	_player_look = -player_cam.global_transform.basis.z
	_player_fov = player_cam.fov
	_director.play_sequence({
		"beats": BEATS,
		"viewport": viewport,
		"player_cam": player_cam,
		"eyelid_duration": 2.0,
		"shot_driver": _drive_camera,
		"shift_driver": shift,
	})

func skip() -> void:
	if is_instance_valid(_director):
		_director.skip()

## Sit up from the pillow and settle exactly on the player's own eye and heading, so the hand-off
## to mouse look has no cut and no swing.
func _drive_camera(cam: Camera3D, _beat: Dictionary, t: float, elapsed: float) -> void:
	var cot_eye := _cot_pos + WAKE_EYE
	var sway := sin(elapsed * 2.2) * exp(-elapsed * 1.4) * 0.010
	cam.global_position = cot_eye.lerp(_player_eye_pos, t) + Vector3(sway, 0.0, 0.0)
	var ceiling_drift := (cot_eye + Vector3(1.2, 1.4, 0.1)).lerp(_player_eye_pos + _player_look * 3.0, t)
	cam.look_at(ceiling_drift, Vector3.UP)
	cam.fov = _player_fov

func snapshot() -> Dictionary:
	return _director.snapshot() if is_instance_valid(_director) else {}
