extends RefCounted
## Hall story sensor: turns what the player does and sees in the Public Hall into story triggers
## and host-owned variables for the one story script (gameplay/screenplay/AcademyStoryScript.gd).
## It holds no lines of its own — StoryEngine decides every cue; this only reports:
##   zones    player.left_wing / player.in_nave  (+ enter left_wing / enter nave on the way in)
##   timers   player.awake_s / player.walk_s
##   gaze     a target held near the centre of the view for GAZE_HOLD seconds (gaze <target>)
## and plays the posts back one at a time on the caption bar, LINE_GAP apart.
## Pacing: passive triggers (gaze / enter / the clock) speak only when the bar is clear and has
## been quiet for PASSIVE_QUIET seconds — otherwise they are skipped, never queued (an entered
## zone is retried while the player is still in it). A player action (E, T, a word to Hale, the
## timing, the door) drops passive lines still waiting, keeps replies owed to earlier actions,
## and its first line replaces what is on screen.
## What the player learns is what reached the screen: a line dropped before it showed is reverted
## (engine.revert: its variables roll back, it can play again). A reply owed to a question is
## never dropped, and while one is owed (or has only just appeared) the menu of things to say is
## closed — E then only brings the reply up (hurry()), it never picks the next question.

const StoryScript := preload("res://gameplay/screenplay/AcademyStoryScript.gd")

## Leaving the west wing: this far east (+x) of the wake cot is the nave side of the screen.
const WING_EXIT_DX := 3.6
const NAVE_RADIUS := 5.0
const LOOK_UP_Y := 0.42
const WINDOW_Y := 0.2
const PIVOT_Y := 0.72
const PIVOT_REACH := 3.6
const LOOK_DOWN_Y := -0.55
const GAZE_DOT := 0.96
const GAZE_HOLD := 0.9
const WALK_SPEED := 0.35
const LINE_GAP := 0.6
const PASSIVE_QUIET := 2.5
## Gaze targets small enough that the eye draws in a little as the gaze charges.
const SMALL_GAZE_TARGETS := ["stool", "rules", "lamp", "desk", "neighbor_bed"]
## After a reply to the player appears, the menu stays closed this long so it can be read.
const REPLY_HOLD := 1.2

var engine: StoryEngine
var active := false
## Story points of the hall: cot, watch, rules, lamp, beds (Array), neighbor_bed, desk, gate, pendulum.
var points := {}

var _queue: Array = []
var _preempt := false
var _pending_enter := {}
var _was_outside_wing := false
var _gaze := {}
var _since_line := 99.0
var _last_feet = null
var _reply_shown_at := -100.0
var _clock := 0.0

func _init() -> void:
	engine = StoryScript.engine()
	engine.posted.connect(func(p: Dictionary) -> void: _queue.append(p))

func begin(scene_id: String, hall_points: Dictionary) -> void:
	points = hall_points
	engine.load_scene(scene_id, true)
	engine.attach_debugger()
	active = true
	_queue.clear()
	_preempt = false
	_reply_shown_at = -100.0
	_pending_enter.clear()
	_was_outside_wing = false
	_gaze.clear()
	_since_line = 0.0
	_last_feet = null
	engine.fire("event", "scene_loaded")

func stop() -> void:
	active = false
	_queue.clear()  # the scene is over: nothing is rolled back (the handoff keeps what was set)
	engine.detach_debugger()

func var_of(key: String):
	return engine.get_var(key)

## The player did something to a story object (E on a hotspot, T on the watch, a Hale order).
func interact(target: String) -> void:
	if active:
		_act(func(): engine.fire("interact", target, false))

func event(name: String) -> void:
	if active:
		_act(func(): engine.fire("event", name, false))

func choose(cue_id: String) -> void:
	if active:
		_act(func(): engine.choose(cue_id))

func choices(who: String) -> Array:
	return engine.choices(who) if active and not reply_owed() else []

func has_pending() -> bool:
	return not _queue.is_empty()

## A reply owed to something the player did (a question, a push at the door) is still waiting for
## the bar: the door waits for it, so nobody leaves without having heard it.
func owes_lines() -> bool:
	return _queue.any(func(p): return not bool(p.get("passive", false)) and str(p.get("trigger", "")).begins_with("after "))

## A reply to something the player did is still waiting for the bar, or appeared under
## REPLY_HOLD s ago: the menu of things to say stays closed until it has been seen.
func reply_owed() -> bool:
	if _queue.any(func(p): return not bool(p.get("passive", false)) and str(p.get("trigger", "")).begins_with("after ")):
		return true
	return _clock - _reply_shown_at < REPLY_HOLD

## E while a reply is owed: put his reply up now (it replaces whatever is on screen). The
## player's own words still waiting in front of it are skipped — they already know what they said.
func hurry() -> void:
	if not active or _queue.is_empty():
		return
	var at := _queue.find_custom(func(p): return str(p.get("trigger", "")).begins_with("after "))
	if at > 0:
		var skipped := _queue.slice(0, at)
		_drop(skipped.filter(func(p): return bool(p.get("passive", false))))
		for p in skipped:
			if not bool(p.get("passive", false)):
				p["status"] = "skipped"
		_queue = _queue.slice(at)
	_preempt = true

## Lines dropped before they reached the screen never happened.
func _drop(posts: Array) -> void:
	for i in range(posts.size() - 1, -1, -1):
		engine.revert(posts[i])

## The gaze now charging: {target, progress 0..1} ({} when none).
func gaze_progress() -> Dictionary:
	for key in _gaze:
		return {"target": key, "progress": clampf(float(_gaze[key]) / GAZE_HOLD, 0.0, 1.0)}
	return {}

## A player action answers at once: its first line replaces the caption on screen. Passive lines
## still waiting (gaze / tick / enter) are dropped; a reply still owed to something the player
## did (a non-passive line, e.g. Hale's answer to a question) is kept and plays after the new
## lines, so a question and its answer always arrive as a pair.
func _act(play: Callable) -> void:
	var owed := _queue.filter(func(p): return not bool(p.get("passive", false)))
	_drop(_queue.filter(func(p): return bool(p.get("passive", false))))
	_queue = []
	play.call()
	if _queue.is_empty():
		_queue = owed
	else:
		_queue.append_array(owed)
		_preempt = true
		_gaze.clear()

## Per frame. Returns the post to show now ({} when none); a post with replace = true clears the
## caption bar first. caption_busy: a line is on screen.
func tick(dt: float, cam: Camera3D, feet: Vector3, caption_busy: bool) -> Dictionary:
	if not active or cam == null:
		return {}
	return tick_pose(dt, cam.global_position, -cam.global_transform.basis.z, feet, caption_busy)

## Pure-vector tick entry point (no Camera3D or SceneTree dependency, usable in zero-render L0 tests).
func tick_pose(dt: float, eye: Vector3, forward: Vector3, feet: Vector3, caption_busy: bool, ray_occluded := Callable()) -> Dictionary:
	if not active:
		return {}
	_since_line += dt
	_clock += dt
	if _preempt and not _queue.is_empty():
		_preempt = false
		_since_line = 0.0
		var cut: Dictionary = _queue.pop_front()
		cut["replace"] = true
		return _shown(cut)
	_preempt = false
	var busy := caption_busy or not _queue.is_empty()
	engine.set_var("player.awake_s", float(engine.get_var("player.awake_s")) + dt)
	if _last_feet != null and dt > 0.0:
		var step := Vector2(feet.x - _last_feet.x, feet.z - _last_feet.z).length() / dt
		if step > WALK_SPEED:
			engine.set_var("player.walk_s", float(engine.get_var("player.walk_s")) + dt)
	_last_feet = feet
	engine.tick(dt, busy, PASSIVE_QUIET)
	var passive_busy := busy or not _queue.is_empty() or float(engine.get_var("story.quiet_s")) < PASSIVE_QUIET
	_zones(feet, passive_busy)
	passive_busy = passive_busy or not _queue.is_empty()
	_gazes_pose(dt, eye, forward, feet, passive_busy, ray_occluded)
	if _queue.is_empty() or caption_busy or _since_line < LINE_GAP:
		return {}
	_since_line = 0.0
	return _shown(_queue.pop_front())

func _shown(post: Dictionary) -> Dictionary:
	if not bool(post.get("passive", false)) and str(post.get("trigger", "")).begins_with("after "):
		_reply_shown_at = _clock
	return post

## Zones set their variables at once; the `enter` trigger waits (while the player stays inside)
## until the bar is quiet, then fires once.
func _zones(feet: Vector3, busy: bool) -> void:
	var cot: Vector3 = points.get("cot", Vector3.ZERO)
	var outside_wing := feet.x - cot.x > WING_EXIT_DX
	if outside_wing != _was_outside_wing:
		_was_outside_wing = outside_wing
		if outside_wing:
			engine.set_var("player.left_wing", true)
			_pending_enter["left_wing"] = true
		else:
			_pending_enter.erase("left_wing")
	var pend: Vector3 = points.get("pendulum", Vector3(INF, 0, INF))
	var in_nave := Vector2(feet.x - pend.x, feet.z - pend.z).length() < NAVE_RADIUS
	if in_nave != bool(engine.get_var("player.in_nave")):
		engine.set_var("player.in_nave", in_nave)
		if in_nave:
			_pending_enter["nave"] = true
		else:
			_pending_enter.erase("nave")
	if busy:
		return
	for zone in _pending_enter.keys():
		_pending_enter.erase(zone)
		engine.fire("enter", zone, false)
		if not _queue.is_empty():
			return

func _gazes_pose(dt: float, eye: Vector3, forward: Vector3, feet: Vector3, busy: bool, ray_occluded := Callable()) -> void:
	if busy:
		_gaze.clear()  # no charging up while a line shows or the bar is still settling
		return
	var pend: Vector3 = points.get("pendulum", Vector3(INF, 0, INF))
	var near_pend := Vector2(feet.x - pend.x, feet.z - pend.z).length()
	var bob := pend + Vector3(0.0, 1.2, 0.0)
	var seen := {}   # target -> how centred (1 = dead centre)
	if engine.get_var("story.scene_s") > 0.6:
		if forward.y > PIVOT_Y and near_pend < PIVOT_REACH:
			seen["vault_pivot"] = 0.5
		elif forward.y > LOOK_UP_Y:
			seen["vault"] = 0.5
		elif forward.y > WINDOW_Y and bool(engine.get_var("player.left_wing")):
			seen["high_window"] = 0.5
	var lamp_held := bool(engine.get_var("lamp.held"))
	var checks := [
		["beds", points.get("beds", []), 7.0],
		["neighbor_bed", [points.get("neighbor_bed", Vector3(INF, 0, INF))], 3.0],
		["stool", [points.get("watch", Vector3(INF, 0, INF))], 2.8],
		["rules", [points.get("rules", Vector3(INF, 0, INF))], 2.8],
		["desk", [points.get("desk", Vector3(INF, 0, INF))], 4.0],
		["refectory", [points.get("refectory", Vector3(INF, 0, INF))], 6.0],
		["north_gate", [points.get("gate", Vector3(INF, 0, INF))], 6.0],
		["pendulum", [bob], 4.5],
	]
	if not lamp_held:
		checks.append(["lamp", [points.get("lamp", Vector3(INF, 0, INF))], 2.8])
	elif forward.y < LOOK_DOWN_Y:
		seen["lamp"] = 0.5
	for c in checks:
		var d := _gazing_at(eye, forward, c[1], float(c[2]))
		if d > -1.0:
			seen[c[0]] = d
	if near_pend > 7.0:
		var d := _gazing_at(eye, forward, [bob], 40.0, 0.96)
		if d > -1.0:
			seen["pendulum_far"] = d
	# Only the target nearest the centre of view charges: one glance at the bedside does not
	# fill several gaze timers at once (look-up / look-down targets win only when alone).
	var best := ""
	for key in seen:
		# Do not charge gaze or pull FOV on targets with no playable gaze cue right now.
		if engine.candidates("gaze", key).is_empty():
			continue
		if ray_occluded.is_valid() and bool(ray_occluded.call(eye, key)):
			continue
		if best == "" or float(seen[key]) > float(seen[best]):
			best = key
	for key in _gaze.keys():
		if key != best:
			_gaze.erase(key)
	if best == "":
		return
	_gaze[best] = float(_gaze.get(best, 0.0)) + dt
	if float(_gaze[best]) >= GAZE_HOLD:
		_gaze.erase(best)
		engine.fire("gaze", best, false)

## How centred the nearest point in reach is (its view dot), or -2 when none is in the cone.
static func _gazing_at(eye: Vector3, forward: Vector3, pts: Array, reach: float, dot := GAZE_DOT) -> float:
	var best := -2.0
	for p in pts:
		if not p is Vector3 or not is_finite((p as Vector3).x):
			continue
		var to: Vector3 = p - eye
		var d := to.length()
		if d > 0.05 and d <= reach:
			var f := forward.dot(to / d)
			if f >= dot:
				best = maxf(best, f)
	return best
