@tool
extends Node3D
## A tethered practice ball in the umbrella bay. Local -Z points at the hoop.
enum Phase { IDLE, COUNT, INCOMING, RETURNING, REST }
const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
const Cues := preload("res://framework/audio/InteractionCues.gd")
const FeelFeedback := preload("res://framework/player/GameFeelFeedback.gd")
const HOOP := Vector3(0.0, 1.59, -6.8)
const FLIGHT := 0.68
const ORB := 0.164
const RING := 0.86
const MARK_RADIUS := 0.86
const MARK_FORGIVING_RADIUS := 1.06
const MARK_LEAVE_HARD_RADIUS := 1.75
const OFF_MARK_GRACE := 0.26

var phase := Phase.IDLE
var score := 0
var streak := 0
var ball: RigidBody3D
var _umbrella: Node
var _audio := Cues.new()
var _board := Label3D.new()
var _stripe: StandardMaterial3D
var _lamps: Array[MeshInstance3D] = []
var _gold: StandardMaterial3D
var _dim: StandardMaterial3D
var _mark_ring: MeshInstance3D
var _hoop_rim: MeshInstance3D
var _mark_spring: FeelFeedback.SquashSpring3D
var _rim_spring: FeelFeedback.SquashSpring3D
var _elapsed := 0.0
var _beat := 0
var _last := Vector3.ZERO
var _off_mark_timer := 0.0
var _was_on_mark := false
var _last_teleport_result: Dictionary = {}


func _ready() -> void:
	_umbrella = get_node("../Umbrella")
	set_meta(&"whitebox_preserve", true)
	_mark_spring = FeelFeedback.SquashSpring3D.new(Vector3.ONE, 5.5, 0.38, 1.25)
	_rim_spring = FeelFeedback.SquashSpring3D.new(Vector3.ONE, 6.2, 0.34, 1.35)
	_build()
	_reset_ball()
	if not Engine.is_editor_hint():
		_audio.setup(self)
		_umbrella.intercepted.connect(_contact)


func _build() -> void:
	var iron := Finish.finish(Finish.iron, 0.25, 0.48)
	var brass := Finish.hardware()
	_gold = _umbrella._make_mat(Finish.focus, 1.36)
	_dim = _umbrella._make_mat(Finish.iron)
	_stripe = _umbrella._make_mat(Finish.valid, 0.44)
	_mark_ring = _umbrella._add_torus(self, "Position", 0.80, 0.87, Vector3.UP * 0.012, _stripe)
	for side in [-1, 1]:
		_umbrella._add_box(self, "Sideline", Vector3(0.039, 0.008, 6.82), Vector3(side * 1.05, 0.009, -3.4), _stripe)
		for i in 3:
			_umbrella._add_box(self, "Timing", Vector3(0.28, 0.012, 0.055), Vector3(side * 0.91, 0.011, -1.63 - i * 1.48), brass)
	_hoop_rim = _umbrella._add_torus(self, "Rim", RING, RING + 0.13, HOOP, brass, Vector3(90, 0, 0))
	_umbrella._add_torus(self, "Ready", RING + 0.036, RING + 0.092, HOOP + Vector3.BACK * 0.066, _stripe, Vector3(90, 0, 0))
	_umbrella._add_cyl(self, "Post", 0.068, 0.116, 0.75, Vector3(0, 0.375, HOOP.z), iron)
	_umbrella._add_cyl(self, "Foot", 0.41, 0.54, 0.13, Vector3(0, 0.065, HOOP.z), brass)
	_umbrella._add_box(self, "Score", Vector3(2.85, 0.81, 0.12), Vector3(0, 4.32, HOOP.z), _dim, true)
	for side in [-1, 1]:
		_umbrella._add_box(self, "Upright", Vector3(0.071, 4.03, 0.071), Vector3(side * 1.12, 2.015, HOOP.z), iron, true)
		_umbrella._add_box(self, "Tie", Vector3(0.22, 0.073, 0.069), Vector3(side * 1.02, HOOP.y, HOOP.z), brass)
	# Leave the center clear. The rim and frame can be struck or grappled.
	var rim := StaticBody3D.new()
	rim.position = HOOP
	add_child(rim)
	for i in 16:
		var arc := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.36, 0.135, 0.13)
		arc.shape = shape
		arc.rotation.z = TAU * i / 16.0
		arc.position = arc.basis.y * (RING + 0.065)
		rim.add_child(arc)
	for i in 3:
		_lamps.append(_umbrella._add_cyl(self, "Count", 0.068, 0.068, 0.02, Vector3((i - 1) * 0.26, 4.025, HOOP.z + 0.069), _dim, 16, Vector3(90, 0, 0)))
	add_child(_board)
	_board.position = Vector3(0, 4.403, HOOP.z + 0.07)
	_board.font_size = 80
	_board.pixel_size = 0.00298
	_board.modulate = Color("fff5d5")
	_board.outline_size = 5
	_board.text = "开伞回球\n站进圆圈"
	var floor_label := Label3D.new()
	add_child(floor_label)
	floor_label.rotation.x = -PI / 2
	floor_label.position = Vector3(0, 0.016, 1.18)
	floor_label.text = "开伞回球"
	floor_label.pixel_size = 0.0034
	floor_label.font_size = 86
	floor_label.modulate = Finish.iron
	floor_label.outline_size = 0
	_make_ball()


func _make_ball() -> void:
	ball = RigidBody3D.new()
	ball.name = "PracticeBall"
	ball.mass = 1.2
	ball.continuous_cd = true
	ball.collision_layer = 4
	ball.collision_mask = 7
	ball.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	ball.linear_damp = 0.0
	ball.position = HOOP
	var mesh := SphereMesh.new()
	mesh.radius = ORB
	mesh.height = 2.0 * ORB
	var outer := MeshInstance3D.new()
	outer.mesh = mesh
	outer.material_override = _umbrella._make_mat(Color("eb5b24"), 0.65)
	outer.set_meta(&"whitebox_preserve", true)
	ball.add_child(outer)
	var shape := SphereShape3D.new()
	shape.radius = ORB
	var collider := CollisionShape3D.new()
	collider.shape = shape
	ball.add_child(collider)
	_umbrella._add_torus(ball, "Seam", ORB - 0.013, ORB + 0.005, Vector3.ZERO, _gold, Vector3(35, 0, 35))
	add_child(ball)


func _reset_ball() -> void:
	ball.freeze = true
	ball.collision_layer = 0
	ball.collision_mask = 0
	ball.position = HOOP
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO


func _can_engage_lane() -> bool:
	if not is_instance_valid(_umbrella) or not _umbrella.held or not _umbrella.model.visible:
		return false
	var parent := get_parent()
	if is_instance_valid(parent) and parent.has_method("_has_active_modal") and parent._has_active_modal():
		return false
	return is_instance_valid(_umbrella.actor)


func _on_mark() -> bool:
	if not _can_engage_lane():
		return false
	var actor: ShoulderPlayer3D = _umbrella.actor
	var feet := to_local(actor.global_position)
	var planar := feet.slide(Vector3.UP).length()
	var radius := MARK_FORGIVING_RADIUS if phase != Phase.IDLE else MARK_RADIUS
	return planar < radius and absf(feet.y) < 0.24 and actor.is_on_floor()


func _within_grace_zone() -> bool:
	if not _can_engage_lane():
		return false
	var actor: ShoulderPlayer3D = _umbrella.actor
	var feet := to_local(actor.global_position)
	return feet.slide(Vector3.UP).length() < MARK_LEAVE_HARD_RADIUS and absf(feet.y) < 0.72


## Smooth anti-disorientation return teleport back onto the ReturnLane mark facing the hoop.
## Uses ShoulderPlayer3D.teleport_with_transition() when available, falling back to a graceful
## FOV pulse + momentum rotation when called on custom/minimal actors.
func return_actor_to_mark(actor: Node = null, preserve_momentum := true) -> Dictionary:
	var target_actor: Node = actor if is_instance_valid(actor) else (_umbrella.actor if is_instance_valid(_umbrella) else null)
	var out := {
		"teleported": false,
		"used_transition": false,
		"target_pos": Vector3.ZERO,
		"target_yaw": 0.0,
		"fov_pulse_deg": 4.8,
		"cue_played": &"",
	}
	if not is_instance_valid(target_actor) or not (target_actor is Node3D):
		return out
	var target_pos := to_global(Vector3(0.0, 0.02, 0.0))
	var hoop_dir := (to_global(HOOP) - target_pos).slide(Vector3.UP).normalized()
	var target_yaw := atan2(-hoop_dir.x, -hoop_dir.z) if hoop_dir.length_squared() > 0.0001 else 0.0
	out["target_pos"] = target_pos
	out["target_yaw"] = target_yaw

	if target_actor.has_method("teleport_with_transition"):
		target_actor.call(
			"teleport_with_transition",
			target_pos,
			target_yaw,
			-0.14,
			{
				"preserve_velocity": preserve_momentum,
				"fov_pulse_deg": 4.8,
				"trauma": 0.07,
			}
		)
		out["used_transition"] = true
	else:
		var saved_vel := Vector3.ZERO
		var prev_yaw := 0.0
		if "velocity" in target_actor:
			saved_vel = target_actor.velocity
		if "yaw" in target_actor:
			prev_yaw = float(target_actor.yaw)
		if target_actor.has_method("fast_travel_to"):
			target_actor.call("fast_travel_to", target_pos, target_yaw, -0.14)
		else:
			(target_actor as Node3D).global_position = target_pos
			if "yaw" in target_actor:
				target_actor.yaw = target_yaw
		if preserve_momentum and "velocity" in target_actor:
			var yaw_delta := wrapf(target_yaw - prev_yaw, -PI, PI)
			target_actor.velocity = saved_vel.rotated(Vector3.UP, yaw_delta)
		FeelFeedback.emit_camera_feedback(target_actor, 0.07, 4.8, hoop_dir * 0.022, 0.0)

	out["teleported"] = true
	_off_mark_timer = 0.0
	if _mark_spring != null:
		_mark_spring.impulse(0.22, 2.0)
	var latch_res := FeelFeedback.latch(self, target_pos, &"return", 0.55, hoop_dir)
	out["cue_played"] = latch_res.get("cue_played", &"return")
	_last_teleport_result = out
	return out


func get_last_teleport_result() -> Dictionary:
	return _last_teleport_result


func _reset_to_idle() -> void:
	phase = Phase.IDLE
	_off_mark_timer = 0.0
	_reset_ball()
	_lights(0, Finish.valid)
	_board.text = "开伞回球\n站进圆圈"
	streak = 0


func _physics_process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	if _mark_spring != null:
		_mark_spring.step(_mark_ring, dt)
	if _rim_spring != null:
		_rim_spring.step(_hoop_rim, dt)

	var on_mark := _on_mark()
	if on_mark:
		_off_mark_timer = 0.0
		if not _was_on_mark:
			_was_on_mark = true
			if _mark_spring != null:
				_mark_spring.impulse(0.14, 1.2)
			FeelFeedback.latch(self, to_global(Vector3.ZERO), &"tick", 0.22, Vector3.UP)
	else:
		_was_on_mark = false
		if phase != Phase.IDLE:
			if _within_grace_zone():
				_off_mark_timer += dt
				if _off_mark_timer < OFF_MARK_GRACE:
					pass
				else:
					_reset_to_idle()
					return
			else:
				_reset_to_idle()
				return
		else:
			return
	_elapsed += dt
	match phase:
		Phase.IDLE:
			_count()
		Phase.COUNT:
			var beat := mini(3, 1 + int(_elapsed / 0.39))
			if beat != _beat:
				_beat = beat
				_lights(beat, Finish.focus)
				_audio.play(Cues.Cue.TICK, to_global(HOOP), 0.85 + beat * 0.16)
			if _elapsed >= 1.17:
				_serve()
		Phase.INCOMING:
			if _elapsed >= FLIGHT - 0.35 and _elapsed < FLIGHT and _beat == 3:
				_beat = 4
				_audio.play(Cues.Cue.TICK, ball.global_position, 1.55)
				_board.text = "左键  现在开伞"
				_lights(3, Finish.valid)
				if _mark_spring != null:
					_mark_spring.impulse(0.10, 0.9)
			if _elapsed > FLIGHT + 0.27:
				_result("错过了")
		Phase.RETURNING:
			# Require an actual crossing through the hoop, including at high speed.
			var now := ball.position
			if _last.z > HOOP.z and now.z <= HOOP.z:
				var center := _last.lerp(now, (_last.z - HOOP.z) / (_last.z - now.z))
				if center.distance_to(HOOP) <= RING - ORB:
					score += 1
					streak += 1
					_result("回球入环", true)
				else:
					_result("偏出圆环")
			elif _elapsed > 1.05:
				_result("偏出圆环")
			_last = now
		Phase.REST:
			if not ball.freeze and _elapsed >= 0.46:
				_reset_ball()
			if _elapsed >= 1.16:
				_count()


func _count() -> void:
	phase = Phase.COUNT
	_elapsed = 0.0
	_beat = 0
	_board.text = "等球靠近再开伞\n已入环  %02d" % score


func _serve() -> void:
	phase = Phase.INCOMING
	_elapsed = 0.0
	_board.text = "来球"
	var aim := Vector3(0, 1.25, -1.12)
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	ball.collision_layer = 4
	ball.collision_mask = 7
	ball.freeze = false
	ball.sleeping = false
	ball.linear_velocity = global_basis * ((aim - HOOP) / FLIGHT + Vector3.UP * gravity * FLIGHT * 0.5)
	ball.angular_velocity = global_basis * Vector3.RIGHT * 4.6
	_audio.play(Cues.Cue.TOSS, to_global(HOOP))


func _contact(body: RigidBody3D, returned: bool) -> void:
	if body != ball or phase != Phase.INCOMING:
		return
	if returned:
		phase = Phase.RETURNING
		_elapsed = 0.0
		_last = ball.position
		_board.text = "弹回"
		var hoop_dir := (to_global(HOOP) - to_global(Vector3.ZERO)).slide(Vector3.UP).normalized()
		FeelFeedback.emit_camera_feedback(
			_umbrella.actor,
			0.07,
			2.1,
			hoop_dir * 0.024,
			0.024
		)
	else:
		_result("格挡 · 收伞修补")


func _result(copy: String, success := false) -> void:
	phase = Phase.REST
	_elapsed = 0.0
	if success:
		_audio.play(Cues.Cue.RING, to_global(HOOP), minf(1.36, 1.0 + (streak - 1) * 0.06))
		if _rim_spring != null:
			_rim_spring.impulse(0.20, 2.4)
		FeelFeedback.emit_camera_feedback(
			_umbrella.actor,
			0.06,
			1.8,
			Vector3.UP * 0.018,
			0.0
		)
	else:
		streak = 0
	_lights(3 if success else 0, Finish.valid if success else Color("c45738"))
	_board.text = copy + ("\n连续  %02d" % streak if success else "")
	if success:
		_reset_ball()


func _lights(count: int, color: Color) -> void:
	for i in 3:
		_lamps[i].material_override = _gold if i < count else _dim
	_umbrella._set_mat_color(_stripe, color, 1.08 if count == 3 else 0.38)
