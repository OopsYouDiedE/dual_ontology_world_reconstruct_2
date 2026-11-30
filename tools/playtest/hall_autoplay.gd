extends SceneTree
## Public Hall autoplay: one persona plays the 03:38 opening through real input while Godot's
## movie writer records it (tools only). Use record_hall.py to record and encode every persona
## to MP4; run this directly to watch one live or to record by hand:
##   Godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie .runtime/playtest/reader.avi \
##     -s res://tools/playtest/hall_autoplay.gd -- --persona=reader --seed=3 --out=.runtime/playtest
## User args: --persona=<reader|rusher|explorer|chaotic|idler|wanderer>  --seed=N  --out=<dir>
##            --no-overlay (clean picture)  --max-seconds=N (hard stop, default 420)
##            --vary (seeded variant of the persona's habits)  --no-md (JSON only)
##            --play-intro (read by the game: keep the 03:38 wake-up even when --headless)
##            --human --player=<name>  a real player plays; the pilot only observes (no overlay,
##            default cap 1800 s). Stops 4 s after the north door opens, when the window is
##            closed, or at the cap; writes human.timeline.json every 10 s in between.
## Headless batches (hall_batch.py) run this with --headless --fixed-fps 60: physics and story
## run unthrottled, nothing is drawn.
## Writes <out>/<persona>.timeline.json and <persona>.timeline.md: every intent, input, story
## post (with the trigger that set it off and whether it reached the screen), each check, and
## the cues of the scene left unplayed with what blocked them.

const RunScene := preload("res://app/Run.tscn")
const Pilot := preload("res://tools/playtest/HumanPilot.gd")
const Overlay := preload("res://tools/playtest/PlaytestOverlay.gd")
const Personas := preload("res://tools/playtest/HallPersonas.gd")

var persona := "reader"
var seed_value := 3
var out_dir := "res://.runtime/playtest"
var overlay := true
var max_seconds := 420.0
var vary := false
var write_md := true
var pilot
var game
var params := {}
var human := false
var player_name := "player"
var _closing := false
var _autosave_next := 10.0

## Wall-clock guard: a script error inside the routine would otherwise leave the run waiting forever.
var _wall_deadline := 0

func _process(_dt: float) -> bool:
	if _wall_deadline > 0 and Time.get_ticks_msec() > _wall_deadline:
		push_error("PLAYTEST_TIMEOUT wall clock")
		print("PLAYTEST_DONE persona=%s timeout" % persona)
		quit(3)
	return false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--persona="):
			persona = a.get_slice("=", 1)
		elif a.begins_with("--seed="):
			seed_value = int(a.get_slice("=", 1))
		elif a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a == "--no-overlay":
			overlay = false
		elif a.begins_with("--max-seconds="):
			max_seconds = float(a.get_slice("=", 1))
		elif a == "--vary":
			vary = true
		elif a == "--no-md":
			write_md = false
		elif a == "--human":
			human = true
		elif a.begins_with("--player="):
			player_name = a.get_slice("=", 1)
	if human:
		persona = "human"
		overlay = false
		if not ("--max-seconds" in " ".join(OS.get_cmdline_user_args())):
			max_seconds = 1800.0
		auto_accept_quit = false
		root.close_requested.connect(func() -> void: _closing = true)
	elif DisplayServer.get_name() != "headless":
		_hands_off_window()
	_wall_deadline = Time.get_ticks_msec() + int((max_seconds * 3.0 + 120.0) * 1000.0)
	if not human and not Personas.PROFILES.has(persona):
		push_error("unknown persona %s (have %s)" % [persona, str(Personas.PROFILES.keys())])
		quit(2)
		return
	run.call_deferred()

## An automated recording plays in a window that never takes the person's mouse or keyboard:
## no focus, and clicks fall through to whatever is behind it (Movie Maker still renders it).
func _hands_off_window() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))

func run() -> void:
	game = RunScene.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	pilot = Pilot.new()
	pilot.name = "HumanPilot"
	root.add_child(pilot)
	var prof: Dictionary = {"zh": "真人", "player": player_name} if human else Personas.PROFILES[persona]
	if vary and not human:
		prof = Personas.vary(prof, seed_value)
	pilot.observer = human
	pilot.setup(game, prof, seed_value)
	if human:
		pilot.note("state", "真人试玩：%s" % player_name)
	else:
		pilot.note("state", "人格 %s（%s），种子 %d%s" % [prof.zh, persona, seed_value, "（变种）" if vary else ""])
	params = prof
	if human:
		await _observe_human()
		return
	if overlay:
		var ov := Overlay.new()
		root.add_child(ov)
		ov.setup(pilot, str(prof.zh), seed_value)
	var hooked := false
	var routine := Personas.new(pilot)
	var done := [false]
	var play := func() -> void:
		await routine.run(persona)
		done[0] = true
	play.call()
	while not done[0] and pilot.t < max_seconds:
		if not hooked and is_instance_valid(game.dialogue_presenter):
			game.dialogue_presenter.line_posted.connect(pilot.on_caption_shown)
			hooked = true
		await process_frame
	if not done[0]:
		pilot.note("state", "到达录制上限 %.0f s，停止" % max_seconds)
	pilot.stop_feet()
	# Let any check still waiting time out on camera.
	var end: float = pilot.t + 1.0
	while pilot.t < end:
		await process_frame
	pilot.finish_audit()
	_write_report(done[0])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	quit(0)

## Real player: record until the north door opens (+4 s), the window closes, or the cap.
func _observe_human() -> void:
	var hooked := false
	var out_at := -1.0
	while not _closing and pilot.t < max_seconds:
		if not hooked and is_instance_valid(game.dialogue_presenter):
			game.dialogue_presenter.line_posted.connect(pilot.on_caption_shown)
			hooked = true
		if out_at < 0.0 and game.phase == "first_expedition":
			out_at = pilot.t
			pilot.note("state", "推开北门，离开大厅")
		if out_at >= 0.0 and pilot.t > out_at + 4.0:
			break
		if pilot.t >= _autosave_next:
			_autosave_next = pilot.t + 10.0
			_write_report(false, true)
		await process_frame
	if _closing:
		pilot.note("state", "玩家关闭窗口")
	elif out_at < 0.0:
		pilot.note("state", "到达记录上限 %.0f s，停止" % max_seconds)
	pilot.finish_audit()
	_write_report(out_at >= 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	quit(0)

func _write_report(finished: bool, quiet := false) -> void:
	var dir := ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir
	DirAccess.make_dir_recursive_absolute(dir)
	var eng = game._story.engine
	var unplayed: Array = []
	for r in eng.rows():
		if r.status in ["ready", "blocked"]:
			unplayed.append({"id": r.id, "on": r.on, "status": r.status, "blockers": r.blockers})
	var checks: Array = pilot.expectations.map(func(x): return {"ids": x.ids, "label": x.label, "ok": x.ok, "soft": x.soft,
		"negative": x.negative, "hit": x.hit, "at": snappedf(float(x.get("at", -1.0)), 0.01), "made": snappedf(x.made, 0.01)})
	var data := {"persona": persona, "persona_zh": str(params.get("zh", persona)), "seed": player_name if human else seed_value, "player": player_name if human else "", "seconds": snappedf(pilot.t, 0.01),
		"scene": eng.state.scene, "end_phase": game.phase, "fired": eng.state.fired.keys(), "entries": pilot.entries,
		"checks": checks, "unplayed": unplayed, "vars": eng.state.to_dict().get("vars", {}),
		"finished": finished, "vary": vary, "params": params, "posts": pilot.posts, "rules": pilot.rule_log,
		"track": pilot.track, "nav": pilot.nav_dump(), "points": _points(), "cognition": pilot.cognition, "script": pilot.script_facts()}
	var f := FileAccess.open(dir.path_join(persona + ".timeline.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  " if write_md else ""))
	f.close()
	var ok := checks.filter(func(c): return c.ok).size()
	var soft := checks.filter(func(c): return not c.ok and c.soft).size()
	var bad := checks.filter(func(c): return not c.ok and not c.soft).size()
	var broken: int = pilot.rule_log.filter(func(r): return not r.ok).size()
	if quiet:
		return
	if write_md:
		_write_md(dir, data, unplayed, ok, soft, bad)
	print("PLAYTEST_DONE persona=%s seconds=%.1f checks ok=%d soft=%d bad=%d rules_bad=%d phase=%s" % [persona, pilot.t, ok, soft, bad, broken, game.phase])

func _points() -> Dictionary:
	var out := {}
	var pts: Dictionary = game._story.points
	for k in pts:
		var v = pts[k]
		if v is Vector3:
			out[k] = [snappedf(v.x, 0.01), snappedf(v.z, 0.01)]
		elif v is Array:
			out[k] = v.map(func(q): return [snappedf(q.x, 0.01), snappedf(q.z, 0.01)])
	return out

func _write_md(dir: String, data: Dictionary, unplayed: Array, ok: int, soft: int, bad: int) -> void:
	var f: FileAccess
	var md := PackedStringArray()
	md.append(("# 公共大厅真人试玩 · %s" % player_name) if human else ("# 公共大厅自动试玩 · %s（%s）· 种子 %d" % [data.persona_zh, persona, seed_value]))
	md.append("")
	md.append("时长 %.1f s · 结束时阶段 `%s` · 检查 ✓%d △%d ✗%d · 播过 %d 句" % [pilot.t, game.phase, ok, soft, bad, data.fired.size()])
	md.append("")
	md.append("| 录像时间 | 游戏内 | 类别 | 内容 |")
	md.append("|---|---|---|---|")
	var kinds := {"cognition": "认知变化", "rule": "规则核对", "intent": "意图", "input": "输入", "post": "剧情触发", "shown": "上屏字幕", "check": "检查", "expect": "期望", "state": "状态", "hook": "钩子", "silent": "静默台词"}
	for e in pilot.entries:
		md.append("| %s | %s | %s | %s |" % [_mmss(float(e.t)), e.clock, kinds.get(e.kind, e.kind), str(e.text).replace("|", "\\|")])
	md.append("")
	md.append("## 本场景未播的台词（结束时）")
	md.append("")
	md.append("| id | 触发 | 状态 | 挡下的条件 |")
	md.append("|---|---|---|---|")
	for u in unplayed:
		md.append("| %s | %s | %s | %s |" % [u.id, str(u.on).replace("|", "\\|"), "可触发" if u.status == "ready" else "挡下", " · ".join(u.blockers).replace("|", "\\|")])
	f = FileAccess.open(dir.path_join(persona + ".timeline.md"), FileAccess.WRITE)
	f.store_string("\n".join(md) + "\n")
	f.close()

static func _mmss(sec: float) -> String:
	return "%02d:%04.1f" % [int(sec) / 60, fmod(sec, 60.0)]
