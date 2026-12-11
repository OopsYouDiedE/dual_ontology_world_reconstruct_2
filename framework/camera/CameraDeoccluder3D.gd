class_name CameraDeoccluder3D
extends CameraExtension3D
## Cinemachine 3.x CinemachineDeoccluder equivalent for Godot 4.7.
## Prevents camera clipping through walls using a reused SphereShape3D cast_motion probe,
## optional 4 near-plane corner whisker rays, asymmetric fast-in / slow-out damping,
## minimum target distance clamping, and a body_fade_changed signal.

signal body_fade_changed(alpha: float, distance: float)

const STAGE_BODY: int = 0
const STAGE_FINALIZE: int = 3
const DEFAULT_ASPECT: float = 16.0 / 9.0
const DEFAULT_FOV_DEG: float = 60.0
const DEFAULT_NEAR: float = 0.05
const EPSILON: float = 0.0001

## Pipeline stage after which deocclusion runs (0 = BODY, 3 = FINALIZE).
@export var apply_after_stage: int = STAGE_FINALIZE
## Offset from the target anchor position where occlusion probes originate.
@export var target_offset: Vector3 = Vector3.ZERO
## Radius of the reused SphereShape3D used for cast_motion collision checks.
@export_range(0.05, 2.0, 0.01) var probe_radius: float = 0.25:
	set(value):
		probe_radius = maxf(value, 0.01)
		if _sphere_shape != null:
			_sphere_shape.radius = probe_radius
## Physics collision mask used for sphere cast and whisker rays.
@export_flags_3d_physics var collision_mask: int = 1
## Whether occlusion probes should also detect Physics Area3D nodes.
@export var collide_with_areas: bool = false
## Automatically exclude the target CollisionObject3D (if any) from occlusion casts.
@export var exclude_target: bool = true

@export_group("Whisker Rays")
## Enables 4 additional rays cast to the corners of the camera near plane.
@export var enable_whiskers: bool = true
## Extra outward safety margin (meters) added to near-plane corner offsets.
@export_range(0.0, 0.5, 0.01) var whisker_margin: float = 0.05

@export_group("Asymmetric Damping")
## Fast pull-in damping time (seconds) when an obstacle occludes the camera.
@export_range(0.0, 2.0, 0.005) var damping_when_occluded: float = 0.02
## Slow recovery damping time (seconds) when the obstruction clears.
@export_range(0.0, 3.0, 0.01) var damping_when_clearing: float = 0.35
## Hold/smoothing window (seconds) before beginning slow recovery after occlusion clears.
@export_range(0.0, 1.0, 0.01) var smoothing_time: float = 0.1
## Minimum allowed distance (meters) from the target anchor to the camera.
@export_range(0.05, 5.0, 0.05) var min_distance_from_target: float = 0.5

@export_group("Body Fade Signal")
## Distance at or above which body_fade_changed emits alpha = 1.0 (fully visible).
@export_range(0.1, 10.0, 0.05) var fade_start_distance: float = 1.5
## Distance at or below which body_fade_changed emits alpha = 0.0 (fully faded).
@export_range(0.0, 5.0, 0.05) var fade_end_distance: float = 0.6

var _sphere_shape: SphereShape3D = null
var _shape_query: PhysicsShapeQueryParameters3D = null
var _ray_query: PhysicsRayQueryParameters3D = null
var _ray_result: PhysicsIntersectRayResult3D = null

var _has_current_dist: bool = false
var _current_dist: float = 0.0
var _clear_hold_timer: float = 0.0
var _has_emitted_fade: bool = false
var _last_fade_alpha: float = 1.0
var _last_fade_dist: float = -1.0

var _cached_safe_fraction: float = 1.0
var _probe_pending: bool = false
var _probe_vcam: VirtualCamera3D = null
var _probe_anchor_pos: Vector3 = Vector3.ZERO
var _probe_desired_cam_pos: Vector3 = Vector3.ZERO
var _probe_exclude_rids: Array[RID] = []
var _probe_fov_deg: float = DEFAULT_FOV_DEG
var _probe_near_dist: float = DEFAULT_NEAR
var _probe_cam_orient: Quaternion = Quaternion.IDENTITY


func _physics_process(_delta: float) -> void:
	if not enabled or not _probe_pending:
		return
	if _probe_vcam == null or not is_instance_valid(_probe_vcam):
		_probe_pending = false
		return
	var space_state: PhysicsDirectSpaceState3D = _get_space_state(_probe_vcam)
	if space_state == null:
		return
	_cached_safe_fraction = _evaluate_safe_fraction(
		space_state,
		_probe_vcam,
		_probe_anchor_pos,
		_probe_desired_cam_pos,
		_probe_exclude_rids,
		_probe_fov_deg,
		_probe_near_dist,
		_probe_cam_orient
	)


func pre_pipeline_mutate(_vcam: VirtualCamera3D, _state: CameraState3D, _delta: float) -> void:
	pass


func post_pipeline_stage(vcam: VirtualCamera3D, stage: int, state: CameraState3D, delta: float) -> void:
	if not enabled or stage != apply_after_stage:
		return
	var cam_state: CameraState3D = state
	if cam_state == null:
		return

	var anchor_info: Dictionary = _resolve_anchor(vcam, cam_state)
	if not bool(anchor_info.get("valid", false)):
		return

	var anchor_pos: Vector3 = anchor_info.get("position", Vector3.ZERO) as Vector3
	var target_node: Node3D = anchor_info.get("node", null) as Node3D

	var desired_cam_pos: Vector3 = cam_state.raw_position + cam_state.position_correction
	var to_cam: Vector3 = desired_cam_pos - anchor_pos
	var full_dist: float = to_cam.length()
	if full_dist < EPSILON:
		return

	var dir: Vector3 = to_cam / full_dist

	var exclude_rids: Array[RID] = []
	if exclude_target and target_node != null and target_node is CollisionObject3D:
		exclude_rids.append((target_node as CollisionObject3D).get_rid())

	var fov_deg: float = _get_lens_float(cam_state, "fov", DEFAULT_FOV_DEG)
	var near_dist: float = maxf(_get_lens_float(cam_state, "near", DEFAULT_NEAR), 0.01)
	var cam_orient: Quaternion = (cam_state.raw_orientation * cam_state.orientation_correction).normalized()

	_probe_vcam = vcam
	_probe_anchor_pos = anchor_pos
	_probe_desired_cam_pos = desired_cam_pos
	_probe_exclude_rids = exclude_rids
	_probe_fov_deg = fov_deg
	_probe_near_dist = near_dist
	_probe_cam_orient = cam_orient
	_probe_pending = true

	var safe_fraction: float = _cached_safe_fraction
	if Engine.is_in_physics_frame():
		var space_state: PhysicsDirectSpaceState3D = _get_space_state(vcam)
		if space_state != null:
			safe_fraction = _evaluate_safe_fraction(
				space_state,
				vcam,
				anchor_pos,
				desired_cam_pos,
				exclude_rids,
				fov_deg,
				near_dist,
				cam_orient
			)
			_cached_safe_fraction = safe_fraction

	var min_dist: float = minf(min_distance_from_target, full_dist)
	var unobstructed_dist: float = clampf(safe_fraction * full_dist, min_dist, full_dist)
	var is_occluded: bool = safe_fraction < 0.999

	if not _has_current_dist or delta <= 0.0:
		_current_dist = unobstructed_dist
		_has_current_dist = true
		_clear_hold_timer = smoothing_time if is_occluded else 0.0
	else:
		if is_occluded:
			_clear_hold_timer = smoothing_time
		var target_dist: float = unobstructed_dist
		if target_dist > _current_dist and _clear_hold_timer > 0.0:
			_clear_hold_timer = maxf(0.0, _clear_hold_timer - delta)
			target_dist = _current_dist

		var damp_time: float = damping_when_occluded if target_dist < _current_dist else damping_when_clearing
		_current_dist = CameraDamper3D.damp_float(_current_dist, target_dist, damp_time, delta)
		_current_dist = clampf(_current_dist, min_dist, full_dist)

	var resolved_pos: Vector3 = anchor_pos + dir * _current_dist
	cam_state.position_correction += (resolved_pos - desired_cam_pos)

	_update_body_fade(_current_dist)


func reset_camera_state() -> void:
	_has_current_dist = false
	_current_dist = 0.0
	_clear_hold_timer = 0.0
	_has_emitted_fade = false
	_last_fade_alpha = 1.0
	_last_fade_dist = -1.0
	_cached_safe_fraction = 1.0
	_probe_pending = false
	_probe_vcam = null


func _evaluate_safe_fraction(
	space_state: PhysicsDirectSpaceState3D,
	vcam: Node,
	anchor_pos: Vector3,
	desired_cam_pos: Vector3,
	exclude_rids: Array[RID],
	fov_deg: float,
	near_dist: float,
	cam_orient: Quaternion
) -> float:
	var to_cam: Vector3 = desired_cam_pos - anchor_pos
	if to_cam.length_squared() < EPSILON * EPSILON:
		return 1.0
	_ensure_queries()
	_shape_query.collision_mask = collision_mask
	_shape_query.collide_with_areas = collide_with_areas
	_shape_query.collide_with_bodies = true
	_shape_query.exclude = exclude_rids
	_shape_query.transform = Transform3D(Basis.IDENTITY, anchor_pos)
	_shape_query.motion = to_cam

	var cast_result: PackedFloat32Array = space_state.cast_motion(_shape_query)
	var safe_fraction: float = 1.0
	if cast_result.size() >= 2:
		safe_fraction = clampf(cast_result[0], 0.0, 1.0)

	if enable_whiskers:
		var whisker_fraction: float = _cast_whiskers(
			space_state,
			vcam,
			fov_deg,
			near_dist,
			cam_orient,
			anchor_pos,
			desired_cam_pos,
			exclude_rids
		)
		safe_fraction = minf(safe_fraction, whisker_fraction)
	return safe_fraction


func _cast_whiskers(
	space_state: PhysicsDirectSpaceState3D,
	vcam: Node,
	fov_deg: float,
	near_dist: float,
	cam_orient: Quaternion,
	anchor_pos: Vector3,
	desired_cam_pos: Vector3,
	exclude_rids: Array[RID]
) -> float:
	var aspect: float = _get_aspect(vcam)

	var half_h: float = tan(deg_to_rad(clampf(fov_deg, 1.0, 179.0)) * 0.5) * near_dist + whisker_margin
	var half_w: float = half_h * maxf(aspect, 0.01) + whisker_margin

	var cam_right: Vector3 = cam_orient * Vector3.RIGHT
	var cam_up: Vector3 = cam_orient * Vector3.UP
	var cam_fwd: Vector3 = cam_orient * Vector3.FORWARD
	var near_center: Vector3 = desired_cam_pos + cam_fwd * near_dist

	_ray_query.collision_mask = collision_mask
	_ray_query.collide_with_areas = collide_with_areas
	_ray_query.collide_with_bodies = true
	_ray_query.exclude = exclude_rids
	_ray_query.from = anchor_pos

	var min_fraction: float = 1.0
	var corners: Array[Vector2] = [
		Vector2(-1.0, -1.0),
		Vector2(1.0, -1.0),
		Vector2(-1.0, 1.0),
		Vector2(1.0, 1.0),
	]
	for corner: Vector2 in corners:
		var corner_pos: Vector3 = near_center + cam_right * (corner.x * half_w) + cam_up * (corner.y * half_h)
		var ray_len: float = anchor_pos.distance_to(corner_pos)
		if ray_len < EPSILON:
			continue
		_ray_query.to = corner_pos
		if space_state.intersect_ray_into(_ray_query, _ray_result):
			var hit_pos: Vector3 = _ray_result.position
			var frac: float = clampf(anchor_pos.distance_to(hit_pos) / ray_len, 0.0, 1.0)
			min_fraction = minf(min_fraction, frac)

	return min_fraction


func _update_body_fade(distance: float) -> void:
	var fade_span: float = maxf(fade_start_distance - fade_end_distance, EPSILON)
	var alpha: float = clampf((distance - fade_end_distance) / fade_span, 0.0, 1.0)
	if not _has_emitted_fade or absf(alpha - _last_fade_alpha) > 0.001 or absf(distance - _last_fade_dist) > 0.01:
		_has_emitted_fade = true
		_last_fade_alpha = alpha
		_last_fade_dist = distance
		body_fade_changed.emit(alpha, distance)


func _ensure_queries() -> void:
	if _sphere_shape == null:
		_sphere_shape = SphereShape3D.new()
		_sphere_shape.radius = probe_radius
	if _shape_query == null:
		_shape_query = PhysicsShapeQueryParameters3D.new()
		_shape_query.shape = _sphere_shape
	if _ray_query == null:
		_ray_query = PhysicsRayQueryParameters3D.new()
	if _ray_result == null:
		_ray_result = PhysicsIntersectRayResult3D.new()


func _get_space_state(vcam: Node) -> PhysicsDirectSpaceState3D:
	if vcam == null or not vcam.is_inside_tree():
		return null
	if vcam is Node3D:
		var world: World3D = (vcam as Node3D).get_world_3d()
		if world != null:
			return world.direct_space_state
	var vp: Viewport = vcam.get_viewport()
	if vp != null:
		var vp_world: World3D = vp.find_world_3d()
		if vp_world != null:
			return vp_world.direct_space_state
	return null


func _resolve_anchor(vcam: Node, cam_state: CameraState3D) -> Dictionary:
	if vcam != null:
		for prop_name: String in ["look_at_target", "follow_target", "look_at", "follow"]:
			var candidate: Variant = vcam.get(prop_name)
			if candidate is Node3D and is_instance_valid(candidate):
				var node3d: Node3D = candidate as Node3D
				var base_pos: Vector3 = node3d.global_position if node3d.is_inside_tree() else node3d.position
				return {"valid": true, "position": base_pos + target_offset, "node": node3d}

	if cam_state.has_look_at:
		return {"valid": true, "position": cam_state.reference_look_at + target_offset, "node": null}

	return {"valid": false, "position": Vector3.ZERO, "node": null}


func _get_lens_float(cam_state: CameraState3D, key: String, fallback: float) -> float:
	if cam_state.lens != null:
		var val: Variant = cam_state.lens.get(key)
		if val is float or val is int:
			return float(val)
	return fallback


func _get_aspect(vcam: Node) -> float:
	if vcam != null and vcam.is_inside_tree():
		var vp: Viewport = vcam.get_viewport()
		if vp != null:
			var sz: Vector2 = vp.get_visible_rect().size
			if sz.y > 0.0:
				return sz.x / sz.y
	return DEFAULT_ASPECT
