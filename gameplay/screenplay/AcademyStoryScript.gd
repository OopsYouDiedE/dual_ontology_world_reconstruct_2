extends RefCounted
class_name AcademyStoryScript
## THE story script of The Sleeping Academy (the story twin of AcademyRuleBook). Every line any
## character says or thinks in a story scene comes from SCRIPT below and nowhere else: hosts
## report triggers and object variables, StoryEngine picks the cue. Grammar: StoryDslCompiler.
## Source screenplay: docs/design/opening-0338-story.md (《沉睡学院》开局剧本).
##
## Reading a cue:  ON = what the player does or sees · WHEN = the object state it needs ·
## BY = who speaks · DO = what it changes · CALL = what the host acts out · ZH / EN = the line.
## Debug it in the editor: the 「剧情」 dock (addons/story_director) lists every cue below with
## why it can or cannot play under the state you set — or under the running game's state.

const Engine_ := preload("res://framework/story/StoryEngine.gd")

const SCRIPT := """
# ═══ 场景 ═══════════════════════════════════════════════════════════════════
SCENE public_hall 公共大厅 · 开局 | Public Hall · Opening
CLOCK 03:38 10
SCENE public_hall_after 公共大厅 · 首次出征归来 | Public Hall · After the first sortie
CLOCK 05:10 10
SCENE wake_room 值夜休息室 · 开局 | Night Watch Room · Opening
CLOCK 03:38 10
SCENE north_wing 北翼初探 · 第一章 | North Wing · Chapter 1
CLOCK 03:45 10

# ═══ 说话人 ═════════════════════════════════════════════════════════════════
SPEAKER opening_hint 操作提示 | Control hint
SPEAKER opening_letter 留给你的信 | Letter addressed to you
SPEAKER hale 霍铎 | Hale

# ═══ 物体与变量（宿主维护的标注“宿主”，其余只由本脚本 DO 改写）═══════════════════
OBJECT opening 值夜休息室序章 | Wake-room prologue
VAR opening.letter_held bool false 已收下信件
VAR opening.exit_ready bool false 信、怀表和提灯都已收下，门可以打开
VAR opening.room_locked bool false 宿主确认玩家离室，门已合拢并上锁
VAR opening.route_stage num 0 0..2 走廊进度：1 文具过道 · 2 值夜廊
VAR opening.rules_shared bool false 已把八条守则抄本递给霍铎读完
VAR opening.side_door_latched bool false 亲手扣紧 G-01S 侧门铜闩
VAR opening.g02_entered bool false 已踏入 G-02 无风库房
VAR opening.g02_cleared bool false 已完成首次异常（自救或霍铎出手按灯）
VAR opening.hale_entered_room bool false 玩家久留时霍铎主动进入休息室
VAR opening.g03_counterweight_ready bool false 与霍铎协同卸下配重
VAR opening.g03_safe bool false 两人抵达 G-03 二层安全高台
VAR opening.g03_rested bool false 在安全高台坐下休整
VAR opening.g03_crisis bool false 白雾越过下层栏杆并加速上涨
VAR opening.g03_evacuating bool false 已下令霍铎一起撤离
VAR opening.g03_hale_stopped bool false 已阻拦慌乱中试图穿过自开侧门的霍铎

OBJECT player 主角 | Protagonist
VAR player.awake_s num 0 宿主：交还控制后的自由活动秒数
VAR player.walk_s num 0 宿主：累计行走秒数
VAR player.left_wing bool false 宿主：走出了西侧廊屏风
VAR player.in_nave bool false 宿主：此刻站在中殿
VAR player.from_wake_room bool false 宿主：由序章 G-03 冲入公共大厅（避免失忆重演）
VAR player.amnesia bool false 意识到醒前记忆空白
VAR player.woozy bool false 察觉走路发飘发晃
VAR player.not_kidnapped bool false 已排除绑架
VAR player.knows_gravity bool false 认定重力异常（亲手测摆，或听霍铎讲过傅科摆）

OBJECT neighbor_bed 隔壁行军床 | Neighbouring cot
VAR neighbor_bed.touched bool false 摸过毯子的余温

OBJECT watch 机械怀表 | Pocket watch
VAR watch.held bool false 拿在手里
VAR watch.checked bool false 低头细看过表

OBJECT lamp 煤油提灯 | Kerosene lantern
VAR lamp.held bool false 拎在手里

OBJECT rules 守则抄本 | Rules copy
VAR rules.held bool false 带在身上
VAR rules.read bool false 翻开读过八条守则

OBJECT log 值班簿 | Watch log
VAR log.read bool false 读过末页

OBJECT north_gate 北翼门缝 | North Wing door
VAR north_gate.seen bool false 亲眼看过门缝白雾
VAR north_gate.mist num 1 1..3 白雾外扩档位（时变）
VAR north_gate.warned bool false 霍铎软提醒过带齐东西

OBJECT pendulum 傅科摆 | Foucault pendulum
VAR pendulum.seen bool false 走近观察过摆锤与外圈刻度（可持怀表自测）
VAR pendulum.timing bool false 宿主：三拍掐表进行中
VAR pendulum.timed bool false 亲手三拍掐准 8.1 秒
VAR pendulum.fails num 0 掐偏次数

OBJECT hale 霍铎 | Hale
VAR hale.met bool false 已照面
VAR hale.named bool false 他报过名字（之前字幕与名牌只称“那人”）
VAR hale.trust num 0 -1..1 关系：-1 戒备 · 0 务实 · 1 信任（常规台词只分 <0 戒备 / >=0 正常合作）
VAR hale.asked_name bool false 他反问过“你是谁”
VAR hale.offered_test bool false 他说过“不信可以自己测”（解锁三拍掐表）
VAR hale.called bool false 03:45 隔空招呼过
VAR hale.urged bool false 已提议一起去北门
VAR hale.lamp_nagged bool false 已提醒过去拿提灯

OBJECT tower 钟楼 | Clock tower
VAR tower.clicked bool false 03:54 听见预上弦
VAR tower.bell bool false 04:00 钟声敲过

ALIAS hale hale.named 那人 | The man

# ═══ 触发 ═══════════════════════════════════════════════════════════════════
TRIGGER event opening_wake 睁眼并交还角色控制
TRIGGER event opening_look_hint 前进提示退场、玩家可自由转动视角
TRIGGER event opening_interact_hint 桌面进入可交互距离且有未收下的物品
TRIGGER event opening_room_locked 玩家清空门扇范围、门确实锁闭
TRIGGER event opening_stationery_passage 离室后进入文具过道
TRIGGER event opening_service_gallery 走过过道的折角、进入值夜廊
TRIGGER event opening_hale_visible 廊端的霍铎进入可见视野
TRIGGER event opening_hale_enters_room 玩家收齐装备后久留，霍铎主动进门
TRIGGER interact opening_letter 成功收下桌面的信
TRIGGER interact opening_watch 成功拿起桌面的怀表
TRIGGER interact opening_lamp 成功拿起桌面的提灯
TRIGGER interact opening_exit 尝试打开休息室门
TRIGGER interact opening_hale_lantern 向廊下的人提灯示意
TRIGGER interact opening_hale_voice 在交谈距离轻声招呼
TRIGGER interact opening_hale_lead 请霍铎带到廊牌
TRIGGER interact opening_hale_hold 请霍铎留在壁灯下
TRIGGER interact opening_share_note 把八条守则抄本递给霍铎共读
TRIGGER interact shut_side_door 亲手推合 G-01S 侧门并扣上铜闩
TRIGGER interact opening_gallery_plate 亲眼核对 G-01 廊牌
TRIGGER event opening_hale_at_plate 两人在 G-01 汇合
TRIGGER event opening_g02_pocket 进入 G-02 无风气囊区
TRIGGER interact opening_g02_douse_self 玩家自己按 R 熄灯通过 G-02
TRIGGER event opening_g02_hale_save 霍铎按 shared rule 04 出手按熄玩家提灯
TRIGGER event opening_g03_brace_needed 配重太沉且尚未下令霍铎协同
TRIGGER event opening_g03_brace_arrival_needed 已下令霍铎但尚未站稳在对侧掣杆
TRIGGER interact opening_g03_brace_order 下令霍铎拉住对侧配重
TRIGGER interact g03_joint_release 与霍铎协同拉开 G-03 配重释放销
TRIGGER interact g03_climb_with_me 下令霍铎一起登上安全高台
TRIGGER event g03_safe_landing 两人抵达 G-03 二层安全高台
TRIGGER interact g03_rest_safe 在安全高台长凳坐下休整
TRIGGER event g03_flood_start 白雾加速上涨并撞开侧门
TRIGGER interact g03_run_with_me 命令霍铎一起撤离
TRIGGER event g03_rule_warning 心声提醒霍铎正走向自开的侧门
TRIGGER event g03_hale_panic_mistake 霍铎在慌乱中遗忘 07 企图穿过自开的 G-01S
TRIGGER interact g03_hale_stop 玩家喊停慌乱中的霍铎
TRIGGER interact g03_bypass_wheel 扳动绕行栈道终点手轮撑开公共大厅南闸
TRIGGER event prologue_reset_mist 地雾没过头顶，失败重置回 G-03 安全高台
TRIGGER event prologue_reset_shadow 玩家走进自开侧门后的异常，失败重置回 G-03 安全高台
TRIGGER event prologue_reset_rule07 霍铎穿过自开侧门，失败重置回 G-03 安全高台
TRIGGER event n01_enter 踏入 N-01 北翼门廊
TRIGGER event n01_foghorn N-01 海侧窗外传出远海汽笛声震
TRIGGER interact n01_drift_sweep 用工具将湿咸信件拨离主通道
TRIGGER event n02_cavity_open 取走重物后桌面空腔出现抽吸
TRIGGER event n02_ink_bleed 异常区强行翻看笔记推演
TRIGGER event n02_shadow_mistake 霍铎斜前方出现无主黑影且起意转头
TRIGGER interact n02_shadow_stop 玩家及时喊停无主黑影盲区中的霍铎
TRIGGER interact n02_floodgate_shut 在 N-02 泵阀间合上外海防水铁门
TRIGGER event n03_loop_detected 发现连续走廊一模一样
TRIGGER event n03_loop_escape 原路退回 N-02 并找到侧旁通道
TRIGGER event n03_clock_stop_pair 连续走过两间停在同一刻度的钟室
TRIGGER event n03_clock_watch_mistake 霍铎临近整点下意识想掏表
TRIGGER interact n03_clock_watch_stop 玩家出手按住霍铎怀表
TRIGGER interact n03_duty_complete N-03 归档总册并打开东宿舍门
TRIGGER event wake 睁眼坐起（开场 2.5 秒后交还控制）
TRIGGER event scene_loaded 场景载入完成
TRIGGER event timing_success 三拍均掐准
TRIGGER event timing_fail 某一拍按早或按晚
TRIGGER event door_try 推北翼门
TRIGGER enter left_wing 走出西侧廊屏风
TRIGGER enter nave 走进中殿（傅科摆周围）
TRIGGER gaze vault 抬头望拱顶
TRIGGER gaze high_window 望向高窗
TRIGGER gaze vault_pivot 在摆下仰望悬点
TRIGGER gaze beds 侧廊的空床
TRIGGER gaze neighbor_bed 隔壁那张床
TRIGGER gaze stool 床头柜（怀表与提灯都还没拿）
TRIGGER gaze lamp 煤油提灯
TRIGGER gaze rules 床头的守则抄本
TRIGGER gaze desk 值班书案
TRIGGER gaze refectory 东侧廊食堂的长桌
TRIGGER gaze north_gate 北翼门缝
TRIGGER gaze pendulum_far 从侧廊远望傅科摆
TRIGGER gaze pendulum 走近看摆与外圈刻度
TRIGGER interact neighbor_bed 摸隔壁床铺
TRIGGER interact watch 拿起怀表
TRIGGER interact watch_check 低头看表（T）
TRIGGER interact lamp 拎起提灯
TRIGGER interact rules 翻开抄本
TRIGGER interact log 翻值班簿末页
TRIGGER interact north_gate 靠近查看门缝
TRIGGER interact pendulum 在摆旁按交互（掐表）
TRIGGER interact hale 走近霍铎
TRIGGER choice hale 对霍铎说的话

# ═══ 宿主动作 ═══════════════════════════════════════════════════════════════
HOOK hale_stand 霍铎合上怀表盖，站起身打量主角
HOOK hale_wave 霍铎起身抬手示意别急，目光扫过主角空着的手
HOOK hale_step 霍铎收起怀表起身迈出两步
HOOK hale_look_up 霍铎抬头听一瞬，下意识低头看表
HOOK hale_block_door 霍铎伸手拦在门框前（本次不开门）
HOOK hale_join 霍铎跟上主角
HOOK start_timing 进入三拍掐表
HOOK open_handbook 收起抄本并可在手册里翻看
HOOK open_north_door 推开北翼门（出征）
HOOK mist_spread 门缝白雾外扩半步（仍低于鞋面）
HOOK tower_click 远处高处齿轮预上弦“咔嗒”
HOOK bell_toll 远处青铜钟敲四下
HOOK dust_fall 拱顶震落几粒灰尘

# ═══════════════════════════════════════════════════════════════════════════
IN wake_room

CUE opening_hint_move
ON event opening_wake
BY opening_hint
ZH 按 W 前进
EN Press W to move forward

CUE opening_hint_look
ON event opening_look_hint
WHEN seen.opening_hint_move AND not opening.exit_ready
BY opening_hint
ZH 移动鼠标转动视角
EN Move the mouse to look around

CUE opening_hint_interact
ON event opening_interact_hint
WHEN seen.opening_hint_move AND not opening.exit_ready
BY opening_hint
ZH 按 E 互动
EN Press E to interact

# Silent pickup state survives presentation/pacing changes to the associated text.
CUE opening_letter_collect
ON interact opening_letter
WHEN not opening.letter_held
DO opening.letter_held = true, rules.held = true

CUE opening_watch_collect
ON interact opening_watch
WHEN not watch.held
DO watch.held = true, player.amnesia = true

CUE opening_lamp_collect
ON interact opening_lamp
WHEN not lamp.held
DO lamp.held = true

CUE opening_pack_complete
ON after opening_letter_collect | after opening_watch_collect | after opening_lamp_collect
WHEN opening.letter_held AND watch.held AND lamp.held
DO opening.exit_ready = true

CUE opening_letter_read
ON after opening_letter_collect
BY opening_letter
ZH 醒来后，把这封信、怀表和提灯都带上。值夜廊里会有人等你；见到他，就一起沿地上的黄铜条去大厅。——夜班门房
EN When you wake, take this letter, the watch, and the lantern with you. Someone will be waiting in the night gallery; join them and follow the brass strip to the hall. — The Night Porter

CUE opening_watch_take
ON after opening_watch_collect
BY thought
ZH 表还在走。昨晚我是怎么到这儿来的？一点也想不起来。
EN The watch is still ticking. How did I get here last night? It's a blank.

CUE opening_lamp_take
ON after opening_lamp_collect
BY thought
ZH 灯罩是暖的。有人刚点过灯。
EN The glass is warm. Someone lit this recently.

CUE opening_exit_missing_letter
ON interact opening_exit
WHEN not opening.letter_held AND watch.held AND lamp.held
PRIORITY 10
REPEAT
COOLDOWN 4
BY thought
ZH 信还在桌上。我得带上它。
EN The letter's still on the desk. I'd better take it.

CUE opening_exit_missing_watch
ON interact opening_exit
WHEN opening.letter_held AND not watch.held AND lamp.held
PRIORITY 10
REPEAT
COOLDOWN 4
BY thought
ZH 怀表还在桌上。我得带上它。
EN The watch is still on the desk. I'd better take it.

CUE opening_exit_missing_lamp
ON interact opening_exit
WHEN opening.letter_held AND watch.held AND not lamp.held
PRIORITY 10
REPEAT
COOLDOWN 4
BY thought
ZH 提灯还在桌上。过道里可能用得上。
EN The lantern's still on the desk. I might need it out there.

CUE opening_exit_missing_kit
ON interact opening_exit
WHEN not opening.exit_ready AND any(not opening.letter_held | not watch.held) AND any(not opening.letter_held | not lamp.held) AND any(not watch.held | not lamp.held)
REPEAT
COOLDOWN 4
BY thought
ZH 先回桌边。信、怀表、提灯，都得带上。
EN Back to the desk first. The letter, the watch, and the lantern all come with me.

CUE opening_lock_state
ON event opening_room_locked
WHEN opening.exit_ready
DO opening.room_locked = true

CUE opening_lock_heard
ON after opening_lock_state
BY thought
ZH 身后咔哒一声。门锁上了。
EN A click behind me. The door's locked.

CUE opening_route_stationery
ON event opening_stationery_passage
WHEN opening.room_locked AND opening.route_stage == 0
DO opening.route_stage = 1

CUE opening_route_gallery
ON event opening_service_gallery
WHEN opening.room_locked AND opening.route_stage < 2
DO opening.route_stage = 2

CUE opening_hale_signal
ON event opening_hale_visible
WHEN opening.room_locked AND not hale.met
BY thought
ZH 壁灯下的人抬了抬手。我可以走近些，亮灯示意，或者轻声招呼。
EN The figure by the lamp raises a hand. I can get closer and show my light, or call softly.

CUE opening_hale_enters_room
ON event opening_hale_enters_room
WHEN opening.exit_ready AND not opening.room_locked AND not hale.met
DO opening.hale_entered_room = true, hale.met = true, hale.named = true
BY hale
ZH 你一直没出来，我只好自己进来了。我也收到一张纸，上面说会在这里遇见队友——所以我一路找到这间休息室。
EN You never came out, so I let myself in. I got a sheet too. It says I would meet my partner here—so I followed it to this rest room.

CUE opening_hale_answer_light
ON interact opening_hale_lantern
WHEN opening.room_locked AND not hale.met
BY hale
ZH 看见你的灯了。这边。
EN I see your light. Over here.

CUE opening_hale_answer_voice
ON interact opening_hale_voice
WHEN opening.room_locked AND not hale.met
BY hale
ZH 我听见了。我就在壁灯下面。
EN I heard you. I'm under the wall lamp.

CUE opening_hale_meet
ON after opening_hale_answer_light | after opening_hale_answer_voice
WHEN opening.room_locked AND not hale.met
DO hale.met = true, hale.named = true
BY hale
ZH 我叫霍铎。我也收到一张纸，上面说会在这条廊里遇见队友，所以我过来找你。大厅前有块 G-01 廊牌——你想让我带路，还是你先去核对？
EN I'm Hale. I got a sheet too. It said I'd meet my partner in this gallery, so I came looking for you. There's a G-01 plate before the hall—shall I lead, or do you want to check it first?

CUE opening_hale_lead
ON interact opening_hale_lead
BY hale
ZH 跟上。我沿墙走，到了廊牌旁就停。
EN Follow me. I'll keep to the wall and stop at the plate.

CUE opening_hale_hold
ON interact opening_hale_hold
BY hale
ZH 我留在壁灯下。你核对廊牌，我再过来。
EN I'll hold at the lamp. Check the plate, then I'll join you.

CUE opening_plate_confirm
ON interact opening_gallery_plate
BY thought
ZH G-01，值夜廊。记住这个编号，前面就是大厅。
EN G-01, Night Gallery. Remember that number. The hall is ahead.

CUE opening_hale_at_plate
ON event opening_hale_at_plate
BY hale
ZH G-01。我也看见了。记住，刚才那扇带弹簧铜闩的侧门绝不该自己弹开——往东边的无风库房走吧。
EN G-01. I see it too. Keep in mind that brass-latched side door must never spring open by itself—head east toward the windless storeroom.

CUE opening_share_note_hale
ON interact opening_share_note
WHEN not opening.rules_shared
DO opening.rules_shared = true
BY hale
ZH 八条？连背面也有……雾过鞋面上高处、无风灯发白要熄、铜门闩不会自开、双停钟别看怀表。行，我都记下了。
EN Eight rules—four more on the back... mist above shoes means go high, douse a pale still flame, latches never open by themselves, and don't check a watch between two stopped clocks. Got it—I've memorized them.

CUE opening_hale_leave_together
ON after opening_share_note_hale
WHEN opening.hale_entered_room
BY hale
ZH 那就一起走。门开着，我先跟着你。
EN Then we go together. The door's open—I'll follow you.

CUE opening_shut_side_door
ON interact shut_side_door
WHEN not opening.side_door_latched
DO opening.side_door_latched = true
BY thought
ZH 门闩弹回槽底，咔嚓咬死了。带防风弹簧，绝不会自己弹开。
EN The bolt snapped home into the strike plate. Sprung against draughts—it won't swing open on its own.

CUE opening_g02_entered
ON event opening_g02_pocket
WHEN not opening.g02_entered
DO opening.g02_entered = true
BY thought
ZH 四面都没窗，半点风也没有……我手里提灯的火苗怎么变白还歪向一边？
EN No windows, not a breath of air... why did my lantern flame turn pale and lean sideways?

CUE opening_g02_douse_self
ON interact opening_g02_douse_self
WHEN not opening.g02_cleared
DO opening.g02_cleared = true
BY hale
ZH 对，按住盖熄就对了！纸上第四条真没写虚。走，站直慢退过去。
EN Right—smothering it was the call! That fourth rule on your sheet isn't a joke. Stay upright and ease on through.

CUE opening_g02_hale_save
ON event opening_g02_hale_save
WHEN not opening.g02_cleared
DO opening.g02_cleared = true
BY hale
ZH 别盯着看也别调灯芯！——按你纸上写的那样，先盖熄再缓步走过去。
EN Don't stare and don't crank the wick! —Just like your sheet said, smother it first and walk out steady.

CUE opening_g03_brace_needed
ON event opening_g03_brace_needed
WHEN opening.g02_cleared AND not opening.g03_counterweight_ready
BY thought
ZH 配重太沉了——先按 Q 让霍铎拉住对侧掣杆！
EN Too heavy alone—press Q and tell Hale to brace the counterweight first!

CUE opening_g03_brace_arrival_needed
ON event opening_g03_brace_arrival_needed
WHEN opening.g02_cleared AND not opening.g03_counterweight_ready
BY thought
ZH 霍铎还没站稳。等他抓住对侧掣杆再拔释放销。
EN Hale isn't braced yet. Wait for him to take the opposite lever.

CUE opening_g03_brace_order
ON interact opening_g03_brace_order
WHEN opening.g02_cleared AND not opening.g03_counterweight_ready
BY hale
ZH 我稳住这边的配重！你拉掉释放销！
EN Holding this counterweight—pull the release pin!

CUE opening_g03_crisis_start
ON interact g03_joint_release
WHEN not opening.g03_counterweight_ready
DO opening.g03_counterweight_ready = true
BY hale
ZH 配重到位了！上头二层有个安全台，先下令让我跟你上去喘口气。
EN Counterweight's seated! There's a safe landing on the upper gallery—order me up with you and we can catch our breath.

CUE opening_g03_climb_with_me
ON interact g03_climb_with_me
WHEN opening.g03_counterweight_ready AND not opening.g03_safe
BY hale
ZH 收到。你走前面，我贴着楼梯跟。
EN Got it. Go ahead—I'll stay right behind you on the stairs.

CUE opening_g03_safe_landing
ON event g03_safe_landing
WHEN opening.g03_counterweight_ready AND not opening.g03_safe
DO opening.g03_safe = true
BY thought
ZH 二层高台暂时安全。雾还没越过栏杆，先让霍铎坐下歇口气。
EN The upper landing is safe for now. The mist hasn't crossed the rail yet—let Hale sit and catch his breath.

CUE opening_g03_safe_rest
ON interact g03_rest_safe
WHEN opening.g03_safe AND not opening.g03_crisis
DO opening.g03_rested = true
BY hale
ZH 刚才那一下配合得漂亮。长凳下面还有半盒冷蜂蜜饼干——先垫两口，我替你盯着雾线。
EN That was a clean piece of teamwork. There's half a tin of cold honey biscuits under the bench—eat something. I'll watch the mist line.

CUE opening_g03_flood_start
ON event g03_flood_start
WHEN opening.g03_safe AND not opening.g03_crisis
DO opening.g03_crisis = true
BY thought
ZH 白雾正从栏杆外一层层漫上来，侧门也被顶开了。霍铎还在长凳边——先让他跟我一起撤。
EN The white mist is climbing past the rail, and the side door has forced itself open. Hale is still by the bench—get him moving with me.

CUE opening_g03_run_with_me
ON interact g03_run_with_me
WHEN opening.g03_crisis AND not opening.g03_hale_stopped
DO opening.g03_evacuating = true
BY hale
ZH 跟你跑！别回头！
EN Right with you—don't look back!

CUE opening_g03_rule_warning
ON event g03_rule_warning
WHEN opening.g03_crisis AND opening.g03_evacuating AND not opening.g03_hale_stopped
BY thought
ZH 霍铎正盯着那扇自己弹开的门。守则第七条：铜门闩不会自己开。叫住他。
EN Hale is staring at the door that opened itself. Rule seven: a brass latch never opens on its own. Stop him.

CUE opening_g03_hale_panic_mistake
ON event g03_hale_panic_mistake
WHEN opening.g03_crisis AND opening.g03_evacuating AND not opening.g03_hale_stopped
BY hale
ZH 没时间绕远栈道了！这扇侧门刚才本来就没闩好吧？从这儿直接近道穿过——
EN No time for the outer catwalk! That side door must've never caught properly—it's shorter right through here—

CUE opening_g03_hale_stop
ON interact g03_hale_stop
WHEN opening.g03_crisis AND opening.g03_evacuating AND not opening.g03_hale_stopped
DO opening.g03_hale_stopped = true
BY hale
ZH ……门是自己弹开的。我又把守则忘了。谢了——走栈道扳总轮，先把雾挡在门后！
EN ...The door opened itself. I forgot the rule again. Thanks—get to the catwalk wheel and shut the mist behind us!

CUE opening_g03_bypass_wheel
ON interact g03_bypass_wheel
WHEN opening.g03_crisis AND opening.g03_hale_stopped
BY hale
ZH 门撑开了！先进去——把白雾和那扇侧门全留在身后！
EN Gate's up! Get through—leave the mist and that side door behind us!

CUE opening_prologue_reset_mist
ON event prologue_reset_mist
PRIORITY 20
REPEAT
BY thought
ZH 白雾已漫过胸口，视野沉进水里……退回 G-03 排查点，把撤离路线重新走一遍。
EN The white mist is over your chest and the room sinks out of sight... Return to the G-03 checkpoint and read the evacuation route again.

CUE opening_prologue_reset_shadow
ON event prologue_reset_shadow
PRIORITY 20
REPEAT
BY thought
ZH 那道人影就在自开的侧门后。意识一黑——回到 G-03 排查点，先确认侧门和霍铎的位置。
EN The figure is behind the self-opened side door. Everything goes dark—return to the G-03 checkpoint and check the door and Hale first.

CUE opening_prologue_reset_rule07
ON event prologue_reset_rule07
PRIORITY 20
REPEAT
BY thought
ZH 霍铎踏进了自开的侧门，雾色从门缝里涌上来……回到 G-03 排查点，重来一次。
EN Hale stepped through the self-opened side door and mist pours from the gap... Return to the G-03 checkpoint and try again.

IN public_hall
# ── 二、序幕：苏醒与异常体感 ────────────────────────────────────────────────

CUE wake_where
ON event wake
BY thought
ZH ……我在哪？
EN ...Where am I?

CUE wake_memory
ON tick
WHEN any(player.awake_s >= 4.5 | rules.read | hale.asked_name) AND not player.amnesia
BY thought
DO player.amnesia = true
NOTE 自由活动约四五秒后；翻过抄本或被霍铎反问“你是谁”则提前
ZH 我昨晚……睡在哪来着？……想不起来。
EN Where did I sleep last night...? I can't remember.

CUE wake_woozy
ON tick
WHEN player.walk_s >= 6 AND not player.knows_gravity
BY thought
DO player.woozy = true
NOTE 大厅等效重力偏低且略带水平倾角，内耳先于理智察觉
ZH 我昨晚是喝酒喝多了吗？为什么感觉身体轻飘飘，还晃晃悠悠？
EN Did I drink too much last night? Why do I feel so light, and so unsteady on my feet?

# ── 三-1 西侧廊的行军床与空床 ────────────────────────────────────────────────

CUE beds_alone
ON gaze beds
WHEN not hale.met AND not player.left_wing
BY thought
ZH 不止一张床。可整间大厅安静得像只剩我一个人。
EN More than one bed. Yet the whole hall is so quiet it's as if I'm the only one here.

CUE refectory_glance
ON gaze refectory
BY thought
NOTE 东侧廊尽头的回报：走到这里不白走一趟
ZH 长桌上碗碟摆得整整齐齐，炉膛里还有余烬……可这一侧也一个人都没有。
EN Bowls laid out neatly on the long table, embers still in the hearth... and not a soul on this side either.

CUE neighbor_warm_after_prologue
ON gaze neighbor_bed | interact neighbor_bed
WHEN player.from_wake_room
PRIORITY 1
BY thought
ZH 床毯被匆忙掀开着，柜里还留着几卷备用绷带和一盒火柴——凌晨三点后这里的值守人员曾经集体撤离过。
EN Blankets thrown back in a hurry, spare bandages and matches left in the cabinet—the watch crew evacuated from here after 03:00.

CUE neighbor_warm
ON interact neighbor_bed
WHEN not hale.met AND not player.from_wake_room
BY thought
DO neighbor_bed.touched = true
ZH 隔壁那张床的毯子掀开了，手背碰上去还有一点余温。有人刚起不久。
EN The blanket on the next cot is thrown back, and it's still a little warm against my hand. Someone got up not long ago.

CUE neighbor_was_hale
ON gaze neighbor_bed | interact neighbor_bed
WHEN hale.met AND not player.from_wake_room
BY thought
ZH 原来刚才睡在隔壁的是他。醒得比我早几分钟。
EN So he was the one sleeping in the next cot. He woke a few minutes before me.

# ── 三-2 哥特肋拱与尖顶彩窗 ──────────────────────────────────────────────────

CUE vault_church
ON gaze vault | enter left_wing
BY thought
ZH 石拱、高窗……看起来像一座教堂。可哪有教堂在侧廊摆着一排床？
EN Stone arches, tall windows... it looks like a church. But what church keeps a row of beds in its side aisle?

CUE window_dark
ON gaze high_window
WHEN player.amnesia
PRIORITY -1
BY thought
ZH 窗外全黑，看不清外面是街区还是山坡。窗框关得很死，没有破口。
EN It's pitch black outside; I can't tell whether it's streets or a hillside. The frames are shut tight, not a crack in them.

CUE vault_pivot
ON gaze vault_pivot
WHEN pendulum.timed
BY thought
ZH 十余米高的拱顶正中悬着钢索，底下那根摆连着如此沉重的黄铜摆锤——能把这种尺度做进大厅的，绝不是普通教堂。
EN A steel cable hangs from the crown of a vault more than ten metres up, carrying a brass bob that heavy—no ordinary church builds something of this scale into its hall.

# ── 三-3 床头柜上的机械怀表 ─────────────────────────────────────────────────

CUE stool_not_kidnapped
ON gaze stool
WHEN not watch.held AND not lamp.held AND not player.not_kidnapped
BY thought
DO player.not_kidnapped = true
ZH 怀表和提灯都规规矩矩放在手边，不像是绑架。
EN The watch and the lantern were set neatly within reach. This doesn't look like a kidnapping.

CUE watch_take
ON interact watch
WHEN not watch.held
BY thought
DO watch.held = true
ZH {clock_zh}，怀表正常工作，上弦很足，像是不久前才有人上过发条。
EN {clock_en}, and the watch is running, wound tight—as if someone wound it not long ago.

CUE watch_take_blank
ON interact watch
WHEN not watch.held AND not player.amnesia
PRIORITY 1
BY thought
DO watch.held = true, player.amnesia = true
NOTE 抢在“记忆空白”那句之前拿表（速通一直按 E，被动台词排不上）：看表时顺带意识到失忆
ZH {clock_zh}，表还在走，上弦很足，像是不久前有人上过发条……可我昨晚睡在哪来着？想不起来。
EN {clock_en}, and the watch is still running, freshly wound... but where did I sleep last night? I can't remember.

CUE watch_check
ON interact watch_check
WHEN watch.held AND not watch.checked
BY thought
DO watch.checked = true
ZH 秒针一格一格地走，{clock_zh}。
EN The second hand ticks along evenly; {clock_en}.

CUE watch_check_again
ON interact watch_check
WHEN watch.held AND watch.checked
BY thought
ZH {clock_zh}。
EN {clock_en}.

# ── 三-4 床头的煤油提灯 ──────────────────────────────────────────────────────

CUE lamp_far
ON gaze lamp
WHEN not lamp.held AND not rules.read
BY thought
ZH 铁笼煤油灯，玻璃罩擦得很干净，油壶还是满的。
EN An iron-caged kerosene lantern. The glass is wiped clean and the oil tank is full.

CUE lamp_take_calm
ON interact lamp
WHEN not lamp.held AND player.not_kidnapped
BY thought
DO lamp.held = true
ZH 火焰暖黄，直直往上烧，灯罩里没有晃风。
EN The flame is warm yellow and burns straight up. No draught stirs inside the glass.

CUE lamp_take_reason
ON interact lamp
WHEN not lamp.held AND not player.not_kidnapped
BY thought
DO lamp.held = true, player.not_kidnapped = true
ZH 火焰暖黄，直直往上烧，油壶也是满的。有人特意把灯备好留在我床边，应该不是来绑架我的。
EN The flame is warm yellow and burns straight up, and the tank is full. Someone set this lamp ready by my bed on purpose—probably not a kidnapper.

CUE lamp_rule
ON gaze lamp
WHEN rules.read
BY thought
ZH 守则上说，正常燃烧就是暖黄、垂直向上。看来这盏灯不只是用来照路的。
EN The rules say a normal flame is warm yellow and stands straight up. So this lamp isn't only for lighting the way.

# ── 三-5 床头的《守则抄本》 ──────────────────────────────────────────────────

CUE rules_glance
ON gaze rules
WHEN not rules.read
BY thought
ZH 一本线装薄册，边角磨得发毛，翻开过很多次。
EN A thin thread-bound booklet, its corners worn soft. It's been opened many times.

CUE rules_open
ON interact rules
WHEN not rules.read
BY thought
DO rules.held = true, rules.read = true
CALL open_handbook
ZH 床头这本薄册子没有署名，只有八条守则……语气冷得像安全操作规程。是谁写上去的呢？
EN This booklet from my bedside has no signature, just eight rules... as cold as a safety procedure. Who wrote them?

CUE rules_reopen
ON interact rules
WHEN rules.read
REPEAT
CALL open_handbook

# ── 三-6 值班书案与三点整的值班簿 ────────────────────────────────────────────

CUE desk_glance
ON gaze desk
WHEN not log.read
BY thought
ZH 读经台样式的书案，上面摊着一本值班簿，墨迹早就干了。
EN A lectern-style desk with a watch log lying open on it. The ink dried long ago.

CUE log_read
ON interact log
WHEN not player.knows_gravity
BY thought
DO log.read = true
ZH 三点：公共大厅例行巡检，全院高精度仪器完好，门窗及建筑结构无外力损毁。
EN 3:00 — Routine inspection of the Public Hall. All precision instruments intact. No external damage to doors, windows or structure.

CUE log_since
ON interact log
WHEN player.knows_gravity AND time < 04:00
PRIORITY 1
BY thought
DO log.read = true
ZH 值班簿最后一条：三点整巡检，一切正常。现在才{hm_zh}——变化就出在这之后。
EN At three sharp the inspection found nothing wrong, and it's only {hm_en} now. Whatever changed, changed in the time since.

CUE log_since_hour
ON interact log
WHEN player.knows_gravity AND time >= 04:00
PRIORITY 1
BY thought
DO log.read = true
ZH 值班簿最后一条：三点整巡检，一切正常。现在已经{hm_zh}了——变化就出在这一个小时里。
EN At three sharp the inspection found nothing wrong, and it's already {hm_en}. Whatever changed, changed within this past hour.

# ── 三-7 北翼厚木门底缝与贴地白雾 ────────────────────────────────────────────

CUE gate_first
ON gaze north_gate | interact north_gate
WHEN not rules.read AND not north_gate.seen
BY thought
DO north_gate.seen = true
ZH 门缝底下正往里渗一层贴着石板飘的白雾，带着股湿咸的海风味。其他门窗倒都干干净净的。
EN A layer of white mist is seeping in under the door, drifting along the flagstones, with a damp, salty sea-wind smell. Every other door and window is perfectly clean.

CUE gate_rule
ON interact north_gate
WHEN rules.read AND not player.knows_gravity
BY thought
DO north_gate.seen = true
ZH 贴地白雾，还带股湿咸的海风味……抄本第一条写着不要裸手碰、不要俯身靠近。现在还没漫过鞋面，但明显是从北翼门后漏进来的。
EN Floor mist, with a damp, salty sea-wind smell... the copy's first rule says don't touch it bare-handed, don't bend down to it. It's not over my shoes yet, but it's clearly leaking in from behind the North Wing door.

CUE gate_only_exit
ON interact north_gate
WHEN player.knows_gravity
BY thought
DO north_gate.seen = true
NOTE 不强行把白雾和重力异常归因到一起
ZH 门缝底下渗进来一层贴地的白雾。雾和重力，按理扯不上关系……可其余门窗都封死了，能走出去的只有这扇。
EN A layer of mist is creeping in under the door. Mist and gravity shouldn't have anything to do with each other... but every other door and window is sealed. This is the only way out.

# ── 三-8 中央大厅的傅科摆 ────────────────────────────────────────────────────

CUE pendulum_far
ON gaze pendulum_far
WHEN player.left_wing AND not hale.met
BY thought
ZH 大厅正中挂着一具极长的黄铜傅科摆，旁边已经蹲着一个人，正低头盯着怀表和地面。
EN A very long brass Foucault pendulum hangs in the middle of the hall, and someone is already crouched beside it, eyes on a pocket watch and the floor.

CUE pendulum_close
ON gaze pendulum | interact pendulum
WHEN not hale.offered_test AND not pendulum.timed
BY thought
DO pendulum.seen = true
ZH 钢索笔直，铜锤光洁，外圈二十四根铜柱倒了两根……摆锤过底时好像绕开了正中的铜钉？先问问旁边的人在看什么。
EN The cable is straight, the bob polished, and two of the twenty-four brass pegs round the ring are down... does the bob skirt the centre pin as it passes the bottom? I should ask whoever's beside it what they're looking at.

CUE pendulum_need_watch
ON interact pendulum
WHEN any(hale.offered_test | pendulum.seen) AND not watch.held
REPEAT
BY thought
ZH 光靠默数太粗糙了，得把床头那块怀表拿过来自己掐一下。
EN Counting in my head is too rough. I need the watch from my bedside to time it myself.

CUE pendulum_start_timing
ON interact pendulum
WHEN any(hale.offered_test | pendulum.seen) AND watch.held AND not pendulum.timing
REPEAT
DO pendulum.timing = true
CALL start_timing
NOTE 盯住摆锤落到最低点掠过中心铜钉的一瞬按键：起表 → 半圈 4.05 秒 → 回摆收表 8.1 秒

CUE pendulum_after
ON gaze pendulum
WHEN pendulum.timed
BY thought
ZH 钢索和摆锤都完好无损，不是摆坏了。
EN The cable and bob are undamaged. It isn't that the pendulum is broken.

# ── 四-1 初次照面的两种开场 ──────────────────────────────────────────────────

CUE hale_greet_kit
ON enter nave | interact hale
WHEN not hale.met AND not hale.called AND any(watch.held | rules.held)
BY hale
DO hale.met = true
CALL hale_stand
ZH 刚醒？我本来打算测完这一圈，就过去那边床铺看看。
EN Just woke up? I meant to go and check the cots once I'd timed this round.

CUE hale_greet_empty
ON enter nave | interact hale
WHEN not hale.met AND not hale.called AND not watch.held AND not rules.held
BY hale
DO hale.met = true
CALL hale_wave
ZH 醒了？……你床头还有东西，不拿上吗？
EN You're up? ...There's still stuff at your bedside. Not taking it?

CUE hale_greet_kit_late
ON enter nave | interact hale
WHEN not hale.met AND hale.called AND any(watch.held | rules.held)
BY hale
DO hale.met = true
CALL hale_stand
ZH 总算过来了。刚才喊你没动静，还以为你没醒透。
EN There you are. You didn't answer when I called—I thought you weren't properly awake.

CUE hale_greet_empty_late
ON enter nave | interact hale
WHEN not hale.met AND hale.called AND not watch.held AND not rules.held
BY hale
DO hale.met = true
CALL hale_wave
ZH 总算过来了。……你床头还有东西，不拿上吗？
EN There you are. ...There's still stuff at your bedside. Not taking it?

CUE greet_after_ignored_call
ON after hale_greet_kit | after hale_greet_empty | after hale_greet_kit_late | after hale_greet_empty_late
WHEN hale.called AND time >= 03:50
DO hale.trust -= 1
NOTE 03:45 隔空招呼后又拖了五分钟以上才过来：关系从务实降到戒备

# ── 四-2 玩家的首轮回应 ──────────────────────────────────────────────────────

CUE ask_who
ON choice hale
WHEN hale.met AND not hale.named
CHOICE 问他是谁 | Ask who he is
BY player
NOTE 中性提问，不影响关系；他报过名字后这一项收起
ZH 你是谁？你也是在这儿醒过来的？
EN Who are you? Did you wake up in here too?

CUE ask_who_wary
ON after ask_who
WHEN hale.trust < 0
BY hale
DO hale.asked_name = true, hale.named = true
ZH ……霍铎。
EN ...Hale.

CUE ask_who_plain
ON after ask_who
WHEN hale.trust >= 0
BY hale
DO hale.asked_name = true, hale.named = true
ZH 霍铎。我也是在这儿醒的，怎么来的想不起来。
EN Hale. I woke up here too, and I can't remember how I came.

CUE ask_kidnap
ON choice hale
WHEN hale.met AND not hale.named AND not player.not_kidnapped
CHOICE 质问是不是他把你弄来的 | Accuse him of bringing you here
BY player
NOTE 敌意质问，单独一项：只有还没排除绑架时才会这么问，问了关系降一档
DO hale.trust -= 1
ZH 这地方是哪？是不是你把我弄进来的？
EN Where is this place? Did you bring me here?

CUE ask_kidnap_wary
ON after ask_kidnap
WHEN hale.trust < 0
BY hale
DO hale.asked_name = true
ZH 不要用绑匪的眼神看我。
EN Don't look at me like I'm a kidnapper.

CUE ask_kidnap_calm
ON after ask_kidnap
WHEN hale.trust >= 0
BY hale
DO hale.named = true, hale.asked_name = true
ZH 霍铎。这个地方我也不知道，不过显然，把我们弄进来的，肯定不是你或者我。
EN Hale. I don't know this place either—but clearly, whoever brought us here, it wasn't you or me.

CUE ask_what
ON choice hale
WHEN hale.met AND not player.knows_gravity
NOTE 他已经讲过摆（或在门口交代过）后收起
CHOICE 问他在看什么 | Ask what he was looking at
BY player
ZH 你在看什么？
EN What are you looking at?

CUE ask_what_wary
ON after ask_what
WHEN hale.trust < 0
BY hale
DO hale.offered_test = true, player.knows_gravity = true
ZH 看这根摆——铭牌写七秒上下，现在慢多了。不信你自己拿表掐。
EN This pendulum. The plate says seven seconds or so, and it's far slower now. Don't believe me? Time it yourself.

CUE ask_what_plain_named
ON after ask_what
WHEN hale.trust >= 0 AND hale.named
BY hale
DO hale.offered_test = true, player.knows_gravity = true
NOTE 已报过名字就不再自我介绍
ZH 你注意到了吗？这根傅科摆绕开了中央，而且比正常慢。
EN Have you noticed? This Foucault pendulum misses the centre, and it's slower than it should be.

CUE ask_what_plain
ON after ask_what
WHEN hale.trust >= 0 AND not hale.named
BY hale
DO hale.offered_test = true, player.knows_gravity = true, hale.named = true
ZH 我叫霍铎。你注意到了吗？这根傅科摆绕开了中央，而且比正常慢。
EN I'm Hale. Have you noticed? This Foucault pendulum misses the centre, and it's slower than it should be.

CUE ask_what_plain_more
ON after ask_what_plain | after ask_what_plain_named
BY hale
ZH 铭牌上写周期七秒上下。不信的话，拿你的表自己测一下。
EN The plate says seven seconds or so. If you doubt me, time it with your own watch.

CUE tell_woozy
ON choice hale
WHEN hale.met AND player.woozy AND not player.knows_gravity AND not pendulum.timed
NOTE 亲手掐过摆、或霍铎已讲明重力异常之后不必再说（否则认知倒退）
CHOICE 说起走路发飘 | Mention feeling light on your feet
BY player
ZH 我刚才走过来感觉身体轻飘飘的、有点发晃，还以为是宿醉。
EN Walking over just now I felt light and a bit unsteady. I thought it was a hangover.

CUE tell_woozy_wary
ON after tell_woozy
WHEN hale.trust < 0
BY hale
DO hale.trust += 1, player.knows_gravity = true
ZH 应该是引力变低了。
EN Gravity's probably lower.

CUE tell_woozy_plain
ON after tell_woozy
WHEN hale.trust >= 0
BY hale
DO hale.trust += 1, player.knows_gravity = true
ZH 我就知道不是我一个人犯晕。我猜，应该是房间的引力变低了。
EN I knew I wasn't the only one feeling dizzy. My guess is the gravity in this room has dropped.

CUE tell_mist
ON choice hale
WHEN hale.met AND north_gate.seen
CHOICE 说起北门的白雾 | Mention the mist at the north door
BY player
ZH 北边那扇门底下在渗白雾，你看见没有？一股海盐味。
EN There's mist seeping under the north door—did you see? It smells of sea salt.

CUE tell_mist_reply
ON after tell_mist
BY hale
DO hale.trust += 1
NOTE 两档一致：他同样不知身在何处
ZH 奇怪了，这地方难道在海边？可窗户是黑的，也没法判断啊。
EN Strange. Is this place by the sea? But the windows are black—there's no way to tell.

# ── 五、傅科摆三拍掐表验证 ──────────────────────────────────────────────────

CUE timing_done
ON event timing_success
WHEN not pendulum.timed
BY thought
DO pendulum.timed = true, pendulum.timing = false, player.knows_gravity = true
ZH 八秒一，比铭牌上的七秒上下慢了一截，三拍也都没过中心铜钉。刚才轻飘飘的不是宿醉——这屋子里的重力，真的变了。
EN Eight point one seconds, slower than the plate's seven or so, and all three passes missed the centre pin. That light feeling wasn't a hangover—gravity in this room really has changed.

CUE timing_done_wary
ON after timing_done
WHEN hale.met AND hale.trust < 0
BY hale
DO hale.trust += 1
ZH 果然慢了一截。现在信了？
EN Slow, just as I said. Believe me now?

CUE timing_done_plain
ON after timing_done
WHEN hale.met AND hale.trust >= 0
BY hale
DO hale.trust += 1
ZH 看你那表情，数是对得上的……那这摆是真的慢了，不是我眼花。
EN Judging by your face, the number matched... so the pendulum really is slow. I wasn't imagining it.

CUE timing_again
ON event timing_success
WHEN pendulum.timed
REPEAT
DO pendulum.timing = false

CUE timing_miss_wary
ON event timing_fail
WHEN hale.met AND hale.trust < 0 AND pendulum.fails < 1
REPEAT
BY hale
DO pendulum.fails += 1
ZH 按偏了。盯最低点，别盯最高点，再掐一圈。
EN You missed it. Watch the lowest point, not the top. Time another round.

CUE timing_miss_plain
ON event timing_fail
WHEN hale.met AND hale.trust >= 0 AND pendulum.fails < 1
REPEAT
BY hale
DO pendulum.fails += 1
ZH 别急，摆锤荡到谷底那一瞬最准——再按一次就行，我陪你盯着。
EN Easy. The instant the bob reaches the bottom is the most accurate. Press once more—I'll watch with you.

CUE timing_miss_again
ON event timing_fail
WHEN hale.met AND pendulum.fails >= 1
REPEAT
BY hale
DO pendulum.fails += 1
ZH 差一点。盯着谷底那一下再按。
EN Close. Watch the bottom of the swing, then press.

CUE timing_miss_solo
ON event timing_fail
WHEN not hale.met
REPEAT
BY thought
DO pendulum.fails += 1
ZH 按偏了。盯紧摆锤过最低点那一瞬，再掐一圈。
EN Missed it. Watch the exact instant the bob passes the bottom, and time another round.

# ── 六、汇聚到共同的下一步：走向北侧门廊 ────────────────────────────────────

CUE doubt_mist
ON choice hale
WHEN hale.met AND north_gate.seen AND player.knows_gravity
CHOICE 质疑白雾与重力的关系 | Question the mist and gravity link
BY player
ZH 可门缝里渗的只是白雾，跟脚底发飘能有什么关系？
EN But it's only mist under the door. What's that got to do with feeling light on your feet?

CUE doubt_mist_reply
ON after doubt_mist
BY hale
ZH 我也不觉得这两件事有直接关系。可大厅其余门窗都封得死死的，能走出去看一眼的，也就北边那扇门了。
EN I don't think the two are directly linked either. But every other door and window in this hall is sealed shut. The only way out to take a look is that north door.

CUE go_north_wary
ON tick
WHEN hale.met AND player.knows_gravity AND hale.trust < 0 AND not hale.urged AND story.quiet_s >= 4 AND any(pendulum.timed | not hale.offered_test)
BY hale
DO hale.urged = true
ZH 其余门窗都封死了，能走出去的就北边那扇门。留在这儿等天亮还是出去看看，随你。
EN Every other door and window is sealed. The only way out is that north door. Stay here till dawn or go and look—your call.

CUE go_north_plain
ON tick
WHEN hale.met AND player.knows_gravity AND hale.trust >= 0 AND not hale.urged AND story.quiet_s >= 4 AND any(pendulum.timed | not hale.offered_test)
BY hale
DO hale.urged = true
CALL hale_join
ZH 光待在这间不对劲的大厅里弄不清状况。窗户全黑还封着，能走出去的只有北边那扇门。小心点，一起过去看看？
EN Staying in a hall this strange won't tell us anything. The windows are black and sealed; the only way out is the north door. Careful. Shall we go and look together?

CUE door_no_lamp
ON event door_try
WHEN not lamp.held AND not hale.lamp_nagged
PRIORITY 10
BY hale
DO hale.met = true, hale.lamp_nagged = true
CALL hale_block_door
ZH 等等！门后头指不定黑得伸手不见五指——你床头我瞅见有盏提灯，先拎上。
EN Wait! It could be pitch dark behind that door—I saw a lantern by your bed. Take it first.

CUE door_no_lamp_again
ON event door_try
WHEN not lamp.held AND hale.lamp_nagged
REPEAT
PRIORITY 10
BY hale
DO hale.met = true
CALL hale_block_door
ZH 灯还在你床头，先拿上。
EN The lantern's still at your bedside. Get it first.

CUE door_brief
ON event door_try
WHEN lamp.held AND not player.knows_gravity AND not hale.named
PRIORITY 8
BY hale
DO hale.met = true, hale.urged = true, hale.offered_test = true, player.knows_gravity = true, player.woozy = true, player.amnesia = true, north_gate.seen = true
CALL hale_block_door, hale_join
NOTE 速通兜底：没和霍铎聊过就推门，他拦一次，分两句交代名字、同样失忆、摆慢且绕开中心（重力异常）、门缝白雾；再推即走（缺东西时仍会再提醒一次）。只差亲手掐摆
ZH 等等——别碰那扇门！……你也是刚醒的吧？我也是，怎么来的想不起来。
EN Wait—don't touch that door! ...You just woke up too, didn't you? So did I, and I can't remember how I came.

CUE door_brief_more
ON after door_brief
BY hale
DO hale.named = true
ZH 我叫霍铎。门缝在渗海盐味的白雾——还有，这屋子重力好像不对，我站着都脚底发虚。
EN I'm Hale. Mist that smells of sea salt is seeping under that door—and gravity in this room feels off; my feet feel unsteady just standing here.

CUE door_brief_named
ON event door_try
WHEN lamp.held AND not player.knows_gravity AND hale.named
PRIORITY 8
BY hale
DO hale.met = true, hale.urged = true, hale.offered_test = true, player.knows_gravity = true, player.woozy = true, player.amnesia = true, north_gate.seen = true
CALL hale_block_door, hale_join
NOTE 同上（已报过名字），同样分两句
ZH 慢着，出门前问一句：你是不是也觉得脚底发飘？大厅正中那根摆，我总觉得荡得不对。
EN Hold on, one question before we go: do your feet feel unsteady too? That pendulum in the middle of the hall—something about its swing is wrong.

CUE door_brief_named_more
ON after door_brief_named
BY hale
ZH 门缝在渗海盐味的白雾，小心，我跟你一起走。
EN Sea-salt mist is seeping under this door. Careful. I'm coming with you.

CUE door_urge
ON event door_try
WHEN lamp.held AND player.knows_gravity AND not hale.urged AND hale.trust >= 0
PRIORITY 7
BY hale
DO hale.met = true, hale.urged = true
CALL hale_block_door, hale_join
NOTE 出门动机兜底：知道重力异常、但霍铎还没交代“其余门窗封死、只能走北门、一起走”就推门，他先拦下说完这句再放行，绝不静默切场
ZH 等等，一起走。其余门窗都封死了，能出去的只有这扇。你提灯在前，我盯着脚下。
EN Wait—we go together. Every other door and window is sealed; this is the only way out. You take the lantern ahead; I'll watch our footing.

CUE door_urge_wary
ON event door_try
WHEN lamp.held AND player.knows_gravity AND not hale.urged AND hale.trust < 0
PRIORITY 7
BY hale
DO hale.met = true, hale.urged = true
CALL hale_block_door, hale_join
NOTE 同上，信任为负时的口气
ZH 慢着。其余门窗都封死了，只能走这扇。要出去就一起，一个人钻进那片雾里太蠢。
EN Hold on. Everything else is sealed; this is the only way. If we go, we go together—walking into that mist alone is stupid.

CUE door_kit_reminder_both
ON event door_try
WHEN lamp.held AND not watch.held AND not rules.held AND not north_gate.warned
PRIORITY 6
BY hale
DO north_gate.warned = true, hale.met = true
CALL hale_block_door
NOTE 软提醒（缺怀表与抄本）：再推一次门即可直接出发
ZH 床头那块怀表和那本薄册子，不带上？指不定用得上。
EN The watch and that thin booklet by your bed—not taking them? They might come in handy.

CUE door_kit_reminder
ON event door_try
WHEN lamp.held AND watch.held AND not rules.held AND not north_gate.warned
PRIORITY 5
BY hale
DO north_gate.warned = true, hale.met = true
CALL hale_block_door
NOTE 软提醒（仅缺抄本）：再推一次门即可直接出发
ZH 床头压着本薄册子，不带上？指不定用得上。
EN There's a thin booklet by your bedside—not taking it? It might come in handy.

CUE door_kit_reminder_watch
ON event door_try
WHEN lamp.held AND not watch.held AND rules.held AND not north_gate.warned
PRIORITY 5
BY hale
DO north_gate.warned = true, hale.met = true
CALL hale_block_door
NOTE 软提醒（仅缺怀表）：再推一次门即可直接出发
ZH 床头那块怀表不带上？指不定用得上。
EN The pocket watch by your bed—not taking it? It might come in handy.

CUE door_open
ON event door_try
WHEN lamp.held AND watch.held AND rules.held AND player.knows_gravity AND hale.urged
REPEAT
NOTE 不知道重力异常时，霍铎先拦下交代（door_brief）；没交代过一起走北门时先说 door_urge
CALL open_north_door

CUE door_open_warned
ON event door_try
WHEN lamp.held AND north_gate.warned AND any(not watch.held | not rules.held) AND player.knows_gravity AND hale.urged
REPEAT
CALL open_north_door

# ── 七、随时间推进的大厅变化（03:38 → 04:00 之后继续走，不强制失败）──────────

CUE t0345_call
ON time 03:45
WHEN not player.left_wing AND not hale.met
BY hale
DO hale.called = true
CALL hale_step
ZH 那边床上的——醒了吗？方便的话，过来中间看看。
EN You on the cot over there—are you awake? If you can, come and look at this in the middle.

CUE t0350_mist
ON time 03:50
DO north_gate.mist = 2
CALL mist_spread

CUE t0350_notice
ON time 03:50
WHEN player.in_nave AND not north_gate.seen AND time < 03:54
BY thought
ZH 北面那扇门底下……好像在往里冒冷气。
EN Under that north door... something cold seems to be creeping in.

CUE t0354_click
ON time 03:54
DO tower.clicked = true
CALL tower_click, hale_look_up

CUE t0354_hale
ON time 03:54
WHEN time < 04:00 AND not hale.urged
BY hale
DO hale.urged = true
ZH 外面有钟楼？快四点了……别一直耗在这间大厅里，去北边那扇门看看吧。
EN There's a clock tower out there? It's nearly four... let's not keep wasting time in this hall. Let's go and check that north door.

CUE t0400_bell
ON time 04:00
DO tower.bell = true
CALL bell_toll, dust_fall

CUE t0401_hale
ON time 04:01
BY hale
NOTE 钟声彻底散尽后；时钟继续走，不锁死流程
ZH 钟敲了四下……听这回响，这地方比我们想的要大得多。
EN Four strokes... from the way that echoes, this place is far bigger than we thought.

# ═══════════════════════════════════════════════════════════════════════════
IN public_hall_after

CUE after_kit
ON event scene_loaded
DO watch.held = true, lamp.held = true, rules.held = true, rules.read = true, hale.met = true, hale.named = true, player.knows_gravity = true

CUE after_pendulum
ON interact pendulum
REPEAT
BY thought
ZH 摆锤又稳稳掠过中心铜钉了，周期回到七秒上下。悬索和铜锤一直完好无损。
EN The bob passes cleanly over the centre pin again, and the period is back to about seven seconds. The cable and bob were never damaged.

CUE after_watch
ON interact watch_check
REPEAT
BY thought
ZH 机械机芯的滴答声很清脆，走时均匀。
EN The movement ticks crisply and keeps an even pace.

CUE after_rules
ON interact rules
REPEAT
CALL open_handbook

# ═══════════════════════════════════════════════════════════════════════════
IN north_wing

CUE n01_enter_cue
ON event n01_enter
BY hale
ZH 门牌是 N-01。记住这里的牌子——要是前面的走廊长得丝毫不差，立刻退回这里。
EN Plaque says N-01. Remember the number—if the next corridor looks identical to the last one, back straight out here.

CUE n01_foghorn_cue
ON event n01_foghorn
BY hale
ZH ……刚才海上响了一声闷笛。我先把百叶拉低一点，总觉得外窗亮得晃眼。
EN ...Dull foghorn out on the water. I'll pull the shutter down a touch—that outer glass feels too glaring.

CUE n01_drift_sweep_cue
ON interact n01_drift_sweep
BY hale
ZH 纸角全是潮咸的盐渍，邮戳还是昨天——先用铜尺拨出主路，别随身揣进主楼。
EN Nothing but damp salt stains on the paper, and yesterday's postmark—knock it clear of the passage with a brass rule, don't carry it back to the hall.

CUE n02_cavity_open_cue
ON event n02_cavity_open
BY thought
ZH 空出来的桌角好像在往里抽气、连灰尘都在往那个空位偏……得找个差不多大重量的东西填回去。
EN Air's warping over the empty spot on the table, drawing dust inward... I need something the same heft to fill the space.

CUE n02_ink_bleed_cue
ON event n02_ink_bleed
BY thought
ZH 字迹在纸上自己洇开了……耳边全是尖鸣。先合上本子，这里只记不推演！
EN The ink is bleeding across the page... ears ringing. Snap the notebook shut—only copy here, don't work it out!

CUE n02_shadow_mistake_cue
ON event n02_shadow_mistake
BY hale
ZH ……那道墙角是谁？怎么多出一道影子？我去转过头瞄一眼——
EN ...Who's round that corner? Since when is there another shadow? Let me glance back—

CUE n02_shadow_stop_cue
ON interact n02_shadow_stop
BY hale
ZH ……不回头、不停步。好，盯着前面那盏常明壁灯走过去。
EN ...Eyes forward, keep the pace. Right—walk straight past that wall lamp ahead.

CUE n02_floodgate_shut_cue
ON interact n02_floodgate_shut
BY hale
ZH 外海的防水重闸压下来了！下面门廊的白雾散了大半——往里看，旁边的侧门竟震得自己敞开了，咱们走检修梯绕过去。
EN That outer sea bulkhead slammed right down! Half the floor mist below is already clearing—and look, that side door bounced open by itself. Take the maintenance ladder around it.

CUE n03_loop_detected_cue
ON event n03_loop_detected
BY thought
ZH 又是一样的拱肋、一样的壁灯高度……我们一直在绕圈！别往前走了，沿着原路退回 N-02。
EN Same arches, same sconce height... we're looping! Don't go forward—back straight out toward N-02.

CUE n03_loop_escape_cue
ON event n03_loop_escape
BY thought
ZH 退回挂着 N-02 牌子的门框旁，侧面竟然露出了一扇检修暗门。
EN Back at the N-02 doorway—a maintenance side door opens just beside the frame.

CUE n03_clock_stop_pair_cue
ON event n03_clock_stop_pair
BY thought
ZH 两间屋子的挂钟都停在三点四十七分，屋里一点走表声都没有……绝对不能再核对自己的怀表。
EN Both corridor clocks stopped at 03:47, not a tick in the air... whatever happens, do not check my own pocket watch.

CUE n03_clock_watch_mistake_cue
ON event n03_clock_watch_mistake
BY hale
ZH 钟楼正要响！得赶在鸣钟前摸清时间……我看看我那块怀表还有几分钟——
EN Clock tower's winding up! Gotta know how many minutes before the stroke—let me check my watch—

CUE n03_clock_watch_stop_cue
ON interact n03_clock_watch_stop
BY hale
ZH 差点忘了双停钟不能对表！快——先紧贴着那边那堵实心承重墙站稳，等这一轮敲钟过去！
EN Nearly forgot not to touch my watch between two stopped clocks! Quick—brace against that solid bearing wall until the strokes pass!

CUE n03_duty_complete_cue
ON interact n03_duty_complete
BY hale
ZH 母钟走动了，北翼总控释放杆也拉了下来，大厅东西偏翼的总门应该全解开了——先去打开东宿舍隔离门救大家回大厅！
EN The master clock's ticking, and the portal release lever is down—the East and West doors in the Hall should both unlock now. Open the east dorm gate and get everyone back!
"""

static var _book: StoryBook

## A fresh engine over the one script (the compiled book is shared).
static func engine() -> StoryEngine:
	var e := Engine_.new()
	if _book == null:
		_book = StoryDslCompiler.compile(SCRIPT)
		if not _book.ok():
			push_error("AcademyStoryScript: " + "\n".join(_book.errors))
	e.book = _book
	e.state = StoryState.new(_book)
	e.state.reset_vars()
	return e
