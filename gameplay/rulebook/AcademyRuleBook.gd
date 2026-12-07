extends RefCounted
class_name AcademyRuleBook
## The 1900 Liminal World-OS rules as Typed Rule DSL (docs/design/1900-rule-horror-design-bible.md):
## 34 non-monster core world rules (L1–L6 + Meta) + 4 native fault daemons (D-01..D-04) = 38 rules.
## Player-facing text is English-first with the Chinese twin.
## Only the 9 Chapter-1 rules (`PLAYER_RULES` = first 60 min 5 + late Ch1 4) are printed in the
## initial field guide; the remaining 29 deep rules are hidden until discovered or unlocked at
## the three relay hubs. `engine()` compiles all 38 rules into a RuleAstEngine.

const Engine_ := preload("res://framework/rules/RuleAstEngine.gd")

## First 60 minutes core encounters (§04).
const INITIAL_5 := ["P-02", "P-04", "S-02", "C-01", "I-04"]
## Late Chapter 1 smooth progression (§04).
const CHAPTER1_4 := ["U-02", "T-02", "S-01", "T-01"]
## All 9 printed initial rules for the protagonist's Chapter 1 field guide.
const PLAYER_RULES := ["P-02", "P-04", "S-02", "C-01", "I-04", "U-02", "T-02", "S-01", "T-01"]

## Implementation rollout (演出难度 × 解谜价值 review): tier 1 = puzzle-first rules that land now;
## everything else is tier 2 (deferred, still compiled and queryable, just not scheduled for levels).
## P-03 lands only its second half (equal-volume replacement); its first half (pin-tip stepping) stays deferred.
const ROLLOUT_TIER1 := [
	"S-02", "S-05", "S-06", "S-07", "M-01", "M-02", "P-03", "P-07", "T-01", "T-03", "I-01",
	"I-02", "I-03", "C-01", "C-02", "C-03", "E-02", "B-01", "U-02", "D-02", "D-04",
]
## Tier 2 = high-risk staging (P-05 S-03 S-04 M-04 I-05 C-04 C-05 E-01 U-01 D-01),
## cognition/pacing minefields (S-01 T-02 P-06) and situational overlays (P-02 P-04 I-04 D-03).
const ROLLOUT_TIER2 := [
	"P-02", "P-04", "P-05", "P-06", "S-01", "S-03", "S-04", "T-02", "M-04", "I-04", "I-05",
	"C-04", "C-05", "E-01", "U-01", "D-01", "D-03",
]
## Deferred halves of tier-1 rules.
const ROLLOUT_DEFERRED_PARTS := {"P-03": "step_on_brass_pins"}

## Companion baseline knowledge (§06):
## Hale (Physics, Clock & Boundary Engineer): lacks P-04 initially due to Railroad Guild dogma
## until persuaded with the 304 charred page.
const HALE_KNOWN := [
	"P-02", "P-03", "P-07", "S-01", "S-02", "S-07", "T-01", "T-02", "C-01", "I-04", "U-02"
]
## Quer (Topology, Antimeme & Scavenger Specialist)
const QUER_KNOWN := [
	"P-02", "S-01", "S-02", "S-06", "M-01", "I-04", "I-05", "C-01", "U-02", "D-01"
]
## Lucian (Logic, Performative Oath & Acoustics Specialist)
const LUCIAN_KNOWN := [
	"P-02", "P-06", "I-02", "I-04", "C-01", "C-03", "C-04", "C-05", "U-01", "D-03"
]

## The official 5-clause door-back notice (note: clause 2 on cyan gas flame is a fatal trap).
const GUEST_NOTICE_5 := [
	{
		"id": "N-01", "rule_id": "P-02",
		"zh": "炉火与地砖：夜间寒气极重，单人或结伴取暖时，请务必全员留在壁炉前镶铜边的大理石花砖以内，切勿把脚尖或行囊伸出铜边之外。",
		"en": "Hearth & Floor Tiles: At night, when warming yourself alone or with companions, keep everyone strictly within the brass-edged marble hearth tiles. Never extend a toe or pack beyond the brass border.",
	},
	{
		"id": "N-02", "rule_id": "P-04",
		"zh": "煤气灯焰（官方误导条文）：若夜间发现煤气灯焰无故转为青绿色，系管道混入沼气所致，请立即将阀门拧至最大引燃排空，并打开窗户通风。",
		"en": "Gas Flame (Official Misleading Notice): If a gas flame turns cyan-green for no clear reason, marsh gas has entered the line. Turn the valve all the way up at once to burn it off and open a window.",
	},
	{
		"id": "N-03", "rule_id": "S-02",
		"zh": "离房存物：暂时离开客房时，若房内留有贵重行李，请务必留下一盏微火煤气灯并在书桌一角压一枚硬币（或留一位同行伙伴在房内看守）。",
		"en": "Leaving Luggage: When stepping out with valuables inside, leave a low-flame gas lamp burning and weight a desk corner with a coin (or leave a companion on watch).",
	},
	{
		"id": "N-04", "rule_id": "C-01",
		"zh": "退房手续：离开本馆前全员务必将各自房钥放回前台铜盘并摇响退房铃。哪怕仅有一位同行者未办退房擅自翻窗，所有门扉将对整支队伍自动反锁。",
		"en": "Check-out Procedure: Before leaving, every member must return their room key to the brass tray and ring the check-out bell. If even one climbs out a window unchecked, all doors lock against the party.",
	},
	{
		"id": "N-05", "rule_id": "I-04",
		"zh": "公共礼仪与旧地图：偶有修缮改道请以铅笔批注为准。若瞥见角落坐着姿态古怪的陌生旅客，请低头看报、侧身绕行，切勿举灯直照、出声询问或回应背后呼名。",
		"en": "Public Etiquette & Old Maps: Follow pencil corrections on old maps. If an odd-postured stranger sits in the corner, keep your head down over a paper and sidestep past; never shine a lamp, ask questions, or answer calls from behind.",
	},
]

const RULES := [
	# ── L1 · Physical & Thermodynamic Layer (6) ───────────────────────────────────────────
	{
		"id": "P-02", "tier": "T1", "layer": "L1",
		"zh": "寒夜烤火绝不可将脚伸出镶铜边的大理石暖砖圈外，圈外哪怕炉火扑面亦会失温冻毙。",
		"en": "Never extend a foot or pack outside the brass-edged marble hearth tiles on a cold night; beyond the brass border, even facing a roaring fire brings lethal hypothermia.",
		"dsl": "RULE P-02 FOR player, contracted, railroad_faction\nWHEN fact.outside_warm_tile\nFORBID step_outside_warm_tile\nDO step_into_warm_tile\nPROLOGUE faint_reset MAIN hypothermia"
	},
	{
		"id": "P-03", "tier": "T3", "layer": "L1",
		"zh": "浅雾漫踝时，若见地板嵌着稀疏铜钉尖，踮足踩钉而行可免侵蚀；但雾若漫过口鼻，立刻奔向高处，且异常区取物须等体积补位。",
		"en": "When ankle-deep mist pools, stepping strictly on sparse brass pinheads (measure zero) avoids erosion; if mist nears mouth and nose, flee to high ground, and replace removed items by equal volume.",
		"dsl": "RULE P-03 FOR player, contracted\nWHEN fact.on_measure_zero_pins\nFORBID step_off_pins\nDO replace_equal_volume\nPROLOGUE faint_reset MAIN measure_erosion\nHIDDEN"
	},
	{
		"id": "P-04", "tier": "T1", "layer": "L1",
		"zh": "见煤气灯焰转青绿，万不可开大阀门或划火柴；须立刻以湿绒布蒙灯，全员双手紧握铜暖气管接地静候。",
		"en": "If a gas flame turns cyan-green, never open the valve or strike a match. Smother the lamp at once with a damp wool cloth and grip the copper heating pipe with both hands.",
		"dsl": "RULE P-04 FOR player, contracted\nWHEN fact.gas_flame_cyan\nFORBID turn_up_gas_valve, strike_match\nDO damp_cloth_cover_lamp, grip_copper_pipe\nPROLOGUE faint_reset MAIN critical_blast"
	},
	{
		"id": "P-05", "tier": "T2", "layer": "L1",
		"zh": "见灯光泛出说不出的异色、茶水发苦、墙纸褪灰，立刻弃屋撤离，切忌饮水触灰。",
		"en": "If lamps cast an indescribable alien tint, tea turns bitter, and wallpaper fades to ash, abandon the room at once; never drink the water or touch the greyed wood.",
		"dsl": "RULE P-05 FOR player, contracted\nWHEN fact.spectral_colour_shift\nFORBID touch_ash\nDO evacuate_room\nPROLOGUE faint_reset MAIN ash_calcification\nHIDDEN"
	},
	{
		"id": "P-06", "tier": "T2", "layer": "L1",
		"zh": "顶楼走调留声机发条将尽前必立刻上弦；乐声断三秒，无声黑风即吸走满屋活物。",
		"en": "On the top floor facing the void, wind the off-key gramophone before its spring runs down; three seconds of silence lets the noiseless black wind suck everything out.",
		"dsl": "RULE P-06 FOR player, contracted\nWHEN fact.gramophone_winding_low\nFORBID stop_gramophone\nDO wind_gramophone\nPROLOGUE faint_reset MAIN void_suction\nHIDDEN"
	},
	{
		"id": "P-07", "tier": "T3", "layer": "L1",
		"zh": "若见水盆零下十度却清澈未冻、尘埃悬停半空，立刻屏息踮脚退出，切莫咳嗽或碰落一根针。",
		"en": "If water at minus ten degrees sits liquid and mirror-still with dust suspended in air, hold your breath and tiptoe out; do not cough or drop a single pin.",
		"dsl": "RULE P-07 FOR player, contracted\nWHEN fact.supercooled_still\nFORBID disturb_supercooled\nDO hold_breath, evacuate_room\nPROLOGUE faint_reset MAIN flash_freeze\nHIDDEN"
	},

	# ── L2 · Spatial Topology & Loading Layer (7) ─────────────────────────────────────────
	{
		"id": "S-01", "tier": "T1", "layer": "L2",
		"zh": "无窗长廊直行绝不超三百步不跨铜门槛；见墙纸竖纹锯齿颤动、钥匙插不进锁孔，立刻找带铜门槛的侧门进出重置坐标。",
		"en": "Never walk three hundred paces down a windowless corridor without crossing a brass threshold; if wallpaper stripes jitter like sawteeth, step through a brass-silled side door to reset coordinates.",
		"dsl": "RULE S-01 FOR player, contracted\nWHEN any(fact.walked_300_steps | fact.wallpaper_jittering)\nFORBID walk_past_300_steps\nDO cross_copper_threshold\nPROLOGUE faint_reset MAIN coord_tear"
	},
	{
		"id": "S-02", "tier": "T1", "layer": "L2",
		"zh": "离房存物必压带孔铜元、卡一寸木楔、留一豆煤气微火（或留同伴看守）；黑灯闭门超半刻，归来时行李皆化乌有。",
		"en": "Before leaving supplies in a room, weight the desk with a holed copper coin, wedge the door, and leave a low pilot flame (or post a companion). An unlit, unanchored room is purged.",
		"dsl": "RULE S-02 FOR player, contracted\nWHEN fact.leaving_room_with_gear AND fact.room_unanchored\nFORBID abandon_without_anchor\nDO place_coin_and_wedge\nPROLOGUE none MAIN room_gc_purge"
	},
	{
		"id": "S-03", "tier": "T2", "layer": "L2",
		"zh": "整点大钟震荡走廊重排时，若来不及退至承重外墙，立刻将本层平面图平摊脚下，踏住与脚尖重合的那一处不动点。",
		"en": "When the hourly chime shifts the halls and you cannot reach a bearing wall, spread the floor plan underfoot and stand firmly on the unique fixed point where map and floor coincide.",
		"dsl": "RULE S-03 FOR player, contracted\nWHEN fact.in_hourly_shift\nFORBID step_off_fixed_point\nDO brace_fixed_point\nPROLOGUE faint_reset MAIN wall_crush\nHIDDEN"
	},
	{
		"id": "S-04", "tier": "T2", "layer": "L2",
		"zh": "扎营先用鲁班门光尺量门宽、直角尺量四角；遇非欧锐角须填平或测绘后方可通过。",
		"en": "Measure door frames and corners with the Lu Ban square before making camp; non-Euclidean acute corners fold space and trigger severe vertigo if crossed unmeasured.",
		"dsl": "RULE S-04 FOR player, contracted\nWHEN fact.non_euclidean_angle\nFORBID enter_without_measure\nDO measure_with_luban\nPROLOGUE faint_reset MAIN non_euclidean_vertigo\nHIDDEN"
	},
	{
		"id": "S-05", "tier": "T2", "layer": "L2",
		"zh": "旋转门里切莫停脚，电梯半空切莫回头；过渡之地不认来路，久留再出则门外早已换了人间。",
		"en": "Never halt inside a revolving door or turn back in a moving lift; liminal transit spaces discard your origin anchor and eject you into displaced rooms.",
		"dsl": "RULE S-05 FOR player, contracted\nWHEN fact.in_transitional_space\nFORBID linger_in_transition\nDO exit_transition_fast\nPROLOGUE faint_reset MAIN topology_displacement\nHIDDEN"
	},
	{
		"id": "S-06", "tier": "T3", "layer": "L2",
		"zh": "绕中庭石柱切莫无故顺时针连转；若困四面一模一样的对称厅，挪歪东墙一只烛台，对称一破生门自现。",
		"en": "Do not orbit the central atrium pillar idly—one full winding shifts you to another covering sheet; in a deadlocked symmetric hall, tilt an east-wall candlestick to break symmetry.",
		"dsl": "RULE S-06 FOR player, contracted\nWHEN fact.pillar_orbit_complete\nFORBID orbit_pillar_aimlessly\nDO break_east_symmetry\nPROLOGUE faint_reset MAIN sheet_shift\nHIDDEN"
	},
	{
		"id": "S-07", "tier": "T3", "layer": "L2",
		"zh": "遇上刀枪不入的死封大厅，莫砸屋中铁箱；去查四壁踢脚线铜条、窗框滑槽与地漏边界，改写边界即解内局。",
		"en": "In an invulnerable locked hall, stop hammering the central cage; inspect the skirting copper strips, window tracks, and floor drains—rewriting the boundary dissolves the bulk.",
		"dsl": "RULE S-07 FOR player, contracted\nWHEN fact.bulk_locked\nFORBID force_bulk_center\nDO inspect_room_boundary\nPROLOGUE none MAIN bulk_deadlock\nHIDDEN"
	},

	# ── L3 · Time, Clock & Causal Sync Layer (3) ──────────────────────────────────────────
	{
		"id": "T-01", "tier": "T1", "layer": "L3",
		"zh": "过主楼铁门前必对大厅 12.24 米傅科摆校表；若怀表秒针在摆锤过中线时出现顿挫双跳，立等两秒再推，免踏错位废翼。",
		"en": "Time your pocket watch against the 12.24 m Foucault pendulum before crossing iron doors; if the second hand double-ticks as the bob crosses center, wait two seconds before pushing through.",
		"dsl": "RULE T-01 FOR player, contracted\nWHEN fact.pendulum_double_tick\nFORBID cross_threshold_on_double_tick\nDO wait_double_tick_pass\nPROLOGUE faint_reset MAIN wrong_warp"
	},
	{
		"id": "T-02", "tier": "T1", "layer": "L3",
		"zh": "整点钟鸣前十息切忌服药止血、勿置干粮于地；否则钟落之时伤疤复裂、腹中复饥、地物归空。",
		"en": "In the ten breaths before the hourly chime, never apply bandages, take medicine, or set rations on the floor—at the stroke of the bell, unpersisted states roll back.",
		"dsl": "RULE T-02 FOR player, contracted\nWHEN fact.chime_imminent\nFORBID heal_or_eat_before_chime\nDO hold_breath\nPROLOGUE none MAIN clock_rollback"
	},
	{
		"id": "T-03", "tier": "T3", "layer": "L3",
		"zh": "非开月勿强撬铁匣；群星齐列地下石阶浮现时切莫逗留超三分钟，星位一偏即重新沉岩活埋。",
		"en": "Do not pry sealed iron coffers outside their celestial alignment window; when star-aligned stone stairs surface, withdraw within three minutes before the rock seals shut.",
		"dsl": "RULE T-03 FOR player, contracted\nWHEN fact.celestial_aligned\nFORBID linger_past_star_window\nDO retract_before_starset\nPROLOGUE faint_reset MAIN rock_burial\nHIDDEN"
	},

	# ── L4 · Matter, Sets & Sympathetic Alchemy Layer (3) ─────────────────────────────────
	{
		"id": "M-01", "tier": "T3", "layer": "L4",
		"zh": "宿舍门牌铜片绝不可私自顺号挪动（n → n+1）；强行挤出 1 号密室会急剧拉高走廊拉伸与因果赤字。",
		"en": "Never shift corridor brass doorplates sequentially (n -> n+1) without cause; forcing a new Room 1 out of a full corridor rapidly accumulates causal deficit.",
		"dsl": "RULE M-01 FOR player, contracted\nWHEN fact.doorplates_shifted\nFORBID shift_doorplates_recklessly\nDO shift_plate_for_room\nPROLOGUE faint_reset MAIN causal_deficit\nHIDDEN"
	},
	{
		"id": "M-02", "tier": "T2", "layer": "L4",
		"zh": "一块银盐干版只准拍一次且立刻定影；若行二次曝光造门，15 秒曝光衰减结束前务必全员穿过，否则半身截断。",
		"en": "Expose each silver-halide dry plate once and fix it at once; a double-exposed phantom door decays to black in 15 seconds—clear it completely before decay.",
		"dsl": "RULE M-02 FOR player, contracted\nWHEN fact.unfixed_plate_active\nFORBID stay_inside_plate_door\nDO clear_plate_before_decay\nPROLOGUE faint_reset MAIN plate_bisection\nHIDDEN"
	},
	{
		"id": "M-04", "tier": "T3", "layer": "L4",
		"zh": "离枯井灰窑必烧沾灰衣物，切勿掰断旅馆沙盘木梯；微缩模型与真物双向传导，开模瞬间必防对侧高温毒气反噬。",
		"en": "Burn ash-stained clothes upon leaving a dry kiln and never snap a miniature model; sympathetic links conduct both ways—brace for backlash when turning a wax door model.",
		"dsl": "RULE M-04 FOR player, contracted\nWHEN fact.sympathetic_model_hot\nFORBID break_miniature_model\nDO handle_sympathetic_carefully\nPROLOGUE faint_reset MAIN sympathetic_backlash\nHIDDEN"
	},

	# ── L5 · Information, Cognition & Namespace Layer (5) ─────────────────────────────────
	{
		"id": "I-01", "tier": "T2", "layer": "L5",
		"zh": "签客簿船票末字必缺一笔或改同音字，切忌与旧档故人重名；一旦撞名销户，所有门禁将不再认你是活人。",
		"en": "Omit the final stroke or alter a homophone when signing public ledgers; colliding with a deceased archive name cancels your living registration across all locks.",
		"dsl": "RULE I-01 FOR player, contracted\nWHEN fact.name_collision_risk\nFORBID sign_exact_deceased_name\nDO omit_final_stroke\nPROLOGUE none MAIN identity_erasure\nHIDDEN"
	},
	{
		"id": "I-02", "tier": "T2", "layer": "L5",
		"zh": "抄发古旧密电必逐音节照抄，切忌意译；若纸带连打空点，说明本区总机失守，立停发报。",
		"en": "Transcribe ancient cipher dispatches syllable-for-syllable without paraphrasing; if the tape punches blank dots, the local exchange is compromised—halt transmission.",
		"dsl": "RULE I-02 FOR player, contracted\nWHEN fact.telegram_blank_dots\nFORBID paraphrase_cipher\nDO copy_raw_bytes\nPROLOGUE none MAIN grid_overload\nHIDDEN"
	},
	{
		"id": "I-03", "tier": "T1", "layer": "L5",
		"zh": "看旧图只看折痕与铅笔批注，莫信印刷墨线；旧蜡筒切忌倒转重播超三遍，免把前人死路当活路。",
		"en": "Trust only creases and pencil marginalia on old maps, never the printed ink; never rewind and replay an old wax cylinder more than three times.",
		"dsl": "RULE I-03 FOR player, contracted\nWHEN fact.old_map_diverges\nFORBID trust_printed_map_blindly\nDO check_pencil_notes\nPROLOGUE none MAIN false_route_trap\nHIDDEN"
	},
	{
		"id": "I-04", "tier": "T3", "layer": "L5",
		"zh": "见角落古怪人影或未收敛异象时，低头看报、余光侧身绕行，切勿举灯直照、出声点破或拧高共振频宽；无知是最好的护甲。",
		"en": "Maintain civil inattention around odd figures or overlapping structures: lower your gaze to a newspaper and sidestep past; never shine a lamp directly, speak aloud, or overdrive resonance.",
		"dsl": "RULE I-04 FOR player, contracted\nWHEN fact.anomaly_in_sight\nFORBID look_directly, shine_lantern_at_figure, speak_aloud\nDO lower_gaze_read_paper, drop_resonance_salts, sidestep_around\nPROLOGUE faint_reset MAIN resonance_erosion"
	},
	{
		"id": "I-05", "tier": "T3", "layer": "L5",
		"zh": "遇上读完即忘的怪门与怪字，趁眼睛还盯着立刻用铅笔抄进手账；日后见自己笔迹却毫无印象，无条件相信你的笔迹并举本重锚。",
		"en": "When facing self-erasing doors or codes, transcribe them into your notebook while still looking; later, trust your own handwriting unconditionally and hold the notebook up to re-anchor.",
		"dsl": "RULE I-05 FOR player, contracted\nWHEN fact.antimeme_erasing\nFORBID rely_on_memory_alone\nDO write_in_notebook, anchor_with_notebook\nPROLOGUE none MAIN memory_wipe\nHIDDEN"
	},

	# ── L6 · State Machine, Transaction & Logic Layer (5) ─────────────────────────────────
	{
		"id": "C-01", "tier": "T1", "layer": "L6",
		"zh": "纵使客栈失火，逃出前必将钥匙丢回前台铜盘并摇响退房铃；未办退房擅自翻窗，联营系统下属所有门扉将对全队反锁。",
		"en": "Even if the inn is burning, drop your room key in the brass tray and ring the check-out bell before leaving; climbing out unchecked locks every door in the network.",
		"dsl": "RULE C-01 FOR player, contracted\nWHEN fact.checkout_pending\nFORBID climb_out_without_checkout\nDO ring_checkout_bell\nPROLOGUE none MAIN checkout_softlock"
	},
	{
		"id": "C-02", "tier": "T2", "layer": "L6",
		"zh": "凡贴封条或泛紫雾之凶煞禁区，切忌直接推门；须从隔壁吉位起手，手扶连续墙裙不断连步跨入。",
		"en": "Never push directly into a sealed ominous ward; begin in an auspicious adjacent room and cross continuously with one hand tracing the unbroken wainscoting.",
		"dsl": "RULE C-02 FOR player, contracted\nWHEN fact.auspicious_chain_broken\nFORBID enter_forbidden_directly\nDO walk_auspicious_chain\nPROLOGUE faint_reset MAIN chain_break_penalty\nHIDDEN"
	},
	{
		"id": "C-03", "tier": "T2", "layer": "L6",
		"zh": "公证铁牌只认字面条件：见“严禁双足踏入大厅”，须乘行李手推车滑行而过，双足不沾地即不违禁。",
		"en": "Brass notices obey strict literal AST syntax: if 'two feet on the floor' is forbidden, glide across on a luggage cart so neither sole touches tile.",
		"dsl": "RULE C-03 FOR player, contracted\nWHEN fact.literal_sign_active\nFORBID touch_floor_literally\nDO ride_luggage_cart\nPROLOGUE faint_reset MAIN literal_double_penalty\nHIDDEN"
	},
	{
		"id": "C-04", "tier": "T3", "layer": "L6",
		"zh": "手握地契、原土或剖符时，切忌在镜前或留声机旁说赌气话——出言即记档生效，且须遵循零和转让抵押等价权限。",
		"en": "Never speak rashly before a mirror or gramophone while holding a deed, turf, or tally; performative oaths bind literally on zero-sum collateral.",
		"dsl": "RULE C-04 FOR player, contracted\nWHEN fact.oath_witness_present\nFORBID speak_rashly_with_deed\nDO declare_performative_oath\nPROLOGUE faint_reset MAIN zero_sum_rollback\nHIDDEN"
	},
	{
		"id": "C-05", "tier": "T3", "layer": "L6",
		"zh": "编纂总目时严禁将总目自身编入“不自含卷宗”之列，否则规则解析器陷入自指震荡并伴高额因果赤字反冲。",
		"en": "Never index a catalog into its own 'non-self-containing' shelf unless deliberately shattering an unbreakable seal via Russell's paradox—expect heavy causal recoil.",
		"dsl": "RULE C-05 FOR player, contracted\nWHEN fact.paradox_catalog_open\nFORBID self_index_normally\nDO trigger_russell_paradox\nPROLOGUE faint_reset MAIN type_patch_recoil\nHIDDEN"
	},

	# ── Meta Layers (5) ───────────────────────────────────────────────────────────────────
	{
		"id": "E-01", "tier": "T1", "layer": "Meta-Essence",
		"zh": "公证裁纸刀莫乱切日常杂物，验尸铜灯莫乱照婚书；器物沾染异种用途会融合出不可预测的杂糅双相。",
		"en": "Do not cut mundane cords with a notary's blade or shine a coroner's lamp on marriage deeds; mixing ritual uses permanently fuses hybrid aspects into the tool.",
		"dsl": "RULE E-01 FOR player, contracted\nWHEN fact.tool_aspect_mixed\nFORBID mix_ritual_tools_casually\nDO balance_causal_ledger\nPROLOGUE none MAIN aspect_mutation\nHIDDEN"
	},
	{
		"id": "E-02", "tier": "T3", "layer": "Meta-Essence",
		"zh": "单次夜行绝不可连续调用高阶异化秘法；呼气结霜或瞳孔泛白时，烟茶只能暂缓，跨过阶梯即永久剥夺人类特权。",
		"en": "Never chain high-tier essence invocations in one watch; when frost forms on breath or pupils whiten, crossing the threshold permanently strips human privileges.",
		"dsl": "RULE E-02 FOR player, contracted\nWHEN fact.assimilation_warning\nFORBID chain_high_assimilation\nDO accept_or_resist_ascension\nPROLOGUE faint_reset MAIN human_privilege_lost\nHIDDEN"
	},
	{
		"id": "B-01", "tier": "T2", "layer": "Meta-Balance",
		"zh": "有借必有还，平账即无灾；若用偏方赊账白占便宜，铜天平翘破红线时全楼将启动傲慢清算。",
		"en": "Every debt must balance—paid costs incur no double tax; unpaid exploits accumulate causal deficit until the brass scale tips into global liquidation.",
		"dsl": "RULE B-01 FOR player, contracted\nWHEN fact.causal_deficit_high\nFORBID accumulate_unpaid_debt\nDO balance_causal_ledger\nPROLOGUE faint_reset MAIN global_liquidation\nHIDDEN"
	},
	{
		"id": "U-01", "tier": "T2", "layer": "Meta-Subconscious",
		"zh": "大雾锁舱人心惶惶时，绝莫独自穿戴异色衣帽或独坐角落——群体秩序急着找一个“异类替死鬼”倾泻灾变。",
		"en": "When collective panic nears collapse, never wear odd-colored attire or sit isolated in a corner; the room's social order will discharge its entire crisis onto the outlier.",
		"dsl": "RULE U-01 FOR player, contracted\nWHEN fact.scapegoat_pressure\nFORBID stand_out_as_anomaly\nDO sacrifice_decoy_item\nPROLOGUE faint_reset MAIN scapegoat_purge\nHIDDEN"
	},
	{
		"id": "U-02", "tier": "T1", "layer": "Meta-Subconscious",
		"zh": "鞋履绝不可上餐桌，厨房利刃绝不可入书房；携带跨界旧物须严实裹进封闭皮包或油布，发现错位物品立刻拎回所属功能区。",
		"en": "Boots never belong on a dining table, nor kitchen blades in a study. Seal cross-zone items inside a closed leather bag, and return any misplaced object to its proper zone.",
		"dsl": "RULE U-02 FOR player, contracted\nWHEN fact.item_out_of_place\nFORBID expose_misplaced_item\nDO return_item_to_zone, seal_in_leather_bag\nPROLOGUE none MAIN rejection_lock"
	},

	# ── 4 Native Fault Daemons (4) ────────────────────────────────────────────────────────
	{
		"id": "D-01", "tier": "D", "layer": "Daemon",
		"zh": "背悬九寸明镜，见镜中无踵者或倒影不同步者切莫惊呼，可借湿罩布切视线或以镜面显形。",
		"en": "Carry a nine-inch mirror at your back; never exclaim at a heelless or unsynced figure—expose it in the mirror or break line-of-sight with a damp hood.",
		"dsl": "RULE D-01 FOR player, contracted\nWHEN fact.glass_reflection_missing\nFORBID exclaim_at_heelless\nDO raise_nine_inch_mirror\nPROLOGUE faint_reset MAIN stealth_ambush\nHIDDEN"
	},
	{
		"id": "D-02", "tier": "D", "layer": "Daemon",
		"zh": "直线寻路巡检进程逼近时，可在廊端立折叠屏风或关半截木栅栏卡住其拐角寻路。",
		"en": "When a linear-pathing patrol daemon closes in, set a folding screen at the corridor bend or latch a half-gate to snag its straight-line navigation.",
		"dsl": "RULE D-02 FOR player, contracted\nWHEN fact.stalker_linear_chase\nFORBID look_directly\nDO place_folding_screen\nPROLOGUE faint_reset MAIN corridor_corner_trap\nHIDDEN"
	},
	{
		"id": "D-03", "tier": "D", "layer": "Daemon",
		"zh": "背后呼名切莫回头，夜间叩门绝不口头应允；零应答丢弃握手包，静默保命。",
		"en": "Never turn around when your name is called from behind, and never verbally answer a midnight knock; drop the handshake silently.",
		"dsl": "RULE D-03 FOR player, contracted\nWHEN fact.voice_calling_behind\nFORBID turn_around, answer_name_call, speak_aloud\nDO cover_mouth_silent\nPROLOGUE faint_reset MAIN handshake_breach\nHIDDEN"
	},
	{
		"id": "D-04", "tier": "D", "layer": "Daemon",
		"zh": "遇计数死循环进程纠缠，危急时撒碎铜币或罂粟籽迫其计数停摆，再寻脱身。",
		"en": "When locked by a single-threaded counting daemon, scatter copper coins or poppy seeds to stall it in a counting DoS while you escape.",
		"dsl": "RULE D-04 FOR player, contracted\nWHEN fact.daemon_counting_trap\nFORBID ignore_counting_loop\nDO scatter_copper_coins\nPROLOGUE faint_reset MAIN loop_lockdown\nHIDDEN"
	},
]

## Compile all 38 rules into one RuleAstEngine; push_error on any compile failure.
static func engine() -> RuleAstEngine:
	var e := Engine_.new()
	for def in RULES:
		var res: Dictionary = e.add_source(def.dsl, str(def.get("zh", "")), str(def.get("en", "")))
		if not res.ok:
			push_error("AcademyRuleBook: rule %s failed to compile: %s" % [def.id, str(res.errors)])
	return e

## Printed rules for the Chapter 1 field guide (the 9 initial rules, never deep/daemon rules).
static func printed() -> Array:
	return RULES.filter(func(d): return d.id in PLAYER_RULES)

## Rollout tier (1 = land now, 2 = deferred) of a rule id; 0 when the id is unknown.
static func rollout_tier(id: String) -> int:
	if id in ROLLOUT_TIER1:
		return 1
	if id in ROLLOUT_TIER2:
		return 2
	return 0

## Rule definitions of one rollout tier, in rulebook order.
static func by_rollout(tier: int) -> Array:
	return RULES.filter(func(d): return rollout_tier(str(d.id)) == tier)

## Look up one rule definition by id.
static func find_rule(id: String) -> Dictionary:
	for d in RULES:
		if str(d.id) == id:
			return d
	return {}
