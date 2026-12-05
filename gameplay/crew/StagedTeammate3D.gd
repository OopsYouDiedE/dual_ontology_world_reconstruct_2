@tool
class_name StagedTeammate3D
extends CharacterBody3D
## A teammate bound by the academy rules he knows (gameplay/rulebook/AcademyRuleBook): Hale knows
## his own habits H1–H6 and the common rules, but not 04 / 05 / 07 / 08 (§8). He is an
## authored scene node; the level hands him the rule engine and answers three questions:
##   level.actor_facts(actor) -> Dictionary        observable facts around him (RuleVocabulary)
##   level.actor_goal(action, actor) -> Vector3|null  where an obligation sends him (high ground,
##                                                  bearing wall, numbered passage, duty room…)
##   level.on_actor_mistake(actor, rule_id)          the consequence when nobody stopped him
##
## Everything he does is acted through CharacterAnimator: BlendSpace1D locomotion matched to his
## real ground speed (zero foot sliding), smooth human turning with Neck+Head LookAt, acted
## wind-ups, route beat poses, and collapse() / recovery.

const Cast := preload("res://gameplay/crossing/ProductionCast.gd")
const TeammateUi := preload("res://framework/interaction/TeammateInteractable.gd")
const EnvSystem := preload("res://framework/environment/AcademyEnvironmentSystem.gd")
const R18n := preload("res://framework/ui/R18n.gd")
const MIN_FORESHADOW := 3.0
const WALK := 1.6
const RUN := 4.4
## Ground speed the baked UAL walk / run clips were made for; CharacterAnimator scales playback.
const WALK_CLIP_SPEED := 1.05
const RUN_CLIP_SPEED := 2.45
const ACCEL := 9.0
const TURN_RATE := TAU
const ARRIVE := 0.35
const STAGGER_SEC := 0.7
const RISE_SEC := 0.9
## Where in the kneeling clip he stays while he is down (it stands up again at its end).
const DOWN_CLIP := &"repair"
const DOWN_CLIP_AT := 0.50

enum State { HOLD, FOLLOW, GOTO, OBLIGED, NOTICE, WINDUP, PATROL, DOWN, RETURN }

## Self-talk and acted wind-up of each blind spot (rules document §7).
const MISTAKES := {
	"P-04": {"zh": "灯焰泛青了，怕是管道混了沼气——我把阀门拧大排空……", "en": "The flame's gone cyan — marsh gas in the line. I'll open the valve wide to clear it…", "act": "turn_up_gas_valve", "clip": &"interact"},
	"I-04": {"zh": "那边角落坐着谁？我照过去看看……", "en": "Who's sitting in that corner? Let me shine the lamp over…", "act": "look_directly", "clip": &"ward"},
	"C-01": {"zh": "来不及去前台了，直接从这扇窗翻出去更快。", "en": "No time for the front desk — climbing out this window's faster.", "act": "climb_out_without_checkout", "clip": &"gate_effort"},
	"T-01": {"zh": "秒针好像跳了两下？管他的，先推门过去。", "en": "Did the second hand just double-tick? Never mind, push through.", "act": "cross_threshold_on_double_tick", "clip": &"signal"},
	"D-03": {"zh": "后面谁在叫我？", "en": "Who's calling from behind?", "act": "turn_around", "clip": &"ward"},
}

signal mistake_started(rule_id: String)
signal mistake_stopped(rule_id: String)
signal mistake_happened(rule_id: String)
signal player_assisted(rule_id: String)
signal panic_changed(panicked: bool)
## He is back on his feet and has walked to where collapse() sent him.
signal recovered

@export var actor_id := "hale"
@export var display_zh := "霍铎"
@export var display_en := "Hale"
@export var hero_id := "hale"
@export var voice_profile := "hale"
@export var known_rules: PackedStringArray = PackedStringArray(["P-02", "P-03", "P-07", "S-01", "S-02", "S-07", "T-01", "T-02", "C-01", "I-04", "U-02"])
@export var panic := false
@export var route_path: NodePath
@export_range(2.0, 8.0, 0.1) var foreshadow := 4.0
@export var show_debug_tag := false

var level: Node
var rule_engine  # RuleAstEngine
var state := State.HOLD
var goal := Vector3.ZERO
## Optional level callback returning contextual teammate orders before generic follow/hold.
var extra_orders_provider: Callable = Callable()
## Optional level callback handling contextual order ids; returns true when consumed.
var extra_order_handler: Callable = Callable()
var _base_known_rules := PackedStringArray()
var _shared_rules := PackedStringArray()
var _panic_masked := PackedStringArray()
var _path_points: Array[Vector3] = []
var _path_target := Vector3(INF, INF, INF)
var telegraph := 0.0
var staging_rule := ""
var trust := 0
var last_result: Dictionary = {}
var averted := false
## True from the stagger until he is back on his feet (collapse()).
var is_down := false
var _staged := {}
var _beat := -1
var _line_override := {}
var _beat_hold := 0.0
var _eval_left := 0.0
var _tag: Label3D
var _lantern: Node3D
var _anim: AnimationPlayer
var _char_anim: CharacterAnimator
var _speed := 0.0
var _running := false
var _avert_yaw := 0.0
var _attend := 0.0
var _beat_clip := &"examine"
var _down_clock := 0.0
var _down_sec := 0.0
var _down_kneeling := false
var _down_paused := false
var _recover_at := Vector3.ZERO

func _ready() -> void:
	if Engine.is_editor_hint():
		_editor_marker()
		return
	add_to_group(&"env_tracked_body")
	add_to_group(&"teammate")
	collision_layer = 2
	collision_mask = 1
	if get_node_or_null("Shape") == null:
		var shape := CollisionShape3D.new()
		shape.name = "Shape"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.3
		cap.height = 1.75
		shape.shape = cap
		shape.position.y = 0.875
		add_child(shape)
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	if Cast.attach_hero(model, hero_id):
		_anim = model.get_meta("animation_player")
		_char_anim = model.get_meta("character_animator", null) as CharacterAnimator
	_tag = Label3D.new()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.pixel_size = 0.004
	_tag.font_size = 44
	_tag.outline_size = 10
	_tag.position.y = 2.3
	_tag.modulate = Color(1.0, 0.62, 0.28)
	_tag.visible = show_debug_tag
	add_child(_tag)
	if find_children("*", "TeammateInteractable", true, false).is_empty():
		var ui := TeammateUi.new()
		ui.name = "TeammateInteractable"
		ui.interactable_id = actor_id
		ui.title_zh = display_zh
		ui.title_en = display_en
		add_child(ui)
	for c in find_children("*", "Node3D", true, false):
		if c.has_method("turn_up_wick"):
			_lantern = c
	if _lantern != null:
		_attach_lantern_to_hand(model, _lantern)
	goal = global_position
	_base_known_rules = known_rules.duplicate()
	_rebuild_known_rules()

func _editor_marker() -> void:
	if get_node_or_null("EditorBody") != null:
		return
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.75
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.7, 0.9, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cap.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "EditorBody"
	mi.mesh = cap
	mi.position.y = 0.875
	mi.set_meta(&"_structure_generated", true)
	add_child(mi)

func lantern() -> Node3D:
	return _lantern

func say(zh: String, en: String) -> void:
	if level != null and level.has_method("actor_say"):
		level.actor_say(self, R18n.pick(zh, en))

func share_rules(rule_ids: PackedStringArray) -> void:
	if _base_known_rules.is_empty():
		_base_known_rules = known_rules.duplicate()
	for rid in rule_ids:
		if not (rid in _shared_rules):
			_shared_rules.append(rid)
	_rebuild_known_rules()

func enter_panic(masked := PackedStringArray(["P-04", "I-04", "C-01", "T-01", "D-03"])) -> void:
	if _base_known_rules.is_empty():
		_base_known_rules = known_rules.duplicate()
	panic = true
	_panic_masked = masked.duplicate()
	_rebuild_known_rules()
	panic_changed.emit(true)

func calm_down() -> void:
	panic = false
	_panic_masked.clear()
	_rebuild_known_rules()
	panic_changed.emit(false)

func _rebuild_known_rules() -> void:
	var merged := PackedStringArray()
	for rid in _base_known_rules:
		if not (rid in merged) and (not panic or not (rid in _panic_masked)):
			merged.append(rid)
	for rid in _shared_rules:
		if not (rid in merged) and (not panic or not (rid in _panic_masked)):
			merged.append(rid)
	known_rules = merged

func assist_player(rule_id: String, zh := "", en := "") -> void:
	_attend = 2.5
	if _char_anim != null:
		_char_anim.set_pose(&"interact", 0.9)
	if not zh.is_empty() or not en.is_empty():
		say(zh, en)
	player_assisted.emit(rule_id)

# ── orders (TeammateInteractable) ─────────────────────────────────────────────

func teammate_orders() -> Array:
	if state == State.DOWN or state == State.RETURN:
		return [{"id": "ask", "verb_zh": "问他怎么样", "verb_en": "Ask how he is", "part": "head"}]
	if state == State.WINDUP or state == State.NOTICE:
		return [{"id": "stop", "verb_zh": "停下！", "verb_en": "Stop!", "part": "hand", "urgent": true}]
	var out: Array = []
	if extra_orders_provider.is_valid():
		var custom = extra_orders_provider.call()
		if custom is Array:
			for item in custom:
				out.append(item)
	if state in [State.FOLLOW, State.GOTO]:
		out.append({"id": "hold", "verb_zh": "原地等待", "verb_en": "Hold here", "part": "shoulder"})
	else:
		out.append({"id": "follow", "verb_zh": "跟随我", "verb_en": "Follow me", "part": "shoulder"})
	out.append({"id": "go_here", "verb_zh": "去那里", "verb_en": "Go there", "part": "body", "needs_point": true})
	if route() != null and state != State.PATROL:
		out.append({"id": "patrol", "verb_zh": "按路线排查", "verb_en": "Walk the route", "part": "body"})
	out.append({"id": "ask", "verb_zh": "问他在想什么", "verb_en": "Ask what he's thinking", "part": "head"})
	return out

func on_teammate_order(id: String, ctx: Dictionary) -> void:
	if (state == State.DOWN or state == State.RETURN) and id != "ask":
		return
	if extra_order_handler.is_valid() and bool(extra_order_handler.call(id, ctx)):
		return
	match id:
		"stop":
			stop_mistake()
		"follow":
			state = State.FOLLOW
			say("跟着你。", "Right behind you.")
		"hold":
			state = State.HOLD
			goal = global_position
			say("我在这儿等。", "I'll wait here.")
		"go_here":
			state = State.GOTO
			goal = ctx.get("point", global_position)
			say("去那儿。", "Going.")
		"ask":
			_explain()
		"patrol":
			start_patrol()

func route() -> Node:
	return get_node_or_null(route_path) if not route_path.is_empty() else null

## Walk the authored route beat by beat: he holds a beat for its hold_sec in its pose,
## rule-mistake beats stage their blind spot on arrival.
func start_patrol() -> void:
	if _beats().is_empty() or state == State.DOWN or state == State.RETURN:
		return
	_beat = 0
	_beat_hold = 0.0
	state = State.PATROL
	goal = _beats()[0].global_position
	say("我按路线查一遍。", "I'll walk the route.")

func _beats() -> Array:
	var r := route()
	return r.beats() if r != null else []

func _patrol_arrived() -> void:
	var beats := _beats()
	if _beat < 0 or _beat >= beats.size():
		_patrol_next()
		return
	var b = beats[_beat]
	_beat += 1
	if b.is_rule_mistake:
		var rid := str(b.rule_tag).trim_prefix("Rule-")
		if MISTAKES.has(rid) and not _staged.get(rid, false):
			if b.line_zh != "":
				_line_override[rid] = {"zh": b.line_zh, "en": b.line_en}
			foreshadow = maxf(MIN_FORESHADOW, float(b.foreshadow_sec))
			start_mistake(rid)
			return
	if float(b.hold_sec) > 0.0:
		_beat_hold = float(b.hold_sec)
		_beat_clip = StringName(b.pose) if str(b.pose) != "" else &"examine"
		return
	_patrol_next()

func _patrol_next() -> void:
	var beats := _beats()
	if _beat < 0 or _beat >= beats.size():
		_beat = -1
		if state == State.PATROL:
			state = State.FOLLOW
		return
	if state == State.PATROL:
		goal = beats[_beat].global_position

func _explain() -> void:
	_attend = 3.0
	var r := last_result
	if state == State.DOWN or state == State.RETURN:
		say("……给我一点时间。", "…Give me a moment.")
	elif r.is_empty() or (r.active as PackedStringArray).is_empty():
		say("没什么不对劲的。", "Nothing feels off.")
	elif r.instant.has("close_notes"):
		say("这里只记，不想。回走廊再说。", "Here we write, we don't think. Talk in the corridor.")
	elif r.move != "":
		say("得先这么做。别问为什么。", "This first. Don't ask why.")
	else:
		say("小心点。", "Careful.")

# ── rule-driven behaviour ─────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_attend = maxf(0.0, _attend - delta)
	if state == State.DOWN:
		_stay_down(delta)
		return
	if state == State.WINDUP or state == State.NOTICE:
		telegraph = maxf(0.0, telegraph - delta)
		_tag.visible = show_debug_tag
		if show_debug_tag:
			_tag.text = R18n.pick("前摇 %.1f s · 可喊停", "Wind-up %.1f s · stop him") % telegraph
		var m: Dictionary = _line_override.get(staging_rule, {}).merged(MISTAKES.get(staging_rule, {}))
		if state == State.NOTICE and telegraph <= foreshadow:
			state = State.WINDUP
			say(str(m.get("zh", "")), str(m.get("en", "")))
		var windup_clip: StringName = m.get("clip", &"examine") if state == State.WINDUP else &"listen"
		if _char_anim != null:
			_char_anim.drive_locomotion(0.0, delta)
			_char_anim.set_pose(windup_clip)
		var focus = level.actor_focus(self, staging_rule) if level != null and level.has_method("actor_focus") else null
		if focus is Vector3:
			_face_point(focus, delta)
			if _char_anim != null:
				_char_anim.set_look_target(focus)
		_brake(delta)
		if telegraph <= 0.0:
			_mistake_happens()
		_fall(delta)
		move_and_slide()
		return
	if state != State.RETURN:
		_eval_left -= delta
		if _eval_left <= 0.0:
			_eval_left = 0.33
			_evaluate()
	var target := goal
	var p := _player()
	match state:
		State.FOLLOW:
			if p != null:
				target = p.global_position + (global_position - p.global_position).normalized() * 1.6
		State.HOLD:
			target = global_position
	var holding_beat := false
	if _steer(target, delta):
		match state:
			State.GOTO:
				state = State.HOLD
			State.PATROL:
				if _beat_hold > 0.0:
					holding_beat = true
					_beat_hold -= delta
					if _beat_hold <= 0.0:
						_patrol_next()
				else:
					_patrol_arrived()
			State.OBLIGED:
				goal = global_position
			State.RETURN:
				state = State.HOLD
				goal = global_position
				recovered.emit()
		if averted:
			_face(_avert_yaw, delta)
			if _char_anim != null:
				_char_anim.clear_look_target()
		elif p != null and (_attend > 0.0 or state == State.FOLLOW or state == State.HOLD):
			var p_eye := p.global_position + Vector3(0.0, 1.55, 0.0)
			if _char_anim != null:
				_char_anim.set_look_target(p_eye)
			if _attend > 0.0 or state == State.FOLLOW:
				_face_point(p.global_position, delta)
		elif _char_anim != null:
			_char_anim.clear_look_target()
	elif _char_anim != null:
		_char_anim.clear_look_target()
	_fall(delta)
	move_and_slide()
	var real := get_real_velocity()
	var planar := Vector2(real.x, real.z).length()
	_speed = lerpf(_speed, planar, 1.0 - exp(-12.0 * delta))
	if _char_anim != null:
		_char_anim.drive_locomotion(_speed, delta)
		if holding_beat and _speed <= 0.2:
			_char_anim.set_pose(_beat_clip)
		else:
			_char_anim.clear_pose()

## Head for a point, easing into the stop; true once he stands on it.
func _steer(target: Vector3, delta: float) -> bool:
	var flat_goal := Vector3(target.x - global_position.x, 0, target.z - global_position.z)
	var dist := flat_goal.length()
	var waypoint := _next_waypoint(target)
	var at_waypoint_end := waypoint.distance_to(target) <= 0.03
	if dist <= ARRIVE and at_waypoint_end:
		_running = false
		_path_points.clear()
		_brake(delta)
		return true
	if dist > 6.0:
		_running = true
	elif dist < 2.5:
		_running = false
	# Head for the next doorway waypoint on the room-graph path, not straight into a wall.
	var flat := Vector3(waypoint.x - global_position.x, 0, waypoint.z - global_position.z)
	if flat.length() < 0.05:
		flat = flat_goal
	var want := flat.normalized() * minf(RUN if _running else WALK, maxf(0.7, dist * 2.5))
	velocity.x = move_toward(velocity.x, want.x, ACCEL * delta)
	velocity.z = move_toward(velocity.z, want.z, ACCEL * delta)
	if not averted:
		_face(atan2(flat.x, flat.z), delta)
	return false

func _brake(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta)
	velocity.z = move_toward(velocity.z, 0.0, ACCEL * delta)

func _face(yaw: float, delta: float) -> void:
	# Smooth human turn rate (keeps angular progress measurable in tests while easing near target)
	var diff := angle_difference(rotation.y, yaw)
	var step := clampf(diff, -TURN_RATE * delta, TURN_RATE * delta)
	rotation.y = wrapf(rotation.y + step, -PI, PI)

func _face_point(point: Vector3, delta: float) -> void:
	var d := point - global_position
	if Vector2(d.x, d.z).length() > 0.3:
		_face(atan2(d.x, d.z), delta)

## The clip he is acting now ("" without a model).
func current_clip() -> StringName:
	if _char_anim != null:
		return _char_anim.current_clip()
	return StringName(_anim.current_animation) if _anim != null else &""

func _fall(delta: float) -> void:
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta

# ── taken down by a consequence ───────────────────────────────────────────────

## A consequence takes him down where he stands: he staggers, sinks to his knees, stays
## down for down_sec, gets up and walks back to recover_at on his own (then `recovered`).
func collapse(recover_at: Vector3, down_sec: float = 2.5) -> void:
	staging_rule = ""
	telegraph = 0.0
	_tag.text = ""
	_beat = -1
	_beat_hold = 0.0
	averted = false
	state = State.DOWN
	is_down = true
	_down_clock = 0.0
	_down_sec = maxf(0.0, down_sec)
	_down_kneeling = false
	_down_paused = false
	_recover_at = recover_at
	if _char_anim != null:
		_char_anim.clear_look_target()

func _stay_down(delta: float) -> void:
	_down_clock += delta
	_brake(delta)
	_fall(delta)
	move_and_slide()
	if _char_anim == null:
		return
	_char_anim.drive_locomotion(0.0, delta)
	if _down_clock < STAGGER_SEC:
		_char_anim.set_pose(&"ward", 1.0)
	elif _down_clock < STAGGER_SEC + _down_sec:
		if not _down_kneeling:
			_down_kneeling = true
			_down_paused = false
			_char_anim.set_pose(DOWN_CLIP, 1.35, true)
		elif not _down_paused and _down_clock >= STAGGER_SEC + 1.35:
			_down_paused = true
			_char_anim.pause_pose(true)
	elif _down_clock < STAGGER_SEC + _down_sec + RISE_SEC:
		if _down_kneeling:
			_down_kneeling = false
			_down_paused = false
			_char_anim.clear_pose()
	else:
		is_down = false
		state = State.RETURN
		goal = _recover_at

func _player() -> Node3D:
	for n in get_tree().get_nodes_in_group(&"player"):
		if n is Node3D:
			return n
	return null

func _evaluate() -> void:
	if rule_engine == null or level == null or not level.has_method("actor_facts"):
		return
	var facts: Dictionary = level.actor_facts(self)
	last_result = rule_engine.evaluate({"scope": "contracted", "known": known_rules, "facts": facts,
		"sample": facts.get("_sample")})
	averted = last_result.instant.has("avert_gaze") or last_result.instant.has("lower_gaze")
	var win = facts.get("_window_pos")
	_avert_yaw = rotation.y
	if averted and win is Vector3:
		var away: Vector3 = global_position - win
		_avert_yaw = atan2(away.x, away.z)
	if last_result.move != "" and level.has_method("actor_goal"):
		var g = level.actor_goal(last_result.move, self)
		if g is Vector3:
			if state != State.OBLIGED:
				say("先别动别的。", "Leave it — this first.")
			state = State.OBLIGED
			goal = g
	elif state == State.OBLIGED:
		state = State.FOLLOW if _beat < 0 else State.PATROL
		_patrol_next()
	for rid in last_result.blind:
		if MISTAKES.has(rid) and not _staged.get(rid, false):
			start_mistake(rid)
			break

func start_mistake(rule_id: String) -> void:
	_staged[rule_id] = true
	staging_rule = rule_id
	state = State.NOTICE
	telegraph = foreshadow + 0.6
	mistake_started.emit(rule_id)

func stop_mistake() -> void:
	if staging_rule == "":
		return
	var rid := staging_rule
	staging_rule = ""
	telegraph = 0.0
	_tag.text = ""
	state = State.FOLLOW if _beat < 0 else State.PATROL
	_patrol_next()
	trust += 1
	say("……好，我不碰。幸亏你叫住我。", "…Right, I won't. Good thing you stopped me.")
	mistake_stopped.emit(rid)

func _mistake_happens() -> void:
	var rid := staging_rule
	staging_rule = ""
	_tag.text = ""
	state = State.HOLD
	_beat = -1
	goal = global_position
	if rid == "P-04" and _lantern != null:
		_lantern.turn_up_wick()
	mistake_happened.emit(rid)
	if level != null and level.has_method("on_actor_mistake"):
		level.on_actor_mistake(self, rid)

## Forget staged blind spots (new episode / after a reset).
func reset_staging() -> void:
	calm_down()
	_staged.clear()
	staging_rule = ""
	telegraph = 0.0
	if _tag:
		_tag.text = ""
	is_down = false
	_down_kneeling = false
	_down_paused = false
	_beat = -1
	_beat_hold = 0.0
	velocity = Vector3.ZERO
	goal = global_position
	_path_points.clear()
	state = State.FOLLOW
	if _char_anim != null:
		_char_anim.clear_pose()
		_char_anim.clear_look_target()

func _attach_lantern_to_hand(model: Node3D, lamp: Node3D) -> void:
	var skels := model.find_children("*", "Skeleton3D", true, false)
	for sk in skels:
		var s := sk as Skeleton3D
		for bname in ["mixamorig_RightHand", "RightHand", "hand_r", "Hand.R"]:
			var idx := s.find_bone(bname)
			if idx >= 0:
				var att := BoneAttachment3D.new()
				att.bone_name = bname
				s.add_child(att)
				lamp.reparent(att, false)
				lamp.position = Vector3(0.0, -0.06, 0.06)
				return
	# Fallback: snug at right-hand carry position instead of floating away.
	lamp.position = Vector3(0.24, 0.90, 0.22)

## Room-graph doorway BFS pathfinding so Hale walks through doors instead of into walls.
func _next_waypoint(target: Vector3) -> Vector3:
	if target.distance_to(_path_target) > 0.5 or _path_points.is_empty():
		_path_target = target
		_path_points = _compute_room_path(global_position, target)
	while _path_points.size() > 1:
		var wp := _path_points[0]
		if Vector2(wp.x - global_position.x, wp.z - global_position.z).length() <= 0.45:
			_path_points.pop_front()
		else:
			break
	return _path_points[0] if not _path_points.is_empty() else target

func _compute_room_path(from_pos: Vector3, to_pos: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var sys := EnvSystem.of(self)
	if sys == null or sys.graph.rooms.is_empty():
		out.append(to_pos)
		return out
	var g = sys.graph
	var r_from: int = g.room_at(from_pos + Vector3(0, 0.3, 0))
	var r_to: int = g.room_at(to_pos + Vector3(0, 0.3, 0))
	if r_from < 0 or r_to < 0 or r_from == r_to:
		out.append(to_pos)
		return out
	# BFS over non-window doorways in the room graph.
	var prev_room := {r_from: -1}
	var prev_portal := {}
	var q: Array[int] = [r_from]
	var found := false
	while not q.is_empty():
		var cur: int = q.pop_front()
		if cur == r_to:
			found = true
			break
		for portal in g.portals_of(cur):
			if portal.b < 0 or bool(portal.window):
				continue
			var nxt: int = portal.b if portal.a == cur else portal.a
			if prev_room.has(nxt):
				continue
			prev_room[nxt] = cur
			prev_portal[nxt] = portal
			q.append(nxt)
	if not found:
		out.append(to_pos)
		return out
	var chain: Array = []
	var r := r_to
	while r != r_from:
		chain.append({"room": r, "portal": prev_portal[r]})
		r = prev_room[r]
	chain.reverse()
	var cur_r := r_from
	for step in chain:
		var portal: Dictionary = step.portal
		var c: Vector3 = portal.centre
		var n: Vector3 = portal.normal if portal.a == cur_r else -Vector3(portal.normal)
		# Approach slightly before the doorway, pass through its centre, step cleanly into next room.
		out.append(Vector3(c.x - n.x * 0.55, from_pos.y, c.z - n.z * 0.55))
		out.append(Vector3(c.x + n.x * 0.55, from_pos.y, c.z + n.z * 0.55))
		cur_r = int(step.room)
	out.append(to_pos)
	return out
