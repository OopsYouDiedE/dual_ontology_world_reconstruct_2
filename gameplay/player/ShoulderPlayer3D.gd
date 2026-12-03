extends CharacterBody3D
class_name ShoulderPlayer3D
## The detective in third person: tight over-the-shoulder exploring, with ONE Camera3D whose
## target moves between states (route C of docs/design/desk-calibration-level.md §2):
##   EXPLORE       Explore_OTS: tight shoulder cam (pivot 1.54 m, +0.32 m, arm 1.35 m, vFOV 66°,
##                 near 0.03 m); tighter still in narrow halls (0.26 m / 1.05 m when side clearance
##                 < 1.8 m); F4 = 1P compare (eye 1.62 m, vFOV 68°); hold RMB with the lantern =
##                 "raise and read" (push 0.6 m). Carrying (Explore_Carry): lantern in the LEFT hand,
##                 watch in the RIGHT; both arrive by a 0.22 s cubic-out re-parent, never a respawn.
##   TABLE_FOCUS   Table_Focus_1P: 1P over the desk (42° down, vFOV 50°, near 0.03 m), parallax
##   EXAMINE       Item_Examine_1P: the eye holds; mouse turns the held prop, wheel nearer/farther
## Every hand-over is a 0.20–0.28 s eased blend of the same camera — never a cut, never a second
## camera. The body hides (shadow only) in 1P states. Spring arm: sphere probe r 0.18 m, margin
## 0.08 m, fast-in (λ 22) / slow-out (λ 5.5); below 0.65 m the body dithers out to 15 %.

const Roster := preload("res://gameplay/crossing/Roster.gd")
const Feel := preload("res://framework/level/FeelProfile.gd")
const Stage := preload("res://framework/rendering/AcademyStage.gd")
const CarryHands := preload("CarryHandPose3D.gd")

signal state_changed(state: int)
## Mouse travel while examining (the level turns the held prop).
signal examine_turn(relative: Vector2)
signal examine_zoom(steps: float)
## Survival tool signals (lantern toggle R, pocket watch peek T, lowered gaze X, crouch C/Ctrl).
signal lantern_toggled(lit: bool)
signal watch_inspected()
signal gaze_lowered_changed(lowered: bool)

enum { EXPLORE, TABLE_FOCUS, EXAMINE }
enum { VIEW_SHOULDER, VIEW_FIRST }

# ── body (1.76 m detective, 6.5 heads) ──
const CAPSULE_RADIUS := 0.28
const CAPSULE_HEIGHT := 1.76
const WALK_SPEED := 1.85
const SPRINT_SPEED := 3.4
## 0.12 s to full pace and to a stop: short inertia for precise stops at door frames.
const START_STOP_TIME := 0.12
const TURN_RATE := deg_to_rad(480.0)

# ── shoulder camera ──
const PIVOT_HEIGHT := 1.54
const SHOULDER_X := 0.32
const ARM_LENGTH := 1.35
const OTS_FOV := 66.0
const TIGHT_SHOULDER_X := 0.26
const TIGHT_ARM := 1.05
const TIGHT_CLEARANCE := 1.8
const ARM_PROBE_RADIUS := 0.18
const ARM_MARGIN := 0.08
const LAMBDA_IN := 22.0
const LAMBDA_OUT := 5.5
const DITHER_START := 0.65
const DITHER_END := 0.35
const DITHER_MIN_ALPHA := 0.15
const SHOULDER_SWAP_TIME := 0.25
const OTS_PITCH_MIN := deg_to_rad(-65.0)
const OTS_PITCH_MAX := deg_to_rad(55.0)

# ── first person (compare / focus) ──
const EYE_HEIGHT := 1.62
const FP_FOV := 68.0
const NEAR_EXPLORE := 0.03
const NEAR_FOCUS := 0.03
const FAR_INDOOR := 90.0

# ── focus / examine ──
const FOCUS_IN := 0.26
const FOCUS_OUT := 0.22
const EXAMINE_BLEND := 0.20
const TABLE_FOV := 50.0
## 52°: a 240 mm sheet at 0.34 m fills ≈ 72 % of the screen height (spec 68–75 %).
const EXAMINE_FOV := 52.0
const PARALLAX_YAW := deg_to_rad(26.0)
const PARALLAX_PITCH := deg_to_rad(16.0)
const STAND_IN := 0.25

# ── lantern ──
const LANTERN_READ_PUSH := 0.6
const LANTERN_READ_FOV := 42.0
## Lantern in the LEFT hand, at the hip; within 0.35 m of a wall it draws 0.18 m in to the chest.
const HAND_REST := Vector3(-0.42, 1.08, -0.18)
const HAND_PROBE := 0.35
const HAND_RETRACT := 0.18
const CHEST := Vector3(0.0, 1.05, 0.0)
## Watch in the RIGHT hand, dial turned up and back so the shoulder cam sees it.
const RIGHT_HAND := Vector3(0.36, 0.96, -0.02)
const WATCH_POSE := Vector3(deg_to_rad(18.0), deg_to_rad(-12.0), 0.0)
const LANTERN_RING_GRIP := Transform3D(Basis.IDENTITY, Vector3(0, 0.318, 0))
const HAND_OVER := 0.22

@export_flags_3d_physics var camera_collision_mask := 1
@export var hero_id := "detective"

var state := EXPLORE
var view := VIEW_SHOULDER
var camera: Camera3D
var facing: Node3D
var visual: Node3D
var hand: Node3D
var right_hand: Node3D
var held_lantern: Node3D
var held_watch: Node3D
var controls := true

var yaw := 0.0
var pitch := deg_to_rad(-8.0)
var body_yaw := 0.0
var shoulder_sign := 1.0
var arm := ARM_LENGTH
var tight := 0.0
var lantern_read := 0.0
var sprinting := false

var _shoulder := 1.0
var _char_anim: CharacterAnimator
var _carry_hands: CarryHands
var _blend_from := Transform3D.IDENTITY
var _blend_from_fov := OTS_FOV
var _blend_t := 1.0
var _blend_dur := FOCUS_IN
var _focus_xform := Transform3D.IDENTITY
var _read_from_explore := false
var _examine_xform := Transform3D.IDENTITY
var _has_examine_xform := false
var pivot_height_override := -1.0
var shoulder_x_override := -1.0
var arm_length_override := -1.0
var ots_fov_override := -1.0
## Opt-in survival tool bindings (enabled progressively in WakeRoom and on in expeditions).
var allow_lamp_toggle := false
var allow_watch_peek := false
var allow_gaze_lower := false
var allow_crouch := false
var lantern_lit := true
var gaze_lowered := false
var crouching := false
var _crouch_t := 0.0
var _watch_peek_left := 0.0
var _parallax := Vector2.ZERO
var _stand_from := Vector3.ZERO
var _stand_to := Vector3.ZERO
var _stand_yaw := 0.0
var _stand_t := 1.0
var _hand_tuck := 0.0
var _sway := Vector2.ZERO
var _last_velocity := Vector3.ZERO
var _geoms: Array[GeometryInstance3D] = []
var _fade := 1.0

func _ready() -> void:
	add_to_group(&"player")
	add_to_group(&"env_tracked_body")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = CAPSULE_RADIUS
	capsule.height = CAPSULE_HEIGHT
	shape.shape = capsule
	shape.position.y = CAPSULE_HEIGHT * 0.5
	add_child(shape)
	facing = Node3D.new()
	facing.name = "Facing"
	add_child(facing)
	visual = Node3D.new()
	visual.name = "Visual"
	visual.rotation.y = PI
	facing.add_child(visual)
	if Roster.attach(visual, hero_id):
		_char_anim = visual.get_meta("character_animator", null) as CharacterAnimator
	_collect_geoms()
	hand = Node3D.new()
	hand.name = "LanternHand"
	hand.position = HAND_REST
	facing.add_child(hand)
	right_hand = Node3D.new()
	right_hand.name = "WatchHand"
	right_hand.position = RIGHT_HAND
	right_hand.rotation = WATCH_POSE
	facing.add_child(right_hand)
	var skeleton := visual.get_meta("skeleton", null) as Skeleton3D if visual.has_meta("skeleton") else null
	if skeleton != null:
		_carry_hands = CarryHands.new()
		_carry_hands.name = "CarryHandPose"
		_carry_hands.configure(skeleton, facing, hand, right_hand)
		skeleton.add_child(_carry_hands)
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.top_level = true
	camera.near = NEAR_EXPLORE
	camera.far = FAR_INDOOR
	camera.fov = OTS_FOV
	add_child(camera)
	camera.make_current()
	body_yaw = yaw
	facing.rotation.y = body_yaw
	camera.global_transform = _explore_target()

func _collect_geoms() -> void:
	_geoms.clear()
	for n in visual.find_children("*", "GeometryInstance3D", true, false):
		_geoms.append(n as GeometryInstance3D)

# ── public API ───────────────────────────────────────────────────────────────

func spawn_at(feet: Vector3, look_yaw: float) -> void:
	global_position = feet
	yaw = look_yaw
	body_yaw = look_yaw
	velocity = Vector3.ZERO
	if is_instance_valid(facing):
		facing.rotation.y = body_yaw
	if is_instance_valid(camera):
		camera.global_transform = _explore_target()
		_blend_t = 1.0

func set_view(v: int) -> void:
	if v == view or state != EXPLORE:
		return
	_begin_blend(0.30)
	view = v
	_apply_body_visibility()

func toggle_view() -> void:
	set_view(VIEW_FIRST if view == VIEW_SHOULDER else VIEW_SHOULDER)

func swap_shoulder() -> void:
	shoulder_sign = -shoulder_sign

## Fly into the desk: the body steps to `stand_feet` facing `stand_yaw` (0.25 s) while the one
## camera eases (0.28 s cubic out) into `eye` (its basis looks at the desk).
func enter_table_focus(eye: Transform3D, stand_feet: Vector3, stand_yaw: float) -> void:
	_focus_xform = eye
	_parallax = Vector2.ZERO
	_stand_from = global_position
	_stand_to = stand_feet
	_stand_yaw = stand_yaw
	_stand_t = 0.0
	velocity = Vector3.ZERO
	_begin_blend(FOCUS_IN)
	_set_state(TABLE_FOCUS)

func enter_examine(eye: Transform3D = Transform3D.IDENTITY, use_eye := false) -> void:
	if state == TABLE_FOCUS:
		_examine_xform = eye
		_has_examine_xform = use_eye
		_begin_blend(EXAMINE_BLEND)
		_set_state(EXAMINE)

## Inspect from the current physical eye without the table-focus foot snap.
func enter_first_person_examine(eye: Transform3D) -> void:
	if state != EXPLORE:
		return
	_read_from_explore = true
	_focus_xform = eye
	velocity = Vector3.ZERO
	_begin_blend(EXAMINE_BLEND)
	_set_state(EXAMINE)

func leave_examine() -> void:
	if state == EXAMINE:
		_begin_blend(0.22)
		var resume := EXPLORE if _read_from_explore else TABLE_FOCUS
		_read_from_explore = false
		_set_state(resume)

func leave_focus() -> void:
	if state == EXPLORE:
		return
	# Back behind the shoulder, looking where the desk eye looked.
	yaw = body_yaw
	pitch = deg_to_rad(-14.0)
	_begin_blend(FOCUS_OUT)
	_set_state(EXPLORE)

## The eye in table focus / examine: where to hold an examined prop.
func eye_transform() -> Transform3D:
	return camera.global_transform

## Both methods take a live prop and return the existing 0.22 s reparent tween.
## `prop_grip` is the contact frame in prop-local space: it will align with the hand socket.
## The default matches DeskLantern3D's ring; a revised prop can pass its own grip marker transform.
func hold_lantern(lantern: Node3D, prop_grip: Transform3D = LANTERN_RING_GRIP) -> Tween:
	held_lantern = lantern
	if _carry_hands != null:
		_carry_hands.set_item(0, lantern)
	return _hand_over(lantern, hand, prop_grip.affine_inverse())

## The default supports a dial-up watch with XII along the prop's local -Z.
func hold_watch(watch: Node3D, prop_grip: Transform3D = Transform3D.IDENTITY) -> Tween:
	held_watch = watch
	if _carry_hands != null:
		_carry_hands.set_item(1, watch)
	return _hand_over(watch, right_hand, prop_grip.affine_inverse())

func _hand_over(n: Node3D, socket: Node3D, grip: Transform3D) -> Tween:
	if n.get_parent() == null:
		socket.add_child(n)
	elif n.get_parent() != socket:
		n.reparent(socket, true)
	var tw := create_tween().bind_node(n).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "transform", grip, HAND_OVER)
	return tw

func set_lantern_lit(lit: bool) -> void:
	if not is_instance_valid(held_lantern):
		return
	lantern_lit = lit
	if "lit" in held_lantern:
		held_lantern.lit = lit
	lantern_toggled.emit(lit)

func toggle_lantern() -> bool:
	if not _lantern_is_carried():
		return lantern_lit
	set_lantern_lit(not lantern_lit)
	return lantern_lit

func peek_watch(duration := 1.2) -> bool:
	if not is_instance_valid(held_watch):
		return false
	_watch_peek_left = maxf(_watch_peek_left, duration)
	watch_inspected.emit()
	return true

func set_gaze_lowered(lowered: bool) -> void:
	if gaze_lowered == lowered:
		return
	gaze_lowered = lowered
	if lowered:
		pitch = minf(pitch, deg_to_rad(-28.0))
	gaze_lowered_changed.emit(lowered)

func set_crouching(down: bool) -> void:
	crouching = down

func is_first_person() -> bool:
	return state != EXPLORE or view == VIEW_FIRST

func snapshot() -> Dictionary:
	return {
		"state": ["explore", "table_focus", "examine"][state],
		"view": "first" if view == VIEW_FIRST else "shoulder",
		"fov": camera.fov, "near": camera.near, "far": camera.far,
		"arm": arm, "tight": tight, "shoulder": _shoulder, "lantern_read": lantern_read,
		"lantern_lit": lantern_lit, "gaze_lowered": gaze_lowered, "crouching": crouching,
		"blend": _blend_t, "fade": _fade, "position": global_position,
		"camera": camera.global_position, "hand_tuck": _hand_tuck,
	}

# ── input ────────────────────────────────────────────────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if not controls:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif state == EXAMINE and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			examine_zoom.emit(1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
	elif event is InputEventKey and event.pressed and not event.echo and state == EXPLORE:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_R and allow_lamp_toggle and _lantern_is_carried():
			toggle_lantern()
			get_viewport().set_input_as_handled()
		elif k == KEY_T and allow_watch_peek and is_instance_valid(held_watch):
			peek_watch()
			get_viewport().set_input_as_handled()
		elif k == KEY_X and allow_gaze_lower:
			set_gaze_lowered(not gaze_lowered)
			get_viewport().set_input_as_handled()
		elif k == KEY_C and allow_crouch:
			set_crouching(not crouching)
			get_viewport().set_input_as_handled()

## Raw 1:1 look (no smoothing, no acceleration).
func look(relative: Vector2) -> void:
	match state:
		EXPLORE:
			yaw = wrapf(yaw - relative.x * Stage.LOOK_SENSITIVITY, -PI, PI)
			var lo := -Stage.PITCH_LIMIT if view == VIEW_FIRST else OTS_PITCH_MIN
			var hi := Stage.PITCH_LIMIT if view == VIEW_FIRST else OTS_PITCH_MAX
			if gaze_lowered:
				hi = minf(hi, deg_to_rad(-22.0))
			pitch = clampf(pitch - relative.y * Stage.LOOK_SENSITIVITY, lo, hi)
		TABLE_FOCUS:
			_parallax.x = clampf(_parallax.x - relative.x * Stage.LOOK_SENSITIVITY, -PARALLAX_YAW, PARALLAX_YAW)
			_parallax.y = clampf(_parallax.y - relative.y * Stage.LOOK_SENSITIVITY, -PARALLAX_PITCH, PARALLAX_PITCH)
		EXAMINE:
			examine_turn.emit(relative)

# ── simulation ───────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	var wish := Vector3.ZERO
	sprinting = false
	if controls and state == EXPLORE:
		var axes := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		wish = Vector3(axes.x, 0.0, axes.y).rotated(Vector3.UP, yaw)
		sprinting = Input.is_key_pressed(KEY_SHIFT) and not wish.is_zero_approx()
	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	var accel := SPRINT_SPEED / START_STOP_TIME
	var planar := Feel.step_planar_velocity(Vector2(velocity.x, velocity.z),
		Vector2(wish.x, wish.z) * speed, delta, is_on_floor(), accel, accel * 1.4, accel, Feel.AIR_CONTROL, false)
	if state != EXPLORE:
		planar = Vector2.ZERO
	velocity.x = planar.x
	velocity.z = planar.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	if _stand_t < 1.0:
		_stand_t = minf(_stand_t + delta / STAND_IN, 1.0)
		var k := 1.0 - pow(1.0 - _stand_t, 3.0)
		global_position = _stand_from.lerp(_stand_to, k)
		body_yaw = lerp_angle(body_yaw, _stand_yaw, k)
	else:
		move_and_slide()
	var moving := Vector2(velocity.x, velocity.z)
	# Face the way you walk, turning at ≤ 480°/s: tight turns, no wide arcs into the walls.
	if moving.length() > 0.15 and state == EXPLORE:
		var want := atan2(-moving.x, -moving.y)
		body_yaw = _turn_toward(body_yaw, want, TURN_RATE * delta)
	elif state == EXPLORE and (lantern_read > 0.5 or view == VIEW_FIRST):
		body_yaw = _turn_toward(body_yaw, yaw, TURN_RATE * delta)
	facing.rotation.y = body_yaw
	if _char_anim != null:
		_char_anim.drive_locomotion(moving.length(), delta)
	_update_hand(delta)
	_last_velocity = velocity

func _process(delta: float) -> void:
	var read_target := 1.0 if (state == EXPLORE and view == VIEW_SHOULDER and _lantern_is_carried()
		and controls and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) else 0.0
	lantern_read = move_toward(lantern_read, read_target, delta / 0.25)
	_crouch_t = move_toward(_crouch_t, 1.0 if (crouching and state == EXPLORE) else 0.0, delta / 0.22)
	if _watch_peek_left > 0.0:
		_watch_peek_left = maxf(0.0, _watch_peek_left - delta)
		right_hand.position = right_hand.position.lerp(Vector3(0.24, 1.24, -0.26), minf(1.0, delta * 12.0))
	else:
		right_hand.position = right_hand.position.lerp(RIGHT_HAND, minf(1.0, delta * 10.0))
	if _carry_hands != null:
		_carry_hands.read_amount = lantern_read
	_shoulder = move_toward(_shoulder, shoulder_sign, delta * 2.0 / SHOULDER_SWAP_TIME)
	var target := _state_target(delta)
	var target_fov := _state_fov()
	if _blend_t < 1.0:
		_blend_t = minf(_blend_t + delta / _blend_dur, 1.0)
		var k := 1.0 - pow(1.0 - _blend_t, 3.0)
		camera.global_transform = _blend_from.interpolate_with(target, k)
		camera.fov = lerpf(_blend_from_fov, target_fov, k)
	else:
		camera.global_transform = target
		camera.fov = target_fov
	camera.near = NEAR_EXPLORE if state == EXPLORE else NEAR_FOCUS
	_update_fade()

func _state_target(delta: float) -> Transform3D:
	match state:
		TABLE_FOCUS:
			return _focus_with_parallax()
		EXAMINE:
			return _examine_xform if _has_examine_xform and not _read_from_explore else _focus_xform
	var t := _explore_target(delta)
	if lantern_read > 0.001 and _lantern_is_carried():
		t = t.interpolate_with(_lantern_read_target(t), _ease(lantern_read))
	return t

func _state_fov() -> float:
	match state:
		TABLE_FOCUS: return TABLE_FOV
		EXAMINE: return EXAMINE_FOV
	if view == VIEW_FIRST:
		return FP_FOV
	var base_ots := ots_fov_override if ots_fov_override > 0.0 else OTS_FOV
	return lerpf(base_ots, LANTERN_READ_FOV, _ease(lantern_read))

func _focus_with_parallax() -> Transform3D:
	var b := _focus_xform.basis
	b = Basis(Vector3.UP, _parallax.x) * b
	b = b * Basis(Vector3.RIGHT, _parallax.y)
	return Transform3D(b.orthonormalized(), _focus_xform.origin)

## Shoulder (or first-person) camera for this frame, with spring-arm collision.
func _explore_target(delta := 0.0) -> Transform3D:
	var look_basis := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	if view == VIEW_FIRST:
		return Transform3D(look_basis, global_position + Vector3.UP * (EYE_HEIGHT - 0.42 * _crouch_t))
	var ph := (pivot_height_override if pivot_height_override > 0.0 else PIVOT_HEIGHT) - 0.42 * _crouch_t
	var pivot := global_position + Vector3.UP * ph
	tight = lerpf(tight, _tight_target(pivot), Feel.exp_damp(6.0, delta)) if delta > 0.0 else _tight_target(pivot)
	var sx := shoulder_x_override if shoulder_x_override >= 0.0 else SHOULDER_X
	var side := lerpf(sx, TIGHT_SHOULDER_X, tight) * _shoulder
	var al := arm_length_override if arm_length_override > 0.0 else ARM_LENGTH
	var want_arm := lerpf(al, TIGHT_ARM, tight)
	var right := look_basis.x
	var back := look_basis.z
	# The shoulder offset itself is swept first so it never pushes the eye into a pillar.
	var shoulder := pivot + right * side
	var side_free := _sweep(pivot, shoulder)
	shoulder = pivot + (shoulder - pivot) * side_free
	var free := _sweep(shoulder, shoulder + back * want_arm) * want_arm
	var safe := maxf(free - ARM_MARGIN, 0.05)
	if delta <= 0.0:
		arm = safe
	elif safe < arm:
		# Fast in, and never further out than the probe allows: zero wall clipping.
		arm = minf(lerpf(arm, safe, Feel.exp_damp(LAMBDA_IN, delta)), safe + ARM_MARGIN * 0.5)
	else:
		arm = lerpf(arm, safe, Feel.exp_damp(LAMBDA_OUT, delta))
	return Transform3D(look_basis, shoulder + back * arm)

func _lantern_read_target(from: Transform3D) -> Transform3D:
	var flame: Vector3 = held_lantern.focus_point() if held_lantern.has_method("focus_point") else held_lantern.global_position
	var dir := (flame - from.origin)
	var dist := dir.length()
	var eye := from.origin + dir.normalized() * minf(LANTERN_READ_PUSH, maxf(dist - 0.35, 0.0))
	var b := Basis.looking_at(flame - eye, Vector3.UP)
	return Transform3D(b, eye)

## Fraction (0–1) of the segment a→b the camera probe can travel.
func _sweep(a: Vector3, b: Vector3) -> float:
	if not is_inside_tree() or a.is_equal_approx(b):
		return 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = ARM_PROBE_RADIUS
	q.shape = s
	q.transform = Transform3D(Basis(), a)
	q.motion = b - a
	q.collision_mask = camera_collision_mask
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.cast_motion(q)
	return hit[0] if not hit.is_empty() else 1.0

## 1 when the hall is narrower than 1.8 m beside the pivot, 0 in rooms.
func _tight_target(pivot: Vector3) -> float:
	if not is_inside_tree():
		return 0.0
	var space := get_world_3d().direct_space_state
	var right := Basis(Vector3.UP, yaw).x
	var total := 0.0
	for s in [1.0, -1.0]:
		var q := PhysicsRayQueryParameters3D.create(pivot, pivot + right * s * TIGHT_CLEARANCE, camera_collision_mask, [get_rid()])
		var hit := space.intersect_ray(q)
		total += pivot.distance_to(hit.position) if not hit.is_empty() else TIGHT_CLEARANCE
	return 1.0 if total < TIGHT_CLEARANCE else 0.0

func _lantern_is_carried() -> bool:
	return is_instance_valid(held_lantern) and held_lantern.get_parent() == hand

## The lantern hand draws 0.18 m in toward the chest when a wall is within 0.35 m of the hand
## (the flame never enters a wall, its light never leaks through).
func _update_hand(delta: float) -> void:
	if not _lantern_is_carried():
		return
	var tuck := 0.0
	if is_inside_tree():
		var b := Basis(Vector3.UP, body_yaw)
		var from := global_position + b * Vector3(HAND_REST.x * 0.5, CHEST.y, 0.0)
		var fwd := -b.z
		var side := -b.x
		var space := get_world_3d().direct_space_state
		for dir in [fwd, (fwd + side).normalized(), side]:
			var reach := HAND_PROBE + absf(HAND_REST.x) * 0.5
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * reach, camera_collision_mask, [get_rid()]))
			if not hit.is_empty():
				var gap := from.distance_to(hit.position) - absf(HAND_REST.x) * 0.5
				tuck = maxf(tuck, 1.0 - smoothstep(HAND_PROBE - 0.12, HAND_PROBE, gap))
	_hand_tuck = lerpf(_hand_tuck, tuck, Feel.exp_damp(14.0, delta))
	hand.position = HAND_REST + (CHEST - HAND_REST).normalized() * HAND_RETRACT * _hand_tuck
	# A short pendulum sway from acceleration (body-local), damped.
	var acc := (velocity - _last_velocity) / maxf(delta, 1e-4)
	var local_acc := Basis(Vector3.UP, body_yaw).inverse() * acc
	_sway = _sway.lerp(Vector2(local_acc.z, -local_acc.x) * 0.012, Feel.exp_damp(5.0, delta))
	hand.rotation = Vector3(clampf(_sway.x, -0.25, 0.25), 0.0, clampf(_sway.y, -0.25, 0.25))

## Below 0.65 m of arm the body dithers out (15 % at 0.35 m); 1P states keep only its shadow.
func _update_fade() -> void:
	var a := 1.0
	if state == EXPLORE and view == VIEW_SHOULDER:
		a = lerpf(DITHER_MIN_ALPHA, 1.0, clampf((arm - DITHER_END) / (DITHER_START - DITHER_END), 0.0, 1.0))
	if absf(a - _fade) < 0.002:
		return
	_fade = a
	for g in _geoms:
		if is_instance_valid(g):
			g.transparency = 1.0 - a

func _apply_body_visibility() -> void:
	var shadow_only := is_first_person()
	for g in _geoms:
		if is_instance_valid(g):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow_only else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _set_state(s: int) -> void:
	state = s
	_apply_body_visibility()
	state_changed.emit(s)

func _begin_blend(duration: float) -> void:
	_blend_from = camera.global_transform
	_blend_from_fov = camera.fov
	_blend_dur = duration
	_blend_t = 0.0

static func _ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 4.0 * t * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 3.0) / 2.0

static func _turn_toward(from: float, to: float, max_step: float) -> float:
	var d := wrapf(to - from, -PI, PI)
	return from + clampf(d, -max_step, max_step)
