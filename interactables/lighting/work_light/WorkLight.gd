@tool
class_name WorkLightProp
extends "res://interactables/InteractablePropBase.gd"
## Minimalist industrial construction work light (4 Meshes + 1 SpotLight3D).
## States: "wall" (amber-yellow), "bridge" (cyan), "off" (muted grey, tilted down).

@export var wall_yaw_deg: float = 0.0
@export var bridge_yaw_deg: float = 90.0
@export var active_pitch_deg: float = -8.0
@export var off_pitch_deg: float = -36.0
@export var spot_range: float = 14.0
@export var spot_angle_deg: float = 38.0

var _head: Node3D = null
var _spot: SpotLight3D = null
var _lens_mat: StandardMaterial3D = null


func _build_visuals() -> void:
	var frame_mat := _make_mat(Color(0.20, 0.22, 0.25), 0.0, 0.45, 0.55)
	var housing_mat := _make_mat(Color(0.84, 0.62, 0.16), 0.0, 0.18, 0.48)
	_lens_mat = _make_mat(Color(0.42, 0.45, 0.48), 0.0, 0.05, 0.22)

	# 1. Heavy tripod/floor base (with collision)
	_add_box(self, "StandBase", Vector3(0.36, 0.04, 0.36), Vector3(0.0, 0.02, 0.0), frame_mat, true)
	# 2. Vertical stand pole
	_add_cyl(self, "StandPole", 0.024, 0.030, 1.08, Vector3(0.0, 0.58, 0.0), frame_mat, 12)

	# Rotatable head pivot
	_head = Node3D.new()
	_head.name = "WorkLightHead"
	_head.position = Vector3(0.0, 1.18, 0.0)
	add_child(_head)

	# 3. Lamp head box housing
	_add_box(_head, "LampHousing", Vector3(0.26, 0.20, 0.16), Vector3.ZERO, housing_mat, false)
	# 4. Bright circular lamp lens facing -Z
	_add_cyl(_head, "LampLens", 0.082, 0.082, 0.024, Vector3(0.0, 0.0, -0.086), _lens_mat, 16, Vector3(90.0, 0.0, 0.0))

	# 1 SpotLight3D (no volumetric shader)
	_spot = SpotLight3D.new()
	_spot.name = "WorkSpotLight"
	_spot.position = Vector3(0.0, 0.0, -0.11)
	_spot.spot_range = spot_range
	_spot.spot_angle = spot_angle_deg
	_spot.spot_attenuation = 1.1
	_spot.shadow_enabled = false
	_head.add_child(_spot)

	apply_visual_state("wall")


func apply_visual_state(state: String) -> void:
	if _head == null or _spot == null or _lens_mat == null:
		return
	match state:
		"wall":
			var col := Color(1.0, 0.84, 0.32)
			_set_mat_color(_lens_mat, col, 2.6)
			_head.rotation_degrees = Vector3(active_pitch_deg, wall_yaw_deg, 0.0)
			_spot.visible = true
			_spot.light_color = col
			_spot.light_energy = 4.2
		"bridge":
			var col := Color(0.32, 0.90, 1.0)
			_set_mat_color(_lens_mat, col, 2.6)
			_head.rotation_degrees = Vector3(active_pitch_deg, bridge_yaw_deg, 0.0)
			_spot.visible = true
			_spot.light_color = col
			_spot.light_energy = 4.2
		_:
			_set_mat_color(_lens_mat, Color(0.42, 0.45, 0.48), 0.0)
			_head.rotation_degrees = Vector3(off_pitch_deg, wall_yaw_deg, 0.0)
			_spot.visible = false
