extends RefCounted
class_name AcademyRuleBook
## The initial academy rules as Typed Rule DSL (docs/design/initial-rules-and-epistemic-firewall.md
## §2–§3): the protagonist's eight printed rules and Hale's six unwritten habits (H6 compiles to
## two rules: leave before the chime / brace during it). Player-facing text is English-first
## with the Chinese twin; Hale's rules are HIDDEN and never printed (players infer them from his
## behaviour). `engine()` compiles everything into a RuleAstEngine.

const Engine_ := preload("res://framework/rules/RuleAstEngine.gd")

const PLAYER_RULES := ["01", "02", "03", "04", "05", "06", "07", "08"]
## Hale knows his own habits and the rules everyone picks up; he lacks 04, 05, 07, 08 (§8).
const HALE_KNOWN := ["01", "02", "03", "06", "H1", "H2", "H3", "H4", "H5", "H6", "H6.brace"]

const RULES := [
	{"id": "01", "zh": "夜里地面飘起白雾属于正常现象，站立经过、无视即可，不要裸手触碰或俯身靠近；若白雾没过鞋面，立刻放下手中一切任务，前往高处。",
		"en": "At night a white mist may drift along the floor. This is normal: walk through it upright and ignore it. Do not touch it with bare hands or bend down toward it. If the mist rises above your shoes, drop whatever you are doing at once and get to higher ground.",
		"dsl": "RULE 01 FOR player, contracted\nWHEN fact.mist_above_shoes\nFORBID touch_mist, crouch\nDO go_high\nPROLOGUE faint_reset MAIN inhalation"},
	{"id": "02", "zh": "学院安装的仪器均为高精度仪器，在未遭受外力损坏状态下不可能工作异常。",
		"en": "Every instrument installed in the Academy is a precision instrument. Unless it has been physically damaged, it cannot malfunction.",
		"dsl": "RULE 02 FOR player, contracted\nWHEN always\nPROLOGUE none MAIN none"},
	{"id": "03", "zh": "学院不存在两段前后相连且完全一致的走廊；若发现眼前走廊（含门牌与陈设）与刚走过的一段完全相同，不要继续前进，立刻原路退回，直至回到最近一个明确编号的通道。",
		"en": "The Academy has no two consecutive corridors that are exactly alike. If the corridor ahead — door plates and furnishings included — is identical to the one you just walked, do not go on. Turn back the way you came until you reach the nearest numbered passage.",
		"dsl": "RULE 03 FOR player, contracted\nWHEN fact.corridor_repeated\nFORBID go_forward\nDO retreat_numbered\nPROLOGUE faint_reset MAIN topology_lost"},
	{"id": "04", "zh": "煤油提灯正常燃烧时火焰呈暖黄色且垂直向上；若在无风室内火焰突然倒向一侧或变为苍白色，不要调大灯芯，立刻盖灭提灯，保持站立，原地待眼睛适应黑暗后再缓慢撤离。",
		"en": "A kerosene lantern burning normally gives a warm yellow flame that stands straight up. If, in a room with no draught, the flame suddenly leans to one side or turns pale, do not turn up the wick. Put the lantern out at once, stay standing, wait where you are until your eyes adjust to the dark, then leave slowly.",
		"dsl": "RULE 04 FOR player, contracted\nWHEN fact.lantern_lit AND fact.room_no_draught AND any(fact.lantern_pale | fact.lantern_leaning)\nFORBID turn_up_wick, crouch\nDO douse_lantern, stand_adapt\nPROLOGUE faint_reset MAIN layer_stirred"},
	{"id": "05", "zh": "前持提灯行进时，斜前方墙面与地面不会凭空出现不属于任何人的清晰人影（背光行进时影数亦与在场人数一致）；若发现斜前方出现无主黑影，不要朝影源方向转头直视、不要急跑或久停，保持原有步速继续向前，直至走过下一处常明壁灯。",
		"en": "When walking with a lantern held ahead, no unowned human shadow should appear on the walls or floor obliquely before you (and under backlighting, shadows match the number of people present). If an unowned shadow appears, do not turn toward its source, do not run and do not linger. Keep your pace until you pass the next ever-burning wall lamp.",
		"dsl": "RULE 05 FOR player, contracted\nWHEN fact.walking_with_lantern AND fact.extra_shadow\nFORBID look_toward_shadow, run, linger\nDO keep_pace_to_lamp\nPROLOGUE faint_reset MAIN cognitive_overload"},
	{"id": "06", "zh": "入夜后廊窗与室内玻璃只会映出室内灯火与人影；若在玻璃上看见自己的倒影动作慢了半拍，或映出房间里并不存在的人，不要继续观察任何玻璃，压低视线，立刻退出当前房间。",
		"en": "After dark, corridor windows and indoor glass reflect only the lamps and people inside. If your reflection moves half a beat behind you, or the glass shows someone who is not in the room, stop looking at any glass, lower your gaze and leave the room at once.",
		"dsl": "RULE 06 FOR player, contracted\nWHEN any(fact.reflection_lag | fact.reflection_stranger)\nFORBID look_at_glass\nDO lower_gaze, leave_room\nPROLOGUE faint_reset MAIN cognitive_overload"},
	{"id": "07", "zh": "学院所有铜制门闩均装有防风弹簧，绝不会自行弹开或反锁；若转身时发现刚才亲手关紧的门已悄然敞开，不要再穿过那扇门，改道从其他通道绕行。",
		"en": "Every brass latch in the Academy has a draught spring; it never springs open or locks itself. If you turn around and find that a door you closed with your own hand is now standing open, do not go through it. Take another way round.",
		"dsl": "RULE 07 FOR player, contracted\nWHEN fact.door_reopened\nFORBID pass_reopened_door\nDO detour\nPROLOGUE faint_reset MAIN cognitive_overload"},
	{"id": "08", "zh": "院内各走廊的机械挂钟均与主钟楼同步运转；若连续经过两个挂钟停在同一刻度的房间，不要再核对自己的怀表，立刻停止探索，退回挂钟正常走动的区域（或前往值班室静候整点校准）。",
		"en": "Every corridor clock in the Academy runs in step with the main clock tower. If you pass through two rooms in a row whose clocks have stopped at the same time, do not check your pocket watch. Stop exploring at once and return to where the clocks are running — or wait in the duty room for the hourly correction.",
		"dsl": "RULE 08 FOR player, contracted\nWHEN fact.clocks_stopped_pair\nFORBID check_watch\nDO retreat_clock_zone\nPROLOGUE faint_reset MAIN memory_lock"},
	{"id": "H1", "dsl": "RULE H1 FOR contracted\nWHEN fact.pendulum_abnormal\nDO time_pendulum\nPROLOGUE none MAIN none\nHIDDEN"},
	{"id": "H2", "dsl": "RULE H2 FOR contracted\nWHEN fact.exterior_sound AND not fact.view_blocked\nFORBID look_out_window\nDO avert_gaze, close_shutter\nPROLOGUE faint_reset MAIN boundary_merge\nHIDDEN"},
	{"id": "H3", "dsl": "RULE H3 FOR contracted\nWHEN fact.in_anomaly_zone AND fact.analyzing\nFORBID analyze\nDO close_notes\nPROLOGUE faint_reset MAIN clue_corruption\nHIDDEN"},
	{"id": "H4", "dsl": "RULE H4 FOR contracted\nWHEN fact.in_anomaly_zone AND fact.holding_anomaly_item\nFORBID leave_without_replacement\nDO place_replacement\nPROLOGUE faint_reset MAIN cavity_collapse\nHIDDEN"},
	{"id": "H5", "dsl": "RULE H5 FOR contracted\nWHEN fact.drift_item_found\nFORBID carry_drift_item_inside\nDO push_drift_item_away\nPROLOGUE faint_reset MAIN boundary_merge\nHIDDEN"},
	{"id": "H6", "dsl": "RULE H6 FOR contracted\nWHEN fact.in_anomaly_zone AND fact.chime_near\nDO evacuate_before_chime\nPROLOGUE faint_reset MAIN rearranged\nHIDDEN"},
	{"id": "H6.brace", "dsl": "RULE H6.brace FOR contracted\nWHEN fact.in_anomaly_zone AND fact.chime_active\nFORBID move_during_chime\nDO brace_bearing_wall\nPROLOGUE faint_reset MAIN rearranged\nHIDDEN"},
]

## Compile every rule into one engine; push_error on any compile failure.
static func engine() -> RuleAstEngine:
	var e := Engine_.new()
	for def in RULES:
		var res: Dictionary = e.add_source(def.dsl, str(def.get("zh", "")), str(def.get("en", "")))
		if not res.ok:
			push_error("AcademyRuleBook: rule %s failed to compile: %s" % [def.id, str(res.errors)])
	return e

## Printed rules for the field guide (never the hidden ones).
static func printed() -> Array:
	return RULES.filter(func(d): return d.id in PLAYER_RULES)
