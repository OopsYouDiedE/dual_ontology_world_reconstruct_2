extends Node
## Human-shaped input for autoplay recordings (tools only; the game never loads this).
## Everything goes in the way a player's hands would: mouse-motion events for the eyes, held
## WASD / Shift actions for the feet, key events for E / Q / T / Tab / V / 1-4 / Esc. No game
## state is set directly, so a recording shows whether the triggers answer real play.
##
##   eyes     saccades with a minimum-jerk profile, overshoot and a small correction, smooth
##            pursuit of a fixed point while walking, micro drift and breathing sway at rest;
##            while walking the eyes lead along the path unless something holds them.
##   feet     A* over the room's walkable cells and physics clearance; 8-way keys relative to
##            where the camera faces (so looking aside while walking strafes, as on a keyboard).
##   reading  each caption that appears is read at the persona's characters-per-second; patient
##            readers also wait for the bar to clear and pause before moving on.
##   checks   expect() / expect_none() record whether a line the script should (or should not)
##            play did so — shown on the overlay and in the timeline for review.
##   rules    an independent check of every story post against what the pilot itself saw and did
##            (gaze really held on the target for the hold time, passive lines only after a quiet
##            bar, interact / choice lines right after a key, actions cutting in at once, enter
##            lines only inside the zone, one-shot lines only once) — see _audit_post.
##   track    feet / view samples every TRACK_DT for route maps in batch statistics.
##   observer a real player plays (hall_autoplay.gd --human): the pilot drives nothing, records
##            the player's own keys / clicks / wheel, and runs the same rules, track and cognition.

const Stage := preload("res://framework/rendering/AcademyStage.gd")

signal noted(entry: Dictionary)

const CELL := 0.25
## How far back expect() looks for a line the action just played.
const LOOKBACK := 1.6
const CLEARANCE := 0.3
const TRACK_DT := 0.2
## Oracle tolerances (a little looser than the driver's own constants so only real misfires show).
const GAZE_HOLD := 0.9
const GAZE_DOT := 0.955
const QUIET_MIN := 2.3
const KEY_WINDOW := 0.8
const CUT_IN := 0.45

var game: Node
var rv: Node
var player: Node
var rng := RandomNumberGenerator.new()
## Persona parameters (see HallPersonas.PROFILES).
var p := {}
var t := 0.0
var intent := ""
var entries: Array = []
var expectations: Array = []
var posts: Array = []
var held := {}
var last_key := ""
var last_key_t := -99.0
var mouse_px := 0.0
var walking := false

# eyes
var _sac := {}
var _hold = null          # Vector3 the eyes rest on (pursuit), or null
var _hold_angles = null   # Vector2 yaw / pitch the eyes rest on, or null
var _path_dir := Vector3.ZERO
var _noise_t := 0.0
var _last_desired := Vector2.ZERO
# feet
var _astar: AStarGrid2D
var _origin := Vector2.ZERO
var _keys_now := {}
var _fired_seen := {}
# reading
var _read_until := 0.0
var _seen_caption_text := {}
# batch statistics
var track: Array = []
var rule_log: Array = []
var _track_next := 0.0
var _view_log: Array = []
var _last_busy_t := -99.0
var _last_tap_t := -99.0
var _post_count := {}
var _nav_dump := {}
## Cognition: every change of a story variable the script itself writes (what the characters
## know, hold, feel and think of each other), with the cue that changed it.
var cognition: Array = []
## Real-player recording: no eyes / feet / keys from the pilot, only observation.
var observer := false
var _vars_seen := {}
var _last_cause := ""
var _last_cause_t := -99.0
## Host-maintained bookkeeping that is not a character's knowledge.
const COGNITION_SKIP := ["player.awake_s", "player.walk_s", "player.in_nave", "pendulum.timing", "north_gate.mist"]

func setup(host: Node, persona: Dictionary, seed_value: int) -> void:
	game = host
	rv = game.room_view
	player = rv._player
	p = persona
	rng.seed = seed_value
	_noise_t = rng.randf() * 100.0
	game._story.engine.posted.connect(_on_posted)
	game._story.engine.hook.connect(_on_hook)
	_fired_seen = game._story.engine.state.fired.duplicate()
	_vars_seen = game._story.engine.state.vars.duplicate()
	_build_nav()
	if not observer:
		rv.click_to_look_hint = false

func _process(dt: float) -> void:
	t += dt
	_noise_t += dt
	if not is_instance_valid(player):
		return
	if not observer:
		_drive_eyes(dt)
	_observe()
	_watch_silent()
	_watch_cognition()
	_check_expectations()
	if last_key_t < t - 0.6:
		last_key = ""

## Observer mode: the player's own presses are the "key" evidence for interact / choice lines.
## Runs before the game sees the event (later root children get input first); never consumes it.
const OBSERVED_SKIP := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SHIFT]

func _input(event: InputEvent) -> void:
	if not observer:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode
		if code in OBSERVED_SKIP:
			return
		_last_tap_t = t
		last_key = OS.get_keycode_string(code)
		last_key_t = t
		note("input", "按 " + last_key)
	elif event is InputEventMouseButton and event.pressed:
		_last_tap_t = t
		var names := {MOUSE_BUTTON_LEFT: "左键", MOUSE_BUTTON_RIGHT: "右键", MOUSE_BUTTON_WHEEL_UP: "滚轮上", MOUSE_BUTTON_WHEEL_DOWN: "滚轮下", MOUSE_BUTTON_MIDDLE: "中键"}
		note("input", "鼠标 " + str(names.get(event.button_index, event.button_index)))

# ── log ───────────────────────────────────────────────────────────────────────

func note(kind: String, text: String, extra := {}) -> void:
	var e := {"t": snappedf(t, 0.01), "clock": game._story.engine.clock_text() if game._story.active else "", "kind": kind, "text": text}
	e.merge(extra)
	entries.append(e)
	noted.emit(e)

func want(text: String) -> void:
	intent = text
	note("intent", text)

func _on_posted(post: Dictionary) -> void:
	var here := feet() if is_instance_valid(player) else Vector3.ZERO
	var row := {"t": t, "id": str(post.id), "trigger": str(post.get("trigger", "")), "passive": bool(post.get("passive", false)), "text": str(post.text), "by": str(post.by), "shown": false,
		"x": snappedf(here.x, 0.01), "z": snappedf(here.z, 0.01)}
	row["clock"] = snappedf(game._story.engine.state.clock_minutes, 0.01)
	posts.append(row)
	_last_cause = row.id
	_last_cause_t = t
	_audit_post(row)
	note("post", "%s ← %s%s" % [row.id, row.trigger, "（被动）" if row.passive else ""], {"id": row.id, "trigger": row.trigger, "passive": row.passive, "line": row.text})
	for x in expectations:
		if x.done:
			continue
		if row.id in x.ids:
			row["claimed"] = true
			x.done = true
			x.ok = not x.negative
			x.hit = row.id
			x.at = t
			note("check", ("✓ " if x.ok else "✗ ") + _expect_text(x), {"ok": x.ok})

## Silent cues (effects / hooks only, no line) count for checks too: a hook names its cue, and a
## cue newly in the fired set that never posted was silent.
func _on_hook(name: String, cue_id: String) -> void:
	note("hook", "%s ← %s" % [name, cue_id], {"id": cue_id})
	_silent_fired(cue_id, "hook " + name)

func _watch_silent() -> void:
	if not game._story.active:
		return
	var fired: Dictionary = game._story.engine.state.fired
	if fired.size() == _fired_seen.size():
		return
	for id in fired:
		if not _fired_seen.has(id):
			_fired_seen[id] = true
			if not posts.any(func(r): return r.id == id):
				note("silent", "%s（静默）" % id, {"id": id})
				_silent_fired(id, "静默")

func _silent_fired(cue_id: String, how: String) -> void:
	_last_cause = cue_id
	_last_cause_t = t
	for x in expectations:
		if not x.done and cue_id in x.ids:
			x.done = true
			x.ok = not x.negative
			x.hit = cue_id
			x.at = t
			note("check", ("✓ " if x.ok else "✗ ") + _expect_text(x) + "（" + how + "）", {"ok": x.ok})

## A caption actually appeared on screen (the driver may hold or drop what the engine posted).
func on_caption_shown(speaker: String, text: String) -> void:
	for i in range(posts.size() - 1, -1, -1):
		if not posts[i].shown and posts[i].text == text:
			posts[i].shown = true
			posts[i]["shown_t"] = t
			note("shown", "%s：%s" % [speaker if speaker != "" else "心声", text], {"id": posts[i].id})
			return
	note("shown", "%s：%s" % [speaker if speaker != "" else "心声", text])

## Expect one of `ids` to play within `within` seconds (soft = the script may rightly hold it
## back, e.g. a passive line while another speaks; it is reported, not counted as a failure).
func expect(ids: Array, within := 6.0, label := "", soft := false) -> void:
	var x := {"ids": ids, "label": label, "made": t, "within": within, "done": false, "ok": false, "negative": false, "soft": soft, "hit": ""}
	expectations.append(x)
	note("expect", "期望 " + _expect_text(x))
	for h in entries.slice(maxi(0, entries.size() - 12)):
		if h.kind in ["hook", "silent"] and str(h.get("id", "")) in ids and t - float(h.t) <= LOOKBACK and not x.done:
			x.done = true
			x.ok = true
			x.hit = str(h.id)
			x.at = float(h.t)
			note("check", "✓ " + _expect_text(x) + "（静默）", {"ok": true})
	if x.done:
		return
	# The key press that set it off may already have played it this very frame.
	for i in range(posts.size() - 1, -1, -1):
		var row: Dictionary = posts[i]
		if t - float(row.t) > LOOKBACK:
			break
		if row.id in ids and not row.get("claimed", false):
			row["claimed"] = true
			x.done = true
			x.ok = true
			x.hit = row.id
			x.at = float(row.t)
			note("check", "✓ " + _expect_text(x), {"ok": true})
			break

## Expect none of `ids` to play within `within` seconds.
func expect_none(ids: Array, within := 3.0, label := "") -> void:
	var x := {"ids": ids, "label": label, "made": t, "within": within, "done": false, "ok": false, "negative": true, "soft": false, "hit": ""}
	expectations.append(x)
	note("expect", "期望不触发 " + _expect_text(x))

func _expect_text(x: Dictionary) -> String:
	var what := " / ".join(x.ids)
	if x.label != "":
		what = "%s（%s）" % [x.label, what]
	if x.done and x.hit != "":
		return "%s → %s @%.1fs" % [what, x.hit, x.at]
	return "%s ≤%.0fs%s" % [what, x.within, "，软" if x.soft else ""]

func _check_expectations() -> void:
	for x in expectations:
		if x.done or t - x.made < x.within:
			continue
		x.done = true
		x.ok = x.negative
		x.at = t
		note("check", ("✓ 未触发（正确）" if x.ok else ("△ 未触发（软）" if x.soft else "✗ 未触发")) + " " + _expect_text(x), {"ok": x.ok, "soft": x.soft})

func pending_expectations() -> Array:
	return expectations.filter(func(x): return not x.done)

# ── time ──────────────────────────────────────────────────────────────────────

func wait(sec: float) -> void:
	var end := t + sec
	while t < end:
		await get_tree().process_frame

func wait_until(cond: Callable, limit := 20.0) -> bool:
	var end := t + limit
	while t < end:
		if cond.call():
			return true
		await get_tree().process_frame
	return false

func jitter(a: float, b: float) -> float:
	return rng.randf_range(a, b)

# ── eyes ──────────────────────────────────────────────────────────────────────

func camera() -> Camera3D:
	return player.camera()

func eye_pos() -> Vector3:
	return camera().global_position

func angles_to(point: Vector3) -> Vector2:
	var d := point - eye_pos()
	return Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))

## Where the camera will end up once the mouse already sent has settled.
func _aim_base() -> Vector2:
	var pend: Vector2 = player._look_pending
	return Vector2(wrapf(player._yaw + pend.x, -PI, PI), player._pitch + pend.y)

static func _min_jerk(s: float) -> float:
	s = clampf(s, 0.0, 1.0)
	return s * s * s * (10.0 - 15.0 * s + 6.0 * s * s)

## Start a saccade to (yaw, pitch); duration grows with amplitude (Fitts-like), scaled by
## persona look speed. Overshoot lands a little past and corrects back.
func _saccade(to: Vector2, speed := 1.0) -> float:
	var from := _aim_base()
	var amp := Vector2(angle_difference(from.x, to.x), to.y - from.y).length()
	var dur := (0.16 + 0.32 * sqrt(amp)) / maxf(0.2, float(p.get("look_speed", 1.0)) * speed)
	var over := 1.0 + float(p.get("overshoot", 0.06)) * rng.randf_range(0.4, 1.2) if amp > 0.25 else 1.0
	_sac = {"from": from, "to": to, "over": over, "dur": dur, "el": 0.0, "fix": false}
	return dur

func look_at(point: Vector3, hold := true, speed := 1.0) -> void:
	_hold = null
	_hold_angles = null
	var dur := _saccade(angles_to(point), speed)
	_sac["point"] = point
	await wait(dur + 0.05)
	while not _sac.is_empty():
		await get_tree().process_frame
	if hold:
		_hold = point

func look_angles(yaw: float, pitch: float, hold := true, speed := 1.0) -> void:
	_hold = null
	_hold_angles = null
	var dur := _saccade(Vector2(yaw, pitch), speed)
	await wait(dur + 0.05)
	while not _sac.is_empty():
		await get_tree().process_frame
	if hold:
		_hold_angles = Vector2(yaw, pitch)

func release_eyes() -> void:
	_hold = null
	_hold_angles = null

## Look at a point and keep it there for `sec` (a deliberate look: gaze triggers charge).
func gaze(point: Vector3, sec := 1.6) -> void:
	await look_at(point)
	await idle(sec)

## Quick glance with an early return (shorter than the gaze hold: should not fire anything).
func flick(point: Vector3, sec := 0.25) -> void:
	await look_at(point, true, 1.8)
	await wait(sec)

## Look around the room: a few fixations spread over `span` radians of yaw.
func scan(span := 2.0, fixations := 4, pitch := 0.05) -> void:
	var base := _aim_base().x
	for i in fixations:
		var yaw := base - span * 0.5 + span * (float(i) + rng.randf_range(0.0, 0.6)) / float(fixations)
		await look_angles(wrapf(yaw, -PI, PI), pitch + rng.randf_range(-0.08, 0.1))
		await wait(rng.randf_range(0.35, 0.9) / maxf(0.3, float(p.get("look_speed", 1.0))))

func _drive_eyes(dt: float) -> void:
	var walk_view: bool = rv.is_walking_view()
	if not walk_view:
		_sac = {}
		return
	# Never grab the desktop mouse: the view is turned directly (the same orbit_by a captured
	# mouse would drive), so the person at the computer keeps their cursor during a recording.
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var base := _aim_base()
	var desired := base
	if not _sac.is_empty():
		_sac.el += dt
		var s := _min_jerk(_sac.el / _sac.dur)
		var target: Vector2 = angles_to(_sac.point) if _sac.has("point") else _sac.to
		var dy: float = angle_difference(_sac.from.x, target.x) * _sac.over
		var dp: float = (target.y - _sac.from.y) * _sac.over
		desired = Vector2(_sac.from.x + dy * s, _sac.from.y + dp * s)
		if _sac.el >= _sac.dur:
			if _sac.over != 1.0:
				var point = _sac.get("point", null)
				_sac = {"from": desired, "to": target, "over": 1.0, "dur": rng.randf_range(0.12, 0.22), "el": 0.0}
				if point != null:
					_sac["point"] = point
			else:
				_sac = {}
	elif _hold != null:
		var a := angles_to(_hold)
		desired = Vector2(lerp_angle(base.x, a.x, 1.0 - exp(-10.0 * dt)), lerpf(base.y, a.y, 1.0 - exp(-10.0 * dt)))
	elif _hold_angles != null:
		desired = Vector2(lerp_angle(base.x, _hold_angles.x, 1.0 - exp(-8.0 * dt)), lerpf(base.y, _hold_angles.y, 1.0 - exp(-8.0 * dt)))
	elif walking and _path_dir.length() > 0.1:
		var yaw := atan2(-_path_dir.x, -_path_dir.z)
		var rate := float(p.get("turn_rate", 4.0))
		desired = Vector2(lerp_angle(base.x, yaw, 1.0 - exp(-rate * dt)), lerpf(base.y, -0.06, 1.0 - exp(-2.0 * dt)))
	# Micro drift and breathing: a resting hand never holds the mouse perfectly still.
	var j := float(p.get("jitter", 0.004))
	desired.x += (sin(_noise_t * 1.7) + 0.6 * sin(_noise_t * 4.3 + 1.1)) * j * dt * 6.0
	desired.y += (sin(_noise_t * 0.9 + 0.4) * 0.5 + sin(_noise_t * 1.57) * 0.35) * j * dt * 4.0
	desired.y = clampf(desired.y, -Stage.PITCH_LIMIT + 0.05, Stage.PITCH_LIMIT - 0.05)
	var d := Vector2(angle_difference(base.x, desired.x), desired.y - base.y)
	var rel := Vector2(-d.x, -d.y) / Stage.LOOK_SENSITIVITY
	mouse_px = lerpf(mouse_px, rel.length() / maxf(dt, 0.001), 0.25)
	if rel.length_squared() < 0.0004:
		return
	player.orbit_by(rel)

# ── hands ─────────────────────────────────────────────────────────────────────

const KEY_NAMES := {KEY_E: "E", KEY_Q: "Q", KEY_T: "T", KEY_TAB: "Tab", KEY_V: "V", KEY_ESCAPE: "Esc",
	KEY_1: "1", KEY_2: "2", KEY_3: "3", KEY_4: "4", KEY_SPACE: "Space"}

func tap(code: Key, why := "") -> void:
	var down := InputEventKey.new()
	down.physical_keycode = code
	down.keycode = code
	down.pressed = true
	_last_tap_t = t
	Input.parse_input_event(down)
	await wait(rng.randf_range(0.06, 0.12))
	var up := InputEventKey.new()
	up.physical_keycode = code
	up.keycode = code
	Input.parse_input_event(up)
	last_key = str(KEY_NAMES.get(code, OS.get_keycode_string(code)))
	last_key_t = t
	note("input", "按 %s%s" % [last_key, ("  · " + why) if why != "" else ""])

func wheel(down := true) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	ev.pressed = true
	Input.parse_input_event(ev)
	last_key = "滚轮" + ("↓" if down else "↑")
	_last_tap_t = t
	last_key_t = t
	note("input", last_key)
	await wait(0.12)

func _set_keys(keys: Dictionary) -> void:
	for a in ["move_up", "move_down", "move_left", "move_right", "rogue_sprint"]:
		var on := bool(keys.get(a, false))
		if on and not Input.is_action_pressed(a):
			Input.action_press(a)
		elif not on and Input.is_action_pressed(a):
			Input.action_release(a)
	held = keys

func stop_feet() -> void:
	_set_keys({})
	walking = false
	_path_dir = Vector3.ZERO

# ── feet ──────────────────────────────────────────────────────────────────────

func feet() -> Vector3:
	return player.global_position

func _build_nav() -> void:
	var cells = rv._walkable_cells
	if cells is Dictionary:
		cells = cells.keys()
	var lo := Vector2i(9999, 9999)
	var hi := Vector2i(-9999, -9999)
	var walk := {}
	for c in cells:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
		walk[c] = true
	_origin = Vector2(lo.x, lo.y)
	var n := Vector2i(int((hi.x - lo.x + 1) / CELL), int((hi.y - lo.y + 1) / CELL))
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(Vector2i.ZERO, n)
	_astar.cell_size = Vector2.ONE
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = CLEARANCE
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = player.collision_mask
	q.exclude = [player.get_rid()]
	var pend: Vector3 = game._story.points.get("pendulum", Vector3(INF, 0, INF))
	var blocked := 0
	for x in n.x:
		for z in n.y:
			var w := _cell_world(Vector2i(x, z))
			var solid := not walk.has(Vector2i(floori(w.x), floori(w.z)))
			if not solid and is_finite(pend.x) and Vector2(w.x - pend.x, w.z - pend.z).length() < 1.9:
				solid = true  # the swinging bob has no collider worth trusting: keep clear of it
			if not solid:
				for y in [0.45, 1.1]:
					q.transform = Transform3D(Basis.IDENTITY, Vector3(w.x, y, w.z))
					if not space.intersect_shape(q, 1).is_empty():
						solid = true
						break
			if solid:
				_astar.set_point_solid(Vector2i(x, z), true)
				blocked += 1
	var rows := PackedStringArray()
	for z in n.y:
		var line := ""
		for x in n.x:
			line += "#" if _astar.is_point_solid(Vector2i(x, z)) else "."
		rows.append(line)
	_nav_dump = {"origin": [_origin.x, _origin.y], "cell": CELL, "w": n.x, "h": n.y, "rows": rows}
	note("state", "寻路网格 %d×%d，占用 %d 格" % [n.x, n.y, blocked])

func _cell_of(w: Vector3) -> Vector2i:
	return Vector2i(int(floor((w.x - _origin.x) / CELL)), int(floor((w.z - _origin.y) / CELL)))

func _cell_world(c: Vector2i) -> Vector3:
	return Vector3(_origin.x + (c.x + 0.5) * CELL, 0.0, _origin.y + (c.y + 0.5) * CELL)

func _free_near(c: Vector2i, radius := 12) -> Vector2i:
	if _astar.is_in_boundsv(c) and not _astar.is_point_solid(c):
		return c
	for r in range(1, radius + 1):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var k := c + Vector2i(dx, dz)
				if _astar.is_in_boundsv(k) and not _astar.is_point_solid(k):
					var d := Vector2(dx, dz).length()
					if d < best_d:
						best_d = d
						best = k
		if best.x >= 0:
			return best
	return c

## A free spot about `dist` from `target`, on the side facing `from` (where a person would stand).
func stand_point(target: Vector3, dist := 1.3, from := Vector3.INF) -> Vector3:
	var origin := feet() if not from.is_finite() else from
	var away := Vector3(origin.x - target.x, 0.0, origin.z - target.z)
	away = away.normalized() if away.length() > 0.05 else Vector3(1, 0, 0)
	var best := Vector3.INF
	var best_score := INF
	var here := _free_near(_cell_of(feet()))
	for k in 16:
		var dir := away.rotated(Vector3.UP, TAU * float(k) / 16.0)
		# Wider rings too (still inside the HUD's 2.85 m select distance): beside a cot or a desk the
		# near ring is often all bed frame, and a person simply stands a step further off.
		for r in [dist, dist * 0.8, dist * 1.25, 1.9, 2.3, 2.6]:
			var w: Vector3 = Vector3(target.x, 0.0, target.z) + dir * float(r)
			var c := _cell_of(w)
			if not _astar.is_in_boundsv(c) or _astar.is_point_solid(c):
				continue
			if c != here and _astar.get_id_path(here, c).is_empty():
				continue
			var score := dir.angle_to(away) * 1.5 + absf(float(r) - dist) + Vector2(w.x - origin.x, w.z - origin.z).length() * 0.05
			if score < best_score:
				best_score = score
				best = w
	return best if best.is_finite() else feet()  # nowhere better reachable: stay and reach from here

func plan(goal: Vector3) -> Array:
	var a := _free_near(_cell_of(feet()))
	var b := _free_near(_cell_of(goal))
	var raw: PackedVector2Array = _astar.get_point_path(a, b)
	if raw.is_empty():
		return []
	var pts: Array = []
	for v in raw:
		pts.append(_cell_world(Vector2i(int(v.x), int(v.y))))
	# String-pull: keep only the corners a straight walk cannot skip.
	var out: Array = [pts[0]]
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _clear_line(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	if Vector2(goal.x - out[-1].x, goal.z - out[-1].z).length() < 0.4 and not _astar.is_point_solid(_cell_of(goal)):
		out[-1] = Vector3(goal.x, 0.0, goal.z)
	return out

func _clear_line(a: Vector3, b: Vector3) -> bool:
	var d := Vector2(b.x - a.x, b.z - a.z).length()
	var steps := int(ceil(d / (CELL * 0.5)))
	for s in steps + 1:
		var w := a.lerp(b, float(s) / maxf(1.0, float(steps)))
		if _astar.is_point_solid(_cell_of(w)):
			return false
	return true

## Walk to `goal`. opts: sprint (bool), arrive (m), timeout (s), turn_first (bool: face the way
## before stepping off), look (Vector3: keep the eyes on this while walking — strafes).
func walk_to(goal: Vector3, opts := {}) -> bool:
	var path := plan(goal)
	var arrive := float(opts.get("arrive", 0.35))
	if path.is_empty():
		note("state", "找不到去 (%.1f, %.1f) 的路" % [goal.x, goal.z])
		return false
	var sprint := bool(opts.get("sprint", false))
	var timeout := float(opts.get("timeout", 45.0))
	var look_point = opts.get("look", null)
	if look_point != null:
		_hold = look_point
	elif not bool(opts.get("keep_eyes", false)):
		release_eyes()
	var start := t
	var idx := 1
	var last := feet()
	var last_t := t
	var stalls := 0
	walking = true
	if bool(opts.get("turn_first", p.get("turn_first", false))) and look_point == null:
		var first: Vector3 = path[mini(1, path.size() - 1)]
		var a := angles_to(first + Vector3.UP * Stage.EYE_HEIGHT)
		await look_angles(a.x, -0.05, false)
	while true:
		await get_tree().process_frame
		if not rv.is_walking_view():
			_set_keys({})
			continue
		var pos := feet()
		var flat := Vector2(goal.x - pos.x, goal.z - pos.z).length()
		if flat < arrive:
			break
		if t - start > timeout:
			note("state", "走路超时，停在 (%.1f, %.1f)" % [pos.x, pos.z])
			stop_feet()
			return false
		while idx < path.size() - 1 and Vector2(path[idx].x - pos.x, path[idx].z - pos.z).length() < 0.45:
			idx += 1
		var target: Vector3 = path[idx]
		var dir := Vector3(target.x - pos.x, 0.0, target.z - pos.z)
		if dir.length() < 0.05:
			idx = mini(idx + 1, path.size() - 1)
			continue
		dir = dir.normalized()
		_path_dir = dir
		var keys := _keys_for(dir)
		# Slow down near the goal the way a person eases off the key (tap-walks the last step).
		if flat < 0.9 and fmod(t, 0.3) > 0.18:
			keys = {}
		keys["rogue_sprint"] = sprint and flat > 2.0 and not keys.is_empty()
		_set_keys(keys)
		if t - last_t > 0.6:
			if pos.distance_to(last) < 0.08:
				stalls += 1
				note("state", "被挡住，侧移重找路（第 %d 次）" % stalls)
				_set_keys(_keys_for(dir.rotated(Vector3.UP, PI * 0.5 * (1 if stalls % 2 == 0 else -1))))
				await wait(0.35)
				path = plan(goal)
				idx = 1
				if path.size() < 2 or stalls > 6:
					stop_feet()
					return false
			last = feet()
			last_t = t
	stop_feet()
	return true

func _keys_for(dir: Vector3) -> Dictionary:
	var yaw: float = player._yaw
	var local := dir.rotated(Vector3.UP, -yaw)
	var a := atan2(local.x, -local.z)
	var sector := int(round(a / (PI / 4.0)))
	sector = posmod(sector, 8)
	var keys := {}
	match sector:
		0: keys = {"move_up": true}
		1: keys = {"move_up": true, "move_right": true}
		2: keys = {"move_right": true}
		3: keys = {"move_down": true, "move_right": true}
		4: keys = {"move_down": true}
		5: keys = {"move_down": true, "move_left": true}
		6: keys = {"move_left": true}
		7: keys = {"move_up": true, "move_left": true}
	return keys

# ── reading ───────────────────────────────────────────────────────────────────

func caption_texts() -> Array:
	var dp = game.dialogue_presenter
	if not is_instance_valid(dp) or not is_instance_valid(dp.captions):
		return []
	var out: Array = []
	for k in dp.captions.entries:
		var e = dp.captions.entries[k]
		var label = e.get("label") if e is Dictionary else e
		if label is Label:
			out.append((label as Label).text)
		elif e is Dictionary and e.has("text"):
			out.append(str(e.text))
	return out

func caption_busy() -> bool:
	return is_instance_valid(game.dialogue_presenter) and game.dialogue_presenter.has_active_caption()

## Read what is on the caption bar the way this persona reads. Returns when done.
##   read_cps  characters per second (0 = does not read at all)
##   patience  wait for the bar to clear, then pause `reflect` seconds
func read(max_wait := 14.0) -> void:
	var cps := float(p.get("read_cps", 7.0))
	if cps <= 0.0:
		return
	var end := t + max_wait
	var appeared := await wait_until(func(): return caption_busy(), 0.7)
	if not appeared:
		return
	var deadline := t
	var counted := {}
	while t < end:
		for txt in caption_texts():
			if not counted.has(txt):
				counted[txt] = true
				deadline = maxf(deadline, t) + 0.3 + float(str(txt).length()) / cps
		var busy := caption_busy()
		if t >= deadline and (not bool(p.get("patient", false)) or not busy):
			break
		await get_tree().process_frame
	if bool(p.get("patient", false)):
		await wait(rng.randf_range(float(p.get("reflect_min", 0.4)), float(p.get("reflect_max", 1.2))))

## Wait for the caption bar to be clear (a reader does not start the next thing mid-line).
func settle(extra := 0.0, limit := 12.0) -> void:
	await wait_until(func(): return not caption_busy(), limit)
	if extra > 0.0:
		await wait(extra)

## Stand still with the eyes resting (drift and breath only).
func idle(sec: float) -> void:
	stop_feet()
	await wait(sec)

# ── interaction ───────────────────────────────────────────────────────────────

func groups() -> Array:
	return game.runtime.interactions.last_groups() if is_instance_valid(game.runtime) else []

func find_hotspot(group_id: String, hotspot_id: String) -> Dictionary:
	for g in groups():
		if str(g.id) != group_id:
			continue
		var hs: Array = g.hotspots
		for i in hs.size():
			if str(hs[i].get("id", "")) == hotspot_id or str(hs[i].get("order_id", "")) == hotspot_id:
				return {"group": g, "index": i, "hotspot": hs[i]}
	return {}

## The teammate group holding `order_id` (TeammateInteractable groups carry teammate = true).
func find_order(order_id: String) -> Dictionary:
	for g in groups():
		if not bool(g.get("teammate", false)):
			continue
		var hs: Array = g.hotspots
		for i in hs.size():
			if str(hs[i].get("order_id", "")) == order_id:
				return {"group": g, "index": i, "hotspot": hs[i]}
	return {}

func detroit() -> bool:
	return is_instance_valid(game.dual_ui) and game.dual_ui.mode == 1

func _focused(group_id: String, hotspot_id: String) -> bool:
	var s: Dictionary = game.dual_ui.get_state_snapshot()
	if detroit():
		return str(s.detroit_focus_id) == hotspot_id
	return str(s.cplus_focus_group) == group_id and str(s.cplus_state) == "selected"

## Walk up to a hotspot, aim at it and pick it the way the HUD offers (E for the highlighted
## entry, a number key or the mouse wheel for another one in C+ mode; E on the aimed hotspot in
## Detroit mode). Returns false (and notes why) if it never came into focus.
func use(group_id: String, hotspot_id: String, why := "", opts := {}) -> bool:
	var f := find_hotspot(group_id, hotspot_id)
	if f.is_empty():
		note("state", "没有可用的 %s/%s" % [group_id, hotspot_id])
		return false
	var wpos: Vector3 = f.hotspot.get("world_pos", f.group.get("anchor_world", Vector3.ZERO))
	var reach := float(opts.get("reach", 2.5))
	if Vector2(wpos.x - feet().x, wpos.z - feet().z).length() > reach:
		await walk_to(stand_point(wpos, float(opts.get("stand", 1.35))), {"sprint": bool(opts.get("sprint", p.get("sprint", false))), "arrive": 0.4})
	# C+ draws one marker per group (its anchor): that is what a player aims at, then picks the
	# entry from the list; Detroit mode marks every hotspot, so aim at the hotspot itself.
	var aim: Vector3 = wpos if detroit() else f.group.get("anchor_world", wpos)
	await look_at(aim, true, float(opts.get("look_speed", 1.0)))
	var ok := await wait_until(func(): return _focused(group_id, hotspot_id), 1.2)
	var thieves := {}
	var tries := 0
	while not ok and tries < 3:
		# The prompt did not light up: step closer, or round to another side when something else
		# (Hale beside you, the next item) holds the focus — the way a player shuffles about.
		var snap: Dictionary = game.dual_ui.get_state_snapshot()
		var other := str(snap.cplus_focus_group if not detroit() else snap.detroit_focus_id)
		if other != "" and other != group_id and other != hotspot_id:
			thieves[other] = true
		tries += 1
		var side := feet() - aim
		side.y = 0.0
		side = side.rotated(Vector3.UP, [0.0, 1.2, -1.2][tries - 1]) if side.length() > 0.05 else Vector3(1, 0, 0)
		await walk_to(stand_point(aim, [0.95, 1.2, 1.2][tries - 1], aim + side), {"arrive": 0.3, "look": aim})
		await look_at(aim)
		ok = await wait_until(func(): return _focused(group_id, hotspot_id), 1.5)
	if tries > 0:
		note("state", "瞄准重试 %d 次%s%s" % [tries, "成功" if ok else "仍失败", ("，焦点被 %s 占着" % "、".join(thieves.keys())) if not thieves.is_empty() else ""],
			{"aim_retry": tries, "aim_ok": ok, "thieves": thieves.keys()})
	if not ok:
		var hale_at: Vector3 = game.hall_hale.global_position if is_instance_valid(game.hall_hale) else Vector3.INF
		note("state", "瞄不中 %s/%s（焦点：%s）" % [group_id, hotspot_id, str(game.dual_ui.get_state_snapshot())], {"aim_fail": group_id + "/" + hotspot_id, "thieves": thieves.keys(),
			"feet": [snappedf(feet().x, 0.01), snappedf(feet().z, 0.01)], "aim": [snappedf(aim.x, 0.01), snappedf(aim.y, 0.01), snappedf(aim.z, 0.01)],
			"hale": [snappedf(hale_at.x, 0.01), snappedf(hale_at.z, 0.01)], "aim_err_deg": snappedf(rad_to_deg(acos(clampf((-camera().global_transform.basis.z).dot((aim - eye_pos()).normalized()), -1.0, 1.0))), 0.1)})
		return false
	await wait(rng.randf_range(float(p.get("decide_min", 0.2)), float(p.get("decide_max", 0.7))))
	f = find_hotspot(group_id, hotspot_id)
	if f.is_empty():
		return false
	var label := "%s · %s" % [str(f.hotspot.get("part_name", hotspot_id)), str(f.hotspot.get("verb", ""))]
	if why != "":
		label += "（" + why + "）"
	if detroit():
		await tap(KEY_E, label)
		await _fold_handbook()
		return true
	var count: int = f.group.hotspots.size()
	var cur: int = game.dual_ui._cplus_index
	if f.index == cur or count <= 1:
		await tap(KEY_E, label)
	elif bool(p.get("wheel", false)):
		var steps := posmod(f.index - cur, count)
		for s in steps:
			await wheel(true)
		await tap(KEY_E, label)
	else:
		await tap(KEY_1 + f.index, label)
	await _fold_handbook()
	return true

## Taking the rules copy opens it on the eight rules: read it a while, then fold it with Tab
## (a player who never folds it just stands there; the personas that do not want that read less).
func _fold_handbook(read_s := -1.0) -> void:
	if str(game.modal) != "guide":
		return
	note("state", "拾起抄本，手册自动翻开（八条守则）")
	await wait(read_s if read_s >= 0.0 else jitter(float(p.get("handbook_min", 2.0)), float(p.get("handbook_max", 5.0))))
	if str(game.modal) == "guide":
		await tap(KEY_TAB, "合上手册")
		await wait(0.3)

## Call Hale up with Q and pick one of his orders.
func order(order_id: String, why := "") -> bool:
	var hale: Node3D = game.hall_hale
	if is_instance_valid(hale) and Vector2(hale.position.x - feet().x, hale.position.z - feet().z).length() > 3.2:
		await walk_to(stand_point(hale.position, 1.8), {"arrive": 0.45, "sprint": bool(p.get("sprint", false))})
	if is_instance_valid(hale):
		await look_at(hale.global_position + Vector3.UP * 1.55)
	await tap(KEY_Q, "叫霍铎")
	var ok := await wait_until(func():
		var o := find_order(order_id)
		return not o.is_empty() and str(game.dual_ui.get_state_snapshot().cplus_focus_group) == str(o.group.id), 1.5)
	if not ok:
		note("state", "霍铎的命令里没有 %s（现有：%s）" % [order_id, str(game.teammate_orders().map(func(o): return o.id))])
		return false
	await wait(rng.randf_range(float(p.get("decide_min", 0.2)), float(p.get("decide_max", 0.7))) + 0.2)
	var f := find_order(order_id)
	var label := str(f.hotspot.get("verb", order_id))
	if why != "":
		label += "（" + why + "）"
	if detroit():
		# Distributed HUD: every order is its own marker on his body; aim at that one, press E.
		var hid := str(f.hotspot.get("id", ""))
		var spot: Vector3 = f.hotspot.get("world_pos", hale_head())
		await look_at(spot, true, 1.2)
		var got := await wait_until(func(): return str(game.dual_ui.get_state_snapshot().detroit_focus_id) == hid, 1.5)
		if not got:
			note("state", "底特律模式瞄不中霍铎的 %s（焦点：%s）" % [order_id, str(game.dual_ui.get_state_snapshot().detroit_focus_id)],
				{"aim_fail": "Hale/" + order_id, "thieves": [str(game.dual_ui.get_state_snapshot().detroit_focus_id)]})
			return false
		await tap(KEY_E, label)
		return true
	if f.index == int(game.dual_ui._cplus_index) or f.group.hotspots.size() <= 1:
		await tap(KEY_E, label)
	else:
		await tap(KEY_1 + f.index, label)
	return true

func hale_order_ids() -> Array:
	return game.teammate_orders().map(func(o): return str(o.id))

func hale_head() -> Vector3:
	return game.hall_hale.global_position + Vector3.UP * 1.55 if is_instance_valid(game.hall_hale) else Vector3.INF

# ── batch statistics: track + trigger audit ───────────────────────────────────

func nav_dump() -> Dictionary:
	return _nav_dump

## Per frame: remember what the eyes and feet did (the oracle the posts are checked against).
func _observe() -> void:
	if caption_busy():
		_last_busy_t = t
	var cam := camera()
	if cam == null:
		return
	var fwd := -cam.global_transform.basis.z
	_view_log.append([t, cam.global_position, fwd, feet()])
	while _view_log.size() > 2 and t - float(_view_log[0][0]) > 1.6:
		_view_log.pop_front()
	if t >= _track_next:
		_track_next = t + TRACK_DT
		var f := feet()
		var moving := 2 if bool(held.get("rogue_sprint", false)) else (1 if not held.is_empty() else 0)
		if observer:
			var v: Vector3 = player.velocity
			moving = 0 if Vector2(v.x, v.z).length() < 0.2 else (2 if Input.is_action_pressed("rogue_sprint") else 1)
		track.append([snappedf(t, 0.01), snappedf(f.x, 0.01), snappedf(f.z, 0.01), snappedf(player._yaw, 0.01), snappedf(player._pitch, 0.01), moving])

func _rule(ok: bool, code: String, row: Dictionary, detail: String) -> void:
	var r := {"t": snappedf(t, 0.01), "ok": ok, "rule": code, "id": str(row.get("id", "")), "trigger": str(row.get("trigger", "")), "detail": detail}
	rule_log.append(r)
	if not ok:
		note("rule", "✗ 规则 %s：%s ← %s（%s）" % [code, r.id, r.trigger, detail], {"id": r.id, "ok": false})

## The gaze target named by the trigger, checked from the pilot's own frame log (not the
## driver's timers): the share of the last GAZE_HOLD seconds the view was on it.
func _gaze_share(target: String) -> float:
	var pts: Dictionary = game._story.points
	var pend: Vector3 = pts.get("pendulum", Vector3(INF, 0, INF))
	var bob := pend + Vector3(0, 1.2, 0)
	var spec := {"beds": [pts.get("beds", []), 7.0], "neighbor_bed": [[pts.get("neighbor_bed", Vector3.INF)], 3.0],
		"stool": [[pts.get("watch", Vector3.INF)], 2.8], "rules": [[pts.get("rules", Vector3.INF)], 2.8],
		"desk": [[pts.get("desk", Vector3.INF)], 4.0], "north_gate": [[pts.get("gate", Vector3.INF)], 6.0],
		"pendulum": [[bob], 4.5], "pendulum_far": [[bob], 60.0], "lamp": [[pts.get("lamp", Vector3.INF)], 2.8],
		"refectory": [[pts.get("refectory", Vector3.INF)], 6.0]}
	var n := 0
	var hit := 0
	for fr in _view_log:
		if t - float(fr[0]) > GAZE_HOLD - 0.05:
			continue
		n += 1
		var eye: Vector3 = fr[1]
		var fwd: Vector3 = fr[2]
		var ok := false
		match target:
			"vault":
				ok = fwd.y > 0.40
			"vault_pivot":
				ok = fwd.y > 0.70
			"high_window":
				ok = fwd.y > 0.18
			_:
				if target == "lamp" and fwd.y < -0.53:
					ok = true
				var sp = spec.get(target, null)
				if sp != null:
					for q in sp[0]:
						if q is Vector3 and is_finite(q.x):
							var to: Vector3 = q - eye
							var d := to.length()
							if d > 0.05 and d <= float(sp[1]) + 0.3 and fwd.dot(to / d) >= GAZE_DOT:
								ok = true
		if ok:
			hit += 1
	return float(hit) / float(maxi(n, 1))

func _audit_post(row: Dictionary) -> void:
	var trig := str(row.trigger)
	var kind := trig.get_slice(" ", 0)
	var target := trig.get_slice(" ", 1) if trig.contains(" ") else ""
	_post_count[row.id] = int(_post_count.get(row.id, 0)) + 1
	var cue = game._story.engine.book.cue(str(row.id))
	if _post_count[row.id] > 1 and not (cue != null and cue.repeat):
		_rule(false, "once", row, "第 %d 次播放" % _post_count[row.id])
	if kind in ["gaze", "enter", "tick"]:
		var quiet := t - _last_busy_t
		_rule(quiet >= QUIET_MIN, "quiet", row, "字幕栏安静 %.2f s" % quiet)
	match kind:
		"gaze":
			var share := _gaze_share(target)
			_rule(share >= 0.85, "gaze_hold", row, "最近 %.1f s 视线落在 %s 上 %.0f%%" % [GAZE_HOLD, target, share * 100.0])
		"interact", "choice":
			_rule(t - _last_tap_t <= KEY_WINDOW, "key", row, "距上次按键 %.2f s" % (t - _last_tap_t))
		"event":
			if target.begins_with("door"):
				_rule(t - _last_tap_t <= KEY_WINDOW, "key", row, "距上次按键 %.2f s" % (t - _last_tap_t))
		"enter":
			var pts: Dictionary = game._story.points
			var f := feet()
			if target == "left_wing":
				var dx := f.x - float(pts.get("cot", Vector3.ZERO).x)
				_rule(dx > 3.5, "zone", row, "离床 x %+.2f m" % dx)
			elif target == "nave":
				var pend: Vector3 = pts.get("pendulum", Vector3.ZERO)
				var d := Vector2(f.x - pend.x, f.z - pend.z).length()
				_rule(d < 5.1, "zone", row, "离摆 %.2f m" % d)

## End of run: lines posted but never shown, and actions that did not cut in at once.
func finish_audit() -> void:
	for row in posts:
		var kind := str(row.trigger).get_slice(" ", 0)
		if not row.shown:
			# An action right after it clears lines still waiting (by design): count apart.
			var cut_by := ""
			for later in posts:
				if float(later.t) > float(row.t) and float(later.t) - float(row.t) < 8.0 and str(later.trigger).get_slice(" ", 0) in ["interact", "choice", "event"]:
					cut_by = str(later.id)
					break
			if cut_by != "":
				rule_log.append({"t": snappedf(float(row.t), 0.01), "ok": true, "rule": "dropped", "id": str(row.id), "trigger": str(row.trigger), "detail": "被下一次交互 %s 清掉" % cut_by})
			elif t - float(row.t) > 6.0:
				_rule(false, "shown", row, "引擎放出但没上屏")
		elif kind in ["interact", "choice"]:
			var lag := float(row.get("shown_t", row.t)) - float(row.t)
			_rule(lag <= CUT_IN, "cut_in", row, "放出后 %.2f s 上屏" % lag)

func _watch_cognition() -> void:
	if not game._story.active:
		return
	var eng = game._story.engine
	var vars: Dictionary = eng.state.vars
	for k in vars:
		if k in COGNITION_SKIP or str(k).begins_with("story.") or not eng.book.vars.has(k):
			continue
		var now = vars[k]
		var before = _vars_seen.get(k, eng.book.default_of(k))
		if now == before:
			continue
		_vars_seen[k] = now
		var cause := _last_cause if t - _last_cause_t < 0.25 else ("区域" if str(k).begins_with("player.left_wing") else "")
		var row := {"t": snappedf(t, 0.01), "clock": snappedf(eng.state.clock_minutes, 0.01), "key": str(k), "from": before, "to": now, "cause": cause}
		cognition.append(row)
		note("cognition", "%s：%s → %s%s" % [k, str(before), str(now), ("（%s）" % cause) if cause != "" else ""], {"key": str(k)})

## Script facts for reports: cue order, speaker and line of each cue, notes of each variable.
func script_facts() -> Dictionary:
	var book = game._story.engine.book
	var cues: Array = []
	for c in book.cues:
		cues.append({"id": c.id, "scene": c.scene, "on": " | ".join(c.on), "by": c.by, "repeat": c.repeat})
	var notes := {}
	for k in book.vars:
		notes[k] = str(book.vars[k].get("zh", ""))
	return {"cues": cues, "vars": notes}
