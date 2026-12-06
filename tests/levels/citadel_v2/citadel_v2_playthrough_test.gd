extends SceneTree
## 实机通关门槛：真实 RoguePlayer 输入，走过真实的门、台阶、栈桥和封闭换位舱穿越流送世界，不读取宏观图。
## 除换位舱外玩家不得被移动：每帧位移上限与瞬移次数 0 为硬断言。
## godot --headless --path . -s res://tests/levels/citadel_v2/citadel_v2_playthrough_test.gd
## 参数：-- --personas=direct_sprint,tour_sprint,fold_sprint --seed=1

const RUNNER := "res://tools/playtest/citadel_v2_run.gd"
## 各玩家类型的通关时间上限（秒，实测均值约 1.5 倍；超出视为体验退化）。
const MAX_TIME_S := {
	"direct_sprint": 70.0, "direct_walk": 110.0,
	"tour_sprint": 120.0, "tour_walk": 160.0, "tour_cautious": 190.0,
	"fold_sprint": 160.0, "fold_walk": 210.0,
}
## 各玩家类型应经过的分区数（含起点）与换位舱次数下限。
const MIN_ZONES := {"direct_sprint": 2, "direct_walk": 2, "tour_sprint": 6, "tour_walk": 6, "tour_cautious": 6, "fold_sprint": 6, "fold_walk": 6}
const MIN_SWAPS := {"fold_sprint": 2, "fold_walk": 2}

var _failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		_failed += 1

func _run() -> void:
	var personas: PackedStringArray = PackedStringArray(["direct_sprint", "tour_sprint", "fold_sprint"])
	var seed_v := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--personas="):
			personas = a.substr(11).split(",")
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
	for persona in personas:
		var out: Array = []
		var code := OS.execute(OS.get_executable_path(), [
			"--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60",
			"-s", RUNNER, "--", "--persona=" + persona, "--seed=" + str(seed_v),
		], out, true)
		var res := {}
		for line: String in str(out[0]).split("\n"):
			if line.begins_with("RESULT "):
				res = JSON.parse_string(line.substr(7))
		_check(code == 0 and not res.is_empty(), "%s: runner finished and printed RESULT" % persona)
		if res.is_empty():
			continue
		_check(res["result"] == "CLEAR", "%s: CLEAR (got %s, legs %d/%d, zones %s)" % [persona, res["result"], res["legs_done"], res["legs_total"], str(res["zones"])])
		_check(float(res["time_s"]) <= float(MAX_TIME_S[persona]), "%s: clear time %.1fs <= %.0fs" % [persona, float(res["time_s"]), float(MAX_TIME_S[persona])])
		_check(int(res["stuck"]) <= 60, "%s: stuck count %d <= 60" % [persona, int(res["stuck"])])
		_check(int(res["teleports"]) == 0, "%s: zero teleports (max per-frame step %.3f m)" % [persona, float(res["max_step_m"])])
		_check(float(res["max_step_m"]) < 0.35, "%s: per-frame displacement %.3f m < 0.35 m" % [persona, float(res["max_step_m"])])
		_check(int(res["swaps"]) >= int(MIN_SWAPS.get(persona, 0)) and int(res["swaps"]) == int(MIN_SWAPS.get(persona, 0)), "%s: swap booths used exactly %d times (got %d)" % [persona, int(MIN_SWAPS.get(persona, 0)), int(res["swaps"])])
		_check((res["zones"] as Array).size() >= int(MIN_ZONES[persona]), "%s: passed through %d zones >= %d" % [persona, (res["zones"] as Array).size(), int(MIN_ZONES[persona])])
	print("CITADEL_V2_PLAYTHROUGH failed=%d" % _failed)
	quit(0 if _failed == 0 else 1)
