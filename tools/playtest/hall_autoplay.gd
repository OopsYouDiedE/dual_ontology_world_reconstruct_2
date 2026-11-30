extends SceneTree
## Public Hall autoplay: one persona plays the 03:38 opening through real input while Godot's
## movie writer records it (tools only). Use record_hall.py to record and encode every persona
## to MP4; run this directly to watch one live or to record by hand:
##   Godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie .runtime/playtest/reader.avi \
##     -s res://tools/playtest/hall_autoplay.gd -- --persona=reader --seed=3 --out=.runtime/playtest
## User args: --persona=<reader|rusher|explorer|chaotic|idler>  --seed=N  --out=<dir>
##            --no-overlay (clean picture)  --max-seconds=N (hard stop, default 420)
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
var pilot
var game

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
	if not Personas.PROFILES.has(persona):
		push_error("unknown persona %s (have %s)" % [persona, str(Personas.PROFILES.keys())])
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	game = RunScene.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	pilot = Pilot.new()
	pilot.name = "HumanPilot"
	root.add_child(pilot)
	var prof: Dictionary = Personas.PROFILES[persona]
	pilot.setup(game, prof, seed_value)
	pilot.note("state", "人格 %s（%s），种子 %d" % [prof.zh, persona, seed_value])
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
	_write_report()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	quit(0)

func _write_report() -> void:
	var dir := ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir
	DirAccess.make_dir_recursive_absolute(dir)
	var eng = game._story.engine
	var unplayed: Array = []
	for r in eng.rows():
		if r.status in ["ready", "blocked"]:
			unplayed.append({"id": r.id, "on": r.on, "status": r.status, "blockers": r.blockers})
	var checks: Array = pilot.expectations.map(func(x): return {"ids": x.ids, "label": x.label, "ok": x.ok, "soft": x.soft,
		"negative": x.negative, "hit": x.hit, "at": snappedf(float(x.get("at", -1.0)), 0.01), "made": snappedf(x.made, 0.01)})
	var data := {"persona": persona, "persona_zh": Personas.PROFILES[persona].zh, "seed": seed_value, "seconds": snappedf(pilot.t, 0.01),
		"scene": eng.state.scene, "end_phase": game.phase, "fired": eng.state.fired.keys(), "entries": pilot.entries,
		"checks": checks, "unplayed": unplayed, "vars": eng.state.to_dict().get("vars", {})}
	var f := FileAccess.open(dir.path_join(persona + ".timeline.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	var md := PackedStringArray()
	md.append("# 公共大厅自动试玩 · %s（%s）· 种子 %d" % [data.persona_zh, persona, seed_value])
	md.append("")
	var ok := checks.filter(func(c): return c.ok).size()
	var soft := checks.filter(func(c): return not c.ok and c.soft).size()
	var bad := checks.filter(func(c): return not c.ok and not c.soft).size()
	md.append("时长 %.1f s · 结束时阶段 `%s` · 检查 ✓%d △%d ✗%d · 播过 %d 句" % [pilot.t, game.phase, ok, soft, bad, data.fired.size()])
	md.append("")
	md.append("| 录像时间 | 游戏内 | 类别 | 内容 |")
	md.append("|---|---|---|---|")
	var kinds := {"intent": "意图", "input": "输入", "post": "剧情触发", "shown": "上屏字幕", "check": "检查", "expect": "期望", "state": "状态", "hook": "钩子", "silent": "静默台词"}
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
	print("PLAYTEST_DONE persona=%s seconds=%.1f checks ok=%d soft=%d bad=%d phase=%s" % [persona, pilot.t, ok, soft, bad, game.phase])

static func _mmss(sec: float) -> String:
	return "%02d:%04.1f" % [int(sec) / 60, fmod(sec, 60.0)]
