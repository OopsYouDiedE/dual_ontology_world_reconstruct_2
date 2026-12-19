class_name PrologueAirshipFlightController
extends Node
## Strictly forward-only 4-state FSM flight controller for the Chongqing Prologue
## Hero Winged Steam Airship and its distant horizon patrol companion.
##
## States: IDLE_HOVER -> LAUNCH_ACCEL -> CRUISE_SPLINE -> TOWER_ORBIT
## - Zero backward oscillation (no longitudinal sin() drift).
## - 10-point HERO_SPLINE_POINTS from S1 sky-canyon hover P0 (-2.5, 21.5, -42.0)
##   through S3 flyby P2 (24, 21, -10), S6 Baixiang window P4 (64, 27, -34),
##   S9 climb P6..P8, into C1-continuous CW orbit entry P9 (210.0, 114.0, -74.105).
## - Exact 5-criterion first-look-up gaze detector in _physics_process.
## - Curvature-driven banking (±6 deg), pitch clamp (±26 deg), propeller rad/s scaling,
##   F8 debug HUD, and headless QA helper APIs.

signal airship_first_gaze_triggered()
signal airship_state_changed(old_state: FlightState, new_state: FlightState)

enum FlightState {
	IDLE_HOVER,
	LAUNCH_ACCEL,
	CRUISE_SPLINE,
	TOWER_ORBIT,
}

const STATE_NAMES: PackedStringArray = [
	"IDLE_HOVER",
	"LAUNCH_ACCEL",
	"CRUISE_SPLINE",
	"TOWER_ORBIT",
]

## 10-point Hero spline (Godot coordinates: +X right, +Y up, -Z forward).
## P0 (-2.5, 21.5, -42.0) passes cleanly beneath S3 overpass (Y~4.4-5.3m < 6.20m) at pitch 26.6 deg from S1 spawn.
## P9 (210.0, 114.0, -74.105) enters CW tower orbit around (232, 114, -36), R=44m with C1 continuity.
const HERO_SPLINE_POINTS: Array[Vector3] = [
	Vector3(-2.5, 21.5, -42.0),    # P0: S1 sky-canyon idle hover anchor
	Vector3(9.0, 26.0, -15.5),     # P1: S1->S3 climb lead-out (clears EastCliffWall)
	Vector3(24.0, 28.5, -10.0),    # P2: S3 overpass close flyby (clears EastCliffWall)
	Vector3(44.0, 23.5, -20.0),    # P3: S4/S5 canyon bank toward Baixiang
	Vector3(64.0, 27.0, -34.0),    # P4: S6 Baixiang window showcase
	Vector3(90.0, 39.5, -42.0),    # P5: S7/S8 mist-sea bridge transition (clears ArchwayGate_Piers)
	Vector3(120.0, 48.0, -46.0),   # P6: S9 climb start
	Vector3(152.0, 72.0, -52.0),   # P7: S9 climb mid
	Vector3(182.0, 98.0, -60.0),   # P8: S9 climb crest approaching orbit entry
	Vector3(210.0, 114.0, -74.105), # P9: C1-continuous CW orbit entry
]

## Explicit incoming Bezier handle on P9 matching CW orbit tangent (+0.866, 0, -0.5) * 14m.
const HERO_SPLINE_P9_IN := Vector3(-12.124, 0.0, 7.0)

## Flight speed & FSM parameters.
const LAUNCH_DURATION_SEC := 3.0
const LAUNCH_TARGET_SPEED_MPS := 9.5
const CRUISE_MIN_SPEED_MPS := 8.5
const CRUISE_MAX_SPEED_MPS := 10.5
const ORBIT_CENTER := Vector3(232.0, 114.0, -36.0)
const ORBIT_RADIUS := 44.0
const ORBIT_SPEED_MPS := 7.5
const ORBIT_APPROACH_BLEND_M := 36.0

## Aerodynamic attitude & propeller scaling limits.
const MAX_BANK_DEG := 6.0
const MAX_PITCH_DEG := 26.0
const BANK_GAIN := 110.0
const BANK_SMOOTH_TAU := 0.45
const ORIENT_SMOOTH_TAU := 0.22
const PROP_IDLE_RAD_S := 2.8
const PROP_MAX_RAD_S := 20.5
const IDLE_VERTICAL_BOB_M := 0.24
const IDLE_VERTICAL_BOB_FREQ := 0.75

## Exact 5-criterion first-look-up gaze detector thresholds.
const GAZE_MIN_PITCH_DEG := 14.0
const GAZE_MAX_ANGLE_DEG := 25.0
const GAZE_DWELL_REQUIRED_SEC := 0.16
const GAZE_RAYCAST_MASK := 1 << 0 # Physics Layer 1 ("World") only.
const GAZE_MAX_PASSTHROUGH_HITS := 8

## Colliders on Layer 1 ignored by the gaze LOS raycast (railings, fog, airship).
const GAZE_PASSTHROUGH_KEYWORDS: PackedStringArray = [
	"railing",
	"balustrade",
	"handrail",
	"fence",
	"fog",
	"mist",
	"airship",
	"memoryfade",
	"banner",
	"lantern",
]

## Distant horizon airship forward-only outer patrol.
const DISTANT_ORBIT_CENTER := Vector3(232.0, 72.0, -36.0)
const DISTANT_ORBIT_RADIUS := 115.0
const DISTANT_ORBIT_SPEED_MPS := 4.2
const DISTANT_PROP_RAD_S := 9.5

@export var require_first_gaze: bool = true
@export var hero_airship_path: NodePath
@export var distant_airship_path: NodePath
@export var camera_override_path: NodePath
@export var show_debug_hud: bool = false

var _state: FlightState = FlightState.IDLE_HOVER
var _hero_airship: Node3D = null
var _distant_airship: Node3D = null
var _camera_override: Camera3D = null
var _resolved_once: bool = false

var _hero_propellers: Array[Node3D] = []
var _distant_propellers: Array[Node3D] = []
var _hero_collider_rids: Array[RID] = []

var _curve: Curve3D = null
var _spline_length: float = 0.0
var _spline_distance: float = 0.0
var _prev_spline_distance: float = 0.0
var _monotone_forward_ok: bool = true

var _speed_mps: float = 0.0
var _launch_elapsed: float = 0.0
var _hover_time: float = 0.0
var _orbit_angle_rad: float = 0.0
var _distant_angle_rad: float = 0.0

var _current_pitch_deg: float = 0.0
var _current_bank_deg: float = 0.0
var _propeller_rad_s: float = PROP_IDLE_RAD_S

var _gaze_dwell_sec: float = 0.0
var _gaze_triggered: bool = false
var _gaze_exclude: Array[RID] = []
var _gaze_query: PhysicsRayQueryParameters3D = null
var _last_gaze_criteria: Dictionary = {
	"pitch_ok": false,
	"angle_ok": false,
	"frustum_ok": false,
	"raycast_ok": false,
	"dwell_ok": false,
	"pitch_deg": 0.0,
	"angle_deg": 180.0,
	"dwell_sec": 0.0,
}

var _hud_layer: CanvasLayer = null
var _hud_label: Label = null


func _ready() -> void:
	_ensure_hero_spline()
	_resolve_scene_nodes()
	_initialize_distant_angle()
	qa_reset_airship_to_idle()
	if show_debug_hud:
		_set_debug_hud_visible(true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_F8:
			_set_debug_hud_visible(not show_debug_hud)
			get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	_ensure_hero_spline()

	if not _resolved_once and (_hero_airship == null or not is_instance_valid(_hero_airship)):
		_resolved_once = true
		_resolve_scene_nodes()

	match _state:
		FlightState.IDLE_HOVER:
			_update_idle_hover(delta)
			_evaluate_first_gaze(delta)
		FlightState.LAUNCH_ACCEL:
			_update_launch_accel(delta)
		FlightState.CRUISE_SPLINE:
			_update_cruise_spline(delta)
		FlightState.TOWER_ORBIT:
			_update_tower_orbit(delta)

	_update_propellers(delta)
	_update_distant_airship(delta)
	_update_debug_hud()


## Binds airship nodes explicitly (called by PrologueImperialTower wiring).
func bind_airships(hero: Node3D, distant: Node3D = null) -> void:
	_ensure_hero_spline()
	_resolved_once = true
	_hero_airship = hero
	_distant_airship = distant
	_cache_propellers_and_colliders()
	_initialize_distant_angle()
	if _state == FlightState.IDLE_HOVER:
		_place_hero_at_idle_pose()


## Optional camera override for deterministic QA or cutscenes.
func set_camera_override(cam: Camera3D) -> void:
	_camera_override = cam


func get_flight_state() -> FlightState:
	return _state


func get_flight_state_name() -> String:
	return STATE_NAMES[int(_state)]


func get_current_speed_mps() -> float:
	return _speed_mps


func get_hero_airship() -> Node3D:
	return _hero_airship


## Headless QA API: resets hero airship cleanly to IDLE_HOVER at P0.
func qa_reset_airship_to_idle() -> void:
	_ensure_hero_spline()
	var old_state := _state
	_state = FlightState.IDLE_HOVER
	_spline_distance = 0.0
	_prev_spline_distance = 0.0
	_monotone_forward_ok = true
	_speed_mps = 0.0
	_launch_elapsed = 0.0
	_hover_time = 0.0
	_current_bank_deg = 0.0
	_propeller_rad_s = PROP_IDLE_RAD_S
	_gaze_dwell_sec = 0.0
	_gaze_triggered = false
	_orbit_angle_rad = atan2(
		HERO_SPLINE_POINTS[HERO_SPLINE_POINTS.size() - 1].z - ORBIT_CENTER.z,
		HERO_SPLINE_POINTS[HERO_SPLINE_POINTS.size() - 1].x - ORBIT_CENTER.x
	)
	_reset_gaze_criteria()
	_place_hero_at_idle_pose()
	if old_state != _state:
		airship_state_changed.emit(old_state, _state)


## Headless QA API: forces first-gaze trigger immediately from IDLE_HOVER.
func qa_force_trigger() -> void:
	if _state != FlightState.IDLE_HOVER:
		return
	_gaze_dwell_sec = maxf(_gaze_dwell_sec, GAZE_DWELL_REQUIRED_SEC)
	_last_gaze_criteria["dwell_sec"] = _gaze_dwell_sec
	_last_gaze_criteria["dwell_ok"] = true
	_trigger_launch()


## Headless QA API: returns complete flight & gaze telemetry snapshot.
func qa_get_telemetry() -> Dictionary:
	_ensure_hero_spline()
	var hero_pos := _get_node_world_pos(_hero_airship, _sample_spline_position(_spline_distance))
	var hero_rot := _get_node_world_rot_deg(_hero_airship, Vector3(_current_pitch_deg, 0.0, _current_bank_deg))
	var distant_pos := _get_node_world_pos(_distant_airship, _compute_distant_position(_distant_angle_rad))
	return {
		"state": int(_state),
		"state_name": get_flight_state_name(),
		"speed_mps": _speed_mps,
		"spline_distance_m": _spline_distance,
		"spline_length_m": _spline_length,
		"spline_progress_01": clampf(_spline_distance / maxf(_spline_length, 0.001), 0.0, 1.0),
		"hero_position": hero_pos,
		"hero_rotation_deg": hero_rot,
		"pitch_deg": _current_pitch_deg,
		"bank_deg": _current_bank_deg,
		"propeller_rad_s": _propeller_rad_s,
		"gaze_dwell_sec": _gaze_dwell_sec,
		"gaze_triggered": _gaze_triggered,
		"gaze_criteria": _last_gaze_criteria.duplicate(),
		"orbit_angle_rad": _orbit_angle_rad,
		"distant_position": distant_pos,
		"distant_speed_mps": DISTANT_ORBIT_SPEED_MPS,
		"monotone_forward_ok": _monotone_forward_ok,
	}


func _ensure_hero_spline() -> void:
	if _curve != null:
		return
	_curve = Curve3D.new()
	_curve.bake_interval = 0.5
	var count := HERO_SPLINE_POINTS.size()
	for i in range(count):
		var p := HERO_SPLINE_POINTS[i]
		var in_handle := Vector3.ZERO
		var out_handle := Vector3.ZERO
		if i == count - 1:
			# Exact C1-continuous CW orbit entry handle on P9.
			in_handle = HERO_SPLINE_P9_IN
			out_handle = -HERO_SPLINE_P9_IN
		elif i == 0:
			var d0 := HERO_SPLINE_POINTS[1] - p
			out_handle = d0 * 0.30
		else:
			var tangent := (HERO_SPLINE_POINTS[i + 1] - HERO_SPLINE_POINTS[i - 1]) * 0.5
			var seg_in := (p - HERO_SPLINE_POINTS[i - 1]).length()
			var seg_out := (HERO_SPLINE_POINTS[i + 1] - p).length()
			var t_dir := tangent.normalized() if tangent.length_squared() > 1e-6 else Vector3.RIGHT
			in_handle = -t_dir * (seg_in * 0.30)
			out_handle = t_dir * (seg_out * 0.30)
		_curve.add_point(p, in_handle, out_handle)
	_spline_length = _curve.get_baked_length()


func _resolve_scene_nodes() -> void:
	if not hero_airship_path.is_empty():
		var node := get_node_or_null(hero_airship_path)
		if node is Node3D:
			_hero_airship = node as Node3D
	if not distant_airship_path.is_empty():
		var node := get_node_or_null(distant_airship_path)
		if node is Node3D:
			_distant_airship = node as Node3D
	if not camera_override_path.is_empty():
		var cam := get_node_or_null(camera_override_path)
		if cam is Camera3D:
			_camera_override = cam as Camera3D

	var parent := get_parent()
	if parent != null:
		if _hero_airship == null:
			_hero_airship = _find_node3d_by_name(parent, "WingedAirship_Hero")
		if _distant_airship == null:
			_distant_airship = _find_node3d_by_name(parent, "MemoryFade_WingedAirship_Distant")

	_cache_propellers_and_colliders()


func _find_node3d_by_name(root: Node, target_name: String) -> Node3D:
	var direct := root.get_node_or_null(target_name)
	if direct is Node3D:
		return direct as Node3D
	var arch := root.get_node_or_null("Architecture")
	if arch != null:
		var in_arch := arch.get_node_or_null(target_name)
		if in_arch is Node3D:
			return in_arch as Node3D
	var found := root.find_child(target_name, true, false)
	if found is Node3D:
		return found as Node3D
	return null


func _cache_propellers_and_colliders() -> void:
	_hero_propellers.clear()
	_distant_propellers.clear()
	_hero_collider_rids.clear()

	if is_instance_valid(_hero_airship):
		for child in _hero_airship.find_children("*", "Node3D", true, false):
			var lower := String(child.name).to_lower()
			if "prop" in lower or "rotor" in lower or "fan" in lower:
				_hero_propellers.append(child as Node3D)
			if child is CollisionObject3D:
				_hero_collider_rids.append((child as CollisionObject3D).get_rid())

	if is_instance_valid(_distant_airship):
		for child in _distant_airship.find_children("*", "Node3D", true, false):
			var lower := String(child.name).to_lower()
			if "prop" in lower or "rotor" in lower or "fan" in lower:
				_distant_propellers.append(child as Node3D)


func _initialize_distant_angle() -> void:
	if is_instance_valid(_distant_airship):
		var rel := _get_node_world_pos(_distant_airship, Vector3.ZERO) - DISTANT_ORBIT_CENTER
		if Vector2(rel.x, rel.z).length_squared() > 1.0:
			_distant_angle_rad = atan2(rel.z, rel.x)
			return
	# Default start angle northwest of Imperial Tower.
	_distant_angle_rad = deg_to_rad(-150.0)


func _set_state(new_state: FlightState) -> void:
	if new_state == _state:
		return
	var old_state := _state
	_state = new_state
	airship_state_changed.emit(old_state, new_state)


func _trigger_launch() -> void:
	if _state != FlightState.IDLE_HOVER:
		return
	_gaze_triggered = true
	_launch_elapsed = 0.0
	airship_first_gaze_triggered.emit()
	_set_state(FlightState.LAUNCH_ACCEL)


func _place_hero_at_idle_pose() -> void:
	if not is_instance_valid(_hero_airship):
		return
	var p0 := HERO_SPLINE_POINTS[0]
	var fwd := _sample_spline_tangent(0.0)
	_set_node_world_pos(_hero_airship, p0)
	_apply_airship_basis(_hero_airship, fwd, 0.0, 1.0)


func _update_idle_hover(delta: float) -> void:
	_hover_time += delta
	_speed_mps = 0.0
	_current_bank_deg = 0.0
	if not is_instance_valid(_hero_airship):
		return
	# Strictly vertical buoyancy only — zero horizontal/longitudinal backward oscillation.
	var bob_y := sin(_hover_time * IDLE_VERTICAL_BOB_FREQ) * IDLE_VERTICAL_BOB_M
	_set_node_world_pos(_hero_airship, HERO_SPLINE_POINTS[0] + Vector3(0.0, bob_y, 0.0))
	var fwd := _sample_spline_tangent(0.0)
	_apply_airship_basis(_hero_airship, fwd, 0.0, 1.0 - exp(-delta / ORIENT_SMOOTH_TAU))


func _evaluate_first_gaze(delta: float) -> void:
	if not require_first_gaze:
		_trigger_launch()
		return

	var cam := _get_active_camera()
	if cam == null or not is_instance_valid(cam):
		_gaze_dwell_sec = 0.0
		_reset_gaze_criteria()
		return

	var ship_pos := _get_node_world_pos(_hero_airship, HERO_SPLINE_POINTS[0])
	var cam_pos := cam.global_position
	var cam_fwd_raw := -cam.global_transform.basis.z
	if cam_fwd_raw.length_squared() < 1e-6:
		_gaze_dwell_sec = 0.0
		_reset_gaze_criteria()
		return
	var cam_fwd := cam_fwd_raw.normalized()
	var to_ship := ship_pos - cam_pos
	if to_ship.length_squared() < 1e-4:
		_gaze_dwell_sec = 0.0
		_reset_gaze_criteria()
		return
	var to_ship_dir := to_ship.normalized()

	# Criterion 1: camera upward pitch >= 14 deg
	var pitch_deg := rad_to_deg(asin(clampf(cam_fwd.y, -1.0, 1.0)))
	var pitch_ok := pitch_deg >= GAZE_MIN_PITCH_DEG

	# Criterion 2: angular deviation to airship <= 25 deg
	var angle_deg := rad_to_deg(cam_fwd.angle_to(to_ship_dir))
	var angle_ok := angle_deg <= GAZE_MAX_ANGLE_DEG

	# Criterion 3: airship inside camera view frustum
	var frustum_ok := (not cam.is_position_behind(ship_pos)) and cam.is_position_in_frustum(ship_pos)

	# Criterion 4: Layer-1 (1 << 0) passthrough LOS raycast ignoring railings/fog/airship
	var raycast_ok := false
	if pitch_ok and angle_ok and frustum_ok:
		raycast_ok = _check_gaze_los_passthrough(cam, cam_pos, ship_pos)

	# Criterion 5: continuous dwell >= 0.16s
	if pitch_ok and angle_ok and frustum_ok and raycast_ok:
		_gaze_dwell_sec += delta
	else:
		_gaze_dwell_sec = maxf(0.0, _gaze_dwell_sec - delta * 2.0)

	var dwell_ok := _gaze_dwell_sec >= GAZE_DWELL_REQUIRED_SEC
	_last_gaze_criteria["pitch_ok"] = pitch_ok
	_last_gaze_criteria["angle_ok"] = angle_ok
	_last_gaze_criteria["frustum_ok"] = frustum_ok
	_last_gaze_criteria["raycast_ok"] = raycast_ok
	_last_gaze_criteria["dwell_ok"] = dwell_ok
	_last_gaze_criteria["pitch_deg"] = pitch_deg
	_last_gaze_criteria["angle_deg"] = angle_deg
	_last_gaze_criteria["dwell_sec"] = _gaze_dwell_sec

	if dwell_ok:
		_trigger_launch()


func _check_gaze_los_passthrough(cam: Camera3D, from_pos: Vector3, to_pos: Vector3) -> bool:
	var world := cam.get_world_3d()
	if world == null:
		return true
	var space_state := world.direct_space_state
	if space_state == null:
		return true

	_gaze_exclude.clear()
	_gaze_exclude.append_array(_hero_collider_rids)
	var cam_parent := cam.get_parent()
	while cam_parent != null:
		if cam_parent is CollisionObject3D:
			_gaze_exclude.append((cam_parent as CollisionObject3D).get_rid())
			break
		cam_parent = cam_parent.get_parent()

	if _gaze_query == null:
		_gaze_query = PhysicsRayQueryParameters3D.new()
		_gaze_query.collision_mask = GAZE_RAYCAST_MASK
		_gaze_query.collide_with_areas = false
		_gaze_query.collide_with_bodies = true
	_gaze_query.from = from_pos
	_gaze_query.to = to_pos

	for _step in range(GAZE_MAX_PASSTHROUGH_HITS):
		_gaze_query.exclude = _gaze_exclude
		var hit := space_state.intersect_ray(_gaze_query)
		if hit.is_empty():
			return true
		var collider: Object = hit.get("collider")
		var hit_rid: RID = hit.get("rid", RID())
		if _is_gaze_passthrough_collider(collider):
			if hit_rid.is_valid():
				_gaze_exclude.append(hit_rid)
				continue
		return false
	return false


func _is_gaze_passthrough_collider(collider: Object) -> bool:
	if collider == null or not (collider is Node):
		return false
	var cur := collider as Node
	var depth := 0
	while cur != null and depth < 4:
		if cur == _hero_airship:
			return true
		var lower := String(cur.name).to_lower()
		for kw in GAZE_PASSTHROUGH_KEYWORDS:
			if kw in lower:
				return true
		cur = cur.get_parent()
		depth += 1
	return false


func _update_launch_accel(delta: float) -> void:
	_launch_elapsed += delta
	var u := clampf(_launch_elapsed / LAUNCH_DURATION_SEC, 0.0, 1.0)
	# Smoothstep acceleration from 0.0 -> 9.5 m/s over 3.0s.
	var eased := u * u * (3.0 - 2.0 * u)
	_speed_mps = LAUNCH_TARGET_SPEED_MPS * eased
	_advance_hero_along_spline(delta)
	if _launch_elapsed >= LAUNCH_DURATION_SEC and _state == FlightState.LAUNCH_ACCEL:
		_set_state(FlightState.CRUISE_SPLINE)


func _update_cruise_spline(delta: float) -> void:
	var curvature := _sample_spline_signed_curvature(_spline_distance)
	var tangent := _sample_spline_tangent(_spline_distance)
	# Vary cruise speed smoothly within [8.5, 10.5] m/s based on curvature & climb grade.
	var slow_factor := clampf(absf(curvature) * 28.0 + maxf(tangent.y, 0.0) * 0.9, 0.0, 1.0)
	var target_speed := lerpf(CRUISE_MAX_SPEED_MPS, CRUISE_MIN_SPEED_MPS, slow_factor)

	# Blend smoothly down toward ORBIT_SPEED_MPS (7.5 m/s) in the final approach to P9.
	var remaining := maxf(_spline_length - _spline_distance, 0.0)
	if remaining < ORBIT_APPROACH_BLEND_M:
		var blend := clampf(remaining / ORBIT_APPROACH_BLEND_M, 0.0, 1.0)
		target_speed = lerpf(ORBIT_SPEED_MPS, target_speed, blend * blend * (3.0 - 2.0 * blend))

	_speed_mps = lerpf(_speed_mps, target_speed, 1.0 - exp(-delta / 0.55))
	_advance_hero_along_spline(delta)


func _advance_hero_along_spline(delta: float) -> void:
	var step := maxf(_speed_mps * delta, 0.0)
	_prev_spline_distance = _spline_distance
	_spline_distance += step
	if _spline_distance < _prev_spline_distance - 1e-6:
		_monotone_forward_ok = false

	if _spline_distance >= _spline_length:
		var overflow_m := _spline_distance - _spline_length
		_spline_distance = _spline_length
		_orbit_angle_rad = atan2(
			HERO_SPLINE_POINTS[HERO_SPLINE_POINTS.size() - 1].z - ORBIT_CENTER.z,
			HERO_SPLINE_POINTS[HERO_SPLINE_POINTS.size() - 1].x - ORBIT_CENTER.x
		)
		_orbit_angle_rad = wrapf(_orbit_angle_rad + overflow_m / ORBIT_RADIUS, -PI, PI)
		_set_state(FlightState.TOWER_ORBIT)
		_apply_orbit_transform(delta)
		return

	if not is_instance_valid(_hero_airship):
		return
	var pos := _sample_spline_position(_spline_distance)
	var fwd := _sample_spline_tangent(_spline_distance)
	var curvature := _sample_spline_signed_curvature(_spline_distance)
	var target_bank := clampf(curvature * BANK_GAIN * (_speed_mps / CRUISE_MAX_SPEED_MPS), -MAX_BANK_DEG, MAX_BANK_DEG)
	_current_bank_deg = lerpf(_current_bank_deg, target_bank, 1.0 - exp(-delta / BANK_SMOOTH_TAU))
	_set_node_world_pos(_hero_airship, pos)
	_apply_airship_basis(_hero_airship, fwd, _current_bank_deg, 1.0 - exp(-delta / ORIENT_SMOOTH_TAU))


func _update_tower_orbit(delta: float) -> void:
	_speed_mps = lerpf(_speed_mps, ORBIT_SPEED_MPS, 1.0 - exp(-delta / 0.45))
	# Increasing theta in XZ plane (+X right, +Z south) rotates strictly CW when viewed from +Y.
	var omega := _speed_mps / ORBIT_RADIUS
	_orbit_angle_rad = wrapf(_orbit_angle_rad + omega * delta, -PI, PI)
	_apply_orbit_transform(delta)


func _apply_orbit_transform(delta: float) -> void:
	if not is_instance_valid(_hero_airship):
		return
	var pos := Vector3(
		ORBIT_CENTER.x + cos(_orbit_angle_rad) * ORBIT_RADIUS,
		ORBIT_CENTER.y,
		ORBIT_CENTER.z + sin(_orbit_angle_rad) * ORBIT_RADIUS
	)
	var fwd := Vector3(-sin(_orbit_angle_rad), 0.0, cos(_orbit_angle_rad)).normalized()
	# CW turn bends right -> bank right into the turn (clamped to ±6 deg).
	var orbit_curvature := 1.0 / ORBIT_RADIUS
	var target_bank := clampf(orbit_curvature * BANK_GAIN * (_speed_mps / CRUISE_MAX_SPEED_MPS), -MAX_BANK_DEG, MAX_BANK_DEG)
	_current_bank_deg = lerpf(_current_bank_deg, target_bank, 1.0 - exp(-delta / BANK_SMOOTH_TAU))
	_set_node_world_pos(_hero_airship, pos)
	_apply_airship_basis(_hero_airship, fwd, _current_bank_deg, 1.0 - exp(-delta / ORIENT_SMOOTH_TAU))


func _apply_airship_basis(ship: Node3D, forward_dir: Vector3, bank_deg: float, blend: float) -> void:
	var horiz := Vector3(forward_dir.x, 0.0, forward_dir.z)
	if horiz.length_squared() < 1e-6:
		horiz = Vector3(0.0, 0.0, -1.0)
	var horiz_len := horiz.length()
	var pitch_rad := clampf(atan2(forward_dir.y, horiz_len), deg_to_rad(-MAX_PITCH_DEG), deg_to_rad(MAX_PITCH_DEG))

	var clamped_fwd := (horiz.normalized() * cos(pitch_rad) + Vector3.UP * sin(pitch_rad)).normalized()
	# WingedAirship.glb nose points along local -Z.
	var target_basis := Basis.looking_at(clamped_fwd, Vector3.UP)
	target_basis = target_basis.rotated(clamped_fwd, deg_to_rad(bank_deg))
	var cur_basis := ship.global_transform.basis if ship.is_inside_tree() else ship.transform.basis
	var current_scale := cur_basis.get_scale()
	var cur_quat := cur_basis.orthonormalized().get_rotation_quaternion()
	var dst_quat := target_basis.orthonormalized().get_rotation_quaternion()
	var blended := cur_quat.slerp(dst_quat, clampf(blend, 0.0, 1.0))
	var blended_fwd := -(Basis(blended).z).normalized()
	_current_pitch_deg = rad_to_deg(asin(clampf(blended_fwd.y, -1.0, 1.0)))
	var new_basis := Basis(blended).scaled(current_scale)
	if ship.is_inside_tree():
		ship.global_transform.basis = new_basis
	else:
		ship.transform.basis = new_basis


func _update_propellers(delta: float) -> void:
	var speed_01 := clampf(_speed_mps / CRUISE_MAX_SPEED_MPS, 0.0, 1.0)
	var target_rad_s := lerpf(PROP_IDLE_RAD_S, PROP_MAX_RAD_S, speed_01)
	_propeller_rad_s = lerpf(_propeller_rad_s, target_rad_s, 1.0 - exp(-delta / 0.35))
	for prop in _hero_propellers:
		if is_instance_valid(prop):
			prop.rotate_z(delta * _propeller_rad_s)


func _update_distant_airship(delta: float) -> void:
	var omega := DISTANT_ORBIT_SPEED_MPS / DISTANT_ORBIT_RADIUS
	_distant_angle_rad = wrapf(_distant_angle_rad + omega * delta, -PI, PI)
	if is_instance_valid(_distant_airship):
		var pos := _compute_distant_position(_distant_angle_rad)
		var fwd := Vector3(-sin(_distant_angle_rad), 0.0, cos(_distant_angle_rad)).normalized()
		_set_node_world_pos(_distant_airship, pos)
		var target_basis := Basis.looking_at(fwd, Vector3.UP).rotated(fwd, deg_to_rad(2.2))
		var cur_basis := _distant_airship.global_transform.basis if _distant_airship.is_inside_tree() else _distant_airship.transform.basis
		var new_basis := target_basis.scaled(cur_basis.get_scale())
		if _distant_airship.is_inside_tree():
			_distant_airship.global_transform.basis = new_basis
		else:
			_distant_airship.transform.basis = new_basis
	for prop in _distant_propellers:
		if is_instance_valid(prop):
			prop.rotate_z(delta * DISTANT_PROP_RAD_S)


func _compute_distant_position(angle_rad: float) -> Vector3:
	return Vector3(
		DISTANT_ORBIT_CENTER.x + cos(angle_rad) * DISTANT_ORBIT_RADIUS,
		DISTANT_ORBIT_CENTER.y,
		DISTANT_ORBIT_CENTER.z + sin(angle_rad) * DISTANT_ORBIT_RADIUS
	)


func _get_node_world_pos(node: Node3D, fallback: Vector3) -> Vector3:
	if not is_instance_valid(node):
		return fallback
	return node.global_position if node.is_inside_tree() else node.position


func _get_node_world_rot_deg(node: Node3D, fallback: Vector3) -> Vector3:
	if not is_instance_valid(node):
		return fallback
	return node.global_rotation_degrees if node.is_inside_tree() else node.rotation_degrees


func _set_node_world_pos(node: Node3D, pos: Vector3) -> void:
	if not is_instance_valid(node):
		return
	if node.is_inside_tree():
		node.global_position = pos
	else:
		node.position = pos


func _sample_spline_position(dist: float) -> Vector3:
	if _curve == null:
		return HERO_SPLINE_POINTS[0]
	return _curve.sample_baked(clampf(dist, 0.0, _spline_length), true)


func _sample_spline_tangent(dist: float) -> Vector3:
	if _curve == null or _spline_length <= 0.01:
		return Vector3(0.866, 0.0, -0.5)
	var d0 := clampf(dist - 0.35, 0.0, _spline_length)
	var d1 := clampf(dist + 0.35, 0.0, _spline_length)
	if d1 - d0 < 1e-4:
		return Vector3(0.866, 0.0, -0.5)
	var delta_v := _curve.sample_baked(d1, true) - _curve.sample_baked(d0, true)
	return delta_v.normalized() if delta_v.length_squared() > 1e-8 else Vector3(0.866, 0.0, -0.5)


func _sample_spline_signed_curvature(dist: float) -> float:
	if _curve == null or _spline_length <= 1.0:
		return 0.0
	var ds := 1.2
	var t_prev := _sample_spline_tangent(clampf(dist - ds, 0.0, _spline_length))
	var t_next := _sample_spline_tangent(clampf(dist + ds, 0.0, _spline_length))
	var p_raw := Vector2(t_prev.x, t_prev.z)
	var n_raw := Vector2(t_next.x, t_next.z)
	if p_raw.length_squared() < 1e-8 or n_raw.length_squared() < 1e-8:
		return 0.0
	var p_flat := p_raw.normalized()
	var n_flat := n_raw.normalized()
	var cross_y := p_flat.x * n_flat.y - p_flat.y * n_flat.x
	var dot_v := clampf(p_flat.dot(n_flat), -1.0, 1.0)
	var d_yaw := atan2(cross_y, dot_v)
	# Negative cross_y in (X, Z) means turning left, positive means turning right (CW).
	return d_yaw / (2.0 * ds)


func _get_active_camera() -> Camera3D:
	if is_instance_valid(_camera_override):
		return _camera_override
	var vp := get_viewport()
	if vp != null:
		return vp.get_camera_3d()
	return null


func _reset_gaze_criteria() -> void:
	_last_gaze_criteria = {
		"pitch_ok": false,
		"angle_ok": false,
		"frustum_ok": false,
		"raycast_ok": false,
		"dwell_ok": false,
		"pitch_deg": 0.0,
		"angle_deg": 180.0,
		"dwell_sec": 0.0,
	}


func _set_debug_hud_visible(visible_flag: bool) -> void:
	show_debug_hud = visible_flag
	if DisplayServer.get_name() == "headless":
		return
	if visible_flag and _hud_layer == null:
		_build_debug_hud()
	if is_instance_valid(_hud_layer):
		_hud_layer.visible = visible_flag


func _build_debug_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "AirshipDebugHUD"
	_hud_layer.layer = 90
	add_child(_hud_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(14.0, 14.0)
	_hud_layer.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 13)
	margin.add_child(_hud_label)


func _update_debug_hud() -> void:
	if not show_debug_hud or not is_instance_valid(_hud_label):
		return
	var t := qa_get_telemetry()
	var g: Dictionary = t["gaze_criteria"]
	var pos: Vector3 = t["hero_position"]
	_hud_label.text = (
		"[F8 Airship Flight]\n"
		+ "State: %s | Speed: %.2f m/s | Monotone: %s\n"
		+ "Spline: %.1f / %.1f m (%.0f%%) | Prop: %.1f rad/s\n"
		+ "Pos: (%.1f, %.1f, %.1f) | Pitch: %.1f° | Bank: %.1f°\n"
		+ "Gaze: P>=14(%.1f:%s) A<=25(%.1f:%s) Frust(%s) LOS(%s) Dwell(%.2fs:%s)"
	) % [
		String(t["state_name"]),
		float(t["speed_mps"]),
		"OK" if bool(t["monotone_forward_ok"]) else "FAIL",
		float(t["spline_distance_m"]),
		float(t["spline_length_m"]),
		float(t["spline_progress_01"]) * 100.0,
		float(t["propeller_rad_s"]),
		pos.x, pos.y, pos.z,
		float(t["pitch_deg"]),
		float(t["bank_deg"]),
		float(g["pitch_deg"]), "Y" if bool(g["pitch_ok"]) else "N",
		float(g["angle_deg"]), "Y" if bool(g["angle_ok"]) else "N",
		"Y" if bool(g["frustum_ok"]) else "N",
		"Y" if bool(g["raycast_ok"]) else "N",
		float(g["dwell_sec"]), "Y" if bool(g["dwell_ok"]) else "N",
	]

func _exit_tree() -> void:
	_resolved_once = false
	_hero_airship = null
	_distant_airship = null
	_camera_override = null
	_hero_propellers.clear()
	_distant_propellers.clear()
	_hero_collider_rids.clear()
	_gaze_exclude.clear()
	_gaze_query = null
	_curve = null
	_hud_layer = null
	_hud_label = null
