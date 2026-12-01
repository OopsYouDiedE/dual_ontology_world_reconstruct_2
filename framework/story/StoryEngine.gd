extends RefCounted
class_name StoryEngine
## Runs the one story script (the story twin of RuleAstEngine). The host only reports what the
## player does and sees — triggers (gaze / interact / enter / choice / event) and the object
## variables it owns — and shows what comes back. The engine decides which cue plays:
##   - a trigger plays every silent cue that listens and holds, plus the best spoken one
##     (highest PRIORITY, then script order); once-cues never play twice;
##   - `ON after <cue>` chains run right after that cue, so replies follow questions;
##   - `tick` cues (and `ON time HH:MM`) are judged every frame against the scene clock, which
##     runs at the scene's CLOCK rate (P1: 10 real seconds per game minute in the Hall);
##   - gaze / tick lines never queue: while a caption is showing they wait, and if the player
##     looks away first they are simply never said.
## `rows()` lists every cue of the script with why it can or cannot play now: the story
## debugger (addons/story_director) and the tests read that same list.

signal posted(post: Dictionary)
signal hook(name: String, cue_id: String)
signal changed

const Compiler := preload("res://framework/story/StoryDslCompiler.gd")
const State := preload("res://framework/story/StoryState.gd")
const R18n := preload("res://framework/ui/R18n.gd")

const MAX_CHAIN := 8
## Status words of rows(): ready = can play on its trigger now; fired = once-cue already played;
## blocked = a WHEN term fails; scene = belongs to another scene.
const STATUS := ["ready", "fired", "blocked", "scene"]

var book: StoryBook
var state: StoryState
var clock_running := true
## The last posts, newest last (debug and tests).
var log: Array = []
var _cooldown_until: Dictionary = {}

static func from_source(source: String) -> StoryEngine:
	var e := StoryEngine.new()
	e.book = Compiler.compile(source)
	e.state = State.new(e.book)
	e.state.reset_vars()
	return e

# ── scene & clock ─────────────────────────────────────────────────────────────

## Load a scene: its clock restarts at the scene's CLOCK time. reset = also clear variables
## and played cues (a new run); otherwise the variables carry over between scenes.
func load_scene(scene_id: String, reset := true) -> void:
	if reset:
		state.reset_vars()
	state.scene = scene_id
	var info: Dictionary = book.scenes.get(scene_id, {})
	state.clock_minutes = float(info.get("start", 0.0))
	state.set_var("story.scene_s", 0.0)
	state.set_var("story.quiet_s", 99.0)
	log.clear()
	_cooldown_until.clear()
	changed.emit()

func seconds_per_minute() -> float:
	return float(book.scenes.get(state.scene, {}).get("spm", 10.0))

func set_clock(minutes: float) -> void:
	state.clock_minutes = minutes
	changed.emit()

func clock_text() -> String:
	return StoryTerm.minutes_to_hhmm(state.clock_minutes)

func set_var(key: String, value) -> void:
	if state.get_var(key) == value:
		return
	state.set_var(key, value)
	changed.emit()

func get_var(key: String):
	return state.get_var(key)

## Advance the clock and engine timers by dt and play due tick cues. busy = a caption is showing;
## quiet = how long the bar must have been clear (story.quiet_s) before a tick line may speak.
func tick(dt: float, busy := false, quiet := 0.0) -> Array:
	if clock_running:
		state.clock_minutes += dt / maxf(seconds_per_minute(), 0.01)
	state.set_var("story.scene_s", float(state.get_var("story.scene_s")) + dt)
	if not busy:
		state.set_var("story.quiet_s", float(state.get_var("story.quiet_s")) + dt)
	return fire("tick", "", busy or float(state.get_var("story.quiet_s")) < quiet)

# ── triggers ──────────────────────────────────────────────────────────────────

## Cues that would answer this trigger now, best first (spoken and silent).
func candidates(kind: String, target := "") -> Array:
	var out: Array = []
	for c in book.cues:
		if c.listens(kind, target) and _playable(c):
			out.append(c)
	out.sort_custom(_better)
	return out

## Passive triggers (what the player happens to see, where they walk, the clock) never queue a
## line: while the caption bar is busy their spoken cue is skipped and stays unplayed, so it can
## come back once things are quiet. Actions (interact / choice / event) always speak.
const PASSIVE_KINDS := ["gaze", "tick", "enter"]

static func passive_kind(kind: String) -> bool:
	return kind in PASSIVE_KINDS

func fire(kind: String, target := "", busy := false) -> Array:
	var out: Array = []
	var was := _passive
	var was_trigger := _trigger
	_passive = passive_kind(kind)
	_trigger = (kind + " " + target).strip_edges()
	var cands := candidates(kind, target)
	var ran_silent := false
	var stopped := false
	var spoken: StoryCue = null
	for c in cands:
		if c.silent():
			_play(c, out, 0)
			ran_silent = true
			if c.stop_chain:
				stopped = true
				break
		elif spoken == null and not (busy and _passive):
			spoken = c
			if c.stop_chain:
				break
	if not stopped and not (busy and _passive):
		if ran_silent:
			spoken = null
			for c in candidates(kind, target):
				if not c.silent():
					spoken = c
					break
		if spoken != null and _playable(spoken):
			_play(spoken, out, 0)
	_passive = was
	_trigger = was_trigger
	return out

## Menu of what the player can say to `who` right now (ON choice <who>).
func choices(who: String) -> Array:
	return candidates("choice", who).filter(func(c): return not c.silent())

func choose(cue_id: String) -> Array:
	var out: Array = []
	var c := book.cue(cue_id)
	if c != null and c.listens_kind("choice") and _playable(c):
		var was_trigger := _trigger
		_trigger = "choice " + cue_id
		_play(c, out, 0)
		_trigger = was_trigger
	return out

## Debug: play a cue regardless of its trigger (still honours nothing else: it is a cheat).
func force(cue_id: String) -> Array:
	var out: Array = []
	var c := book.cue(cue_id)
	if c != null:
		var was_trigger := _trigger
		_trigger = "force " + cue_id
		_play(c, out, 0)
		_trigger = was_trigger
	return out

func _playable(c: StoryCue) -> bool:
	if not (c.repeat or not state.fired.has(c.id)):
		return false
	if c.cooldown_s > 0.0 and float(state.get_var("story.scene_s")) < float(_cooldown_until.get(c.id, -1.0)):
		return false
	return c.holds(state)

## Zero-side-effect preview of what fire(kind, target, busy) would choose right now.
func plan_event(kind: String, target := "", busy := false) -> Dictionary:
	var cands := candidates(kind, target)
	var silent_ids: Array = []
	var spoken_cue: StoryCue = null
	var is_passive := passive_kind(kind)
	for c in cands:
		if c.silent():
			silent_ids.append(c.id)
			if c.stop_chain:
				break
		elif spoken_cue == null and not (busy and is_passive):
			spoken_cue = c
			if c.stop_chain:
				break
	return {"kind": kind, "target": target, "silent_ids": silent_ids,
		"spoken_id": spoken_cue.id if spoken_cue != null else "", "playable": not silent_ids.is_empty() or spoken_cue != null}

static func _better(a: StoryCue, b: StoryCue) -> bool:
	if a.priority != b.priority:
		return a.priority > b.priority
	return a.order < b.order

func _play(c: StoryCue, out: Array, depth: int) -> void:
	var first := not state.fired.has(c.id)
	state.fired[c.id] = true
	if c.cooldown_s > 0.0:
		_cooldown_until[c.id] = float(state.get_var("story.scene_s")) + c.cooldown_s
	var undo: Array = []
	for e in c.effects:
		var cur = state.get_var(e.key)
		match str(e.op):
			"=": state.set_var(e.key, e.value)
			"+=": state.set_var(e.key, float(cur) + float(e.value))
			"-=": state.set_var(e.key, float(cur) - float(e.value))
		undo.append({"key": e.key, "before": cur, "after": state.get_var(e.key)})
	if not c.silent():
		var p := post_of(c)
		p["undo"] = undo
		p["first"] = first
		out.append(p)
		log.append(p)
		state.set_var("story.quiet_s", 0.0)
		posted.emit(p)
	for h in c.calls:
		hook.emit(h, c.id)
	changed.emit()
	if depth >= MAX_CHAIN:
		return
	var parent_trigger := _trigger
	_trigger = "after " + c.id
	var spoken: StoryCue = null
	for f in candidates("after", c.id):
		if f.silent():
			_play(f, out, depth + 1)
		elif spoken == null:
			spoken = f
	if spoken != null and _playable(spoken):
		_play(spoken, out, depth + 1)
	_trigger = parent_trigger

var _passive := false
var _trigger := ""

## A spoken line was dropped before it ever reached the screen: what it taught never happened.
## Its effects are undone (each key only if nothing has changed it since) and, if this was its
## first play, it is unfired so its trigger can bring it back. Hooks it called stay called.
func revert(post: Dictionary) -> void:
	var undo: Array = post.get("undo", [])
	for i in range(undo.size() - 1, -1, -1):
		var u: Dictionary = undo[i]
		if state.get_var(u.key) == u.after:
			state.set_var(u.key, u.before)
	if bool(post.get("first", false)):
		state.fired.erase(post.get("id", ""))
	post["status"] = "dropped"
	var idx := log.rfind(post)
	if idx >= 0:
		log.remove_at(idx)
	changed.emit()

## {id, by, speaker, text, text_zh, text_en, calls, passive, trigger}; passive = it came from a
## passive trigger (or a chain after one), so a player action may cut it short; trigger = what
## set it off ("gaze rules", "interact lamp", "choice ask_who", "after ask_who", "tick", "force x").
func post_of(c: StoryCue) -> Dictionary:
	var zh := _fill(c.text_zh, true)
	var en := _fill(c.text_en, false)
	return {"id": c.id, "by": c.by, "speaker": speaker_name(c.by), "text": R18n.pick(zh, en), "text_zh": zh, "text_en": en,
		"calls": c.calls, "passive": _passive, "trigger": _trigger}

## What the caption calls a speaker now: its ALIAS until the alias variable turns true.
func speaker_name(by: String) -> String:
	if by == "player":
		return R18n.pick("我", "Me")
	var sp: Dictionary = book.speakers.get(by, {})
	if sp.is_empty():
		return ""
	var alias: Dictionary = sp.get("alias", {})
	if not alias.is_empty() and not bool(state.get_var(alias.until)):
		return R18n.pick(alias.zh, alias.en)
	return R18n.pick(sp.zh, sp.en)

func _fill(text: String, zh: bool) -> String:
	if not "{" in text:
		return text
	var m := state.clock_minutes
	return (text.replace("{clock_zh}", clock_words_zh(m)).replace("{clock_en}", clock_words_en(m))
		.replace("{hm_zh}", hm_words_zh(m)).replace("{hm_en}", clock_words_en(m).get_slice(" ", 0)))

## 218 → 凌晨三点三十八分
static func clock_words_zh(minutes: float) -> String:
	var t := int(floor(minutes))
	var h := (t / 60) % 24
	var m := t % 60
	var period := "凌晨" if h < 6 else ("上午" if h < 12 else ("下午" if h < 18 else "晚上"))
	var hh := h if h <= 12 else h - 12
	var s := period + _zh_hour(hh) + "点"
	if m == 0:
		return s + "整"
	return s + ("零" if m < 10 else "") + _zh_num(m) + "分"

## 218 → 三点三十八 · 240 → 四点
static func hm_words_zh(minutes: float) -> String:
	var t := int(floor(minutes))
	var h := (t / 60) % 24
	var hh := h if h <= 12 else h - 12
	var m := t % 60
	return _zh_hour(hh) + "点" + ("" if m == 0 else ("零" if m < 10 else "") + _zh_num(m))

static func _zh_hour(h: int) -> String:
	return "两" if h == 2 else _zh_num(h)

static func clock_words_en(minutes: float) -> String:
	var t := int(floor(minutes))
	var h := (t / 60) % 24
	var hh := 12 if h % 12 == 0 else h % 12
	return "%d:%02d %s" % [hh, t % 60, "a.m." if h < 12 else "p.m."]

static func _zh_num(n: int) -> String:
	const D := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
	if n < 10:
		return D[n]
	if n < 20:
		return "十" + (D[n % 10] if n % 10 != 0 else "")
	return D[n / 10] + "十" + (D[n % 10] if n % 10 != 0 else "")

# ── debug list ────────────────────────────────────────────────────────────────

## Every cue of the script with its status under the current state.
## [{id, scene, on, by, choice, text, status, blockers, effects, calls, priority, repeat, note, source}]
func unfire(cue_id: String) -> void:
	state.fired.erase(cue_id)
	_cooldown_until.erase(cue_id)
	changed.emit()

func cooldown_remaining(cue_id: String) -> float:
	var until := float(_cooldown_until.get(cue_id, -1.0))
	if until < 0.0:
		return 0.0
	return maxf(0.0, until - float(state.get_var("story.scene_s")))

func rows() -> Array:
	var out: Array = []
	for c in book.cues:
		var status := "ready"
		var why := PackedStringArray()
		var cd_left := cooldown_remaining(c.id)
		if c.scene != "" and c.scene != state.scene:
			status = "scene"
			why.append("scene.%s" % c.scene)
		elif not c.repeat and state.fired.has(c.id):
			status = "fired"
		else:
			why = c.blockers(state)
			if cd_left > 0.0:
				why.append("cooldown (%.1fs)" % cd_left)
			if not why.is_empty():
				status = "blocked"
		out.append({"id": c.id, "scene": c.scene, "on": " | ".join(c.on), "by": c.by,
			"choice": R18n.pick(c.choice_zh, c.choice_en), "text": R18n.pick(_fill(c.text_zh, true), _fill(c.text_en, false)),
			"text_zh": c.text_zh, "text_en": c.text_en, "status": status, "blockers": why,
			"effects": c.effects, "calls": c.calls, "priority": c.priority, "repeat": c.repeat,
			"cooldown_s": c.cooldown_s, "cooldown_left": cd_left, "stop_chain": c.stop_chain,
			"specificity": c.specificity(), "note": c.note, "source": c.source, "silent": c.silent()})
	return out

## Only the cues that can play now (optionally only those answering one trigger kind).
func ready_rows(kind := "") -> Array:
	if kind == "":
		return rows().filter(func(r): return r.status == "ready")
	return rows().filter(func(r):
		if r.status != "ready":
			return false
		var c := book.cue(str(r.id))
		return c != null and c.listens_kind(kind)
	)

# ── live link with the editor's story debugger (EngineDebugger, game side) ────

const CAPTURE := "story"

func attach_debugger() -> void:
	if not EngineDebugger.is_active() or EngineDebugger.has_capture(CAPTURE):
		return
	EngineDebugger.register_message_capture(CAPTURE, _on_debug_message)
	changed.connect(_send_state)
	_send_state()

func detach_debugger() -> void:
	if EngineDebugger.is_active() and EngineDebugger.has_capture(CAPTURE):
		EngineDebugger.unregister_message_capture(CAPTURE)
	if changed.is_connected(_send_state):
		changed.disconnect(_send_state)

var _last_sent := -1.0

func _send_state() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_sent < 0.2:
		return
	_last_sent = now
	EngineDebugger.send_message("story:state", [state.to_dict(), log.slice(-6).map(func(p): return p.id)])

## Messages from the editor: set [key, value] · fire [cue_id] · clock [minutes] · pull [].
func _on_debug_message(message: String, data: Array) -> bool:
	var m := message.trim_prefix(CAPTURE + ":")
	match m:
		"set":
			set_var(str(data[0]), data[1])
		"fire":
			force(str(data[0]))
		"sim":
			var kind := str(data[0])
			var target := str(data[1]) if data.size() > 1 else ""
			var cid := str(data[2]) if data.size() > 2 else ""
			if kind == "choice" and cid != "":
				choose(cid)
			else:
				fire(kind, target, false)
		"unfire":
			unfire(str(data[0]))
		"clock":
			set_clock(float(data[0]))
		"pull":
			_last_sent = -1.0
			_send_state()
		_:
			return false
	return true
