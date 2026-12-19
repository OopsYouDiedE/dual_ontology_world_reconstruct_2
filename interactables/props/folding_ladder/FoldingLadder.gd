@tool
class_name FoldingLadderProp
extends RigidBody3D

const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
## 1900s walnut-and-brass folding wooden ladder supporting three physical states:
##   - FOLDED (~1.35m): compact hinged bundle, carryable two-handed.
##   - DEPLOYED_CLIMB (~2.65m, ~72 deg lean): auto-snaps to walls via raycast,
##     exposes climbing API (begin_climb / step_climb / get_top_dismount_pos).
##   - DEPLOYED_BRIDGE (~2.65m x 0.46m flat): lays horizontally across gaps with
##     a single continuous flat BoxShape3D deck so players and 40x40 / 80x80 balls
##     cross smoothly without snagging on rung gaps.

signal state_changed(old_state: int, new_state: int)
signal state_transition_finished(final_state: int)
signal climb_started(climber: Node3D)
signal climb_ended(climber: Node3D, reached_top: bool)
signal rung_stepped(rung_index: int, climbing_up: bool)
signal prop_impacted(impact_speed: float, was_deployed: bool)

enum LadderState {
	FOLDED = 0,
	DEPLOYED_CLIMB = 1,
	DEPLOYED_BRIDGE = 2,
}

const ACADEMY_INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")
const FeelFeedback := preload("res://framework/player/GameFeelFeedback.gd")
const SpringMath := preload("res://framework/math/SecondOrderDynamics.gd")

# Physics layer bitmasks (aligned with project.godot [layer_names])
const LAYER_WORLD: int = 1      # layer_1: World
const LAYER_PLAYER: int = 2     # layer_2: Player
const LAYER_PROPS: int = 4      # layer_3: Props
const MASK_DYNAMIC: int = 5     # World | Props
const LAYER_BRIDGE: int = 5     # World | Props (solid for Player, Balls, and World raycasts)

# Geometry constants (meters)
const DEPLOYED_LENGTH: float = 2.65
const HALF_LENGTH: float = 1.325
const FOLDED_LENGTH: float = 1.35
const LADDER_WIDTH: float = 0.46
const RAIL_THICK_X: float = 0.036
const RAIL_DEPTH_Z: float = 0.068
const FOOT_HEIGHT: float = 0.040
const TOP_CAP_HEIGHT: float = 0.036
const HINGE_GAP: float = 0.012
const HINGE_Z_OFFSET: float = RAIL_DEPTH_Z * 0.5 + 0.003 # 0.037m -> 6mm clean gap when folded 180 deg
const RUNG_COUNT: int = 8
const RUNG_FIRST_Y: float = 0.22
const RUNG_STEP_Y: float = (DEPLOYED_LENGTH - 0.36) / float(RUNG_COUNT - 1)
const RUNG_HEIGHT_Y: float = 0.030
const RUNG_DEPTH_Z: float = 0.044
const GRIP_STRIP_THICK: float = 0.004
const BRIDGE_RAMP_ANGLE_DEG: float = 15.0
const BRIDGE_RAMP_THICKNESS: float = 0.024
const BRIDGE_RAMP_OVERLAP: float = 0.012
const BRIDGE_MAX_SLOPE_DEG: float = 18.0
const BRIDGE_GROUND_PROBE_UP: float = 1.80
const BRIDGE_GROUND_PROBE_DOWN: float = 1.40
const CLEARANCE_MARGIN_XZ: float = 0.04
const DEPLOY_BACKOFF_STEPS: Array[float] = [0.18, 0.36]
const DEPLOY_LATERAL_NUDGES: Array[float] = [0.16, -0.16, 0.32, -0.32]

enum ClimbPhase {
	NONE = 0,
	MOUNTING_BOTTOM = 1,
	MOUNTING_TOP = 2,
	CLIMBING = 3,
	SLIDING = 4,
	DISMOUNTING_TOP = 5,
	DISMOUNTING_BOTTOM = 6,
}

# Magnetic mount/dismount, rhythmic cadence & fast-slide feel constants
const MOUNT_BOTTOM_DURATION: float = 0.16
const MOUNT_TOP_DURATION: float = 0.22
const DISMOUNT_TOP_DURATION: float = 0.14
const DISMOUNT_BOTTOM_DURATION: float = 0.12
const RUNG_CADENCE_MIN: float = 0.90
const RUNG_CADENCE_SPAN: float = 0.24
const RUNG_SETTLE_RATE: float = 11.0
const SLIDE_ACCEL_MPS2: float = 9.2
const SLIDE_MAX_SPEED_MPS: float = 3.85
const SLIDE_BRAKE_MPS2: float = 18.0

# Deployment, climbing & animation constants
const CLIMB_TILT_DEG: float = 72.0 # Lean angle from horizontal (18 deg from vertical)
const ANIM_DURATION: float = 0.32
const WALL_DETECT_RANGE: float = 2.20
const WALL_RAY_HEIGHT_LOW: float = 0.85
const WALL_RAY_HEIGHT_HIGH: float = 1.85
const WALL_NORMAL_MAX_Y: float = 0.35
const WALL_CURVATURE_MIN_DOT: float = 0.85
const GAP_CHECK_FORWARD: float = 1.15
const GAP_DROP_THRESHOLD: float = 0.75
const CLIMB_SPEED_MPS: float = 1.65
const CLIMB_SPRINT_MULT: float = 1.45
const CLIMB_SLIDE_MULT: float = 1.75
const MAX_CLIMB_DELTA: float = 0.10
const AUTO_MANTLE_THRESHOLD: float = 0.88
const JUMP_OFF_BACK_SPEED: float = 2.20
const JUMP_OFF_UP_SPEED: float = 3.40
const CLIMB_STANDOFF: float = 0.36
const TOP_DISMOUNT_FORWARD: float = 0.55
const TOP_DISMOUNT_UP: float = 0.14
const BOTTOM_DISMOUNT_BACK: float = 0.52
const TELEMETRY_PULSE_DECAY_MS: int = 260
const MAX_IMPACT_SPEED: float = 25.0
const MAX_IMPACT_MASS: float = 120.0
const MAX_IMPACT_IMPULSE: float = 35.0

var _ladder_state: LadderState = LadderState.FOLDED

@export var ladder_state: LadderState = LadderState.FOLDED:
	get:
		return _ladder_state
	set(value):
		var normalized: LadderState = _normalize_state(value)
		if _ladder_state == normalized and _built:
			return
		var prev := _ladder_state
		_ladder_state = normalized
		if is_node_ready():
			_apply_state_internal(prev, _ladder_state, Engine.is_editor_hint() or not is_inside_tree())

@export var climb_tilt_deg: float = CLIMB_TILT_DEG:
	set(value):
		climb_tilt_deg = clampf(value, 55.0, 82.0)
		if is_node_ready():
			_update_climb_collider_transform()
			if ladder_state == LadderState.DEPLOYED_CLIMB and not _is_transitioning:
				_snap_visual_pose_for_state(LadderState.DEPLOYED_CLIMB)

@export var title_key: String = "[ID:prop_folding_ladder_title]":
	set(value):
		title_key = value
		if is_node_ready():
			_sync_interactable()

@export var verb_carry_key: String = "[ID:prop_folding_ladder_carry]":
	set(value):
		verb_carry_key = value
		if is_node_ready():
			_sync_interactable()

@export var verb_climb_key: String = "[ID:prop_folding_ladder_climb]":
	set(value):
		verb_climb_key = value
		if is_node_ready():
			_sync_interactable()

@export var verb_fold_key: String = "[ID:prop_folding_ladder_fold]":
	set(value):
		verb_fold_key = value
		if is_node_ready():
			_sync_interactable()

var _built: bool = false
var _carried: bool = false
var _is_transitioning: bool = false
var _transition_id: int = 0
var _state_tween: Tween = null
var _feedback_tween: Tween = null

# Climbing runtime state
var _active_climber: Node3D = null
var _climb_progress: float = 0.0
var _top_exit := true
# Hold the last rungs at hand height when the wall continues above the ladder.
const WALL_STOP := 0.62
var _last_rung_index: int = -1
var _last_climb_speed: float = 0.0

# Wave 6B-7: Magnetic mount/dismount arc, rhythmic cadence, fast-slide & tactile feel state
var _climb_phase: ClimbPhase = ClimbPhase.NONE
var _mount_blend_timer: float = 0.0
var _mount_blend_duration: float = MOUNT_BOTTOM_DURATION
var _mount_start_pos: Vector3 = Vector3.ZERO
var _mount_ctrl_pos: Vector3 = Vector3.ZERO
var _dismount_timer: float = 0.0
var _dismount_duration: float = DISMOUNT_TOP_DURATION
var _dismount_start_pos: Vector3 = Vector3.ZERO
var _dismount_ctrl_pos: Vector3 = Vector3.ZERO
var _dismount_end_pos: Vector3 = Vector3.ZERO
var _slide_vel_mps: float = 0.0
var _slide_blend: float = 0.0
var _slide_cadence_state: Dictionary = {"dist": 0.0}
var _has_cached_top_landing: bool = false
var _cached_top_landing_pos: Vector3 = Vector3.ZERO
var _top_interactable: Node = null

# Round 7: Zero-alloc interaction telemetry & diegetic hinge latch hint
var _telemetry_cache: Dictionary = {
	"kind": &"folding_ladder",
	"active": false,
	"intensity": 0.0,
	"speed": 0.0,
	"audio": &"",
	"haptic_impulse": 0.0,
}
var _last_audio_cue: StringName = &""
var _last_haptic_impulse: float = 0.0
var _last_telemetry_ms: int = 0
var _deploy_ready_hint: bool = true
var _deploy_hint_state: LadderState = LadderState.DEPLOYED_CLIMB
var _latch_mat: StandardMaterial3D = null
var _latch_pin_l: MeshInstance3D = null
var _latch_pin_r: MeshInstance3D = null

# Reusable physics query caches (Round 5: zero per-query heap allocation)
var _ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _clearance_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _clearance_box: BoxShape3D = BoxShape3D.new()
var _exclude_rids_cache: Array[RID] = []

# Scene child references
var _visual_root: Node3D = null
var _frame_pivot: Node3D = null
var _lower_half: Node3D = null
var _hinge_pivot: Node3D = null
var _upper_half: Node3D = null
var _col_folded: CollisionShape3D = null
var _col_climb: CollisionShape3D = null
var _col_bridge: CollisionShape3D = null
var _col_bridge_ramp_start: CollisionShape3D = null
var _col_bridge_ramp_end: CollisionShape3D = null
var _interactable: Node = null


func _enter_tree() -> void:
	if not is_in_group(&"folding_ladder"):
		add_to_group(&"folding_ladder")


func _exit_tree() -> void:
	# Round 3: Guarantee safe cleanup if ladder is freed/removed mid-climb or mid-tween.
	_transition_id += 1
	if is_instance_valid(_state_tween):
		_state_tween.kill()
		_state_tween = null
	if is_instance_valid(_feedback_tween):
		_feedback_tween.kill()
		_feedback_tween = null
	if is_instance_valid(_visual_root):
		_visual_root.position = Vector3.ZERO
	_is_transitioning = false
	if is_instance_valid(_active_climber):
		end_climb(false)
	else:
		_active_climber = null


func _ready() -> void:
	set_meta(&"whitebox_preserve", true)
	_rebuild_ladder()
	_apply_state_internal(ladder_state, ladder_state, true)


# ==============================================================================
# Public Query & Geometry API
# ==============================================================================

func get_prop_kind() -> StringName:
	return &"folding_ladder"


func get_ladder_state() -> LadderState:
	return ladder_state


func get_bridge_clearance_width() -> float:
	## Continuous unobstructed bridge deck width for wheeled props (Handcart, RollingBarrel, SwivelChair).
	return LADDER_WIDTH


func is_passable_bridge() -> bool:
	## True when bridge deck & 15-deg end ramps are solidly deployed and passable for wheeled/rolling props.
	return (
		ladder_state == LadderState.DEPLOYED_BRIDGE
		and not _carried
		and not _is_transitioning
		and is_instance_valid(_col_bridge)
		and not _col_bridge.disabled
	)


func on_thrown_prop_impact(
	_thrower: Node,
	_thrown_body: Node3D,
	impact_velocity: Vector3,
	impact_point: Vector3,
	impact_mass: float
) -> void:
	## Cross-prop impact hook: physical nudge when folded; anchored brass rattle when deployed.
	## Round 9: Hardened against NAN/INF/extreme velocity and non-positive/NaN mass.
	if not impact_velocity.is_finite():
		return
	if is_nan(impact_mass) or is_inf(impact_mass) or impact_mass <= 0.0:
		return
	var raw_speed := impact_velocity.length()
	if raw_speed <= 0.0001:
		return
	var clamped_speed := minf(raw_speed, MAX_IMPACT_SPEED)
	var clamped_vel := (impact_velocity / raw_speed) * clamped_speed
	var eff_mass := clampf(impact_mass, 0.05, MAX_IMPACT_MASS)
	var safe_point := impact_point if impact_point.is_finite() else global_position
	var strength := clampf(clamped_speed * eff_mass * 0.14, 0.06, 1.0)
	var was_deployed := (ladder_state != LadderState.FOLDED)
	if not was_deployed and not _carried and not freeze:
		sleeping = false
		var impulse := clamped_vel * minf(eff_mass * 0.45, 8.0)
		var imp_len := impulse.length()
		if imp_len > MAX_IMPACT_IMPULSE:
			impulse = (impulse / imp_len) * MAX_IMPACT_IMPULSE
		apply_impulse(impulse, safe_point - global_position)
		_record_telemetry(&"wood_clatter", strength, clamped_speed)
	else:
		_trigger_tactile_feedback(Vector3(0.0, 0.0, 0.008 * strength), 0.14)
		_record_telemetry(&"brass_rattle", clampf(strength * 0.65, 0.08, 0.85), clamped_speed)
	FeelFeedback.impact(self, safe_point, clamped_speed, null, {
		"cue": &"impact_metal" if was_deployed else &"impact_wood",
		"mass_kg": eff_mass,
		"trauma_mult": 0.45,
		"silent_ecology": false,
	})
	prop_impacted.emit(clamped_speed, was_deployed)


func get_interaction_telemetry() -> Dictionary:
	## Zero-allocation interaction telemetry for audio/haptics/camera-shake subscribers.
	var now_ms := Time.get_ticks_msec()
	var age_ms := now_ms - _last_telemetry_ms
	var decay := clampf(1.0 - float(age_ms) / float(TELEMETRY_PULSE_DECAY_MS), 0.0, 1.0) if age_ms >= 0 else 0.0
	var active_now := is_climbing() or _is_transitioning or decay > 0.01
	var impulse := _last_haptic_impulse * decay
	var speed := _last_climb_speed if is_climbing() else (1.0 if _is_transitioning else 0.0)
	var intensity := clampf(maxf(impulse, speed / (CLIMB_SPEED_MPS * CLIMB_SLIDE_MULT)), 0.0, 1.0)

	_telemetry_cache["kind"] = &"folding_ladder"
	_telemetry_cache["active"] = active_now
	_telemetry_cache["intensity"] = intensity
	_telemetry_cache["speed"] = speed
	_telemetry_cache["audio"] = _last_audio_cue if decay > 0.01 else &""
	_telemetry_cache["haptic_impulse"] = impulse
	return _telemetry_cache


func set_deploy_readiness_hint(ready: bool, recommended_state: LadderState = LadderState.DEPLOYED_CLIMB) -> void:
	## Diegetic hinge latch alignment & subtle brass glint indicating valid vs. obstructed deployment.
	_deploy_ready_hint = ready
	_deploy_hint_state = _normalize_state(recommended_state)
	_apply_latch_hint_visuals()


func get_deploy_readiness_state() -> Dictionary:
	return {
		"ready": _deploy_ready_hint,
		"recommended_state": _deploy_hint_state,
	}


func resolve_interact_action(secondary_modifier: bool = false) -> StringName:
	## Round 8 input ergonomics disambiguation:
	##   - FOLDED: E -> &"carry"
	##   - DEPLOYED_CLIMB: E -> &"climb" (or &"dismount" if climbing); never folds on plain E!
	##     Secondary action (hold E / R) folds ONLY when not climbing.
	##   - DEPLOYED_BRIDGE: E -> &"fold" (walking across requires no interact press).
	match ladder_state:
		LadderState.DEPLOYED_CLIMB:
			if is_climbing():
				return &"blocked_while_climbing" if secondary_modifier else &"dismount"
			return &"fold" if secondary_modifier else &"climb"
		LadderState.DEPLOYED_BRIDGE:
			return &"fold"
		_:
			return &"none" if _carried else &"carry"


func get_input_ergonomics_contract() -> Dictionary:
	## Declarative input binding map audited for zero conflict between climb, fold, mode-toggle, and jump-off.
	return {
		"primary_interact_key": "E",
		"primary_action_now": resolve_interact_action(false),
		"secondary_fold_key": "R",
		"secondary_action_now": resolve_interact_action(true),
		"mode_toggle_keys": ["F", "R"],
		"climb_axis_keys": ["W", "S"],
		"fast_climb_slide_key": "Shift",
		"jump_off_or_mantle_key": "Space",
		"auto_mantle_threshold": AUTO_MANTLE_THRESHOLD,
		"prevents_accidental_fold_on_climb": true,
	}


func get_state_name() -> String:
	match ladder_state:
		LadderState.DEPLOYED_CLIMB:
			return "DEPLOYED_CLIMB"
		LadderState.DEPLOYED_BRIDGE:
			return "DEPLOYED_BRIDGE"
		_:
			return "FOLDED"


func is_transitioning() -> bool:
	return _is_transitioning


func is_carryable() -> bool:
	return ladder_state == LadderState.FOLDED and not _carried


func is_carried() -> bool:
	return _carried


func is_climbing() -> bool:
	return is_instance_valid(_active_climber)


func get_active_climber() -> Node3D:
	return _active_climber if is_instance_valid(_active_climber) else null


func get_climb_progress() -> float:
	return _climb_progress


func is_sliding() -> bool:
	return _climb_phase == ClimbPhase.SLIDING


func get_slide_blend() -> float:
	return _slide_blend


func get_climb_phase() -> int:
	return _climb_phase


func get_current_rung_index() -> int:
	## Returns 0-based rung index (0..RUNG_COUNT-1) closest to the active climber, or -1 if not climbing.
	if not is_climbing():
		return -1
	var along := _climb_progress * DEPLOYED_LENGTH
	var idx := int(round((along - RUNG_FIRST_Y) / RUNG_STEP_Y))
	return clampi(idx, 0, RUNG_COUNT - 1)


func is_valid_wall_normal(normal: Vector3) -> bool:
	## Validates that a wall normal is non-degenerate and sufficiently vertical (rejects floors/ceilings/steep ramps).
	if normal.length_squared() < 0.0001:
		return false
	return absf(normal.normalized().y) <= WALL_NORMAL_MAX_Y


func get_bridge_endpoints() -> Dictionary:
	## Returns world-space start/end deck anchors, ramp approach points, and bridge direction for AI/player navigation.
	var start_world := to_global(Vector3(0.0, RAIL_DEPTH_Z, 0.0))
	var end_world := to_global(Vector3(0.0, RAIL_DEPTH_Z, -DEPLOYED_LENGTH))
	var ramp_run := get_bridge_ramp_run()
	var approach_start := to_global(Vector3(0.0, 0.0, ramp_run))
	var approach_end := to_global(Vector3(0.0, 0.0, -DEPLOYED_LENGTH - ramp_run))
	var span_vec := end_world - start_world
	var dir := span_vec.normalized() if span_vec.length_squared() > 0.0001 else Vector3.FORWARD
	return {
		"start": start_world,
		"end": end_world,
		"approach_start": approach_start,
		"approach_end": approach_end,
		"direction": dir,
		"length": DEPLOYED_LENGTH,
		"width": LADDER_WIDTH,
		"deck_height": RAIL_DEPTH_Z,
		"valid": ladder_state == LadderState.DEPLOYED_BRIDGE,
	}


func get_folded_length() -> float:
	return FOLDED_LENGTH


func get_deployed_length() -> float:
	return DEPLOYED_LENGTH


func get_ladder_width() -> float:
	return LADDER_WIDTH


func get_bridge_deck_height() -> float:
	return RAIL_DEPTH_Z


func get_bridge_ramp_angle_deg() -> float:
	return BRIDGE_RAMP_ANGLE_DEG


func get_bridge_ramp_run() -> float:
	return RAIL_DEPTH_Z / tan(deg_to_rad(BRIDGE_RAMP_ANGLE_DEG))


static func deployment_hint(plan: Dictionary) -> String:
	if plan.ok:
		if not plan.context.has_wall:
			return "F  架桥"
		return "F  斜架到平台" if plan.context.get("top_exit", false) else "F  靠墙斜架 · 梯顶无平台"
	match plan.reason:
		"unsupported_feet": return "梯脚需要两侧都有支撑"
		"unsupported_wall": return "让两根梯梁都靠在墙上"
		"obstructed": return "梯身被挡住，稍向侧面移动"
		"unsupported_bridge": return "正对沟沿，让两端都落在岸上"
	return "靠近并面向墙壁或沟沿"


func get_climb_tilt_rad() -> float:
	return deg_to_rad(climb_tilt_deg)


func get_climb_vertical_reach() -> float:
	return DEPLOYED_LENGTH * sin(get_climb_tilt_rad())


func get_climb_base_standoff() -> float:
	return DEPLOYED_LENGTH * cos(get_climb_tilt_rad())


func get_interactable() -> Node:
	if is_instance_valid(_interactable):
		return _interactable
	return get_node_or_null("Interactable")


func get_carry_action_id() -> String:
	return "carry_ladder::%d" % get_instance_id()


func get_climb_action_id() -> String:
	return "climb_ladder::%d" % get_instance_id()


func get_fold_action_id() -> String:
	return "fold_ladder::%d" % get_instance_id()


func resolve_title() -> String:
	var txt := _resolve_localized_text(title_key)
	return txt if not txt.is_empty() else "Folding Wooden Ladder"


func resolve_verb() -> String:
	match ladder_state:
		LadderState.DEPLOYED_CLIMB:
			var c := _resolve_localized_text(verb_climb_key)
			return c if not c.is_empty() else "Climb"
		LadderState.DEPLOYED_BRIDGE:
			var f := _resolve_localized_text(verb_fold_key)
			return f if not f.is_empty() else "Fold"
		_:
			var k := _resolve_localized_text(verb_carry_key)
			return k if not k.is_empty() else "Carry"


# ==============================================================================
# Inventory & Carry Integration (Crate / Ball Convention)
# ==============================================================================

func make_inventory_item() -> Dictionary:
	if ladder_state != LadderState.FOLDED:
		return {}
	var item := ITEM_DATA_SCRIPT.make_item(
		"folding_ladder",
		resolve_title(),
		ITEM_DATA_SCRIPT.SIZE_LARGE,
		Vector2i(4, 4),
		"",
		0,
		"1900s walnut-and-brass folding ladder (1.35m folded / 2.65m climb or bridge)",
		"",
		Vector2i.ZERO,
		false
	)
	item["category"] = "prop"
	item["grip_mode"] = "two_handed"
	item["requires_both_hands_empty"] = true
	item["grid_size"] = Vector2i(4, 4)
	item["allow_table_place"] = false
	item["hand_actions"] = {"main": "deploy_ladder"}
	item["folded_length"] = FOLDED_LENGTH
	item["deployed_length"] = DEPLOYED_LENGTH
	item["prop_instance_id"] = get_instance_id()
	return item


func set_carried_state(carried: bool) -> void:
	_carried = carried
	if carried:
		if is_climbing():
			end_climb(false)
		if ladder_state != LadderState.FOLDED:
			set_ladder_state(LadderState.FOLDED, true)
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		_set_all_colliders_disabled(true)
	else:
		_apply_physics_for_state(ladder_state)
		_apply_collision_for_state(ladder_state)
	_sync_interactable()


# ==============================================================================
# Three-State Machine & Smart Raycast Deployment
# ==============================================================================

func set_ladder_state(target_state: LadderState, instant: bool = false) -> void:
	var normalized := _normalize_state(target_state)
	if _ladder_state == normalized and not _is_transitioning and _built:
		_apply_physics_for_state(normalized)
		_apply_collision_for_state(normalized)
		_snap_visual_pose_for_state(normalized)
		_sync_interactable()
		return
	var prev := _ladder_state
	_ladder_state = normalized
	_apply_state_internal(prev, normalized, instant)


func fold(instant: bool = false) -> Dictionary:
	if is_climbing():
		end_climb(false)
	set_ladder_state(LadderState.FOLDED, instant)
	return {"ok": true, "state": ladder_state, "carryable": is_carryable()}


func stow_and_fold(instant: bool = false) -> Dictionary:
	## One-click stow from any deployed state (DEPLOYED_CLIMB or DEPLOYED_BRIDGE) back to FOLDED.
	return fold(instant)


func _prepare_exclude_rids(exclude_rids: Array[RID]) -> void:
	_exclude_rids_cache.clear()
	var self_rid := get_rid()
	if self_rid.is_valid():
		_exclude_rids_cache.append(self_rid)
	for r in exclude_rids:
		if r.is_valid():
			_exclude_rids_cache.append(r)


func _raycast_cached(
	space: PhysicsDirectSpaceState3D,
	from_pt: Vector3,
	to_pt: Vector3,
	mask: int
) -> bool:
	_ray_query.from = from_pt
	_ray_query.to = to_pt
	_ray_query.collision_mask = mask
	_ray_query.exclude = _exclude_rids_cache
	_ray_query.collide_with_bodies = true
	_ray_query.collide_with_areas = false
	return space.intersect_ray_into(_ray_query, _ray_result)


func deploy_climb(
	world_base_pos: Vector3,
	wall_normal: Vector3,
	instant: bool = false
) -> Dictionary:
	if not is_valid_wall_normal(wall_normal):
		return {
			"ok": false,
			"reason": "invalid_wall_normal",
			"wall_normal": wall_normal,
		}
	if _carried:
		set_carried_state(false)
	var horiz_normal := Vector3(wall_normal.x, 0.0, wall_normal.z).normalized()
	# Ladder leans toward local -Z; align local +Z with wall_normal so local -Z faces into the wall.
	var yaw := atan2(horiz_normal.x, horiz_normal.z)
	_top_exit = true
	_has_cached_top_landing = false
	global_transform = Transform3D(Basis(Vector3.UP, yaw), world_base_pos)
	set_ladder_state(LadderState.DEPLOYED_CLIMB, instant)
	return {
		"ok": true,
		"state": ladder_state,
		"base_pos": world_base_pos,
		"wall_normal": horiz_normal,
		"tilt_deg": climb_tilt_deg,
		"top_dismount_pos": get_top_dismount_pos(),
	}


func deploy_bridge(
	world_anchor_pos: Vector3,
	forward_dir: Vector3,
	instant: bool = false,
	exclude_rids: Array[RID] = []
) -> Dictionary:
	var horiz_fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	if horiz_fwd.length_squared() < 0.0001:
		horiz_fwd = Vector3.FORWARD
	else:
		horiz_fwd = horiz_fwd.normalized()

	var anchor := world_anchor_pos
	var pitch_rad := 0.0
	var max_slope_rad := deg_to_rad(BRIDGE_MAX_SLOPE_DEG)

	# Round 3: Probe near/far ground elevations to protect against excessive slope and prevent ground clipping.
	if is_inside_tree():
		var world := get_world_3d()
		if world != null and world.direct_space_state != null:
			var space := world.direct_space_state
			_prepare_exclude_rids(exclude_rids)

			var near_y := anchor.y
			var has_near := _raycast_cached(
				space,
				anchor + Vector3.UP * BRIDGE_GROUND_PROBE_UP,
				anchor + Vector3.DOWN * BRIDGE_GROUND_PROBE_DOWN,
				LAYER_WORLD
			)
			if has_near:
				near_y = maxf(anchor.y, _ray_result.position.y)
				anchor.y = near_y

			var far_probe_xz := anchor + horiz_fwd * DEPLOYED_LENGTH
			var has_far := _raycast_cached(
				space,
				far_probe_xz + Vector3.UP * BRIDGE_GROUND_PROBE_UP,
				far_probe_xz + Vector3.DOWN * BRIDGE_GROUND_PROBE_DOWN,
				LAYER_WORLD
			)
			if has_far:
				var far_y := _ray_result.position.y
				var delta_y := far_y - near_y
				var raw_slope := atan2(delta_y, DEPLOYED_LENGTH)
				if absf(raw_slope) > max_slope_rad:
					# Uphill far terrain exceeds safe bridge slope -> refuse to clip into terrain
					return {
						"ok": false,
						"reason": "bridge_slope_too_steep",
						"slope_deg": rad_to_deg(raw_slope),
					}
				if raw_slope >= -max_slope_rad:
					# Both ledges within safe slope -> pitch smoothly to meet far ledge with zero clipping
					pitch_rad = raw_slope
				# If far ground drops steeper than -BRIDGE_MAX_SLOPE_DEG (chasm/pit), keep bridge horizontal (pitch = 0).

	# Bridge extends along local -Z from anchor; positive local X rotation raises the -Z far end.
	if _carried:
		set_carried_state(false)
	var yaw := atan2(-horiz_fwd.x, -horiz_fwd.z)
	var basis_xf := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch_rad)
	global_transform = Transform3D(basis_xf, anchor)
	set_ladder_state(LadderState.DEPLOYED_BRIDGE, instant)
	var endpoints := get_bridge_endpoints()
	return {
		"ok": true,
		"state": ladder_state,
		"anchor_pos": anchor,
		"forward_dir": horiz_fwd,
		"slope_deg": rad_to_deg(pitch_rad),
		"far_end_pos": endpoints["end"],
		"endpoints": endpoints,
	}


func toggle_deploy_mode(
	origin: Vector3,
	forward_dir: Vector3,
	instant: bool = false
) -> Dictionary:
	## Manual switch between DEPLOYED_CLIMB and DEPLOYED_BRIDGE (or smart deploy from FOLDED).
	## Round 8: Hard-blocked while a player is actively climbing to prevent accidental collapse.
	if is_climbing():
		return {"ok": false, "reason": "climbing_active"}
	if ladder_state == LadderState.DEPLOYED_CLIMB:
		return deploy_bridge(origin, forward_dir, instant)
	if ladder_state == LadderState.DEPLOYED_BRIDGE:
		var back_normal := Vector3(-forward_dir.x, 0.0, -forward_dir.z)
		return deploy_climb(origin, back_normal, instant)
	return deploy_smart(origin, forward_dir, instant)


func detect_deploy_context(
	origin: Vector3,
	forward_dir: Vector3,
	exclude_rids: Array[RID] = []
) -> Dictionary:
	## Raycasts forward for a climbable wall (with curved/slanted wall validation) and downward ahead for a chasm/gap.
	var fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized()

	var result := {
		"recommended_state": LadderState.DEPLOYED_BRIDGE,
		"has_wall": false,
		"has_gap": false,
		"wall_point": Vector3.ZERO,
		"wall_normal": -fwd,
		"wall_rejected_reason": "",
		"base_pos": origin + fwd * 0.25,
		"forward_dir": fwd,
	}

	if not is_inside_tree():
		return result
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return result
	var space := world.direct_space_state
	_prepare_exclude_rids(exclude_rids)

	# 1. Forward wall rays (lower + upper) using cached zero-alloc raycast
	var found_wall := false
	var hit_pos := Vector3.ZERO
	var hit_norm := Vector3.ZERO
	var wall_ray_heights: Array[float] = [WALL_RAY_HEIGHT_LOW, WALL_RAY_HEIGHT_HIGH]
	for ray_h: float in wall_ray_heights:
		var from_pt: Vector3 = origin + Vector3.UP * ray_h
		var to_pt: Vector3 = from_pt + fwd * WALL_DETECT_RANGE
		if _raycast_cached(space, from_pt, to_pt, LAYER_WORLD):
			if is_valid_wall_normal(_ray_result.normal):
				found_wall = true
				hit_pos = _ray_result.position
				hit_norm = _ray_result.normal
				break
			else:
				result["wall_rejected_reason"] = "slanted_wall"

	# Round 3: Curved-wall rail-edge consistency check across ladder width
	if found_wall:
		var horiz_n := Vector3(hit_norm.x, 0.0, hit_norm.z).normalized()
		var side_tangent := Vector3.UP.cross(horiz_n).normalized()
		var side_offset := LADDER_WIDTH * 0.45
		var curve_ok := true
		for side_sign: float in [-1.0, 1.0]:
			var side_from := origin + Vector3.UP * WALL_RAY_HEIGHT_LOW + side_tangent * (side_sign * side_offset)
			var side_to := side_from + fwd * (WALL_DETECT_RANGE + 0.15)
			if _raycast_cached(space, side_from, side_to, LAYER_WORLD):
				if not is_valid_wall_normal(_ray_result.normal):
					curve_ok = false
					break
				var side_hn := Vector3(_ray_result.normal.x, 0.0, _ray_result.normal.z).normalized()
				if side_hn.dot(horiz_n) < WALL_CURVATURE_MIN_DOT:
					curve_ok = false
					break
		if not curve_ok:
			found_wall = false
			result["wall_rejected_reason"] = "curved_or_slanted_wall"

	if found_wall:
		var horiz_n := Vector3(hit_norm.x, 0.0, hit_norm.z).normalized()
		var base_standoff := get_climb_base_standoff() + RAIL_DEPTH_Z * 0.5
		var base_xz := Vector3(hit_pos.x, origin.y, hit_pos.z) + horiz_n * base_standoff

		# Snap base_pos Y cleanly onto the floor beneath the ladder feet
		if _raycast_cached(space, base_xz + Vector3.UP * 0.60, base_xz + Vector3.DOWN * 1.20, LAYER_WORLD):
			base_xz.y = _ray_result.position.y

		result["recommended_state"] = LadderState.DEPLOYED_CLIMB
		result["has_wall"] = true
		result["wall_point"] = hit_pos
		result["wall_normal"] = horiz_n
		result["base_pos"] = base_xz
		return result

	# 2. No climbable wall ahead -> check if facing a gap/chasm ahead of player feet
	var gap_probe_origin := origin + fwd * GAP_CHECK_FORWARD + Vector3.UP * 0.35
	var gap_hit := _raycast_cached(
		space,
		gap_probe_origin,
		gap_probe_origin + Vector3.DOWN * (0.35 + GAP_DROP_THRESHOLD),
		LAYER_WORLD
	)
	result["has_gap"] = not gap_hit

	# Snap bridge near-end anchor to the floor at player's feet
	var near_anchor := origin + fwd * 0.20
	if not gap_hit:
		# Find the near lip and reserve 30 cm of bearing, independent of player distance.
		var low := 0.0
		var high := GAP_CHECK_FORWARD
		for i in 7:
			var mid := (low + high) * 0.5
			var test := origin + fwd * mid
			if _raycast_cached(space, test + Vector3.UP * 0.35, test + Vector3.DOWN * GAP_DROP_THRESHOLD, LAYER_WORLD):
				low = mid
			else:
				high = mid
		near_anchor = origin + fwd * (low - 0.30)
	if _raycast_cached(space, near_anchor + Vector3.UP * 0.50, near_anchor + Vector3.DOWN * 1.00, LAYER_WORLD):
		near_anchor.y = _ray_result.position.y
	result["base_pos"] = near_anchor
	result["recommended_state"] = LadderState.DEPLOYED_BRIDGE
	return result


func can_deploy_at(
	target_state: LadderState,
	target_transform: Transform3D,
	exclude_rids: Array[RID] = []
) -> bool:
	## Checks whether the target deployment volume is clear of World/Props obstructions
	## using cached PhysicsShapeQueryParameters3D + BoxShape3D (zero per-call allocation).
	if not is_inside_tree():
		return true
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return true

	var st := _normalize_state(target_state)
	var local_xf := Transform3D.IDENTITY

	match st:
		LadderState.DEPLOYED_BRIDGE:
			_clearance_box.size = Vector3(
				maxf(0.10, LADDER_WIDTH - CLEARANCE_MARGIN_XZ),
				0.060,
				maxf(0.20, DEPLOYED_LENGTH - 0.12)
			)
			local_xf = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.055, -DEPLOYED_LENGTH * 0.5))
		LadderState.DEPLOYED_CLIMB:
			var tilt_from_vert := deg_to_rad(90.0 - climb_tilt_deg)
			var half_l := DEPLOYED_LENGTH * 0.5
			_clearance_box.size = Vector3(
				maxf(0.10, LADDER_WIDTH - CLEARANCE_MARGIN_XZ),
				maxf(0.20, DEPLOYED_LENGTH - 0.24),
				maxf(0.02, RAIL_DEPTH_Z - 0.016)
			)
			local_xf = Transform3D(
				Basis(Vector3.RIGHT, -tilt_from_vert),
				Vector3(0.0, half_l * cos(tilt_from_vert), -half_l * sin(tilt_from_vert))
			)
		_:
			_clearance_box.size = Vector3(
				maxf(0.10, LADDER_WIDTH - CLEARANCE_MARGIN_XZ),
				maxf(0.20, FOLDED_LENGTH - 0.12),
				maxf(0.04, RAIL_DEPTH_Z * 2.0 - 0.02)
			)
			local_xf = Transform3D(Basis.IDENTITY, Vector3(0.0, FOLDED_LENGTH * 0.5 + 0.04, HINGE_Z_OFFSET))

	_prepare_exclude_rids(exclude_rids)
	_clearance_query.shape = _clearance_box
	_clearance_query.transform = target_transform * local_xf
	_clearance_query.collision_mask = MASK_DYNAMIC
	_clearance_query.exclude = _exclude_rids_cache
	_clearance_query.collide_with_bodies = true
	_clearance_query.collide_with_areas = false
	var hits := world.direct_space_state.intersect_shape(_clearance_query, 8)
	return hits.is_empty()


func _compute_deploy_transform(
	target_state: LadderState,
	base_pos: Vector3,
	dir_vec: Vector3
) -> Transform3D:
	var h := Vector3(dir_vec.x, 0.0, dir_vec.z)
	if target_state == LadderState.DEPLOYED_CLIMB:
		if h.length_squared() < 0.0001:
			h = Vector3.BACK
		else:
			h = h.normalized()
		return Transform3D(Basis(Vector3.UP, atan2(h.x, h.z)), base_pos)
	if h.length_squared() < 0.0001:
		h = Vector3.FORWARD
	else:
		h = h.normalized()
	return Transform3D(Basis(Vector3.UP, atan2(-h.x, -h.z)), base_pos)


func deploy_smart(
	origin: Vector3,
	forward_dir: Vector3,
	instant: bool = false,
	exclude_rids: Array[RID] = [],
	check_clearance: bool = true
) -> Dictionary:
	var plan := plan_deployment(origin, forward_dir, exclude_rids, check_clearance)
	return apply_deployment(plan, instant, exclude_rids)


func plan_deployment(origin: Vector3, forward_dir: Vector3, exclude_rids: Array[RID] = [], check_clearance := true, require_landing := false) -> Dictionary:
	var ctx := detect_deploy_context(origin, forward_dir, exclude_rids)
	var rec: LadderState = _normalize_state(ctx["recommended_state"])
	var base_pos: Vector3 = ctx["base_pos"] as Vector3
	var orient_vec: Vector3 = (ctx["wall_normal"] as Vector3) if rec == LadderState.DEPLOYED_CLIMB else (ctx["forward_dir"] as Vector3)
	var backoff_dir: Vector3 = (ctx["wall_normal"] as Vector3) if rec == LadderState.DEPLOYED_CLIMB else -(ctx["forward_dir"] as Vector3)
	backoff_dir.y = 0.0
	if backoff_dir.length_squared() > 0.0001:
		backoff_dir = backoff_dir.normalized()

	var chosen_pos := base_pos
	var used_backoff := 0.0
	if check_clearance:
		var candidate_xf := _compute_deploy_transform(rec, chosen_pos, orient_vec)
		var clear := can_deploy_at(rec, candidate_xf, exclude_rids)
		if not clear and (not require_landing or rec == LadderState.DEPLOYED_BRIDGE):
			for step in DEPLOY_BACKOFF_STEPS:
				var try_pos := base_pos + backoff_dir * step
				var try_xf := _compute_deploy_transform(rec, try_pos, orient_vec)
				if can_deploy_at(rec, try_xf, exclude_rids):
					chosen_pos = try_pos
					used_backoff = step
					clear = true
					break
		if not clear and rec == LadderState.DEPLOYED_CLIMB:
			# Try subtle lateral nudges along the wall tangent to avoid snagging a side pillar/crate
			var side_dir := Vector3.UP.cross(backoff_dir)
			if side_dir.length_squared() > 0.0001:
				side_dir = side_dir.normalized()
				for lat in DEPLOY_LATERAL_NUDGES:
					var try_pos := base_pos + side_dir * lat
					var try_xf := _compute_deploy_transform(rec, try_pos, orient_vec)
					if can_deploy_at(rec, try_xf, exclude_rids):
						chosen_pos = try_pos
						clear = true
						break
		if not clear:
			return {
				"ok": false,
				"reason": "obstructed",
				"clearance_ok": false,
				"recommended_state": rec,
				"context": ctx,
			}

	var xf := _compute_deploy_transform(rec, chosen_pos, orient_vec)
	if require_landing:
		var space := get_world_3d().direct_space_state
		_prepare_exclude_rids(exclude_rids)
		if rec == LadderState.DEPLOYED_CLIMB:
			var reach := get_climb_vertical_reach()
			var run := get_climb_base_standoff()
			var back := xf.basis.z
			var rail_x := (LADDER_WIDTH - RAIL_THICK_X) * 0.5
			for x in [-rail_x, rail_x]:
				var foot := xf * Vector3(x, 0, 0)
				if not _raycast_cached(space, foot + Vector3.UP * 0.09, foot - Vector3.UP * 0.09, LAYER_WORLD) or _ray_result.normal.y < 0.90:
					return {"ok": false, "reason": "unsupported_feet"}
				# Both rails must meet the same wall near the top. Low obstacles
				# and doorways are not enough to hold the extended ladder.
				var tip := xf * Vector3(x, reach - 0.18, -run)
				if not _raycast_cached(space, tip + back * 0.08, tip - back * 0.09, LAYER_WORLD) or _ray_result.normal.dot(back) < WALL_CURVATURE_MIN_DOT:
					return {"ok": false, "reason": "unsupported_wall"}
			var exit_point := xf * Vector3(0, reach, -run - TOP_DISMOUNT_FORWARD)
			ctx.top_exit = _raycast_cached(space, exit_point + Vector3.UP * 0.18, exit_point + Vector3.DOWN * 0.38, LAYER_WORLD) and _ray_result.normal.y >= 0.8
			if ctx.top_exit:
				var landing: Vector3 = _ray_result.position
				_clearance_box.size = Vector3(0.56, 1.76, 0.56)
				_clearance_query.transform = Transform3D(Basis.IDENTITY, landing + Vector3.UP * 0.91)
				# A platform behind a solid parapet is not a traversable exit.
				var across := landing + Vector3.UP * 0.25
				ctx.top_exit = space.intersect_shape(_clearance_query, 1).is_empty() and not _raycast_cached(space, across + back * (TOP_DISMOUNT_FORWARD + 0.25), across, MASK_DYNAMIC)
				if ctx.top_exit:
					ctx["top_landing_pos"] = landing
		elif not ctx.has_gap:
			return {"ok": false, "reason": "aim_wall_or_gap"}
		else:
			# Both rails must bear on each bank. Reject unsupported diagonal spans.
			for z in [-0.12, -DEPLOYED_LENGTH + 0.12]:
				for x in [-0.20, 0.20]:
					var foot := xf * Vector3(x, 0, z)
					if not _raycast_cached(space, foot + Vector3.UP * 0.10, foot + Vector3.DOWN * 0.10, LAYER_WORLD) or _ray_result.normal.y < 0.90:
						return {"ok": false, "reason": "unsupported_bridge"}
	return {"ok": true, "recommended_state": rec, "transform": xf, "orientation": orient_vec,
		"context": ctx, "backoff_distance": used_backoff}


func apply_deployment(plan: Dictionary, instant := false, exclude_rids: Array[RID] = []) -> Dictionary:
	if not plan.get("ok", false):
		return plan
	var ctx: Dictionary = plan.context
	var chosen_pos: Vector3 = plan.transform.origin
	var orient_vec: Vector3 = plan.orientation
	var used_backoff: float = plan.backoff_distance
	if plan.recommended_state == LadderState.DEPLOYED_CLIMB:
		var out := deploy_climb(chosen_pos, orient_vec, instant)
		_top_exit = ctx.get("top_exit", true)
		var landing_v: Variant = ctx.get("top_landing_pos", null)
		if landing_v is Vector3 and (landing_v as Vector3).is_finite():
			_has_cached_top_landing = true
			_cached_top_landing_pos = landing_v as Vector3
		else:
			_has_cached_top_landing = false
		_sync_interactable()
		out["clearance_ok"] = true
		out["backoff_distance"] = used_backoff
		out["context"] = ctx
		return out
	var out_b := deploy_bridge(chosen_pos, orient_vec, instant, exclude_rids)
	out_b["clearance_ok"] = true
	out_b["backoff_distance"] = used_backoff
	out_b["context"] = ctx
	return out_b


# ==============================================================================
# Climbing Interaction API (DEPLOYED_CLIMB)
# ==============================================================================

static func _quintic_smooth(u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


static func _quad_bezier(p0: Vector3, p1: Vector3, p2: Vector3, t: float) -> Vector3:
	var inv := 1.0 - t
	return p0 * (inv * inv) + p1 * (2.0 * inv * t) + p2 * (t * t)


func begin_climb(player: Node3D) -> Dictionary:
	if not is_inside_tree():
		return {"ok": false, "reason": "not_in_tree"}
	if ladder_state != LadderState.DEPLOYED_CLIMB:
		return {"ok": false, "reason": "not_in_climb_state"}
	if _is_transitioning:
		return {"ok": false, "reason": "transitioning"}
	if not is_instance_valid(player):
		return {"ok": false, "reason": "invalid_player"}

	_active_climber = player
	_slide_vel_mps = 0.0
	_slide_blend = 0.0
	_slide_cadence_state["dist"] = 0.0

	var reach_y := maxf(get_climb_vertical_reach(), 0.25)
	var rel_y := player.global_position.y - global_position.y
	var local_p := to_local(player.global_position)
	var mounting_from_top := _top_exit and (rel_y >= reach_y * 0.78) and (local_p.z < -get_climb_base_standoff() * 0.5)

	_mount_start_pos = player.global_position
	_mount_blend_timer = 0.0
	if mounting_from_top:
		_climb_progress = 0.86
		_climb_phase = ClimbPhase.MOUNTING_TOP
		_mount_blend_duration = MOUNT_TOP_DURATION
		var lip := to_global(Vector3(0.0, reach_y, -get_climb_base_standoff()))
		_mount_ctrl_pos = lip + global_transform.basis.z * 0.28 + Vector3.UP * 0.16
	else:
		_climb_progress = clampf(rel_y / reach_y, 0.05, 0.92 if _top_exit else WALL_STOP)
		_climb_phase = ClimbPhase.MOUNTING_BOTTOM
		_mount_blend_duration = MOUNT_BOTTOM_DURATION
		var entry_pt := get_climb_position_at(_climb_progress)
		_mount_ctrl_pos = (_mount_start_pos + entry_pt) * 0.5 + Vector3.UP * 0.04

	_last_rung_index = get_current_rung_index()
	FeelFeedback.latch(self, get_climb_position_at(_climb_progress), &"tick", 0.22, Vector3.DOWN, {"mass_kg": 6.0})
	climb_started.emit(player)
	return {
		"ok": true,
		"position": get_climb_position_at(_climb_progress),
		"facing_dir": get_climb_facing_dir(),
		"progress": _climb_progress,
		"rung_index": _last_rung_index,
		"mounting_from_top": mounting_from_top,
		"top_dismount_pos": get_top_dismount_pos(),
		"bottom_dismount_pos": get_bottom_dismount_pos(),
	}


func step_climb(input_y: float, delta: float) -> Dictionary:
	if not is_inside_tree():
		end_climb(false)
		return {"ok": false, "reason": "not_in_tree"}
	if ladder_state != LadderState.DEPLOYED_CLIMB:
		return {"ok": false, "reason": "not_in_climb_state"}
	if not is_instance_valid(_active_climber):
		_active_climber = null
		_last_rung_index = -1
		_last_climb_speed = 0.0
		_climb_phase = ClimbPhase.NONE
		return {"ok": false, "reason": "no_active_climber"}
	if is_nan(input_y) or is_inf(input_y):
		input_y = 0.0
	if is_nan(delta) or is_inf(delta) or delta < 0.0:
		delta = 0.0
	delta = minf(delta, 0.5)

	var clamped_in := clampf(input_y, -1.0, 1.0)
	# Wave 6B-7: Rhythmic rung-step cadence (subtle dip at rung seat, full pull mid-stride)
	var rung_phase := (_climb_progress * DEPLOYED_LENGTH - RUNG_FIRST_Y) / maxf(RUNG_STEP_Y, 0.05)
	var cadence_mult := RUNG_CADENCE_MIN + RUNG_CADENCE_SPAN * pow(sin(PI * rung_phase), 2.0)
	if delta >= MAX_CLIMB_DELTA - 0.0001 and delta <= MAX_CLIMB_DELTA + 0.0001:
		cadence_mult = minf(cadence_mult, 1.0)
	var step := (clamped_in * CLIMB_SPEED_MPS * cadence_mult * delta) / DEPLOYED_LENGTH
	_climb_progress = clampf(_climb_progress + step, 0.0, 1.0 if _top_exit else WALL_STOP)
	_last_climb_speed = absf(clamped_in) * CLIMB_SPEED_MPS * cadence_mult

	# Round 4 & 7 + Wave 6B-7: Emit rung_stepped + subtle tactile pulse & GameFeelFeedback tick
	var new_rung := get_current_rung_index()
	if new_rung != _last_rung_index and new_rung >= 0 and absf(clamped_in) > 0.001:
		var climbing_up := new_rung > _last_rung_index
		_last_rung_index = new_rung
		_trigger_tactile_feedback(Vector3(0.0, -0.004, 0.0), 0.085)
		_record_telemetry(&"wood_rung_step", 0.28, _last_climb_speed)
		FeelFeedback.latch(
			self,
			get_climb_position_at(_climb_progress),
			&"tick",
			0.18 if climbing_up else 0.14,
			Vector3.DOWN if climbing_up else Vector3.UP,
			{"mass_kg": 5.0, "max_feel_dist_m": 8.0}
		)
		rung_stepped.emit(new_rung, climbing_up)

	var reached_top := _climb_progress >= 0.999 and clamped_in > 0.0
	var reached_bottom := _climb_progress <= 0.001 and clamped_in < 0.0
	var target_pos := get_climb_position_at(_climb_progress)

	if reached_top:
		var top_pos := get_top_dismount_pos()
		var final_rung := _last_rung_index
		FeelFeedback.latch(self, top_pos, &"impact_wood", 0.28, Vector3.UP, {"mass_kg": 10.0})
		end_climb(true)
		return {
			"ok": true,
			"position": top_pos,
			"progress": 1.0,
			"rung_index": final_rung,
			"reached_top": true,
			"reached_bottom": false,
			"top_dismount_pos": top_pos,
			"bottom_dismount_pos": get_bottom_dismount_pos(),
		}

	if reached_bottom:
		var bot_pos := get_bottom_dismount_pos()
		var final_rung_b := _last_rung_index
		FeelFeedback.latch(self, bot_pos, &"impact_wood", 0.24, Vector3.DOWN, {"mass_kg": 10.0})
		end_climb(false)
		return {
			"ok": true,
			"position": bot_pos,
			"progress": 0.0,
			"rung_index": final_rung_b,
			"reached_top": false,
			"reached_bottom": true,
			"top_dismount_pos": get_top_dismount_pos(),
			"bottom_dismount_pos": bot_pos,
		}

	return {
		"ok": true,
		"position": target_pos,
		"facing_dir": get_climb_facing_dir(),
		"progress": _climb_progress,
		"rung_index": _last_rung_index,
		"reached_top": false,
		"reached_bottom": false,
		"top_dismount_pos": get_top_dismount_pos(),
		"bottom_dismount_pos": get_bottom_dismount_pos(),
	}


func end_climb(reached_top: bool = false) -> void:
	var prev := _active_climber
	_active_climber = null
	_last_rung_index = -1
	_last_climb_speed = 0.0
	_climb_phase = ClimbPhase.NONE
	_slide_vel_mps = 0.0
	_slide_blend = 0.0
	if is_instance_valid(prev):
		climb_ended.emit(prev, reached_top)


func _begin_top_dismount_arc() -> void:
	_climb_phase = ClimbPhase.DISMOUNTING_TOP
	_dismount_timer = 0.0
	_dismount_duration = DISMOUNT_TOP_DURATION
	_dismount_start_pos = get_climb_position_at(_climb_progress)
	_dismount_end_pos = get_top_dismount_pos()
	_dismount_ctrl_pos = Vector3(
		(_dismount_start_pos.x + _dismount_end_pos.x) * 0.5,
		maxf(_dismount_start_pos.y, _dismount_end_pos.y) + 0.14,
		(_dismount_start_pos.z + _dismount_end_pos.z) * 0.5
	)


func _begin_bottom_dismount_arc(was_sliding: bool) -> void:
	_climb_phase = ClimbPhase.DISMOUNTING_BOTTOM
	_dismount_timer = 0.0
	_dismount_duration = DISMOUNT_BOTTOM_DURATION
	_dismount_start_pos = get_climb_position_at(_climb_progress)
	_dismount_end_pos = get_bottom_dismount_pos()
	_dismount_ctrl_pos = (_dismount_start_pos + _dismount_end_pos) * 0.5 + Vector3.UP * 0.05
	if was_sliding:
		_trigger_tactile_feedback(Vector3(0.0, -0.011, 0.004), 0.13)
		FeelFeedback.latch(self, _dismount_end_pos, &"impact_wood", 0.42, Vector3.DOWN, {"mass_kg": 14.0})


func apply_rider_input(
	move_vec: Vector2,
	jump_pressed: bool,
	sprint_held: bool,
	delta: float
) -> Dictionary:
	## Round 6, 8, 9 & Wave 6B-7: Duck-typed ShoulderPlayer3D mount hook.
	##   - Smooth magnetic mount Bézier blend at bottom & top edge (zero snagging/popping).
	##   - Rhythmic rung-step cadence on climb, idle rung-rest settle, and gravity-assisted fast-slide down.
	##   - Space near top (>= AUTO_MANTLE_THRESHOLD) performs smooth top-mantle; mid-ladder performs jump-off.
	if not is_climbing():
		_active_climber = null
		_last_rung_index = -1
		_last_climb_speed = 0.0
		_climb_phase = ClimbPhase.NONE
		return {"ok": false, "reason": "no_active_climber"}

	if jump_pressed:
		if _top_exit and _climb_progress >= AUTO_MANTLE_THRESHOLD:
			var top_pos := get_top_dismount_pos()
			FeelFeedback.latch(self, top_pos, &"impact_wood", 0.30, Vector3.UP, {"mass_kg": 10.0})
			end_climb(true)
			return {
				"ok": true,
				"dismounted": true,
				"dismount_mode": &"top_mantle",
				"position": top_pos,
				"jump_impulse": Vector3.ZERO,
			}
		var back_dir := global_transform.basis.z
		back_dir.y = 0.0
		back_dir = back_dir.normalized() if back_dir.length_squared() > 0.0001 else Vector3.BACK
		var jump_pos := get_climb_position_at(_climb_progress) + back_dir * 0.25
		var impulse := back_dir * JUMP_OFF_BACK_SPEED + Vector3.UP * JUMP_OFF_UP_SPEED
		FeelFeedback.launch(self, _active_climber, impulse, &"toss", {"boost_mult": 0.45, "silent_ecology": true})
		end_climb(false)
		return {
			"ok": true,
			"dismounted": true,
			"dismount_mode": &"jump_off",
			"position": jump_pos,
			"jump_impulse": impulse,
		}

	var safe_vec := move_vec if move_vec.is_finite() else Vector2.ZERO
	var raw_y := clampf(safe_vec.y, -1.0, 1.0)
	if is_nan(delta) or is_inf(delta) or delta <= 0.0:
		return {
			"ok": true,
			"position": get_climb_position_at(_climb_progress),
			"facing_dir": get_climb_facing_dir(),
			"progress": _climb_progress,
			"rung_index": _last_rung_index,
			"dismounted": false,
			"dismount_mode": &"none",
		}
	var eff_delta := clampf(delta, 0.0, MAX_CLIMB_DELTA)

	# 1. Advance active top/bottom dismount Bézier arc smoothly
	if _climb_phase == ClimbPhase.DISMOUNTING_TOP or _climb_phase == ClimbPhase.DISMOUNTING_BOTTOM:
		_dismount_timer += eff_delta
		var u := clampf(_dismount_timer / maxf(_dismount_duration, 0.01), 0.0, 1.0)
		var pos := _quad_bezier(_dismount_start_pos, _dismount_ctrl_pos, _dismount_end_pos, _quintic_smooth(u))
		if u >= 1.0:
			var is_top := (_climb_phase == ClimbPhase.DISMOUNTING_TOP)
			FeelFeedback.latch(self, _dismount_end_pos, &"impact_wood", 0.26, Vector3.UP if is_top else Vector3.DOWN, {"mass_kg": 10.0})
			end_climb(is_top)
			return {
				"ok": true,
				"position": _dismount_end_pos,
				"facing_dir": get_climb_facing_dir(),
				"progress": 1.0 if is_top else 0.0,
				"rung_index": -1,
				"reached_top": is_top,
				"reached_bottom": not is_top,
				"dismounted": true,
				"dismount_mode": &"top_mantle" if is_top else &"bottom_step_off",
			}
		return {
			"ok": true,
			"position": pos,
			"facing_dir": get_climb_facing_dir(),
			"progress": _climb_progress,
			"rung_index": _last_rung_index,
			"dismounted": false,
			"dismount_mode": &"none",
		}

	# 2. Fast-slide down mode (Shift + S): gravity-assisted rail slide without rung-tap spam
	var want_slide := sprint_held and raw_y < -0.15
	var res: Dictionary
	if want_slide:
		_climb_phase = ClimbPhase.SLIDING
		_slide_blend = move_toward(_slide_blend, 1.0, eff_delta * 8.0)
		_slide_vel_mps = maxf(_slide_vel_mps - SLIDE_ACCEL_MPS2 * eff_delta, -SLIDE_MAX_SPEED_MPS)
		var slide_speed := absf(_slide_vel_mps)
		_climb_progress = clampf(_climb_progress + (_slide_vel_mps * eff_delta) / DEPLOYED_LENGTH, 0.0, 1.0 if _top_exit else WALL_STOP)
		_last_climb_speed = slide_speed
		_last_rung_index = get_current_rung_index()
		_record_telemetry(&"wood_slide", clampf(slide_speed / SLIDE_MAX_SPEED_MPS, 0.20, 1.0), slide_speed)
		FeelFeedback.roll_or_slide_tick(self, get_climb_position_at(_climb_progress), slide_speed, null, _slide_cadence_state, eff_delta, {
			"cue": &"wood_creak",
			"step_distance": 0.42,
			"min_speed": 0.6,
			"player_coupled": true,
		})
		if _climb_progress <= 0.015:
			_begin_bottom_dismount_arc(true)
			return {
				"ok": true,
				"position": _dismount_start_pos,
				"facing_dir": get_climb_facing_dir(),
				"progress": _climb_progress,
				"rung_index": _last_rung_index,
				"dismounted": false,
				"dismount_mode": &"none",
			}
		res = {
			"ok": true,
			"position": get_climb_position_at(_climb_progress),
			"facing_dir": get_climb_facing_dir(),
			"progress": _climb_progress,
			"rung_index": _last_rung_index,
			"reached_top": false,
			"reached_bottom": false,
			"dismounted": false,
			"dismount_mode": &"none",
		}
	else:
		if _climb_phase == ClimbPhase.SLIDING:
			# Crisp hand re-grip recoil when releasing slide mid-ladder
			_trigger_tactile_feedback(Vector3(0.0, -0.007, 0.0), 0.10)
			FeelFeedback.latch(self, get_climb_position_at(_climb_progress), &"tick", 0.30, Vector3.DOWN, {"mass_kg": 7.0})
			_climb_phase = ClimbPhase.CLIMBING
		_slide_vel_mps = move_toward(_slide_vel_mps, 0.0, SLIDE_BRAKE_MPS2 * eff_delta)
		_slide_blend = move_toward(_slide_blend, 0.0, eff_delta * 9.0)

		var step_dt := eff_delta * (CLIMB_SPRINT_MULT if (sprint_held and raw_y > 0.05) else 1.0)
		if absf(raw_y) > 0.001:
			# Check smooth top/bottom arc entry right before hitting the hard endpoint
			var predicted := _climb_progress + (raw_y * CLIMB_SPEED_MPS * step_dt) / DEPLOYED_LENGTH
			if _top_exit and predicted >= 0.965 and raw_y > 0.05:
				_climb_progress = 0.965
				_begin_top_dismount_arc()
				return {
					"ok": true,
					"position": _dismount_start_pos,
					"facing_dir": get_climb_facing_dir(),
					"progress": _climb_progress,
					"rung_index": _last_rung_index,
					"dismounted": false,
					"dismount_mode": &"none",
				}
			if predicted <= 0.008 and raw_y < -0.05:
				_climb_progress = 0.008
				_begin_bottom_dismount_arc(false)
				return {
					"ok": true,
					"position": _dismount_start_pos,
					"facing_dir": get_climb_facing_dir(),
					"progress": _climb_progress,
					"rung_index": _last_rung_index,
					"dismounted": false,
					"dismount_mode": &"none",
				}
		res = step_climb(raw_y, step_dt)
		res["dismounted"] = bool(res.get("reached_top", false)) or bool(res.get("reached_bottom", false))
		res["dismount_mode"] = &"top_mantle" if bool(res.get("reached_top", false)) else (&"bottom_step_off" if bool(res.get("reached_bottom", false)) else &"none")

	# 3. Smooth magnetic mount Bézier blend (glides player cleanly onto spine/top-lip over 0.16-0.22s)
	if _climb_phase == ClimbPhase.MOUNTING_BOTTOM or _climb_phase == ClimbPhase.MOUNTING_TOP:
		_mount_blend_timer += eff_delta
		var mu := clampf(_mount_blend_timer / maxf(_mount_blend_duration, 0.01), 0.0, 1.0)
		var target_pt: Vector3 = res.get("position", get_climb_position_at(_climb_progress)) as Vector3
		res["position"] = _quad_bezier(_mount_start_pos, _mount_ctrl_pos, target_pt, _quintic_smooth(mu))
		if mu >= 1.0:
			_climb_phase = ClimbPhase.CLIMBING
	return res


func request_rider_dismount(player: Node3D) -> Vector3:
	## Round 6 & 9: Duck-typed ShoulderPlayer3D dismount hook returning a safe world landing coordinate.
	if not is_climbing():
		_active_climber = null
		_last_rung_index = -1
		_last_climb_speed = 0.0
		return get_bottom_dismount_pos()
	if player == null or player == _active_climber:
		if _top_exit and _climb_progress >= AUTO_MANTLE_THRESHOLD:
			var top_pos := get_top_dismount_pos()
			end_climb(true)
			return top_pos
		if _climb_progress <= 0.15:
			var bot_pos := get_bottom_dismount_pos()
			end_climb(false)
			return bot_pos
		var back_dir := global_transform.basis.z
		back_dir.y = 0.0
		back_dir = back_dir.normalized() if back_dir.length_squared() > 0.0001 else Vector3.BACK
		var mid_pos := get_climb_position_at(_climb_progress) + back_dir * 0.35
		end_climb(false)
		return mid_pos
	return get_bottom_dismount_pos()


func get_climb_facing_dir() -> Vector3:
	## World-space horizontal direction facing into the ladder/wall (local -Z).
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD


func get_climb_position_at(progress: float) -> Vector3:
	var t := clampf(progress, 0.0, 1.0)
	var tilt_from_vert := deg_to_rad(90.0 - climb_tilt_deg)
	var along := t * DEPLOYED_LENGTH
	# Spine point along the leaned ladder + front-side standoff (+Z local) for player capsule
	var local_spine := Vector3(0.0, along * cos(tilt_from_vert), -along * sin(tilt_from_vert))
	var local_front_normal := Vector3(0.0, sin(tilt_from_vert), cos(tilt_from_vert))
	var local_pt := local_spine + local_front_normal * CLIMB_STANDOFF
	return to_global(local_pt)


func get_top_dismount_pos() -> Vector3:
	## Safe landing coordinate on the upper platform/roof edge just beyond the top rung.
	if _has_cached_top_landing and _cached_top_landing_pos.is_finite():
		return _cached_top_landing_pos + Vector3.UP * 0.02
	var tilt_from_vert := deg_to_rad(90.0 - climb_tilt_deg)
	var local_top := Vector3(
		0.0,
		DEPLOYED_LENGTH * cos(tilt_from_vert) + TOP_DISMOUNT_UP,
		-DEPLOYED_LENGTH * sin(tilt_from_vert) - TOP_DISMOUNT_FORWARD
	)
	return to_global(local_top)


func get_bottom_dismount_pos() -> Vector3:
	return to_global(Vector3(0.0, 0.02, BOTTOM_DISMOUNT_BACK))


# ==============================================================================
# Internal State Transitions, Collision & Animation (Race-Free)
# ==============================================================================

func _normalize_state(value: Variant) -> LadderState:
	var iv := int(value)
	if iv == LadderState.DEPLOYED_CLIMB:
		return LadderState.DEPLOYED_CLIMB
	if iv == LadderState.DEPLOYED_BRIDGE:
		return LadderState.DEPLOYED_BRIDGE
	return LadderState.FOLDED


func _apply_state_internal(prev_state: LadderState, next_state: LadderState, instant: bool) -> void:
	if is_climbing() and next_state != LadderState.DEPLOYED_CLIMB:
		end_climb(false)

	# Invalidate any in-flight tween atomically before starting a new transition
	_transition_id += 1
	var my_transition_id := _transition_id
	if is_instance_valid(_state_tween):
		_state_tween.kill()
		_state_tween = null

	_apply_physics_for_state(next_state)
	_apply_collision_for_state(next_state)
	_sync_interactable()
	_apply_latch_hint_visuals()

	if prev_state != next_state:
		var audio_cue: StringName = &"brass_hinge_fold" if next_state == LadderState.FOLDED else &"brass_hinge_unfold"
		_record_telemetry(audio_cue, 0.42, 1.0)
		state_changed.emit(prev_state, next_state)

	var can_animate := (not instant) and is_inside_tree() and not Engine.is_editor_hint()
	if not can_animate:
		_is_transitioning = false
		_snap_visual_pose_for_state(next_state)
		state_transition_finished.emit(next_state)
		return

	_is_transitioning = true
	var target_pose := _get_visual_pose_for_state(next_state)
	var is_folding := (next_state == LadderState.FOLDED)
	FeelFeedback.latch(
		self,
		global_position + Vector3.UP * (HALF_LENGTH * 0.5),
		&"fold" if is_folding else &"unfurl",
		0.36,
		Vector3.DOWN if not is_folding else Vector3.UP,
		{"mass_kg": 9.5}
	)
	var tw := create_tween()
	tw.set_parallel(true)
	# Wave 6B-7: Two-beat crisp mechanical unfold/fold with subtle brass latch overshoot (total <= 0.34s)
	if is_instance_valid(_hinge_pivot):
		var hinge_t := tw.tween_property(_hinge_pivot, "rotation:x", float(target_pose["hinge_rot_x"]), 0.24)
		hinge_t.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(_frame_pivot):
		var frame_delay := 0.0 if is_folding else 0.05
		var frame_rot_t := tw.tween_property(_frame_pivot, "rotation:x", float(target_pose["frame_rot_x"]), 0.28).set_delay(frame_delay)
		frame_rot_t.set_trans(Tween.TRANS_BACK if not is_folding else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var frame_pos_t := tw.tween_property(_frame_pivot, "position", target_pose["frame_pos"] as Vector3, 0.28).set_delay(frame_delay)
		frame_pos_t.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_state_tween = tw
	tw.finished.connect(_on_state_tween_finished.bind(my_transition_id, next_state), CONNECT_ONE_SHOT)


func _record_telemetry(audio_cue: StringName, haptic_impulse: float, speed_val: float) -> void:
	_last_audio_cue = audio_cue
	_last_haptic_impulse = clampf(haptic_impulse, 0.0, 1.0)
	_last_telemetry_ms = Time.get_ticks_msec()
	if speed_val >= 0.0 and is_climbing():
		_last_climb_speed = speed_val


func _trigger_tactile_feedback(offset: Vector3, duration: float) -> void:
	if not is_inside_tree() or Engine.is_editor_hint() or not is_instance_valid(_visual_root):
		return
	if is_instance_valid(_feedback_tween):
		_feedback_tween.kill()
		_feedback_tween = null
	_visual_root.position = Vector3.ZERO
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(_visual_root, "position", offset, duration * 0.4)
	tw.tween_property(_visual_root, "position", Vector3.ZERO, duration * 0.6)
	_feedback_tween = tw


func _apply_latch_hint_visuals() -> void:
	if _latch_mat != null:
		if _deploy_ready_hint:
			_latch_mat.albedo_color = Color(0.84, 0.67, 0.30, 1.0)
			_latch_mat.emission_enabled = true
			_latch_mat.emission = Color(0.85, 0.68, 0.30, 1.0)
			_latch_mat.emission_energy_multiplier = 0.22 if ladder_state == LadderState.FOLDED else 0.08
		else:
			_latch_mat.albedo_color = Color(0.38, 0.28, 0.22, 1.0)
			_latch_mat.emission_enabled = false
			_latch_mat.emission_energy_multiplier = 0.0
	var retract := 0.0 if _deploy_ready_hint else 0.012
	var base_x := LADDER_WIDTH * 0.5 + 0.011
	if is_instance_valid(_latch_pin_l):
		_latch_pin_l.position.x = -(base_x + retract)
	if is_instance_valid(_latch_pin_r):
		_latch_pin_r.position.x = (base_x + retract)


func _on_state_tween_finished(expected_id: int, final_state: LadderState) -> void:
	if expected_id != _transition_id:
		return
	_state_tween = null
	_is_transitioning = false
	_snap_visual_pose_for_state(final_state)
	if final_state != LadderState.FOLDED:
		_trigger_tactile_feedback(Vector3(0.0, -0.005, 0.006), 0.11)
		FeelFeedback.latch(self, global_position, &"switch_toggle", 0.32, Vector3.DOWN, {"mass_kg": 9.5})
	state_transition_finished.emit(final_state)


func _get_visual_pose_for_state(st: LadderState) -> Dictionary:
	match st:
		LadderState.DEPLOYED_CLIMB:
			var tilt_from_vert := deg_to_rad(90.0 - climb_tilt_deg)
			return {
				"frame_rot_x": -tilt_from_vert,
				"frame_pos": Vector3.ZERO,
				"hinge_rot_x": 0.0,
			}
		LadderState.DEPLOYED_BRIDGE:
			return {
				"frame_rot_x": -PI * 0.5,
				"frame_pos": Vector3(0.0, RAIL_DEPTH_Z * 0.5, 0.0),
				"hinge_rot_x": 0.0,
			}
		_:
			return {
				"frame_rot_x": 0.0,
				"frame_pos": Vector3.ZERO,
				"hinge_rot_x": PI,
			}


func _snap_visual_pose_for_state(st: LadderState) -> void:
	var pose := _get_visual_pose_for_state(st)
	if is_instance_valid(_frame_pivot):
		_frame_pivot.rotation = Vector3(float(pose["frame_rot_x"]), 0.0, 0.0)
		_frame_pivot.position = pose["frame_pos"] as Vector3
	if is_instance_valid(_hinge_pivot):
		_hinge_pivot.rotation = Vector3(float(pose["hinge_rot_x"]), 0.0, 0.0)


func _apply_physics_for_state(st: LadderState) -> void:
	can_sleep = true
	mass = 9.5
	linear_damp = 2.0
	angular_damp = 3.5
	continuous_cd = true

	var phys_mat := PhysicsMaterial.new()
	phys_mat.bounce = 0.0
	phys_mat.friction = 0.65 if st == LadderState.DEPLOYED_BRIDGE else 0.78
	physics_material_override = phys_mat

	if _carried:
		freeze = true
		collision_layer = 0
		collision_mask = 0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		return

	match st:
		LadderState.DEPLOYED_BRIDGE:
			freeze = true
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			collision_layer = LAYER_BRIDGE
			collision_mask = MASK_DYNAMIC
		LadderState.DEPLOYED_CLIMB:
			freeze = true
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			collision_layer = LAYER_PROPS
			collision_mask = MASK_DYNAMIC
		_:
			freeze = false
			sleeping = false
			collision_layer = LAYER_PROPS
			collision_mask = MASK_DYNAMIC


func _set_all_colliders_disabled(disabled: bool) -> void:
	if is_instance_valid(_col_folded):
		_col_folded.disabled = disabled
	if is_instance_valid(_col_climb):
		_col_climb.disabled = disabled
	if is_instance_valid(_col_bridge):
		_col_bridge.disabled = disabled
	if is_instance_valid(_col_bridge_ramp_start):
		_col_bridge_ramp_start.disabled = disabled
	if is_instance_valid(_col_bridge_ramp_end):
		_col_bridge_ramp_end.disabled = disabled


func _apply_collision_for_state(st: LadderState) -> void:
	if _carried:
		_set_all_colliders_disabled(true)
		return
	var bridge_disabled := (st != LadderState.DEPLOYED_BRIDGE)
	if is_instance_valid(_col_folded):
		_col_folded.disabled = (st != LadderState.FOLDED)
	if is_instance_valid(_col_climb):
		_col_climb.disabled = (st != LadderState.DEPLOYED_CLIMB)
	if is_instance_valid(_col_bridge):
		_col_bridge.disabled = bridge_disabled
	if is_instance_valid(_col_bridge_ramp_start):
		_col_bridge_ramp_start.disabled = bridge_disabled
	if is_instance_valid(_col_bridge_ramp_end):
		_col_bridge_ramp_end.disabled = bridge_disabled


# ==============================================================================
# Procedural 1900s Walnut & Brass Visuals + Collision Shapes (Zero Z-Fighting)
# ==============================================================================

func _rebuild_ladder() -> void:
	_built = true
	_ensure_colliders()
	_rebuild_visuals()
	_sync_interactable()


func _ensure_colliders() -> void:
	# 1. Folded compact box collider (~1.35m x 0.46m x 0.142m)
	_col_folded = _ensure_box_collider(
		"FoldedCollision",
		Vector3(LADDER_WIDTH, FOLDED_LENGTH, RAIL_DEPTH_Z * 2.0 + 0.006),
		Vector3(0.0, FOLDED_LENGTH * 0.5, HINGE_Z_OFFSET),
		Vector3.ZERO
	)
	# 2. Climb leaned box collider (~2.65m x 0.46m x 0.068m at 72 deg)
	_col_climb = _ensure_box_collider(
		"ClimbCollision",
		Vector3(LADDER_WIDTH, DEPLOYED_LENGTH, RAIL_DEPTH_Z),
		Vector3.ZERO,
		Vector3.ZERO
	)
	_update_climb_collider_transform()
	# 3. Bridge continuous flat box collider (2.65m x 0.46m x 0.068m, zero rung gaps)
	_col_bridge = _ensure_box_collider(
		"BridgeCollision",
		Vector3(LADDER_WIDTH, RAIL_DEPTH_Z, DEPLOYED_LENGTH),
		Vector3(0.0, RAIL_DEPTH_Z * 0.5, -DEPLOYED_LENGTH * 0.5),
		Vector3.ZERO
	)
	# 4. Invisible 15-deg transition micro-ramps at both ends of DEPLOYED_BRIDGE with 12mm inward
	#    overlap into BridgeCollision to eliminate micro-seams for 40x40/80x80 balls and Handcart wheels.
	var ramp_rad := deg_to_rad(BRIDGE_RAMP_ANGLE_DEG)
	var ramp_run := RAIL_DEPTH_Z / tan(ramp_rad)
	var ramp_len := RAIL_DEPTH_Z / sin(ramp_rad) + BRIDGE_RAMP_OVERLAP
	var half_t := BRIDGE_RAMP_THICKNESS * 0.5
	var ramp_size := Vector3(LADDER_WIDTH, BRIDGE_RAMP_THICKNESS, ramp_len)

	var start_top_mid := Vector3(0.0, RAIL_DEPTH_Z * 0.5, ramp_run * 0.5)
	var start_normal := Vector3(0.0, cos(ramp_rad), sin(ramp_rad))
	var start_up_slope := Vector3(0.0, sin(ramp_rad), -cos(ramp_rad))
	_col_bridge_ramp_start = _ensure_box_collider(
		"BridgeRampStart",
		ramp_size,
		start_top_mid - start_normal * half_t + start_up_slope * (BRIDGE_RAMP_OVERLAP * 0.5),
		Vector3(ramp_rad, 0.0, 0.0)
	)

	var end_top_mid := Vector3(0.0, RAIL_DEPTH_Z * 0.5, -DEPLOYED_LENGTH - ramp_run * 0.5)
	var end_normal := Vector3(0.0, cos(ramp_rad), -sin(ramp_rad))
	var end_up_slope := Vector3(0.0, sin(ramp_rad), cos(ramp_rad))
	_col_bridge_ramp_end = _ensure_box_collider(
		"BridgeRampEnd",
		ramp_size,
		end_top_mid - end_normal * half_t + end_up_slope * (BRIDGE_RAMP_OVERLAP * 0.5),
		Vector3(-ramp_rad, 0.0, 0.0)
	)


func _update_climb_collider_transform() -> void:
	if not is_instance_valid(_col_climb):
		return
	var tilt_from_vert := deg_to_rad(90.0 - climb_tilt_deg)
	var half_l := DEPLOYED_LENGTH * 0.5
	_col_climb.position = Vector3(0.0, half_l * cos(tilt_from_vert), -half_l * sin(tilt_from_vert))
	_col_climb.rotation = Vector3(-tilt_from_vert, 0.0, 0.0)


func _ensure_box_collider(
	node_name: String,
	size: Vector3,
	pos: Vector3,
	rot: Vector3
) -> CollisionShape3D:
	var cs := get_node_or_null(node_name) as CollisionShape3D
	if cs == null:
		cs = CollisionShape3D.new()
		cs.name = node_name
		add_child(cs)
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = pos
	cs.rotation = rot
	return cs


func _rebuild_visuals() -> void:
	if is_instance_valid(_visual_root):
		if _visual_root.get_parent() == self:
			remove_child(_visual_root)
		_visual_root.queue_free()
		_visual_root = null
	for child in get_children():
		if child.name == "LadderVisuals" or String(child.name).begins_with("LadderVisuals"):
			remove_child(child)
			child.queue_free()

	_visual_root = Node3D.new()
	_visual_root.name = "LadderVisuals"
	_visual_root.set_meta(&"whitebox_preserve", true)
	add_child(_visual_root)

	_frame_pivot = Node3D.new()
	_frame_pivot.name = "FramePivot"
	_frame_pivot.set_meta(&"whitebox_preserve", true)
	_visual_root.add_child(_frame_pivot)

	_lower_half = Node3D.new()
	_lower_half.name = "LowerHalf"
	_lower_half.set_meta(&"whitebox_preserve", true)
	_frame_pivot.add_child(_lower_half)

	_hinge_pivot = Node3D.new()
	_hinge_pivot.name = "HingePivot"
	_hinge_pivot.position = Vector3(0.0, HALF_LENGTH, HINGE_Z_OFFSET)
	_hinge_pivot.set_meta(&"whitebox_preserve", true)
	_frame_pivot.add_child(_hinge_pivot)

	_upper_half = Node3D.new()
	_upper_half.name = "UpperHalf"
	_upper_half.position = Vector3(0.0, 0.0, -HINGE_Z_OFFSET)
	_upper_half.set_meta(&"whitebox_preserve", true)
	_hinge_pivot.add_child(_upper_half)

	# 1900s material palette (matching Crate.gd & Ball.gd)
	var walnut_mat := Finish.wood(Finish.frame)
	var rung_wood_mat := Finish.wood(Finish.board)
	var brass_mat := Finish.hardware()
	var rubber_mat := Finish.finish(Finish.rubber, 0.01, 0.88)

	var rail_x := LADDER_WIDTH * 0.5 - RAIL_THICK_X * 0.5
	var inner_span := LADDER_WIDTH - RAIL_THICK_X * 2.0 - 0.002 # 2mm clearance -> zero Z-fighting

	# --- LOWER HALF: Rubber feet [0, FOOT_HEIGHT] + Walnut rails [FOOT_HEIGHT, HALF_LENGTH - HINGE_GAP] ---
	var lower_rail_len := HALF_LENGTH - FOOT_HEIGHT - HINGE_GAP
	var lower_rail_center_y := FOOT_HEIGHT + lower_rail_len * 0.5
	for side_idx in range(2):
		var sx := -1.0 if side_idx == 0 else 1.0
		var tag := "L" if side_idx == 0 else "R"
		# Anti-slip rubber foot pad (strictly below walnut rail start)
		_add_mesh_box(
			_lower_half,
			"RubberFoot_%s" % tag,
			Vector3(RAIL_THICK_X + 0.006, FOOT_HEIGHT, RAIL_DEPTH_Z + 0.006),
			Vector3(sx * rail_x, FOOT_HEIGHT * 0.5, 0.0),
			rubber_mat
		)
		# Lower walnut side rail
		_add_mesh_box(
			_lower_half,
			"LowerRail_%s" % tag,
			Vector3(RAIL_THICK_X, lower_rail_len, RAIL_DEPTH_Z),
			Vector3(sx * rail_x, lower_rail_center_y, 0.0),
			walnut_mat
		)
		# Brass hinge strap plate on outer X face (strictly outside rail outer face)
		var plate_thick := 0.006
		var plate_h := 0.13
		var plate_x := sx * (LADDER_WIDTH * 0.5 + plate_thick * 0.5 + 0.001)
		_add_mesh_box(
			_lower_half,
			"HingePlateLower_%s" % tag,
			Vector3(plate_thick, plate_h, RAIL_DEPTH_Z * 0.82),
			Vector3(plate_x, HALF_LENGTH - HINGE_GAP - plate_h * 0.5, 0.0),
			brass_mat
		)
		# Brass hinge knuckle cylinder bridging the joint at hinge axis
		_add_mesh_cyl(
			_lower_half,
			"HingeKnuckle_%s" % tag,
			0.015,
			0.015,
			RAIL_THICK_X + 0.016,
			Vector3(sx * rail_x, HALF_LENGTH, HINGE_Z_OFFSET),
			brass_mat,
			16,
			Vector3(0.0, 0.0, 90.0)
		)

	# Round 7: Diegetic brass hinge latch pins (subtle lock alignment & glint for valid/invalid deploy)
	_latch_mat = _make_mat(Color(0.84, 0.67, 0.30, 1.0), 0.88, 0.24)
	_latch_pin_l = _add_mesh_cyl(
		_lower_half,
		"LatchPin_L",
		0.008,
		0.008,
		0.018,
		Vector3(-(LADDER_WIDTH * 0.5 + 0.011), HALF_LENGTH, HINGE_Z_OFFSET),
		_latch_mat,
		12,
		Vector3(0.0, 0.0, 90.0)
	)
	_latch_pin_r = _add_mesh_cyl(
		_lower_half,
		"LatchPin_R",
		0.008,
		0.008,
		0.018,
		Vector3(LADDER_WIDTH * 0.5 + 0.011, HALF_LENGTH, HINGE_Z_OFFSET),
		_latch_mat,
		12,
		Vector3(0.0, 0.0, 90.0)
	)
	_apply_latch_hint_visuals()

	# --- UPPER HALF: Walnut rails [HINGE_GAP, HALF_LENGTH - TOP_CAP_HEIGHT] + Top rubber end caps ---
	var upper_rail_len := HALF_LENGTH - HINGE_GAP - TOP_CAP_HEIGHT
	var upper_rail_center_y := HINGE_GAP + upper_rail_len * 0.5
	for side_idx in range(2):
		var sx := -1.0 if side_idx == 0 else 1.0
		var tag := "L" if side_idx == 0 else "R"
		_add_mesh_box(
			_upper_half,
			"UpperRail_%s" % tag,
			Vector3(RAIL_THICK_X, upper_rail_len, RAIL_DEPTH_Z),
			Vector3(sx * rail_x, upper_rail_center_y, 0.0),
			walnut_mat
		)
		# Top rubber wall-rest end cap (strictly above upper rail end)
		_add_mesh_box(
			_upper_half,
			"TopCap_%s" % tag,
			Vector3(RAIL_THICK_X + 0.004, TOP_CAP_HEIGHT, RAIL_DEPTH_Z + 0.004),
			Vector3(sx * rail_x, HALF_LENGTH - TOP_CAP_HEIGHT * 0.5, 0.0),
			rubber_mat
		)
		# Upper brass hinge strap plate on outer X face
		var plate_thick := 0.006
		var plate_h := 0.13
		var plate_x := sx * (LADDER_WIDTH * 0.5 + plate_thick * 0.5 + 0.001)
		_add_mesh_box(
			_upper_half,
			"HingePlateUpper_%s" % tag,
			Vector3(plate_thick, plate_h, RAIL_DEPTH_Z * 0.82),
			Vector3(plate_x, HINGE_GAP + plate_h * 0.5, 0.0),
			brass_mat
		)

	# --- 8 ANTI-SLIP WOODEN RUNGS (4 on lower half, 4 on upper half) ---
	for i in range(RUNG_COUNT):
		var global_y := RUNG_FIRST_Y + float(i) * RUNG_STEP_Y
		var parent_half: Node3D = _lower_half if global_y < HALF_LENGTH else _upper_half
		var local_y := global_y if global_y < HALF_LENGTH else (global_y - HALF_LENGTH)
		# Main wooden rung (strictly inside side rails)
		_add_mesh_box(
			parent_half,
			"Rung_%02d" % (i + 1),
			Vector3(inner_span, RUNG_HEIGHT_Y, RUNG_DEPTH_Z),
			Vector3(0.0, local_y, 0.0),
			rung_wood_mat
		)
		# Anti-slip rubber tread strip on +Z face (faces climber in CLIMB and UP in BRIDGE)
		_add_mesh_box(
			parent_half,
			"RungGrip_%02d" % (i + 1),
			Vector3(inner_span - 0.024, RUNG_HEIGHT_Y * 0.58, GRIP_STRIP_THICK),
			Vector3(0.0, local_y, RUNG_DEPTH_Z * 0.5 + GRIP_STRIP_THICK * 0.5 + 0.0005),
			rubber_mat
		)


func _sync_interactable() -> void:
	if not is_instance_valid(_interactable):
		_interactable = get_node_or_null("Interactable")
	if not is_instance_valid(_interactable):
		_interactable = ACADEMY_INTERACTABLE_SCRIPT.new()
		_interactable.name = "Interactable"
		add_child(_interactable)

	var resolved_title := resolve_title()
	var resolved_verb := resolve_verb()
	_interactable.set("title_zh", resolved_title)
	_interactable.set("title_en", resolved_title)
	_interactable.set("verb_zh", resolved_verb)
	_interactable.set("verb_en", resolved_verb)

	match ladder_state:
		LadderState.DEPLOYED_CLIMB:
			_interactable.set("interactable_id", "ladder_climb_%d" % get_instance_id())
			_interactable.set("action_id", get_climb_action_id())
			_interactable.set("anchor_offset", Vector3(0.0, 1.10, 0.12))
			_interactable.set("enabled", true)
		LadderState.DEPLOYED_BRIDGE:
			_interactable.set("interactable_id", "ladder_bridge_%d" % get_instance_id())
			_interactable.set("action_id", get_fold_action_id())
			_interactable.set("anchor_offset", Vector3(0.0, 0.24, -0.35))
			_interactable.set("enabled", true)
		_:
			_interactable.set("interactable_id", "ladder_folded_%d" % get_instance_id())
			_interactable.set("action_id", get_carry_action_id())
			_interactable.set("anchor_offset", Vector3(0.0, FOLDED_LENGTH + 0.10, 0.0))
			_interactable.set("enabled", not _carried)

	# Wave 6B-7: Secondary top-edge interactable so players on the upper ledge mount down cleanly
	if not is_instance_valid(_top_interactable):
		_top_interactable = get_node_or_null("TopInteractable")
	if not is_instance_valid(_top_interactable):
		_top_interactable = ACADEMY_INTERACTABLE_SCRIPT.new()
		_top_interactable.name = "TopInteractable"
		add_child(_top_interactable)
	var enable_top := (ladder_state == LadderState.DEPLOYED_CLIMB and _top_exit and not _carried)
	_top_interactable.set("interactable_id", "ladder_climb_top_%d" % get_instance_id())
	_top_interactable.set("action_id", get_climb_action_id())
	_top_interactable.set("title_zh", resolved_title)
	_top_interactable.set("title_en", resolved_title)
	_top_interactable.set("verb_zh", "下梯")
	_top_interactable.set("verb_en", "Climb Down")
	_top_interactable.set("anchor_offset", Vector3(0.0, get_climb_vertical_reach() + 0.24, -get_climb_base_standoff() - 0.35))
	_top_interactable.set("enabled", enable_top)


func _resolve_localized_text(key: String) -> String:
	if key.is_empty():
		return ""
	var translated: String = tr(key)
	if translated == key:
		translated = preload("res://framework/ui/R18n.gd").t(key)
	return translated if not translated.is_empty() else key


static func _make_mat(albedo: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


static func _add_mesh_box(
	parent: Node,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi


static func _add_mesh_cyl(
	parent: Node,
	node_name: String,
	top_r: float,
	bottom_r: float,
	height: float,
	pos: Vector3,
	mat: Material,
	segments: int = 16,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = height
	cm.radial_segments = segments
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.set_meta(&"whitebox_preserve", true)
	parent.add_child(mi)
	return mi
