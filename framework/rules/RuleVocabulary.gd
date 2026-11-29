extends RefCounted
class_name RuleVocabulary
## The typed slots of the rule language (Typed Rule DSL, axiom IX). Every rule — the 14
## initial ones and anything a player writes after the prologue — is assembled only from
## these words, so it always compiles 1:1 into an executable RuleAstRule.
## Player-facing wording lives with the rules; these ids are dev-side and never shown.

## Observable facts about an actor's situation (booleans the level derives from the field and
## from what the actor sees and does).
const FACTS := {
	"always": "恒真",
	"mist_above_shoes": "白雾没过鞋面",
	"lantern_lit": "提灯点着",
	"lantern_pale": "火焰发白",
	"lantern_leaning": "火焰倒向一侧",
	"room_no_draught": "室内无风",
	"walking_with_lantern": "提灯行进中",
	"extra_shadow": "出现无主影子",
	"reflection_lag": "倒影慢半拍",
	"reflection_stranger": "玻璃映出不在场的人",
	"door_reopened": "亲手关的门敞开了",
	"corridor_repeated": "走廊与上一段完全相同",
	"clocks_stopped_pair": "连续两房挂钟停在同一刻度",
	"pendulum_abnormal": "傅科摆周期异常或偏心",
	"exterior_sound": "听到汽笛或涛声",
	"view_blocked": "窗已物理遮蔽",
	"in_anomaly_zone": "身处空间异常区",
	"holding_anomaly_item": "手持异常区物品",
	"drift_item_found": "发现外界漂流物",
	"chime_near": "临近整点",
	"chime_active": "整点钟声中",
	"analyzing": "正在分析推导",
}

## Prohibitions: all of them hold at once, they never conflict.
const PROHIBITIONS := {
	"touch_mist": "裸手触碰白雾",
	"crouch": "俯身或蹲下",
	"turn_up_wick": "调大灯芯",
	"look_toward_shadow": "朝影源转头",
	"run": "急跑",
	"linger": "久停",
	"look_at_glass": "观察玻璃",
	"pass_reopened_door": "穿过那扇门",
	"go_forward": "继续前进",
	"check_watch": "核对怀表",
	"look_out_window": "透过窗户看外面",
	"analyze": "在异常区分析推导",
	"leave_without_replacement": "不补位就带走物品",
	"carry_drift_item_inside": "把漂流物带进主楼",
	"move_during_chime": "钟声中移动",
}

## Actions. Instant ones run at once and never compete; movement / posture ones compete and the
## lowest priority number wins (§5: 01 > 04 > H6 > 06 > 05 > 07 > 03 > 08).
const ACTIONS := {
	"douse_lantern": {"instant": true, "priority": 0, "zh": "盖灭提灯"},
	"lower_gaze": {"instant": true, "priority": 0, "zh": "压低视线"},
	"avert_gaze": {"instant": true, "priority": 0, "zh": "背窗遮眼"},
	"close_notes": {"instant": true, "priority": 0, "zh": "合上笔记"},
	"time_pendulum": {"instant": true, "priority": 0, "zh": "对表默数傅科摆"},
	"go_high": {"instant": false, "priority": 1, "zh": "前往高处"},
	"stand_adapt": {"instant": false, "priority": 2, "zh": "保持站立原地暗适应"},
	"brace_bearing_wall": {"instant": false, "priority": 3, "zh": "紧贴承重墙静立"},
	"leave_room": {"instant": false, "priority": 4, "zh": "退出当前房间"},
	"keep_pace_to_lamp": {"instant": false, "priority": 5, "zh": "保持步速走过下一处常明壁灯"},
	"detour": {"instant": false, "priority": 6, "zh": "改道绕行"},
	"retreat_numbered": {"instant": false, "priority": 7, "zh": "退回最近编号通道"},
	"retreat_clock_zone": {"instant": false, "priority": 8, "zh": "退回挂钟正常区或值班室"},
	"evacuate_before_chime": {"instant": false, "priority": 8, "zh": "整点前撤回正常区域"},
	"place_replacement": {"instant": false, "priority": 9, "zh": "放同档物件补位"},
	"push_drift_item_away": {"instant": false, "priority": 9, "zh": "用工具拨离漂流物"},
	"close_shutter": {"instant": false, "priority": 9, "zh": "拉下百叶窗"},
}

## Consequence slots (prologue caps everything at fainting, axiom IX).
const CONSEQUENCES := {
	"none": "无",
	"faint_reset": "昏迷并重置",
	"inhalation": "口鼻吸入累积",
	"layer_stirred": "扰动浓层",
	"cognitive_overload": "认知过载",
	"topology_lost": "困入拓扑循环",
	"memory_lock": "时间感锁死",
	"boundary_merge": "两侧叠合",
	"rearranged": "被整点重排",
	"cavity_collapse": "空腔坍缩",
	"clue_corruption": "线索污染",
	"death": "死亡",
}

const SCOPES := ["player", "contracted", "outsider"]

const ENV_OPS := ["<", "<=", ">", ">=", "==", "!="]

static func env_channels() -> Array:
	return ["phi", "grad_phi", "wind", "humidity", "temperature", "tide_height", "sea_fog", "g_eff",
		"time_rate", "glass_lag", "boundary_pressure", "presence", "wake"]

static func is_instant(action: String) -> bool:
	return bool(ACTIONS.get(action, {}).get("instant", false))

static func priority(action: String) -> int:
	return int(ACTIONS.get(action, {}).get("priority", 99))
