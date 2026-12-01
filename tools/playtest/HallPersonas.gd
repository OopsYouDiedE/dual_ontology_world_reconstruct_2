extends RefCounted
## Play styles for the Public Hall autoplay (tools/playtest/hall_autoplay.gd). Each persona is a
## parameter set for HumanPilot (how fast it reads, looks, decides, whether it sprints, waits
## out captions, uses the wheel) plus a routine — the order in which such a player would do
## things — with checks of what the one story script should answer at each step.
##
##   reader     细读型  reads every line to the end, looks at everything on purpose, talks to
##                     Hale through every topic, times the pendulum carefully, reads the manual
##   rusher     速通型  skips the opening and every line, sprints, E-spams the bedside, heads
##                     straight for the door (tests the kit reminder and action-cuts-caption)
##   explorer   探索型  Detroit-mode HUD, wanders and looks around first, door gap and desk before
##                     the copy, meets Hale empty-handed, has to go back for the watch
##   chaotic    莽撞型  flicks the view across targets (must not fire gaze lines), presses while
##                     lines play, tries the door without the lantern, misses the timing
##   idler      发呆型  stands about: the clock lines (03:45 call, 03:50 mist, 03:54, 04:00 bell)
##                     and the ignored-call greeting
##   wanderer   漫游型  no plan: each step is a weighted random pick (walk somewhere, look at or
##                     glance at something, use whatever the HUD offers, ask Hale, T / Tab / V,
##                     time the pendulum, try the door) — for coverage in batches; the seed
##                     decides both the habits and every pick.
##
## vary(profile, seed) jitters a profile's habits the way two players of the same style differ
## (reading speed, look speed, hesitation, overshoot, patience), seeded so a case replays exactly.

const PROFILES := {
	"reader": {"zh": "细读型", "read_cps": 6.5, "patient": true, "reflect_min": 0.5, "reflect_max": 1.3,
		"look_speed": 0.85, "overshoot": 0.05, "jitter": 0.003, "decide_min": 0.4, "decide_max": 1.0,
		"turn_first": true, "turn_rate": 3.2, "sprint": false},
	"rusher": {"zh": "速通型", "read_cps": 0.0, "patient": false, "look_speed": 1.9, "overshoot": 0.12,
		"jitter": 0.006, "decide_min": 0.05, "decide_max": 0.18, "turn_first": false, "turn_rate": 7.0, "sprint": true},
	"explorer": {"zh": "探索型", "read_cps": 9.0, "patient": false, "look_speed": 1.0, "overshoot": 0.08,
		"jitter": 0.005, "decide_min": 0.3, "decide_max": 0.8, "turn_first": false, "turn_rate": 3.8,
		"sprint": false, "wheel": true},
	"chaotic": {"zh": "莽撞型", "read_cps": 16.0, "patient": false, "look_speed": 2.3, "overshoot": 0.16,
		"jitter": 0.012, "decide_min": 0.02, "decide_max": 0.12, "turn_first": false, "turn_rate": 8.0, "sprint": true},
	"idler": {"zh": "发呆型", "read_cps": 5.5, "patient": true, "reflect_min": 0.8, "reflect_max": 2.0,
		"look_speed": 0.6, "overshoot": 0.04, "jitter": 0.0025, "decide_min": 0.6, "decide_max": 1.4,
		"turn_first": true, "turn_rate": 2.4, "sprint": false},
	"wanderer": {"zh": "漫游型", "read_cps": 8.0, "patient": false, "reflect_min": 0.3, "reflect_max": 1.0,
		"look_speed": 1.1, "overshoot": 0.08, "jitter": 0.005, "decide_min": 0.2, "decide_max": 0.8,
		"turn_first": false, "turn_rate": 4.0, "sprint": false},
}

const VARY_SCALE := {"read_cps": [0.7, 1.35], "look_speed": [0.75, 1.3], "overshoot": [0.5, 1.6], "jitter": [0.6, 1.6],
	"decide_min": [0.6, 1.6], "decide_max": [0.7, 1.5], "turn_rate": [0.75, 1.3], "reflect_min": [0.6, 1.5], "reflect_max": [0.7, 1.5]}

## A seeded variant of a persona: same play style, different hands and reading speed.
static func vary(profile: Dictionary, seed_value: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash("vary:%d" % seed_value)
	var out := profile.duplicate()
	for k in VARY_SCALE:
		if out.has(k):
			out[k] = snappedf(float(out[k]) * r.randf_range(VARY_SCALE[k][0], VARY_SCALE[k][1]), 0.001)
	if out.has("decide_min") and out.has("decide_max"):
		out.decide_max = maxf(out.decide_max, out.decide_min + 0.02)
	if out.get("read_cps", 0.0) > 0.0 and r.randf() < 0.15:
		out.patient = not bool(out.get("patient", false))
	if r.randf() < 0.12 and profile.zh != "速通型":
		out.sprint = not bool(out.get("sprint", false))
	if r.randf() < 0.2:
		out.wheel = not bool(out.get("wheel", false))
	return out

var pilot
var pts := {}

func _init(p) -> void:
	pilot = p
	pts = p.game._story.points

func pt(key: String) -> Vector3:
	return pts.get(key, Vector3.INF)

func bed(i: int) -> Vector3:
	var beds: Array = pts.get("beds", [])
	return beds[i] if i < beds.size() else pt("neighbor_bed")

func bob() -> Vector3:
	return pt("pendulum") + Vector3(0, 1.2, 0)

func door() -> Vector3:
	return pt("gate") + Vector3(0, 1.1, -0.25)

# Floor spots of the hall (west wing around the cot, the wing opening, nave, desk, door).
func spot(name: String) -> Vector3:
	var cot := pt("cot")
	var pend := pt("pendulum")
	match name:
		"cot_side": return cot + Vector3(0.75, 0, -0.85)
		"wing_aisle": return Vector3(cot.x + 1.95, 0, cot.z - 1.2)
		"wing_mouth": return Vector3(cot.x + 2.0, 0, 14.9)
		"wing_out": return Vector3(cot.x + 5.1, 0, 14.9)
		"gate_view": return Vector3(pt("gate").x - 1.0, 0, pt("gate").z + 2.3)
		"nave_edge": return Vector3(pend.x - 5.6, 0, pend.z - 1.6)
		"nave": return Vector3(pend.x - 3.0, 0, pend.z - 0.8)
		"by_pendulum": return Vector3(pend.x - 2.3, 0, pend.z - 0.6)
		"north_aisle": return Vector3(cot.x + 5.6, 0, 9.0)
	return Vector3.INF

func run(name: String) -> void:
	await call("_" + name)

# ── shared steps ──────────────────────────────────────────────────────────────

func wake_up() -> void:
	pilot.want("醒来：等开场镜头交还视角")
	await pilot.wait_until(func(): return not (is_instance_valid(pilot.game._opening) and pilot.game._opening.active), 30.0)
	pilot.expect(["wake_where"], 3.0, "醒来第一句")
	await pilot.wait(0.4)

func pendulum_timing(misses := 0) -> void:
	var gothic = pilot.rv.find_child("PublicHallGothic", true, false)
	pilot.want("掐摆：摆锤过最低点时按 E，共三拍")
	if not await pilot.use("FoucaultPendulum", "pin", "开始计时", {"reach": 2.7, "stand": 2.3}):
		return
	pilot.expect(["pendulum_start_timing"], 2.0, "掏表开始计时")
	await pilot.wait(0.4)
	await pilot.look_at(bob())
	for m in misses:
		pilot.want("掐摆：手快了，摆锤还没到底就按")
		# A near miss: about 0.2 s before the bottom (further off is a stray tap and is ignored).
		await pilot.wait_until(func():
			var s: float = gothic.pendulum_signed_seconds_from_bottom()
			return s < -0.17 and s > -0.26, 9.0)
		await pilot.tap(KEY_E, "按早了")
		pilot.expect(["timing_miss_plain", "timing_miss_wary", "timing_miss_solo", "timing_miss_again"], 2.0, "按偏 → 霍铎纠正，已掐的拍保留")
		await pilot.read()
	# Keep pressing at the bottom until three beats count (a miss keeps the beats already taken).
	var presses := 0
	while pilot.game._pendulum_measuring and presses < 9:
		presses += 1
		var beat: int = pilot.game._timing_taps.size()
		pilot.want("掐摆：第 %d 拍，盯着摆锤等它到底" % (beat + 1))
		# Human timing: anticipate the bottom, press within a reaction error of it.
		var err := clampf(pilot.rng.randfn(0.04, 0.09), -0.22, 0.25)
		var prev := 99.0
		var pressed := false
		var end: float = pilot.t + 10.0
		while pilot.t < end and not pressed:
			var v: float = gothic.pendulum_seconds_from_bottom()
			var approaching := v < prev
			if (err < 0.0 and approaching and v <= -err) or (err >= 0.0 and not approaching and prev < 0.5 and v >= err):
				pressed = true
			prev = v
			if not pressed:
				await pilot.get_tree().process_frame
		await pilot.tap(KEY_E, "第 %d 拍（偏差 %+.2f s）" % [beat + 1, err])
		await pilot.wait(0.6)
		if not pilot.game._pendulum_measuring:
			break
	pilot.expect(["timing_done", "timing_again"], 2.5, "三拍掐准 → 8.1 秒")

func talk_through(topics: Array) -> void:
	for id in topics:
		# While Hale still owes a reply his only order is "hear": wait for the menu to reopen.
		await pilot.wait_until(func(): return not ("hear" in pilot.hale_order_ids()), 8.0)
		if not ("say:" + id) in pilot.hale_order_ids():
			pilot.note("state", "霍铎此刻没有话题 %s" % id)
			continue
		pilot.want("问霍铎：" + id)
		if await pilot.order("say:" + id):
			pilot.expect([id], 1.5, "选项 " + id)
			await pilot.wait(0.3)
			await pilot.look_at(pilot.hale_head())
			await pilot.read(18.0)

## Wait for him to speak first (the greeting is passive: it waits for a quiet caption bar); if he
## does not, walk up and greet him, as a player would.
func meet_hale(patience := 10.0) -> void:
	pilot.want("等那人先开口")
	if await pilot.wait_until(func(): return bool(_var("hale.met")), patience):
		return
	pilot.want("他没开口，走上去打招呼")
	await pilot.order("greet")

func push_door(expect_ids: Array, label: String) -> void:
	# The door never opens before Hale has said why this door and that he comes along.
	if (expect_ids.has("door_open") or expect_ids.has("door_open_warned")) and not bool(_var("hale.urged")):
		pilot.want("推北翼门（霍铎先交代一起走）")
		if await pilot.use("NorthGateDraft", "north_door", "推门", {"reach": 2.3}):
			pilot.expect(["door_urge", "door_urge_wary"], 2.0, "推门前霍铎交代：其余门窗封死、只能走北门、一起走")
		await pilot.read()
		await pilot.wait_until(func(): return not pilot.game._door_held(), 14.0)
	pilot.want("推北翼门")
	if await pilot.use("NorthGateDraft", "north_door", "推门", {"reach": 2.3}):
		pilot.expect(expect_ids, 2.0, label)

func finish(sec := 4.0) -> void:
	pilot.want("收尾：门后的第一段出征")
	await pilot.wait(sec)

# ── 细读型 ────────────────────────────────────────────────────────────────────

func _reader() -> void:
	await wake_up()
	await pilot.read()
	pilot.want("躺够了，坐起来先看看四周")
	pilot.expect(["wake_memory"], 9.0, "醒来 4.5 s 后的记忆空白（tick）")
	await pilot.scan(1.6, 3)
	await pilot.read()
	await pilot.settle(2.8)
	pilot.want("看那排空床（凝视）")
	pilot.expect(["beds_alone"], 4.0, "凝视空床", true)
	await pilot.gaze(bed(1), 1.6)
	await pilot.read()
	await pilot.settle(2.8)
	pilot.want("低头看床头凳（凝视）")
	pilot.expect(["stool_not_kidnapped"], 4.0, "凝视床头凳")
	await pilot.gaze(pt("watch"), 1.6)
	await pilot.read()
	await pilot.settle(2.8)
	pilot.want("凳上那本抄本（凝视）")
	pilot.expect(["rules_glance"], 4.0, "凝视抄本")
	await pilot.gaze(pt("rules") + Vector3(0, 0.0, 0.06), 1.6)
	await pilot.read()
	pilot.want("翻开抄本")
	pilot.expect(["rules_open"], 6.0, "翻开抄本")  # taking it opens the manual: use() returns once it is folded
	if await pilot.use("WakeRules", "wake_rules", "细读"):
		await pilot.read()
	pilot.want("再按 Tab 把手册从头读一遍")
	await pilot.tap(KEY_TAB, "翻手册")
	await pilot.wait(5.0)
	await pilot.tap(KEY_TAB, "合上手册")
	await pilot.wait(0.6)
	pilot.want("拿怀表")
	if await pilot.use("WakeWatch", "wake_watch"):
		pilot.expect(["watch_take", "watch_take_blank"], 1.5, "拿起怀表")
		await pilot.read()
	pilot.want("按 T 看一眼表")
	await pilot.tap(KEY_T, "看表")
	pilot.expect(["watch_check", "watch_check_again"], 1.5, "T 看表（可重复）")
	await pilot.read()
	await pilot.settle(2.8)
	pilot.want("床尾的提灯（凝视，已读守则）")
	pilot.expect(["lamp_rule"], 4.0, "读过守则后凝视提灯", true)
	await pilot.gaze(pt("lamp"), 1.6)
	await pilot.read()
	pilot.want("拎起提灯")
	if await pilot.use("WakeLamp", "wake_lamp"):
		pilot.expect(["lamp_take_calm"], 1.5, "已确认不是被绑来 → 平静地拎灯")
		await pilot.read()
	pilot.want("摸一下隔壁的床铺")
	if await pilot.use("NeighborCot", "neighbor_bed"):
		pilot.expect(["neighbor_warm"], 1.5, "隔壁床还是温的")
		await pilot.read()
	await pilot.settle(2.8)
	pilot.want("抬头看拱顶（凝视）")
	pilot.expect(["vault_church", "window_dark"], 4.0, "抬头看拱顶")
	await pilot.look_angles(pilot._aim_base().x + 0.4, 0.62)
	await pilot.idle(1.6)
	await pilot.read()
	pilot.want("走出西廊")
	await pilot.walk_to(spot("wing_aisle"))
	await pilot.walk_to(spot("wing_mouth"))
	await pilot.walk_to(spot("wing_out"))
	await pilot.read()
	await pilot.settle(2.8)
	pilot.want("远远看中殿的摆锤（凝视）")
	pilot.expect(["pendulum_far"], 4.0, "远望摆锤", true)
	await pilot.gaze(bob(), 1.7)
	await pilot.read()
	pilot.want("走进中殿，去找那个人")
	# Ignored the 03:45 call (a slow reader often does): the greeting takes that branch instead.
	pilot.expect(["hale_greet_kit", "hale_greet_kit_late", "greet_after_ignored_call"], 20.0, "进中殿 → 带着东西被招呼")
	await pilot.walk_to(spot("nave_edge"), {"look": pilot.hale_head()})
	await pilot.walk_to(spot("nave"), {"look": pilot.hale_head()})
	await pilot.look_at(pilot.hale_head())
	await meet_hale()
	await pilot.read(16.0)
	await talk_through(["ask_who", "ask_what", "tell_woozy"])
	await pendulum_timing(0)
	await pilot.read(14.0)
	await pilot.settle(2.8)
	pilot.want("摆下抬头看悬点（凝视）")
	pilot.expect(["vault_pivot"], 12.0, "掐完摆后看悬点")
	await pilot.look_angles(pilot._aim_base().x, 1.05)
	# A clock line may start just as the head goes up: keep looking until the bar is quiet.
	await pilot.wait_until(func(): return not pilot.caption_busy(), 8.0)
	await pilot.idle(3.6)
	await pilot.read()
	pilot.want("去值班书案翻值班簿")
	if await pilot.use("WatchOfficerDesk", "watch_desk"):
		pilot.expect(["log_since", "log_since_hour"], 1.5, "知道重力之后翻值班簿")
		await pilot.read()
	pilot.want("去北翼门，看门缝")
	if await pilot.use("NorthGateDraft", "north_draft"):
		pilot.expect(["gate_only_exit"], 1.5, "门缝：唯一的出口")
		await pilot.read()
	await pilot.settle(1.0)
	await push_door(["door_open"], "三样都带齐 → 开门")
	await finish()

# ── 速通型 ────────────────────────────────────────────────────────────────────

func _rusher() -> void:
	pilot.want("开场：按 Esc 跳过")
	await pilot.wait(1.2)
	await pilot.tap(KEY_ESCAPE, "跳过开场")
	await wake_up()
	pilot.want("床头的东西一把抓：连按 E")
	if await pilot.use("WakeWatch", "wake_watch", "不看字幕"):
		pilot.expect(["watch_take", "watch_take_blank"], 1.0, "拿表")
	await pilot.wait(0.25)
	if await pilot.use("WakeLamp", "wake_lamp", "抢在上一句没播完时"):
		pilot.expect(["lamp_take_reason"], 1.0, "拿灯（立刻顶掉上一句）")
	pilot.want("冲出西廊直奔北门（贴着墙，不进中殿）")
	await pilot.walk_to(spot("wing_mouth"), {"sprint": true})
	await pilot.walk_to(spot("wing_out"), {"sprint": true})
	await pilot.walk_to(spot("north_aisle"), {"sprint": true})
	await push_door(["door_brief"], "没和霍铎聊过 → 他拦一次，交代名字 / 失忆 / 重力 / 白雾")
	pilot.want("他挡在门口说话：连按也推不开，等他说完")
	await pilot.wait(1.0)
	await pilot.tap(KEY_E, "连按")
	pilot.expect_none(["door_kit_reminder", "door_open_warned"], 0.6, "霍铎说话时连按推不开门")
	await pilot.wait_until(func(): return not pilot.game._door_held(), 14.0)
	await push_door(["door_kit_reminder"], "缺抄本 → 霍铎提醒一次")
	await pilot.wait_until(func(): return not pilot.game._door_held(), 14.0)
	pilot.want("不理提醒，再推一次")
	await push_door(["door_open_warned"], "提醒过后再推 → 开门")
	await finish()

# ── 探索型 ────────────────────────────────────────────────────────────────────

func _explorer() -> void:
	await wake_up()
	pilot.want("切换到底特律分散式交互（V）")
	await pilot.tap(KEY_V, "换交互样式")
	await pilot.read()
	pilot.want("环顾西廊")
	await pilot.scan(2.6, 5, 0.12)
	await pilot.settle(2.8)
	pilot.want("盯着床头凳看")
	pilot.expect(["stool_not_kidnapped"], 4.0, "凝视床头凳")
	await pilot.gaze(pt("watch"), 1.5)
	await pilot.read()
	pilot.want("拎起提灯（别的先不拿）")
	if await pilot.use("WakeLamp", "wake_lamp"):
		pilot.expect(["lamp_take_calm"], 1.5, "拎灯")
		await pilot.read()
	pilot.want("沿着床走一圈，边走边看")
	await pilot.walk_to(spot("wing_aisle"))
	await pilot.walk_to(Vector3(pt("cot").x + 1.9, 0, 16.7), {"look": bed(1)})
	await pilot.read()
	pilot.want("走出西廊（走廊口不停）")
	pilot.expect(["vault_church", "wake_woozy"], 8.0, "出西廊 / 走了一阵", true)
	await pilot.walk_to(spot("wing_mouth"))
	await pilot.walk_to(spot("wing_out"))
	await pilot.read()
	await pilot.settle(2.8)
	pilot.want("看高窗")
	pilot.expect(["window_dark"], 4.0, "凝视高窗（失忆后）", true)
	await pilot.look_angles(pilot._aim_base().x - 0.3, 0.32)
	await pilot.idle(1.6)
	await pilot.read()
	pilot.want("先去北门那边看看（绕开中殿）")
	await pilot.walk_to(spot("north_aisle"))
	await pilot.walk_to(spot("gate_view"))
	await pilot.settle(2.8)
	pilot.expect(["gate_first"], 5.0, "凝视北门（没读守则）")
	await pilot.gaze(pt("gate") + Vector3(0, 0.6, 0), 1.6)
	await pilot.read()
	pilot.want("书案上的值班簿：先瞥一眼")
	await pilot.walk_to(pilot.stand_point(pt("desk"), 2.4))
	await pilot.settle(2.8)
	pilot.expect(["desk_glance"], 4.0, "凝视书案", true)
	await pilot.gaze(pt("desk"), 1.6)
	await pilot.read()
	pilot.want("翻值班簿")
	if await pilot.use("WatchOfficerDesk", "watch_desk"):
		pilot.expect(["log_read"], 1.5, "还不知道重力时翻值班簿")
		await pilot.read()
	pilot.want("走去摆锤那里")
	pilot.expect(["hale_greet_empty", "hale_greet_empty_late"], 10.0, "空手进中殿 → 招手")
	await pilot.walk_to(spot("nave"), {"look": bob()})
	await pilot.read(14.0)
	await pilot.settle(2.8)
	pilot.want("看摆锤")
	pilot.expect(["pendulum_close"], 4.0, "近看摆锤", true)
	await pilot.gaze(bob(), 1.6)
	await pilot.read()
	await talk_through(["tell_mist", "ask_what"])
	pilot.want("想掐摆，可是表还在床头")
	if await pilot.use("FoucaultPendulum", "pin", "", {"reach": 2.7, "stand": 2.3}):
		pilot.expect(["pendulum_need_watch"], 1.5, "没表 → 要先拿表")
		await pilot.read()
	pilot.want("回西廊拿表和抄本")
	await pilot.walk_to(spot("wing_out"))
	await pilot.walk_to(spot("wing_mouth"))
	await pilot.walk_to(spot("cot_side"))
	await pilot.settle(2.8)
	pilot.expect(["neighbor_was_hale"], 4.0, "见过霍铎后看隔壁床", true)
	await pilot.gaze(pt("neighbor_bed"), 1.6)
	await pilot.read()
	if await pilot.use("WakeWatch", "wake_watch"):
		pilot.expect(["watch_take", "watch_take_blank"], 1.5)
		await pilot.read()
	pilot.expect(["rules_open"], 6.0)
	if await pilot.use("WakeRules", "wake_rules"):
		await pilot.read()
	pilot.want("回摆锤，这次带着表")
	await pilot.walk_to(spot("wing_mouth"))
	await pilot.walk_to(spot("wing_out"))
	await pendulum_timing(1)
	await pilot.read(12.0)
	await push_door(["door_open"], "齐了 → 开门")
	await finish()

# ── 莽撞型 ────────────────────────────────────────────────────────────────────

func _chaotic() -> void:
	await wake_up()
	pilot.want("视线乱扫：每样东西只扫一眼（不该触发凝视台词）")
	pilot.expect_none(["rules_glance", "stool_not_kidnapped", "lamp_far", "beds_alone"], 4.5, "扫视不凝视")
	for i in 3:
		await pilot.flick(pt("rules"), 0.22)
		await pilot.flick(pt("lamp"), 0.2)
		await pilot.flick(bed(0), 0.18)
		await pilot.flick(pt("watch"), 0.2)
	pilot.want("字幕还在播就按 E 翻抄本")
	pilot.expect(["rules_open"], 6.0, "交互立刻顶掉字幕")
	await pilot.use("WakeRules", "wake_rules", "打断字幕")
	await pilot.wait(0.3)
	if await pilot.use("WakeWatch", "wake_watch", "又打断"):
		pilot.expect(["watch_take", "watch_take_blank"], 1.0)
	pilot.want("没人在旁边也按 Q")
	await pilot.tap(KEY_Q, "叫队友")
	await pilot.wait(0.4)
	await pilot.tap(KEY_T, "看表")
	pilot.expect(["watch_check", "watch_check_again"], 1.5)
	pilot.want("灯都不拿，直接冲北门")
	await pilot.walk_to(spot("wing_mouth"), {"sprint": true})
	await pilot.walk_to(spot("wing_out"), {"sprint": true})
	await pilot.walk_to(spot("north_aisle"), {"sprint": true})
	await push_door(["door_no_lamp"], "没提灯 → 霍铎拦门")
	await pilot.wait(0.8)
	await push_door(["door_no_lamp_again"], "再推还是拦（可重复）")
	await pilot.read()
	pilot.want("问一句就走开")
	if await pilot.order("say:ask_who"):
		pilot.expect(["ask_who"], 1.5)
	await pilot.wait(0.8)
	pilot.want("话没听完转身就跑去摆锤")
	await pilot.walk_to(spot("by_pendulum"), {"sprint": true})
	await talk_through(["ask_what"])
	await pendulum_timing(2)
	pilot.want("抬头乱看一通")
	await pilot.settle(2.8)
	pilot.expect(["vault_pivot"], 5.0, "凝视悬点", true)
	await pilot.look_angles(pilot._aim_base().x + 0.2, 1.1, true, 1.5)
	await pilot.idle(1.6)
	pilot.want("切换交互样式两次，跑回去拿灯")
	await pilot.tap(KEY_V)
	await pilot.walk_to(spot("wing_out"), {"sprint": true})
	await pilot.tap(KEY_V)
	await pilot.walk_to(spot("wing_mouth"), {"sprint": true})
	if await pilot.use("WakeLamp", "wake_lamp", "", {"sprint": true}):
		pilot.expect(["lamp_take_reason", "lamp_take_calm"], 1.5)
	await pilot.walk_to(spot("wing_mouth"), {"sprint": true})
	await pilot.walk_to(spot("wing_out"), {"sprint": true})
	await pilot.walk_to(spot("north_aisle"), {"sprint": true})
	await push_door(["door_open"], "齐了 → 开门")
	await finish()

# ── 发呆型 ────────────────────────────────────────────────────────────────────

func _idler() -> void:
	await wake_up()
	await pilot.read()
	pilot.want("坐在床边发呆")
	pilot.expect(["wake_memory"], 9.0, "醒来后的记忆空白（tick）")
	await pilot.idle(12.0)
	await pilot.read()
	pilot.want("慢慢看一圈")
	await pilot.scan(1.2, 3)
	await pilot.idle(6.0)
	pilot.want("拿表")
	if await pilot.use("WakeWatch", "wake_watch"):
		pilot.expect(["watch_take", "watch_take_blank"], 1.5)
		await pilot.read()
	pilot.want("一直待在西廊，等到 03:45")
	var eng = pilot.game._story.engine
	pilot.expect(["t0345_call"], 90.0, "03:45 没出西廊 → 被叫一声")
	while eng.state.clock_minutes < 3 * 60 + 45.2:
		await pilot.idle(pilot.jitter(5.0, 9.0))
		await pilot.tap(KEY_T, "看表")
		await pilot.read()
	await pilot.read()
	await pilot.idle(4.0)
	pilot.want("拎上灯，慢慢踱出去，但先不过去")
	if await pilot.use("WakeLamp", "wake_lamp"):
		await pilot.read()
	await pilot.walk_to(spot("wing_mouth"))
	await pilot.walk_to(spot("wing_out"))
	pilot.want("在中殿边上站着，等到 03:50 以后")
	while eng.state.clock_minutes < 3 * 60 + 50.5:
		await pilot.idle(4.0)
		await pilot.read()
	pilot.want("03:50 后才走进中殿")
	pilot.expect(["hale_greet_kit", "hale_greet_kit_late"], 10.0, "进中殿被招呼")
	pilot.expect(["greet_after_ignored_call", "t0350_notice"], 14.0, "无视过呼唤 / 03:50 雾", true)
	await pilot.walk_to(spot("nave"), {"look": pilot.hale_head()})
	await pilot.read(16.0)
	await pilot.read(12.0)
	await talk_through(["ask_what"])
	pilot.want("站着看摆锤，等钟楼")
	pilot.expect(["t0354_hale"], 200.0, "03:54 钟楼咔哒", true)
	pilot.expect(["t0400_bell"], 400.0, "04:00 钟响")
	while eng.state.clock_minutes < 4 * 60 + 1.6:
		await pilot.look_at(bob())
		await pilot.idle(pilot.jitter(4.0, 7.0))
		await pilot.read()
	await pilot.read()
	pilot.want("钟响后去翻值班簿")
	if await pilot.use("WatchOfficerDesk", "watch_desk"):
		pilot.expect(["log_since_hour"], 1.5, "04:00 以后翻值班簿")
		await pilot.read()
	await push_door(["door_kit_reminder", "door_urge", "door_urge_wary"], "没拿抄本 → 提醒一次 / 先被交代一起走")
	await pilot.read()
	for i in 2:
		if _left_hall():
			break
		await pilot.wait_until(func(): return not pilot.game._door_held(), 14.0)
		await pilot.read()
		await push_door(["door_open", "door_open_warned", "door_kit_reminder"], "交代完再推门")
		await pilot.read()
	await finish(2.0)

# ── 漫游型 ────────────────────────────────────────────────────────────────────

func _var(key: String):
	return pilot.game._story.var_of(key)

func _left_hall() -> bool:
	return pilot.game.phase != "camp"

func _wander_spot() -> Vector3:
	var names := ["cot_side", "wing_aisle", "wing_mouth", "wing_out", "gate_view", "nave_edge", "nave", "by_pendulum", "north_aisle"]
	if pilot.rng.randf() < 0.7:
		return spot(names[pilot.rng.randi() % names.size()])
	# Anywhere walkable: a random free cell of the pilot's grid.
	for i in 30:
		var c := Vector2i(pilot.rng.randi() % pilot._astar.region.size.x, pilot.rng.randi() % pilot._astar.region.size.y)
		if not pilot._astar.is_point_solid(c):
			return pilot._cell_world(c)
	return spot("nave")

func _look_targets() -> Array:
	return [bed(pilot.rng.randi() % 3), pt("neighbor_bed"), pt("watch"), pt("rules"), pt("lamp"), pt("desk"),
		pt("gate") + Vector3(0, 0.6, 0), bob(), pilot.hale_head()]

func _pick(weights: Dictionary) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var x: float = pilot.rng.randf() * total
	for k in weights:
		x -= float(weights[k])
		if x <= 0.0:
			return k
	return weights.keys()[0]

func _wanderer() -> void:
	if pilot.rng.randf() < 0.25:
		pilot.want("开场：按 Esc 跳过")
		await pilot.wait(pilot.jitter(0.5, 3.0))
		await pilot.tap(KEY_ESCAPE, "跳过开场")
	await wake_up()
	await pilot.read()
	var steps := 0
	while not _left_hall() and steps < 140:
		steps += 1
		var late: float = minf(1.0, pilot.t / 240.0)
		var what := _pick({"walk": 3.0, "gaze": 2.5, "glance": 1.0, "look_up": 0.6, "use": 3.0, "hale": 1.5,
			"keys": 0.8, "pendulum": 0.8 if bool(_var("watch.held")) and not bool(_var("pendulum.timed")) else 0.1,
			"door": 0.3 + 2.5 * late, "idle": 0.8})
		match what:
			"walk":
				var goal := _wander_spot()
				pilot.want("随便走走：去 (%.1f, %.1f)" % [goal.x, goal.z])
				var opts := {"sprint": pilot.rng.randf() < 0.25}
				if pilot.rng.randf() < 0.3:
					var ts := _look_targets()
					opts["look"] = ts[pilot.rng.randi() % ts.size()]
				await pilot.walk_to(goal, opts)
			"gaze":
				var ts := _look_targets()
				var target: Vector3 = ts[pilot.rng.randi() % ts.size()]
				if target.is_finite():
					pilot.want("盯着看一会儿")
					if pilot.rng.randf() < 0.6:
						await pilot.settle(pilot.jitter(0.5, 3.0))
					await pilot.gaze(target, pilot.jitter(0.6, 2.4))
			"glance":
				var ts := _look_targets()
				var target: Vector3 = ts[pilot.rng.randi() % ts.size()]
				if target.is_finite():
					pilot.want("扫一眼")
					await pilot.flick(target, pilot.jitter(0.15, 0.5))
			"look_up":
				pilot.want("抬头看")
				await pilot.look_angles(pilot._aim_base().x + pilot.jitter(-0.6, 0.6), pilot.jitter(0.3, 1.15))
				await pilot.idle(pilot.jitter(0.4, 2.0))
			"use":
				var options: Array = []
				for g in pilot.groups():
					if bool(g.get("teammate", false)):
						continue
					for h in g.hotspots:
						if not str(h.get("id", "")).begins_with("exit_") and str(h.get("id", "")) != "north_door":
							options.append([str(g.id), str(h.id)])
				if not options.is_empty():
					var o: Array = options[pilot.rng.randi() % options.size()]
					pilot.want("摆弄一下 %s/%s" % [o[0], o[1]])
					var opts := {"reach": 2.7, "stand": 2.3} if o[0] == "FoucaultPendulum" else {}
					await pilot.use(o[0], o[1], "", opts)
			"hale":
				var ids: Array = pilot.hale_order_ids()
				if not ids.is_empty():
					var id: String = ids[pilot.rng.randi() % ids.size()]
					pilot.want("找霍铎：" + id)
					if await pilot.order(id) and pilot.rng.randf() < 0.7:
						await pilot.look_at(pilot.hale_head())
			"keys":
				var k: Key = [KEY_T, KEY_T, KEY_TAB, KEY_V, KEY_Q][pilot.rng.randi() % 5]
				await pilot.tap(k, "随手")
				if k == KEY_TAB:
					await pilot.wait(pilot.jitter(1.0, 5.0))
					await pilot.tap(KEY_TAB, "合上手册")
			"pendulum":
				if bool(_var("watch.held")) and (bool(_var("hale.offered_test")) or bool(_var("pendulum.seen"))):
					await pendulum_timing(pilot.rng.randi() % 2)
				else:
					pilot.want("没拿表也去摸摸摆锤")
					await pilot.use("FoucaultPendulum", "pin", "", {"reach": 2.7, "stand": 2.3})
			"door":
				pilot.want("试试北门")
				await pilot.use("NorthGateDraft", "north_door", "推门", {"reach": 2.3})
			"idle":
				pilot.want("发一会儿呆")
				await pilot.idle(pilot.jitter(1.0, 6.0))
		if pilot.rng.randf() < 0.75:
			await pilot.read(10.0)
	if _left_hall():
		await finish(2.0)
	else:
		pilot.note("state", "漫游 %d 步仍没出门" % steps)
