extends RefCounted
class_name RuleVocabulary
## The typed slots of the 1900 Rule Language (Typed Rule DSL, docs/design/1900-rule-horror-design-bible.md).
## Every rule — the 38 world-OS rules and anything a player writes into a companion's expedition
## contract — is assembled only from these words, so it always compiles 1:1 into RuleAstRule.
## Player-facing wording lives with the rules; these ids are dev-side and never shown.

## Observable facts about an actor's situation (derived from EnvSample and level state).
const FACTS := {
	"always": "恒真",
	# L1 Physical & Thermodynamic
	"outside_warm_tile": "脚尖越出镶铜边暖砖",
	"on_measure_zero_pins": "踩在离散铜钉/铁轨棱上",
	"gas_flame_cyan": "煤气灯焰转为青绿色",
	"spectral_colour_shift": "灯光泛出异色且有机物膨胀灰化",
	"gramophone_winding_low": "顶楼留声机发条将尽",
	"supercooled_still": "水盆过冷未冻且尘埃悬停",
	"room_no_draught": "室内无风",
	# L2 Spatial Topology & Loading
	"walked_300_steps": "无窗长廊直行近三百步",
	"wallpaper_jittering": "墙纸竖纹锯齿颤动",
	"leaving_room_with_gear": "离房且房内留有物资",
	"room_unanchored": "未留铜元/木楔/微火锚点",
	"in_hourly_shift": "整点震荡重排中",
	"non_euclidean_angle": "墙角呈异常非欧锐角",
	"in_transitional_space": "处于旋转门/运行电梯等过渡区",
	"pillar_orbit_complete": "绕中庭石柱走满一圈",
	"bulk_locked": "中央笼/室体物理免疫死锁",
	# L3 Time, Clock & Causal Sync
	"pendulum_double_tick": "怀表秒针在摆锤过中线时双跳",
	"chime_imminent": "整点大钟敲响前十息",
	"chime_active": "整点钟声敲响中",
	"celestial_aligned": "星象/干支对齐窗口开启",
	# L4 Matter, Sets & Sympathetic Alchemy
	"doorplates_shifted": "宿舍/档案铜门牌顺号移位",
	"unfixed_plate_active": "未定影银盐干版二次曝光实体化",
	"sympathetic_model_hot": "微缩模型发烫或沾染真物碎屑",
	# L5 Information, Cognition & Namespace
	"name_collision_risk": "签客簿/账簿存在重名故人",
	"telegram_blank_dots": "纸带连打空点（总机失守）",
	"old_map_diverges": "旧版导览图与现存通道不符",
	"anomaly_in_sight": "角落/视野内出现异常异象",
	"antimeme_erasing": "移开视线后门扉/字迹正在抹除",
	# L6 State Machine, Transactions & Logic
	"checkout_pending": "尚未归还钥匙并摇响退房铃",
	"auspicious_chain_broken": "凶煞禁区连续扶墙/洒水步法将断",
	"literal_sign_active": "前方存在字面契约铁牌禁令",
	"oath_witness_present": "手持证物且面临镜面/留声机见证",
	"paradox_catalog_open": "手握总目册与自指编号对照",
	# Meta Layers
	"tool_aspect_mixed": "器物将接触异种用途",
	"assimilation_warning": "角色出现呼气结霜/瞳孔泛白征兆",
	"causal_deficit_high": "账房铜天平赤字逼近清算红线",
	"scapegoat_pressure": "群居恐慌/排异气压逼近临界",
	"item_out_of_place": "物品暴露在错误功能区内",
	# Daemons (4 native fault processes)
	"glass_reflection_missing": "背后/镜中人影无踵或不同步",
	"stalker_linear_chase": "直线寻路巡检进程正在逼近",
	"voice_calling_behind": "背后传来呼唤己名或叩门询问",
	"daemon_counting_trap": "单线程计数进程正在锁定目标",
}

## Prohibitions: all of them hold at once, they never conflict.
const PROHIBITIONS := {
	"step_outside_warm_tile": "将脚尖或行囊伸出暖砖铜边外",
	"step_off_pins": "滑入正测度地面",
	"turn_up_gas_valve": "将煤气阀门拧至最大",
	"strike_match": "划火柴或制造强光突变",
	"touch_ash": "饮用变味茶水或触碰灰化木物",
	"stop_gramophone": "让留声机乐声中断超三秒",
	"disturb_supercooled": "咳嗽或碰落尘埃/细针",
	"walk_past_300_steps": "不跨铜门槛继续直行超三百步",
	"abandon_without_anchor": "黑灯闭门不留铜元/木楔/微火",
	"step_off_fixed_point": "偏离平面图不动点",
	"enter_without_measure": "不测门框吉寸或锐角径直扎营",
	"linger_in_transition": "在旋转门或半空电梯内久留回头",
	"orbit_pillar_aimlessly": "无故绕中庭石柱顺时针转圈",
	"force_bulk_center": "硬砸中央死锁铁笼",
	"cross_threshold_on_double_tick": "在摆锤过中线怀表双跳瞬间推门",
	"heal_or_eat_before_chime": "整点前十息服药包扎或置干粮于地",
	"linger_past_star_window": "星位偏离后仍逗留地下翼",
	"shift_doorplates_recklessly": "无视因果赤字私自顺移门牌",
	"stay_inside_plate_door": "15 秒曝光衰减结束时仍滞留门内",
	"break_miniature_model": "任意折断微缩模型",
	"sign_exact_deceased_name": "签署与旧档故人完全重名之名",
	"paraphrase_cipher": "将原始电码意译为白话",
	"trust_printed_map_blindly": "盲信印刷墨线而忽略铅笔批注",
	"look_directly": "直视异常",
	"shine_lantern_at_figure": "举灯直照异常",
	"speak_aloud": "出声点破或询问",
	"rely_on_memory_alone": "只靠脑记而不抄入离线手账",
	"climb_out_without_checkout": "未退房摇铃直接翻窗逃离",
	"enter_forbidden_directly": "不从吉方邻室连步而直接推凶区门",
	"touch_floor_literally": "触犯铁牌字面条件（如双足沾地）",
	"speak_rashly_with_deed": "在镜前/留声机旁持证物说赌气话",
	"self_index_normally": "将总目自身编号写进常规禁架",
	"mix_ritual_tools_casually": "用专职器物乱切日常杂物",
	"chain_high_assimilation": "单次夜行连续调用高阶异化秘法",
	"accumulate_unpaid_debt": "赊账白嫖而不平账",
	"stand_out_as_anomaly": "在恐慌期穿戴异色衣物或独坐角落",
	"expose_misplaced_item": "将跨界器物裸露置入错误功能区",
	"exclaim_at_heelless": "见到无踵者时惊呼",
	"turn_around": "听到背后呼名时回头",
	"answer_name_call": "口头应允背后呼名或叩门",
	"ignore_counting_loop": "空手硬抗计数进程",
}

## Actions. Instant ones run at once and never compete; movement / posture ones compete
## and the lowest priority number wins.
const ACTIONS := {
	# Instant reactions (priority 0, parallel)
	"damp_cloth_cover_lamp": {"instant": true, "priority": 0, "zh": "湿绒布蒙灯"},
	"grip_copper_pipe": {"instant": true, "priority": 0, "zh": "双手紧握铜暖气管"},
	"lower_gaze_read_paper": {"instant": true, "priority": 0, "zh": "低头看报礼仪性忽视"},
	"cover_mouth_silent": {"instant": true, "priority": 0, "zh": "捂嘴保持绝对静默"},
	"hold_breath": {"instant": true, "priority": 0, "zh": "屏息静止"},
	"write_in_notebook": {"instant": true, "priority": 0, "zh": "立刻抄入离线手账"},
	"drop_resonance_salts": {"instant": true, "priority": 0, "zh": "闻嗅盐降共振频宽"},
	"omit_final_stroke": {"instant": true, "priority": 0, "zh": "末字缺笔或改同音字"},
	"raise_nine_inch_mirror": {"instant": true, "priority": 0, "zh": "举起九寸明镜"},
	"scatter_copper_coins": {"instant": true, "priority": 0, "zh": "撒碎铜币触发计数DoS"},
	# Movement / posture / procedural actions (ordered by survival urgency)
	"step_into_warm_tile": {"instant": false, "priority": 1, "zh": "退回镶铜边暖砖内"},
	"brace_fixed_point": {"instant": false, "priority": 2, "zh": "踏上平面图不动点"},
	"wind_gramophone": {"instant": false, "priority": 3, "zh": "立刻为留声机上弦"},
	"evacuate_room": {"instant": false, "priority": 4, "zh": "弃屋撤离"},
	"wait_double_tick_pass": {"instant": false, "priority": 5, "zh": "立等两秒避开双跳再推门"},
	"ring_checkout_bell": {"instant": false, "priority": 6, "zh": "归还钥匙并摇响退房铃"},
	"place_coin_and_wedge": {"instant": false, "priority": 7, "zh": "压铜元、卡木楔、留微火"},
	"return_item_to_zone": {"instant": false, "priority": 8, "zh": "将越界物品拎回所属功能区"},
	"cross_copper_threshold": {"instant": false, "priority": 9, "zh": "进出带铜门槛侧室重置坐标"},
	"sidestep_around": {"instant": false, "priority": 10, "zh": "余光侧身绕行"},
	"ride_luggage_cart": {"instant": false, "priority": 11, "zh": "乘行李手推车滑过大厅"},
	"walk_auspicious_chain": {"instant": false, "priority": 12, "zh": "从吉方邻室扶墙连步跨入"},
	"inspect_room_boundary": {"instant": false, "priority": 13, "zh": "排查四壁踢脚线铜槽边界"},
	"check_pencil_notes": {"instant": false, "priority": 14, "zh": "仅看折痕与铅笔批注"},
	"balance_causal_ledger": {"instant": false, "priority": 15, "zh": "献祭平账或用相反本质对冲"},
	"anchor_with_notebook": {"instant": false, "priority": 16, "zh": "举手账对准实墙重锚显影"},
	"seal_in_leather_bag": {"instant": true, "priority": 0, "zh": "裹入封闭皮包或油布"},
	"place_folding_screen": {"instant": false, "priority": 18, "zh": "立折叠屏风或关半截木栅栏"},
	"copy_raw_bytes": {"instant": false, "priority": 19, "zh": "逐音节照抄原始电码"},
	"replace_equal_volume": {"instant": false, "priority": 20, "zh": "以等体积物补位"},
	"measure_with_luban": {"instant": false, "priority": 21, "zh": "用鲁班直角合尺量门角"},
	"exit_transition_fast": {"instant": false, "priority": 22, "zh": "不停脚迅速离开过渡区"},
	"break_east_symmetry": {"instant": false, "priority": 23, "zh": "挪歪东墙烛台破除对称"},
	"retract_before_starset": {"instant": false, "priority": 24, "zh": "星位偏离前撤出地下石阶"},
	"clear_plate_before_decay": {"instant": false, "priority": 25, "zh": "15 秒衰减前穿过干版门"},
	"handle_sympathetic_carefully": {"instant": false, "priority": 26, "zh": "焚毁沾灰物并防双向反噬"},
	"trigger_russell_paradox": {"instant": false, "priority": 27, "zh": "构造自指悖论崩开封条"},
	"accept_or_resist_ascension": {"instant": false, "priority": 28, "zh": "饮茶稳神智或决断阶梯同化"},
	"sacrifice_decoy_item": {"instant": false, "priority": 29, "zh": "投放异色器物充当替罪羊"},
	"shift_plate_for_room": {"instant": false, "priority": 30, "zh": "顺移门牌挤出 1 号密室"},
	"declare_performative_oath": {"instant": false, "priority": 31, "zh": "抵押对价后清晰宣告"},
}

## Consequence slots (prologue caps everything at fainting).
const CONSEQUENCES := {
	"none": "无",
	"faint_reset": "昏迷并重置",
	"hypothermia": "失温冻毙",
	"measure_erosion": "测度侵蚀",
	"critical_blast": "临界强光震爆",
	"ash_calcification": "有机物灰化致残",
	"void_suction": "虚空负压吸走",
	"flash_freeze": "半秒全屋瞬间冰封",
	"coord_tear": "坐标撕裂地形畸变",
	"room_gc_purge": "离线房间物资清空",
	"wall_crush": "移动墙体碾压",
	"non_euclidean_vertigo": "高维折缝眩晕",
	"topology_displacement": "聚合错位吐入未知区",
	"sheet_shift": "切入另一张覆叠叶",
	"bulk_deadlock": "中央死锁无法破局",
	"wrong_warp": "入口表错位传送",
	"clock_rollback": "状态回滚伤疤复裂",
	"rock_burial": "星位偏离沉岩活埋",
	"causal_deficit": "因果赤字转嫁清算",
	"plate_bisection": "曝光衰减截断致死",
	"sympathetic_backlash": "双向对称反噬炸伤",
	"identity_erasure": "户籍销号沦为无籍幽灵",
	"grid_overload": "区域电网过载断电",
	"false_route_trap": "误入前人死路",
	"resonance_erosion": "高带宽理智与视野侵蚀",
	"memory_wipe": "门扉从场景与记忆中抹除",
	"checkout_softlock": "联营系统全门扉反锁",
	"chain_break_penalty": "事务链中断触发禁区全额惩罚",
	"literal_double_penalty": "字面违约双倍惩罚",
	"zero_sum_rollback": "录音销毁现状回滚反噬",
	"type_patch_recoil": "类型论补丁与高额赤字反冲",
	"aspect_mutation": "器物本相杂糅变异",
	"human_privilege_lost": "永久剥夺人类特权或非人飞升",
	"global_liquidation": "傲慢清算极寒熄灯",
	"scapegoat_purge": "被群居系统当作异类倾泻排异",
	"rejection_lock": "腐臭恶化与门窗排异自锁",
	"stealth_ambush": "渲染旁路伪装体袭杀",
	"corridor_corner_trap": "直线巡检进程围堵",
	"handshake_breach": "显式握手授权遭夺舍/入侵",
	"loop_lockdown": "弱类型计数进程死锁纠缠",
	"death": "死亡",
}

const SCOPES := ["player", "contracted", "railroad_faction", "outsider"]

const ENV_OPS := ["<", "<=", ">", ">=", "==", "!="]

static func env_channels() -> Array:
	return ["phi", "grad_phi", "wind", "humidity", "temperature", "tide_height", "sea_fog", "g_eff",
		"time_rate", "glass_lag", "boundary_pressure", "presence", "wake"]

static func is_instant(action: String) -> bool:
	return bool(ACTIONS.get(action, {}).get("instant", false))

static func priority(action: String) -> int:
	return int(ACTIONS.get(action, {}).get("priority", 99))
