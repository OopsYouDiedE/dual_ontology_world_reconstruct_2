@tool
class_name StagedTeammate3D
extends CharacterBody3D
## A teammate bound by the academy rules he knows (gameplay/rules/AcademyRuleBook): Hale knows
## his own habits H1–H6 and the common rules, but not 04 / 05 / 07 / 08 (§8). He is an
## authored scene node; the level hands him the rule engine and answers three questions:
##   level.actor_facts(actor) -> Dictionary        observable facts around him (RuleVocabulary)
##   level.actor_goal(action, actor) -> Vector3|null  where an obligation sends him (high ground,
##                                                  bearing wall, numbered passage, duty room…)
##   level.on_actor_mistake(actor, rule_id)          the consequence when nobody stopped him
##
## Known rules → he obeys visibly (that is how the player learns H1–H6): instant actions
## (avert his eyes, close his notes, time the pendulum) and the winning movement obligation.
## Blind rules → the four-beat staging: notice → wind-up with self-talk (≥ 3.0 s, countdown
## over his head) → the player's window to stop him (urgent "Stop!" hotspot) → consequence.
## Orders reach him through TeammateInteractable, like any object's hotspots.

const Cast := preload("res://gameplay/crossing/ProductionCast.gd")
const TeammateUi := preload("res://framework/interaction/TeammateInteractable.gd")
const EnvSystem := preload("res://framework/environment/AcademyEnvironmentSystem.gd")
const R18n := preload("res://framework/ui/R18n.gd")
const MIN_FORESHADOW := 3.0
const WALK := 2.2
const RUN := 3.8

enum State { HOLD, FOLLOW, GOTO, OBLIGED, NOTICE, WINDUP, PATROL }

## Self-talk of each blind spot (rules document §7).
const MISTAKES := {
	"04": {"zh": "灯怎么暗了，我调大一点……", "en": "The lamp's going dim — I'll turn it up a little…", "act": "turn_up_wick"},
	"05": {"zh": "那边是谁？", "en": "Who's that over there?", "act": "look_toward_shadow"},
	"07": {"zh": "刚才没关紧？走这边近。", "en": "Didn't latch it? This way's shorter.", "act": "pass_reopened_door"},
	"08": {"zh": "我看看表，离整点还有几分钟……", "en": "Let me check my watch — how long to the hour…", "act": "check_watch"},
}

signal mistake_started(rule_id: String)
signal mistake_stopped(rule_id: String)
signal mistake_happened(rule_id: String)

@export var actor_id := "hale"
@export var display_zh := "霍铎"
@export var display_en := "Hale"
@export var hero_id := "hale"
@export var voice_profile := "hale"
@export var known_rules: PackedStringArray = PackedStringArray(["01", "02", "03", "06", "H1", "H2", "H3", "H4", "H5", "H6", "H6.brace"])
@export var route_path: NodePath
@export_range(2.0, 8.0, 0.1) var foreshadow := 4.0
@export var show_debug_tag := false

var level: Node
var rule_engine  # RuleAstEngine
var state := State.HOLD
var goal := Vector3.ZERO
var _path_points: Array[Vector3] = []
var _path_target := Vector3(INF, INF, INF)
var telegraph := 0.0
var staging_rule := ""
var trust := 0
var last_result: Dictionary = {}
var averted := false
var _staged := {}
var _beat := -1
var _line_override := {}
var _beat_hold := 0.0
var _eval_left := 0.0
var _tag: Label3D
var _lantern: Node3D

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
	Cast.attach_hero(model, hero_id)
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

# ── orders (TeammateInteractable) ─────────────────────────────────────────────

func teammate_orders() -> Array:
	if state == State.WINDUP or state == State.NOTICE:
		return [{"id": "stop", "verb_zh": "停下！", "verb_en": "Stop!", "part": "hand", "urgent": true}]
	var out: Array = []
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

## Walk the authored route beat by beat; rule-mistake beats stage their blind spot on arrival.
func start_patrol() -> void:
	var r := route()
	if r == null or r.beats().is_empty():
		return
	_beat = 0
	_beat_hold = 0.0
	state = State.PATROL
	goal = r.beats()[0].global_position
	say("我按路线查一遍。", "I'll walk the route.")

func _patrol_arrived() -> void:
	var r := route()
	var beats: Array = r.beats() if r != null else []
	if _beat < 0 or _beat >= beats.size():
		state = State.FOLLOW
		return
	var b = beats[_beat]
	if b.is_rule_mistake:
		var rid := str(b.rule_tag).trim_prefix("Rule-")
		if MISTAKES.has(rid) and not _staged.get(rid, false):
			if b.line_zh != "":
				_line_override[rid] = {"zh": b.line_zh, "en": b.line_en}
			foreshadow = maxf(MIN_FORESHADOW, float(b.foreshadow_sec))
			start_mistake(rid)
	_beat += 1
	if _beat >= beats.size():
		_beat = -1
		if state == State.PATROL:
			state = State.FOLLOW
		return
	if state == State.PATROL:
		goal = beats[_beat].global_position

func _explain() -> void:
	var r := last_result
	if r.is_empty() or (r.active as PackedStringArray).is_empty():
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
	if state == State.WINDUP or state == State.NOTICE:
		telegraph = maxf(0.0, telegraph - delta)
		_tag.visible = show_debug_tag
		if show_debug_tag:
			_tag.text = R18n.pick("前摇 %.1f s · 可喊停", "Wind-up %.1f s · stop him") % telegraph
		velocity = Vector3(0, velocity.y, 0)
		if state == State.NOTICE and telegraph <= foreshadow:
			state = State.WINDUP
			var m: Dictionary = _line_override.get(staging_rule, MISTAKES.get(staging_rule, {}))
			say(str(m.get("zh", "")), str(m.get("en", "")))
		if telegraph <= 0.0:
			_mistake_happens()
		_fall(delta)
		move_and_slide()
		return
	_eval_left -= delta
	if _eval_left <= 0.0:
		_eval_left = 0.33
		_evaluate()
	var target := goal
	match state:
		State.FOLLOW:
			var p := _player()
			if p != null:
				target = p.global_position + (global_position - p.global_position).normalized() * 1.6
		State.HOLD:
			target = global_position
	var steer := _next_waypoint(target)
	var flat_goal := Vector3(target.x - global_position.x, 0, target.z - global_position.z)
	var flat := Vector3(steer.x - global_position.x, 0, steer.z - global_position.z)
	var speed := RUN if flat_goal.length() > 6.0 else WALK
	if flat_goal.length() > 0.35 and flat.length() > 0.05:
		velocity.x = flat.normalized().x * speed
		velocity.z = flat.normalized().z * speed
		if not averted:
			rotation.y = atan2(flat.x, flat.z)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_path_points.clear()
		if state == State.GOTO:
			state = State.HOLD
		elif state == State.PATROL:
			_patrol_arrived()
		elif state == State.OBLIGED:
			goal = global_position
	_fall(delta)
	move_and_slide()

func _fall(delta: float) -> void:
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta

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
	# Known rules: visible obedience.
	averted = last_result.instant.has("avert_gaze") or last_result.instant.has("lower_gaze")
	if averted:
		var win = facts.get("_window_pos")
		if win is Vector3:
			var away: Vector3 = global_position - win
			rotation.y = atan2(away.x, away.z)
	if last_result.move != "" and level.has_method("actor_goal"):
		var g = level.actor_goal(last_result.move, self)
		if g is Vector3:
			if state != State.OBLIGED:
				say("先别动别的。", "Leave it — this first.")
			state = State.OBLIGED
			goal = g
	elif state == State.OBLIGED:
		state = State.FOLLOW if _beat < 0 else State.PATROL
	# Blind rules: he walks into them, with a fair wind-up.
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
	if state == State.PATROL:
		_patrol_arrived_after_stop()
	trust += 1
	say("……好，我不碰。幸亏你叫住我。", "…Right, I won't. Good thing you stopped me.")
	mistake_stopped.emit(rid)

func _patrol_arrived_after_stop() -> void:
	var r := route()
	if r != null and _beat >= 0 and _beat < r.beats().size():
		goal = r.beats()[_beat].global_position

func _mistake_happens() -> void:
	var rid := staging_rule
	staging_rule = ""
	_tag.text = ""
	state = State.HOLD
	_beat = -1
	goal = global_position
	if rid == "04" and _lantern != null:
		_lantern.turn_up_wick()
	mistake_happened.emit(rid)
	if level != null and level.has_method("on_actor_mistake"):
		level.on_actor_mistake(self, rid)

## Forget staged blind spots (new episode / after a reset).
func reset_staging() -> void:
	_staged.clear()
	staging_rule = ""
	telegraph = 0.0
	if _tag:
		_tag.text = ""
	state = State.FOLLOW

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
