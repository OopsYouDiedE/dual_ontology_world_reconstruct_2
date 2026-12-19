@tool
class_name BallProp
extends RigidBody3D

const PropPhysicsProfile := preload("res://interactables/PropPhysicsProfile.gd")
@export var physics_profile: PropPhysicsProfile = preload("res://interactables/PropPhysicsProfile.tres")

const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
## Rollable 1900s brass-banded sphere prop in three physical size presets:
##   - "40x40": 0.40m diameter, carryable two-handed when both hands are empty, throwable & kickable.
##   - "80x80": 0.80m diameter, push-only / rideable / heavy-kickable rollable sphere.
##   - "120x120": 1.20m diameter, heavy push-only / rideable rollable sphere.

const ACADEMY_INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")
const SurfaceImpact := preload("res://framework/interaction/SurfaceImpact.gd")
const FeelFeedback := preload("res://framework/player/GameFeelFeedback.gd")
const PhysCalc := preload("res://framework/physics/PhysicsCalculator.gd")
const ObjProfile := preload("res://framework/physics/PhysicalObjectProfile.gd")
const MatPreset := preload("res://framework/physics/PhysicalMaterialPreset.gd")

signal thrown_impacted(speed: float, collider: Node)
signal bounced(speed: float, normal: Vector3, collider: Node)
signal kicked(speed: float, direction: Vector3, striker: Node)

const DEFAULT_COLLISION_LAYER: int = 4
const DEFAULT_COLLISION_MASK: int = 5
const DROP_ROLL_SPEED: float = 1.35
const BOUNCE_IMPACT_MIN_SPEED: float = 0.65
const BOUNCE_HITSTOP_SPEED: float = 7.0
const ROLL_TICK_MIN_SPEED: float = 0.25

const PRESETS: Dictionary = {
	"40x40": {
		"diameter": 0.40,
		"radius": 0.20,
		"mass": 4.0,
		"linear_damp": 0.08,
		"angular_damp": 0.14,
		"friction": 0.62,
		"bounce": 0.34,
		"rolling_resistance_crr": 0.032,
		"ground_angular_damp": 0.55,
		"settle_linear_speed": 0.06,
		"settle_angular_speed": 0.25,
		"magnus_coeff": 0.0085,
		"squash_freq_hz": 5.6,
		"squash_damping": 0.34,
		"squash_response": 1.4,
		"squash_max": 0.22,
		"kickable": true,
		"kick_min_speed": 5.4,
		"kick_max_speed": 11.8,
		"kick_vel_gain": 1.15,
		"kick_loft_deg": 14.0,
		"material_id": &"wood",
		"acoustic_loudness": 0.80,
		"continuous_cd": true,
		"carryable": true,
		"color": Color(0.56, 0.26, 0.16, 1.0),
		"roughness": 0.52,
		"metallic": 0.06,
	},
	"80x80": {
		"diameter": 0.80,
		"radius": 0.40,
		"mass": 22.0,
		"linear_damp": 0.06,
		"angular_damp": 0.12,
		"friction": 0.68,
		"bounce": 0.18,
		"rolling_resistance_crr": 0.045,
		"ground_angular_damp": 0.65,
		"settle_linear_speed": 0.05,
		"settle_angular_speed": 0.20,
		"magnus_coeff": 0.0030,
		"squash_freq_hz": 4.6,
		"squash_damping": 0.42,
		"squash_response": 1.1,
		"squash_max": 0.10,
		"kickable": true,
		"kick_min_speed": 2.2,
		"kick_max_speed": 4.2,
		"kick_vel_gain": 0.45,
		"kick_loft_deg": 4.0,
		"material_id": &"stone",
		"acoustic_loudness": 0.90,
		"continuous_cd": true,
		"carryable": false,
		"color": Color(0.28, 0.36, 0.46, 1.0),
		"roughness": 0.68,
		"metallic": 0.08,
	},
	"120x120": {
		"diameter": 1.20,
		"radius": 0.60,
		"mass": 60.0,
		"linear_damp": 0.05,
		"angular_damp": 0.10,
		"friction": 0.72,
		"bounce": 0.09,
		"rolling_resistance_crr": 0.058,
		"ground_angular_damp": 0.75,
		"settle_linear_speed": 0.04,
		"settle_angular_speed": 0.18,
		"magnus_coeff": 0.0,
		"squash_freq_hz": 3.8,
		"squash_damping": 0.52,
		"squash_response": 0.85,
		"squash_max": 0.045,
		"kickable": false,
		"kick_min_speed": 0.0,
		"kick_max_speed": 0.0,
		"kick_vel_gain": 0.0,
		"kick_loft_deg": 0.0,
		"material_id": &"stone",
		"acoustic_loudness": 1.05,
		"continuous_cd": true,
		"carryable": false,
		"color": Color(0.22, 0.21, 0.20, 1.0),
		"roughness": 0.58,
		"metallic": 0.22,
	},
}

@export_enum("40x40", "80x80", "120x120") var size_preset: String = "40x40":
	set(value):
		var normalized := value if PRESETS.has(value) else "40x40"
		if size_preset == normalized and _built:
			return
		size_preset = normalized
		if is_node_ready():
			_rebuild_ball()

@export var title_key: String = "[ID:prop_ball_title]":
	set(value):
		title_key = value
		if is_node_ready():
			_sync_interactable()

@export var verb_key: String = "[ID:prop_ball_carry]":
	set(value):
		verb_key = value
		if is_node_ready():
			_sync_interactable()

var _built: bool = false
var _carried: bool = false
var _visual_root: Node3D = null
var _sphere_mesh_inst: MeshInstance3D = null
var _equator_band_inst: MeshInstance3D = null
var _meridian_band_inst: MeshInstance3D = null
var _collision_shape: CollisionShape3D = null
var _interactable: Node = null
var _ride_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _ride_ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _self_exclude: Array[RID] = []
var _throw_exception_gen: int = 0
var _active_throw_exception_rid: RID = RID()
var _thrower_node: Node = null
var _thrown_in_flight: bool = false
var _tracked_flight_velocity: Vector3 = Vector3.ZERO
var _tracked_flight_speed: float = 0.0
var _last_impact_speed: float = 0.0
var _saved_contact_monitor: bool = false
var _saved_max_contacts: int = 8
var _prev_linear_vel: Vector3 = Vector3.ZERO
var _grounded_contact: bool = false
var _physical_profile: ObjProfile = null
var _squash_spring: FeelFeedback.SquashSpring3D = FeelFeedback.SquashSpring3D.new()
var _squash_active: bool = false
var _roll_cadence_state: Dictionary = {"dist": 0.0}
var _bounce_count: int = 0
var _roll_tick_count: int = 0
var _last_feel_cue: StringName = &""
var _last_feel_intensity: float = 0.0
var _last_kick_speed: float = 0.0
var _surface_impact := SurfaceImpact.new()

var _telemetry: Dictionary = {
	"prop_kind": &"ball",
	"size_preset": "40x40",
	"impact_speed": 0.0,
	"rolling_speed": 0.0,
	"angular_speed": 0.0,
	"in_flight": false,
	"carried": false,
	"grounded": false,
	"bounce_count": 0,
	"roll_tick_count": 0,
	"last_cue": &"",
	"last_intensity": 0.0,
	"last_kick_speed": 0.0,
	"visual_scale": Vector3.ONE,
	"audio_surface_hint": &"brass_wood_sphere",
}


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if Engine.is_editor_hint() or freeze:
		return
	var dt := state.step
	if dt <= 0.0 or not is_finite(dt):
		_surface_impact.observe(self, state)
		return

	var grounded := false
	var floor_normal := Vector3.UP
	var max_normal_impact := 0.0
	var strongest_point := global_position
	var strongest_normal := Vector3.UP
	var strongest_collider: Node = null
	var prev_v := _prev_linear_vel if _prev_linear_vel.is_finite() else Vector3.ZERO
	var cur_v := state.linear_velocity if state.linear_velocity.is_finite() else Vector3.ZERO

	for i in state.get_contact_count():
		var n := state.get_contact_local_normal(i)
		if not n.is_finite() or n.length_squared() < 1e-6:
			continue
		n = n.normalized()
		if n.y > 0.55:
			grounded = true
			floor_normal = n
		var approach := maxf(-prev_v.dot(n), 0.0)
		var delta_n := maxf((cur_v - prev_v).dot(n), 0.0)
		var impact_n := minf(approach, delta_n)
		if impact_n > max_normal_impact:
			max_normal_impact = impact_n
			strongest_point = state.get_contact_collider_position(i)
			strongest_normal = n
			strongest_collider = state.get_contact_collider_object(i) as Node

	var cfg := get_preset_config()
	var damp_mult := physics_profile.damping if physics_profile != null else 1.0
	if grounded:
		var v_n_mag := cur_v.dot(floor_normal)
		var v_n := floor_normal * v_n_mag
		var v_tan := cur_v - v_n
		var tan_speed := v_tan.length()
		var crr := float(cfg.get("rolling_resistance_crr", 0.035)) * damp_mult
		var g := state.total_gravity.length()
		var settle_lin := float(cfg.get("settle_linear_speed", 0.05))
		var settle_ang := float(cfg.get("settle_angular_speed", 0.22))
		if tan_speed > settle_lin:
			var decel := crr * g * dt
			var next_speed := maxf(tan_speed - decel, 0.0)
			cur_v = v_tan * (next_speed / tan_speed) + v_n
			state.linear_velocity = cur_v
		elif state.angular_velocity.length() <= settle_ang and absf(v_n_mag) <= 0.08:
			# Anti-micro-jitter settle deadzone so the sphere comes to a crisp rest.
			cur_v = Vector3.ZERO
			state.linear_velocity = Vector3.ZERO
			state.angular_velocity = Vector3.ZERO
		# Damp pure spin-in-place on the ground without dragging airborne trajectories.
		var g_ang_damp := float(cfg.get("ground_angular_damp", 0.55)) * damp_mult
		state.angular_velocity *= exp(-g_ang_damp * dt)
		var post_roll_speed := (cur_v - floor_normal * cur_v.dot(floor_normal)).length()
		if post_roll_speed >= ROLL_TICK_MIN_SPEED:
			_tick_roll_feedback.call_deferred(post_roll_speed, dt)
	else:
		# Subtle airborne Magnus lift/curve force: a_M = k_M * (omega x v)
		var k_m := float(cfg.get("magnus_coeff", 0.0))
		if k_m > 0.0:
			var speed := cur_v.length()
			if speed > 1.5 and state.angular_velocity.length_squared() > 0.25:
				var r := maxf(get_radius(), 0.05)
				var spin_ratio := clampf((state.angular_velocity.length() * r) / speed, 0.0, 1.2)
				var magnus_accel := state.angular_velocity.cross(cur_v) * (k_m * (0.4 + 0.6 * spin_ratio))
				if magnus_accel.is_finite():
					cur_v += magnus_accel.limit_length(4.5) * dt
					state.linear_velocity = cur_v

	if max_normal_impact >= BOUNCE_IMPACT_MIN_SPEED:
		_on_surface_bounce_impact.call_deferred(max_normal_impact, strongest_normal, strongest_point, strongest_collider)

	_grounded_contact = grounded
	_prev_linear_vel = cur_v
	_surface_impact.observe(self, state)


func _ready() -> void:
	contact_monitor = false
	max_contacts_reported = maxi(8, max_contacts_reported)
	set_physics_process(false)
	set_process(false)
	if not is_in_group(&"pushable"):
		add_to_group(&"pushable")
	set_meta(&"whitebox_preserve", true)
	can_sleep = true
	if not _carried:
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK
	_rebuild_ball()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not _squash_active:
		set_process(false)
		return
	if not is_instance_valid(_visual_root):
		_squash_active = false
		set_process(false)
		return
	_squash_active = _squash_spring.step(_visual_root, delta)
	if not _squash_active:
		set_process(false)


func get_preset_config() -> Dictionary:
	return PRESETS.get(size_preset, PRESETS["40x40"]) as Dictionary


func get_physical_profile() -> ObjProfile:
	return _physical_profile


func get_radius() -> float:
	return float(get_preset_config().get("radius", 0.20))


func get_diameter() -> float:
	return float(get_preset_config().get("diameter", 0.40))


func get_prop_kind() -> StringName:
	return &"ball"


func is_carryable() -> bool:
	return bool(get_preset_config().get("carryable", false))


func is_throwable() -> bool:
	return size_preset == "40x40"


func is_kickable() -> bool:
	return bool(get_preset_config().get("kickable", false)) and not _carried and not freeze


func get_kick_zone_radius() -> float:
	var roll_speed := Vector2(linear_velocity.x, linear_velocity.z).length() if linear_velocity.is_finite() else 0.0
	var moving_grace := clampf(roll_speed * 0.08, 0.0, 0.25)
	return get_radius() + 0.65 + moving_grace


func can_kick_from(striker_pos: Vector3, striker_aim_dir: Vector3 = Vector3.ZERO, coyote_grace: bool = false) -> bool:
	if not is_kickable() or not striker_pos.is_finite():
		return false
	var to_ball := global_position - striker_pos
	var dist_xz := Vector2(to_ball.x, to_ball.z).length()
	var max_reach := get_kick_zone_radius() + (0.25 if coyote_grace else 0.0)
	if dist_xz > max_reach:
		return false
	if absf(to_ball.y) > get_radius() + 1.15:
		return false
	var aim_xz := Vector3(striker_aim_dir.x, 0.0, striker_aim_dir.z)
	if aim_xz.length_squared() > 0.0001 and dist_xz > get_radius() + 0.35:
		var dir_xz := Vector3(to_ball.x, 0.0, to_ball.z).normalized()
		if aim_xz.normalized().dot(dir_xz) < 0.15:
			return false
	return true


func compute_assisted_direction(
	raw_dir: Vector3,
	origin: Vector3 = Vector3.INF,
	max_cone_deg: float = 10.0,
	max_range_m: float = 14.0,
	blend: float = 0.45
) -> Vector3:
	if not raw_dir.is_finite() or raw_dir.length_squared() < 1e-6:
		return Vector3.FORWARD
	var base_dir := raw_dir.normalized()
	if not is_inside_tree():
		return base_dir
	var tree := get_tree()
	if tree == null:
		return base_dir
	var start_pos := origin if origin.is_finite() else global_position
	var min_cos := cos(deg_to_rad(clampf(max_cone_deg, 1.0, 35.0)))
	var best_dir := base_dir
	var best_score := -INF
	for grp in [&"throw_target", &"ball_target"]:
		for node in tree.get_nodes_in_group(grp):
			if not (node is Node3D) or node == self:
				continue
			var n3d := node as Node3D
			var delta := n3d.global_position - start_pos
			var dist := delta.length()
			if dist < 0.4 or dist > max_range_m:
				continue
			var to_target := delta / dist
			var align := base_dir.dot(to_target)
			if align < min_cos:
				continue
			var score := align - (dist / maxf(max_range_m, 1.0)) * 0.12
			if score > best_score:
				best_score = score
				best_dir = to_target
	if best_score > -INF:
		var align_best := clampf(base_dir.dot(best_dir), min_cos, 1.0)
		var cone_t := clampf((align_best - min_cos) / maxf(1.0 - min_cos, 1e-4), 0.0, 1.0)
		var w := clampf(blend, 0.0, 0.75) * cone_t
		return base_dir.lerp(best_dir, w).normalized()
	return base_dir


func apply_kick_impulse(
	aim_dir: Vector3,
	striker_velocity: Vector3 = Vector3.ZERO,
	loft_deg: float = -1.0,
	striker: Node = null
) -> Dictionary:
	var result := {
		"ok": false,
		"speed": 0.0,
		"velocity": Vector3.ZERO,
		"direction": Vector3.ZERO,
		"cue_played": &"",
	}
	if not aim_dir.is_finite() or aim_dir.length_squared() < 1e-6 or _carried or freeze:
		return result
	var cfg := get_preset_config()
	if not bool(cfg.get("kickable", false)):
		# Heavy 120x120 stone sphere resists kicking with a dull tactile thud.
		_trigger_squash(-0.025, -0.3)
		var thud := FeelFeedback.impact(self, global_position, 1.4, _physical_profile, {
			"normal": -aim_dir.normalized(),
			"trauma_mult": 0.35,
			"ignore_cooldown": true,
		})
		result["cue_played"] = thud.get("cue_played", &"")
		return result

	var raw_horiz := Vector3(aim_dir.x, 0.0, aim_dir.z)
	if raw_horiz.length_squared() < 1e-6:
		raw_horiz = Vector3.FORWARD
	else:
		raw_horiz = raw_horiz.normalized()
	var assisted_dir := compute_assisted_direction(raw_horiz, global_position, 10.0, 14.0, 0.45)
	var kick_horiz := Vector3(assisted_dir.x, 0.0, assisted_dir.z)
	if kick_horiz.length_squared() < 1e-6:
		kick_horiz = raw_horiz
	else:
		kick_horiz = kick_horiz.normalized()

	var safe_striker_v := striker_velocity if striker_velocity.is_finite() else Vector3.ZERO
	var cur_horiz := Vector3(linear_velocity.x, 0.0, linear_velocity.z) if linear_velocity.is_finite() else Vector3.ZERO
	var v_rel := maxf(safe_striker_v.dot(kick_horiz) - cur_horiz.dot(kick_horiz), 0.0)
	var min_spd := float(cfg.get("kick_min_speed", 5.4))
	var max_spd := float(cfg.get("kick_max_speed", 11.8))
	var gain := float(cfg.get("kick_vel_gain", 1.15))
	var mass_scale := physics_profile.mass_scale if physics_profile != null else 1.0
	var kick_speed := clampf((min_spd + v_rel * gain) / sqrt(maxf(mass_scale, 0.4)), min_spd * 0.75, max_spd)
	var effective_loft := float(cfg.get("kick_loft_deg", 14.0)) if loft_deg < 0.0 else clampf(loft_deg, 0.0, 35.0)
	var loft_rad := deg_to_rad(effective_loft)
	var launch_dir := (kick_horiz * cos(loft_rad) + Vector3.UP * sin(loft_rad)).normalized()
	var launch_vel := launch_dir * kick_speed

	sleeping = false
	linear_velocity = launch_vel
	var r := maxf(get_radius(), 0.05)
	var right_axis := kick_horiz.cross(Vector3.UP)
	if right_axis.length_squared() > 1e-6:
		right_axis = right_axis.normalized()
		# Slight backspin on lofted punts, forward roll spin on low passes.
		var spin_sign := 0.45 if effective_loft >= 10.0 else -0.65
		angular_velocity = right_axis * (kick_speed / r) * spin_sign
	_prev_linear_vel = launch_vel
	_last_kick_speed = kick_speed

	var squash_cap := float(cfg.get("squash_max", 0.20))
	_trigger_squash(-clampf(squash_cap * 0.85, 0.04, 0.24), 2.1)

	var feel := FeelFeedback.launch(self, striker, launch_vel, FeelFeedback.cue_for_material(cfg.get("material_id", &"wood")), {
		"mass_kg": mass,
		"boost_mult": 0.75 if size_preset == "40x40" else 0.95,
		"allow_hitstop": kick_speed >= 7.5,
	})
	_last_feel_cue = feel.get("cue_played", &"")
	_last_feel_intensity = clampf(kick_speed / maxf(max_spd, 1.0), 0.15, 1.0)
	kicked.emit(kick_speed, launch_dir, striker if is_instance_valid(striker) else null)

	result["ok"] = true
	result["speed"] = kick_speed
	result["velocity"] = launch_vel
	result["direction"] = launch_dir
	result["cue_played"] = _last_feel_cue
	return result


func get_throw_profile() -> Dictionary:
	if not is_throwable():
		return {}
	var mass_scale := physics_profile.mass_scale if physics_profile != null else 1.0
	var ref_max := PhysCalc.compute_throw_velocity(4.0, 220.0, 1.0)
	var cur_max := PhysCalc.compute_throw_velocity(maxf(mass, 0.5), 220.0, 1.0)
	var ratio := clampf(cur_max / maxf(ref_max, 0.1), 0.55, 1.35) if absf(mass_scale - 1.0) > 0.01 else 1.0
	return {
		"min_speed": 5.5 * ratio,
		"max_speed": 10.8 * ratio,
		"pitch_boost_deg": 12.0,
		"spin_rate": 8.5,
	}


func is_rideable() -> bool:
	return size_preset == "80x80" or size_preset == "120x120"


func get_push_profile() -> Dictionary:
	match size_preset:
		"80x80":
			return {
				"max_push_speed": 1.55,
				"sprint_speed_mult": 1.10,
				"push_accel": 8.5 / sqrt(physics_profile.mass_scale),
				"push_mass": mass,
				"rollable": true,
			}
		"120x120":
			return {
				"max_push_speed": 0.95,
				"sprint_speed_mult": 1.05,
				"push_accel": 4.5 / sqrt(physics_profile.mass_scale),
				"push_mass": mass,
				"rollable": true,
			}
		_:
			return {
				"max_push_speed": 2.55,
				"sprint_speed_mult": 1.15,
				"push_accel": 16.0 / sqrt(physics_profile.mass_scale),
				"push_mass": mass,
				"rollable": true,
			}


func get_ride_profile() -> Dictionary:
	match size_preset:
		"80x80":
			return {
				"max_speed": 4.6,
				"sprint_speed": 5.8,
				"accel": 9.5,
				"brake": 12.0,
				"turn_accel": 14.0,
				"coast_damp": 0.85,
				"mount_time": 0.28,
				"cam_height_bonus": 0.15,
				"cam_arm_bonus": 0.25,
				"pedal_anim_scale": 1.15,
			}
		"120x120":
			return {
				"max_speed": 5.6,
				"sprint_speed": 7.0,
				"accel": 6.2,
				"brake": 8.5,
				"turn_accel": 8.0,
				"coast_damp": 0.48,
				"mount_time": 0.36,
				"cam_height_bonus": 0.30,
				"cam_arm_bonus": 0.45,
				"pedal_anim_scale": 0.90,
			}
		_:
			return {}


func is_grounded_for_ride() -> bool:
	if not is_inside_tree():
		return false
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var r := get_radius()
	_ride_ray_query.from = global_position
	_ride_ray_query.to = global_position + Vector3.DOWN * (r + 0.08)
	_ride_ray_query.collision_mask = DEFAULT_COLLISION_MASK
	if _self_exclude.is_empty():
		_self_exclude.append(get_rid())
	_ride_ray_query.exclude = _self_exclude
	return world.direct_space_state.intersect_ray_into(_ride_ray_query, _ride_ray_result)


func apply_pedal_drive(wish_dir: Vector3, sprinting: bool, delta: float) -> void:
	if not is_rideable() or _carried or freeze or delta <= 0.0 or not is_finite(delta):
		return
	var prof := get_ride_profile()
	if prof.is_empty():
		return
	sleeping = false
	var r := maxf(get_radius(), 0.05)
	var grounded := is_grounded_for_ride()
	var v_horiz := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var safe_wish := wish_dir if wish_dir.is_finite() else Vector3.ZERO
	var wish_horiz := Vector3(safe_wish.x, 0.0, safe_wish.z)
	if wish_horiz.length_squared() > 0.0001:
		var w := wish_horiz.normalized()
		var target_max := float(prof["sprint_speed"]) if sprinting else float(prof["max_speed"])
		var v_along := v_horiz.dot(w)
		var v_lat := v_horiz - w * v_along
		var along_rate := (float(prof["brake"]) if v_along < 0.0 else float(prof["accel"])) * (1.0 if grounded else 0.35)
		var next_along := move_toward(v_along, target_max, along_rate * delta)
		var lat_rate := float(prof["turn_accel"]) * (1.0 if grounded else 0.30)
		var next_lat := v_lat.move_toward(Vector3.ZERO, lat_rate * delta)
		v_horiz = w * next_along + next_lat
	else:
		var coast_damp := float(prof["coast_damp"]) * (1.0 if grounded else 0.15)
		v_horiz *= exp(-coast_damp * delta)
		if v_horiz.length_squared() < 0.0009:
			v_horiz = Vector3.ZERO
	linear_velocity = Vector3(v_horiz.x, linear_velocity.y, v_horiz.z)
	if grounded:
		var omega_target := Vector3(v_horiz.z / r, 0.0, -v_horiz.x / r)
		var k := 1.0 - exp(-18.0 * delta)
		angular_velocity = angular_velocity.lerp(omega_target, k)


func is_carried() -> bool:
	return _carried


func get_interactable() -> Node:
	return _interactable


func get_carry_action_id() -> String:
	return "carry_ball::" + str(get_instance_id())


func resolve_title() -> String:
	return _resolve_localized_text(title_key)


func resolve_verb() -> String:
	return _resolve_localized_text(verb_key)


func make_inventory_item() -> Dictionary:
	var item := ITEM_DATA_SCRIPT.make_item(
		"ball_" + size_preset,
		resolve_title(),
		ITEM_DATA_SCRIPT.SIZE_LARGE,
		Vector2i(4, 4),
		"",
		0,
		"Two-handed rollable sphere (%s)" % size_preset,
		"",
		Vector2i.ZERO,
		false
	)
	item["category"] = "prop"
	item["grip_mode"] = "two_handed"
	item["requires_both_hands_empty"] = true
	item["grid_size"] = Vector2i(4, 4)
	item["allow_table_place"] = false
	item["size_preset"] = size_preset
	item["prop_instance_id"] = get_instance_id()
	return item


func set_carried_state(carried: bool) -> void:
	_carried = carried
	if carried:
		_clear_throw_collision_exception()
		_disarm_throw_impact_monitor()
		_reset_squash()
		_grounded_contact = false
		_prev_linear_vel = Vector3.ZERO
		freeze = true
		collision_layer = 0
		collision_mask = 0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
	else:
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK
		freeze = false
		sleeping = false
	_sync_interactable()


func get_last_impact_speed() -> float:
	return _last_impact_speed


func get_interaction_telemetry() -> Dictionary:
	_telemetry["prop_kind"] = &"ball"
	_telemetry["size_preset"] = size_preset
	_telemetry["impact_speed"] = _last_impact_speed
	_telemetry["rolling_speed"] = Vector2(linear_velocity.x, linear_velocity.z).length()
	_telemetry["angular_speed"] = angular_velocity.length()
	_telemetry["in_flight"] = _thrown_in_flight
	_telemetry["carried"] = _carried
	_telemetry["grounded"] = _grounded_contact
	_telemetry["bounce_count"] = _bounce_count
	_telemetry["roll_tick_count"] = _roll_tick_count
	_telemetry["last_cue"] = _last_feel_cue
	_telemetry["last_intensity"] = _last_feel_intensity
	_telemetry["last_kick_speed"] = _last_kick_speed
	_telemetry["visual_scale"] = _visual_root.scale if is_instance_valid(_visual_root) else Vector3.ONE
	_telemetry["audio_surface_hint"] = &"brass_wood_sphere" if size_preset == "40x40" else &"heavy_stone_sphere"
	return _telemetry


func _physics_process(_delta: float) -> void:
	if not _thrown_in_flight:
		set_physics_process(false)
		return
	_tracked_flight_velocity = linear_velocity
	_tracked_flight_speed = linear_velocity.length()


func _clear_throw_collision_exception() -> void:
	_throw_exception_gen += 1
	if _active_throw_exception_rid.is_valid():
		var my_rid := get_rid()
		if my_rid.is_valid():
			PhysicsServer3D.body_remove_collision_exception(my_rid, _active_throw_exception_rid)
		_active_throw_exception_rid = RID()


func _restore_contacts() -> void:
	if not _thrown_in_flight:
		contact_monitor = _saved_contact_monitor
		max_contacts_reported = maxi(_saved_max_contacts, 8)


func _disarm_throw_impact_monitor(in_contact := false) -> void:
	if _thrown_in_flight:
		_thrown_in_flight = false
		if in_contact:
			_restore_contacts.call_deferred()
		else:
			_restore_contacts()
	_thrower_node = null
	set_physics_process(false)


func _exit_tree() -> void:
	_clear_throw_collision_exception()
	_disarm_throw_impact_monitor()


func _trigger_squash(amount: float, vel_kick: float = 0.0) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(_visual_root):
		return
	var cap := float(get_preset_config().get("squash_max", 0.20))
	var clamped_amt := clampf(amount, -cap, cap)
	_squash_spring.impulse(clamped_amt, vel_kick)
	_squash_active = true
	set_process(true)


func _reset_squash() -> void:
	_squash_spring.reset(_visual_root)
	_squash_active = false
	set_process(false)


func _on_surface_bounce_impact(impact_speed: float, normal: Vector3, point: Vector3, collider: Node) -> void:
	if not is_instance_valid(self) or Engine.is_editor_hint() or _carried or freeze:
		return
	if not is_finite(impact_speed) or impact_speed < BOUNCE_IMPACT_MIN_SPEED:
		return
	_bounce_count += 1
	_last_impact_speed = impact_speed

	var cfg := get_preset_config()
	var bounce_val := physics_material_override.bounce if physics_material_override != null else float(cfg.get("bounce", 0.2))
	var trauma_mult := 0.55 if size_preset == "40x40" else (0.85 if size_preset == "80x80" else 1.15)
	var eval := FeelFeedback.impact(self, point, impact_speed, _physical_profile, {
		"normal": normal,
		"surface_restitution": bounce_val,
		"trauma_mult": trauma_mult,
		"allow_hitstop": impact_speed >= BOUNCE_HITSTOP_SPEED,
		"cooldown_ms": 60,
	})
	var played_cue: StringName = eval.get("cue_played", &"")
	if played_cue != &"":
		_last_feel_cue = played_cue
	_last_feel_intensity = float(eval.get("intensity_01", 0.0))

	var squash_cap := float(cfg.get("squash_max", 0.20))
	var squash_mag := clampf(0.03 + squash_cap * clampf((impact_speed - 0.5) / 8.0, 0.0, 1.0), 0.02, squash_cap)
	_trigger_squash(-squash_mag, -squash_mag * 3.5)

	bounced.emit(impact_speed, normal, collider if is_instance_valid(collider) else null)


func _tick_roll_feedback(roll_speed: float, dt: float) -> void:
	if not is_instance_valid(self) or Engine.is_editor_hint() or _carried or freeze:
		return
	var step_dist := maxf(get_radius() * PI * 0.5, 0.25)
	var fired := FeelFeedback.roll_or_slide_tick(
		self,
		global_position,
		roll_speed,
		_physical_profile,
		_roll_cadence_state,
		dt,
		{
			"min_speed": ROLL_TICK_MIN_SPEED,
			"step_distance": step_dist,
			"cue": &"wheel_roll_tick",
			"player_coupled": false,
		}
	)
	if fired:
		_roll_tick_count += 1
		_last_feel_cue = &"wheel_roll_tick"


func _dispatch_cross_prop_impact(thrower_ref: Node, body: Node, impact_velocity: Vector3, impact_point: Vector3) -> void:
	if not is_instance_valid(body):
		return
	var safe_thrower: Node = thrower_ref if is_instance_valid(thrower_ref) else null
	var cursor: Node = body
	for _depth in range(3):
		if not is_instance_valid(cursor) or not is_instance_valid(self):
			return
		if cursor.has_method("on_thrown_prop_impact"):
			cursor.call("on_thrown_prop_impact", safe_thrower, self, impact_velocity, impact_point, mass)
			return
		cursor = cursor.get_parent()


func finish_throw_on_surface(surface: Node3D) -> void:
	_on_thrown_body_entered(surface)


func _on_thrown_body_entered(body: Node) -> void:
	if not _thrown_in_flight or not is_instance_valid(body):
		return
	if _active_throw_exception_rid.is_valid() and body is CollisionObject3D:
		if (body as CollisionObject3D).get_rid() == _active_throw_exception_rid:
			return
	var safe_lin: Vector3 = linear_velocity if linear_velocity.is_finite() else Vector3.ZERO
	var safe_tracked: Vector3 = _tracked_flight_velocity if _tracked_flight_velocity.is_finite() else Vector3.ZERO
	var impact_vel := safe_tracked if safe_tracked.length_squared() >= safe_lin.length_squared() else safe_lin
	var impact_speed := maxf(_tracked_flight_speed if is_finite(_tracked_flight_speed) else 0.0, impact_vel.length())
	var impact_point := global_position
	if impact_vel.length_squared() > 0.0001:
		impact_point += impact_vel.normalized() * get_radius()
	var thrower_ref: Node = _thrower_node if is_instance_valid(_thrower_node) else null
	_last_impact_speed = impact_speed
	_disarm_throw_impact_monitor(true)
	_dispatch_cross_prop_impact(thrower_ref, body, impact_vel, impact_point)
	if not is_instance_valid(self):
		return
	thrown_impacted.emit(impact_speed, body if is_instance_valid(body) else null)


func apply_drop_roll_impulse(facing_forward: Vector3) -> void:
	if not facing_forward.is_finite():
		return
	var roll_dir := Vector3(facing_forward.x, 0.0, facing_forward.z)
	if roll_dir.length_squared() < 0.0001:
		return
	roll_dir = roll_dir.normalized()
	sleeping = false
	var v_drop := roll_dir * DROP_ROLL_SPEED
	apply_central_impulse(v_drop * mass)
	# Match initial no-slip rolling spin so the dropped ball rolls immediately instead of skidding.
	var r := maxf(get_radius(), 0.05)
	angular_velocity = Vector3(v_drop.z / r, 0.0, -v_drop.x / r)
	_prev_linear_vel = v_drop
	_trigger_squash(-0.05, -0.4)


func apply_throw_impulse(
	launch_velocity: Vector3,
	angular_vel: Vector3 = Vector3.ZERO,
	thrower_rid: RID = RID(),
	thrower: Node = null
) -> void:
	if not is_throwable() or not launch_velocity.is_finite():
		return
	var safe_ang: Vector3 = angular_vel if angular_vel.is_finite() else Vector3.ZERO
	_clear_throw_collision_exception()
	_disarm_throw_impact_monitor()
	_carried = false
	_thrower_node = thrower if is_instance_valid(thrower) else null
	collision_layer = DEFAULT_COLLISION_LAYER
	collision_mask = DEFAULT_COLLISION_MASK
	freeze = false
	sleeping = false
	if thrower_rid.is_valid() and is_inside_tree():
		var my_rid := get_rid()
		if my_rid.is_valid():
			PhysicsServer3D.body_add_collision_exception(my_rid, thrower_rid)
			_active_throw_exception_rid = thrower_rid
			var gen := _throw_exception_gen
			var thrower_ref := _thrower_node
			var clear_timer := get_tree().create_timer(0.15)
			clear_timer.timeout.connect(func() -> void:
				if is_instance_valid(self) and _throw_exception_gen == gen and my_rid.is_valid() and thrower_rid.is_valid():
					if thrower_ref == null or is_instance_valid(thrower_ref):
						PhysicsServer3D.body_remove_collision_exception(my_rid, thrower_rid)
					if _active_throw_exception_rid == thrower_rid:
						_active_throw_exception_rid = RID()
			)
	_saved_contact_monitor = contact_monitor
	_saved_max_contacts = maxi(max_contacts_reported, 8)
	contact_monitor = true
	max_contacts_reported = _saved_max_contacts
	if not body_entered.is_connected(_on_thrown_body_entered):
		body_entered.connect(_on_thrown_body_entered)
	_last_impact_speed = 0.0
	_tracked_flight_velocity = launch_velocity
	_tracked_flight_speed = launch_velocity.length()
	_prev_linear_vel = launch_velocity
	_thrown_in_flight = true
	set_physics_process(true)
	linear_velocity = launch_velocity
	angular_velocity = safe_ang
	_trigger_squash(0.09, 1.3)
	if is_instance_valid(_thrower_node):
		var spd := launch_velocity.length()
		var ratio := clampf(spd / 11.0, 0.0, 1.0)
		FeelFeedback.emit_camera_feedback(_thrower_node, 0.04 + 0.07 * ratio, 1.0 + 1.4 * ratio, -launch_velocity.normalized() * 0.018, 0.0)
	_sync_interactable()


func _rebuild_ball() -> void:
	_built = true
	var cfg := get_preset_config()
	var r := float(cfg["radius"])
	var d := float(cfg["diameter"])

	if is_rideable():
		if not is_in_group(&"rideable_ball"):
			add_to_group(&"rideable_ball")
	elif is_in_group(&"rideable_ball"):
		remove_from_group(&"rideable_ball")

	# Physics properties (DAMP_MODE_REPLACE keeps air drag decoupled from project defaults)
	mass = float(cfg["mass"])
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = float(cfg["linear_damp"])
	angular_damp = float(cfg["angular_damp"])
	continuous_cd = bool(cfg["continuous_cd"])
	contact_monitor = false
	max_contacts_reported = maxi(8, max_contacts_reported)
	can_sleep = true
	if not _carried:
		collision_layer = DEFAULT_COLLISION_LAYER
		collision_mask = DEFAULT_COLLISION_MASK

	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = float(cfg["friction"])
	phys_mat.bounce = float(cfg["bounce"])
	physics_profile.apply(self, phys_mat)
	physics_material_override = phys_mat

	# Sync unified PhysicalObjectProfile for PhysicsCalculator & GameFeelFeedback
	var base_mat := MatPreset.builtin(cfg.get("material_id", &"wood"))
	_physical_profile = ObjProfile.from_material_preset(base_mat, Vector3(d, d, d), mass, false)
	_physical_profile.rolling_resistance_crr = float(cfg.get("rolling_resistance_crr", 0.04)) * physics_profile.damping
	_physical_profile.friction = phys_mat.friction
	_physical_profile.bounce = phys_mat.bounce
	_physical_profile.linear_damp = linear_damp
	_physical_profile.angular_damp = angular_damp
	_physical_profile.acoustic_loudness = float(cfg.get("acoustic_loudness", 0.80))

	# Configure visual-only squash-and-stretch spring
	_squash_spring.configure(
		float(cfg.get("squash_freq_hz", 5.2)),
		float(cfg.get("squash_damping", 0.36)),
		float(cfg.get("squash_response", 1.2))
	)

	# Centered sphere collision shape (NEVER modified by squash-and-stretch)
	_collision_shape = get_node_or_null("CollisionShape") as CollisionShape3D
	if _collision_shape == null:
		_collision_shape = CollisionShape3D.new()
		_collision_shape.name = "CollisionShape"
		add_child(_collision_shape)
	var sphere_col := SphereShape3D.new()
	sphere_col.radius = r
	_collision_shape.shape = sphere_col
	_collision_shape.position = Vector3.ZERO
	_collision_shape.scale = Vector3.ONE

	# Visuals (Sphere + 2 perpendicular brass torus bands with radial offset to eliminate Z-fighting)
	_visual_root = get_node_or_null("VisualRoot") as Node3D
	if _visual_root == null:
		_visual_root = Node3D.new()
		_visual_root.name = "VisualRoot"
		add_child(_visual_root)
	_visual_root.set_meta(&"whitebox_preserve", true)
	_reset_squash()

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = (cfg["color"] as Color).lerp(Finish.porcelain, 0.17)
	body_mat.roughness = float(cfg["roughness"])
	body_mat.metallic = float(cfg["metallic"])

	var brass_mat := Finish.hardware()

	_sphere_mesh_inst = _ensure_mesh_child(_visual_root, "SphereBody")
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = r
	sphere_mesh.height = r * 2.0
	sphere_mesh.radial_segments = 32
	sphere_mesh.rings = 16
	_sphere_mesh_inst.mesh = sphere_mesh
	_sphere_mesh_inst.material_override = body_mat
	_sphere_mesh_inst.position = Vector3.ZERO

	var band_half_thickness := clampf(r * 0.032, 0.006, 0.016)
	var equator_center_r := r + band_half_thickness * 0.35
	var meridian_center_r := r + band_half_thickness * 0.72

	_equator_band_inst = _ensure_mesh_child(_visual_root, "BrassEquatorBand")
	var eq_torus := TorusMesh.new()
	eq_torus.inner_radius = equator_center_r - band_half_thickness
	eq_torus.outer_radius = equator_center_r + band_half_thickness
	eq_torus.rings = 36
	eq_torus.ring_segments = 14
	_equator_band_inst.mesh = eq_torus
	_equator_band_inst.material_override = brass_mat
	_equator_band_inst.position = Vector3.ZERO
	_equator_band_inst.rotation = Vector3.ZERO

	_meridian_band_inst = _ensure_mesh_child(_visual_root, "BrassMeridianBand")
	var mer_torus := TorusMesh.new()
	mer_torus.inner_radius = meridian_center_r - band_half_thickness
	mer_torus.outer_radius = meridian_center_r + band_half_thickness
	mer_torus.rings = 36
	mer_torus.ring_segments = 14
	_meridian_band_inst.mesh = mer_torus
	_meridian_band_inst.material_override = brass_mat
	_meridian_band_inst.position = Vector3.ZERO
	_meridian_band_inst.rotation = Vector3(PI * 0.5, 0.0, 0.0)

	_sync_interactable()


func _ensure_mesh_child(parent_node: Node3D, node_name: String) -> MeshInstance3D:
	var existing := parent_node.get_node_or_null(node_name) as MeshInstance3D
	if existing != null:
		existing.set_meta(&"whitebox_preserve", true)
		return existing
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.set_meta(&"whitebox_preserve", true)
	parent_node.add_child(mi)
	return mi


func _sync_interactable() -> void:
	_interactable = get_node_or_null("Interactable")
	if _interactable == null:
		_interactable = ACADEMY_INTERACTABLE_SCRIPT.new()
		_interactable.name = "Interactable"
		add_child(_interactable)

	var resolved_title := resolve_title()
	var resolved_verb := resolve_verb()
	_interactable.set("interactable_id", "ball_%s_%d" % [size_preset, get_instance_id()])
	_interactable.set("action_id", get_carry_action_id())
	_interactable.set("title_zh", resolved_title)
	_interactable.set("title_en", resolved_title)
	_interactable.set("verb_zh", resolved_verb)
	_interactable.set("verb_en", resolved_verb)
	_interactable.set("anchor_offset", Vector3(0.0, get_radius() + 0.14, 0.0))
	_interactable.set("enabled", is_carryable() and not _carried)


func _resolve_localized_text(key: String) -> String:
	if key.is_empty():
		return ""
	var translated: String = tr(key)
	if translated == key:
		translated = preload("res://framework/ui/R18n.gd").t(key)
	return translated if not translated.is_empty() else key
