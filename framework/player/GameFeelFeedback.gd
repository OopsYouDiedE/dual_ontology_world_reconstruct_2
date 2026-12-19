class_name GameFeelFeedback
extends RefCounted
## Unified, headless-safe Cross-Mechanism Game-Feel Facade.
## Bridges PhysicsCalculator, BuoyancyAndImpactSolver, MotionFeedbackController,
## ActionInputBuffer, InteractionCues, EcologyWorldState, and visual-only
## Squash/Settle springs so every interactable can emit grounded feedback in 1 line.

const Calc := preload("res://framework/physics/PhysicsCalculator.gd")
const ObjectProfile := preload("res://framework/physics/PhysicalObjectProfile.gd")
const Solver := preload("res://framework/physics/BuoyancyAndImpactSolver.gd")
const Cues := preload("res://framework/audio/InteractionCues.gd")
const SpringMath := preload("res://framework/math/SecondOrderDynamics.gd")

const AUDIO_BANK_NAME := &"_GameFeelAudioBank"
const DEFAULT_MAX_FEEL_DIST_M := 18.0
const DEFAULT_IMPACT_COOLDOWN_MS := 75

static var _cooldown_ms_by_id: Dictionary = {}


## Volume-conserving 3D squash-and-stretch spring for visual-only Node3D children.
## Never modifies collision shapes or physics bodies.
class SquashSpring3D extends RefCounted:
	var base_scale: Vector3 = Vector3.ONE
	var axis: Vector3 = Vector3.UP
	var min_scale: float = 0.68
	var max_scale: float = 1.35
	var _spring: SpringMath = null

	func _init(
		p_base_scale: Vector3 = Vector3.ONE,
		freq_hz: float = 4.8,
		damping_ratio: float = 0.34,
		response: float = 1.4
	) -> void:
		base_scale = p_base_scale if p_base_scale.is_finite() else Vector3.ONE
		_spring = SpringMath.new(freq_hz, damping_ratio, response, 0.0)

	func configure(freq_hz: float, damping_ratio: float, response: float) -> void:
		_spring.configure(freq_hz, damping_ratio, response)

	func reset(visual: Node3D = null) -> void:
		_spring.reset(0.0, 0.0)
		if is_instance_valid(visual):
			visual.scale = base_scale

	## Negative amount = squash along axis; positive amount = stretch along axis.
	func impulse(amount: float, velocity_kick: float = 0.0) -> void:
		if not is_finite(amount):
			return
		_spring.y = clampf(_spring.y + amount, -0.32, 0.32)
		if is_finite(velocity_kick) and velocity_kick != 0.0:
			_spring.impulse(velocity_kick)

	## Steps the spring toward rest (0.0) and applies volume-conserving scale to visual.
	## Returns true while still animating, false once settled cleanly at rest.
	func step(visual: Node3D, dt: float) -> bool:
		var disp := _spring.step(dt, 0.0)
		if _spring.is_settled(0.0, 0.0005, 0.002):
			_spring.reset(0.0, 0.0)
			if is_instance_valid(visual):
				visual.scale = base_scale
			return false
		if is_instance_valid(visual):
			visual.scale = compute_volume_conserving_scale(base_scale, disp, min_scale, max_scale)
		return true

	static func compute_volume_conserving_scale(
		p_base: Vector3,
		disp: float,
		p_min: float = 0.68,
		p_max: float = 1.35
	) -> Vector3:
		var sy := clampf(1.0 + disp, p_min, p_max)
		var sxz := 1.0 / sqrt(maxf(sy, 0.1))
		return Vector3(p_base.x * sxz, p_base.y * sy, p_base.z * sxz)


## Lightweight mechanical recoil / settle spring backed by SecondOrderDynamics.
class SettleSpring extends RefCounted:
	var _spring: SpringMath = null

	func _init(freq_hz: float = 4.2, damping_ratio: float = 0.62, response: float = 0.8, initial: float = 0.0) -> void:
		_spring = SpringMath.new(freq_hz, damping_ratio, response, initial)

	func configure(freq_hz: float, damping_ratio: float, response: float) -> void:
		_spring.configure(freq_hz, damping_ratio, response)

	func reset(initial_value: float = 0.0, vel: float = 0.0) -> void:
		_spring.reset(initial_value, vel)

	func impulse(delta_v: float) -> void:
		_spring.impulse(delta_v)

	func step(dt: float, target: float = 0.0) -> float:
		return _spring.step(dt, target)

	func value() -> float:
		return _spring.y

	func velocity() -> float:
		return _spring.yd

	func is_settled(target: float = 0.0, pos_eps: float = 0.0005, vel_eps: float = 0.002) -> bool:
		return _spring.is_settled(target, pos_eps, vel_eps)


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func cue_for_material(material_id: StringName) -> StringName:
	match material_id:
		&"iron", &"brass", &"metal", &"steel":
			return &"impact_metal"
		&"stone", &"concrete", &"brick", &"glass":
			return &"impact_stone"
		&"cloth", &"fabric", &"paper", &"mattress":
			return &"impact_fabric"
		&"water":
			return &"water_plunge"
		_:
			return &"impact_wood"


static func resolve_player(caller: Node) -> Node:
	if caller == null:
		return null
	if caller.has_method("add_camera_trauma") and caller.has_method("kick_fov"):
		return caller
	if not caller.is_inside_tree():
		return null
	var tree := caller.get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"player")


static func resolve_ecology(caller: Node) -> Node:
	if caller == null or not caller.is_inside_tree():
		return null
	var tree := caller.get_tree()
	if tree == null:
		return null
	var grouped := tree.get_first_node_in_group(&"ecology_world_state")
	if is_instance_valid(grouped):
		return grouped
	var root := tree.current_scene if tree.current_scene != null else tree.root
	if is_instance_valid(root):
		var found := root.find_child("EcologyWorldState", true, false)
		if is_instance_valid(found) and found.has_method("emit_sound"):
			return found
	return null


static func _get_audio_bank(caller: Node) -> Cues:
	if Engine.is_editor_hint() or is_headless():
		return null
	if caller == null or not caller.is_inside_tree():
		return null
	var tree := caller.get_tree()
	if tree == null:
		return null
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	if not is_instance_valid(host):
		return null
	var holder := host.get_node_or_null(NodePath(String(AUDIO_BANK_NAME)))
	if is_instance_valid(holder) and holder.has_meta(&"cues"):
		return holder.get_meta(&"cues") as Cues
	holder = Node.new()
	holder.name = String(AUDIO_BANK_NAME)
	var bank := Cues.new()
	holder.set_meta(&"cues", bank)
	host.add_child(holder)
	bank.setup(holder, -8.0, 8)
	return bank


static func _check_and_mark_cooldown(caller: Node, cooldown_ms: int) -> bool:
	if caller == null or cooldown_ms <= 0:
		return true
	var id := caller.get_instance_id()
	var now := Time.get_ticks_msec()
	var last: int = int(_cooldown_ms_by_id.get(id, -1000000))
	if now - last < cooldown_ms:
		return false
	_cooldown_ms_by_id[id] = now
	if _cooldown_ms_by_id.size() > 256:
		_cooldown_ms_by_id.clear()
		_cooldown_ms_by_id[id] = now
	return true


static func _distance_falloff(player: Node, world_pos: Vector3, max_dist: float) -> float:
	if not is_instance_valid(player) or not (player is Node3D):
		return 1.0
	var p3d := player as Node3D
	var dist := p3d.global_position.distance_to(world_pos)
	return clampf(1.0 - dist / maxf(max_dist, 0.5), 0.0, 1.0)


## Direct camera feedback helper (trauma, FOV impulse, directional micro-punch, optional visual hitstop).
## Safe no-op if no player is found; never touches Engine.time_scale.
static func emit_camera_feedback(
	caller_or_player: Node,
	trauma: float = 0.0,
	fov_kick_deg: float = 0.0,
	punch_world: Vector3 = Vector3.ZERO,
	hitstop_sec: float = 0.0
) -> Dictionary:
	var out := {
		"applied": false,
		"trauma_added": 0.0,
		"fov_kick_deg": 0.0,
		"punch_world": Vector3.ZERO,
		"hitstop_sec": 0.0,
	}
	if Engine.is_editor_hint():
		return out
	var player := resolve_player(caller_or_player)
	if not is_instance_valid(player):
		return out
	out["applied"] = true
	if trauma > 0.0 and is_finite(trauma) and player.has_method("add_camera_trauma"):
		var clamped_trauma := clampf(trauma, 0.0, 0.65)
		player.call("add_camera_trauma", clamped_trauma)
		out["trauma_added"] = clamped_trauma
	if absf(fov_kick_deg) > 0.001 and is_finite(fov_kick_deg) and player.has_method("kick_fov"):
		var clamped_fov := clampf(fov_kick_deg, -12.0, 14.0)
		player.call("kick_fov", clamped_fov)
		out["fov_kick_deg"] = clamped_fov
	if punch_world.is_finite() and not punch_world.is_zero_approx() and player.has_method("punch_camera"):
		player.call("punch_camera", punch_world.normalized(), minf(punch_world.length(), 0.12))
		out["punch_world"] = punch_world
	if hitstop_sec > 0.0 and is_finite(hitstop_sec) and not is_headless() and player.has_method("trigger_hitstop"):
		var clamped_hs := clampf(hitstop_sec, 0.0, 0.075)
		player.call("trigger_hitstop", clamped_hs)
		out["hitstop_sec"] = clamped_hs
	return out


## Unified 1-line physical impact feedback:
## Evaluates PhysicsCalculator/BuoyancyAndImpactSolver, drives distance-attenuated
## camera trauma & punch, velocity/material-mapped audio, and EcologyWorldState sound.
static func impact(
	caller: Node,
	world_pos: Vector3,
	rel_velocity_mps: float,
	profile: ObjectProfile = null,
	opts: Dictionary = {}
) -> Dictionary:
	var eval := Solver.evaluate_impact(
		profile,
		rel_velocity_mps,
		float(opts.get("surface_loudness", 0.65)),
		float(opts.get("surface_restitution", 0.0))
	)
	eval["trauma_added"] = 0.0
	eval["fov_kick_deg"] = 0.0
	eval["cue_played"] = &""
	eval["ecology_emitted"] = false
	eval["throttled"] = false

	if Engine.is_editor_hint():
		return eval

	var cooldown_ms := int(opts.get("cooldown_ms", DEFAULT_IMPACT_COOLDOWN_MS))
	if not bool(opts.get("ignore_cooldown", false)) and not _check_and_mark_cooldown(caller, cooldown_ms):
		eval["throttled"] = true
		return eval

	var intensity: float = float(eval.get("intensity_01", 0.0))
	if intensity <= 0.01:
		return eval

	var player: Node = opts.get("player", null) as Node
	if not is_instance_valid(player):
		player = resolve_player(caller)
	var max_dist := float(opts.get("max_feel_dist_m", DEFAULT_MAX_FEEL_DIST_M))
	var falloff := _distance_falloff(player, world_pos, max_dist)

	var trauma_mult := float(opts.get("trauma_mult", 1.0))
	var trauma := clampf(0.04 + 0.34 * pow(intensity, 1.25), 0.0, 0.45) * falloff * trauma_mult
	var normal: Vector3 = opts.get("normal", Vector3.UP)
	var punch_strength := float(opts.get("punch_mult", 0.032)) * intensity * falloff
	var punch_vec := (normal.normalized() * punch_strength) if (normal.is_finite() and not normal.is_zero_approx()) else Vector3.ZERO
	var fov_kick := float(opts.get("fov_kick_deg", 0.0)) * falloff
	var hitstop := 0.0
	if bool(opts.get("allow_hitstop", false)) and intensity >= 0.72 and falloff >= 0.75:
		hitstop = lerpf(0.024, 0.048, clampf((intensity - 0.72) / 0.28, 0.0, 1.0))

	var cam_res := emit_camera_feedback(player, trauma, fov_kick, punch_vec, hitstop)
	eval["trauma_added"] = cam_res["trauma_added"]
	eval["fov_kick_deg"] = cam_res["fov_kick_deg"]

	var mat_id: StringName = profile.material_id if profile != null else StringName(opts.get("material_id", &"wood"))
	var cue_name: StringName = StringName(opts.get("cue", cue_for_material(mat_id)))
	var mass_kg := profile.get_effective_mass_kg() if profile != null else float(opts.get("mass_kg", 5.0))
	var bank := _get_audio_bank(caller)
	if bank != null and bank.play_named_scaled(cue_name, world_pos, intensity, mass_kg):
		eval["cue_played"] = cue_name
	elif is_headless():
		eval["cue_played"] = cue_name

	if not bool(opts.get("silent_ecology", false)):
		var eco: Node = opts.get("ecology", null) as Node
		if not is_instance_valid(eco):
			eco = resolve_ecology(caller)
		if is_instance_valid(eco) and eco.has_method("emit_sound"):
			var radius: float = float(eval.get("alert_radius_m", 0.0))
			if radius > 0.0:
				eco.call("emit_sound", world_pos, radius, intensity, caller)
				eval["ecology_emitted"] = true

	var squash: Variant = opts.get("squash_spring", null)
	if squash != null and squash.has_method("impulse"):
		squash.call("impulse", -clampf(0.06 + 0.20 * intensity, 0.04, 0.28))

	return eval


## Unified 1-line launch feedback (SpringMattress, Seesaw, WaterSeesaw, Swing dismount, Grapple zip).
static func launch(
	caller: Node,
	actor: Node,
	launch_velocity: Vector3,
	cue: StringName = &"spring_boing",
	opts: Dictionary = {}
) -> Dictionary:
	var speed := launch_velocity.length() if launch_velocity.is_finite() else 0.0
	var out := {
		"speed": speed,
		"trauma_added": 0.0,
		"fov_kick_deg": 0.0,
		"cue_played": &"",
		"ecology_emitted": false,
	}
	if Engine.is_editor_hint() or speed <= 0.05:
		return out

	var boost_mult := float(opts.get("boost_mult", 1.0))
	var fov_kick := clampf((speed - 3.5) * 0.85, 0.0, 8.5) * boost_mult
	var trauma := clampf(0.06 + (speed / 14.0) * 0.16, 0.0, 0.26) * boost_mult
	var dir := launch_velocity.normalized()
	var punch := dir * clampf(0.015 + (speed / 14.0) * 0.030, 0.01, 0.055)
	var hitstop := float(opts.get("hitstop", 0.0))
	if hitstop <= 0.0 and bool(opts.get("allow_hitstop", false)) and speed >= 9.0:
		hitstop = 0.030

	var target_player := actor if (is_instance_valid(actor) and actor.has_method("kick_fov")) else resolve_player(caller)
	var pos: Vector3 = (caller as Node3D).global_position if caller is Node3D else Vector3.ZERO
	if is_instance_valid(target_player):
		var falloff := 1.0 if target_player == actor else _distance_falloff(target_player, pos, DEFAULT_MAX_FEEL_DIST_M)
		var cam_res := emit_camera_feedback(target_player, trauma * falloff, fov_kick * falloff, punch * falloff, hitstop * falloff)
		out["trauma_added"] = cam_res["trauma_added"]
		out["fov_kick_deg"] = cam_res["fov_kick_deg"]

	var inten := clampf(speed / 11.0, 0.18, 1.0)
	var bank := _get_audio_bank(caller)
	if bank != null and bank.play_named_scaled(cue, pos, inten, float(opts.get("mass_kg", 8.0))):
		out["cue_played"] = cue
	elif is_headless():
		out["cue_played"] = cue

	if not bool(opts.get("silent_ecology", false)):
		var eco: Node = opts.get("ecology", null) as Node
		if not is_instance_valid(eco):
			eco = resolve_ecology(caller)
		if is_instance_valid(eco) and eco.has_method("emit_sound"):
			var radius := clampf(2.5 + speed * 0.85, 2.0, 14.0)
			eco.call("emit_sound", pos, radius, inten * 0.75, caller)
			out["ecology_emitted"] = true

	return out


## Unified 1-line mechanical latch / detent / toggle feedback.
static func latch(
	caller: Node,
	world_pos: Vector3,
	cue: StringName = &"switch_toggle",
	strength: float = 0.35,
	punch_dir: Vector3 = Vector3.ZERO,
	opts: Dictionary = {}
) -> Dictionary:
	var s := clampf(strength if is_finite(strength) else 0.35, 0.0, 1.0)
	var out := {
		"trauma_added": 0.0,
		"fov_kick_deg": 0.0,
		"cue_played": &"",
	}
	if Engine.is_editor_hint():
		return out
	var player := resolve_player(caller)
	var falloff := _distance_falloff(player, world_pos, float(opts.get("max_feel_dist_m", 10.0)))
	var punch := (punch_dir.normalized() * (0.022 * s * falloff)) if (punch_dir.is_finite() and not punch_dir.is_zero_approx()) else Vector3.ZERO
	var cam_res := emit_camera_feedback(player, 0.12 * s * falloff, 1.4 * s * falloff, punch, 0.0)
	out["trauma_added"] = cam_res["trauma_added"]
	out["fov_kick_deg"] = cam_res["fov_kick_deg"]

	var bank := _get_audio_bank(caller)
	if bank != null and bank.play_named_scaled(cue, world_pos, maxf(0.2, s), float(opts.get("mass_kg", 4.0))):
		out["cue_played"] = cue
	elif is_headless():
		out["cue_played"] = cue
	return out


## Cadence-driven roll/slide/creak feedback ticker (Handcart, Ball, SwivelChair, PulleyBasket, Swing).
## Returns true on frames where a cadence tick fired.
static func roll_or_slide_tick(
	caller: Node,
	world_pos: Vector3,
	speed_mps: float,
	profile: ObjectProfile,
	cadence_state: Dictionary,
	dt: float,
	opts: Dictionary = {}
) -> bool:
	if Engine.is_editor_hint() or dt <= 0.0 or not is_finite(speed_mps):
		return false
	var speed := absf(speed_mps)
	if speed < float(opts.get("min_speed", 0.25)):
		return false
	var step_dist := maxf(float(opts.get("step_distance", 0.45)), 0.08)
	var accum := float(cadence_state.get("dist", 0.0)) + speed * dt
	if accum < step_dist:
		cadence_state["dist"] = accum
		return false
	cadence_state["dist"] = fmod(accum, step_dist)

	var cue_name: StringName = StringName(opts.get("cue", &"wheel_roll_tick"))
	var inten := clampf(speed / 4.5, 0.12, 0.78)
	var mass_kg := profile.get_effective_mass_kg() if profile != null else 10.0
	var bank := _get_audio_bank(caller)
	if bank != null:
		bank.play_named_scaled(cue_name, world_pos, inten, mass_kg, 0.08)

	if bool(opts.get("player_coupled", false)):
		emit_camera_feedback(caller, 0.025 * inten, 0.0, Vector3.ZERO, 0.0)

	if not bool(opts.get("silent_ecology", false)) and speed >= 0.8:
		var eco := resolve_ecology(caller)
		if is_instance_valid(eco) and eco.has_method("emit_sound"):
			var loudness := profile.acoustic_loudness if profile != null else 0.55
			var radius := clampf(1.5 + speed * loudness * 1.6, 1.0, 8.0)
			eco.call("emit_sound", world_pos, radius, inten * 0.45, caller)
	return true


static func buffer_action(actor: Node, action: StringName, window_sec: float = -1.0) -> void:
	if not is_instance_valid(actor) or action == &"":
		return
	if actor.has_method("buffer_prop_action"):
		actor.call("buffer_prop_action", action, window_sec)


static func consume_action(actor: Node, action: StringName) -> bool:
	if not is_instance_valid(actor) or action == &"":
		return false
	if actor.has_method("consume_prop_action"):
		return bool(actor.call("consume_prop_action", action))
	return false


static func grant_coyote(actor: Node, duration: float = -1.0) -> void:
	if not is_instance_valid(actor):
		return
	if actor.has_method("grant_coyote_grace"):
		actor.call("grant_coyote_grace", duration)
