@tool
class_name BrassMirrorProp
extends RigidBody3D

const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
## 1900s adjustable brass mirror prop with real optical beam reflection,
## dual-source concurrent reflection pool, volumetric truncated beam cones,
## smooth interactive mirror rotation, cross-prop emergence, tactile feedback,
## and zero-allocation raycast scanning.
## Two physical presets:
##   - "table_40": 0.40m wide tabletop/hand-carried brass mirror; two-handed carryable,
##     placeable on GridTable (4x2 footprint, 45° in-place angle tuning without detaching).
##   - "standing_tall": 1.65m tall wheeled brass dressing mirror; joins &"pushable" group,
##     rolling brass casters, interactive +45° smooth-animated or continuous angle tuning.

signal mirror_rotated(yaw_deg: float, pitch_deg: float)
signal reflection_state_changed(is_reflecting: bool, bounce_depth: int, intensity: float)
signal lit_targets_changed(lit_nodes: Array)

const ACADEMY_INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")

## Aligned with Lantern.gd and DeskLamp.gd lighting tag protocol
const PROP_KIND: StringName = &"brass_mirror"
const LIGHTABLE_GROUP: StringName = &"lightable"
const LIT_GROUP: StringName = &"lit_objects"
const PUSHABLE_GROUP: StringName = &"pushable"
const META_LIT: StringName = &"lit_by_lamp"
const META_INTENSITY: StringName = &"lit_intensity"
const META_SOURCE: StringName = &"lit_source"
const META_LIGHT_SAMPLE_OFFSET: StringName = &"light_sample_offset"

const DEFAULT_COLLISION_LAYER: int = 4
const DEFAULT_COLLISION_MASK: int = 5
const FRONT_FACE_DOT_THRESHOLD: float = 0.05
const MIN_INTENSITY_THRESHOLD: float = 0.04
const MAX_BEAM_SLOTS: int = 2
const HARD_BOUNCE_LIMIT := 8
const MirrorPass := preload("res://framework/rendering/PlanarMirrorPass.gd")
const CASTER_WHEEL_RADIUS: float = 0.028
const MOVE_RESCAN_DIST_SQ: float = 0.0004 # (0.02m)^2
const MOVE_RESCAN_ANGLE_RAD: float = 0.00872665 # deg_to_rad(0.5)
const PITCH_DETENTS_DEG: Array[float] = [0.0, 10.0, -10.0]

const PRESETS: Dictionary = {
	"table_40": {
		"width": 0.40,
		"height": 0.44,
		"depth": 0.18,
		"glass_width": 0.32,
		"glass_height": 0.30,
		"mirror_center_y": 0.24,
		"mass": 4.5,
		"linear_damp": 1.2,
		"angular_damp": 3.0,
		"friction": 0.72,
		"bounce": 0.04,
		"carryable": true,
		"pushable": false,
		"allow_table_place": true,
		"table_footprint": Vector2i(4, 2),
		"grid_size": Vector2i(4, 2),
		"anchor_y": 0.50,
	},
	"standing_tall": {
		"width": 0.62,
		"height": 1.65,
		"depth": 0.44,
		"glass_width": 0.48,
		"glass_height": 1.12,
		"mirror_center_y": 0.94,
		"mass": 26.0,
		"linear_damp": 1.8,
		"angular_damp": 5.0,
		"friction": 0.58,
		"bounce": 0.02,
		"carryable": false,
		"pushable": true,
		"allow_table_place": false,
		"table_footprint": Vector2i.ZERO,
		"grid_size": Vector2i(4, 4),
		"anchor_y": 1.25,
	},
}

@export_enum("table_40", "standing_tall") var size_preset: String = "table_40":
	set(value):
		var normalized: String = value if PRESETS.has(value) else "table_40"
		if size_preset == normalized and _built:
			return
		size_preset = normalized
		if is_node_ready():
			_rebuild_mirror()

@export_range(-180.0, 180.0, 1.0) var mirror_yaw_deg: float = 0.0:
	set(value):
		if is_nan(value) or is_inf(value):
			return
		var wrapped: float = wrapf(value, -180.0, 180.0)
		if is_equal_approx(mirror_yaw_deg, wrapped) and _built and not _yaw_anim_active:
			return
		mirror_yaw_deg = wrapped
		_visual_yaw_deg = wrapped
		_yaw_anim_active = false
		_apply_mirror_orientation()
		if not Engine.is_editor_hint() and is_inside_tree():
			mirror_rotated.emit(mirror_yaw_deg, mirror_pitch_deg)
			_rescan_on_orientation_change()

@export_range(-25.0, 25.0, 1.0) var mirror_pitch_deg: float = 0.0:
	set(value):
		if is_nan(value) or is_inf(value):
			return
		var clamped: float = clampf(value, -25.0, 25.0)
		if is_equal_approx(mirror_pitch_deg, clamped) and _built:
			return
		mirror_pitch_deg = clamped
		_apply_mirror_orientation()
		if not Engine.is_editor_hint() and is_inside_tree():
			mirror_rotated.emit(mirror_yaw_deg, mirror_pitch_deg)
			_rescan_on_orientation_change()

@export_range(5.0, 90.0, 5.0) var rotate_step_deg: float = 45.0
@export_range(0.0, 0.5, 0.02) var rotate_anim_duration: float = 0.18

@export_group("Reflection Optics")
@export_range(1, 8, 1) var max_bounce_depth: int = 4
@export_range(1, 2, 1) var max_concurrent_beams: int = 2:
	set(value):
		max_concurrent_beams = clampi(value, 1, MAX_BEAM_SLOTS)
		if not Engine.is_editor_hint() and is_inside_tree():
			request_rescan()

@export_range(0.5, 16.0, 0.1) var reflection_range: float = 7.5:
	set(value):
		reflection_range = maxf(value, 0.5)
		_apply_reflection_visuals()
		if not Engine.is_editor_hint() and is_inside_tree():
			request_rescan()

@export_range(8.0, 60.0, 1.0) var reflection_angle_deg: float = 24.0:
	set(value):
		reflection_angle_deg = clampf(value, 6.0, 75.0)
		_apply_reflection_visuals()
		if not Engine.is_editor_hint() and is_inside_tree():
			request_rescan()

@export_range(0.1, 1.0, 0.02) var reflectance: float = 0.88
@export_range(0.5, 12.0, 0.1) var reflection_energy: float = 4.5
@export var default_reflection_color: Color = Color(1.0, 0.88, 0.66, 1.0)
@export var allow_reflect_while_carried: bool = false

@export_group("Volumetric Beam Cone")
@export var show_beam_cone: bool = true:
	set(value):
		show_beam_cone = value
		_apply_reflection_visuals()

@export_range(0.04, 0.75, 0.02) var beam_cone_alpha: float = 0.24:
	set(value):
		beam_cone_alpha = clampf(value, 0.02, 0.85)
		_apply_reflection_visuals()

@export_group("Detection")
@export var target_group: StringName = LIGHTABLE_GROUP
@export var occlusion_mask: int = 1
@export_range(0.016, 0.5, 0.005, "suffix:s") var scan_interval: float = 0.065

@export_group("Interaction")
@export var title_key: String = "[ID:prop_brass_mirror_title]":
	set(value):
		title_key = value
		if is_node_ready():
			_sync_interactable()

@export var verb_key: String = "[ID:prop_brass_mirror_rotate]":
	set(value):
		verb_key = value
		if is_node_ready():
			_sync_interactable()

@export var carry_verb_key: String = "[ID:prop_brass_mirror_carry]":
	set(value):
		carry_verb_key = value
		if is_node_ready():
			_sync_interactable()

var _built: bool = false
var _rebuild_lock: bool = false
var _carried: bool = false
var _table_placed: bool = false
var _visual_root: Node3D = null
var _mirror_pivot: Node3D = null
var _glass_mesh: MeshInstance3D = null
var _mirror_mat: StandardMaterial3D = null
var _highlight_mat: StandardMaterial3D = null
var _collision_shape: CollisionShape3D = null
var _interactable: Node = null
var _own_rids: Array[RID] = []
var _cached_node_path: NodePath = NodePath()

## Dual-beam pool (index 0 = primary shadow-casting beam, index 1 = lightweight secondary beam)
var _reflect_spots: Array[SpotLight3D] = []
var _beam_cone_pivots: Array[Node3D] = []
var _beam_cone_meshes: Array[MeshInstance3D] = []
var _beam_cone_mats: Array[StandardMaterial3D] = []
var _caster_wheels: Array[MeshInstance3D] = []

## Smooth mirror frame rotation animation state
var _visual_yaw_deg: float = 0.0
var _yaw_anim_active: bool = false
var _yaw_anim_start_deg: float = 0.0
var _yaw_anim_delta_deg: float = 0.0
var _yaw_anim_elapsed: float = 0.0
var _pitch_detent_index: int = 0

## Tactile micro-pulse, specular shimmer & impact rattle (Round 7)
var _detent_pulse: float = 0.0
var _beam_lock_pulse: float = 0.0
var _shimmer_phase: float = 0.0
var _rattle_pitch_offset: float = 0.0
var _rattle_pitch_vel: float = 0.0
var _last_travel_speed: float = 0.0
var _last_audio_cue: StringName = &""
var _last_haptic_impulse: float = 0.0

## Pre-allocated zero-alloc telemetry dictionary (Round 7)
var _telemetry: Dictionary = {
	"kind": PROP_KIND,
	"active": false,
	"intensity": 0.0,
	"speed": 0.0,
	"audio": &"",
	"haptic_impulse": 0.0,
}

## Motion & wheel-spin tracking
var _last_scan_pos: Vector3 = Vector3.ZERO
var _last_scan_quat: Quaternion = Quaternion.IDENTITY
var _prev_wheel_pos: Vector3 = Vector3.ZERO
var _wheel_spin_rad: float = 0.0
var _motion_initialized: bool = false

## Reusable zero-allocation raycast objects (Round 5)
var _ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _scratch_exclude_rids: Array[RID] = []

## Maps source_instance_id (int) -> Dictionary of incoming light info
var _incoming_sources: Dictionary = {}
## Maps lit target Node3D -> Dictionary { "intensity": float, "beam_dir": Vector3 }
var _lit_targets: Dictionary = {}
## Active reflected beams (0..max_concurrent_beams)
var _active_beams: Array[Dictionary] = []

var _is_reflecting: bool = false
var _active_bounce_depth: int = 0
var _active_intensity: float = 0.0
var _active_reflected_dir: Vector3 = Vector3.ZERO
var _active_reflected_color: Color = Color(1.0, 0.88, 0.66, 1.0)
var _active_chain: PackedInt64Array = PackedInt64Array()
var _is_propagating: bool = false
var _scan_accum: float = 0.0
var _pending_rescans: int = 0
var _scan_count: int = 0


## Trace the finite glass aperture in physics space. The renderer uses the weighted
## bundle centre and angular spread. T shows individual rays to their first hit.
var trace_visible := false
var _trace_mesh: MeshInstance3D
var _samples := {}

func sample_incident_light(source: Node3D, origin: Vector3, reach: float, excludes: Array[RID], axis := Vector3.ZERO, cutoff := -1.0) -> float:
	var center := get_mirror_surface_origin()
	var id := source.get_instance_id()
	_samples.erase(id)
	if not visible or not is_instance_valid(_mirror_pivot) or origin.distance_to(center) > reach + 0.65:
		return 0.0
	var normal := get_mirror_normal()
	if normal.dot(origin - center) <= 0.001:
		return 0.0
	var cfg := get_preset_config()
	var plane := _mirror_pivot.global_basis.orthonormalized()
	var query := PhysicsRayQueryParameters3D.create(origin, center, occlusion_mask | DEFAULT_COLLISION_LAYER)
	var ignore := excludes.duplicate()
	ignore.append_array(_own_rids)
	query.exclude = ignore
	var space := get_world_3d().direct_space_state
	var points := PackedVector3Array()
	var sum := Vector3.ZERO
	var energy := 0.0
	for row in range(-2, 3):
		for col in range(-1, 2):
			var p := center + plane.x * (col * float(cfg.glass_width) / 3.0) + plane.y * (row * float(cfg.glass_height) / 5.0)
			var distance := origin.distance_to(p)
			if distance > reach or distance < 0.02:
				continue
			var dir := origin.direction_to(p)
			var incidence := -normal.dot(dir)
			if incidence < FRONT_FACE_DOT_THRESHOLD:
				continue
			var strength := 1.0 - 0.85 * distance / reach
			if cutoff > -1.0:
				var cos_angle := axis.dot(dir)
				if cos_angle < cutoff:
					continue
				strength *= clampf((cos_angle - cutoff) / maxf(0.01, 1.0 - cutoff), 0.1, 1.0)
			query.to = p
			if space.intersect_ray_into(query, _ray_result):
				continue
			points.append(p)
			strength *= incidence
			energy += strength
			sum += p * strength
	if points.is_empty():
		return 0.0
	var centroid := sum / energy
	var mean_dir := origin.direction_to(centroid)
	var spread := 0.0
	for point in points:
		spread = maxf(spread, mean_dir.angle_to(origin.direction_to(point)))
	_samples[id] = {"points": points, "center": centroid, "angle": clampf(rad_to_deg(spread) + 2.0, 3.0, reflection_angle_deg)}
	return energy / 15.0


func toggle_trace() -> void:
	trace_visible = not trace_visible
	if trace_visible and not is_instance_valid(_trace_mesh):
		_trace_mesh = MeshInstance3D.new()
		_trace_mesh.name = "OpticalPaths"
		_trace_mesh.mesh = ImmediateMesh.new()
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.vertex_color_use_as_albedo = true
		_trace_mesh.material_override = paint
		_trace_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_trace_mesh)
	_trace_mesh.visible = trace_visible
	request_rescan()


func _draw_trace() -> void:
	if not trace_visible:
		return
	var mesh := _trace_mesh.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if _active_beams.is_empty():
		return
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for beam in _active_beams:
		var source: Node = beam.source
		var sample: Dictionary = _samples.get(source.get_instance_id(), {})
		var start: Vector3 = _resolve_source_origin(source)
		for point: Vector3 in sample.get("points", [get_mirror_surface_origin()]):
			var dir := compute_reflection_dir(start.direction_to(point), get_mirror_normal())
			var stop := point + dir * _measure_beam_length(point, dir)
			mesh.surface_set_color(Color("ffb247"))
			mesh.surface_add_vertex(to_local(start))
			mesh.surface_add_vertex(to_local(point))
			mesh.surface_set_color(Color("18e7ff"))
			mesh.surface_add_vertex(to_local(point))
			mesh.surface_add_vertex(to_local(stop))
	mesh.surface_end()


func _ready() -> void:
	add_to_group(&"optical_mirrors")
	if not is_in_group(LIGHTABLE_GROUP):
		add_to_group(LIGHTABLE_GROUP)
	set_meta(&"whitebox_preserve", true)
	can_sleep = true
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	_visual_yaw_deg = mirror_yaw_deg
	if is_inside_tree():
		_cached_node_path = get_path()
	if not _carried:
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK
	_rebuild_mirror()
	_sync_motion_snapshot()
	if not Engine.is_editor_hint():
		set_physics_process(true)
		call_deferred(&"force_rescan")


func _enter_tree() -> void:
	_cached_node_path = get_path()


func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		_extinguish_immediately(true)


# ── Pure Optical Math ──

## Computes the unit reflection direction R = I - 2 * (I · N) * N.
## `incident_dir` travels FROM light source TO mirror surface.
## Equivalent to `incident_dir.bounce(n)` / `(-incident_dir).reflect(n)` in Godot 4.
## Returns Vector3.ZERO when the ray strikes the back face or grazes parallel.
static func compute_reflection_dir(incident_dir: Vector3, surface_normal: Vector3) -> Vector3:
	if not incident_dir.is_finite() or not surface_normal.is_finite():
		return Vector3.ZERO
	if incident_dir.length_squared() < 1e-8 or surface_normal.length_squared() < 1e-8:
		return Vector3.ZERO
	var inc: Vector3 = incident_dir.normalized()
	var n: Vector3 = surface_normal.normalized()
	if inc.dot(n) >= -FRONT_FACE_DOT_THRESHOLD:
		return Vector3.ZERO
	var refl: Vector3 = inc - 2.0 * inc.dot(n) * n
	if not refl.is_finite() or refl.length_squared() < 1e-8:
		return Vector3.ZERO
	return refl.normalized()


# ── Unified Prop Protocol & GridTable Synergy (Round 6) ──

func get_prop_kind() -> StringName:
	return PROP_KIND


func get_preset_config() -> Dictionary:
	return PRESETS.get(size_preset, PRESETS["table_40"]) as Dictionary


func is_carryable() -> bool:
	return bool(get_preset_config().get("carryable", false))


func is_table_placeable() -> bool:
	return bool(get_preset_config().get("allow_table_place", false))


func is_table_placed() -> bool:
	return _table_placed


func can_rotate_on_table() -> bool:
	return is_table_placeable() and not _carried


func get_table_footprint_cells() -> Vector2i:
	return get_preset_config().get("table_footprint", Vector2i.ZERO) as Vector2i


func set_table_placed_state(placed: bool) -> void:
	if _table_placed == placed:
		return
	_table_placed = placed
	if placed:
		_carried = false
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK
		_sync_motion_snapshot()
	elif not _carried:
		freeze = false
		sleeping = false
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK
		_sync_motion_snapshot()
	_sync_interactable()
	if not Engine.is_editor_hint() and is_inside_tree():
		request_rescan()


## Cross-prop emergence: thrown prop impacts nudge the mirror frame by one 45° detent
## (or rattle/tilt the standing frame) without breaking active beam or table-placed state.
## Hardened against NAN/INF/extreme velocities, non-finite impact points, and <= 0 mass (Round 9).
func on_thrown_prop_impact(
	_thrower: Node,
	_thrown_body: Node3D,
	impact_velocity: Vector3,
	impact_point: Vector3,
	impact_mass: float
) -> void:
	if _carried:
		return
	if not impact_velocity.is_finite() or not impact_point.is_finite():
		return
	if is_nan(impact_mass) or is_inf(impact_mass) or impact_mass <= 0.0:
		return
	var speed_sq: float = impact_velocity.length_squared()
	if is_nan(speed_sq) or is_inf(speed_sq) or speed_sq < 0.25:
		return
	var speed: float = minf(sqrt(speed_sq), 60.0)
	var clamped_mass: float = clampf(impact_mass, 0.05, 200.0)
	var momentum: float = minf(speed * clamped_mass, 250.0)
	var vel_dir: Vector3 = impact_velocity / sqrt(speed_sq)
	var r_vec: Vector3 = impact_point - get_mirror_surface_origin()
	if r_vec.length_squared() > 100.0:
		r_vec = r_vec.normalized() * 10.0
	var torque_y: float = r_vec.z * vel_dir.x - r_vec.x * vel_dir.z
	var step_sign: int = 1 if torque_y >= 0.0 else -1

	if momentum >= 1.2:
		rotate_mirror_step(step_sign, true)
		_trigger_detent_pulse(clampf(momentum * 0.22, 0.40, 1.0), &"brass_impact_detent", clampf(momentum * 0.18, 0.35, 0.70))
	if size_preset == "standing_tall" or momentum < 1.2:
		var rattle_sign: float = -1.0 if vel_dir.dot(get_mirror_normal()) < 0.0 else 1.0
		_rattle_pitch_vel = clampf(_rattle_pitch_vel + rattle_sign * clampf(momentum * 18.0, 14.0, 65.0), -80.0, 80.0)
		if momentum < 1.2:
			_trigger_detent_pulse(clampf(momentum * 0.35, 0.25, 0.65), &"brass_frame_rattle", clampf(momentum * 0.25, 0.20, 0.45))
	if not Engine.is_editor_hint() and is_inside_tree():
		request_rescan()


## Connects any duck-typed external emitter (e.g. belt-mounted or table-placed Lantern)
## implementing `is_light_emitting()` and `get_light_world_origin()` into the mirror chain.
## Hardened against null, freed, queued-for-deletion, or out-of-tree sources (Round 9).
func accept_external_light_source(source: Variant) -> bool:
	if source == null or not is_instance_valid(source) or not (source is Node3D):
		return false
	var src_node: Node3D = source as Node3D
	if src_node == self:
		return false
	var src_id: int = src_node.get_instance_id()
	if src_node.is_queued_for_deletion() or not src_node.is_inside_tree():
		if _incoming_sources.has(src_id):
			_samples.erase(src_id)
			_incoming_sources.erase(src_id)
			_trigger_reflection_update()
		return false

	var emitting: bool = true
	if src_node.has_method(&"is_light_emitting"):
		emitting = bool(src_node.call(&"is_light_emitting"))
	elif src_node.get("is_on") is bool:
		emitting = bool(src_node.get("is_on"))
	else:
		emitting = src_node.visible

	if not emitting:
		on_lamp_light_changed(false, 0.0, src_node)
		return false

	var origin: Vector3 = _resolve_source_origin(src_node)
	if not origin.is_finite():
		return false
	var mirror_pos: Vector3 = get_mirror_surface_origin()
	var dist: float = origin.distance_to(mirror_pos)
	var max_range: float = 6.0
	var r_val: Variant = src_node.get("light_radius")
	if r_val is float or r_val is int:
		var rf: float = float(r_val)
		if not is_nan(rf) and not is_inf(rf):
			max_range = maxf(rf, 0.5)
	else:
		var b_val: Variant = src_node.get("beam_range")
		if b_val is float or b_val is int:
			var bf: float = float(b_val)
			if not is_nan(bf) and not is_inf(bf):
				max_range = maxf(bf, 0.5)

	if dist < 0.02 or dist > max_range:
		on_lamp_light_changed(false, 0.0, src_node)
		return false

	var intensity: float = clampf(1.0 - (dist / max_range) * 0.80, 0.08, 1.0)
	on_lamp_light_changed(true, intensity, src_node)
	return _incoming_sources.has(src_id)


func is_pushable_prop() -> bool:
	return bool(get_preset_config().get("pushable", false))


func is_carried() -> bool:
	return _carried


func is_reflecting() -> bool:
	return _is_reflecting


func is_rotating() -> bool:
	return _yaw_anim_active


func get_visual_yaw_deg() -> float:
	return _visual_yaw_deg


func get_wheel_spin_rad() -> float:
	return _wheel_spin_rad


func get_detent_pulse() -> float:
	return _detent_pulse


func get_beam_lock_pulse() -> float:
	return _beam_lock_pulse


func get_rattle_pitch_offset() -> float:
	return _rattle_pitch_offset


func get_scan_count() -> int:
	return _scan_count


func get_own_rids() -> Array[RID]:
	return _own_rids


func has_incoming_source(source: Node) -> bool:
	if source == null:
		return false
	return _incoming_sources.has(source.get_instance_id())


func get_active_beam_count() -> int:
	return _active_beams.size()


func get_active_beams() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for beam in _active_beams:
		out.append(beam.duplicate())
	return out


func get_active_bounce_depth() -> int:
	return _active_bounce_depth


func get_active_reflected_dir() -> Vector3:
	return _active_reflected_dir


func get_active_intensity() -> float:
	return _active_intensity


func get_active_chain() -> PackedInt64Array:
	return _active_chain.duplicate()


func get_reflect_spot(slot: int = 0) -> SpotLight3D:
	if slot >= 0 and slot < _reflect_spots.size():
		return _reflect_spots[slot]
	return null


func get_beam_cone_mesh(slot: int = 0) -> MeshInstance3D:
	if slot >= 0 and slot < _beam_cone_meshes.size():
		return _beam_cone_meshes[slot]
	return null


func get_beam_length(slot: int = 0) -> float:
	if slot >= 0 and slot < _active_beams.size():
		return float(_active_beams[slot].get("beam_length", 0.0))
	return 0.0


## Zero-allocation telemetry snapshot (mutates pre-allocated Dictionary in-place).
func get_interaction_telemetry() -> Dictionary:
	var active_now: bool = _is_reflecting or _yaw_anim_active or _last_travel_speed > 0.05 or _detent_pulse > 0.01
	var audio_cue: StringName = _last_audio_cue
	if audio_cue == &"" and size_preset == "standing_tall" and _last_travel_speed > 0.05:
		audio_cue = &"brass_caster_roll"
	_telemetry["kind"] = PROP_KIND
	_telemetry["active"] = active_now
	_telemetry["intensity"] = snappedf(clampf(_active_intensity + _beam_lock_pulse * 0.25, 0.0, 1.0), 0.01)
	_telemetry["speed"] = snappedf(_last_travel_speed, 0.01)
	_telemetry["audio"] = audio_cue
	_telemetry["haptic_impulse"] = snappedf(_last_haptic_impulse, 0.01)
	return _telemetry


func get_mirror_surface_origin() -> Vector3:
	if is_instance_valid(_mirror_pivot):
		return _mirror_pivot.global_position
	var cy: float = float(get_preset_config().get("mirror_center_y", 0.24))
	return global_position + Vector3(0.0, cy, 0.0)


## Outward unit normal of the reflective front face (local -Z of _mirror_pivot).
func get_mirror_normal() -> Vector3:
	if is_instance_valid(_mirror_pivot):
		return (-_mirror_pivot.global_transform.basis.z).normalized()
	var local_basis := Basis.from_euler(Vector3(deg_to_rad(mirror_pitch_deg + _rattle_pitch_offset), deg_to_rad(_visual_yaw_deg), 0.0))
	return (-(global_transform.basis * local_basis).z).normalized()


func get_push_profile() -> Dictionary:
	if size_preset == "standing_tall":
		return {
			"max_push_speed": 1.35,
			"sprint_speed_mult": 1.10,
			"push_accel": 7.5,
			"push_mass": 26.0,
			"rollable": false,
		}
	return {
		"max_push_speed": 2.20,
		"sprint_speed_mult": 1.12,
		"push_accel": 14.0,
		"push_mass": 4.5,
		"rollable": false,
	}


func get_interactable() -> Node:
	return _interactable


func get_rotate_action_id() -> String:
	return "rotate_brass_mirror::" + str(get_instance_id())


func get_carry_action_id() -> String:
	return "carry_brass_mirror::" + str(get_instance_id())


## Input Ergonomics Map (Round 8): resolves E / R / F without GridTable placement conflicts.
func get_input_bindings() -> Dictionary:
	var e_mode: StringName = &"rotate_yaw"
	if size_preset == "table_40" and not _table_placed:
		e_mode = &"carry"
	return {
		"E": e_mode,
		"R": &"rotate_yaw_45",
		"F": &"tilt_pitch",
		"push_mode": &"physical_contact" if is_pushable_prop() else &"none",
		"rotates_in_place_on_table": can_rotate_on_table(),
	}


## Handles discrete input actions cleanly:
##   - &"rotate_yaw" (R): +45° yaw step in-place (NEVER detaches from GridTable)
##   - &"tilt_pitch" (F): cycles pitch detents in-place (NEVER detaches from GridTable)
##   - &"interact" (E): picks up floor "table_40", rotates table-placed "table_40" or "standing_tall"
func handle_input_action(action: StringName) -> Dictionary:
	if _carried:
		return {"handled": false, "action": &"none", "detached_from_table": false}
	match action:
		&"rotate_yaw", &"rotate_yaw_45":
			rotate_mirror_step(1, true)
			return {"handled": true, "action": &"rotate_yaw", "detached_from_table": false}
		&"tilt_pitch":
			step_mirror_pitch(1)
			return {"handled": true, "action": &"tilt_pitch", "detached_from_table": false}
		&"interact":
			if size_preset == "table_40" and not _table_placed:
				return {"handled": true, "action": &"carry", "detached_from_table": false}
			rotate_mirror_step(1, true)
			return {"handled": true, "action": &"rotate_yaw", "detached_from_table": false}
		_:
			return {"handled": false, "action": &"none", "detached_from_table": false}


func resolve_title() -> String:
	return _resolve_localized_text(title_key)


func resolve_verb() -> String:
	if size_preset == "table_40" and not _table_placed:
		return _resolve_localized_text(carry_verb_key)
	return _resolve_localized_text(verb_key)


func make_inventory_item() -> Dictionary:
	var cfg: Dictionary = get_preset_config()
	var fp: Vector2i = cfg.get("table_footprint", Vector2i(4, 2)) as Vector2i
	var gs: Vector2i = cfg.get("grid_size", Vector2i(4, 2)) as Vector2i
	var item: Dictionary = ITEM_DATA_SCRIPT.make_item(
		"brass_mirror_" + size_preset,
		resolve_title(),
		ITEM_DATA_SCRIPT.SIZE_LARGE,
		gs,
		"",
		0,
		"Adjustable 1900s brass mirror (%s)" % size_preset,
		"",
		Vector2i.ZERO,
		true
	)
	item["category"] = "prop"
	item["grip_mode"] = "two_handed"
	item["requires_both_hands_empty"] = true
	item["grid_size"] = gs
	item["table_footprint"] = fp
	item["allow_table_place"] = bool(cfg.get("allow_table_place", false))
	item["allow_45_deg_rotation"] = true
	item["rotation_step_deg"] = rotate_step_deg
	item["size_preset"] = size_preset
	item["prop_instance_id"] = get_instance_id()
	item["tags"] = PackedStringArray(["mirror", "brass_mirror", "optical", "lightable"])
	return item


func set_carried_state(carried: bool) -> void:
	if _carried == carried:
		return
	_carried = carried
	if carried:
		_table_placed = false
		_yaw_anim_active = false
		_visual_yaw_deg = mirror_yaw_deg
		_rattle_pitch_offset = 0.0
		_rattle_pitch_vel = 0.0
		freeze = true
		collision_layer = 0
		collision_mask = 0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		if not allow_reflect_while_carried and not Engine.is_editor_hint():
			_extinguish_immediately(true)
	else:
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK
		freeze = false
		sleeping = false
		_sync_motion_snapshot()
		if not Engine.is_editor_hint() and is_inside_tree():
			request_rescan()
	_sync_interactable()


# ── Rotation / Interaction API ──

## Rotates mirror by `steps * rotate_step_deg`.
## Smoothly animates the mirror frame over `rotate_anim_duration` (0.16s default) at runtime
## while sweeping the reflected beam in real time; sets `mirror_yaw_deg` to the target angle immediately.
func rotate_mirror_step(steps: int = 1, smooth: bool = true) -> void:
	if steps == 0:
		return
	var step_delta: float = float(steps) * rotate_step_deg
	var next_target: float = wrapf(snappedf(mirror_yaw_deg + step_delta, 0.01), -180.0, 180.0)
	_trigger_detent_pulse(0.85, &"brass_detent_click", 0.32)
	if not smooth or Engine.is_editor_hint() or not is_inside_tree() or rotate_anim_duration <= 0.001:
		mirror_yaw_deg = next_target
		return

	var start_yaw: float = _visual_yaw_deg
	var shortest_delta: float = wrapf(next_target - start_yaw, -180.0, 180.0)
	_set_target_yaw_animated(next_target, start_yaw, shortest_delta)


func step_mirror_pitch(steps: int = 1) -> void:
	_pitch_detent_index = posmod(_pitch_detent_index + steps, PITCH_DETENTS_DEG.size())
	mirror_pitch_deg = PITCH_DETENTS_DEG[_pitch_detent_index]
	_trigger_detent_pulse(0.65, &"brass_hinge_tilt", 0.24)


func _set_target_yaw_animated(target_yaw: float, start_yaw: float, delta_deg: float) -> void:
	_yaw_anim_active = true
	_yaw_anim_start_deg = start_yaw
	_yaw_anim_delta_deg = delta_deg
	_yaw_anim_elapsed = 0.0
	set_block_signals(true)
	mirror_yaw_deg = target_yaw
	set_block_signals(false)
	_visual_yaw_deg = start_yaw
	_yaw_anim_active = true
	_apply_mirror_orientation()
	mirror_rotated.emit(mirror_yaw_deg, mirror_pitch_deg)
	request_rescan()


func rotate_mirror_deg(delta_deg: float) -> void:
	mirror_yaw_deg = wrapf(mirror_yaw_deg + delta_deg, -180.0, 180.0)


func set_mirror_yaw_deg(yaw_deg: float) -> void:
	mirror_yaw_deg = wrapf(yaw_deg, -180.0, 180.0)


func set_mirror_pitch_deg(pitch_deg: float) -> void:
	mirror_pitch_deg = clampf(pitch_deg, -25.0, 25.0)


func interact(_actor: Node = null) -> void:
	rotate_mirror_step(1, true)


func get_lit_targets() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node in _lit_targets.keys():
		if is_instance_valid(node):
			result.append(node as Node3D)
	return result


func get_lit_intensity(target: Node3D) -> float:
	if _lit_targets.has(target):
		var rec: Dictionary = _lit_targets[target] as Dictionary
		return float(rec.get("intensity", 0.0))
	return 0.0


# ── Lighting Protocol Receivers ──

## Standard callback invoked by Lantern, DeskLamp, or generic light emitters.
func on_lamp_light_changed(lit: bool, intensity: float, source: Node) -> void:
	if source == null or source == self or not is_instance_valid(source):
		return
	var src_id: int = source.get_instance_id()
	if is_nan(intensity) or is_inf(intensity):
		intensity = 0.0
	if not lit or intensity < MIN_INTENSITY_THRESHOLD or source.is_queued_for_deletion() or (_carried and not allow_reflect_while_carried):
		if _incoming_sources.has(src_id):
			_samples.erase(src_id)
			_incoming_sources.erase(src_id)
			_trigger_reflection_update()
		return

	var origin: Vector3 = _resolve_source_origin(source)
	if not origin.is_finite():
		return
	var color: Color = _resolve_source_color(source)
	var inc_dir: Vector3 = get_mirror_surface_origin() - origin
	if inc_dir.length_squared() < 1e-6:
		return
	var chain := PackedInt64Array()
	chain.append(src_id)
	_incoming_sources[src_id] = {
		"source": source,
		"intensity": clampf(intensity, 0.0, 1.0),
		"origin": origin,
		"incident_dir": inc_dir.normalized(),
		"color": color,
		"bounce_depth": 0,
		"chain": chain,
	}
	_trigger_reflection_update()


## Cascade-aware callback invoked by an upstream BrassMirrorProp.
func on_mirror_beam_changed(
	lit: bool,
	intensity: float,
	source: Node,
	beam_origin: Vector3,
	beam_dir: Vector3,
	beam_color: Color,
	bounce_depth: int,
	visited_chain: PackedInt64Array
) -> void:
	if source == null or source == self or not is_instance_valid(source):
		return
	var src_id: int = source.get_instance_id()
	if is_nan(intensity) or is_inf(intensity):
		intensity = 0.0
	if not lit or intensity < MIN_INTENSITY_THRESHOLD or source.is_queued_for_deletion() or (_carried and not allow_reflect_while_carried):
		if _incoming_sources.has(src_id):
			_samples.erase(src_id)
			_incoming_sources.erase(src_id)
			_trigger_reflection_update()
		return
	if not beam_origin.is_finite() or not beam_dir.is_finite():
		return

	# Strict cycle prevention: reject any chain that already passed through this mirror.
	var my_id: int = get_instance_id()
	if visited_chain.has(my_id) or visited_chain.size() >= HARD_BOUNCE_LIMIT or bounce_depth >= HARD_BOUNCE_LIMIT:
		if _incoming_sources.has(src_id):
			_samples.erase(src_id)
			_incoming_sources.erase(src_id)
			_trigger_reflection_update()
		return

	var inc_dir: Vector3 = beam_dir.normalized() if beam_dir.length_squared() > 1e-6 else (get_mirror_surface_origin() - beam_origin).normalized()
	_incoming_sources[src_id] = {
		"source": source,
		"intensity": clampf(intensity, 0.0, 1.0),
		"origin": beam_origin,
		"incident_dir": inc_dir,
		"color": beam_color,
		"bounce_depth": maxi(bounce_depth, 0),
		"chain": visited_chain.duplicate(),
	}
	_trigger_reflection_update()


func request_rescan() -> void:
	_pending_rescans = maxi(_pending_rescans, 2)
	_scan_accum = scan_interval


func _rescan_on_orientation_change() -> void:
	if _is_reflecting or not _incoming_sources.is_empty() or not _lit_targets.is_empty():
		_trigger_reflection_update()
	else:
		request_rescan()


func _trigger_detent_pulse(strength: float, audio_cue: StringName, haptic: float) -> void:
	_detent_pulse = maxf(_detent_pulse, clampf(strength, 0.0, 1.0))
	_last_audio_cue = audio_cue
	_last_haptic_impulse = maxf(_last_haptic_impulse, clampf(haptic, 0.0, 1.0))
	_apply_reflection_visuals()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	var needs_immediate_scan: bool = false
	var needs_visual_refresh: bool = false

	# 1. Advance smooth mirror frame rotation animation (0.16s ease-out sweep)
	if _yaw_anim_active:
		_yaw_anim_elapsed += delta
		var t: float = clampf(_yaw_anim_elapsed / maxf(rotate_anim_duration, 0.001), 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 3.0)
		if t >= 1.0:
			_visual_yaw_deg = mirror_yaw_deg
			_yaw_anim_active = false
		else:
			_visual_yaw_deg = wrapf(_yaw_anim_start_deg + _yaw_anim_delta_deg * eased, -180.0, 180.0)
		_apply_mirror_orientation()
		if _is_reflecting or not _incoming_sources.is_empty() or not _lit_targets.is_empty():
			needs_immediate_scan = true

	# 2. Advance tactile micro-pulses, specular shimmer & impact pitch rattle (Round 7)
	if _detent_pulse > 0.001:
		_detent_pulse = maxf(_detent_pulse - delta * 6.0, 0.0)
		needs_visual_refresh = true
	if _beam_lock_pulse > 0.001:
		_beam_lock_pulse = maxf(_beam_lock_pulse - delta * 3.5, 0.0)
		needs_visual_refresh = true
	if _last_haptic_impulse > 0.001:
		_last_haptic_impulse = maxf(_last_haptic_impulse - delta * 4.5, 0.0)
		if _last_haptic_impulse <= 0.001:
			_last_audio_cue = &""
	if absf(_rattle_pitch_offset) > 0.01 or absf(_rattle_pitch_vel) > 0.05:
		var spring_acc: float = -180.0 * _rattle_pitch_offset - 16.0 * _rattle_pitch_vel
		_rattle_pitch_vel += spring_acc * delta
		_rattle_pitch_offset = clampf(_rattle_pitch_offset + _rattle_pitch_vel * delta, -6.0, 6.0)
		if absf(_rattle_pitch_offset) <= 0.02 and absf(_rattle_pitch_vel) <= 0.08:
			_rattle_pitch_offset = 0.0
			_rattle_pitch_vel = 0.0
		_apply_mirror_orientation()
		if _is_reflecting:
			needs_immediate_scan = true
	if _is_reflecting:
		_shimmer_phase = wrapf(_shimmer_phase + delta, 0.0, TAU * 10.0)
		needs_visual_refresh = true

	# 3. Pure-visual caster wheel rolling & immediate motion-triggered rescan
	var moved_significantly: bool = _update_motion_and_wheels(delta)
	if moved_significantly and (_is_reflecting or not _incoming_sources.is_empty() or not _lit_targets.is_empty()):
		needs_immediate_scan = true

	if needs_visual_refresh and not needs_immediate_scan:
		_apply_reflection_visuals()

	# 4. Idle sleep gate: zero raycasts & zero allocations when unlit and stationary (Round 5)
	var is_idle: bool = (
		not needs_immediate_scan
		and _pending_rescans <= 0
		and not _is_reflecting
		and _incoming_sources.is_empty()
		and _lit_targets.is_empty()
	)
	if is_idle:
		return

	if needs_immediate_scan:
		_pending_rescans = 0
		_scan_accum = 0.0
		force_rescan()
		return

	if _pending_rescans > 0:
		_pending_rescans -= 1
		_scan_accum = 0.0
		force_rescan()
		return

	_scan_accum += delta
	if _scan_accum >= scan_interval:
		_scan_accum = 0.0
		force_rescan()


func _sync_motion_snapshot() -> void:
	if not is_inside_tree():
		return
	_last_scan_pos = global_position
	_last_scan_quat = global_transform.basis.get_rotation_quaternion()
	_prev_wheel_pos = global_position
	_last_travel_speed = 0.0
	_motion_initialized = true


func _update_motion_and_wheels(delta: float) -> bool:
	if not _motion_initialized:
		_sync_motion_snapshot()
		return false

	var cur_pos: Vector3 = global_position
	var cur_quat: Quaternion = global_transform.basis.get_rotation_quaternion()

	var dx: float = cur_pos.x - _prev_wheel_pos.x
	var dz: float = cur_pos.z - _prev_wheel_pos.z
	var horiz_sq: float = dx * dx + dz * dz
	if horiz_sq > 1e-7:
		var dist: float = sqrt(horiz_sq)
		_last_travel_speed = dist / maxf(delta, 0.001)
		if size_preset == "standing_tall" and not _caster_wheels.is_empty():
			var fwd: Vector3 = -global_transform.basis.z
			var sign_dir: float = 1.0 if (dx * fwd.x + dz * fwd.z) >= 0.0 else -1.0
			_wheel_spin_rad = wrapf(_wheel_spin_rad + sign_dir * (dist / CASTER_WHEEL_RADIUS), -TAU, TAU)
			for wheel in _caster_wheels:
				if is_instance_valid(wheel):
					wheel.rotation = Vector3(_wheel_spin_rad, 0.0, PI * 0.5)
		_prev_wheel_pos = cur_pos
	else:
		_last_travel_speed = 0.0

	var moved_dist_sq: float = cur_pos.distance_squared_to(_last_scan_pos)
	var dot_q: float = clampf(absf(cur_quat.dot(_last_scan_quat)), 0.0, 1.0)
	var angle_diff: float = 2.0 * acos(dot_q)
	if moved_dist_sq >= MOVE_RESCAN_DIST_SQ or angle_diff >= MOVE_RESCAN_ANGLE_RAD:
		_last_scan_pos = cur_pos
		_last_scan_quat = cur_quat
		return true
	return false


func _trigger_reflection_update() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _is_propagating:
		request_rescan()
		return
	force_rescan()


## Synchronously shuts down reflection and clears all downstream mirror/target tags
## with zero ghost light (used on pickup, hide, or _exit_tree / queue_free).
func _extinguish_immediately(clear_incoming: bool) -> void:
	var was_reflecting: bool = _is_reflecting
	var had_targets: bool = not _lit_targets.is_empty()
	if clear_incoming:
		_samples.clear()
		_incoming_sources.clear()
	_is_reflecting = false
	_active_bounce_depth = 0
	_active_intensity = 0.0
	_active_reflected_dir = Vector3.ZERO
	_active_chain = PackedInt64Array()
	_active_beams.clear()
	_draw_trace()
	_pending_rescans = 0
	_apply_reflection_visuals()
	_clear_all_tags()
	if had_targets and is_inside_tree():
		lit_targets_changed.emit(get_lit_targets())
	if was_reflecting and is_inside_tree():
		reflection_state_changed.emit(false, 0, 0.0)


func force_rescan() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _is_propagating:
		request_rescan()
		return

	_scan_count += 1
	_cached_node_path = get_path()

	# Suspended while carried (unless explicitly allowed) or hidden
	if not visible or (_carried and not allow_reflect_while_carried):
		_extinguish_immediately(false)
		return

	_is_propagating = true
	_prune_invalid_sources()

	var selected: Array[Dictionary] = _select_active_incoming_beams()
	var prev_reflecting: bool = _is_reflecting
	var prev_beam_count: int = _active_beams.size()
	var prev_depth: int = _active_bounce_depth
	var prev_intensity: float = _active_intensity

	var new_lit: Dictionary = {}
	var my_id: int = get_instance_id()
	var my_path: NodePath = _cached_node_path
	_active_beams.clear()

	if selected.is_empty():
		_is_reflecting = false
		_active_bounce_depth = 0
		_active_intensity = 0.0
		_active_reflected_dir = Vector3.ZERO
		_active_chain = PackedInt64Array()
	else:
		for i in range(selected.size()):
			var entry: Dictionary = selected[i]
			var next_depth: int = int(entry["bounce_depth"]) + 1
			var refl_dir: Vector3 = entry["reflected_dir"] as Vector3
			var refl_intensity: float = clampf(float(entry["intensity"]) * reflectance, 0.0, 1.0)
			var refl_color: Color = entry["color"] as Color
			var base_chain: PackedInt64Array = entry["chain"] as PackedInt64Array
			var next_chain: PackedInt64Array = base_chain.duplicate()
			if not next_chain.has(my_id):
				next_chain.append(my_id)

			var beam_origin: Vector3 = entry.center + get_mirror_normal() * 0.03
			var beam_len: float = _measure_beam_length(beam_origin, refl_dir)
			var beam_rec: Dictionary = {
				"source": entry["source"],
				"bounce_depth": next_depth,
				"intensity": refl_intensity,
				"reflected_dir": refl_dir,
				"color": refl_color,
				"chain": next_chain,
				"beam_length": beam_len,
				"angle": entry.angle,
				"origin": beam_origin,
			}
			_active_beams.append(beam_rec)

			var beam_hits: Dictionary = _scan_reflected_targets(beam_origin, refl_dir, refl_intensity, next_chain, entry.angle)
			for hit_node in beam_hits.keys():
				var hit_intensity: float = float(beam_hits[hit_node])
				var candidate := {
					"intensity": hit_intensity,
					"beam_dir": refl_dir,
					"origin": beam_origin,
					"beam_color": refl_color,
					"bounce_depth": next_depth,
					"chain": next_chain,
				}
				if not new_lit.has(hit_node):
					new_lit[hit_node] = candidate
				else:
					var existing: Dictionary = new_lit[hit_node] as Dictionary
					var ex_int: float = float(existing["intensity"])
					var ex_depth: int = int(existing["bounce_depth"])
					if hit_intensity > ex_int + 0.01 or (absf(hit_intensity - ex_int) <= 0.01 and next_depth < ex_depth):
						new_lit[hit_node] = candidate

		var primary: Dictionary = _active_beams[0]
		_is_reflecting = true
		_active_bounce_depth = int(primary["bounce_depth"])
		_active_intensity = float(primary["intensity"])
		_active_reflected_dir = primary["reflected_dir"] as Vector3
		_active_reflected_color = primary["color"] as Color
		_active_chain = (primary["chain"] as PackedInt64Array).duplicate()

		# Trigger specular shimmer lock pulse when a new beam locks onto the mirror (Round 7)
		if (not prev_reflecting) or _active_beams.size() > prev_beam_count:
			_beam_lock_pulse = 1.0
			_last_audio_cue = &"brass_beam_lock"
			_last_haptic_impulse = maxf(_last_haptic_impulse, 0.45)

	_apply_reflection_visuals()
	_draw_trace()

	var changed: bool = false

	# Clear tags on objects no longer lit by any active beam from this mirror
	for old_node in _lit_targets.keys():
		if not is_instance_valid(old_node):
			changed = true
			continue
		if not new_lit.has(old_node):
			_untag_target(old_node as Node3D, my_path)
			changed = true

	# Apply/update tags on newly or continuously lit objects
	for node in new_lit.keys():
		var target: Node3D = node as Node3D
		var rec: Dictionary = new_lit[node] as Dictionary
		var intensity: float = float(rec["intensity"])
		var b_dir: Vector3 = rec["beam_dir"] as Vector3
		var b_color: Color = rec["beam_color"] as Color
		var b_depth: int = int(rec["bounce_depth"])
		var b_chain: PackedInt64Array = rec["chain"] as PackedInt64Array

		var was_lit: bool = _lit_targets.has(node)
		var prev_rec: Dictionary = _lit_targets.get(node, {}) as Dictionary
		var prev_t_intensity: float = float(prev_rec.get("intensity", -1.0))
		var prev_t_dir: Vector3 = prev_rec.get("beam_dir", Vector3.ZERO) as Vector3
		var target_changed: bool = (not was_lit) or (absf(prev_t_intensity - intensity) > 0.03)
		var dir_changed: bool = prev_t_dir.distance_squared_to(b_dir) > 1e-5
		var missing_upstream_sync: bool = (target is BrassMirrorProp) and not (target as BrassMirrorProp).has_incoming_source(self)
		var path_changed: bool = prev_rec.get("chain", PackedInt64Array()) != b_chain
		var should_notify: bool = target_changed or ((dir_changed or path_changed) and target is BrassMirrorProp) or missing_upstream_sync

		_tag_target(target, intensity, my_path, rec.origin, b_dir, b_color, b_depth, b_chain, should_notify)
		if target_changed:
			changed = true

	_lit_targets = new_lit
	_is_propagating = false

	if changed:
		lit_targets_changed.emit(get_lit_targets())
	if (
		prev_reflecting != _is_reflecting
		or prev_depth != _active_bounce_depth
		or absf(prev_intensity - _active_intensity) > 0.03
	):
		reflection_state_changed.emit(_is_reflecting, _active_bounce_depth, _active_intensity)


func _prune_invalid_sources() -> void:
	var to_remove: Array[int] = []
	var my_id: int = get_instance_id()
	for src_id in _incoming_sources.keys():
		var entry: Dictionary = _incoming_sources[src_id] as Dictionary
		var src: Node = entry.get("source", null) as Node
		if src == null or not is_instance_valid(src) or src.is_queued_for_deletion() or not src.is_inside_tree():
			to_remove.append(int(src_id))
			continue
		if src is BrassMirrorProp:
			var upstream := src as BrassMirrorProp
			if not upstream.is_reflecting() or (upstream.is_carried() and not upstream.allow_reflect_while_carried):
				to_remove.append(int(src_id))
				continue
		elif src.has_method(&"is_light_emitting") and not bool(src.call(&"is_light_emitting")):
			to_remove.append(int(src_id))
			continue
		elif src.get("is_on") is bool and not bool(src.get("is_on")):
			to_remove.append(int(src_id))
			continue
		var chain: PackedInt64Array = entry.get("chain", PackedInt64Array()) as PackedInt64Array
		if chain.has(my_id):
			to_remove.append(int(src_id))
	for rid in to_remove:
		_samples.erase(rid)
		_incoming_sources.erase(rid)


## Selects up to `max_concurrent_beams` (max 2) strongest valid front-facing incoming sources.
func _select_active_incoming_beams() -> Array[Dictionary]:
	var mirror_origin: Vector3 = get_mirror_surface_origin()
	var normal: Vector3 = get_mirror_normal()
	var my_id: int = get_instance_id()
	var candidates: Array[Dictionary] = []

	for src_id in _incoming_sources.keys():
		var entry: Dictionary = _incoming_sources[src_id] as Dictionary
		var depth: int = int(entry.get("bounce_depth", 0))
		if depth >= mini(max_bounce_depth, HARD_BOUNCE_LIMIT):
			continue
		var chain: PackedInt64Array = entry.get("chain", PackedInt64Array()) as PackedInt64Array
		if chain.has(my_id):
			continue
		var src: Node = entry.get("source", null) as Node
		if src == null or not is_instance_valid(src):
			continue

		var origin: Vector3 = entry.get("origin", Vector3.ZERO) as Vector3
		var sample: Dictionary = _samples.get(src_id, {})
		var aperture: Vector3 = sample.get("center", mirror_origin)
		var inc_dir: Vector3 = entry.get("incident_dir", Vector3.ZERO) as Vector3
		if not (src is BrassMirrorProp):
			origin = _resolve_source_origin(src)
			var delta_v: Vector3 = aperture - origin
			if delta_v.length_squared() > 1e-6:
				inc_dir = delta_v.normalized()

		var refl_dir: Vector3 = compute_reflection_dir(inc_dir, normal)
		if refl_dir == Vector3.ZERO:
			continue

		var raw_intensity: float = float(entry.get("intensity", 0.0))
		if raw_intensity < MIN_INTENSITY_THRESHOLD:
			continue

		var front_dot: float = clampf(-inc_dir.normalized().dot(normal), 0.0, 1.0)
		var score: float = raw_intensity * (0.35 + 0.65 * front_dot)
		candidates.append({
			"source": src,
			"intensity": raw_intensity,
			"origin": origin,
			"incident_dir": inc_dir,
			"reflected_dir": refl_dir,
			"color": entry.get("color", default_reflection_color) as Color,
			"bounce_depth": depth,
			"chain": chain,
			"score": score,
			"center": aperture,
			"angle": sample.get("angle", reflection_angle_deg),
		})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: float = float(a["score"])
		var sb: float = float(b["score"])
		if absf(sa - sb) > 0.005:
			return sa > sb
		return int(a["bounce_depth"]) < int(b["bounce_depth"])
	)

	var limit: int = clampi(max_concurrent_beams, 1, MAX_BEAM_SLOTS)
	var chosen: Array[Dictionary] = []
	for cand in candidates:
		if chosen.size() >= limit:
			break
		chosen.append(cand)
	return chosen


## Zero-allocation first-hit distance raycast using reusable query/result objects (Round 5).
func _measure_beam_length(origin: Vector3, refl_dir: Vector3) -> float:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return reflection_range
	_ray_query.from = origin
	_ray_query.to = origin + refl_dir * reflection_range
	_ray_query.collision_mask = occlusion_mask | DEFAULT_COLLISION_LAYER
	_ray_query.exclude = _own_rids
	if world.direct_space_state.intersect_ray_into(_ray_query, _ray_result):
		return clampf(origin.distance_to(_ray_result.position), 0.08, reflection_range)
	return reflection_range


## Zero-allocation occlusion scan using reusable _ray_query, _ray_result, and _scratch_exclude_rids.
func _scan_reflected_targets(
	origin: Vector3,
	refl_dir: Vector3,
	base_intensity: float,
	visited_chain: PackedInt64Array,
	angle: float
) -> Dictionary:
	var new_lit: Dictionary = {}
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return new_lit

	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
	var cos_limit: float = cos(deg_to_rad(angle))
	var candidates: Array[Node] = get_tree().get_nodes_in_group(target_group)
	var next_glass: Node3D
	var nearest := INF

	for raw_node in candidates:
		if not (raw_node is Node3D) or not is_instance_valid(raw_node):
			continue
		var target: Node3D = raw_node as Node3D
		if target == self or is_ancestor_of(target):
			continue
		if target is BrassMirrorProp:
			var tm := target as BrassMirrorProp
			if tm.is_carried() and not tm.allow_reflect_while_carried:
				continue
		# Prevent illuminating any upstream node already in the bounce chain
		if visited_chain.has(target.get_instance_id()):
			continue

		var sample_offset: Vector3 = target.get_meta(META_LIGHT_SAMPLE_OFFSET, Vector3.ZERO) as Vector3
		var target_pos: Vector3 = target.global_position + sample_offset
		if target is BrassMirrorProp:
			# Only a ray hitting the finite front aperture can continue to another mirror.
			var other := target as BrassMirrorProp
			var normal := other.get_mirror_normal()
			var incidence := refl_dir.dot(normal)
			if incidence >= -FRONT_FACE_DOT_THRESHOLD:
				continue
			var t := (other.get_mirror_surface_origin() - origin).dot(normal) / incidence
			if t <= 0.04 or t >= nearest:
				continue
			target_pos = origin + refl_dir * t
			var point := other._mirror_pivot.to_local(target_pos)
			var cfg := other.get_preset_config()
			if absf(point.x) > float(cfg.glass_width) * 0.5 or absf(point.y) > float(cfg.glass_height) * 0.5:
				continue
		var to_target: Vector3 = target_pos - origin
		var dist: float = to_target.length()
		if dist < 0.04 or dist > reflection_range:
			continue

		var dir_to_target: Vector3 = to_target / dist
		var cos_angle: float = refl_dir.dot(dir_to_target)
		if cos_angle < cos_limit:
			continue

		# Reuse scratch RID array & pre-allocated raycast query/result
		_scratch_exclude_rids.clear()
		_scratch_exclude_rids.append_array(_own_rids)
		if target is BrassMirrorProp:
			_scratch_exclude_rids.append_array((target as BrassMirrorProp).get_own_rids())
		else:
			_collect_collision_rids(target, _scratch_exclude_rids)

		_ray_query.from = origin
		_ray_query.to = target_pos
		_ray_query.collision_mask = occlusion_mask | DEFAULT_COLLISION_LAYER
		_ray_query.exclude = _scratch_exclude_rids
		if space_state.intersect_ray_into(_ray_query, _ray_result):
			continue

		var dist_factor: float = clampf(1.0 - (dist / reflection_range) * 0.65, 0.20, 1.0)
		var cone_factor: float = clampf((cos_angle - cos_limit) / maxf(1.0 - cos_limit, 0.05), 0.25, 1.0)
		var final_intensity := minf(base_intensity * dist_factor * cone_factor, 1.0)
		if final_intensity < MIN_INTENSITY_THRESHOLD:
			continue
		if target is BrassMirrorProp:
			if is_instance_valid(next_glass):
				new_lit.erase(next_glass)
			next_glass = target
			nearest = dist
		new_lit[target] = final_intensity

	return new_lit


func _tag_target(
	target: Node3D,
	intensity: float,
	my_path: NodePath,
	beam_origin: Vector3,
	beam_dir: Vector3,
	beam_color: Color,
	bounce_depth: int,
	visited_chain: PackedInt64Array,
	notify: bool = true
) -> void:
	target.set_meta(META_LIT, true)
	target.set_meta(META_INTENSITY, snappedf(intensity, 0.01))
	target.set_meta(META_SOURCE, my_path)
	if not target.is_in_group(LIT_GROUP):
		target.add_to_group(LIT_GROUP)
	if not notify:
		return
	if target is BrassMirrorProp:
		(target as BrassMirrorProp).on_mirror_beam_changed(
			true,
			intensity,
			self,
			beam_origin,
			beam_dir,
			beam_color,
			bounce_depth,
			visited_chain
		)
	elif target.has_method(&"on_lamp_light_changed"):
		target.call(&"on_lamp_light_changed", true, intensity, self)


func _untag_target(target: Node3D, my_path: NodePath) -> void:
	var owns_meta: bool = (not target.has_meta(META_SOURCE)) or (target.get_meta(META_SOURCE) == my_path)
	if owns_meta:
		target.set_meta(META_LIT, false)
		target.set_meta(META_INTENSITY, 0.0)
		if target.has_meta(META_SOURCE):
			target.remove_meta(META_SOURCE)
		if target.is_in_group(LIT_GROUP):
			target.remove_from_group(LIT_GROUP)
	if target is BrassMirrorProp:
		(target as BrassMirrorProp).on_mirror_beam_changed(
			false,
			0.0,
			self,
			Vector3.ZERO,
			Vector3.ZERO,
			default_reflection_color,
			0,
			PackedInt64Array()
		)
	elif owns_meta and target.has_method(&"on_lamp_light_changed"):
		target.call(&"on_lamp_light_changed", false, 0.0, self)


func _clear_all_tags() -> void:
	var my_path: NodePath = _cached_node_path
	if my_path.is_empty() and is_inside_tree():
		my_path = get_path()
	var old_targets: Array = _lit_targets.keys()
	_lit_targets.clear()
	for node in old_targets:
		if is_instance_valid(node):
			_untag_target(node as Node3D, my_path)


func _resolve_source_origin(source: Node) -> Vector3:
	if source.has_method(&"get_light_world_origin"):
		var ext_origin: Variant = source.call(&"get_light_world_origin")
		if ext_origin is Vector3:
			return ext_origin as Vector3
	if source is BrassMirrorProp:
		return (source as BrassMirrorProp).get_mirror_surface_origin()
	var omni := source.get_node_or_null("VisualRoot/LanternOmni") as Node3D
	if omni != null:
		return omni.global_position
	var spot := source.get_node_or_null("VisualRoot/HeadPivot/BeamSpot") as Node3D
	if spot != null:
		return spot.global_position
	if source is Node3D:
		var n3 := source as Node3D
		var offset: Vector3 = n3.get_meta(META_LIGHT_SAMPLE_OFFSET, Vector3.ZERO) as Vector3
		return n3.global_position + offset
	return Vector3.ZERO


func _resolve_source_color(source: Node) -> Color:
	var c: Variant = source.get("light_color")
	if c is Color:
		return c as Color
	return default_reflection_color


func _collect_collision_rids(root: Node, out_rids: Array[RID]) -> void:
	if root is CollisionObject3D:
		var rid: RID = (root as CollisionObject3D).get_rid()
		if rid.is_valid() and not out_rids.has(rid):
			out_rids.append(rid)
	for child in root.get_children():
		_collect_collision_rids(child, out_rids)


func _refresh_own_rids() -> void:
	_own_rids.clear()
	_collect_collision_rids(self, _own_rids)


# ── Geometry, Materials & Visual Sync ──

func _cleanup_existing_visuals() -> void:
	for child in get_children():
		var cname: String = String(child.name)
		if cname == "VisualRoot" or cname.begins_with("VisualRoot"):
			remove_child(child)
			child.queue_free()
	_visual_root = null
	_mirror_pivot = null
	_glass_mesh = null
	_reflect_spots.clear()
	_beam_cone_pivots.clear()
	_beam_cone_meshes.clear()
	_beam_cone_mats.clear()
	_caster_wheels.clear()


func _rebuild_mirror() -> void:
	if _rebuild_lock:
		return
	_rebuild_lock = true
	_built = true
	var cfg: Dictionary = get_preset_config()

	# Group membership aligned with preset
	if not is_in_group(LIGHTABLE_GROUP):
		add_to_group(LIGHTABLE_GROUP)
	if is_pushable_prop():
		if not is_in_group(PUSHABLE_GROUP):
			add_to_group(PUSHABLE_GROUP)
	elif is_in_group(PUSHABLE_GROUP):
		remove_from_group(PUSHABLE_GROUP)

	var center_y: float = float(cfg["mirror_center_y"])
	set_meta(META_LIGHT_SAMPLE_OFFSET, Vector3(0.0, center_y, 0.0))

	# Physics properties
	mass = float(cfg["mass"])
	linear_damp = float(cfg["linear_damp"])
	angular_damp = float(cfg["angular_damp"])
	can_sleep = true
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	if not _carried:
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK

	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = float(cfg["friction"])
	phys_mat.bounce = float(cfg["bounce"])
	physics_material_override = phys_mat

	# Collision shape (bottom-center pivot at y = 0)
	var w: float = float(cfg["width"])
	var h: float = float(cfg["height"])
	var d: float = float(cfg["depth"])
	_collision_shape = get_node_or_null("CollisionShape") as CollisionShape3D
	if _collision_shape == null:
		_collision_shape = CollisionShape3D.new()
		_collision_shape.name = "CollisionShape"
		add_child(_collision_shape)
	var box_col := BoxShape3D.new()
	box_col.size = Vector3(w, h, d)
	_collision_shape.shape = box_col
	_collision_shape.position = Vector3(0.0, h * 0.5, 0.0)

	# Purge any leftover VisualRoot / beam pool nodes before rebuilding (@tool safe)
	_cleanup_existing_visuals()

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.set_meta(&"whitebox_preserve", true)
	add_child(_visual_root)

	var brass_dark := Finish.finish(Finish.antique, 0.70, 0.39)
	var brass_bright := Finish.hardware()
	var walnut_back := Finish.wood(Finish.frame)
	var wheel_rubber := Finish.finish(Finish.rubber, 0.01, 0.88)

	_mirror_mat = StandardMaterial3D.new()
	_mirror_mat.albedo_color = Color(0.84, 0.88, 0.90, 1.0)
	_mirror_mat.metallic = 0.95
	_mirror_mat.roughness = 0.06
	_mirror_mat.emission_enabled = false
	_mirror_mat.emission = default_reflection_color
	_mirror_mat.emission_energy_multiplier = 0.0

	_highlight_mat = StandardMaterial3D.new()
	_highlight_mat.albedo_color = Color(1.0, 0.92, 0.74, 1.0)
	_highlight_mat.metallic = 0.65
	_highlight_mat.roughness = 0.18
	_highlight_mat.emission_enabled = false
	_highlight_mat.emission = default_reflection_color
	_highlight_mat.emission_energy_multiplier = 0.0

	if size_preset == "standing_tall":
		_build_standing_stand(brass_dark, brass_bright, wheel_rubber)
	else:
		_build_table_stand(brass_dark, brass_bright)

	# Rotating mirror frame pivot (front reflective face aims along local -Z)
	_mirror_pivot = Node3D.new()
	_mirror_pivot.name = "MirrorPivot"
	_mirror_pivot.position = Vector3(0.0, center_y, 0.0)
	_visual_root.add_child(_mirror_pivot)

	var gw: float = float(cfg["glass_width"])
	var gh: float = float(cfg["glass_height"])
	var frame_t: float = 0.024 if size_preset == "table_40" else 0.036
	var frame_d: float = 0.028 if size_preset == "table_40" else 0.042

	# Walnut backing plate (+Z side)
	_add_box(_mirror_pivot, "BackPlate", Vector3(gw + frame_t * 1.4, gh + frame_t * 1.4, frame_d * 0.45), Vector3(0.0, 0.0, frame_d * 0.28), walnut_back)

	# Four brass frame rails around glass (non-overlapping corners)
	_add_box(_mirror_pivot, "FrameTop", Vector3(gw + frame_t * 2.0, frame_t, frame_d), Vector3(0.0, gh * 0.5 + frame_t * 0.5, 0.0), brass_bright)
	_add_box(_mirror_pivot, "FrameBottom", Vector3(gw + frame_t * 2.0, frame_t, frame_d), Vector3(0.0, -(gh * 0.5 + frame_t * 0.5), 0.0), brass_bright)
	_add_box(_mirror_pivot, "FrameLeft", Vector3(frame_t, gh, frame_d), Vector3(-(gw * 0.5 + frame_t * 0.5), 0.0, 0.0), brass_dark)
	_add_box(_mirror_pivot, "FrameRight", Vector3(frame_t, gh, frame_d), Vector3(gw * 0.5 + frame_t * 0.5, 0.0, 0.0), brass_dark)

	# Reflective silvered glass slab (-Z front face)
	_glass_mesh = _add_box(_mirror_pivot, "MirrorGlass", Vector3(gw, gh, 0.008), Vector3(0.0, 0.0, -(frame_d * 0.20)), _mirror_mat)
	_glass_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not Engine.is_editor_hint():
		MirrorPass.register.call_deferred(_glass_mesh)

	# Decorative inner brass highlight bezel strip
	_add_box(_mirror_pivot, "InnerGlintTop", Vector3(gw * 0.92, 0.008, 0.006), Vector3(0.0, gh * 0.47, -(frame_d * 0.34)), _highlight_mat)
	_add_box(_mirror_pivot, "InnerGlintBottom", Vector3(gw * 0.92, 0.008, 0.006), Vector3(0.0, -gh * 0.47, -(frame_d * 0.34)), _highlight_mat)

	# Dual-beam SpotLight3D + Volumetric BeamConeMesh pool
	for slot in range(MAX_BEAM_SLOTS):
		var spot := SpotLight3D.new()
		spot.name = "ReflectedBeamSpot" if slot == 0 else "ReflectedBeamSpot_%d" % slot
		spot.position = Vector3(0.0, 0.0, -(frame_d * 0.5 + 0.02))
		spot.visible = false
		spot.light_energy = 0.0
		spot.spot_range = reflection_range
		spot.spot_angle = reflection_angle_deg
		spot.spot_attenuation = 1.15
		spot.spot_angle_attenuation = 1.05
		spot.shadow_enabled = true
		spot.shadow_bias = 0.03
		spot.shadow_normal_bias = 0.8
		_mirror_pivot.add_child(spot)
		_reflect_spots.append(spot)

		var cone_pivot := Node3D.new()
		cone_pivot.name = "BeamConePivot_%d" % slot
		cone_pivot.visible = false
		cone_pivot.set_meta(&"whitebox_preserve", true)
		_visual_root.add_child(cone_pivot)
		_beam_cone_pivots.append(cone_pivot)

		var cone_mat := StandardMaterial3D.new()
		cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		cone_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		cone_mat.albedo_color = Color(default_reflection_color.r, default_reflection_color.g, default_reflection_color.b, 0.0)
		_beam_cone_mats.append(cone_mat)

		var cone_inst := MeshInstance3D.new()
		cone_inst.name = "BeamConeMesh" if slot == 0 else "BeamConeMesh_%d" % slot
		var cone_cyl := CylinderMesh.new()
		cone_cyl.top_radius = 0.25
		cone_cyl.bottom_radius = gw * 0.26
		cone_cyl.height = 1.0
		cone_cyl.radial_segments = 20
		cone_cyl.rings = 1
		cone_cyl.cap_top = false
		cone_cyl.cap_bottom = false
		cone_inst.mesh = cone_cyl
		# Rotate -90° around X so local +Y (top_radius) aims along local -Z (beam direction).
		cone_inst.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		cone_inst.position = Vector3(0.0, 0.0, -0.5)
		cone_inst.material_override = cone_mat
		cone_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone_inst.set_meta(&"whitebox_preserve", true)
		cone_pivot.add_child(cone_inst)
		_beam_cone_meshes.append(cone_inst)

	_refresh_own_rids()
	_apply_mirror_orientation()
	_apply_reflection_visuals()
	_sync_interactable()
	_rebuild_lock = false


func _build_table_stand(brass_dark: StandardMaterial3D, brass_bright: StandardMaterial3D) -> void:
	# Stepped tabletop brass base (y: 0.0 .. 0.044)
	_add_box(_visual_root, "BasePlinth", Vector3(0.36, 0.022, 0.16), Vector3(0.0, 0.011, 0.0), brass_dark)
	_add_box(_visual_root, "BaseStep", Vector3(0.30, 0.016, 0.12), Vector3(0.0, 0.030, 0.0), brass_bright)
	# Twin vertical brass posts supporting the mirror pivot at y = 0.24
	_add_cyl(_visual_root, "PostLeft", 0.010, 0.012, 0.23, Vector3(-0.185, 0.153, 0.0), brass_bright, 12)
	_add_cyl(_visual_root, "PostRight", 0.010, 0.012, 0.23, Vector3(0.185, 0.153, 0.0), brass_bright, 12)
	_add_cyl(_visual_root, "FinialLeft", 0.008, 0.014, 0.024, Vector3(-0.185, 0.280, 0.0), brass_dark, 10)
	_add_cyl(_visual_root, "FinialRight", 0.008, 0.014, 0.024, Vector3(0.185, 0.280, 0.0), brass_dark, 10)


func _build_standing_stand(
	brass_dark: StandardMaterial3D,
	brass_bright: StandardMaterial3D,
	wheel_rubber: StandardMaterial3D
) -> void:
	# Four brass caster wheels with visible brass spokes that spin as the stand rolls
	var wheel_offsets: Array[Vector3] = [
		Vector3(-0.24, CASTER_WHEEL_RADIUS + 0.002, -0.17),
		Vector3(0.24, CASTER_WHEEL_RADIUS + 0.002, -0.17),
		Vector3(-0.24, CASTER_WHEEL_RADIUS + 0.002, 0.17),
		Vector3(0.24, CASTER_WHEEL_RADIUS + 0.002, 0.17),
	]
	for i in range(wheel_offsets.size()):
		var wo: Vector3 = wheel_offsets[i]
		var wheel: MeshInstance3D = _add_cyl(_visual_root, "CasterWheel_%d" % i, CASTER_WHEEL_RADIUS, CASTER_WHEEL_RADIUS, 0.022, wo, wheel_rubber, 14, Vector3(0.0, 0.0, 90.0))
		wheel.rotation = Vector3(_wheel_spin_rad, 0.0, PI * 0.5)
		_add_box(wheel, "WheelSpoke", Vector3(CASTER_WHEEL_RADIUS * 1.75, 0.025, 0.007), Vector3.ZERO, brass_bright)
		_caster_wheels.append(wheel)
		_add_cyl(_visual_root, "CasterFork_%d" % i, 0.012, 0.014, 0.036, wo + Vector3(0.0, 0.030, 0.0), brass_dark, 10)

	# Wheeled chassis rails (y: 0.068 .. 0.104)
	_add_box(_visual_root, "FootRailLeft", Vector3(0.048, 0.036, 0.40), Vector3(-0.26, 0.086, 0.0), brass_dark)
	_add_box(_visual_root, "FootRailRight", Vector3(0.048, 0.036, 0.40), Vector3(0.26, 0.086, 0.0), brass_dark)
	_add_box(_visual_root, "CrossTie", Vector3(0.48, 0.028, 0.044), Vector3(0.0, 0.086, 0.0), brass_bright)

	# Tall vertical side columns (y: 0.104 .. 1.56)
	_add_cyl(_visual_root, "ColumnLeft", 0.018, 0.022, 1.46, Vector3(-0.285, 0.834, 0.0), brass_bright, 14)
	_add_cyl(_visual_root, "ColumnRight", 0.018, 0.022, 1.46, Vector3(0.285, 0.834, 0.0), brass_bright, 14)
	# Top ornate brass crown bar & finials (reaching y = 1.65)
	_add_box(_visual_root, "CrownBar", Vector3(0.61, 0.036, 0.038), Vector3(0.0, 1.582, 0.0), brass_dark)
	_add_cyl(_visual_root, "CrownFinialCenter", 0.010, 0.022, 0.050, Vector3(0.0, 1.625, 0.0), brass_bright, 12)
	_add_cyl(_visual_root, "CrownFinialLeft", 0.008, 0.018, 0.044, Vector3(-0.285, 1.622, 0.0), brass_bright, 12)
	_add_cyl(_visual_root, "CrownFinialRight", 0.008, 0.018, 0.044, Vector3(0.285, 1.622, 0.0), brass_bright, 12)


func _apply_mirror_orientation() -> void:
	if is_instance_valid(_mirror_pivot):
		_mirror_pivot.rotation_degrees = Vector3(mirror_pitch_deg + _rattle_pitch_offset, _visual_yaw_deg, 0.0)


func _apply_reflection_visuals() -> void:
	var total_intensity: float = 0.0
	for beam in _active_beams:
		total_intensity = minf(total_intensity + float(beam.get("intensity", 0.0)), 1.35)

	var shimmer: float = (0.12 * sin(_shimmer_phase * 5.2)) if _is_reflecting else 0.0

	if _highlight_mat != null:
		var pulse_energy: float = _detent_pulse * 2.2 + _beam_lock_pulse * 1.4
		if (_is_reflecting and total_intensity > 0.0) or pulse_energy > 0.02:
			_highlight_mat.emission_enabled = true
			_highlight_mat.emission = _active_reflected_color if _is_reflecting else default_reflection_color
			_highlight_mat.emission_energy_multiplier = ((1.1 + total_intensity * 1.8) if _is_reflecting else 0.0) + pulse_energy
		else:
			_highlight_mat.emission_enabled = false
			_highlight_mat.emission_energy_multiplier = 0.0

	var gw: float = float(get_preset_config().get("glass_width", 0.32))
	var near_r: float = clampf(gw * 0.26, 0.06, 0.16)

	for slot in range(MAX_BEAM_SLOTS):
		var active: bool = slot < _active_beams.size()
		var spot: SpotLight3D = _reflect_spots[slot] if slot < _reflect_spots.size() else null
		var cone_pivot: Node3D = _beam_cone_pivots[slot] if slot < _beam_cone_pivots.size() else null
		var cone_mesh_inst: MeshInstance3D = _beam_cone_meshes[slot] if slot < _beam_cone_meshes.size() else null
		var cone_mat: StandardMaterial3D = _beam_cone_mats[slot] if slot < _beam_cone_mats.size() else null

		if not active:
			if is_instance_valid(spot):
				spot.visible = false
				spot.light_energy = 0.0
			if is_instance_valid(cone_pivot):
				cone_pivot.visible = false
			if cone_mat != null:
				cone_mat.albedo_color.a = 0.0
			continue

		var beam: Dictionary = _active_beams[slot]
		var b_intensity: float = float(beam["intensity"])
		var b_dir: Vector3 = beam["reflected_dir"] as Vector3
		var b_color: Color = beam["color"] as Color
		var b_angle: float = beam.get("angle", reflection_angle_deg)
		var spread_tan := tan(deg_to_rad(b_angle))
		var b_len: float = clampf(float(beam["beam_length"]), 0.08, reflection_range)
		var b_origin: Vector3 = beam["origin"] as Vector3
		var up_vec: Vector3 = Vector3.UP if absf(b_dir.y) < 0.96 else Vector3.RIGHT

		if is_instance_valid(spot):
			spot.visible = b_intensity > 0.0
			spot.light_color = b_color
			var slot_energy_scale: float = 1.0 if slot == 0 else 0.78
			spot.light_energy = reflection_energy * b_intensity * slot_energy_scale * (1.0 + _beam_lock_pulse * 0.18)
			spot.spot_range = reflection_range
			spot.spot_angle = b_angle
			if b_dir.length_squared() > 1e-6 and is_inside_tree():
				spot.global_position = b_origin
				spot.global_basis = Basis.looking_at(b_dir, up_vec)

		var cone_visible: bool = show_beam_cone and not trace_visible and b_intensity > 0.0 and b_dir.length_squared() > 1e-6
		if is_instance_valid(cone_pivot):
			cone_pivot.visible = cone_visible
			if cone_visible and is_inside_tree():
				cone_pivot.global_position = b_origin
				cone_pivot.global_basis = Basis.looking_at(b_dir, up_vec)

		if is_instance_valid(cone_mesh_inst) and cone_mesh_inst.mesh is CylinderMesh:
			var cyl := cone_mesh_inst.mesh as CylinderMesh
			cyl.height = b_len
			cyl.bottom_radius = near_r
			cyl.top_radius = clampf(near_r + b_len * spread_tan, near_r + 0.02, 1.35)
			cone_mesh_inst.position = Vector3(0.0, 0.0, -b_len * 0.5)

		if cone_mat != null:
			var len_factor: float = clampf(0.45 + 0.55 * (b_len / maxf(reflection_range, 0.5)), 0.35, 1.0)
			var slot_alpha_scale: float = 1.0 if slot == 0 else 0.80
			var final_alpha: float = clampf(beam_cone_alpha * b_intensity * len_factor * slot_alpha_scale * (1.0 + _beam_lock_pulse * 0.25), 0.02, 0.70)
			cone_mat.albedo_color = Color(b_color.r, b_color.g, b_color.b, final_alpha if cone_visible else 0.0)


func _sync_interactable() -> void:
	_interactable = get_node_or_null("Interactable")
	if _interactable == null:
		_interactable = ACADEMY_INTERACTABLE_SCRIPT.new()
		_interactable.name = "Interactable"
		add_child(_interactable)

	var resolved_title: String = resolve_title()
	var resolved_verb: String = resolve_verb()
	var anchor_y: float = float(get_preset_config().get("anchor_y", 0.50))
	var primary_action: String = get_carry_action_id() if (size_preset == "table_40" and not _table_placed) else get_rotate_action_id()
	_interactable.set("interactable_id", "brass_mirror_%s_%d" % [size_preset, get_instance_id()])
	_interactable.set("action_id", primary_action)
	_interactable.set("title_zh", resolved_title)
	_interactable.set("title_en", resolved_title)
	_interactable.set("verb_zh", resolved_verb)
	_interactable.set("verb_en", resolved_verb)
	_interactable.set("anchor_offset", Vector3(0.0, anchor_y, 0.0))
	_interactable.set("enabled", not _carried)


func _make_mat(albedo: Color, emission_energy: float, metallic_val: float, roughness_val: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic_val
	mat.roughness = roughness_val
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = albedo
		mat.emission_energy_multiplier = emission_energy
	return mat


func _add_box(
	parent_node: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent_node.add_child(mi)
	return mi


func _add_cyl(
	parent_node: Node3D,
	node_name: String,
	top_r: float,
	bottom_r: float,
	height: float,
	pos: Vector3,
	mat: Material,
	radial_segments: int = 12,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = height
	cm.radial_segments = radial_segments
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent_node.add_child(mi)
	return mi


func _resolve_localized_text(key: String) -> String:
	if key.is_empty():
		return ""
	var translated: String = tr(key)
	if translated == key:
		translated = preload("res://framework/ui/R18n.gd").t(key)
	return translated if not translated.is_empty() else key
